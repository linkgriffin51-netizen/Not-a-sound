extends Node
## World registry and room graph (tech.md 3.5). Autoload `Level`.
## Base classes register themselves in _ready and unregister in _exit_tree; the level root calls
## finish_setup() after the nav bake. Lookups are valid once `level_ready` has fired.

signal level_ready
signal level_cleared
signal player_room_changed(room_id: StringName, previous: StringName)
signal door_state_changed(door: DoorBase, state: StringName)
signal light_state_changed(light: LightBase, state: StringName)

enum Acoustic { SAME_ROOM, OPEN_PATH, BLOCKED, OTHER_FLOOR }

## Seconds between two samples of the tracked node's room (10 Hz).
const SAMPLE_INTERVAL_S: float = 0.1
## Samples in a row that must agree before player_room changes.
const SAMPLES_TO_CHANGE: int = 2
## room_at: a point in no volume belongs to the nearest room within this distance.
const NEAREST_ROOM_M: float = 1.0
## Graph search: path lengths (in edges) that decide the acoustic class.
const OPEN_PATH_MAX_SAME_FLOOR: int = 3
const OPEN_PATH_MAX_OTHER_FLOOR: int = 1

var is_ready: bool = false
var player_room: StringName = &""  # room of the tracked node, sampled at 10 Hz, changes after 2 equal samples
var floor_split_y: float = Balance.FLOOR_SPLIT_Y

var _rooms: Dictionary = {}  # room id -> RoomVolume
var _room_order: Array[RoomVolume] = []  # Ids.ROOMS order, unknown ids after
var _openings: Array[RoomOpening] = []
var _interactables: Array[Interactable] = []
var _hazards: Array[HazardZone] = []
var _ids: Dictionary = {}  # instance id / point id -> Node
var _points: Dictionary = {}  # point id -> Node3D
var _edges: Array[Dictionary] = []  # { "a": StringName, "b": StringName, "door": DoorBase or null }
var _edges_dirty: bool = true
var _tracked: Node3D = null
var _sample_left_s: float = 0.0
var _candidate_room: StringName = &""
var _candidate_count: int = 0


func _physics_process(delta: float) -> void:
	if _tracked == null:
		return
	if not is_instance_valid(_tracked) or not _tracked.is_inside_tree():
		_tracked = null
		return
	_sample_left_s -= delta
	if _sample_left_s > 0.0:
		return
	_sample_left_s += SAMPLE_INTERVAL_S
	_sample_tracked()


## RoomVolume, RoomOpening, Interactable (by instance_id), HazardZone.
func register(node: Node) -> void:
	if node is RoomVolume:
		_register_room(node as RoomVolume)
	elif node is RoomOpening:
		if not _openings.has(node):
			_openings.append(node as RoomOpening)
		_edges_dirty = true
	elif node is Interactable:
		var item: Interactable = node as Interactable
		if not _interactables.has(item):
			_interactables.append(item)
		_register_id(item.instance_id, item)
		if item is DoorBase:
			_edges_dirty = true
	elif node is HazardZone:
		var zone: HazardZone = node as HazardZone
		if not _hazards.has(zone):
			_hazards.append(zone)
		_register_id(zone.instance_id, zone)
	else:
		push_warning("Level.register: %s is not a registrable node" % node)


func unregister(node: Node) -> void:
	if node is RoomVolume:
		var volume: RoomVolume = node as RoomVolume
		_room_order.erase(volume)
		if _rooms.get(volume.room_id) == volume:
			_rooms.erase(volume.room_id)
	elif node is RoomOpening:
		_openings.erase(node)
		_edges_dirty = true
	elif node is Interactable:
		var item: Interactable = node as Interactable
		_interactables.erase(item)
		_unregister_id(item.instance_id, item)
		if item is DoorBase:
			_edges_dirty = true
	elif node is HazardZone:
		var zone: HazardZone = node as HazardZone
		_hazards.erase(zone)
		_unregister_id(zone.instance_id, zone)


## Registers a Marker3D (or any Node3D) by its node name.
func register_point(point: Node3D) -> void:
	if point == null:
		return
	var id: StringName = StringName(point.name)
	_points[id] = point
	_register_id(id, point)


## Forgets everything and emits level_cleared.
func clear() -> void:
	_rooms.clear()
	_room_order.clear()
	_openings.clear()
	_interactables.clear()
	_hazards.clear()
	_ids.clear()
	_points.clear()
	_edges.clear()
	_edges_dirty = true
	_tracked = null
	_candidate_room = &""
	_candidate_count = 0
	is_ready = false
	player_room = &""
	level_cleared.emit()


## Called by the level root after the nav bake; emits level_ready.
func finish_setup() -> void:
	_edges_dirty = true
	is_ready = true
	level_ready.emit()


