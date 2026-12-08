class_name StalkerAudio
extends Node3D
## Every sound the stalker makes (tech.md 5.7 Audio; sound.md 3.2, 7.3 and 8). All WORLD, noise 0:
## Sfx.play / play_on / play_loop_on, never play_noise. Footsteps go by distance travelled (one per
## stride of the current gait, 0.45 m on the stair ramp), each one emits step_taken so the Visual
## plants a foot on it. One breath loop at a time. Ground rule 8: halt() stops everything for good.

signal step_taken(left: bool)

## Tag of the inspect's delayed sounds (the palm on the door, the weight shift).
const INSPECT_TAG: StringName = &"inspect"

# Hooks (sound.md Appendix A, stalker / audio).
@export var sfxp_footstep: StringName = &"stalker_step_"
@export var sfx_creak_board: StringName = &"creak_board"
@export var sfx_creak_tread: StringName = &"creak_tread"
@export var sfx_breath_move: StringName = &"stalker_breath_rattle"
@export var sfx_breath_close: StringName = &"stalker_breath_close"
@export var sfx_stir: StringName = &"stalker_stir"
@export var sfx_hasp: StringName = &"padlock_rattle"
@export var sfx_click: StringName = &"stalker_click"
@export var sfx_inhale: StringName = &"stalker_inhale"
@export var sfx_hiss: StringName = &"stalker_hiss"
@export var sfx_hand_drag: StringName = &"stalker_hand_drag"
@export var sfx_joint: StringName = &"stalker_joint"
@export var sfx_shriek: StringName = &"stalker_shriek"
@export var sfx_snarl: StringName = &"stalker_snarl"
@export var sfx_attack: StringName = &"stalker_attack"
@export var sfx_stagger: StringName = &"stalker_stagger"
@export var sfx_retreat: StringName = &"stalker_retreat"
@export var sfx_death_crack: StringName = &"death_crack"
@export var sfx_palm_closet: StringName = &"closet_door"
@export var sfx_palm_locker: StringName = &"locker_door"
@export var sfx_nest_paw: StringName = &"cloth_rustle"

# Footsteps (sound.md 3.2): stride, level and pitch by gait key.
@export var strides: Dictionary = {
	"patrol": 0.9,
	"search": 0.9,
	"investigate": 1.0,
	"investigate_alert": 1.15,
	"chase": 1.0,
	"retreat": 1.2,
}
@export var stairs_stride_m: float = 0.45
@export var step_db: Dictionary = {
	"patrol": 0.0,
	"search": -2.0,
	"investigate": 2.0,
	"investigate_alert": 3.0,
	"chase": 6.0,
	"retreat": 4.0,
}
@export var step_pitch: Dictionary = {
	"patrol": 0.92,
	"search": 0.95,
	"investigate": 1.0,
	"investigate_alert": 1.03,
	"chase": 1.08,
	"retreat": 1.12,
}
@export var inspect_shift_db: float = -6.0
@export var inspect_shift_pitch: float = 0.9
@export var stagger_step_db: float = 2.0
@export var stagger_step_pitch: float = 0.85
@export var stagger_step_interval_s: Vector2 = Vector2(0.4, 0.7)
@export var creak_pitch: float = 0.85
@export var creak_board_db: float = 2.0
@export var creak_tread_db: float = 3.0
## On wood a random 1 in 6 of its steps adds creak_board at this level.
@export var wood_creak_chance: float = 1.0 / 6.0
@export var wood_creak_db: float = -8.0
## Fleeing: every second retreat step one hand slaps the floor.
@export var slap_db: float = -4.0
@export var slap_pitch: float = 1.25
@export var slap_delay_s: float = 0.08

