extends StalkerState
## Search (brief 6.1, 6.7, S3, S6; tech.md 5.7): prowls the room of the trail - a new room point every
## 3-5 s - and inspects up to N hiding spots of it, nearest first, each once (sub-step `inspect`).
## Found meter while it inspects the player's spot; a gasp in its room is fatal (S3 changes both for
## the first such search). Timer -> patrol. Data keys: room, duration, inspections, priority_spot,
## chase_lost, nest.

enum Phase { MOVE, WAIT, TO_SPOT, INSPECT, LISTEN }

const NEST_SEARCH_PREFIX: String = "nest_search_"

var _phase: Phase = Phase.WAIT
var _room: StringName = &""
var _left_s: float = 0.0
var _move_left_s: float = 0.0
var _phase_left_s: float = 0.0
var _inspections_left: int = 0
var _inspected: Array[Node] = []  # HidingSpotBase (see StalkerBrain.lured_lights)
var _priority: HidingSpotBase = null
var _spot: HidingSpotBase = null
var _meter_s: float = 0.0
var _next_is_spot: bool = false
var _lure: bool = false
var _nest: bool = false
var _nest_points: Array[Node3D] = []
var _nest_index: int = 0
# S3, the breath lesson.
var _s3: bool = false
var _s3_spot: HidingSpotBase = null
var _s3_started: bool = false
var _s3_ended: bool = false
var _resume_phase: Phase = Phase.WAIT


func enter(data: Dictionary) -> void:
	stalker.locomotion.fast_turn = false
	stalker.visual.set_head(&"scan")
	var audio: StalkerAudio = stalker.audio
	audio.set_breath(audio.sfx_breath_move, audio.breath_search_db)
	audio.set_vocal_mode(&"search")
	_inspected.clear()
	_spot = null
	_meter_s = 0.0
	_s3 = false
	_s3_spot = null
	_s3_started = false
	_s3_ended = false
	_nest = bool(data.get("nest", false))
	if bool(data.get("chase_lost", false)):
		audio.vocal(audio.sfx_hiss)
	if _nest:
		_enter_nest()
		return
	_room = data.get("room", &"")
	if _room == &"" and data.has("target"):
		# StalkerBase.force_state data key: the room of the target.
		_room = Level.room_at(data["target"] as Vector3)
	if _room == &"":
		_room = Level.room_at(stalker.global_position)
	_left_s = float(data.get("duration", stalker.by_menace(stalker.search_duration_s)))
	_lure = data.has("duration") and int(data.get("inspections", -1)) == 0
	_inspections_left = int(
		data.get("inspections", roundi(stalker.by_menace(stalker.inspect_count)))
	)
	_priority = data.get("priority_spot") as HidingSpotBase
	if _priority != null and _spot_room(_priority) != _room:
		_priority = null
	_next_is_spot = _priority != null
	_check_s3()
	_next_move()


func exit() -> void:
	_end_inspect()
	stalker.audio.set_vocal_mode(&"")


func tick(delta: float) -> void:
	if _nest:
		_nest_tick(delta)
		return
	_left_s -= delta
	_check_s3()
	_s3_prompt()
	match _phase:
		Phase.INSPECT:
			if _inspect_tick(delta):
				return
		Phase.LISTEN:
			_phase_left_s -= delta
			if _phase_left_s <= 0.0:
				stalker.set_sub_step(&"")
				stalker.visual.set_head(&"scan")
				if _resume_phase == Phase.TO_SPOT and _spot != null and is_instance_valid(_spot):
					_go_to_spot(_spot)
				else:
					_next_move()
				return
		Phase.MOVE, Phase.WAIT:
			_move_left_s -= delta
			if _move_left_s <= 0.0:
				_next_move()
				return
	if _left_s <= 0.0 and _phase != Phase.INSPECT and _phase != Phase.LISTEN:
		_finish()


## A heard noise re-targets it (through investigate). A noise of the spot the player is already
## inside in this room (its gasp, its peek, its exit) is left to on_gasped, the found meter, the peek
## rule and sight; the entry noise of a spot is an ordinary noise (that spot is then inspected first).
func on_noise(event: NoiseEvent, perceived: float, _clear: bool) -> void:
	var source: HidingSpotBase = event.source as HidingSpotBase
	if source != null and _spot_room(source) == _room and source == brain.get_player_spot():
		return
	brain.trail_from_noise = true
	brain.investigate_noise(event, perceived)