## The node whose room is player_room: the player in play, the title camera on the title screen.
func set_tracked(node: Node3D) -> void:
	_tracked = node
	_candidate_room = &""
	_candidate_count = 0
	_sample_left_s = 0.0


## Interactables, hazards and points share one id space.
func get_by_id(id: StringName) -> Node:
	var value: Variant = _ids.get(id)
	if value == null:
		return null
	if not is_instance_valid(value):
		_ids.erase(id)
		return null
	return value as Node


func get_interactables(type: StringName = &"") -> Array[Interactable]:
	var result: Array[Interactable] = []
	for item: Interactable in _interactables:
		if type == &"" or item.interactable_type == type:
			result.append(item)
	return result


func get_doors() -> Array[DoorBase]:
	var result: Array[DoorBase] = []
	for item: Interactable in _interactables:
		if item is DoorBase:
			result.append(item as DoorBase)
	return result


func get_lights() -> Array[LightBase]:
	var result: Array[LightBase] = []
	for item: Interactable in _interactables:
		if item is LightBase:
			result.append(item as LightBase)
	return result


func get_hiding_spots(room_id: StringName = &"") -> Array[HidingSpotBase]:
	var result: Array[HidingSpotBase] = []
	for item: Interactable in _interactables:
		if item is HidingSpotBase and (room_id == &"" or item.room_id == room_id):
			result.append(item as HidingSpotBase)
	return result


func get_hazards(zone_type: StringName = &"") -> Array[HazardZone]:
	var result: Array[HazardZone] = []
	for zone: HazardZone in _hazards:
		if zone_type == &"" or StringName(zone.zone_type) == zone_type:
			result.append(zone)
	return result


func get_point(id: StringName) -> Node3D:
	var value: Variant = _points.get(id)
	if value == null:
		return null
	if not is_instance_valid(value):
		_points.erase(id)
		return null
	return value as Node3D


## Every registered point whose id starts with `prefix`, sorted by id (as text: patrol_kitchen_1
## before patrol_kitchen_2).
func get_points(prefix: String) -> Array[Node3D]:
	var ids: PackedStringArray = PackedStringArray()
	for id: StringName in _points.keys():
		if String(id).begins_with(prefix):
			ids.append(String(id))
	ids.sort()  # by text: sorting StringNames in 4.4 does not sort alphabetically
	var result: Array[Node3D] = []
	for id: String in ids:
		var point: Node3D = get_point(StringName(id))
		if point != null:
			result.append(point)
	return result


func get_room(room_id: StringName) -> RoomVolume:
	var value: Variant = _rooms.get(room_id)
	if value == null or not is_instance_valid(value):
		return null
	return value as RoomVolume


func get_rooms() -> Array[RoomVolume]:
	return _room_order.duplicate()


## Analytic box test, rooms tried in Ids.ROOMS order (first match wins); in none: the nearest room
## within 1.0 m; else &"".
func room_at(position: Vector3) -> StringName:
	for volume: RoomVolume in _room_order:
		if volume.contains_point(position):
			return volume.room_id
	var best: StringName = &""
	var best_distance: float = INF
	for volume: RoomVolume in _room_order:
		var distance: float = volume.distance_to_point(position)
		# Strictly nearer only: on a tie the room earlier in Ids.ROOMS keeps it.
		if distance <= NEAREST_ROOM_M and distance < best_distance:
			best_distance = distance
			best = volume.room_id
	return best


## -1 if position.y < floor_split_y (the cellar level), else 0.
func floor_at(position: Vector3) -> int:
	return -1 if position.y < floor_split_y else 0


## Any registered light of that room is `on`.
func is_room_lit(room_id: StringName) -> bool:
	for item: Interactable in _interactables:
		if item is LightBase and item.room_id == room_id and (item as LightBase).is_on():
			return true
	return false


## Rooms joined to `room_id` by any door (whatever its state) or opening.
func get_adjacent_rooms(room_id: StringName) -> Array[StringName]:
	var result: Array[StringName] = []
	for edge: Dictionary in _get_edges():
		var other: StringName = &""
		if edge["a"] == room_id:
			other = edge["b"]
		elif edge["b"] == room_id:
			other = edge["a"]
		if other != &"" and not result.has(other):
			result.append(other)
	return result


## Breadth-first search over openings and doors that are not `locked`.
func can_stalker_reach(from_room: StringName, to_room: StringName) -> bool:
	if from_room == to_room:
		return true
	if from_room == &"" or to_room == &"":
		return true  # an unknown room is never a reason to refuse
	return _path_length(from_room, to_room, false) >= 0