# Voice and breath (sound.md 8.1, 8.2, 7.3).
@export var click_interval_s: Vector2 = Vector2(4.0, 8.0)
@export var click_interval_menace3_s: Vector2 = Vector2(3.0, 6.0)
@export var hiss_interval_s: Vector2 = Vector2(5.0, 9.0)
@export var snarl_interval_s: Vector2 = Vector2(1.6, 2.6)
@export var cower_interval_s: Vector2 = Vector2(6.0, 10.0)
@export var cower_db: float = -10.0
@export var cower_pitch: float = 0.85
@export var nest_paw_interval_s: Vector2 = Vector2(0.5, 0.9)
@export var nest_paw_db: float = 10.0
@export var nest_paw_pitch: float = 0.7
@export var dormant_breath_db: float = -4.0
## The dormant breath sits this far above stair_top_point (level_art C1).
@export var dormant_breath_height_m: float = 0.3
@export var breath_quiet_db: float = -2.0
@export var breath_alert_db: float = 0.0
@export var breath_search_db: float = -4.0
@export var breath_cower_db: float = -8.0
@export var breath_close_db: float = 0.0
@export var breath_close_in_s: float = 0.6
@export var breath_close_out_s: float = 0.8
@export var breath_fade_s: float = 0.5
@export var listen_inhale_delay_s: float = 0.3
@export var answer_inhale_db: float = 6.0
@export var answer_inhale_pitch: float = 0.9
@export var breakout_inhale_db: float = 10.0
@export var breakout_inhale_pitch: float = 0.85
## S1: the stir sits this far below stair_top_point; the hasp follows after hasp_delay_s.
@export var stir_depth_m: float = 1.4
@export var hasp_delay_s: float = 0.35
@export var hasp_db: float = -4.0
@export var palm_delay_s: float = 0.6
@export var palm_closet_db: float = -8.0
@export var palm_closet_pitch: float = 0.7
@export var palm_locker_db: float = -10.0
@export var palm_locker_pitch: float = 0.8
@export var hand_drag_chance: float = 0.5
@export var joint_on_stop_chance: float = 0.4
## stalker_stagger pitch by hit number (1, 2, 3, 4 and later).
@export var stagger_pitches: PackedFloat32Array = PackedFloat32Array([1.0, 0.96, 0.92, 0.88])
@export var death_shriek_db: float = 3.0
@export var death_crack_delay_s: float = 0.55
## Hidden kill (sound.md 7.3): breath out, the two under-bed steps, the attack at T 0.80.
@export var tear_breath_out_s: float = 0.1
@export var tear_bed_steps_s: PackedFloat32Array = PackedFloat32Array([0.40, 0.52])
@export var tear_bed_step_db: float = 4.0
@export var tear_attack_s: float = 0.8

## Gait key of the strides table; &"" = no footsteps.
var gait: StringName = &""
## The breakout walk: feet silent.
var feet_muted: bool = false
var halted: bool = false
## Periodic voice: &"" none, patrol (clicks), search (hisses), chase (snarls), cower, nest (pawing).
var vocal_mode: StringName = &""

var _stalker: Stalker = null
var _distance: float = 0.0
var _left: bool = false
var _creak_zone: HazardZone = null
var _last_surface: StringName = Ids.SURFACE_WOOD
var _retreat_steps: int = 0
var _silence_left_s: float = 0.0
var _vocal_left_s: float = 0.0
var _breath_handle: int = -1
var _breath_group: StringName = &""
var _breath_fixed: bool = false
var _pending: Array[Dictionary] = []  # { "left": float, "call": Callable }


func setup(owner_stalker: Stalker) -> void:
	_stalker = owner_stalker


## Gait for the footsteps; also restarts the stride count when it changes from silence.
func set_gait(key: StringName) -> void:
	if key == gait:
		return
	if gait == &"":
		_distance = 0.0
	gait = key


func set_vocal_mode(mode: StringName) -> void:
	if mode == vocal_mode:
		return
	vocal_mode = mode
	_vocal_left_s = _next_vocal_interval()


