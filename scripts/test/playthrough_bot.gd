class_name PlaythroughBot
extends Node
## A player for headless playthrough tests: it walks the real house and uses it only through what a
## player has - the Controls autoload (stick, look drags, presses and holds) and real touch events on
## the screens. It never calls an interactable, a door, the inventory or the stalker, never teleports
## and never sets a flag. For orientation it reads anything: positions, the navigation map, the Level
## registry, the interaction target, the HUD.
##
## It also records what happens, in memory and (after start() with a log directory) as two TSV files:
## sounds.tsv - one line per Sfx.sound_played and per NoiseBus event; events.tsv - game state, cues,
## objectives, thoughts, tutorials, the stalker's state and room, the player's room, movement state,
## hiding, inventory, doors, lights, and each bot action as it starts and finishes.
## Every await counts physics frames, so a run at --fixed-fps 60 is exact and repeatable.

## Look: degrees per reference pixel at sensitivity 1.0 (brief 5.1; Player.look_deg_per_px).
const LOOK_DEG_PER_PX: float = 0.18
## Seconds per physics frame at --fixed-fps 60.
const DT: float = 1.0 / 60.0
## World layer + doors: what a standing body bumps into (player mask without the stalker).
const BODY_MASK: int = 3
const INTERACT_MASK: int = 19
const STAND_EYE_M: float = 1.6
const CROUCH_EYE_M: float = 0.95
const CELLAR_FLOOR_Y: float = -2.6

## Turn rates of the bot's thumb (degrees per second): walking along a path, and aiming.
@export var walk_turn_deg_s: float = 240.0
@export var aim_turn_deg_s: float = 300.0
## A path corner counts as reached this close (m); the last one uses the caller's arrive distance.
@export var corner_m: float = 0.25
## No progress for this long while pushing the stick = stuck (a finding).
@export var stuck_s: float = 2.0

## Time (s) since start(): physics frames / 60. Runs while the tree is paused (process ALWAYS).
var clock_s: float = 0.0
## When valid and true, a walk lets go of the stick and returns false at once (no finding): a player
## who stops because of what they hear or see.
var abort_when: Callable = Callable()
## {t, group, clip, pos, bus, loudness} per Sfx.sound_played.
var sounds: Array[Dictionary] = []
## {t, tag, pos, loudness, source, room} per NoiseBus event.
var noises: Array[Dictionary] = []
## Every events.tsv line (without the time column) with its time: {t, what}.
var events: Array[Dictionary] = []
## What the bot could not do that a player is meant to be able to do (findings about the game).
var findings: Array[String] = []
## Seconds of game time the flashlight has been lit (for the drain check).
var torch_lit_s: float = 0.0

var _frame: int = 0
var _sounds_file: FileAccess = null
var _events_file: FileAccess = null
var _player: PlayerBase = null
var _stalker: StalkerBase = null
var _stalker_room: StringName = &""
var _room_poll_s: float = 0.0
var _last_battery_pct: int = -1
var _last_spares: int = -1
var _crouch_wanted: bool = false
var _spot_why: Dictionary = {}
var _where_s: float = 0.0
var _tension_key: StringName = &"-"
var _heart_bucket: int = -1
var _duck_bucket: int = 0
var _stalker_last: Vector3 = Vector3.INF


func _init() -> void:
	name = "PlaythroughBot"
	process_mode = Node.PROCESS_MODE_ALWAYS


func _physics_process(delta: float) -> void:
	_frame += 1
	clock_s = _frame * DT
	_bind_actors()
	_room_poll_s -= delta
	if _room_poll_s <= 0.0:
		_room_poll_s = 0.5
		_poll_stalker_room()
	_poll_battery()
	if _player != null and is_instance_valid(_player) and not get_tree().paused:
		if _player.get_flag(Ids.PFLAG_FLASHLIGHT_ON):
			torch_lit_s += delta
	if not get_tree().paused:
		_poll_audio()
		_where_s -= delta
		if _where_s <= 0.0:
			_where_s = 1.0
			_log_where()


