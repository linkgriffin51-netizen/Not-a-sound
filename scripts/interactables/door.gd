class_name Door
extends DoorBase
## An ordinary door (tech.md 5.6; sound.md 4.1; level_art A2). QUICK_SLOW: a tap swings it quick and
## loud, a hold slow and quiet. The leaf always swings into `swing_side`, whoever opens it. A locked
## door rattles, or unlocks in 1.0 s when `required_key` is carried. The stalker's shove lands through
## force_open(). Scene: Hinge/Leaf (AnimatableBody3D), Focus (handle), LightStrip (floor quad).

const MATERIAL_DIR: String = "res://assets/materials/"
const HALF_WIDTH_M: float = 0.45
const STRIP_OFFSET_M: float = 0.11  # from the wall's centre line to the floor just past the wall face

@export_enum("left", "right") var hinge_side: String = "left"  # left = hinge at local x -0.45
@export_enum("room_a", "room_b") var swing_side: String = "room_a"  # the room the leaf swings into
@export var open_angle: float = 90.0  # degrees
@export var sag_degrees: float = 1.5  # the leaf hangs this far out of true
@export var creak_pitch: float = 1.0  # multiplies every creak of this door (sound.md 4.1)
@export var leaf_material: StringName = &"door_panel"  # material id in assets/materials/
@export var strip_light_id: StringName = &""  # LightBase whose light leaks under this door
@export_enum("room_a", "room_b") var strip_side: String = "room_b"  # the floor the strip lies on

@export_group("Timing")
@export var quick_s: float = 0.35
@export var slow_s: float = 1.8
@export var unlock_s: float = 1.0
@export var shove_swing_s: float = 0.3
@export var slam_at_s: float = 0.30  # quick close: the slam lands here
@export var slow_open_creak_at_s: float = 0.10
@export var slow_close_latch_at_s: float = 1.70

@export_group("Locked")
@export var locked_thought_id: StringName = &"think_study_locked"
@export var unlock_flag: StringName = &"study_unlocked"  # Game flag set when the key opens it

@export_group("Shove")
@export var shake_radius_m: float = 6.0
@export var shake_roll_degrees: float = 0.3
@export var shake_s: float = 0.1

@export_group("Sound")
@export var sfx_open_slow: StringName = &"door_creak_slow"
@export var sfx_close_slow: StringName = &"door_creak_slow"
@export var sfx_open_quick: StringName = &"door_creak_fast"
@export var sfx_close_quick: StringName = &"door_slam"
@export var sfx_latch: StringName = &"door_latch"
@export var sfx_stop: StringName = &"door_latch"
@export var sfx_swing_fast: StringName = &"door_creak_fast"
@export var sfx_locked: StringName = &"door_locked_rattle"
@export var sfx_unlock: StringName = &"door_unlock"
@export var sfx_shoved: StringName = &"door_shove"
@export var sfx_splinter: StringName = &"wood_splinter"
@export var slow_open_latch_db: float = -4.0
@export var slow_open_latch_pitch: float = 0.95
@export var slow_close_pitch_factor: float = 0.94
@export var quick_open_latch_db: float = 4.0
@export var quick_open_latch_pitch: float = 1.1
@export var quick_open_stop_db: float = -6.0
@export var quick_open_stop_pitch: float = 0.7
@export var quick_close_creak_db: float = -4.0
@export var shove_creak_pitch_factor: float = 0.8
@export var chase_shove_db: float = 4.0
@export var chase_shove_pitch: float = 0.9
@export var chase_splinter_db: float = -3.0

var _moving: bool = false  # the leaf is swinging
var _unlocking: bool = false  # the key is turning (the leaf stays shut)
var _serial: int = 0
var _tween: Tween = null
var _strip_light: LightBase = null

@onready var _hinge: Node3D = $Hinge
@onready var _leaf: AnimatableBody3D = $Hinge/Leaf
@onready var _leaf_mesh: MeshInstance3D = $Hinge/Leaf/Mesh
@onready var _knob: Node3D = $Hinge/Leaf/Knob
@onready var _focus: Node3D = $Focus
@onready var _strip: MeshInstance3D = $LightStrip


func _ready() -> void:
	if interactable_type == &"":
		interactable_type = Ids.TYPE_DOOR
	super()
	_apply_layout()
	_apply_leaf_material()
	_hinge.rotation_degrees.y = _open_yaw() if get_state() == Ids.DOOR_OPEN else 0.0
	_leaf.visible = get_state() != Ids.DOOR_BROKEN
	_update_collision()
	_strip.visible = false