## The one breath loop, on its head. Same group: glides to the new level.
func set_breath(
	group: StringName, volume_db: float, fade_in_s: float = -1.0, fade_out_s: float = -1.0
) -> void:
	if not _can_play():
		return
	var fade_in: float = breath_fade_s if fade_in_s < 0.0 else fade_in_s
	var fade_out: float = breath_fade_s if fade_out_s < 0.0 else fade_out_s
	if group == _breath_group and not _breath_fixed and Sfx.is_playing(_breath_handle):
		Sfx.set_volume(_breath_handle, _clip_db(group) + volume_db, fade_in)
		return
	stop_breath(fade_out)
	if group == &"":
		return
	_breath_group = group
	_breath_fixed = false
	_breath_handle = Sfx.play_loop_on(group, _stalker.head, fade_in, volume_db)


func stop_breath(fade_out_s: float = -1.0) -> void:
	var fade: float = breath_fade_s if fade_out_s < 0.0 else fade_out_s
	if _breath_handle > 0:
		Sfx.stop(_breath_handle, fade)
	_breath_handle = -1
	_breath_group = &""
	_breath_fixed = false


## Dormant: the close breath loop fixed 0.3 m above stair_top_point (sound.md 8.1, level_art C1).
func start_dormant_breath() -> void:
	if not _can_play() or (_breath_fixed and Sfx.is_playing(_breath_handle)):
		return
	var point: Node3D = Level.get_point(&"stair_top_point")
	if point == null:
		return
	stop_breath(0.0)
	_breath_group = sfx_breath_close
	_breath_fixed = true
	var where: Vector3 = point.global_position + Vector3.UP * dormant_breath_height_m
	_breath_handle = Sfx.play_loop(sfx_breath_close, where, 1.0, dormant_breath_db)


func is_breath_playing(group: StringName) -> bool:
	return _breath_group == group and Sfx.is_playing(_breath_handle)


## A one-shot that follows its head.
func vocal(group: StringName, volume_db: float = 0.0, pitch: float = 1.0) -> int:
	if not _can_play():
		return -1
	return Sfx.play_on(group, _stalker.head, volume_db, pitch)


## A one-shot at a fixed point.
func play_at(
	group: StringName, position: Vector3, volume_db: float = 0.0, pitch: float = 1.0
) -> int:
	if not _can_play():
		return -1
	return Sfx.play(group, position, volume_db, pitch)


## Runs `call` after `seconds` unless it is halted first (pausable). `tag` lets cancel_later drop it.
func later(seconds: float, call: Callable, tag: StringName = &"") -> void:
	_pending.append({"left": seconds, "call": call, "tag": tag})


## Drops the pending sounds of one tag (an inspect cut short must not palm a door it has left).
func cancel_later(tag: StringName) -> void:
	for i: int in range(_pending.size() - 1, -1, -1):
		if StringName(_pending[i].get("tag", &"")) == tag:
			_pending.remove_at(i)


## Listen sub-step and the S7 answer (sound.md 8.1): joint now, the long inhale 0.3 s in.
func play_listen(answer: bool) -> void:
	vocal(sfx_joint)
	if answer:
		later(listen_inhale_delay_s, vocal.bind(sfx_inhale, answer_inhale_db, answer_inhale_pitch))
	else:
		later(listen_inhale_delay_s, vocal.bind(sfx_inhale, 0.0, 1.0))


## S1 (sound.md 8.2): the stir under the doorway on the cellar level, the hasp 0.35 s later.
func play_stir() -> void:
	var point: Node3D = Level.get_point(&"stair_top_point")
	var where: Vector3 = _stalker.global_position
	if point != null:
		where = point.global_position + Vector3.DOWN * stir_depth_m
	play_at(sfx_stir, where)
	var door: Interactable = Level.get_by_id(&"door_cellar") as Interactable
	var hasp: Vector3 = door.get_focus_position() if door != null else where
	later(hasp_delay_s, play_at.bind(sfx_hasp, hasp, hasp_db, 1.0))