## Starts recording. `log_dir` "" = in memory only.
func start(log_dir: String) -> void:
	if log_dir != "":
		DirAccess.make_dir_recursive_absolute(log_dir)
		_sounds_file = FileAccess.open(log_dir.path_join("sounds.tsv"), FileAccess.WRITE)
		_events_file = FileAccess.open(log_dir.path_join("events.tsv"), FileAccess.WRITE)
		if _sounds_file != null:
			_sounds_file.store_line("time_s\tgroup\tclip\tposition\tbus\tnoise_loudness")
		if _events_file != null:
			_events_file.store_line("time_s\twhat")
	Sfx.sound_played.connect(_on_sound_played)
	NoiseBus.noise_emitted.connect(_on_noise)
	Game.state_changed.connect(_on_game_state)
	Game.flag_changed.connect(
		func(f: StringName, v: Variant) -> void: log_event("flag %s = %s" % [f, v])
	)
	Game.menace_changed.connect(func(m: int) -> void: log_event("menace %d" % m))
	Game.objective_changed.connect(_on_objective)
	Game.thought_shown.connect(
		func(id: StringName, s: String) -> void: log_event("thought %s: %s" % [id, s])
	)
	Game.tutorial_requested.connect(_on_tutorial)
	Game.note_opened.connect(
		func(id: StringName, _s: String) -> void: log_event("note opened %s" % id)
	)
	Game.note_closed.connect(func(id: StringName) -> void: log_event("note closed %s" % id))
	Game.cue_fired.connect(func(id: StringName) -> void: log_event("cue %s" % id))
	Game.player_died.connect(func(c: StringName) -> void: log_event("PLAYER DIED (%s)" % c))
	Game.player_escaped.connect(func(t: float) -> void: log_event("player escaped (%.1f s)" % t))
	Game.run_started.connect(func() -> void: log_event("run started"))
	Game.stalker_state_changed.connect(_on_stalker_state)
	Level.player_room_changed.connect(_on_player_room)
	Level.door_state_changed.connect(
		func(d: DoorBase, s: StringName) -> void: log_event("door %s %s" % [d.instance_id, s])
	)
	Level.light_state_changed.connect(_on_light_state)
	Inventory.item_added.connect(
		func(id: StringName, n: int) -> void: log_event("inventory + %s x%d" % [id, n])
	)
	Inventory.item_removed.connect(
		func(id: StringName, n: int) -> void: log_event("inventory - %s x%d" % [id, n])
	)
	log_event("bot started")


## Stops recording and closes the files.
func stop() -> void:
	log_event("bot stopped")
	_bind_player(null)
	_bind_stalker(null)
	for pair: Array in [
		[Sfx.sound_played, _on_sound_played],
		[NoiseBus.noise_emitted, _on_noise],
		[Game.state_changed, _on_game_state],
		[Game.objective_changed, _on_objective],
		[Game.tutorial_requested, _on_tutorial],
		[Game.stalker_state_changed, _on_stalker_state],
		[Level.player_room_changed, _on_player_room],
		[Level.light_state_changed, _on_light_state],
	]:
		var sig: Signal = pair[0]
		if sig.is_connected(pair[1]):
			sig.disconnect(pair[1])
	for sig: Signal in [
		Game.flag_changed,
		Game.menace_changed,
		Game.thought_shown,
		Game.note_opened,
		Game.note_closed,
		Game.cue_fired,
		Game.player_died,
		Game.player_escaped,
		Game.run_started,
		Level.door_state_changed,
		Inventory.item_added,
		Inventory.item_removed,
	]:
		for c: Dictionary in sig.get_connections():
			var callable: Callable = c["callable"]
			if callable.get_object() == self:
				sig.disconnect(callable)
	for file: FileAccess in [_sounds_file, _events_file]:
		if file != null:
			file.close()
	_sounds_file = null
	_events_file = null


func log_event(what: String) -> void:
	events.append({"t": clock_s, "what": what})
	if _events_file != null:
		_events_file.store_line("%.2f\t%s" % [clock_s, what])
		_events_file.flush()