func _physics_process(_delta: float) -> void:
	_update_strip()


func get_kind(_actor: PlayerBase) -> Kind:
	return Kind.QUICK_SLOW


func get_prompt(_actor: PlayerBase) -> String:
	match get_state():
		Ids.DOOR_CLOSED:
			return GameText.get_text(GameText.PROMPTS, &"open")
		Ids.DOOR_OPEN:
			return GameText.get_text(GameText.PROMPTS, &"close")
		Ids.DOOR_LOCKED:
			return GameText.get_text(GameText.PROMPTS, &"unlock")
	return ""


func can_interact(_actor: PlayerBase) -> bool:
	return enabled and not _moving and not _unlocking and get_state() != Ids.DOOR_BROKEN


func interact(actor: PlayerBase, mode: StringName) -> void:
	if not can_interact(actor):
		return
	super(actor, mode)
	var quick: bool = mode != Ids.MODE_SLOW
	match get_state():
		Ids.DOOR_LOCKED:
			_try_locked()
		Ids.DOOR_CLOSED:
			_swing_open(quick)
		Ids.DOOR_OPEN:
			_swing_closed(quick)


func is_moving() -> bool:
	return _moving or _unlocking


## The stalker's blow lands: open at once (sight and sound open now), the leaf swings in 0.3 s.
func force_open(by: Node3D) -> void:
	if not can_be_forced():
		return
	_serial += 1
	var chase: bool = by is StalkerBase and (by as StalkerBase).get_state() == Ids.STALKER_CHASE
	if chase:
		_layer(sfx_shoved, chase_shove_db, chase_shove_pitch)
		_layer(sfx_splinter, chase_splinter_db, 1.0)
	else:
		_layer(sfx_shoved, 0.0, 1.0)
		_layer(sfx_swing_fast, 0.0, creak_pitch * shove_creak_pitch_factor)
	set_state(Ids.DOOR_OPEN)
	_moving = true
	_update_collision()
	_animate(_open_yaw(), shove_swing_s).finished.connect(_on_shove_done.bind(_serial))
	var player: PlayerBase = Game.player
	if player != null and is_instance_valid(player):
		if player.global_position.distance_to(global_position) <= shake_radius_m:
			player.add_shake(shake_roll_degrees, shake_s)


func break_open() -> void:
	_serial += 1
	if _tween != null:
		_tween.kill()
	_moving = false
	_unlocking = false
	super()
	_leaf.visible = false
	_update_collision()


func set_state(new_state: StringName) -> void:
	super(new_state)
	if is_node_ready():
		_update_collision()


## Global position of the open leaf's centre (tests, debugging).
func get_leaf_center() -> Vector3:
	return _leaf_mesh.global_position


func _try_locked() -> void:
	if required_key != &"" and Inventory.has_item(required_key):
		_serial += 1
		_unlocking = true
		_noise(sfx_unlock, 0.0, 1.0)
		_later(unlock_s, _on_unlocked.bind(_serial))
		return
	_noise(sfx_locked, 0.0, 1.0)
	if locked_thought_id != &"":
		Game.show_thought(locked_thought_id)


func _swing_open(quick: bool) -> void:
	_serial += 1
	var serial: int = _serial
	_moving = true
	_update_collision()
	var duration: float = quick_s if quick else slow_s
	if quick:
		_layer(sfx_latch, quick_open_latch_db, quick_open_latch_pitch)
		_noise(sfx_open_quick, 0.0, creak_pitch)
		_later(
			quick_s, _play_layer.bind(serial, sfx_stop, quick_open_stop_db, quick_open_stop_pitch)
		)
	else:
		_layer(sfx_latch, slow_open_latch_db, slow_open_latch_pitch)
		_later(slow_open_creak_at_s, _play_noise.bind(serial, sfx_open_slow, 0.0, creak_pitch))
	_animate(_open_yaw(), duration).finished.connect(_on_swing_done.bind(serial, Ids.DOOR_OPEN))