func on_gasped(spot: HidingSpotBase) -> void:
	if spot == null or _nest or _spot_room(spot) != _room:
		return
	if _s3 and spot == _s3_spot:
		if _phase == Phase.INSPECT and _spot == spot:
			_kill(spot)
			return
		# S3 (4): not lethal away from the spot: a 2.0 s listen toward it, then on as before.
		_resume_phase = _phase
		stalker.locomotion.stop()
		stalker.audio.set_gait(&"")
		stalker.visual.play(&"listen")
		stalker.locomotion.face_toward(spot.global_position)
		stalker.visual.set_head(&"point", spot.global_position)
		stalker.set_sub_step(&"listen")
		stalker.audio.play_listen(false)
		_phase = Phase.LISTEN
		_phase_left_s = stalker.s3_gasp_listen_s
		return
	_kill(spot)


func on_arrived() -> void:
	if _nest:
		_nest_arrived()
		return
	match _phase:
		Phase.TO_SPOT:
			_start_inspect()
		Phase.MOVE:
			_phase = Phase.WAIT
			stand(&"prowl")
			var audio: StalkerAudio = stalker.audio
			if randf() < audio.joint_on_stop_chance:
				audio.vocal(audio.sfx_joint)


func on_unreachable() -> void:
	if _nest:
		_nest_index += 1
		_nest_go()
		return
	if _phase == Phase.TO_SPOT:
		if _spot != null:
			_inspected.append(_spot)
		_spot = null
		_phase = Phase.WAIT
		_move_left_s = 0.5
	elif _phase == Phase.MOVE:
		_phase = Phase.WAIT


## The S3 search: the first search during which the player is inside a hiding spot of this room.
func _check_s3() -> void:
	if brain.s3_used or _lure or _nest:
		return
	var spot: HidingSpotBase = brain.get_player_spot()
	if spot == null or _spot_room(spot) != _room:
		return
	brain.s3_used = true
	_s3 = true
	_s3_spot = spot
	_priority = spot
	_next_is_spot = true
	if _phase == Phase.MOVE or _phase == Phase.WAIT:
		_move_left_s = 0.0  # the spot is its next move
	_s3_prompt()


## S3 (2): cue and tutorial once it is in the player's room within 6 m of the spot.
func _s3_prompt() -> void:
	if not _s3 or _s3_started or _s3_spot == null:
		return
	if Level.room_at(stalker.global_position) != _room:
		return
	if stalker.global_position.distance_to(_s3_spot.global_position) > stalker.s3_near_m:
		return
	_s3_started = true
	Game.cue(Ids.CUE_S3_LESSON_STARTED)
	Game.request_tutorial(Ids.TUT_HOLD_BREATH)


func _next_move() -> void:
	if _next_is_spot or _priority != null:
		var spot: HidingSpotBase = _pick_spot()
		if spot != null:
			_next_is_spot = false
			_go_to_spot(spot)
			return
	_next_is_spot = _inspections_left > 0
	_wander()


func _wander() -> void:
	_phase = Phase.MOVE
	_move_left_s = randf_range(stalker.search_move_min_s, stalker.search_move_max_s)
	var volume: RoomVolume = Level.get_room(_room)
	var point: Vector3 = stalker.global_position
	if volume != null:
		point = volume.get_random_point()
	var audio: StalkerAudio = stalker.audio
	if randf() < audio.hand_drag_chance:
		audio.vocal(audio.sfx_hand_drag)
	var speed: float = stalker.by_menace(stalker.patrol_speed)
	walk_to(point, speed, &"search", &"prowl", Level.floor_at(point) < 0)


## Priority spot first, then the nearest spot of the room not inspected yet.
func _pick_spot() -> HidingSpotBase:
	if _inspections_left <= 0 and _priority == null:
		return null
	if _priority != null and is_instance_valid(_priority) and not _inspected.has(_priority):
		var first: HidingSpotBase = _priority
		_priority = null
		return first
	_priority = null
	if _inspections_left <= 0:
		return null
	var best: HidingSpotBase = null
	var best_distance: float = INF
	for spot: HidingSpotBase in Level.get_hiding_spots(_room):
		if _inspected.has(spot):
			continue
		var distance: float = stalker.global_position.distance_to(spot.get_inspect_position())
		if distance < best_distance:
			best_distance = distance
			best = spot
	return best


func _go_to_spot(spot: HidingSpotBase) -> void:
	_spot = spot
	_phase = Phase.TO_SPOT
	var speed: float = stalker.by_menace(stalker.patrol_speed)
	var target: Vector3 = spot.get_inspect_position()
	if not walk_to(target, speed, &"search", &"prowl", Level.floor_at(target) < 0):
		return
	if stalker.global_position.distance_to(target) < 0.3:
		_start_inspect()


