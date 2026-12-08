class_name StalkerLocomotion
extends Node
## Path following on the baked navigation mesh and door shoving (tech.md section 6, 5.7). The body
## is moved kinematically along the NavigationAgent3D path (no move_and_slide); doors are not in the
## mesh: the DoorRay finds a closed leaf in its way and the 1.0 s shove opens it.

signal arrived
signal unreachable
signal door_shoved(door: DoorBase)

@export var turn_rate_deg: float = 360.0
@export var chase_turn_rate_deg: float = 720.0
## A snapped target more than this above or below its room's floor is snapped again (section 6).
@export var floor_tolerance_m: float = 0.3
## Rings searched (metres) when a target must be snapped again from the room's floor.
@export var resnap_radius_m: float = 3.0
@export var resnap_step_m: float = 0.5
## The DoorRay counts only while it faces within this of its travel direction.
@export var door_facing_deg: float = 45.0
## Path-length queries allowed per second (section 6.7); beyond it a straight line is used.
@export var path_queries_per_s: float = 4.0

## Turns at chase_turn_rate_deg while true (the Brain sets it in chase).
var fast_turn: bool = false
## The DoorRay check runs while true (the breakout walk turns it off: it walks up to its own door).
var door_check: bool = true
var speed: float = 0.0
var halted: bool = false

var _stalker: Stalker = null
var _agent: NavigationAgent3D = null
var _ray: RayCast3D = null
var _moving: bool = false
var _target: Vector3 = Vector3.ZERO
var _straight: bool = false
var _travelled_m: float = 0.0
var _face_yaw: float = 0.0
var _has_face: bool = false
var _shove_t: float = -1.0
var _shove_door: DoorBase = null
var _shove_landed: bool = false
var _tokens: float = 4.0
var _unreachable_pending: bool = false


func setup(owner_stalker: Stalker) -> void:
	_stalker = owner_stalker
	_agent = owner_stalker.nav_agent
	_ray = owner_stalker.door_ray
	_tokens = path_queries_per_s


## Accepts `target` (section 6.5 checks) and walks there at `speed`. false (and `unreachable`
## on the next frame) when it is refused.
func move_to(target: Vector3, move_speed: float, allow_cellar: bool = false) -> bool:
	if halted:
		return false
	speed = move_speed
	var resolved: Vector3 = resolve_target(target)
	if not resolved.is_finite() or not _accepts(resolved, allow_cellar):
		stop()
		_unreachable_pending = true
		return false
	_target = resolved
	_straight = not _has_mesh()
	if not _straight:
		_agent.target_position = resolved
	_moving = true
	_shove_t = -1.0
	_has_face = false
	return true


func stop() -> void:
	_moving = false
	_shove_t = -1.0
	_shove_door = null


func halt() -> void:
	halted = true
	stop()


func is_moving() -> bool:
	return _moving or _shove_t >= 0.0


func is_shoving() -> bool:
	return _shove_t >= 0.0


func get_target() -> Vector3:
	return _target


## Metres walked since the last call (the Audio counts strides with it).
func take_travelled() -> float:
	var value: float = _travelled_m
	_travelled_m = 0.0
	return value


## Turns (at the turn rate) until it faces `point`; while walking it faces the way it walks.
func face_toward(point: Vector3) -> void:
	var flat: Vector3 = point - _stalker.global_position
	flat.y = 0.0
	if flat.length_squared() < 0.0001:
		return
	face_direction(flat)


func face_direction(direction: Vector3) -> void:
	var flat: Vector3 = Vector3(direction.x, 0.0, direction.z)
	if flat.length_squared() < 0.0001:
		return
	_face_yaw = _yaw_of(flat)
	_has_face = true


## Is it facing `point` within `tolerance_deg`?
func is_facing(point: Vector3, tolerance_deg: float = 10.0) -> bool:
	var flat: Vector3 = point - _stalker.global_position
	flat.y = 0.0
	if flat.length_squared() < 0.0001:
		return true
	return rad_to_deg(_stalker.get_facing().angle_to(flat.normalized())) <= tolerance_deg


## Projected to its room's floor and snapped to the mesh (section 6.5); Vector3.INF if no floor.
func resolve_target(target: Vector3) -> Vector3:
	if not _has_mesh():
		return target
	var map: RID = _map()
	var room_id: StringName = Level.room_at(target)
	var volume: RoomVolume = Level.get_room(room_id)
	var exempt: bool = volume == null or room_id == Ids.ROOM_CELLAR_STAIRS
	var point: Vector3 = target
	if not exempt:
		point.y = volume.floor_y
	var snapped: Vector3 = NavigationServer3D.map_get_closest_point(map, point)
	if exempt or absf(snapped.y - volume.floor_y) <= floor_tolerance_m:
		return snapped
	return _resnap(map, point, volume)


