class_name CellarDoor
extends DoorBase
## door_cellar (tech.md 5.6; sound.md 4.2, 8.2, 8.3; level_art A2, A6.3). Padlocked from the start and
## never unlockable: tried by hand it rattles (0.30) and the padlock swings. It is the single owner of
## what the door does in S1 and S2: it listens to Game.cue_fired - the stir (visuals only), the two blows
## and the burst (it plays those sounds; the stalker plays none of them).
## Scene: Hinge/Leaf (with LeafFace / LeafSplit quads), Focus, Padlock, Broken, Dust, Splinters.

const HALF_WIDTH_M: float = 0.45

@export_enum("left", "right") var hinge_side: String = "left"
@export var dip_light_id: StringName = &"light_kitchen"  # dipped on s1_stir if it is on
@export var thought_id: StringName = &"think_cellar_padlock"

@export_group("Motion")
@export var padlock_swing_degrees: float = 20.0
@export var padlock_swing_s: float = 0.6
@export var stir_jolt_m: float = 0.01
@export var blow_jolt_m: float = 0.03
@export var jolt_s: float = 0.12
@export var dip_ratio: float = 0.8
@export var dip_s: float = 0.15
@export var skitter_delay_s: float = 0.25

@export_group("Sound")
@export var sfx_locked: StringName = &"padlock_rattle"
@export var sfx_blow: StringName = &"cellar_blow"
@export var sfx_splinter: StringName = &"wood_splinter"
@export var sfx_burst: StringName = &"cellar_door_burst"
@export var sfx_padlock_skitter: StringName = &"padlock_skitter"
@export var blow_2_db: float = 2.0
@export var blow_2_pitch: float = 0.94
@export var splinter_db: float = 0.0

var _leaf_rest: Vector3 = Vector3.ZERO
var _jolt_tween: Tween = null
var _swing_tween: Tween = null

@onready var _hinge: Node3D = $Hinge
@onready var _leaf: AnimatableBody3D = $Hinge/Leaf
@onready var _leaf_face: MeshInstance3D = $Hinge/Leaf/LeafFace
@onready var _leaf_split: MeshInstance3D = $Hinge/Leaf/LeafSplit
@onready var _padlock: Node3D = $Padlock
@onready var _broken: Node3D = $Broken
@onready var _fallen_padlock: Node3D = $Broken/FallenPadlock
@onready var _dust: FxBurst = $Dust
@onready var _splinters: FxBurst = $Splinters


func _ready() -> void:
	if interactable_type == &"":
		interactable_type = Ids.TYPE_CELLAR_DOOR
	super()
	var hinge_x: float = -HALF_WIDTH_M if hinge_side == "left" else HALF_WIDTH_M
	_hinge.position.x = hinge_x
	_leaf.position.x = -hinge_x
	_leaf_rest = _leaf.position
	_leaf_split.visible = false
	_apply_broken_look(get_state() == Ids.DOOR_BROKEN)
	Game.cue_fired.connect(_on_cue)


func get_kind(_actor: PlayerBase) -> Kind:
	return Kind.TAP


func get_prompt(_actor: PlayerBase) -> String:
	return GameText.get_text(GameText.PROMPTS, &"open") if get_state() == Ids.DOOR_LOCKED else ""


func can_interact(_actor: PlayerBase) -> bool:
	return enabled and get_state() == Ids.DOOR_LOCKED


## Tried by hand: padlock rattle (EVENT 0.30), the padlock swings, the padlock thought.
func interact(actor: PlayerBase, mode: StringName) -> void:
	if not can_interact(actor):
		return
	super(actor, mode)
	if sfx_locked != &"":
		Sfx.play_noise(sfx_locked, get_focus_position(), self)
	_swing_padlock()
	if thought_id != &"":
		Game.show_thought(thought_id)


## Never forced: it only ever bursts (S2).
func can_be_forced() -> bool:
	return false


func force_open(_by: Node3D) -> void:
	pass


func break_open() -> void:
	super()
	_apply_broken_look(true)
	_splinters.play()


## Kitchen face of the leaf, where the blows land (sound.md 8.3).
func get_blow_position() -> Vector3:
	return global_transform * Vector3(0.0, 1.0, 0.05)


func get_fallen_padlock_position() -> Vector3:
	return _fallen_padlock.global_position


func _on_cue(cue_id: StringName) -> void:
	match cue_id:
		Ids.CUE_S1_STIR:
			_stir()
		Ids.CUE_S2_BLOW_1:
			if get_state() == Ids.DOOR_BROKEN:
				return
			_play(sfx_blow, get_blow_position(), 0.0, 1.0)
			_jolt(blow_jolt_m)
		Ids.CUE_S2_BLOW_2:
			if get_state() == Ids.DOOR_BROKEN:
				return
			_play(sfx_blow, get_blow_position(), blow_2_db, blow_2_pitch)
			_play(sfx_splinter, get_blow_position(), splinter_db, 1.0)
			_jolt(blow_jolt_m)
			_leaf_face.visible = false
			_leaf_split.visible = true
		Ids.CUE_S2_BURST:
			if get_state() == Ids.DOOR_BROKEN:
				return
			_play(sfx_burst, get_blow_position(), 0.0, 1.0)
			break_open()
			get_tree().create_timer(skitter_delay_s, false, true).timeout.connect(_on_skitter)


## S1: visuals only - the stalker plays the stir and the hasp rattle.
func _stir() -> void:
	if get_state() == Ids.DOOR_BROKEN:
		return
	_swing_padlock()
	_jolt(stir_jolt_m)
	_dust.play()
	if dip_light_id == &"":
		return
	var light: LightBase = Level.get_by_id(dip_light_id) as LightBase
	if light != null and light.is_on():
		light.dip(dip_ratio, dip_s)


func _on_skitter() -> void:
	if Game.state != Ids.STATE_ESCAPED:
		_play(sfx_padlock_skitter, get_fallen_padlock_position(), 0.0, 1.0)


func _swing_padlock() -> void:
	if _swing_tween != null:
		_swing_tween.kill()
	var step: float = padlock_swing_s / 4.0
	_swing_tween = create_tween()
	_swing_tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_swing_tween.tween_property(_padlock, ^"rotation_degrees:z", padlock_swing_degrees, step)
	_swing_tween.tween_property(_padlock, ^"rotation_degrees:z", -padlock_swing_degrees, step * 2.0)
	_swing_tween.tween_property(_padlock, ^"rotation_degrees:z", 0.0, step)


## The leaf jumps toward room_a (+Z, the kitchen) and settles back.
func _jolt(distance_m: float) -> void:
	if _jolt_tween != null:
		_jolt_tween.kill()
	_leaf.position = _leaf_rest
	_jolt_tween = create_tween()
	_jolt_tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_jolt_tween.tween_property(_leaf, ^"position:z", _leaf_rest.z + distance_m, jolt_s * 0.3)
	_jolt_tween.tween_property(_leaf, ^"position:z", _leaf_rest.z, jolt_s * 0.7)


func _apply_broken_look(broken: bool) -> void:
	_leaf.visible = not broken
	_leaf.collision_layer = 0 if broken else Ids.LAYER_DOORS
	_leaf.collision_mask = 0
	_padlock.visible = not broken
	_broken.visible = broken


func _play(group: StringName, position: Vector3, volume_db: float, pitch: float) -> void:
	if group != &"":
		Sfx.play(group, position, volume_db, pitch)
