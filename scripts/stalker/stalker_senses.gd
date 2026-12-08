class_name StalkerSenses
extends Node
## Hearing, sight, the flashlight-beam rule, "saw you go in", the peek rule and bulb killing
## (tech.md 5.7 Senses; brief 6.2, 6.4, 6.7). Numbers are the root's exports.

signal noise_heard(event: NoiseEvent, perceived: float, clear: bool)
signal player_noticed(cause: StringName)
signal saw_player_hide(spot: HidingSpotBase)

## A gunshot is a noise event whose tag is this group.
@export var gunshot_tag: StringName = &"pistol_shot"
## Raw sensing rate (Hz) and bulb check rate (Hz).
@export var sense_hz: float = 10.0
@export var bulb_hz: float = 4.0
## Height of its chest above its feet: the point the flashlight beam must touch.
@export var chest_height_m: float = 1.4

var halted: bool = false
var last_heard_position: Vector3 = Vector3.ZERO
var has_heard: bool = false
var last_sensed_time_s: float = -INF
var last_los_time_s: float = -INF
var last_seen_position: Vector3 = Vector3.ZERO
## Head -> player eye is clear (and the player is not inside a spot) at the last sense tick.
var has_los: bool = false

var _stalker: Stalker = null
var _sense_left_s: float = 0.0
var _bulb_left_s: float = 0.0
var _sensed: bool = false
var _sensed_distance: float = INF
var _beam_on_body: bool = false
var _notice_s: float = 0.0
var _beam_s: float = 0.0
var _peek_s: float = 0.0
var _entry_spot: HidingSpotBase = null
var _entry_los: bool = false
var _ray: PhysicsRayQueryParameters3D = null


func setup(owner_stalker: Stalker) -> void:
	_stalker = owner_stalker
	_ray = PhysicsRayQueryParameters3D.new()
	_ray.collision_mask = Ids.LAYER_WORLD | Ids.LAYER_DOORS
	_ray.collide_with_areas = false
	_ray.collide_with_bodies = true
	NoiseBus.noise_emitted.connect(_on_noise_emitted)
	Game.player_registered.connect(_connect_player)
	if Game.player != null:
		_connect_player(Game.player)


func halt() -> void:
	halted = true


## A ray from `from` to `to` against world + doors hits nothing. `exclude` = bodies to ignore.
func is_clear(from: Vector3, to: Vector3, exclude: Array[RID] = []) -> bool:
	if not _stalker.is_inside_tree():
		return false
	var space: PhysicsDirectSpaceState3D = _stalker.get_world_3d().direct_space_state
	_ray.from = from
	_ray.to = to
	_ray.exclude = exclude
	return space.intersect_ray(_ray).is_empty()


## Head -> player eye is clear right now.
func can_see_player_line(player: PlayerBase) -> bool:
	return is_clear(_stalker.get_head_position(), player.get_eye_position())


func _physics_process(delta: float) -> void:
	if halted or not Game.is_playing() or _stalker == null:
		return
	var player: PlayerBase = _stalker.brain.get_player()
	_sense_left_s -= delta
	if _sense_left_s <= 0.0:
		_sense_left_s += 1.0 / maxf(sense_hz, 1.0)
		_sense_tick(player)
	_notice_tick(player, delta)
	_peek_tick(player, delta)
	_bulb_left_s -= delta
	if _bulb_left_s <= 0.0:
		_bulb_left_s += 1.0 / maxf(bulb_hz, 1.0)
		_bulb_tick()


func _sense_tick(player: PlayerBase) -> void:
	_sensed = false
	_beam_on_body = false
	has_los = false
	if player == null:
		return
	var now: float = Game.run_time_s
	var spot: HidingSpotBase = player.get_hiding_spot() if player.is_hiding() else null
	var inside: bool = spot != null and is_instance_valid(spot) and spot.get_occupant() == player
	if inside:
		_entry_spot = null
		return
	var line_clear: bool = can_see_player_line(player)
	if line_clear:
		has_los = true
		last_los_time_s = now
		last_seen_position = player.global_position
	# The entry itself (movement state hiding, spot not yet occupied): test (c) of 5.7.
	if spot != null and is_instance_valid(spot):
		if _entry_spot != spot:
			_entry_spot = spot
			_entry_los = false
		if line_clear and _stalker.get_state() == Ids.STALKER_CHASE:
			_entry_los = true
	else:
		_entry_spot = null
	var distance: float = _stalker.global_position.distance_to(player.global_position)
	if line_clear and distance <= _sight_range(player, spot) and _in_field(player.global_position):
		_sensed = true
		_sensed_distance = distance
		last_sensed_time_s = now
	_beam_on_body = _beam_touches(player, spot)