# ------------------------------------------------------------------ waiting
func wait_frames(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


func wait_s(seconds: float) -> void:
	await wait_frames(maxi(roundi(seconds * 60.0), 0))


## Waits until `condition` is true or `limit_s` has passed; returns the condition.
func wait_until(condition: Callable, limit_s: float) -> bool:
	for i: int in roundi(limit_s * 60.0):
		if condition.call():
			return true
		await get_tree().physics_frame
	return condition.call()


# ------------------------------------------------------------------ the player's thumbs
## A press held for `seconds` (0 = one frame: a tap).
func press(action: StringName, seconds: float = 0.0) -> void:
	log_event("press %s%s" % [action, "" if seconds <= 0.0 else " (hold %.2f s)" % seconds])
	Controls.press(action)
	await wait_frames(maxi(roundi(seconds * 60.0), 1))
	Controls.release(action)
	await wait_frames(1)


## A real finger on the screen at `point` (canvas pixels), lifted `frames` later: the touch the
## screens' buttons receive on a phone.
func touch_screen(point: Vector2, frames: int = 4) -> void:
	log_event("touch the screen at (%d, %d)" % [roundi(point.x), roundi(point.y)])
	var accumulated: bool = Input.use_accumulated_input
	Input.use_accumulated_input = false
	var down: InputEventScreenTouch = InputEventScreenTouch.new()
	down.index = 0
	down.position = point
	down.pressed = true
	Input.parse_input_event(down)
	await wait_frames(frames)
	var up: InputEventScreenTouch = InputEventScreenTouch.new()
	up.index = 0
	up.position = point
	up.pressed = false
	Input.parse_input_event(up)
	await wait_frames(2)
	Input.use_accumulated_input = accumulated


## Crouch / stand with the CROUCH toggle, as a player does. Sprint is started by walk_to.
func set_crouched(crouched: bool) -> void:
	_crouch_wanted = crouched
	var p: PlayerBase = Game.player
	if p == null or p.is_crouched() == crouched:
		return
	await press(Ids.ACT_CROUCH)
	await wait_s(0.3)


# ------------------------------------------------------------------ looking
## Turns the view (yaw and pitch, through look drags) until the camera looks at `point`.
func look_at_point(point: Vector3, limit_s: float = 3.0, tolerance_deg: float = 0.6) -> bool:
	for i: int in roundi(limit_s * 60.0):
		var err: Vector2 = _aim_error(point)
		if absf(err.x) <= tolerance_deg and absf(err.y) <= tolerance_deg:
			return true
		var step: float = aim_turn_deg_s * DT
		_turn(clampf(err.x, -step, step), clampf(err.y, -step, step))
		await get_tree().physics_frame
	var left: Vector2 = _aim_error(point)
	return absf(left.x) <= tolerance_deg * 3.0 and absf(left.y) <= tolerance_deg * 3.0


## Look drags of `yaw_deg` (positive = to the left) and `pitch_deg` (positive = up) spread over
## `seconds`.
func look_by(yaw_deg: float, pitch_deg: float, seconds: float) -> void:
	var frames: int = maxi(roundi(seconds * 60.0), 1)
	for i: int in frames:
		_turn(yaw_deg / frames, pitch_deg / frames)
		await get_tree().physics_frame


## Camera yaw in degrees (0 = looking along -Z).
func view_yaw_deg() -> float:
	var forward: Vector3 = _camera_forward()
	return rad_to_deg(atan2(-forward.x, -forward.z))


# ------------------------------------------------------------------ walking
## Walks along the navigation path to `destination` the way a player does: turns the view toward
## the next corner and pushes the stick. gait: walk, crouch or sprint. Returns false (and records a
## finding) when it cannot get there.
func walk_to(
	destination: Vector3, gait: StringName = &"walk", arrive_m: float = 0.2, limit_s: float = 60.0
) -> bool:
	return await walk_points([destination], gait, arrive_m, limit_s)


## As walk_to, through each point in turn without letting go of the stick (a sprint stays a sprint).
func walk_points(
	points: Array[Vector3], gait: StringName = &"walk", arrive_m: float = 0.2, limit_s: float = 60.0
) -> bool:
	var p: PlayerBase = Game.player
	if p == null or points.is_empty():
		return false
	var destination: Vector3 = points[points.size() - 1]
	var path: PackedVector3Array = PackedVector3Array()
	var from: Vector3 = p.global_position
	for point: Vector3 in points:
		var leg: PackedVector3Array = path_between(from, point)
		if leg.is_empty():
			_finding("no navigation path from %s to %s" % [_v(from), _v(point)])
			return false
		if not path.is_empty():
			leg.remove_at(0)
		path.append_array(leg)
		from = point
	log_event("walk (%s) to %s, path %.1f m" % [gait, _v(destination), path_length(path)])
	await set_crouched(gait == &"crouch")
	var index: int = 1 if path.size() > 1 else 0
	var frames: int = 0
	var best_left: float = INF
	var since_progress_s: float = 0.0
	var sprint_started: bool = false
	while frames < roundi(limit_s * 60.0):
		if abort_when.is_valid() and bool(abort_when.call()):
			Controls.set_move(Vector2.ZERO)
			log_event("walk broken off at %s" % _v(p.global_position))
			return false
		if not Game.is_playing():
			Controls.set_move(Vector2.ZERO)
			return false
		var at: Vector3 = p.global_position
		var corner: Vector3 = path[index]
		var last: bool = index == path.size() - 1
		var flat: Vector3 = Vector3(corner.x - at.x, 0.0, corner.z - at.z)
		var reach: float = arrive_m if last else corner_m
		if flat.length() <= reach:
			if last:
				break
			index += 1
			continue
		var direction: Vector3 = flat.normalized()
		_push_stick(p, direction)
		var err: float = _yaw_error_to_direction(direction)
		var step: float = walk_turn_deg_s * DT
		_turn(clampf(err, -step, step), clampf(-_view_pitch_deg(), -step, step))
		if gait == &"sprint" and not sprint_started and frames >= 2:
			sprint_started = true
			Controls.press(Ids.ACT_SPRINT)
			Controls.release(Ids.ACT_SPRINT)
			log_event("press sprint (toggle)")
		var left: float = _remaining(path, index, at)
		if left < best_left - 0.05:
			best_left = left
			since_progress_s = 0.0
		else:
			since_progress_s += DT
			if since_progress_s >= stuck_s:
				Controls.set_move(Vector2.ZERO)
				_finding(
					(
						"stuck at %s (room %s) walking to %s: %.1f m of path left"
						% [_v(at), Level.room_at(at), _v(destination), left]
					)
				)
				await wait_s(0.3)
				return false
		frames += 1
		await get_tree().physics_frame
	Controls.set_move(Vector2.ZERO)
	await wait_s(0.25 if gait != &"sprint" else 0.4)
	var off: float = _flat_distance(p.global_position, destination)
	var ok: bool = off <= arrive_m + 0.25
	if not ok:
		_finding("did not reach %s (%.2f m off)" % [_v(destination), off])
	log_event("walk done at %s (%s)" % [_v(p.global_position), "arrived" if ok else "NOT arrived"])
	return ok


## The navigation path (closest points on the map at both ends).
func path_between(from: Vector3, to: Vector3) -> PackedVector3Array:
	var p: PlayerBase = Game.player
	if p == null:
		return PackedVector3Array()
	var map: RID = p.get_world_3d().navigation_map
	var a: Vector3 = NavigationServer3D.map_get_closest_point(map, from)
	var b: Vector3 = NavigationServer3D.map_get_closest_point(map, to)
	return NavigationServer3D.map_get_path(map, a, b, true)


func path_length(path: PackedVector3Array) -> float:
	var total: float = 0.0
	for i: int in range(1, path.size()):
		total += path[i - 1].distance_to(path[i])
	return total


# ------------------------------------------------------------------ using things
## A place on the floor a player can stand on to use `item`: on the navigation map, the body fits,
## the eye is within reach of the focus with a clear line, in `room` (&"" = any). The one with the
## shortest walk wins. Returns Vector3.INF when there is none (a finding for the caller).
func stand_spot(item: Interactable, room: StringName = &"", crouched: bool = false) -> Vector3:
	var p: PlayerBase = Game.player
	var focus: Vector3 = item.get_focus_position()
	var map: RID = p.get_world_3d().navigation_map
	var eye_h: float = CROUCH_EYE_M if crouched else STAND_EYE_M
	var best: Vector3 = Vector3.INF
	var best_len: float = INF
	# Anything held below the ground floor is used from the cellar floor (the crowbar's hooks sit
	# higher than Level.floor_at's split).
	var cellar: bool = Level.floor_at(focus) != 0 or focus.y < -0.8
	var floor_y: float = CELLAR_FLOOR_Y if cellar else 0.0
	_spot_why = {"off map": 0, "room": 0, "reach": 0, "body": 0, "line": 0}
	for radius: float in [0.55, 0.75, 0.95, 1.15, 1.35]:
		for k: int in 24:
			var angle: float = TAU * k / 24.0
			var sample: Vector3 = Vector3(
				focus.x + cos(angle) * radius, floor_y, focus.z + sin(angle) * radius
			)
			var on_map: Vector3 = NavigationServer3D.map_get_closest_point(map, sample)
			var why: String = ""
			var eye: Vector3 = on_map + Vector3.UP * eye_h
			if _flat_distance(on_map, sample) > 0.08 or absf(on_map.y - floor_y) > 0.5:
				why = "off map"
			elif room != &"" and Level.room_at(on_map + Vector3.UP * 0.5) != room:
				why = "room"
			elif eye.distance_to(focus) > Balance.INTERACT_REACH_M - 0.15:
				why = "reach"
			elif not _body_fits(on_map):
				why = "body"
			elif not _line_to(item, eye, focus):
				why = "line"
			if why != "":
				_spot_why[why] += 1
				continue
			var length: float = path_length(path_between(p.global_position, on_map))
			if length < best_len:
				best_len = length
				best = on_map
	return best


## Walks to a standing spot for `item` (or to `spot` when given) and aims until the interaction
## system reports it as the target. Returns false (and records a finding) when it cannot.
func approach(
	item: Interactable,
	room: StringName = &"",
	spot: Vector3 = Vector3.INF,
	gait: StringName = &"walk"
) -> bool:
	var crouched: bool = gait == &"crouch"
	var where: Vector3 = spot if spot.is_finite() else stand_spot(item, room, crouched)
	if not where.is_finite() and room != &"":
		# The room boxes are the specs' rectangles; a spot just across a doorway line will do.
		where = stand_spot(item, &"", crouched)
	if not where.is_finite() and not crouched:
		# Low things (a key on the floor): crouch to reach them, as a player would.
		var standing_why: Dictionary = _spot_why
		where = stand_spot(item, &"", true)
		if where.is_finite():
			gait = &"crouch"
		else:
			_spot_why = {"standing": standing_why, "crouched": _spot_why}
	if not where.is_finite():
		_finding(
			(
				"no standing spot to use %s (room %s; rejected: %s)"
				% [item.instance_id, room, _spot_why]
			)
		)
		return false
	await set_crouched(gait == &"crouch")
	if not await walk_to(where, gait, 0.15):
		_finding("could not walk to the standing spot for %s" % item.instance_id)
		return false
	return await aim(item)


## Aims at `item` until the interaction system targets it.
func aim(item: Interactable, limit_s: float = 2.0) -> bool:
	var p: PlayerBase = Game.player
	var focus: Vector3 = item.get_focus_position()
	await look_at_point(focus)
	var ok: bool = await wait_until(
		func() -> bool: return p.get_interaction_target() == item, limit_s
	)
	if not ok:
		# Nudge the aim a little round the focus, as a thumb would.
		for offset: Vector2 in [Vector2(2, 0), Vector2(-2, 0), Vector2(0, 2), Vector2(0, -2)]:
			await look_by(offset.x, offset.y, 0.1)
			if await wait_until(func() -> bool: return p.get_interaction_target() == item, 0.3):
				ok = true
				break
	var got: Interactable = p.get_interaction_target()
	if not ok:
		_finding(
			(
				"aimed at %s from %s but the target is %s"
				% [
					item.instance_id,
					_v(p.global_position),
					got.instance_id if got != null else "none"
				]
			)
		)
	return ok


## INTERACT as a tap (quick) or held for `seconds` (slow / hold-to-complete), logged as an
## interaction that starts and finishes.
func interact(item: Interactable, seconds: float = 0.0) -> void:
	var how: String = "tap" if seconds <= 0.0 else "hold %.2f s" % seconds
	var p: PlayerBase = Game.player
	if not await wait_until(func() -> bool: return p.get_interaction_target() == item, 0.3):
		await aim(item)
	log_event(
		"interaction started: %s %s (%s)" % [how, item.instance_id, item.get_prompt(Game.player)]
	)
	await press(Ids.ACT_INTERACT, seconds)
	log_event(
		(
			"interaction finished: %s %s"
			% [how, item.instance_id if is_instance_valid(item) else "(gone)"]
		)
	)


# ------------------------------------------------------------------ reading the record
## Sounds since `t0` of `group` (all groups when &"").
func sounds_since(t0: float, group: StringName = &"") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s: Dictionary in sounds:
		if float(s["t"]) >= t0 - 0.0001 and (group == &"" or s["group"] == group):
			out.append(s)
	return out


func noises_since(t0: float, tag: StringName = &"") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for n: Dictionary in noises:
		if float(n["t"]) >= t0 - 0.0001 and (tag == &"" or n["tag"] == tag):
			out.append(n)
	return out


func events_since(t0: float, prefix: String) -> Array[String]:
	var out: Array[String] = []
	for e: Dictionary in events:
		if float(e["t"]) >= t0 - 0.0001 and String(e["what"]).begins_with(prefix):
			out.append(String(e["what"]))
	return out


# ------------------------------------------------------------------ internals
func _finding(what: String) -> void:
	findings.append(what)
	log_event("FINDING: " + what)
	push_warning("PlaythroughBot: " + what)


func _turn(yaw_deg: float, pitch_deg: float) -> void:
	var scale: float = LOOK_DEG_PER_PX * Settings.look_sensitivity
	if is_zero_approx(yaw_deg) and is_zero_approx(pitch_deg):
		return
	Controls.add_look(Vector2(-yaw_deg / scale, -pitch_deg / scale))


func _push_stick(p: PlayerBase, direction: Vector3) -> void:
	var basis: Basis = p.global_basis
	var forward: Vector3 = Vector3(-basis.z.x, 0.0, -basis.z.z).normalized()
	var right: Vector3 = Vector3(basis.x.x, 0.0, basis.x.z).normalized()
	Controls.set_move(Vector2(direction.dot(right), direction.dot(forward)).normalized())


func _camera_forward() -> Vector3:
	var p: PlayerBase = Game.player
	var camera: Camera3D = p.get_camera() if p != null else null
	if camera == null:
		return Vector3.FORWARD
	return -camera.global_basis.z.normalized()


func _view_pitch_deg() -> float:
	return rad_to_deg(asin(clampf(_camera_forward().y, -1.0, 1.0)))


func _yaw_error_to_direction(direction: Vector3) -> float:
	var wanted: float = rad_to_deg(atan2(-direction.x, -direction.z))
	return wrapf(wanted - view_yaw_deg(), -180.0, 180.0)


## (yaw error, pitch error) in degrees from the camera to `point`.
func _aim_error(point: Vector3) -> Vector2:
	var p: PlayerBase = Game.player
	var camera: Camera3D = p.get_camera()
	var to: Vector3 = point - camera.global_position
	var flat: Vector3 = Vector3(to.x, 0.0, to.z)
	var yaw_err: float = _yaw_error_to_direction(flat.normalized()) if flat.length() > 0.01 else 0.0
	var wanted_pitch: float = rad_to_deg(atan2(to.y, flat.length()))
	return Vector2(yaw_err, wanted_pitch - _view_pitch_deg())


func _remaining(path: PackedVector3Array, index: int, at: Vector3) -> float:
	var total: float = _flat_distance(at, path[index])
	for i: int in range(index + 1, path.size()):
		total += path[i - 1].distance_to(path[i])
	return total


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _body_fits(floor_point: Vector3) -> bool:
	var p: PlayerBase = Game.player
	var shape: CapsuleShape3D = CapsuleShape3D.new()
	shape.radius = 0.31
	shape.height = 1.7
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, floor_point + Vector3.UP * 0.9)
	query.collision_mask = BODY_MASK
	query.exclude = [p.get_rid()]
	return p.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## The interaction system's own line-of-sight rule (tech.md 5.2): a clear ray to just short of the
