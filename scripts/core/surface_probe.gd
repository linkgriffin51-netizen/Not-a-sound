class_name SurfaceProbe
extends RefCounted
## Floor surface and hazard under a point (tech.md 3.9, 4.7). Physics frame only.


class Hit:
	extends RefCounted
	var on_floor: bool
	var surface_id: StringName  # debris if inside an active debris_patch; default wood
	var hazard_type: StringName  # &"", creaky_board or creaky_tread
	var hazard: HazardZone
	var floor_y: float


const RAY_UP_M: float = 0.5
const RAY_DOWN_M: float = 1.0
const POINT_UP_M: float = 0.1
const MAX_HAZARDS: int = 8

static var _ray: PhysicsRayQueryParameters3D = null
static var _point: PhysicsPointQueryParameters3D = null


## Ray from foot + 0.5 m up to 1.0 m below, mask world -> nearest FloorSurface ancestor of the
## collider; point query at foot + 0.1 m up, mask hazards, areas only -> active HazardZones.
static func probe(space: PhysicsDirectSpaceState3D, foot_position: Vector3) -> Hit:
	var hit: Hit = Hit.new()
	hit.on_floor = false
	hit.surface_id = Ids.SURFACE_WOOD
	hit.hazard_type = &""
	hit.hazard = null
	hit.floor_y = foot_position.y
	if space == null:
		return hit
	if _ray == null:
		_ray = PhysicsRayQueryParameters3D.new()
		_ray.collision_mask = Ids.LAYER_WORLD
		_ray.collide_with_areas = false
		_ray.collide_with_bodies = true
	_ray.from = foot_position + Vector3.UP * RAY_UP_M
	_ray.to = foot_position + Vector3.DOWN * RAY_DOWN_M
	var result: Dictionary = space.intersect_ray(_ray)
	if not result.is_empty():
		hit.on_floor = true
		hit.floor_y = (result["position"] as Vector3).y
		var surface: FloorSurface = _find_surface(result.get("collider") as Node)
		if surface != null:
			hit.surface_id = StringName(surface.surface_id)
	for zone: HazardZone in _active_zones(space, foot_position):
		if zone.zone_type == "debris_patch":
			hit.surface_id = Ids.SURFACE_DEBRIS
		elif (
			hit.hazard == null
			and (zone.zone_type == "creaky_board" or zone.zone_type == "creaky_tread")
		):
			hit.hazard = zone
			hit.hazard_type = StringName(zone.zone_type)
	return hit


## The point query alone: the active creaky_board / creaky_tread the feet are in, or null.
static func creaky_at(space: PhysicsDirectSpaceState3D, foot_position: Vector3) -> HazardZone:
	if space == null:
		return null
	for zone: HazardZone in _active_zones(space, foot_position):
		if zone.zone_type == "creaky_board" or zone.zone_type == "creaky_tread":
			return zone
	return null


static func _active_zones(
	space: PhysicsDirectSpaceState3D, foot_position: Vector3
) -> Array[HazardZone]:
	var zones: Array[HazardZone] = []
	if _point == null:
		_point = PhysicsPointQueryParameters3D.new()
		_point.collision_mask = Ids.LAYER_HAZARDS
		_point.collide_with_areas = true
		_point.collide_with_bodies = false
	_point.position = foot_position + Vector3.UP * POINT_UP_M
	for result: Dictionary in space.intersect_point(_point, MAX_HAZARDS):
		var zone: HazardZone = result.get("collider") as HazardZone
		if zone != null and zone.active:
			zones.append(zone)
	return zones


static func _find_surface(node: Node) -> FloorSurface:
	var current: Node = node
	while current != null:
		if current is FloorSurface:
			return current as FloorSurface
		current = current.get_parent()
	return null