## How a sound at source_position reaches a listener at listener_position (tech.md 3.5, 4.5).
func get_acoustic(listener_position: Vector3, source_position: Vector3) -> Acoustic:
	var listener_room: StringName = room_at(listener_position)
	var source_room: StringName = room_at(source_position)
	if listener_room == source_room or listener_room == &"" or source_room == &"":
		return Acoustic.SAME_ROOM
	var n: int = _path_length(listener_room, source_room, true)
	var reachable: bool = n >= 0
	if floor_at(listener_position) == floor_at(source_position):
		if reachable and n <= OPEN_PATH_MAX_SAME_FLOOR:
			return Acoustic.OPEN_PATH
		return Acoustic.BLOCKED
	if reachable and n <= OPEN_PATH_MAX_OTHER_FLOOR:
		return Acoustic.OPEN_PATH
	return Acoustic.OTHER_FLOOR


func notify_door_state(door: DoorBase) -> void:
	door_state_changed.emit(door, door.get_state())


func notify_light_state(light: LightBase) -> void:
	light_state_changed.emit(light, light.get_state())


func _register_room(volume: RoomVolume) -> void:
	if _room_order.has(volume):
		return
	var existing: Variant = _rooms.get(volume.room_id)
	if existing != null and is_instance_valid(existing) and existing != volume:
		push_warning("Level: two RoomVolumes for room '%s'" % volume.room_id)
	_rooms[volume.room_id] = volume
	_room_order.append(volume)
	_room_order.sort_custom(_room_sorts_before)


func _room_sorts_before(a: RoomVolume, b: RoomVolume) -> bool:
	var ia: int = Ids.ROOMS.find(a.room_id)
	var ib: int = Ids.ROOMS.find(b.room_id)
	if ia < 0:
		ia = Ids.ROOMS.size()
	if ib < 0:
		ib = Ids.ROOMS.size()
	return ia < ib


func _register_id(id: StringName, node: Node) -> void:
	if id == &"":
		return
	var existing: Variant = _ids.get(id)
	if existing != null and is_instance_valid(existing) and existing != node:
		push_warning("Level: id '%s' registered twice" % id)
	_ids[id] = node


func _unregister_id(id: StringName, node: Node) -> void:
	if id != &"" and _ids.get(id) == node:
		_ids.erase(id)


func _get_edges() -> Array[Dictionary]:
	if not _edges_dirty:
		return _edges
	_edges.clear()
	for opening: RoomOpening in _openings:
		if is_instance_valid(opening) and opening.room_a != &"" and opening.room_b != &"":
			_edges.append({"a": opening.room_a, "b": opening.room_b, "door": null})
	for item: Interactable in _interactables:
		var door: DoorBase = item as DoorBase
		if door != null and is_instance_valid(door) and door.room_a != &"" and door.room_b != &"":
			_edges.append({"a": door.room_a, "b": door.room_b, "door": door})
	_edges_dirty = false
	return _edges


## Edges on the shortest path from one room to another, or -1. `acoustic` = only doors that do not
## block sound pass; otherwise only doors that are not locked pass. Openings always pass.
func _path_length(from_room: StringName, to_room: StringName, acoustic: bool) -> int:
	var edges: Array[Dictionary] = _get_edges()
	var distance: Dictionary = {from_room: 0}
	var queue: Array[StringName] = [from_room]
	var head: int = 0
	while head < queue.size():
		var room: StringName = queue[head]
		head += 1
		var next_distance: int = int(distance[room]) + 1
		for edge: Dictionary in edges:
			if not _edge_passes(edge, acoustic):
				continue
			var other: StringName = &""
			if edge["a"] == room:
				other = edge["b"]
			elif edge["b"] == room:
				other = edge["a"]
			if other == &"" or distance.has(other):
				continue
			if other == to_room:
				return next_distance
			distance[other] = next_distance
			queue.append(other)
	return -1


func _edge_passes(edge: Dictionary, acoustic: bool) -> bool:
	var value: Variant = edge["door"]
	if value == null:
		return true
	if not is_instance_valid(value):
		return false
	var door: DoorBase = value as DoorBase
	if acoustic:
		return not door.blocks_sound()
	return door.get_state() != Ids.DOOR_LOCKED


func _sample_tracked() -> void:
	var position: Vector3 = _tracked.global_position
	if _tracked is PlayerBase:
		position = (_tracked as PlayerBase).get_feet_position() + Vector3.UP * 0.3
	var room: StringName = room_at(position)
	if room == &"" or room == player_room:
		_candidate_room = &""
		_candidate_count = 0
		return
	if room == _candidate_room:
		_candidate_count += 1
	else:
		_candidate_room = room
		_candidate_count = 1
	if _candidate_count >= SAMPLES_TO_CHANGE:
		var previous: StringName = player_room
		player_room = room
		_candidate_room = &""
		_candidate_count = 0
		player_room_changed.emit(room, previous)