## focus, or one that hits the item itself.
func _line_to(item: Interactable, eye: Vector3, focus: Vector3) -> bool:
	var p: PlayerBase = Game.player
	var direction: Vector3 = (focus - eye).normalized()
	var end: Vector3 = focus - direction * 0.05
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		eye, end, INTERACT_MASK
	)
	query.exclude = [p.get_rid()]
	var hit: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or Interactable.find_for(hit["collider"] as Node) == item


func _v(v: Vector3) -> String:
	return "(%.2f, %.2f, %.2f)" % [v.x, v.y, v.z]


func _bind_actors() -> void:
	var p: PlayerBase = Game.player if is_instance_valid(Game.player) else null
	if p != _player:
		_bind_player(p)
	var s: StalkerBase = Game.stalker if is_instance_valid(Game.stalker) else null
	if s != _stalker:
		_bind_stalker(s)


func _bind_player(p: PlayerBase) -> void:
	if _player != null and is_instance_valid(_player):
		for pair: Array in [
			[_player.movement_state_changed, _on_move_state],
			[_player.flag_changed, _on_player_flag],
			[_player.hiding_entered, _on_hiding_entered],
			[_player.hiding_exited, _on_hiding_exited],
			[_player.gasped, _on_gasped],
			[_player.interaction_target_changed, _on_target],
			[_player.dark_zone_changed, _on_dark_zone],
		]:
			if (pair[0] as Signal).is_connected(pair[1]):
				(pair[0] as Signal).disconnect(pair[1])
	_player = p
	_last_battery_pct = -1
	if p == null:
		return
	p.movement_state_changed.connect(_on_move_state)
	p.flag_changed.connect(_on_player_flag)
	p.hiding_entered.connect(_on_hiding_entered)
	p.hiding_exited.connect(_on_hiding_exited)
	p.gasped.connect(_on_gasped)
	p.interaction_target_changed.connect(_on_target)
	p.dark_zone_changed.connect(_on_dark_zone)


