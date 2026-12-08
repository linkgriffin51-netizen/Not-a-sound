extends RefCounted
## Part two of the stalker acceptance test (tech.md 10.5, items 9-16), driven by test_stalker.gd
## and split out of it for gdlint's 1000-line limit (not a scene; loaded by path). `t` is the test
## scene's root: its helpers spawn the stalker, reset the mini level and record cues and sounds.

var t: Node = null  # test_stalker.gd


func _init(test: Node) -> void:
	t = test


func run_all() -> void:
	await _item_9()
	await _item_10()
	await _item_11()
	await _item_12()
	await _item_12_later()
	await _item_12_cut()
	await _item_13()
	await _item_14()
	await _item_15()
	await _item_16()


func _check(condition: bool, label: String) -> void:
	t.check(condition, label)


func _eq(actual: Variant, expected: Variant, label: String) -> void:
	t.check_eq(actual, expected, label)


func _near(actual: float, expected: float, tolerance: float, label: String) -> void:
	t.check_near(actual, expected, tolerance, label)


func _state() -> StringName:
	return t.state()


func _clock() -> float:
	return t.clock()


func _player() -> PlayerBase:
	return t.player


func _until(condition: Callable, max_s: float) -> bool:
	return await t.wait_until(condition, max_s)


## Path length on the test map (no rate limit: the test's own measure).
func _path_length(s: Stalker, from: Vector3, to: Vector3) -> float:
	var map: RID = s.get_world_3d().navigation_map
	var start: Vector3 = NavigationServer3D.map_get_closest_point(map, from)
	var end: Vector3 = NavigationServer3D.map_get_closest_point(map, to)
	var path: PackedVector3Array = NavigationServer3D.map_get_path(map, start, end, true)
	var total: float = 0.0
	for i: int in range(1, path.size()):
		total += path[i - 1].distance_to(path[i])
	return total


func _yaw_toward(from: Vector3, to: Vector3) -> float:
	var d: Vector3 = to - from
	return rad_to_deg(atan2(-d.x, -d.z))


# --- 9. Gunshots: stagger, retreat ---