## Inspect (sound.md 8.1): joint now, the palm on the door 0.6 s in, one weight shift mid-way.
func play_inspect(spot: HidingSpotBase, inspect_s: float) -> void:
	vocal(sfx_joint)
	set_breath(sfx_breath_close, breath_close_db, breath_close_in_s, breath_close_out_s)
	if spot != null:
		var kind: StringName = StringName(spot.kind)
		if kind == Ids.HIDE_CLOSET:
			later(
				palm_delay_s,
				_palm.bind(spot, sfx_palm_closet, palm_closet_db, palm_closet_pitch),
				INSPECT_TAG
			)
		elif kind == Ids.HIDE_LOCKER:
			later(
				palm_delay_s,
				_palm.bind(spot, sfx_palm_locker, palm_locker_db, palm_locker_pitch),
				INSPECT_TAG
			)
	later(inspect_s * 0.5, step_in_place.bind(inspect_shift_db, inspect_shift_pitch), INSPECT_TAG)


## An inspect that ends (on time, or cut short by a shot, a noise or a kill) leaves nothing pending.
func end_inspect() -> void:
	cancel_later(INSPECT_TAG)


## Hidden kill (sound.md 7.3): snarl at T 0, the close breath out, under a bed two steps, attack at 0.8.
func play_tear(spot: HidingSpotBase) -> void:
	vocal(sfx_snarl)
	stop_breath(tear_breath_out_s)
	if spot != null and StringName(spot.kind) == Ids.HIDE_UNDER_BED:
		for t: float in tear_bed_steps_s:
			later(t, step_in_place.bind(tear_bed_step_db, 1.0))
	later(tear_attack_s, vocal.bind(sfx_attack, 0.0, 1.0))


func play_stagger(hit_number: int) -> void:
	stop_breath(0.2)
	var index: int = clampi(hit_number - 1, 0, maxi(stagger_pitches.size() - 1, 0))
	var pitch: float = stagger_pitches[index] if not stagger_pitches.is_empty() else 1.0
	vocal(sfx_stagger, 0.0, pitch)


## Death in the open (sound.md 7.3): the shriek at its head at t 0, the crack at 0.55.
func play_death_sequence() -> void:
	if halted:
		return
	vocal(sfx_shriek, death_shriek_db)
	later(death_crack_delay_s, _death_crack)


## One footstep where it stands (inspect weight shift, stagger stumbles, the under-bed drop).
func step_in_place(volume_db: float, pitch: float) -> void:
	if not _can_play() or not _stalker.is_inside_tree():
		return
	var hit: SurfaceProbe.Hit = SurfaceProbe.probe(_space(), _stalker.global_position)
	_last_surface = hit.surface_id
	Sfx.play(
		StringName(String(sfxp_footstep) + String(hit.surface_id)),
		_stalker.global_position,
		volume_db,
		pitch
	)
	_left = not _left
	step_taken.emit(_left)


## Nothing at all for `seconds` (S6 stair pause): no steps, no breath, no voice.
func silence(seconds: float) -> void:
	_silence_left_s = maxf(_silence_left_s, seconds)
	stop_breath(0.1)
	_pending.clear()


func is_silenced() -> bool:
	return _silence_left_s > 0.0 or halted


func halt() -> void:
	halted = true
	_pending.clear()
	if _breath_handle > 0:
		Sfx.stop(_breath_handle, 0.0)
	_breath_handle = -1
	_breath_group = &""


func _physics_process(delta: float) -> void:
	if halted or _stalker == null:
		return
	# The death sequence (shriek, crack) runs on after the state has become `dead`.
	if Game.is_playing() or Game.state == Ids.STATE_DEAD:
		_run_pending(delta)
	if not Game.is_playing():
		return
	if _silence_left_s > 0.0:
		_silence_left_s -= delta
		_stalker.locomotion.take_travelled()
		return
	_footsteps(_stalker.locomotion.take_travelled())
	_vocals(delta)