func _bind_stalker(s: StalkerBase) -> void:
	if _stalker != null and is_instance_valid(_stalker):
		if _stalker.sub_step_changed.is_connected(_on_sub_step):
			_stalker.sub_step_changed.disconnect(_on_sub_step)
	_stalker = s
	_stalker_room = &""
	if s != null:
		s.sub_step_changed.connect(_on_sub_step)


func _poll_stalker_room() -> void:
	if _stalker == null or not is_instance_valid(_stalker):
		return
	var room: StringName = Level.room_at(_stalker.global_position)
	if room != _stalker_room and room != &"":
		_stalker_room = room
		log_event("stalker room %s" % room)


func _poll_battery() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var pct: int = floori(_player.get_battery_ratio() * 100.0)
	var spares: int = Inventory.count(Ids.ITEM_BATTERY)
	var step: int = pct / 10
	if _last_battery_pct < 0 or step != _last_battery_pct / 10 or spares != _last_spares:
		log_event("battery %d %% (%d spare)" % [pct, spares])
	_last_battery_pct = pct
	_last_spares = spares


## The audio director's tension key and layer targets, the heartbeat (in 10 bpm steps) and the
## Ambience duck (in 10 dB steps), each logged when it changes.
func _poll_audio() -> void:
	var runtime: AudioRuntime = Sfx.get_backend() as AudioRuntime
	var director: AudioDirector = runtime.get_director() if runtime != null else null
	if director == null:
		return
	var tension: TensionLayer = director.tension
	if tension != null and tension.get_key() != _tension_key:
		_tension_key = tension.get_key()
		log_event(
			(
				"tension %s: low %s, high %s"
				% [_tension_key, _db(tension.get_layer_target(1)), _db(tension.get_layer_target(2))]
			)
		)
	var beat: Dictionary = director.heartbeat.get_beat() if director.heartbeat != null else {}
	var bucket: int = -1 if beat.is_empty() else roundi(float(beat["bpm"]) / 10.0)
	if bucket != _heart_bucket:
		_heart_bucket = bucket
		if beat.is_empty():
			log_event("heartbeat off")
		else:
			log_event(
				(
					"heartbeat %d bpm at %.1f dB (stalker %.1f m)"
					% [
						roundi(float(beat["bpm"])),
						float(beat["volume_db"]),
						float(beat["distance"])
					]
				)
			)
	var duck: int = roundi(director.mixer.get_duck_db(&"Ambience") / 10.0)
	if duck != _duck_bucket:
		_duck_bucket = duck
		log_event("ambience duck %.0f dB" % director.mixer.get_duck_db(&"Ambience"))


