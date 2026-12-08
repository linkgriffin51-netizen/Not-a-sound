class_name Interactable
extends Node3D
## Base of everything the INTERACT button can target (tech.md 3.9). Registers with Level by
## `instance_id`. Subclasses that override _ready / _exit_tree must call super().
## Default: TAP; interact() emits `interacted`; full hold bookkeeping for HOLD subclasses.

signal interacted(actor: PlayerBase, mode: StringName)
signal hold_progressed(ratio: float)
signal availability_changed

enum Kind { TAP, QUICK_SLOW, HOLD }

@export var instance_id: StringName = &""
@export var interactable_type: StringName = &""  # one of Ids.TYPES
@export var room_id: StringName = &""  # set by the level
@export var enabled: bool = true:
	set = _set_enabled
@export var keep_hold_progress: bool = false  # true only while a front-door board is the current step

var _hold_progress: float = 0.0


func _ready() -> void:
	Level.register(self)


func _exit_tree() -> void:
	Level.unregister(self)


## Default TAP.
@warning_ignore("unused_parameter")
# gdlint:ignore = unused-argument
func get_kind(actor: PlayerBase) -> Kind:
	return Kind.TAP


## "" = no prompt.
@warning_ignore("unused_parameter")
# gdlint:ignore = unused-argument
func get_prompt(actor: PlayerBase) -> String:
	return ""


## Default: enabled.
@warning_ignore("unused_parameter")
# gdlint:ignore = unused-argument
func can_interact(actor: PlayerBase) -> bool:
	return enabled


## TAP (mode quick) and QUICK_SLOW. Base: emits `interacted`.
func interact(actor: PlayerBase, mode: StringName) -> void:
	interacted.emit(actor, mode)


## HOLD: seconds for the current step. Base: 1.0.
@warning_ignore("unused_parameter")
# gdlint:ignore = unused-argument
func get_hold_duration(actor: PlayerBase) -> float:
	return 1.0


## 0 - 1. Stays at 1.0 after a hold finished, until the next hold_begin.
func get_hold_progress() -> float:
	return _hold_progress


@warning_ignore("unused_parameter")
# gdlint:ignore = unused-argument
func hold_begin(actor: PlayerBase) -> void:
	if _hold_progress >= 1.0 or not keep_hold_progress:
		_hold_progress = 0.0
	hold_progressed.emit(_hold_progress)


## Advances progress by delta / get_hold_duration, emits hold_progressed, calls hold_finished at 1.0.
func hold_tick(actor: PlayerBase, delta: float) -> void:
	if _hold_progress >= 1.0:
		return
	var duration: float = get_hold_duration(actor)
	if duration <= 0.0:
		_hold_progress = 1.0
	else:
		_hold_progress = minf(_hold_progress + delta / duration, 1.0)
	hold_progressed.emit(_hold_progress)
	if _hold_progress >= 1.0:
		hold_finished(actor)


## Released early; resets progress unless keep_hold_progress.
@warning_ignore("unused_parameter")
# gdlint:ignore = unused-argument
func hold_end(actor: PlayerBase) -> void:
	if keep_hold_progress or _hold_progress >= 1.0:
		return
	_hold_progress = 0.0
	hold_progressed.emit(_hold_progress)


## Override: the action happens. Base: nothing.
@warning_ignore("unused_parameter")
# gdlint:ignore = unused-argument
func hold_finished(actor: PlayerBase) -> void:
	pass


## Child "Focus" (a Node3D, usually a Marker3D) if present, else own global position.
func get_focus_position() -> Vector3:
	var focus: Node3D = get_node_or_null(^"Focus") as Node3D
	if focus != null:
		return focus.global_position
	return global_position


## `node` or its nearest ancestor that is an Interactable (resolves a nested collider); null if none.
static func find_for(node: Node) -> Interactable:
	var current: Node = node
	while current != null:
		if current is Interactable:
			return current as Interactable
		current = current.get_parent()
	return null


func _set_enabled(value: bool) -> void:
	if enabled == value:
		return
	enabled = value
	availability_changed.emit()