func _item_9() -> void:
	var stay: PackedFloat32Array = PackedFloat32Array([3.0, 2.0, 1.5, 1.0])
	var s: Stalker = t.spawn(Vector3(8.0, 0.0, 3.0), -90.0, &"", 1, {"retreat_stay_s": stay})
	t.place_player(Vector3(9.0, 0.0, 3.0), 90.0)
	await t.wait_frames(2)
	s.force_state(Ids.STALKER_ATTACK)
	await t.wait_s(0.3)
	_check(s.apply_hit(_player().get_eye_position()), "9 a hit during attack lands")
	_eq(_state(), Ids.STALKER_STAGGER, "9 -> stagger")
	var stagger_t: float = _clock()
	await t.wait_s(0.6)
	_eq(Game.state, Ids.STATE_PLAYING, "9 the kill is cancelled")
	await _until(func() -> bool: return _state() == Ids.STALKER_RETREAT, 3.0)
	_near(_clock() - stagger_t, 2.5, 0.05, "9 stagger lasts 2.5 s")
	var farthest: StringName = &""
	var best: float = -1.0
	for id: StringName in [&"retreat_point_1", &"retreat_point_2", &"retreat_point_3"]:
		var length: float = _path_length(s, _player().global_position, t.point(id))
		if length > best:
			best = length
			farthest = id
	var goal: Vector3 = s.locomotion.get_target()
	_check(t.flat_distance(goal, t.point(farthest)) <= 0.4, "9 retreats to the farthest point")
	_near(s.locomotion.speed, 5.5, 0.001, "9 at 5.5 m/s")
	_check(not s.apply_hit(_player().get_eye_position()), "9 apply_hit in retreat returns false")
	_eq(s.get_hit_count(), 1, "9 the wasted hit is not counted")
	await _until(func() -> bool: return not s.locomotion.is_moving(), 12.0)
	var arrived_t: float = _clock()
	_eq(_state(), Ids.STALKER_RETREAT, "9 waits at the retreat point")
	await _until(func() -> bool: return _state() == Ids.STALKER_PATROL, 6.0)
	_eq(_state(), Ids.STALKER_PATROL, "9 back to patrol")
	_near(_clock() - arrived_t, 3.0, 0.1, "9 stays the first-hit time (shortened to 3 s)")
	_eq(t.sound_count("stalker_click", _clock() - 0.02), 1, "9 one click on the way back")
	# A house-wide noise while fleeing ends it at once: investigate at alert speed.
	s = t.spawn(Vector3(8.0, 0.0, 3.0), -90.0, &"", 1, {"retreat_stay_s": stay})
	await t.wait_frames(2)
	s.force_state(Ids.STALKER_RETREAT)
	await t.wait_s(0.5)
	t.noise(Vector3(3.0, 0.0, 3.0), 0.9)
	_eq(_state(), Ids.STALKER_INVESTIGATE, "9 house-wide noise while fleeing -> investigate")
	_near(s.locomotion.speed, 3.4, 0.001, "9 at alert speed")
	# Waiting at the point: a gunshot ends it, at chase speed.
	s = t.spawn(t.point(&"retreat_point_1"), 0.0, &"", 1, {"retreat_stay_s": stay})
	await t.wait_frames(2)
	s.force_state(Ids.STALKER_RETREAT)
	await _until(func() -> bool: return not s.locomotion.is_moving(), 12.0)
	await t.wait_s(0.5)
	t.noise(Vector3(12.0, 0.0, 3.0), 1.0, null, &"pistol_shot")
	_eq(_state(), Ids.STALKER_INVESTIGATE, "9 gunshot while waiting -> investigate")
	_near(s.locomotion.speed, 4.2, 0.001, "9 a gunshot at chase speed")
	# A door_front board (0.90) during stagger: investigate the door straight after it.
	s = t.spawn(Vector3(18.0, 0.0, 3.0), -90.0, &"")
	await t.wait_frames(2)
	var states: Array[StringName] = []
	s.state_changed.connect(
		func(new_state: StringName, _old: StringName) -> void: states.append(new_state)
	)
	s.force_state(Ids.STALKER_STAGGER)
	var start: float = _clock()
	await t.wait_s(1.0)
	t.noise(t.door_front.global_position, 0.9, t.door_front, &"board_free")
	_eq(_state(), Ids.STALKER_STAGGER, "9 deaf during the stagger")
	await _until(func() -> bool: return _state() != Ids.STALKER_STAGGER, 3.0)
	_near(_clock() - start, 2.5, 0.05, "9 after the full stagger")
	_eq(_state(), Ids.STALKER_INVESTIGATE, "9 board -> investigate the door")
	_check(not states.has(Ids.STALKER_RETREAT), "9 no retreat")
	_check(
		t.flat_distance(s.locomotion.get_target(), t.door_front.global_position) <= 2.1,
		"9 at the door"
	)
	_near(s.locomotion.speed, 3.4, 0.001, "9 at alert speed (board)")
	_eq(s.get_sub_step(), &"", "9 no answer")


# --- 10. Bulbs and the light lure ---


func _item_10() -> void:
	var s: Stalker = t.spawn(Vector3(2.0, 0.0, 3.0), -90.0, &"")
	await t.wait_frames(2)
	t.light_kitchen.switch_to(true)
	t.light_stairs.switch_to(true)
	s.force_state(Ids.STALKER_PATROL)
	t.hold_patrol()
	await t.wait_s(0.4)
	_check(t.light_kitchen.is_dying(), "10 lit bulb within 4 m on its floor: start_dying")
	_check(t.light_stairs.is_on() and not t.light_stairs.is_dying(), "10 other floor: not dying")
	await t.wait_s(1.6)
	_eq(t.light_kitchen.get_state(), Ids.LIGHT_BURST, "10 bursts 1.5 s later")
	_check(t.light_stairs.is_on(), "10 the other-floor bulb stays on")
	# The lure.
	s = t.spawn(Vector3(3.0, 0.0, 1.5), 0.0, &"")
	await t.wait_frames(2)
	s.force_state(Ids.STALKER_PATROL)
	t.hold_patrol()
	await t.wait_frames(2)
	t.light_living.switch_to(true)
	_eq(_state(), Ids.STALKER_INVESTIGATE, "10 light on during patrol -> investigate")
	var goal: Vector3 = s.locomotion.get_target()
	_eq(Level.room_at(goal), Ids.ROOM_LIVING_ROOM, "10 to that room")
	var inspected: Array[bool] = [false]
	s.sub_step_changed.connect(
		func(sub: StringName) -> void:
			if sub == &"inspect":
				inspected[0] = true
	)
	await _until(func() -> bool: return _state() == Ids.STALKER_SEARCH, 20.0)
	var search_t: float = _clock()
	_eq(_state(), Ids.STALKER_SEARCH, "10 arrives and searches")
	_eq(t.light_living.get_state(), Ids.LIGHT_BURST, "10 the lure bulb ends burst")
	await _until(func() -> bool: return _state() == Ids.STALKER_PATROL, 10.0)
	_near(_clock() - search_t, 8.0, 0.1, "10 an 8 s search")
	_check(not inspected[0], "10 without inspections")