func _db(value: float) -> String:
	return "off" if value <= -59.0 else "%.1f dB" % value


## Once a second while the stalker is awake: where both are, how far apart, how fast it moves.
func _log_where() -> void:
	if _stalker == null or not is_instance_valid(_stalker) or not _stalker.is_inside_tree():
		_stalker_last = Vector3.INF
		return
	var at: Vector3 = _stalker.global_position
	var speed: float = 0.0
	if _stalker_last.is_finite():
		speed = _flat_distance(at, _stalker_last)
	_stalker_last = at
	if _stalker.get_state() == Ids.STALKER_DORMANT or not Game.is_playing():
		return
	if _player == null or not is_instance_valid(_player):
		return
	log_event(
		(
			"where: player %s %s; stalker %s %s %s, %.1f m/s; %.1f m apart"
			% [
				_v(_player.global_position),
				Level.player_room,
				_v(at),
				Level.room_at(at),
				_stalker.get_state(),
				speed,
				_player.global_position.distance_to(at)
			]
		)
	)


# ------------------------------------------------------------------ the stalker and the gun
## Horizontal distance from the player to the stalker (INF without either).
func stalker_distance() -> float:
	var p: PlayerBase = Game.player
	var s: StalkerBase = Game.stalker
	if p == null or s == null or not is_instance_valid(p) or not is_instance_valid(s):
		return INF
	return _flat_distance(p.global_position, s.global_position)