func _footsteps(moved: float) -> void:
	if moved <= 0.0:
		return
	var zone: HazardZone = SurfaceProbe.creaky_at(_space(), _stalker.global_position)
	var entered: bool = zone != null and zone != _creak_zone
	_creak_zone = zone
	if feet_muted or gait == &"":
		_distance = 0.0
		return
	if entered:
		_distance = 0.0
		_step(zone)
		return
	_distance += moved
	var stride: float = float(strides.get(String(gait), 1.0))
	if _last_surface == Ids.SURFACE_STAIRS:
		stride = stairs_stride_m
	if _distance >= stride:
		_distance -= stride
		_step(null)


func _step(creak: HazardZone) -> void:
	var feet: Vector3 = _stalker.global_position
	var hit: SurfaceProbe.Hit = SurfaceProbe.probe(_space(), feet)
	_last_surface = hit.surface_id
	var key: String = String(gait)
	var volume: float = float(step_db.get(key, 0.0))
	var pitch: float = float(step_pitch.get(key, 1.0))
	var group: StringName = StringName(String(sfxp_footstep) + String(hit.surface_id))
	Sfx.play(group, feet, volume, pitch)
	if creak != null:
		if creak.zone_type == "creaky_tread":
			Sfx.play(sfx_creak_tread, feet, creak_tread_db, creak_pitch)
		else:
			Sfx.play(sfx_creak_board, feet, creak_board_db, creak_pitch)
	elif hit.surface_id == Ids.SURFACE_WOOD and randf() < wood_creak_chance:
		Sfx.play(sfx_creak_board, feet, wood_creak_db, creak_pitch)
	if gait == &"retreat":
		_retreat_steps += 1
		if _retreat_steps % 2 == 0:
			later(slap_delay_s, _slap.bind(group))
	_left = not _left
	step_taken.emit(_left)


func _slap(group: StringName) -> void:
	play_at(group, _stalker.global_position, slap_db, slap_pitch)


func _palm(spot: HidingSpotBase, group: StringName, volume_db: float, pitch: float) -> void:
	if spot != null and is_instance_valid(spot):
		play_at(group, spot.get_focus_position(), volume_db, pitch)


func _death_crack() -> void:
	if not halted:
		Sfx.play(sfx_death_crack)


func _vocals(delta: float) -> void:
	if vocal_mode == &"":
		return
	_vocal_left_s -= delta
	if _vocal_left_s > 0.0:
		return
	_vocal_left_s = _next_vocal_interval()
	match vocal_mode:
		&"patrol":
			vocal(sfx_click)
		&"search":
			vocal(sfx_hiss)
		&"chase":
			vocal(sfx_snarl)
		&"cower":
			vocal(sfx_retreat, cower_db, cower_pitch)
		&"nest":
			play_at(sfx_nest_paw, _stalker.global_position, nest_paw_db, nest_paw_pitch)


func _next_vocal_interval() -> float:
	var span: Vector2 = Vector2.ZERO
	match vocal_mode:
		&"patrol":
			span = click_interval_menace3_s if Game.menace >= 3 else click_interval_s
		&"search":
			span = hiss_interval_s
		&"chase":
			span = snarl_interval_s
		&"cower":
			span = cower_interval_s
		&"nest":
			span = nest_paw_interval_s
	return randf_range(span.x, span.y)


func _run_pending(delta: float) -> void:
	if _pending.is_empty():
		return
	var due: Array[Callable] = []
	for i: int in range(_pending.size() - 1, -1, -1):
		var item: Dictionary = _pending[i]
		item["left"] = float(item["left"]) - delta
		if float(item["left"]) <= 0.0:
			due.push_front(item["call"] as Callable)
			_pending.remove_at(i)
	for call: Callable in due:
		if call.is_valid():
			call.call()


func _can_play() -> bool:
	return not halted and _silence_left_s <= 0.0 and _stalker != null and _stalker.is_inside_tree()


func _clip_db(group: StringName) -> float:
	var clips: Array[SfxClip] = Sfx.get_clips(group)
	return clips[0].volume_db if not clips.is_empty() else 0.0


func _space() -> PhysicsDirectSpaceState3D:
	return _stalker.get_world_3d().direct_space_state