# --- 11. Saw you go in ---


func _hidden_kill(label: String) -> void:
	var torn: Array[float] = [-1.0]
	t.spot.tear_started.connect(func() -> void: torn[0] = _clock(), CONNECT_ONE_SHOT)
	_eq(_state(), Ids.STALKER_ATTACK, label + ": attack {spot}")
	_check(t.stalker.get_inspected_spot() == null, label + ": not an inspection")
	await _until(func() -> bool: return torn[0] >= 0.0, 4.0)
	_check(torn[0] >= 0.0, label + ": tear_open()")
	await _until(func() -> bool: return Game.state == Ids.STATE_DEAD, 2.0)
	_near(_clock() - torn[0], 1.0, 0.05, label + ": death 1.0 s after tear_open")
	_eq(Game.death_cause, Ids.DEATH_SAW_HIDING, label + ": cause saw_hiding")


func _item_11() -> void:
	var stand: Vector3 = t.spot.get_exit_position()
	# (a) sensed within the last 1.5 s (torch on), far from the stand point, not chasing.
	var at: Vector3 = Vector3(17.0, 0.0, 1.0)
	t.spawn(at, _yaw_toward(at, stand), Ids.STALKER_PATROL)
	await t.wait_frames(2)
	t.hold_patrol()
	t.place_player(stand, 0.0, false, true)
	await t.wait_s(0.2)
	_check(Game.run_time_s - t.stalker.senses.last_sensed_time_s < 0.2, "11a it sensed the player")
	t.begin_hide(t.spot)
	await t.wait_s(0.25)
	_eq(_state(), Ids.STALKER_PATROL, "11a not noticed")
	t.finish_hide(t.spot)
	await _hidden_kill("11a")
	# (b) within 3 m of the stand point with a clear ray, facing away.
	t.spawn(Vector3(19.0, 0.0, 2.2), 0.0, Ids.STALKER_PATROL)
	await t.wait_frames(2)
	t.hold_patrol()
	t.place_player(stand, 0.0)
	t.begin_hide(t.spot)
	await t.wait_s(0.3)
	_check(Game.run_time_s - t.stalker.senses.last_sensed_time_s > 1.5, "11b never sensed")
	t.finish_hide(t.spot)
	await _hidden_kill("11b")
	# (c) chase with a line of sight during the entry (too far to sense, > 3 m from the stand point).
	var s: Stalker = t.spawn(Vector3(19.0, 0.0, 0.2), 0.0, &"")
	t.place_player(stand, 0.0)
	await t.wait_frames(2)
	s.force_state(Ids.STALKER_CHASE)
	t.begin_hide(t.spot)
	await t.wait_s(0.2)
	_check(Game.run_time_s - s.senses.last_sensed_time_s > 1.5, "11c never sensed")
	_check(t.flat_distance(s.global_position, stand) > 3.0, "11c more than 3 m away")
	t.finish_hide(t.spot)
	await _hidden_kill("11c")
	# None of them: not found on entry.
	t.spawn(Vector3(17.0, 0.0, 0.5), 0.0, Ids.STALKER_PATROL)
	await t.wait_frames(2)
	t.hold_patrol()
	t.place_player(stand, 0.0)
	t.begin_hide(t.spot)
	await t.wait_s(0.3)
	t.finish_hide(t.spot)
	var found: bool = await _until(func() -> bool: return _state() != Ids.STALKER_PATROL, 1.5)
	_check(not found, "11 none true: not found on entry")
	_eq(Game.state, Ids.STATE_PLAYING, "11 none true: alive")


# --- 12. S3, the breath lesson ---


## Hidden in the closet, unseen; the stalker (in the hallway) starts a search of the living room.
func _s3_start(overrides: Dictionary = {}) -> Stalker:
	var s: Stalker = t.spawn(Vector3(13.0, 0.0, 3.0), -90.0, &"", 1, overrides)
	await t.wait_frames(2)
	t.door_living.set_state(Ids.DOOR_OPEN)
	t.hide_now(t.spot)
	s.force_state(Ids.STALKER_SEARCH, {"room": Ids.ROOM_LIVING_ROOM})
	return s


