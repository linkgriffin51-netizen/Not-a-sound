extends StalkerState
## Patrol (brief 6.1, 6.5, S4, S7; tech.md 5.7): walks between patrol points chosen by the menace
## rules, pausing at each facing the marker's -Z. A faint noise: `listen` 2.0 s, a second heard noise
## within 6 s -> investigate; a clear one -> investigate. A door_front noise that would send it to
## investigate is answered first (S7). A light switched on lures it (not under the S6 order).

enum Phase { WALK, PAUSE, LISTEN, ANSWER, ROUTE }

const PATROL_PREFIX: String = "patrol_"
## How many destinations it tries before it just pauses where it is.
const MAX_TRIES: int = 6

var _phase: Phase = Phase.WALK
var _left_s: float = 0.0
var _target_point: Node3D = null
var _last_faint_s: float = -INF
var _answer_event: NoiseEvent = null
var _answer_perceived: float = 0.0
var _tries: int = 0
var _route: Array[Node3D] = []


func enter(data: Dictionary) -> void:
	stalker.locomotion.fast_turn = false
	stalker.audio.stop_breath()
	stalker.audio.set_vocal_mode(&"patrol")
	_last_faint_s = -INF
	_answer_event = null
	_tries = 0
	brain.horseshoe_index = -1
	if bool(data.get("from_retreat", false)):
		stalker.audio.vocal(stalker.audio.sfx_click)
	if brain.nest_pending and bool(Game.get_flag(Ids.FLAG_NEST_RETURN_DONE)):
		brain.nest_pending = false  # S6 is once per run
	if brain.nest_pending:
		brain.start_nest_order()
		return
	if brain.nest_active:
		brain.change_state(Ids.STALKER_INVESTIGATE, {"nest": true})
		return
	if bool(data.get("nest_out", false)):
		_route = brain.get_nest_waypoints()
		_route.reverse()
		_phase = Phase.ROUTE
		_next_route_point()
		return
	_pick_next()


func exit() -> void:
	brain.answering = false


## Debug / tests: stops and pauses where it stands for `seconds`, then patrols on.
func pause_here(seconds: float) -> void:
	_phase = Phase.PAUSE
	_left_s = seconds
	_target_point = null
	stand(&"stand")


func tick(delta: float) -> void:
	match _phase:
		Phase.PAUSE:
			_left_s -= delta
			if _left_s <= 0.0:
				_pick_next()
		Phase.LISTEN:
			_left_s -= delta
			if _left_s <= 0.0:
				stalker.set_sub_step(&"")
				_resume()
		Phase.ANSWER:
			_left_s -= delta
			if _left_s <= 0.0:
				brain.answering = false
				brain.trail_from_noise = true
				brain.investigate_noise(_answer_event, _answer_perceived)


func on_noise(event: NoiseEvent, perceived: float, clear: bool) -> void:
	if _phase == Phase.ANSWER:
		# Further door noises do not restart the answer; the loudest decides the speed.
		if event.loudness > _answer_event.loudness and brain.is_door_front_event(event):
			_answer_event = event
			_answer_perceived = perceived
		return
	var second: bool = now() - _last_faint_s <= stalker.second_noise_window_s
	if clear or second:
		if brain.is_door_front_event(event):
			_start_answer(event, perceived)
			return
		brain.trail_from_noise = true
		brain.investigate_noise(event, perceived)
		return
	_last_faint_s = now()
	_start_listen(event.position)


func on_light_on(light: LightBase) -> void:
	if brain.nest_active or _phase == Phase.ANSWER or _phase == Phase.ROUTE:
		return
	if brain.lured_lights.has(light):
		return
	brain.lured_lights.append(light)
	brain.trail_from_noise = false
	var target: Vector3 = light.get_bulb_position()
	var data: Dictionary = {
		"target": target,
		"room": light.room_id if light.room_id != &"" else Level.room_at(target),
		"perceived": 1.0,
		"exact": true,
		"speed": stalker.by_menace(stalker.investigate_speed_quiet),
		"lure": light,
	}
	brain.change_state(Ids.STALKER_INVESTIGATE, data)


func on_arrived() -> void:
	if _phase == Phase.ROUTE:
		_next_route_point()
		return
	if _phase != Phase.WALK:
		return
	_tries = 0
	_phase = Phase.PAUSE
	_left_s = randf_range(
		stalker.by_menace(stalker.patrol_pause_min_s), stalker.by_menace(stalker.patrol_pause_max_s)
	)
	stand(&"stand")
	stalker.visual.set_head(&"scan")
	if _target_point != null:
		stalker.locomotion.face_direction(-_target_point.global_basis.z)


