class_name DoorBase
extends Interactable
## Door contract (tech.md 3.9). Scene origin = centre of the doorway on the floor; +Z = room_a side,
## -Z = room_b side. Default: state changes happen at once and are reported to Level.

signal state_changed(state: StringName, previous: StringName)

@export var room_a: StringName = &""  # the +Z side of the door scene
@export var room_b: StringName = &""  # the -Z side; &"" = outside the house (door_front)
@export_enum("closed", "open", "locked", "broken") var initial_state: String = "closed"  # the start state
@export var required_key: StringName = &""

var _state: StringName = Ids.DOOR_CLOSED


func _init() -> void:
	_state = StringName(initial_state)


func _ready() -> void:
	_state = StringName(initial_state)
	super()


func get_state() -> StringName:
	return _state


## Stores, emits state_changed, calls Level.notify_door_state(self).
func set_state(new_state: StringName) -> void:
	if new_state == _state:
		return
	var previous: StringName = _state
	_state = new_state
	state_changed.emit(new_state, previous)
	Level.notify_door_state(self)


## Open or broken.
func is_passable() -> bool:
	return _state == Ids.DOOR_OPEN or _state == Ids.DOOR_BROKEN


## Closed or locked.
func blocks_sound() -> bool:
	return _state == Ids.DOOR_CLOSED or _state == Ids.DOOR_LOCKED


## Base: state == closed.
func can_be_forced() -> bool:
	return _state == Ids.DOOR_CLOSED


## The stalker's shove lands. Base: set_state(open) at once.
@warning_ignore("unused_parameter")
# gdlint:ignore = unused-argument
func force_open(by: Node3D) -> void:
	set_state(Ids.DOOR_OPEN)


## Base: set_state(broken).
func break_open() -> void:
	set_state(Ids.DOOR_BROKEN)


## Global origin of the door scene.
func get_doorway_position() -> Vector3:
	return global_position


## Unit, horizontal, from the room_a side (+Z) to the room_b side (-Z).
func get_doorway_normal() -> Vector3:
	var normal: Vector3 = -global_basis.z
	normal.y = 0.0
	if normal.length_squared() < 0.000001:
		return Vector3.FORWARD
	return normal.normalized()


## The room on the other side of the door from `room`; &"" if `room` is neither side.
func get_other_room(room: StringName) -> StringName:
	if room == room_a:
		return room_b
	if room == room_b:
		return room_a
	return &""