func _item_12() -> void:
	var lesson: Array = [-1.0, Vector3.ZERO, -1]
	var on_cue: Callable = func(id: StringName) -> void:
		if id == Ids.CUE_S3_LESSON_STARTED and float(lesson[0]) < 0.0:
			lesson[0] = _clock()
			lesson[1] = t.stalker.global_position
			lesson[2] = t.tutorials.size()
	Game.cue_fired.connect(on_cue)
	var s: Stalker = await _s3_start(
		{"search_duration_s": PackedFloat32Array([0.0, 8.0, 8.0, 8.0])}
	)
	var t0: float = _clock()
	await _until(func() -> bool: return s.get_sub_step() == &"inspect", 10.0)
	var inspect_t: float = _clock()
	_check(s.get_inspected_spot() == t.spot, "12 the player's spot is inspected first")
	_check(float(lesson[0]) >= t0, "12 s3_lesson_started fired")
	_eq(Level.room_at(lesson[1]), Ids.ROOM_LIVING_ROOM, "12 cue when it is in the player's room")
	var d: float = (lesson[1] as Vector3).distance_to(t.spot.global_position)
	_check(d <= 6.05, "12 cue within 6 m (%.2f)" % d)
	_check(int(lesson[2]) > 0 and t.tutorials.has(Ids.TUT_HOLD_BREATH), "12 tut_hold_breath")
	await t.wait_s(1.9 - (_clock() - inspect_t))
	_eq(Game.state, Ids.STATE_PLAYING, "12 1.9 s without holding does not kill")
	_player().set_flag(Ids.PFLAG_HOLDING_BREATH, true)
	var ended: Array[float] = t.cue_times(Ids.CUE_S3_LESSON_ENDED, t0)
	await _until(func() -> bool: return s.get_sub_step() != &"inspect", 3.0)
	_near(_clock() - inspect_t, 3.0, 0.05, "12 the inspection lasts its 3 s")
	ended = t.cue_times(Ids.CUE_S3_LESSON_ENDED, t0)
	_eq(ended.size(), 1, "12 s3_lesson_ended when it ends")
	_eq(Game.state, Ids.STATE_PLAYING, "12 holding: it leaves")
	await _until(func() -> bool: return _state() == Ids.STALKER_PATROL, 10.0)
	_eq(t.cue_times(Ids.CUE_FIRST_SEARCH_ENDED, t0).size(), 1, "12 later first_search_ended")
	_eq(Game.current_objective, &"obj_study", "12 obj_study")
	# A later search: the normal 1.0 s meter.
	_player().set_flag(Ids.PFLAG_HOLDING_BREATH, false)
	var data: Dictionary = {"room": Ids.ROOM_LIVING_ROOM, "priority_spot": t.spot}
	s.force_state(Ids.STALKER_SEARCH, data)
	await _until(func() -> bool: return s.get_sub_step() == &"inspect", 10.0)
	inspect_t = _clock()
	await _until(func() -> bool: return _state() == Ids.STALKER_ATTACK, 3.0)
	_near(_clock() - inspect_t, 1.0, 0.05, "12 later search: meter 1.0 s")
	await _until(func() -> bool: return Game.state == Ids.STATE_DEAD, 4.0)
	_eq(Game.death_cause, Ids.DEATH_HEARD_BREATH, "12 later search: heard_breath")
	# 2.1 s without holding kills in the S3 inspection.
	s = await _s3_start()
	await _until(func() -> bool: return s.get_sub_step() == &"inspect", 10.0)
	inspect_t = _clock()
	await _until(func() -> bool: return _state() == Ids.STALKER_ATTACK, 3.0)
	_near(_clock() - inspect_t, 2.0, 0.05, "12 S3 meter: 2.0 s (2.1 s kills)")
	await _until(func() -> bool: return Game.state == Ids.STATE_DEAD, 4.0)
	_eq(Game.death_cause, Ids.DEATH_HEARD_BREATH, "12 S3: heard_breath")
	# A gasp while it is not at the spot: a 2 s listen, not a kill.
	lesson[0] = -1.0
	s = await _s3_start()
	t0 = _clock()
	await _until(func() -> bool: return float(lesson[0]) >= t0, 6.0)
	_check(s.get_sub_step() != &"inspect", "12 (not at the spot yet)")
	var gasp_t: float = _clock()
	t.noise(_player().get_eye_position(), 0.35, t.spot, &"breath_gasp")
	_player().gasped.emit(t.spot)
	_player().set_flag(Ids.PFLAG_HOLDING_BREATH, true)
	_eq(s.get_sub_step(), &"listen", "12 gasp away from the spot -> listen")
	await _until(func() -> bool: return s.get_sub_step() != &"listen", 3.0)
	_near(_clock() - gasp_t, 2.0, 0.05, "12 the listen lasts 2.0 s")
	_eq(Game.state, Ids.STATE_PLAYING, "12 the gasp did not kill")
	_eq(_state(), Ids.STALKER_SEARCH, "12 it carries on searching")
	await _until(func() -> bool: return s.get_sub_step() == &"inspect", 6.0)
	_check(s.get_inspected_spot() == t.spot, "12 then inspects the spot")
	await t.wait_s(3.2)
	_eq(Game.state, Ids.STATE_PLAYING, "12 holding through it: alive")
	Game.cue_fired.disconnect(on_cue)