## Path length in metres (section 6.7), at most path_queries_per_s queries per second; beyond that,
## or without a mesh, the straight-line distance. INF when there is no path.
func path_length(from: Vector3, to: Vector3) -> float:
	if not _has_mesh() or _tokens < 1.0:
		return from.distance_to(to)
	_tokens -= 1.0
	var map: RID = _map()
	var start: Vector3 = NavigationServer3D.map_get_closest_point(map, from)
	var end: Vector3 = NavigationServer3D.map_get_closest_point(map, to)
	var path: PackedVector3Array = NavigationServer3D.map_get_path(map, start, end, true)
	if path.is_empty():
		return INF
	var total: float = 0.0
	for i: int in range(1, path.size()):
		total += path[i - 1].distance_to(path[i])
	if path[path.size() - 1].distance_to(end) > 1.0:
		return INF
	return total


func _physics_process(delta: float) -> void:
	_tokens = minf(_tokens + path_queries_per_s * delta, path_queries_per_s)
	if _unreachable_pending:
		_unreachable_pending = false
		unreachable.emit()
	if halted or _stalker == null or not Game.is_playing():
		return
	if _shove_t >= 0.0:
		_shove_tick(delta)
	elif _moving:
		_move_tick(delta)
	elif _has_face:
		_turn_toward(_face_yaw, delta)


func _move_tick(delta: float) -> void:
	var here: Vector3 = _stalker.global_position
	var next: Vector3 = _target
	if not _straight:
		next = _agent.get_next_path_position()
		if _agent.is_navigation_finished():
			_finish()
			return
	var to_next: Vector3 = next - here
	if _door_in_way(to_next):
		return
	var step: float = speed * delta
	var moved: Vector3 = to_next if to_next.length() <= step else to_next.normalized() * step
	_stalker.global_position = here + moved
	_travelled_m += moved.length()
	var flat: Vector3 = Vector3(moved.x, 0.0, moved.z)
	if flat.length_squared() > 0.000001:
		_turn_toward(_yaw_of(flat), delta)
	if _straight and _stalker.global_position.distance_to(_target) < 0.05:
		_finish()


func _finish() -> void:
	_moving = false
	arrived.emit()


## Section 6.6: a closed leaf in the way is shoved (1.0 s); one that cannot be forced stops it.
func _door_in_way(travel: Vector3) -> bool:
	var door: DoorBase = _blocking_door(travel)
	if door == null:
		return false
	if door.can_be_forced():
		_shove_t = 0.0
		_shove_door = door
		_shove_landed = false
		door_shoved.emit(door)
		return true
	_moving = false
	unreachable.emit()
	return true


## The closed door the DoorRay hits, only while it faces the way it travels (a door it merely turns
## past is not in its way); else null.
func _blocking_door(travel: Vector3) -> DoorBase:
	var flat: Vector3 = Vector3(travel.x, 0.0, travel.z)
	if _ray == null or not door_check or flat.length_squared() < 0.000001:
		return null
	if rad_to_deg(_stalker.get_facing().angle_to(flat.normalized())) > door_facing_deg:
		return null
	_ray.force_raycast_update()
	if not _ray.is_colliding():
		return null
	var door: DoorBase = Interactable.find_for(_ray.get_collider() as Node) as DoorBase
	if door == null or not door.blocks_sound():
		return null
	return door


func _shove_tick(delta: float) -> void:
	_shove_t += delta
	if not _shove_landed and _shove_t >= _stalker.door_shove_land_s:
		_shove_landed = true
		if _shove_door != null and is_instance_valid(_shove_door) and _shove_door.can_be_forced():
			_shove_door.force_open(_stalker)
	if _shove_t >= _stalker.door_shove_s:
		_shove_t = -1.0
		_shove_door = null
		if _moving and not _straight:
			_agent.target_position = _target


func _accepts(point: Vector3, allow_cellar: bool) -> bool:
	if Level.floor_at(point) < 0 and not allow_cellar:
		return false
	var own_room: StringName = Level.room_at(_stalker.global_position)
	return Level.can_stalker_reach(own_room, Level.room_at(point))


func _resnap(map: RID, point: Vector3, volume: RoomVolume) -> Vector3:
	var best: Vector3 = Vector3.INF
	var best_distance: float = INF
	var radius: float = resnap_step_m
	while radius <= resnap_radius_m + 0.001:
		for i: int in 8:
			var angle: float = TAU * float(i) / 8.0
			var probe: Vector3 = point + Vector3(cos(angle), 0.0, sin(angle)) * radius
			probe.y = volume.floor_y
			var snapped: Vector3 = NavigationServer3D.map_get_closest_point(map, probe)
			if absf(snapped.y - volume.floor_y) > floor_tolerance_m:
				continue
			var distance: float = Vector2(snapped.x - point.x, snapped.z - point.z).length()
			if distance < best_distance:
				best_distance = distance
				best = snapped
		if best.is_finite():
			return best
		radius += resnap_step_m
	return best


func _turn_toward(yaw: float, delta: float) -> void:
	var rate: float = chase_turn_rate_deg if fast_turn else turn_rate_deg
	_stalker.rotation.y = rotate_toward(_stalker.rotation.y, yaw, deg_to_rad(rate) * delta)


func _yaw_of(direction: Vector3) -> float:
	return atan2(-direction.x, -direction.z)


func _map() -> RID:
	return _stalker.get_world_3d().navigation_map


func _has_mesh() -> bool:
	if _stalker == null or not _stalker.is_inside_tree():
		return false
	return not NavigationServer3D.map_get_regions(_map()).is_empty()
