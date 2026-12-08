class_name Storage
extends Interactable
## A drawer or the cabinet (tech.md 5.6; brief 5.2, 6.3; sound.md 4.4; level_art A4, A5.2).
## QUICK_SLOW: quick 0.25 s (0.30), slow 1.2 s (0.06); the same gestures close it. It owns what is in
## it: at start it collects every Pickup whose container_id is its instance_id, keeps it under
## Contents (global pose kept), not targetable, and shown only while the storage is open. Open with
## something inside it is a TAP "take" that hands out the next item (refused when it cannot be
## carried: carry_full). Open and empty: QUICK_SLOW "close".
## drawer.tscn: Slide (moves 0.35 m along -Z) with Front (StaticBody3D, layer 16) and Contents.
## cabinet.tscn: Hinge with Front (layer 16), Body, Contents.

const MATERIAL_DIR: String = "res://assets/materials/"

@export var front_size: Vector3 = Vector3(0.5, 0.15, 0.02)  # width, height, thickness of the front
@export var slide_m: float = 0.35  # drawer travel along -Z
@export var open_angle: float = 100.0  # cabinet door, degrees
@export_enum("left", "right") var hinge_side: String = "right"  # cabinet: the jamb it pivots on
@export var front_material: StringName = &""  # material id; "" = keep the scene's
@export var kitchen_front_material: StringName = &""  # used instead when room_id is kitchen

@export_group("Timing")
@export var quick_s: float = 0.25
@export var slow_s: float = 1.2
@export var stop_at_s: float = 1.15  # end of a slow move: the drawer meets its stop

@export_group("Sound")
@export var sfx_open_slow: StringName = &"drawer_slide"
@export var sfx_close_slow: StringName = &"drawer_slide"
@export var sfx_open_quick: StringName = &"drawer_yank"
@export var sfx_close_quick: StringName = &"drawer_shut"
@export var sfx_stop: StringName = &"drawer_shut"
@export var slow_close_pitch: float = 0.95
@export var quick_close_pitch: float = 1.0
@export var stop_db: float = -14.0
@export var stop_pitch: float = 1.2

var _open: bool = false
var _moving: bool = false
var _serial: int = 0
var _tween: Tween = null
var _contents: Array[Pickup] = []

@onready var _slide: Node3D = get_node_or_null(^"Slide") as Node3D
@onready var _hinge: Node3D = get_node_or_null(^"Hinge") as Node3D
@onready var _front: StaticBody3D = _find_front()
@onready var _front_mesh: MeshInstance3D = _front.get_node(^"Mesh") as MeshInstance3D
@onready var _front_shape: CollisionShape3D = _front.get_node(^"Shape") as CollisionShape3D
@onready var _contents_anchor: Node3D = _find_contents()


func _ready() -> void:
	if interactable_type == &"":
		interactable_type = Ids.TYPE_CABINET if _hinge != null else Ids.TYPE_DRAWER
	super()
	_apply_front()
	_front.collision_layer = Ids.LAYER_INTERACTABLES
	_front.collision_mask = 0
	# Pickups placed after this node in the tree are not ready yet: collect at the end of the frame.
	_collect_contents.call_deferred()


func get_kind(_actor: PlayerBase) -> Kind:
	if _open and has_contents():
		return Kind.TAP
	return Kind.QUICK_SLOW


func get_prompt(_actor: PlayerBase) -> String:
	if not _open:
		return GameText.get_text(GameText.PROMPTS, &"open")
	if has_contents():
		var next: Pickup = _contents[0]
		if not Inventory.can_add(next.item_id, next.amount):
			return GameText.get_text(GameText.PROMPTS, &"carry_full")
		return GameText.get_text(GameText.PROMPTS, &"take")
	return GameText.get_text(GameText.PROMPTS, &"close")


func can_interact(_actor: PlayerBase) -> bool:
	return enabled and not _moving


func interact(actor: PlayerBase, mode: StringName) -> void:
	if not can_interact(actor):
		return
	super(actor, mode)
	if _open and has_contents():
		take_next(actor)
		return
	_move(not _open, mode != Ids.MODE_SLOW)


## Hands out the next item (its own sound and noise). False when it cannot be carried: the refusal
## tap plays and nothing else changes.
func take_next(actor: PlayerBase) -> bool:
	_prune_contents()
	if _contents.is_empty():
		return false
	var next: Pickup = _contents[0]
	if not next.collect(actor):
		return false
	_contents.erase(next)
	availability_changed.emit()
	return true


func has_contents() -> bool:
	_prune_contents()
	return not _contents.is_empty()


func get_contents() -> Array[Pickup]:
	_prune_contents()
	return _contents.duplicate()


func is_open() -> bool:
	return _open


func is_moving() -> bool:
	return _moving