## Searches after the S3 one (brief 6.7): the force_state `target` key, an entry noise in the searched
## room re-targets it to that spot, and a gasp in its room is fatal at once.
func _item_12_later() -> void:
	# 3.8 m from the closet's stand point (19, 0, 5.1): inside the 4.5 m a 0.15 entry noise carries in
	# the same room, outside the 3 m of "saw you go in" (b) and of dark sensing.
	var s: Stalker = t.spawn(Vector3(19.0, 0.0, 1.3), 180.0, &"")
	await t.wait_frames(2)
	s.brain.s3_used = true
	s.force_state(Ids.STALKER_SEARCH, {"target": Vector3(19.0, 0.0, 1.0), "duration": 30.0})
	var search: StalkerState = s.brain.get_state_node(Ids.STALKER_SEARCH)
	_eq(search.get(&"_room"), Ids.ROOM_LIVING_ROOM, "12 force_state target -> the room searched")
	await t.wait_frames(2)
	t.begin_hide(t.spot)
	t.noise(t.spot.get_exit_position(), 0.15, t.spot, &"closet_door")
	_eq(_state(), Ids.STALKER_INVESTIGATE, "12 an entry noise in the searched room re-targets it")
	t.finish_hide(t.spot)
	await _until(func() -> bool: return s.get_sub_step() == &"inspect", 12.0)
	_check(s.get_inspected_spot() == t.spot, "12 ... and that spot is inspected first")
	_eq(Game.state, Ids.STATE_PLAYING, "12 (not seen going in)")
	_player().set_flag(Ids.PFLAG_HOLDING_BREATH, true)
	await t.wait_s(0.5)
	t.noise(_player().get_eye_position(), 0.35, t.spot, &"breath_gasp")
	_player().gasped.emit(t.spot)
	_eq(_state(), Ids.STALKER_ATTACK, "12 a gasp in the room it searches -> attack {spot}")
	await _until(func() -> bool: return Game.state == Ids.STATE_DEAD, 3.0)
	_eq(Game.death_cause, Ids.DEATH_HEARD_BREATH, "12 gasp: heard_breath")


## sound.md 8.1: an inspect that runs has its palm on the closet door 0.6 s in; one cut short at 0.3 s
## (here by an investigate order) leaves no palm pending (nor the weight shift, by the same tag).
func _item_12_cut() -> void:
	var s: Stalker = await _s3_start()
	_player().set_flag(Ids.PFLAG_HOLDING_BREATH, true)
	await _until(func() -> bool: return s.get_sub_step() == &"inspect", 10.0)
	var start: float = _clock()
	await t.wait_s(1.0)
	_eq(_groups_since(start).count(&"closet_door"), 1, "12 inspect: the palm on the closet door")
	s.force_state(Ids.STALKER_SEARCH, {"room": Ids.ROOM_LIVING_ROOM, "priority_spot": t.spot})
	await _until(func() -> bool: return s.get_sub_step() == &"inspect", 10.0)
	start = _clock()
	await t.wait_s(0.3)
	s.force_state(Ids.STALKER_INVESTIGATE, {"target": Vector3(13.0, 0.0, 3.0)})
	await t.wait_s(2.0)
	_eq(_groups_since(start).count(&"closet_door"), 0, "12 inspect cut short: no palm afterwards")
	_check(s.get_sub_step() != &"inspect", "12 inspect cut short: the inspect is over")
	_eq(Game.state, Ids.STATE_PLAYING, "12 inspect cut short: the player lives")
	_player().set_flag(Ids.PFLAG_HOLDING_BREATH, false)


func _groups_since(since: float) -> Array[StringName]:
	var groups: Array[StringName] = []
	for item: Dictionary in t.sounds:
		if float(item["t"]) >= since:
			groups.append(item["group"])
	return groups


