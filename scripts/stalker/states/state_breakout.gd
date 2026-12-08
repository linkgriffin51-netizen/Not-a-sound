extends StalkerState
## Breakout (S2; tech.md 5.7; sound.md 8.3). Fires the timeline's cues (the door, the lights and the
## audio director play their own sounds on them), walks the nav path from nest_point up to
## stair_top_point in s2_walk_s with its feet silent, stands in the doorway, and at s2_emerged gives its
## first sound and investigates the loudest noise of 0.30 or more it remembered - or bank_point.

const BANK_ID: StringName = &"piggy_bank"
const STAIR_TOP_ID: StringName = &"stair_top_point"
const BANK_POINT_ID: StringName = &"bank_point"
const LIGHT_KITCHEN_ID: StringName = &"light_kitchen"

var _t: float = 0.0
var _step: int = 0
var _memory: NoiseEvent = null
var _stair_top: Node3D = null


func enter(_data: Dictionary) -> void:
	_t = 0.0
	_step = 0
	_memory = null
	stalker.audio.stop_breath(0.2)
	stalker.audio.set_vocal_mode(&"")
	stalker.audio.feet_muted = true
	stalker.locomotion.door_check = false
	Game.cue(Ids.CUE_S2_STARTED)
	_stair_top = Level.get_point(STAIR_TOP_ID)
	if _stair_top == null:
		push_warning("Stalker: no stair_top_point; the breakout walk is skipped")
		stand(&"listen")
		return
	var length: float = stalker.locomotion.path_length(
		stalker.global_position, _stair_top.global_position
	)
	if not is_finite(length):
		length = stalker.global_position.distance_to(_stair_top.global_position)
	var speed: float = maxf(length / maxf(stalker.s2_walk_s, 0.1), 0.5)
	walk_to(_stair_top.global_position, speed, &"patrol", &"walk", true)


func exit() -> void:
	stalker.audio.feet_muted = false
	stalker.locomotion.door_check = true


func tick(delta: float) -> void:
	_t += delta
	if _step == 0 and _t >= stalker.s2_blow_1_s:
		_step = 1
		Game.cue(Ids.CUE_S2_BLOW_1)
	if _step == 1 and _t >= stalker.s2_blow_2_s:
		_step = 2
		Game.cue(Ids.CUE_S2_BLOW_2)
	if _step == 2 and _t >= stalker.s2_burst_s:
		_step = 3
		Game.cue(Ids.CUE_S2_BURST)
		var light: LightBase = Level.get_by_id(LIGHT_KITCHEN_ID) as LightBase
		if light != null:
			light.start_dying(stalker.s2_light_dying_s)
	if _step == 3 and _t >= stalker.s2_objective_s:
		_step = 4
		Game.show_objective(&"obj_hide")
		stalker.visual.play(&"breakout_stand")
	if _step == 4 and _t >= stalker.s2_light_burst_s:
		_step = 5
		Game.cue(Ids.CUE_S2_LIGHT_BURST)
	if _step == 5 and _t >= stalker.s2_emerge_s:
		_step = 6
		_emerge()


func on_arrived() -> void:
	_face_kitchen()


func on_unreachable() -> void:
	_face_kitchen()


## It does not act on what it hears, but it remembers the loudest noise of 0.30 or more (brief S2).
func on_raw_noise(event: NoiseEvent) -> void:
	if _t > stalker.s2_emerge_s or event.loudness < stalker.s2_memory_loudness:
		return
	var source: Node = event.source
	if source != null and is_instance_valid(source):
		if source == Level.get_by_id(BANK_ID):
			return
		if source is Interactable and (source as Interactable).instance_id == BANK_ID:
			return
	if _memory == null or event.loudness >= _memory.loudness:
		_memory = event


func on_noticed(_cause: StringName) -> void:
	pass


func on_saw_hide(_spot: HidingSpotBase) -> void:
	pass


func on_hit() -> void:
	pass


func _face_kitchen() -> void:
	stand(&"listen" if _step < 4 else &"breakout_stand")
	if _stair_top != null:
		stalker.locomotion.face_direction(-_stair_top.global_basis.z)


func _emerge() -> void:
	var audio: StalkerAudio = stalker.audio
	audio.feet_muted = false
	audio.vocal(audio.sfx_inhale, audio.breakout_inhale_db, audio.breakout_inhale_pitch)
	Game.set_menace(1)
	Game.set_flag(Ids.FLAG_STALKER_RELEASED, true)
	Game.cue(Ids.CUE_S2_EMERGED)
	var target: Vector3 = stalker.global_position
	var from_noise: bool = _memory != null
	if from_noise:
		target = _memory.position
	else:
		var bank_point: Node3D = Level.get_point(BANK_POINT_ID)
		if bank_point != null:
			target = bank_point.global_position
	var data: Dictionary = {
		"target": target,
		"room": Level.room_at(target),
		"perceived": 1.0,
		"exact": true,
		"speed": stalker.s2_first_speed,
		"from_noise": from_noise,
	}
	brain.change_state(Ids.STALKER_INVESTIGATE, data)