func on_unreachable() -> void:
	if _phase == Phase.ROUTE:
		_route.clear()
		_phase = Phase.WALK
		_pick_next()
		return
	if _phase != Phase.WALK:
		return
	_tries += 1
	if _tries >= MAX_TRIES:
		_tries = 0
		_phase = Phase.PAUSE
		_left_s = stalker.by_menace(stalker.patrol_pause_max_s)
		stand(&"stand")
		return
	_pick_next()


func _start_listen(point: Vector3) -> void:
	_phase = Phase.LISTEN
	_left_s = stalker.listen_s
	stand(&"listen")
	stalker.locomotion.face_toward(point)
	stalker.visual.set_head(&"point", point)
	stalker.set_sub_step(&"listen")
	stalker.audio.play_listen(false)


## S7: stops where it is, faces door_front and holds `listen` for answer_s.
func _start_answer(event: NoiseEvent, perceived: float) -> void:
	_phase = Phase.ANSWER
	_left_s = stalker.answer_s
	_answer_event = event
	_answer_perceived = perceived
	brain.answering = true
	stand(&"listen")
	var door: DoorBase = Level.get_by_id(StalkerBrain.DOOR_FRONT_ID) as DoorBase
	var point: Vector3 = event.position if door == null else door.get_doorway_position()
	stalker.locomotion.face_toward(point)
	stalker.visual.set_head(&"point", point)
	stalker.set_sub_step(&"listen")
	stalker.audio.play_listen(true)


## After a listen: back to the destination it was walking to (or a new one).
func _resume() -> void:
	stalker.visual.set_head(&"scan")
	if _target_point != null and is_instance_valid(_target_point):
		_phase = Phase.WALK
		_walk_to_point(_target_point)
		return
	_pick_next()


func _walk_to_point(point: Node3D) -> void:
	var speed: float = stalker.by_menace(stalker.patrol_speed)
	walk_to(point.global_position, speed, &"patrol", &"walk")


func _pick_next() -> void:
	_phase = Phase.WALK
	stalker.visual.set_head(&"scan")
	var point: Node3D = choose_destination()
	if point == null:
		_phase = Phase.PAUSE
		_left_s = stalker.by_menace(stalker.patrol_pause_max_s)
		stand(&"stand")
		return
	_target_point = point
	brain.last_patrol_point = point
	brain.patrol_count += 1
	_walk_to_point(point)


## S6, the way out: the waypoints in reverse, then the ordinary patrol.
func _next_route_point() -> void:
	if _route.is_empty():
		_phase = Phase.WALK
		_pick_next()
		return
	var point: Node3D = _route.pop_front()
	var speed: float = stalker.s6_speed
	walk_to(
		point.global_position, speed, brain.gait_for_speed(speed), brain.anim_for_speed(speed), true
	)


## The patrol destination by the menace rules of brief 6.5, S4 and "staying close" (tech.md 5.7).
func choose_destination() -> Node3D:
	var player: PlayerBase = brain.get_player()
	var candidates: Array[Node3D] = ground_points()
	if candidates.is_empty():
		return null
	if brain.s4_first_pending and player != null:
		brain.s4_first_pending = false
		return _farthest_from(candidates, player.global_position)
	candidates = _s4_kept(candidates, player)
	if candidates.is_empty():
		return null
	var menace: int = stalker.menace_index()
	if menace >= 3:
		var next: Node3D = _horseshoe_next()
		if next != null:
			return next
		menace = 2
	var special: Node3D = _near_player_choice(candidates, player, menace)
	return special if special != null else _random_far(candidates)


## S4: for s4_breathing_room_s after the first search, nothing within s4_keep_away_m of the player.
func _s4_kept(candidates: Array[Node3D], player: PlayerBase) -> Array[Node3D]:
	if player == null or now() >= brain.s4_until_s:
		return candidates
	var kept: Array[Node3D] = []
	for point: Node3D in candidates:
		if point.global_position.distance_to(player.global_position) > stalker.s4_keep_away_m:
			kept.append(point)
	return kept


## "Staying close" (menace 1-2), then the menace-2 rule (every second destination); else null.
func _near_player_choice(candidates: Array[Node3D], player: PlayerBase, menace: int) -> Node3D:
	if player == null:
		return null
	var close_after: float = stalker.by_menace(stalker.stay_close_after_s)
	if close_after > 0.0 and now() - brain.last_near_time_s >= close_after:
		var close: Node3D = _point_next_to_player(candidates, player)
		if close != null:
			brain.last_near_time_s = now()
			return close
	if menace == 2 and brain.patrol_count % 2 == 1:
		return _nearest_to_player_room(candidates, player)
	return null


