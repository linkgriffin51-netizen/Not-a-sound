class_name HazardZone
extends Area3D
## A floor hazard or the dark zone (tech.md 3.9). Children: one or more CollisionShape3D with a
## BoxShape3D. Layer `hazards` (64); only a dark_zone monitors (mask 4, the player): its
## body_entered / body_exited of a PlayerBase call player.set_in_dark_zone(true / false).

signal active_changed(active: bool)

## Tolerance of the analytic point test (metres).
const EPSILON: float = 0.0001

@export var instance_id: StringName = &""
@export_enum("creaky_board", "creaky_tread", "debris_patch", "dark_zone")
var zone_type: String = "creaky_board"
@export var active: bool = true
@export var activate_on_cue: StringName = &""  # e.g. s2_burst for the kitchen debris
@export var visual_path: NodePath  # node shown only while active


func _ready() -> void:
	collision_layer = Ids.LAYER_HAZARDS
	monitorable = true
	var is_dark: bool = zone_type == "dark_zone"
	collision_mask = Ids.LAYER_PLAYER if is_dark else 0
	monitoring = is_dark
	if is_dark:
		body_entered.connect(_on_body_entered)
		body_exited.connect(_on_body_exited)
	if activate_on_cue != &"":
		Game.cue_fired.connect(_on_cue_fired)
	_update_visual()
	Level.register(self)


func _exit_tree() -> void:
	Level.unregister(self)


func set_active(value: bool) -> void:
	if active == value:
		return
	active = value
	_update_visual()
	if zone_type == "dark_zone" and is_inside_tree() and monitoring:
		for body: Node3D in get_overlapping_bodies():
			if body is PlayerBase:
				(body as PlayerBase).set_in_dark_zone(active)
	active_changed.emit(active)


## Analytic test against the box shapes (inactive zones contain points too).
func contains_point(point: Vector3) -> bool:
	for child: Node in get_children():
		var shape_node: CollisionShape3D = child as CollisionShape3D
		if shape_node == null or shape_node.disabled:
			continue
		var box: BoxShape3D = shape_node.shape as BoxShape3D
		if box == null:
			continue
		var local: Vector3 = shape_node.global_transform.affine_inverse() * point
		var half: Vector3 = box.size * 0.5
		if (
			absf(local.x) <= half.x + EPSILON
			and absf(local.y) <= half.y + EPSILON
			and absf(local.z) <= half.z + EPSILON
		):
			return true
	return false


func _update_visual() -> void:
	if visual_path.is_empty():
		return
	var visual: Node3D = get_node_or_null(visual_path) as Node3D
	if visual != null:
		visual.visible = active


func _on_cue_fired(cue_id: StringName) -> void:
	if cue_id == activate_on_cue:
		set_active(true)


func _on_body_entered(body: Node3D) -> void:
	if active and body is PlayerBase:
		(body as PlayerBase).set_in_dark_zone(true)


func _on_body_exited(body: Node3D) -> void:
	if body is PlayerBase:
		(body as PlayerBase).set_in_dark_zone(false)