## The point of the stalker's body the bot aims a pistol at: its chest, the 1.5 m aim point of
## StalkerBase.AIM_HEIGHTS_M (close in, a point between them can be outside the 4 degree cone).
func stalker_chest() -> Vector3:
	var s: StalkerBase = Game.stalker
	return s.global_position + Vector3.UP * 1.5 if s != null else Vector3.ZERO


## Turns the view toward the stalker's chest until it is within `tolerance_deg` (or `limit_s`).
func aim_at_stalker(limit_s: float = 1.0, tolerance_deg: float = 1.5) -> bool:
	for i: int in roundi(limit_s * 60.0):
		var err: Vector2 = _aim_error(stalker_chest())
		if absf(err.x) <= tolerance_deg and absf(err.y) <= tolerance_deg:
			return true
		var step: float = aim_turn_deg_s * 2.0 * DT
		_turn(clampf(err.x, -step, step), clampf(err.y, -step, step))
		await get_tree().physics_frame
	var left: Vector2 = _aim_error(stalker_chest())
	return absf(left.x) <= tolerance_deg and absf(left.y) <= tolerance_deg


## The angle (degrees) between the view and the direction to the stalker's chest.
func stalker_aim_error_deg() -> float:
	var err: Vector2 = _aim_error(stalker_chest())
	return err.length()