## Ground-floor patrol points: never a cellar point, never foyer at menace 3, study only if reachable.
func ground_points() -> Array[Node3D]:
	var result: Array[Node3D] = []
	var own_room: StringName = Level.room_at(stalker.global_position)
	var menace_three: bool = stalker.menace_index() >= 3
	for point: Node3D in Level.get_points(PATROL_PREFIX):
		var where: Vector3 = point.global_position
		if Level.floor_at(where) < 0:
			continue
		var room: StringName = Level.room_at(where)
		if room == Ids.ROOM_CELLAR or room == Ids.ROOM_CELLAR_STAIRS:
			continue
		if menace_three and room == Ids.ROOM_FOYER:
			continue
		if not Level.can_stalker_reach(own_room, room):
			continue
		result.append(point)
	return result


func _random_far(candidates: Array[Node3D]) -> Node3D:
	var shuffled: Array[Node3D] = candidates.duplicate()
	shuffled.shuffle()
	var here: Vector3 = stalker.global_position
	var fallback: Node3D = null
	for point: Node3D in shuffled:
		if point == brain.last_patrol_point and shuffled.size() > 1:
			continue
		var straight: float = here.distance_to(point.global_position)
		if straight >= stalker.patrol_min_path_m:
			return point
		var length: float = stalker.locomotion.path_length(here, point.global_position)
		if is_finite(length) and length >= stalker.patrol_min_path_m:
			return point
		if fallback == null:
			fallback = point
	return fallback


func _farthest_from(candidates: Array[Node3D], where: Vector3) -> Node3D:
	var best: Node3D = null
	var best_distance: float = -1.0
	for point: Node3D in candidates:
		var length: float = stalker.locomotion.path_length(where, point.global_position)
		if not is_finite(length):
			length = where.distance_to(point.global_position)
		if length > best_distance:
			best_distance = length
			best = point
	return best


## Menace 2: the point nearest the player's room (a point in it, else the nearest to the player).
func _nearest_to_player_room(candidates: Array[Node3D], player: PlayerBase) -> Node3D:
	var room: StringName = Level.room_at(player.global_position)
	var best: Node3D = null
	var best_distance: float = INF
	for point: Node3D in candidates:
		var distance: float = point.global_position.distance_to(player.global_position)
		if Level.room_at(point.global_position) == room:
			distance -= 1000.0
		if distance < best_distance:
			best_distance = distance
			best = point
	return best


## "Staying close": a point in a room adjacent to the player's.
func _point_next_to_player(candidates: Array[Node3D], player: PlayerBase) -> Node3D:
	var adjacent: Array[StringName] = Level.get_adjacent_rooms(
		Level.room_at(player.global_position)
	)
	var options: Array[Node3D] = []
	for point: Node3D in candidates:
		if adjacent.has(Level.room_at(point.global_position)):
			options.append(point)
	if options.is_empty():
		return null
	return options.pick_random()


## Menace 3: the horseshoe end to end and back, joining at the listed point nearest by path.
func _horseshoe_next() -> Node3D:
	var points: Array[Node3D] = []
	for id: StringName in stalker.horseshoe_points:
		var point: Node3D = Level.get_point(id)
		if point != null and Level.room_at(point.global_position) != Ids.ROOM_FOYER:
			points.append(point)
	if points.is_empty():
		push_warning("Stalker: horseshoe_points is empty; using the menace-2 rule")
		return null
	if points.size() == 1:
		brain.horseshoe_index = 0
		return points[0]
	if brain.horseshoe_index < 0 or brain.horseshoe_index >= points.size():
		var here: Vector3 = stalker.global_position
		var best_distance: float = INF
		for i: int in points.size():
			var length: float = stalker.locomotion.path_length(here, points[i].global_position)
			if not is_finite(length):
				length = here.distance_to(points[i].global_position) + 1000.0
			if length < best_distance:
				best_distance = length
				brain.horseshoe_index = i
		if brain.horseshoe_index == 0:
			brain.horseshoe_step = 1
		elif brain.horseshoe_index == points.size() - 1:
			brain.horseshoe_step = -1
		return points[brain.horseshoe_index]
	var next: int = brain.horseshoe_index + brain.horseshoe_step
	if next < 0 or next >= points.size():
		brain.horseshoe_step = -brain.horseshoe_step
		next = brain.horseshoe_index + brain.horseshoe_step
	brain.horseshoe_index = next
	return points[next]
