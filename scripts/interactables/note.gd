class_name Note
extends Interactable
## A note (tech.md 5.6; brief 2.4; sound.md 4.6; level_art A5.3). TAP "read": the paper sound with its
## noise (note_pickup, 2D on UI so the reading pause does not cut it; EVENT 0.03), Game.open_note, then
## the note hides itself and is freed when the reading screen closes.
## Scene: Visual (Paper + Corner meshes and Body, a StaticBody3D on layer 16). A drawing note
## (note_03) stands on the wall: Visual turns upright, facing -Z, with the crayon drawing material.

@export var sfx_pickup: StringName = &"note_pickup"
@export var pickup_loudness: float = -1.0  # -1 = the manifest value (0.03, brief 6.3)
@export var drawing_note_ids: Array[StringName] = [&"note_03"]  # shown as a drawing on the wall
@export var drawing_material: Material = preload("res://assets/materials/crayon_drawing.tres")
@export var drawing_size: Vector2 = Vector2(0.30, 0.22)  # level_art A4: the crayon drawing quad

var _read: bool = false

@onready var _visual: Node3D = $Visual
@onready var _paper: MeshInstance3D = $Visual/Paper
@onready var _corner: MeshInstance3D = $Visual/Corner
@onready var _body: StaticBody3D = $Visual/Body


func _ready() -> void:
	if interactable_type == &"":
		interactable_type = Ids.TYPE_NOTE
	super()
	if drawing_note_ids.has(instance_id):
		# The paper's face turns to -Z with the image upright (+V down, +U to the viewer's right).
		_visual.rotation_degrees = Vector3(90.0, 180.0, 0.0)
		_paper.material_override = drawing_material
		_corner.visible = false
		_resize_drawing()
	Game.note_closed.connect(_on_note_closed)


func get_prompt(_actor: PlayerBase) -> String:
	return GameText.get_text(GameText.PROMPTS, &"read")


func can_interact(_actor: PlayerBase) -> bool:
	return enabled and not _read


func interact(actor: PlayerBase, mode: StringName) -> void:
	if not can_interact(actor):
		return
	super(actor, mode)
	_read = true
	if sfx_pickup != &"":
		Sfx.play_noise(sfx_pickup, global_position, self, pickup_loudness)
	Game.open_note(instance_id)
	visible = false
	_body.collision_layer = 0
	availability_changed.emit()


func is_read() -> bool:
	return _read


## The drawing is larger than a note: its quad and collider take `drawing_size`.
func _resize_drawing() -> void:
	var plane: PlaneMesh = (_paper.mesh as PlaneMesh).duplicate() as PlaneMesh
	plane.size = drawing_size
	_paper.mesh = plane
	var shape_node: CollisionShape3D = _body.get_node(^"Shape") as CollisionShape3D
	var box: BoxShape3D = (shape_node.shape as BoxShape3D).duplicate() as BoxShape3D
	box.size = Vector3(drawing_size.x, box.size.y, drawing_size.y)
	shape_node.shape = box


func _on_note_closed(note_id: StringName) -> void:
	if _read and note_id == instance_id:
		queue_free()
