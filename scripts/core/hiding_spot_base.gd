class_name HidingSpotBase
extends Interactable
## Hiding spot contract (tech.md 3.9). Origin = floor centre of the front face; -Z points out into the
## room, the body of the spot occupies +Z. Anchors come from the child markers ViewAnchor, PeekAnchor,
## ExitPoint, InspectPoint, else from its own transform: view 0.5 m behind the origin at the kind's
## eye height, peek at the front face, exit and inspect 0.5 m in front.

signal occupant_changed(occupant: PlayerBase)
signal tear_started  # tear_open() was called: the occupant can no longer leave
signal torn_open  # the front is open (Balance.TEAR_RIP_S later)

## Default anchor offsets (metres) when the named child markers are missing.
const DEFAULT_VIEW_DEPTH_M: float = 0.5
const DEFAULT_STAND_DISTANCE_M: float = 0.5

@export_enum("closet", "locker", "under_bed") var kind: String = "closet"

var _occupant: PlayerBase = null
var _peek_amount: float = 0.0
var _peeking: bool = false
var _tear_serial: int = 0


## Global eye pose inside; -Z looks out (child "ViewAnchor").
func get_view_transform() -> Transform3D:
	var anchor: Node3D = get_node_or_null(^"ViewAnchor") as Node3D
	if anchor != null:
		return anchor.global_transform
	return (
		global_transform * Transform3D(Basis(), Vector3(0.0, _eye_height(), DEFAULT_VIEW_DEPTH_M))
	)


## Global eye pose at full peek (child "PeekAnchor").
func get_peek_transform() -> Transform3D:
	var anchor: Node3D = get_node_or_null(^"PeekAnchor") as Node3D
	if anchor != null:
		return anchor.global_transform
	return global_transform * Transform3D(Basis(), Vector3(0.0, _eye_height(), 0.0))


## The stand point: global floor point in front of the spot where the player stood to get in and
## steps out to (child "ExitPoint").
func get_exit_position() -> Vector3:
	var anchor: Node3D = get_node_or_null(^"ExitPoint") as Node3D
	if anchor != null:
		return anchor.global_position
	return global_transform * Vector3(0.0, 0.0, -DEFAULT_STAND_DISTANCE_M)


## Global floor point where the stalker stands to inspect (child "InspectPoint").
func get_inspect_position() -> Vector3:
	var anchor: Node3D = get_node_or_null(^"InspectPoint") as Node3D
	if anchor != null:
		return anchor.global_position
	return global_transform * Vector3(0.0, 0.0, -DEFAULT_STAND_DISTANCE_M)


func get_occupant() -> PlayerBase:
	if _occupant != null and not is_instance_valid(_occupant):
		_occupant = null
	return _occupant


func is_occupied() -> bool:
	return get_occupant() != null


## Base default: enabled and nobody inside.
@warning_ignore("unused_parameter")
# gdlint:ignore = unused-argument
func can_interact(actor: PlayerBase) -> bool:
	return enabled and not is_occupied()


## The spot plays its enter animation + sound / noise. Base: nothing.
@warning_ignore("unused_parameter")
# gdlint:ignore = unused-argument
func begin_enter(player: PlayerBase) -> void:
	pass


## Sets the occupant.
func finish_enter(player: PlayerBase) -> void:
	_occupant = player
	_peek_amount = 0.0
	_peeking = false
	occupant_changed.emit(player)


## Base: nothing.
@warning_ignore("unused_parameter")
# gdlint:ignore = unused-argument
func begin_exit(player: PlayerBase) -> void:
	pass


## Clears the occupant.
@warning_ignore("unused_parameter")
# gdlint:ignore = unused-argument
func finish_exit(player: PlayerBase) -> void:
	_occupant = null
	_peek_amount = 0.0
	_peeking = false
	occupant_changed.emit(null)


func begin_peek() -> void:
	_peeking = true


func end_peek() -> void:
	_peeking = false


## 0 - 1; stored (the HUD overlay draws the opening).
func set_peek_amount(ratio: float) -> void:
	_peek_amount = clampf(ratio, 0.0, 1.0)


func get_peek_amount() -> float:
	return _peek_amount


## The stalker found the occupant: tear_started now, torn_open after Balance.TEAR_RIP_S (pausable).
func tear_open() -> void:
	_tear_serial += 1
	tear_started.emit()
	if not is_inside_tree():
		torn_open.emit()
		return
	var timer: SceneTreeTimer = get_tree().create_timer(Balance.TEAR_RIP_S, false, true)
	timer.timeout.connect(_on_tear_ripped.bind(_tear_serial))


func _eye_height() -> float:
	var data: Dictionary = Balance.HIDE_KIND_DATA.get(StringName(kind), {})
	return float(data.get("eye_height", 1.55))


func _on_tear_ripped(serial: int) -> void:
	if serial == _tear_serial:
		torn_open.emit()