## Brief 6.4 range for the player's light and stance (during an entry: torch off, stance by kind).
func _sight_range(player: PlayerBase, spot: HidingSpotBase) -> float:
	var torch: bool = spot == null and player.get_flag(Ids.PFLAG_FLASHLIGHT_ON)
	if torch:
		return _stalker.sight_flashlight_m
	if Level.is_room_lit(_player_room(player)):
		return _stalker.sight_lit_room_m
	var crouched: bool = player.is_crouched()
	if spot != null:
		crouched = StringName(spot.kind) == Ids.HIDE_UNDER_BED
	return _stalker.sight_dark_crouched_m if crouched else _stalker.sight_dark_standing_m


func _player_room(player: PlayerBase) -> StringName:
	if Level.player_room != &"":
		return Level.player_room
	return Level.room_at(player.global_position)


func _in_field(point: Vector3) -> bool:
	var to_point: Vector3 = point - _stalker.global_position
	to_point.y = 0.0
	if to_point.length_squared() < 0.0001:
		return true
	var angle: float = rad_to_deg(_stalker.get_facing().angle_to(to_point.normalized()))
	return angle <= _stalker.sense_fov_deg * 0.5


func _beam_touches(player: PlayerBase, spot: HidingSpotBase) -> bool:
	if spot != null or not player.get_flag(Ids.PFLAG_FLASHLIGHT_ON):
		return false
	var chest: Vector3 = _stalker.global_position + Vector3.UP * chest_height_m
	var eye: Vector3 = player.get_eye_position()
	if eye.distance_to(chest) > _stalker.beam_range_m:
		return false
	var look: Vector3 = player.get_look_direction()
	if look.length_squared() < 0.0001:
		return false
	var angle: float = rad_to_deg(look.normalized().angle_to((chest - eye).normalized()))
	if angle > _stalker.beam_angle_deg:
		return false
	return is_clear(eye, chest)


func _notice_tick(player: PlayerBase, delta: float) -> void:
	var state: StringName = _stalker.get_state()
	var blocked: bool = (
		player == null
		or _stalker.is_deaf()
		or state == Ids.STALKER_CHASE
		or state == Ids.STALKER_ATTACK
	)
	if blocked:
		_notice_s = 0.0
		_beam_s = 0.0
		return
	var factor: float = 1.0
	if state == Ids.STALKER_INVESTIGATE or state == Ids.STALKER_SEARCH:
		factor = _stalker.notice_alert_factor
	if _beam_on_body:
		_beam_s += delta
		if _beam_s >= _stalker.beam_notice_s:
			_notice(Ids.DEATH_SAW_LIGHT)
			return
	else:
		_beam_s = 0.0
	if not _sensed:
		_notice_s = 0.0
		return
	_notice_s += delta
	var needed: float = _stalker.notice_far_s
	if _sensed_distance <= _stalker.notice_near_m:
		needed = _stalker.notice_near_s
	if _notice_s >= needed * factor:
		_notice(_cause(player))


func _cause(player: PlayerBase) -> StringName:
	if player.get_flag(Ids.PFLAG_FLASHLIGHT_ON) or Level.is_room_lit(_player_room(player)):
		return Ids.DEATH_SAW_LIGHT
	var state: StringName = _stalker.get_state()
	var trail: bool = state == Ids.STALKER_INVESTIGATE or state == Ids.STALKER_SEARCH
	if trail and _stalker.brain.trail_from_noise:
		return Ids.DEATH_HEARD
	return Ids.DEATH_SAW_CLOSE


func _notice(cause: StringName) -> void:
	_notice_s = 0.0
	_beam_s = 0.0
	player_noticed.emit(cause)


