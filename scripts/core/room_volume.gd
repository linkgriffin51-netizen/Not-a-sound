class_name RoomVolume
extends Area3D
## One room (tech.md 3.9, 4.4). Children: one or more CollisionShape3D with a BoxShape3D (level_art
## A1.5's boxes; never overlapping another room's). Layer `rooms` (32), not monitoring. Reverb uses
## the built-in Area3D properties reverb_bus_enabled / _name / _amount / _uniformity, set by the level.

## Tolerance of the analytic point test (metres): a point on a shared face is inside both rooms, and
## Level.room_at gives it to the one earlier in Ids.ROOMS.
const EPSILON: float = 0.0001

@export var room_id: StringName = &""
@export var floor_y: float = 0.0
@export var ambience_layers: Dictionary = {}  # loop group (String) -> volume_db (float); from sound.md 9.1


func _ready() -> void:
	collision_layer = Ids.LAYER_ROOMS
	collision_mask = 0
	monitoring = false
	Level.register(self)


func _exit_tree() -> void:
	Level.unregister(self)


func contains_point(point: Vector3) -> bool:
	for shape_node: CollisionShape3D in _box_nodes():
		var local: Vector3 = shape_node.global_transform.affine_inverse() * point
		var half: Vector3 = (shape_node.shape as BoxShape3D).size * 0.5
		if (
			absf(local.x) <= half.x + EPSILON
			and absf(local.y) <= half.y + EPSILON
			and absf(local.z) <= half.z + EPSILON
		):
			return true
	return false


## 0 inside; else the distance to the nearest box (INF without boxes).
func distance_to_point(point: Vector3) -> float:
	var best: float = INF
	for shape_node: CollisionShape3D in _box_nodes():
		var local: Vector3 = shape_node.global_transform.affine_inverse() * point
		var half: Vector3 = (shape_node.shape as BoxShape3D).size * 0.5
		var outside: Vector3 = Vector3(
			maxf(absf(local.x) - half.x, 0.0),
			maxf(absf(local.y) - half.y, 0.0),
			maxf(absf(local.z) - half.z, 0.0)
		)
		best = minf(best, outside.length())
	return best


## Floor area: the sum of the boxes' horizontal footprints.
func get_area_m2() -> float:
	var total: float = 0.0
	for shape_node: CollisionShape3D in _box_nodes():
		var size: Vector3 = (shape_node.shape as BoxShape3D).size
		total += size.x * size.z
	return total


## A random point on the floor (y = floor_y), inside a box (boxes weighted by area).
func get_random_point() -> Vector3:
	var boxes: Array[CollisionShape3D] = _box_nodes()
	if boxes.is_empty():
		return Vector3(global_position.x, floor_y, global_position.z)
	var pick: float = randf() * get_area_m2()
	var chosen: CollisionShape3D = boxes[boxes.size() - 1]
	for shape_node: CollisionShape3D in boxes:
		var size: Vector3 = (shape_node.shape as BoxShape3D).size
		pick -= size.x * size.z
		if pick <= 0.0:
			chosen = shape_node
			break
	var half: Vector3 = (chosen.shape as BoxShape3D).size * 0.5
	var local: Vector3 = Vector3(randf_range(-half.x, half.x), 0.0, randf_range(-half.z, half.z))
	var point: Vector3 = chosen.global_transform * local
	point.y = floor_y
	return point


## Global boxes (axis-aligned bounds of each box shape).
func get_boxes() -> Array[AABB]:
	var result: Array[AABB] = []
	for shape_node: CollisionShape3D in _box_nodes():
		var size: Vector3 = (shape_node.shape as BoxShape3D).size
		var local_box: AABB = AABB(-size * 0.5, size)
		result.append(shape_node.global_transform * local_box)
	return result


func _box_nodes() -> Array[CollisionShape3D]:
	var result: Array[CollisionShape3D] = []
	for child: Node in get_children():
		var shape_node: CollisionShape3D = child as CollisionShape3D
		if shape_node != null and not shape_node.disabled and shape_node.shape is BoxShape3D:
			result.append(shape_node)
	return result