# --- 13. Menace 3: the horseshoe and the answer ---


func _nearest_point_id(where: Vector3) -> StringName:
	for id: StringName in [
		&"patrol_kitchen_1", &"patrol_foyer_1", &"patrol_hallway_1", &"patrol_living_1"
	]:
		if t.flat_distance(where, t.point(id)) <= 0.7:
			return id
	return &""


func _item_13() -> void:
	var horseshoe: Array[StringName] = [
		&"patrol_kitchen_1", &"patrol_foyer_1", &"patrol_hallway_1", &"patrol_living_1"
	]
	var pause: PackedFloat32Array = PackedFloat32Array([0.0, 0.2, 0.2, 0.2])
	var overrides: Dictionary = {
		"horseshoe_points": horseshoe, "patrol_pause_min_s": pause, "patrol_pause_max_s": pause
	}
	var s: Stalker = t.spawn(Vector3(3.5, 0.0, 2.0), 0.0, Ids.STALKER_PATROL, 3, overrides)
	await t.wait_frames(2)
	var visits: Array[StringName] = []
	s.locomotion.arrived.connect(
		func() -> void: visits.append(_nearest_point_id(s.global_position))
	)
	var foyer: Array[bool] = [false]
	for i: int in 3600:
		if Level.room_at(s.locomotion.get_target()) == Ids.ROOM_FOYER:
			foyer[0] = true
		if visits.size() >= 5:
			break
		await t.get_tree().physics_frame
	var expected: Array[StringName] = [
		&"patrol_kitchen_1",
		&"patrol_hallway_1",
		&"patrol_living_1",
		&"patrol_hallway_1",
		&"patrol_kitchen_1"
	]
	_eq(visits, expected, "13 horseshoe in order and back (A, B, C, B, A)")
	_check(not foyer[0], "13 never targets a foyer point")
	# The answer: a clear door_front noise while walking.
	s = t.spawn(Vector3(3.5, 0.0, 2.0), 0.0, Ids.STALKER_PATROL, 3, overrides)
	await t.wait_s(1.0)
	var door: Vector3 = t.door_front.global_position
	t.noise(door, 0.9, t.door_front, &"board_free")
	var answer_t: float = _clock()
	var held_at: Vector3 = s.global_position
	_eq(s.get_sub_step(), &"listen", "13 it stops and listens")
	_check(s.brain.answering, "13 holding the answer")
	await t.wait_s(1.0)
	_check(s.locomotion.is_facing(door, 15.0), "13 faces door_front")
	await t.wait_s(1.9)
	_eq(_state(), Ids.STALKER_PATROL, "13 still answering at 2.9 s")
	_check(s.global_position.distance_to(held_at) < 0.01, "13 does not move while answering")
	await _until(func() -> bool: return _state() == Ids.STALKER_INVESTIGATE, 1.0)
	_near(_clock() - answer_t, 3.0, 0.05, "13 3.0 s of listen, then investigate")
	_near(s.locomotion.speed, 3.8, 0.001, "13 at the menace-3 alert speed")
	_eq(t.sound_count("stalker_inhale", answer_t, answer_t + 1.0), 1, "13 one long inhale")
	# The same noise during investigate re-targets with no answer.
	var other: Vector3 = Vector3(20.5, 0.0, 1.0)
	t.noise(other, 0.9, t.door_front, &"board_free")
	_eq(_state(), Ids.STALKER_INVESTIGATE, "13 in investigate: still investigate")
	_eq(s.get_sub_step(), &"", "13 no answer in investigate")
	_check(t.flat_distance(s.locomotion.get_target(), other) <= 0.3, "13 re-targeted at once")


# --- 14. S6, the nest return ---