func _start_inspect() -> void:
	if _spot == null or not is_instance_valid(_spot):
		_phase = Phase.WAIT
		_move_left_s = 0.0
		return
	_phase = Phase.INSPECT
	_inspected.append(_spot)
	_inspections_left -= 1
	_meter_s = 0.0
	_phase_left_s = stalker.by_menace(stalker.inspect_time_s)
	stalker.locomotion.stop()
	stalker.audio.set_gait(&"")
	var under_bed: bool = StringName(_spot.kind) == Ids.HIDE_UNDER_BED
	stalker.visual.play(&"inspect_stand" if under_bed else &"inspect_bend")
	stalker.visual.set_head(&"tilt")
	stalker.locomotion.face_toward(_spot.global_position)
	stalker.set_inspected_spot(_spot)
	stalker.set_sub_step(&"inspect")
	stalker.audio.play_inspect(_spot, _phase_left_s)


## Returns true when the state was left.
func _inspect_tick(delta: float) -> bool:
	_phase_left_s -= delta
	var player: PlayerBase = brain.get_player()
	if _spot != null and player != null and brain.get_player_spot() == _spot:
		var lockout: bool = _s3 and now() - brain.last_gasp_time_s < stalker.s3_gasp_lockout_s
		if not player.get_flag(Ids.PFLAG_HOLDING_BREATH) and not lockout:
			_meter_s += delta
			var needed: float = stalker.found_meter_s
			if _s3 and _spot == _s3_spot:
				needed = stalker.s3_found_meter_s
			if _meter_s >= needed - 0.0001:
				_kill(_spot)
				return true
	if _phase_left_s <= 0.0:
		_end_inspect()
		_next_move()
	return false


func _end_inspect() -> void:
	if _phase != Phase.INSPECT:
		return
	_phase = Phase.WAIT
	_move_left_s = 0.0
	stalker.set_sub_step(&"")
	stalker.set_inspected_spot(null)
	stalker.visual.set_head(&"scan")
	var audio: StalkerAudio = stalker.audio
	audio.end_inspect()
	# sound.md 8.1 inspect: the close breath goes out in 0.8 s, the rattle comes back.
	audio.set_breath(audio.sfx_breath_move, audio.breath_search_db, -1.0, audio.breath_close_out_s)
	if _s3 and _spot == _s3_spot and not _s3_ended:
		_s3_ended = true
		Game.cue(Ids.CUE_S3_LESSON_ENDED)
	_spot = null


## Every hidden kill goes through attack {spot}.
func _kill(spot: HidingSpotBase) -> void:
	if _s3 and spot == _s3_spot and not _s3_ended:
		_s3_ended = true
		Game.cue(Ids.CUE_S3_LESSON_ENDED)
	brain.change_state(Ids.STALKER_ATTACK, {"spot": spot, "cause": Ids.DEATH_HEARD_BREATH})


func _finish() -> void:
	if not _lure and not brain.first_search_done:
		brain.first_search_done = true
		brain.s4_first_pending = true
		brain.s4_until_s = now() + stalker.s4_breathing_room_s
		Game.cue(Ids.CUE_FIRST_SEARCH_ENDED)
		Game.show_objective(&"obj_study")
	brain.change_state(Ids.STALKER_PATROL, {})


func _spot_room(spot: HidingSpotBase) -> StringName:
	return spot.room_id if spot.room_id != &"" else Level.room_at(spot.global_position)


# --- S6: 12 s at the nest, visiting only the nest_search points, no hiding spot ---


func _enter_nest() -> void:
	_left_s = stalker.s6_search_s
	_nest_points = Level.get_points(NEST_SEARCH_PREFIX)
	_nest_index = 0
	_phase = Phase.MOVE
	_nest_go()


func _nest_go() -> void:
	if _nest_points.is_empty():
		_phase = Phase.WAIT
		stand(&"nest_paw")
		return
	var point: Node3D = _nest_points[_nest_index % _nest_points.size()]
	_phase = Phase.MOVE
	stalker.audio.set_vocal_mode(&"search")
	walk_to(
		point.global_position, stalker.by_menace(stalker.patrol_speed), &"search", &"prowl", true
	)


func _nest_arrived() -> void:
	_phase = Phase.WAIT
	_phase_left_s = randf_range(stalker.search_move_min_s, stalker.search_move_max_s) * 0.5
	stand(&"nest_paw")
	stalker.audio.set_vocal_mode(&"nest")


func _nest_tick(delta: float) -> void:
	_left_s -= delta
	if _left_s <= 0.0:
		Game.cue(Ids.CUE_S6_ENDED)
		Game.set_flag(Ids.FLAG_NEST_RETURN_DONE, true)
		brain.nest_active = false
		brain.change_state(Ids.STALKER_PATROL, {"nest_out": true})
		return
	if _phase == Phase.WAIT:
		_phase_left_s -= delta
		if _phase_left_s <= 0.0:
			_nest_index += 1
			_nest_go()