## Faces a direction on the floor plane (yaw only), as a thumb would.
func face_point(point: Vector3, limit_s: float = 1.5) -> void:
	var p: PlayerBase = Game.player
	var flat: Vector3 = Vector3(point.x - p.global_position.x, 0.0, point.z - p.global_position.z)
	if flat.length() < 0.01:
		return
	for i: int in roundi(limit_s * 60.0):
		var err: float = _yaw_error_to_direction(flat.normalized())
		var pitch: float = -_view_pitch_deg()
		if absf(err) <= 1.0 and absf(pitch) <= 2.0:
			return
		var step: float = aim_turn_deg_s * DT
		_turn(clampf(err, -step, step), clampf(pitch, -step, step))
		await get_tree().physics_frame


func _on_sound_played(group: StringName, clip: SfxClip, at: Vector3, loudness: float) -> void:
	var clip_id: String = String(clip.id) if clip != null else "(no clip)"
	var bus: String = String(clip.bus) if clip != null else "-"
	var where: String = _v(at) if at.is_finite() else "2d"
	# Sfx reports every request; the audio runtime's end-state gate may still refuse to start it.
	var runtime: AudioRuntime = Sfx.get_backend() as AudioRuntime
	var blocked: bool = clip != null and runtime != null and not runtime.is_bus_allowed(clip.bus)
	if blocked:
		bus += " (refused by the gate)"
	var stalker_at: Vector3 = Vector3.INF
	if _stalker != null and is_instance_valid(_stalker) and _stalker.is_inside_tree():
		stalker_at = _stalker.global_position
	(
		sounds
		. append(
			{
				"t": clock_s,
				"group": group,
				"clip": clip_id,
				"pos": at,
				"bus": bus,
				"loudness": loudness,
				"blocked": blocked,
				"stalker": stalker_at,
			}
		)
	)
	if _sounds_file != null:
		_sounds_file.store_line(
			"%.2f\t%s\t%s\t%s\t%s\t%.3f" % [clock_s, group, clip_id, where, bus, loudness]
		)


func _on_noise(event: NoiseEvent) -> void:
	var source: String = "-"
	if event.source != null and is_instance_valid(event.source):
		source = String(event.source.name)
	var state: StringName = &""
	if _player != null and is_instance_valid(_player) and event.source == _player:
		state = _player.get_movement_state()
	(
		noises
		. append(
			{
				"t": clock_s,
				"state": state,
				"tag": event.tag,
				"pos": event.position,
				"loudness": event.loudness,
				"source": source,
				"room": event.room_id,
			}
		)
	)
	if _sounds_file != null:
		_sounds_file.store_line(
			(
				"%.2f\tNOISE %s\t-\t%s\t(noise event, %s, from %s)\t%.3f"
				% [clock_s, event.tag, _v(event.position), event.room_id, source, event.loudness]
			)
		)


func _on_game_state(state: StringName, previous: StringName) -> void:
	log_event("game state %s (was %s)" % [state, previous])


func _on_objective(id: StringName, text: String) -> void:
	log_event("objective %s: %s" % [id, text])


func _on_tutorial(id: StringName, text: String) -> void:
	log_event("tutorial %s: %s" % [id, text])


func _on_stalker_state(state: StringName, previous: StringName) -> void:
	var room: StringName = &""
	if _stalker != null and is_instance_valid(_stalker):
		room = Level.room_at(_stalker.global_position)
	log_event("stalker %s (was %s) in %s" % [state, previous, room])


func _on_sub_step(sub_step: StringName) -> void:
	log_event("stalker sub-step %s" % (sub_step if sub_step != &"" else "(none)"))


func _on_player_room(room: StringName, previous: StringName) -> void:
	log_event("player room %s (was %s)" % [room, previous])


func _on_light_state(light: LightBase, state: StringName) -> void:
	log_event("light %s %s" % [light.instance_id, state])


func _on_move_state(state: StringName, previous: StringName) -> void:
	log_event("movement %s (was %s)" % [state, previous])


func _on_player_flag(flag: StringName, value: bool) -> void:
	log_event("player flag %s %s" % [flag, "on" if value else "off"])


func _on_hiding_entered(spot: HidingSpotBase) -> void:
	log_event("hiding: inside %s" % spot.instance_id)


func _on_hiding_exited(spot: HidingSpotBase) -> void:
	log_event("hiding: out of %s" % spot.instance_id)


func _on_gasped(spot: HidingSpotBase) -> void:
	log_event("gasp in %s" % spot.instance_id)


func _on_dark_zone(inside: bool) -> void:
	log_event("dark zone %s" % ("in" if inside else "out"))


func _on_target(target: Interactable) -> void:
	if target == null:
		log_event("target none")
	else:
		log_event('target %s (prompt "%s")' % [target.instance_id, target.get_prompt(_player)])
