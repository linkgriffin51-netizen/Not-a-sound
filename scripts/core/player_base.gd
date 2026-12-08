class_name PlayerBase
extends CharacterBody3D
## Player contract (tech.md 3.9). Registers with Game in _ready (subclasses that override _ready /
## _exit_tree must call super()). The base is a working test double: flags and movement state with
## signals, instant hiding, ratios of 1.0.

signal movement_state_changed(state: StringName, previous: StringName)
signal flag_changed(flag: StringName, value: bool)
signal stepped(surface_id: StringName, hazard_type: StringName, loudness: float)
signal interaction_target_changed(target: Interactable)
signal hold_progress_changed(ratio: float)
signal hiding_entered(spot: HidingSpotBase)  # entry finished
signal hiding_exited(spot: HidingSpotBase)  # exit finished
signal gasped(spot: HidingSpotBase)
signal battery_changed(charge_ratio: float, spares: int)
signal stamina_changed(ratio: float)
signal breath_changed(ratio: float)
signal ammo_changed(magazine: int, reserve: int)
signal dark_zone_changed(inside: bool)

var eye_height: float = 1.6

var _movement_state: StringName = Ids.MOVE_IDLE
var _flags: Dictionary = {}  # Ids.PFLAG_* -> bool
var _hiding_spot: HidingSpotBase = null
var _in_dark_zone: bool = false
var _magazine: int = 0
var _camera: Camera3D = null


func _ready() -> void:
	Game.register_player(self)


func _exit_tree() -> void:
	Game.unregister_player(self)


func get_movement_state() -> StringName:
	return _movement_state


func set_movement_state(new_state: StringName) -> void:
	if new_state == _movement_state:
		return
	var previous: StringName = _movement_state
	_movement_state = new_state
	movement_state_changed.emit(new_state, previous)


## Ids.PFLAG_*; flashlight_on = the light is actually shining.
func get_flag(flag: StringName) -> bool:
	return bool(_flags.get(flag, false))


func set_flag(flag: StringName, value: bool) -> void:
	if get_flag(flag) == value:
		return
	_flags[flag] = value
	flag_changed.emit(flag, value)


## Origin + up x eye_height.
func get_eye_position() -> Vector3:
	return global_position + Vector3.UP * eye_height


func get_feet_position() -> Vector3:
	return global_position


## Camera -Z (own -Z without a camera).
func get_look_direction() -> Vector3:
	var camera: Camera3D = get_camera()
	if camera != null:
		return -camera.global_basis.z.normalized()
	return -global_basis.z.normalized()


## The first Camera3D descendant.
func get_camera() -> Camera3D:
	if _camera != null and is_instance_valid(_camera) and is_ancestor_of(_camera):
		return _camera
	_camera = null
	var found: Array[Node] = find_children("*", "Camera3D", true, false)
	if not found.is_empty():
		_camera = found[0] as Camera3D
	return _camera


func is_crouched() -> bool:
	return _movement_state == Ids.MOVE_CROUCH_IDLE or _movement_state == Ids.MOVE_CROUCH_WALK


func is_hiding() -> bool:
	return _hiding_spot != null


func get_hiding_spot() -> HidingSpotBase:
	return _hiding_spot


## Base: instant (begin_enter, finish_enter, state hiding, hiding_entered).
func enter_hiding(spot: HidingSpotBase) -> void:
	if spot == null or _hiding_spot != null:
		return
	spot.begin_enter(self)
	spot.finish_enter(self)
	_hiding_spot = spot
	set_movement_state(Ids.MOVE_HIDING)
	hiding_entered.emit(spot)


## Base: instant, the reverse of enter_hiding (state idle).
func exit_hiding() -> void:
	var spot: HidingSpotBase = _hiding_spot
	if spot == null:
		return
	if is_instance_valid(spot):
		spot.begin_exit(self)
		spot.finish_exit(self)
	_hiding_spot = null
	set_movement_state(Ids.MOVE_IDLE)
	hiding_exited.emit(spot)


func is_in_dark_zone() -> bool:
	return _in_dark_zone


func set_in_dark_zone(inside: bool) -> void:
	if inside == _in_dark_zone:
		return
	_in_dark_zone = inside
	dark_zone_changed.emit(inside)


## Base: 1.0.
func get_stamina_ratio() -> float:
	return 1.0


## Base: 1.0.
func get_battery_ratio() -> float:
	return 1.0


## Base: 1.0.
func get_breath_ratio() -> float:
	return 1.0


func get_magazine() -> int:
	return _magazine


## The pistol reports here; emits ammo_changed(magazine, reserve).
func set_magazine(rounds: int) -> void:
	_magazine = maxi(rounds, 0)
	ammo_changed.emit(_magazine, Inventory.count(Ids.ITEM_AMMO))


## Base: nothing.
@warning_ignore("unused_parameter")
# gdlint:ignore = unused-argument
func add_recoil(pitch_degrees: float, recover_s: float) -> void:
	pass


## One short camera roll kick (level_art B4). Base: nothing.
@warning_ignore("unused_parameter")
# gdlint:ignore = unused-argument
func add_shake(roll_degrees: float, duration_s: float) -> void:
	pass


## Base: null.
func get_interaction_target() -> Interactable:
	return null


func warp_to(position: Vector3, yaw_degrees: float) -> void:
	global_position = position
	rotation.y = deg_to_rad(yaw_degrees)
	velocity = Vector3.ZERO