func _swing_closed(quick: bool) -> void:
	_serial += 1
	var serial: int = _serial
	_moving = true
	_update_collision()
	var duration: float = quick_s if quick else slow_s
	if quick:
		_layer(sfx_swing_fast, quick_close_creak_db, creak_pitch)
		_later(slam_at_s, _play_noise.bind(serial, sfx_close_quick, 0.0, 1.0))
	else:
		_noise(sfx_close_slow, 0.0, creak_pitch * slow_close_pitch_factor)
		_later(slow_close_latch_at_s, _play_layer.bind(serial, sfx_latch, 0.0, 1.0))
	_animate(0.0, duration).finished.connect(_on_swing_done.bind(serial, Ids.DOOR_CLOSED))


func _animate(target_yaw: float, duration_s: float) -> Tween:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_hinge, ^"rotation_degrees:y", target_yaw, maxf(duration_s, 0.01))
	return _tween


func _on_swing_done(serial: int, new_state: StringName) -> void:
	if serial != _serial:
		return
	_moving = false
	set_state(new_state)
	_update_collision()


func _on_shove_done(serial: int) -> void:
	if serial != _serial:
		return
	_moving = false
	_update_collision()


func _on_unlocked(serial: int) -> void:
	if serial != _serial:
		return
	_unlocking = false
	set_state(Ids.DOOR_CLOSED)
	if unlock_flag != &"":
		Game.set_flag(unlock_flag, true)


## Signed yaw of the open leaf: it always ends on `swing_side` (+Z = room_a).
func _open_yaw() -> float:
	var hinge_sign: float = -1.0 if hinge_side == "left" else 1.0
	var side_sign: float = 1.0 if swing_side == "room_a" else -1.0
	return hinge_sign * side_sign * open_angle


## Hinge on its jamb, leaf, knob and handle focus on the latch side, light strip on its floor.
func _apply_layout() -> void:
	var hinge_x: float = -HALF_WIDTH_M if hinge_side == "left" else HALF_WIDTH_M
	_hinge.position.x = hinge_x
	_leaf.position.x = -hinge_x
	_leaf.rotation_degrees.z = sag_degrees * (1.0 if hinge_side == "left" else -1.0)
	_knob.position.x = -hinge_x * 0.85
	_focus.position.x = -hinge_x * 0.85
	_strip.position.z = STRIP_OFFSET_M if strip_side == "room_a" else -STRIP_OFFSET_M


func _apply_leaf_material() -> void:
	if leaf_material == &"":
		return
	var path: String = MATERIAL_DIR + String(leaf_material) + ".tres"
	if not ResourceLoader.exists(path):
		push_warning("Door %s: no material '%s'" % [instance_id, leaf_material])
		return
	_leaf_mesh.material_override = load(path) as Material


## Layer 2 while closed / locked, 16 while moving or open, 0 when broken (tech.md 5.6).
func _update_collision() -> void:
	if _leaf == null:
		return
	var state: StringName = get_state()
	if state == Ids.DOOR_BROKEN:
		_leaf.collision_layer = 0
	elif _moving or state == Ids.DOOR_OPEN:
		_leaf.collision_layer = Ids.LAYER_INTERACTABLES
	else:
		_leaf.collision_layer = Ids.LAYER_DOORS
	_leaf.collision_mask = 0


func _update_strip() -> void:
	if strip_light_id == &"":
		_strip.visible = false
		return
	if _strip_light == null or not is_instance_valid(_strip_light):
		_strip_light = Level.get_by_id(strip_light_id) as LightBase
	_strip.visible = _strip_light != null and _strip_light.get_brightness() >= 0.5


func _sound_position() -> Vector3:
	return get_focus_position()


func _noise(group: StringName, volume_db: float, pitch: float) -> void:
	if group != &"":
		Sfx.play_noise(group, _sound_position(), self, -1.0, volume_db, pitch)


func _layer(group: StringName, volume_db: float, pitch: float) -> void:
	if group != &"":
		Sfx.play(group, _sound_position(), volume_db, pitch)


## Delayed cue-sheet entries: dropped if a newer action started or the run has ended.
func _play_noise(serial: int, group: StringName, volume_db: float, pitch: float) -> void:
	if serial == _serial and _world_live():
		_noise(group, volume_db, pitch)


func _play_layer(serial: int, group: StringName, volume_db: float, pitch: float) -> void:
	if serial == _serial and _world_live():
		_layer(group, volume_db, pitch)


func _later(delay_s: float, callback: Callable) -> void:
	if delay_s <= 0.0 or not is_inside_tree():
		callback.call()
		return
	get_tree().create_timer(delay_s, false, true).timeout.connect(callback)


func _world_live() -> bool:
	return Game.state != Ids.STATE_DEAD and Game.state != Ids.STATE_ESCAPED