func _move(opening: bool, quick: bool) -> void:
	_serial += 1
	var serial: int = _serial
	_moving = true
	var duration: float = quick_s if quick else slow_s
	if opening and quick:
		_noise(sfx_open_quick, 1.0)
	elif opening:
		_noise(sfx_open_slow, 1.0)
	elif quick:
		_noise(sfx_close_quick, quick_close_pitch)
	else:
		_noise(sfx_close_slow, slow_close_pitch)
	if not quick and sfx_stop != &"":
		_later(stop_at_s, _play_stop.bind(serial))
	if opening:
		_show_contents(true)
	_animate(opening, duration).finished.connect(_on_move_done.bind(serial, opening))


func _animate(opening: bool, duration_s: float) -> Tween:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var time: float = maxf(duration_s, 0.01)
	if _slide != null:
		var z: float = -slide_m if opening else 0.0
		_tween.tween_property(_slide, ^"position:z", z, time)
	elif _hinge != null:
		var yaw: float = _open_yaw() if opening else 0.0
		_tween.tween_property(_hinge, ^"rotation_degrees:y", yaw, time)
	else:
		_tween.tween_interval(time)
	return _tween


func _on_move_done(serial: int, opening: bool) -> void:
	if serial != _serial:
		return
	_moving = false
	_open = opening
	if not opening:
		_show_contents(false)
	availability_changed.emit()


## Contents are seen while the storage is open (or opening), hidden while it is shut; they stay
## collider-less and never targets of their own either way.
func _show_contents(shown: bool) -> void:
	_prune_contents()
	for pickup: Pickup in _contents:
		pickup.visible = shown


func _play_stop(serial: int) -> void:
	if serial == _serial and _world_live():
		Sfx.play(sfx_stop, get_focus_position(), stop_db, stop_pitch)


## Cabinet door: swings out toward -Z, away from its hinge.
func _open_yaw() -> float:
	return -open_angle if hinge_side == "right" else open_angle


func _apply_front() -> void:
	var box: BoxMesh = BoxMesh.new()
	box.size = front_size
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = front_size
	_front_shape.shape = shape
	var material_id: StringName = front_material
	if room_id == Ids.ROOM_KITCHEN and kitchen_front_material != &"":
		material_id = kitchen_front_material
	var old: BoxMesh = _front_mesh.mesh as BoxMesh
	if old != null:
		box.material = old.material
	if material_id != &"" and ResourceLoader.exists(MATERIAL_DIR + String(material_id) + ".tres"):
		box.material = load(MATERIAL_DIR + String(material_id) + ".tres") as Material
	_front_mesh.mesh = box
	if _hinge != null:
		var half: float = front_size.x * 0.5
		_hinge.position.x = half if hinge_side == "right" else -half
		_front.position.x = -_hinge.position.x
	var tray: MeshInstance3D = get_node_or_null(^"Slide/Tray") as MeshInstance3D
	if tray != null and tray.mesh is BoxMesh:
		var tray_box: BoxMesh = (tray.mesh as BoxMesh).duplicate() as BoxMesh
		tray_box.size = Vector3(maxf(front_size.x - 0.06, 0.05), 0.01, maxf(slide_m - 0.02, 0.05))
		tray.mesh = tray_box
		tray.position = Vector3(0.0, -front_size.y * 0.5 + 0.01, tray_box.size.z * 0.5 + 0.01)
	var focus: Node3D = get_node_or_null(^"Focus") as Node3D
	if focus != null and _slide != null:
		focus.position = Vector3(0.0, 0.0, -front_size.z)


func _collect_contents() -> void:
	if instance_id == &"" or not is_inside_tree():
		return
	for item: Interactable in Level.get_interactables(Ids.TYPE_PICKUP):
		var pickup: Pickup = item as Pickup
		if pickup == null or pickup.container_id != instance_id or _contents.has(pickup):
			continue
		pickup.set_contained(true)
		if pickup.get_parent() != _contents_anchor:
			pickup.reparent(_contents_anchor, true)
			Level.register(pickup)  # re-parenting left the tree for a moment and unregistered it
		_contents.append(pickup)
	availability_changed.emit()


func _prune_contents() -> void:
	for i: int in range(_contents.size() - 1, -1, -1):
		if not is_instance_valid(_contents[i]) or _contents[i].is_queued_for_deletion():
			_contents.remove_at(i)


func _find_front() -> StaticBody3D:
	var front: Node = get_node_or_null(^"Slide/Front")
	if front == null:
		front = get_node_or_null(^"Hinge/Front")
	return front as StaticBody3D


func _find_contents() -> Node3D:
	var anchor: Node = get_node_or_null(^"Slide/Contents")
	if anchor == null:
		anchor = get_node_or_null(^"Contents")
	return anchor as Node3D


func _noise(group: StringName, pitch: float) -> void:
	if group != &"":
		Sfx.play_noise(group, get_focus_position(), self, -1.0, 0.0, pitch)


func _later(delay_s: float, callback: Callable) -> void:
	if delay_s <= 0.0 or not is_inside_tree():
		callback.call()
		return
	get_tree().create_timer(delay_s, false, true).timeout.connect(callback)


func _world_live() -> bool:
	return Game.state != Ids.STATE_DEAD and Game.state != Ids.STATE_ESCAPED