## Brief 6.7 peeking: within 6 m, a clear line to the spot, facing within 60 degrees, 0.7 s.
func _peek_tick(player: PlayerBase, delta: float) -> void:
	var spot: HidingSpotBase = _stalker.brain.get_player_spot()
	var state: StringName = _stalker.get_state()
	var watching: bool = (
		state == Ids.STALKER_PATROL
		or state == Ids.STALKER_INVESTIGATE
		or state == Ids.STALKER_SEARCH
	)
	if spot == null or not watching or not player.get_flag(Ids.PFLAG_PEEKING):
		_peek_s = 0.0
		return
	var spot_point: Vector3 = spot.get_peek_transform().origin
	if not _sees_spot(spot, spot_point):
		_peek_s = 0.0
		return
	_peek_s += delta
	if _peek_s >= _stalker.peek_kill_s:
		_peek_s = 0.0
		saw_player_hide.emit(spot)


func _sees_spot(spot: HidingSpotBase, spot_point: Vector3) -> bool:
	var flat: Vector3 = spot_point - _stalker.global_position
	flat.y = 0.0
	if flat.length() > _stalker.peek_kill_range_m:
		return false
	if flat.length_squared() > 0.0001:
		var angle: float = rad_to_deg(_stalker.get_facing().angle_to(flat.normalized()))
		if angle > _stalker.peek_kill_facing_deg:
			return false
	return is_clear(_stalker.get_head_position(), spot_point, _bodies_of(spot))


func _bodies_of(node: Node) -> Array[RID]:
	var result: Array[RID] = []
	for child: Node in node.find_children("*", "CollisionObject3D", true, false):
		result.append((child as CollisionObject3D).get_rid())
	return result


## Brief 6.4: lit bulbs within 4 m horizontally on its own floor start dying (not dormant/breakout).
func _bulb_tick() -> void:
	var state: StringName = _stalker.get_state()
	if state == Ids.STALKER_DORMANT or state == Ids.STALKER_BREAKOUT:
		return
	var here: Vector3 = _stalker.global_position
	var floor_level: int = Level.floor_at(here)
	for light: LightBase in Level.get_lights():
		if not light.is_on() or light.is_dying():
			continue
		var bulb: Vector3 = light.get_bulb_position()
		if Level.floor_at(bulb) != floor_level:
			continue
		if Vector2(bulb.x - here.x, bulb.z - here.z).length() <= _stalker.bulb_kill_radius_m:
			light.start_dying(_stalker.bulb_dying_s)


func _on_noise_emitted(event: NoiseEvent) -> void:
	if halted or _stalker == null or not _stalker.is_inside_tree():
		return
	var multiplier: float = _stalker.by_menace(_stalker.hearing_multiplier)
	var perceived: float = NoiseBus.perceived(event, _stalker.global_position, multiplier)
	if perceived <= 0.0:
		return
	last_heard_position = event.position
	has_heard = true
	if _stalker.is_deaf():
		# Retreat is deaf below 0.85 only: a house-wide noise is heard (and ends it, 6.1).
		if _stalker.get_state() == Ids.STALKER_RETREAT and event.house_wide:
			_stalker.heard_noise.emit(event, perceived)
		return
	var clear: bool = (
		perceived >= _stalker.clear_perceived or event.loudness >= _stalker.clear_loudness
	)
	_stalker.heard_noise.emit(event, perceived)
	noise_heard.emit(event, perceived, clear)


func _connect_player(player: PlayerBase) -> void:
	if player != null and not player.hiding_entered.is_connected(_on_hiding_entered):
		player.hiding_entered.connect(_on_hiding_entered)


## "Saw you go in" (brief 6.7, tech 5.7): evaluated once, when the entry has finished.
func _on_hiding_entered(spot: HidingSpotBase) -> void:
	if halted or _stalker == null or spot == null or not Game.is_playing():
		return
	var state: StringName = _stalker.get_state()
	if _stalker.is_deaf() or _stalker.brain.answering:
		return
	if state == Ids.STALKER_ATTACK:
		return
	var seen: bool = Game.run_time_s - last_sensed_time_s <= _stalker.saw_go_in_window_s
	if not seen:
		var stand: Vector3 = spot.get_exit_position()
		var here: Vector3 = _stalker.global_position
		var flat: float = Vector2(stand.x - here.x, stand.z - here.z).length()
		if flat <= _stalker.saw_go_in_stand_m:
			var above: Vector3 = stand + Vector3.UP * _stalker.saw_go_in_height_m
			seen = is_clear(_stalker.get_head_position(), above)
	if not seen and state == Ids.STALKER_CHASE and _entry_spot == spot:
		seen = _entry_los
	_entry_spot = null
	_entry_los = false
	if seen:
		saw_player_hide.emit(spot)
