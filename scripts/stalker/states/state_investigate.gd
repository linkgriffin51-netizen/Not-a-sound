extends StalkerState
## Investigate (brief 6.1, 6.2; tech.md 5.7): walks to the noise position (offset by up to
## (1 - perceived) x 2 m, kept inside the noise's room), or to a lure light, or along the S6 waypoints.
## Arrival -> search; a new heard noise re-targets it at once (no answer here).
## Data keys: target, room, perceived, speed, exact, from_noise, priority_spot, lure, nest.

const OFFSET_TRIES: int = 6

var _room: StringName = &""
var _lure: LightBase = null
var _priority: HidingSpotBase = null
var _nest: bool = false
var _nest_points: Array[Node3D] = []
var _waiting_s: float = -1.0
var _pausing_s: float = -1.0


func enter(data: Dictionary) -> void:
	stalker.locomotion.fast_turn = false
	stalker.audio.set_vocal_mode(&"")
	stalker.visual.set_head(&"fixed")
	_lure = data.get("lure") as LightBase
	_priority = data.get("priority_spot") as HidingSpotBase
	_waiting_s = -1.0
	_pausing_s = -1.0
	_nest = bool(data.get("nest", false))
	if _nest:
		_enter_nest()
		return
	var target: Vector3 = data.get("target", stalker.global_position)
	_room = data.get("room", Level.room_at(target))
	if _room == &"":
		_room = Level.room_at(target)
	if not bool(data.get("exact", false)):
		target = _offset_target(target, float(data.get("perceived", 1.0)))
	var speed: float = float(data.get("speed", stalker.by_menace(stalker.investigate_speed_quiet)))
	var audio: StalkerAudio = stalker.audio
	var alert: bool = speed >= stalker.by_menace(stalker.investigate_speed_alert) - 0.01
	audio.set_breath(
		audio.sfx_breath_move, audio.breath_alert_db if alert else audio.breath_quiet_db
	)
	var allow_cellar: bool = bool(data.get("from_noise", false))
	walk_to(target, speed, brain.gait_for_speed(speed), brain.anim_for_speed(speed), allow_cellar)
	_check_s3()


func tick(delta: float) -> void:
	if _nest:
		_nest_tick(delta)
		return
	_check_s3()


func on_noise(event: NoiseEvent, perceived: float, _clear: bool) -> void:
	brain.trail_from_noise = true
	brain.investigate_noise(event, perceived)


func on_arrived() -> void:
	if _nest:
		_nest_arrived()
		return
	if _lure != null and is_instance_valid(_lure):
		_lure.burst()
		var lure_data: Dictionary = {
			"room": _room,
			"duration": stalker.lure_search_s,
			"inspections": 0,
		}
		brain.change_state(Ids.STALKER_SEARCH, lure_data)
		return
	brain.change_state(Ids.STALKER_SEARCH, {"room": _room, "priority_spot": _priority})


## The target cannot be reached: it searches where it stands.
func on_unreachable() -> void:
	if _nest:
		push_warning("Stalker: an S6 waypoint cannot be reached; skipping it")
		brain.nest_index += 1
		_nest_next()
		return
	var here: StringName = Level.room_at(stalker.global_position)
	brain.change_state(Ids.STALKER_SEARCH, {"room": here})


## S3 (1): when the player is inside a hiding spot of the room it is heading for, it goes straight to
## that spot as soon as it is in that room, not to the noise position.
func _check_s3() -> void:
	if brain.s3_used or _lure != null or _room == &"":
		return
	var spot: HidingSpotBase = brain.get_player_spot()
	if spot == null or _spot_room(spot) != _room:
		return
	if Level.room_at(stalker.global_position) != _room:
		return
	brain.change_state(Ids.STALKER_SEARCH, {"room": _room, "priority_spot": spot})


func _spot_room(spot: HidingSpotBase) -> StringName:
	return spot.room_id if spot.room_id != &"" else Level.room_at(spot.global_position)


## Brief 6.2 accuracy: a random offset of up to (1 - perceived) x 2 m that stays in the room.
func _offset_target(target: Vector3, perceived: float) -> Vector3:
	var radius: float = clampf(1.0 - perceived, 0.0, 1.0) * stalker.noise_accuracy_m
	if radius <= 0.01:
		return target
	for i: int in OFFSET_TRIES:
		var angle: float = randf() * TAU
		var distance: float = randf() * radius
		var candidate: Vector3 = target + Vector3(cos(angle), 0.0, sin(angle)) * distance
		if _room == &"" or Level.room_at(candidate) == _room:
			return candidate
	return target


# --- S6, the nest return (tech.md 5.7) ---


func _enter_nest() -> void:
	_nest_points = brain.get_nest_waypoints()
	brain.trail_from_noise = false
	var audio: StalkerAudio = stalker.audio
	audio.set_breath(audio.sfx_breath_move, audio.breath_quiet_db)
	_nest_next()


func _nest_next() -> void:
	if brain.nest_index >= _nest_points.size():
		brain.change_state(Ids.STALKER_SEARCH, {"nest": true})
		return
	var point: Node3D = _nest_points[brain.nest_index]
	walk_to(point.global_position, stalker.s6_speed, &"investigate", &"walk", true)


func _nest_arrived() -> void:
	if brain.nest_index == 0 and not brain.nest_pause_done:
		stand(&"listen")
		var point: Node3D = _nest_points[0]
		stalker.locomotion.face_direction(-point.global_basis.z)
		_waiting_s = maxf(brain.crowbar_time_s + stalker.s6_min_delay_s - now(), 0.0)
		return
	brain.nest_index += 1
	_nest_next()


func _nest_tick(delta: float) -> void:
	if _waiting_s >= 0.0:
		_waiting_s -= delta
		if _waiting_s <= 0.0:
			_waiting_s = -1.0
			_pausing_s = stalker.s6_pause_s
			Game.cue(Ids.CUE_S6_STAIR_PAUSE)
			stalker.audio.silence(stalker.s6_pause_s)
		return
	if _pausing_s >= 0.0:
		_pausing_s -= delta
		if _pausing_s <= 0.0:
			_pausing_s = -1.0
			brain.nest_pause_done = true
			brain.nest_index = 1
			var audio: StalkerAudio = stalker.audio
			audio.set_breath(audio.sfx_breath_move, audio.breath_quiet_db)
			_nest_next()