func _item_14() -> void:
	var s: Stalker = t.spawn(Vector3(3.0, 0.0, 1.5), 0.0, Ids.STALKER_PATROL)
	await t.wait_frames(2)
	var ids: Array[StringName] = [
		&"stair_top_point", &"stair_foot_point", &"nest_route_a", &"nest_point"
	]
	var passes: Array[StringName] = []
	var stops: Array[Vector3] = []
	var inspected: Array[bool] = [false]
	s.sub_step_changed.connect(
		func(sub: StringName) -> void:
			if sub == &"inspect":
				inspected[0] = true
	)
	var search_frame: Array[int] = [-1]
	s.state_changed.connect(
		func(new_state: StringName, _old: StringName) -> void:
			if new_state == Ids.STALKER_SEARCH:
				search_frame[0] = Engine.get_physics_frames()
	)
	# Arrivals of the search itself (not the arrival at nest_point that starts it).
	s.locomotion.arrived.connect(
		func() -> void:
			if _state() == Ids.STALKER_SEARCH and Engine.get_physics_frames() > search_frame[0]:
				stops.append(s.global_position)
	)
	var t0: float = _clock()
	Inventory.add_item(Ids.ITEM_CROWBAR)
	_eq(t.cue_times(Ids.CUE_S6_STARTED, t0).size(), 1, "14 s6_started")
	_eq(_state(), Ids.STALKER_INVESTIGATE, "14 investigate under the order")
	_near(s.locomotion.speed, 2.6, 0.001, "14 at 2.6 m/s")
	var pause_pos: Vector3 = Vector3.INF
	var ended: float = -1.0
	var last: StringName = &""
	for i: int in 60 * 70:
		for id: StringName in ids:
			if s.global_position.distance_to(t.point(id)) <= 0.7 and id != last:
				passes.append(id)
				last = id
		var pauses: Array[float] = t.cue_times(Ids.CUE_S6_STAIR_PAUSE, t0)
		if not pauses.is_empty() and not pause_pos.is_finite():
			pause_pos = s.global_position
		if ended < 0.0 and not t.cue_times(Ids.CUE_S6_ENDED, t0).is_empty():
			ended = _clock()
			passes.append(&"|")
		if ended > 0.0 and _state() == Ids.STALKER_PATROL and passes.has(&"stair_top_point"):
			if passes.rfind(&"stair_top_point") > passes.find(&"|"):
				break
		await t.get_tree().physics_frame
	var pause_times: Array[float] = t.cue_times(Ids.CUE_S6_STAIR_PAUSE, t0)
	_eq(pause_times.size(), 1, "14 s6_stair_pause once")
	_check(ended > 0.0, "14 s6_ended")
	if pause_times.is_empty() or ended < 0.0:
		return
	var pause_t: float = pause_times[0]
	_check(pause_t - t0 >= 6.0 - 0.02, "14 not before 6 s after the pickup")
	_check(pause_t < ended, "14 cues in order")
	_check(pause_pos.distance_to(t.point(&"stair_top_point")) <= 0.7, "14 pause at stair_top_point")
	_eq(t.sound_count("", pause_t + 0.02, pause_t + 2.95), 0, "14 3 s without a sound")
	var s6_cues: Array[StringName] = []
	for id: StringName in t.cue_ids(t0):
		if String(id).begins_with("s6"):
			s6_cues.append(id)
	var order: Array[StringName] = [Ids.CUE_S6_STARTED, Ids.CUE_S6_STAIR_PAUSE, Ids.CUE_S6_ENDED]
	_eq(s6_cues, order, "14 s6 cue order")
	var way_in: Array[StringName] = passes.slice(0, passes.find(&"|"))
	var dedup: Array[StringName] = []
	for id: StringName in way_in:
		if dedup.is_empty() or dedup[dedup.size() - 1] != id:
			dedup.append(id)
	_eq(dedup, ids, "14 passes the s6_waypoints in order")
	var way_out: Array[StringName] = passes.slice(passes.find(&"|") + 1)
	var reverse: Array[StringName] = [&"nest_route_a", &"stair_foot_point", &"stair_top_point"]
	var out_order: Array[StringName] = []
	for id: StringName in way_out:
		if reverse.has(id) and not out_order.has(id):
			out_order.append(id)
	_eq(out_order, reverse, "14 back out by the same waypoints")
	_check(bool(Game.get_flag(Ids.FLAG_NEST_RETURN_DONE)), "14 flag nest_return_done")
	_check(not stops.is_empty(), "14 it stopped at nest points")
	var only_nest: bool = true
	for stop: Vector3 in stops:
		var near: bool = false
		for p: Node3D in Level.get_points("nest_search_"):
			if t.flat_distance(stop, p.global_position) <= 0.6:
				near = true
		if not near:
			only_nest = false
	_check(only_nest, "14 visits only nest_search_* points")
	_check(not inspected[0], "14 no hiding spot inspected")
	_eq(_state(), Ids.STALKER_PATROL, "14 then patrol")
	# Without the order a cellar patrol target is refused.
	s = t.spawn(Vector3(3.0, 0.0, 1.5), 0.0, &"")
	await t.wait_frames(2)
	var refused: Array[int] = [0]
	s.locomotion.unreachable.connect(func() -> void: refused[0] += 1)
	_check(not s.locomotion.move_to(t.point(&"patrol_cellar_1"), 1.5), "14 cellar target refused")
	await t.wait_frames(2)
	_eq(refused[0], 1, "14 unreachable")
	var points: Array = t.patrol_state().call(&"ground_points")
	_check(not points.has(Level.get_point(&"patrol_cellar_1")), "14 patrol never picks the cellar")


# --- 15. Footsteps ---


func _item_15() -> void:
	var s: Stalker = t.spawn(Vector3(6.5, 0.0, 3.0), -90.0, &"")
	t.door_living.set_state(Ids.DOOR_OPEN)
	await t.wait_frames(2)
	s.audio.wood_creak_chance = 0.0
	var steps: Array[int] = [0]
	s.audio.step_taken.connect(func(_left: bool) -> void: steps[0] += 1)
	var arrived: Array[int] = [0]
	s.locomotion.arrived.connect(func() -> void: arrived[0] += 1)
	s.audio.set_gait(&"patrol")
	var t0: float = _clock()
	s.locomotion.move_to(Vector3(15.5, 0.0, 3.0), 1.5)
	await _until(func() -> bool: return arrived[0] > 0, 10.0)
	var wood: int = t.sound_count("stalker_step_wood", t0)
	_check(absi(wood - 10) <= 1, "15 9 m of wood at patrol speed: 10 +/- 1 steps (got %d)" % wood)
	_eq(steps[0], t.sound_count("stalker_step_", t0), "15 each step emits step_taken")
	_eq(t.sound_count("creak_", t0), 0, "15 no creak off the creaky zone")
	# Across the creaky board: exactly one creak.
	s = t.spawn(Vector3(17.0, 0.0, 3.0), -90.0, &"")
	await t.wait_frames(2)
	s.audio.wood_creak_chance = 0.0
	steps[0] = 0
	arrived[0] = 0
	s.audio.step_taken.connect(func(_left: bool) -> void: steps[0] += 1)
	s.locomotion.arrived.connect(func() -> void: arrived[0] += 1)
	s.audio.set_gait(&"patrol")
	t0 = _clock()
	s.locomotion.move_to(Vector3(21.3, 0.0, 3.0), 1.5)
	await _until(func() -> bool: return arrived[0] > 0, 10.0)
	_eq(t.sound_count("creak_board", t0), 1, "15 the creaky zone adds exactly one creak")
	_eq(steps[0], t.sound_count("stalker_step_", t0), "15 step_taken on every step")


# --- 16. End states ---


func _item_16() -> void:
	var s: Stalker = t.spawn(Vector3(8.0, 0.0, 3.0), -90.0, &"")
	t.place_player(Vector3(14.0, 0.0, 3.0), 90.0)
	await t.wait_frames(2)
	s.force_state(Ids.STALKER_CHASE)
	await t.wait_s(0.5)
	var changes: Array[int] = [0]
	s.state_changed.connect(func(_a: StringName, _b: StringName) -> void: changes[0] += 1)
	Game.escape()
	var t0: float = _clock()
	await t.wait_s(3.0)
	_eq(changes[0], 0, "16 after player_escaped its state does not change")
	_eq(t.stalker_sound_count(t0), 0, "16 after player_escaped no sound for 3 s")
	_eq(t.stalker_loop_count(), 0, "16 no loop left playing")
	# Death: from DEATH_CUT_S on, nothing.
	s = t.spawn(Vector3(8.0, 0.0, 3.0), -90.0, &"")
	t.place_player(Vector3(10.0, 0.0, 3.0), 90.0)
	await t.wait_frames(2)
	s.force_state(Ids.STALKER_CHASE)
	await _until(func() -> bool: return Game.state == Ids.STATE_DEAD, 4.0)
	var dead_t: float = _clock() - 0.05  # the frame it died in
	changes[0] = 0
	s.state_changed.connect(func(_a: StringName, _b: StringName) -> void: changes[0] += 1)
	await t.wait_s(Balance.DEATH_CUT_S)
	_eq(t.sound_count("stalker_shriek", dead_t), 1, "16 the death shriek")
	_eq(t.sound_count("death_crack", dead_t), 1, "16 the death crack")
	var cut: float = _clock()
	s.force_state(Ids.STALKER_PATROL)
	await t.wait_s(3.0)
	_eq(t.stalker_sound_count(cut), 0, "16 from DEATH_CUT_S no sound for 3 s")
	_eq(changes[0], 0, "16 from DEATH_CUT_S its state does not change")
	_eq(t.stalker_loop_count(), 0, "16 no loop left playing after death")
