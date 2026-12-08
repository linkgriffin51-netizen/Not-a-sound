class_name HouseBuilder
extends RefCounted
## Builds the detached House tree from HouseLayout / HouseLayoutItems (tech.md 7). Used by
## build_house.gd, which packs and saves it. Rules: every created node gets owner = root; sub-scenes are
## instanced with GEN_EDIT_STATE_INSTANCE and only the instance root is owned and given properties; a
## missing sub-scene becomes a Marker3D with meta `placeholder_scene`. Materials are referenced by path;
## meshes and shapes are sub-resources. Nothing here is added to the SceneTree.

const NAV_GROUP: StringName = &"navigation_mesh_source_group"
const TRIM_M: float = 0.02  # doorway reveals: jambs and head
const BOARD_HEIGHT: float = 0.15
const BOARD_DEPTH: float = 0.03
const BOARD_OVERHANG: float = 0.1
const NIGHT_GAP_Z: float = 0.005
const BOARD_Z: float = 0.025
const PORCH_FLOOR_THICKNESS: float = 0.1
const PORCH_ROOF_THICKNESS: float = 0.05
const PORCH_POST_SIZE: float = 0.12
const CAMERA_NEAR: float = 0.05
const CAMERA_FAR: float = 30.0

var root: HouseLevel = null
var placeholders: Array[String] = []  # scene paths that were missing or did not load
var warnings: Array[String] = []
## Instance root path (relative to root) -> the property names the builder set on it (plus transform).
var instance_keys: Dictionary = {}
var _rooms: Dictionary = {}  # room id -> Node3D
var _materials: Dictionary = {}  # material id -> Material
var _face_counts: Dictionary = {}  # "<room>" -> int, for unique face names


static func room_bit(room_id: StringName) -> int:
	if room_id == &"":
		return 0
	return Ids.render_bit(Ids.room_render_layer(room_id))


## The first of two rooms in Ids.ROOMS order (an empty id never wins).
static func first_room(a: StringName, b: StringName) -> StringName:
	if a == &"":
		return b
	if b == &"":
		return a
	return a if Ids.ROOMS.find(a) <= Ids.ROOMS.find(b) else b


## Splits a wall run into pieces around its openings: [from, to, bottom, top, kind], kind "run",
## "sill" (below an opening) or "lintel" (above one).
static func wall_pieces(from: float, to: float, y0: float, y1: float, openings: Array) -> Array:
	var sorted: Array = openings.duplicate()
	sorted.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var pieces: Array = []
	var cursor: float = from
	for opening: Array in sorted:
		var a: float = opening[0]
		var b: float = opening[1]
		if a > cursor:
			pieces.append([cursor, a, y0, y1, "run"])
		if opening[2] > y0:
			pieces.append([a, b, y0, opening[2], "sill"])
		if opening[3] < y1:
			pieces.append([a, b, opening[3], y1, "lintel"])
		cursor = b
	if cursor < to:
		pieces.append([cursor, to, y0, y1, "run"])
	return pieces


## World AABB of a piece of a wall: along the run from a to b, across from line + d0 to line + d1.
static func wall_box(
	axis: String, line: float, a: float, b: float, bottom: float, top: float, d0: float, d1: float
) -> AABB:
	if axis == "x":
		return AABB(Vector3(a, bottom, line + d0), Vector3(b - a, top - bottom, d1 - d0))
	return AABB(Vector3(line + d0, bottom, a), Vector3(d1 - d0, top - bottom, b - a))


func build() -> HouseLevel:
	root = HouseLevel.new()
	root.name = "House"
	_build_environment()
	_build_nav()
	_build_rooms()
	_build_walls()
	_build_thresholds()
	_build_floors_and_ceilings()
	_build_stairs()
	_build_windows()
	_build_props()
	_build_interactables()
	_build_other_lights()
	_build_emitters()
	_build_patrol_points()
	_build_doors()
	_build_openings()
	_build_hazards()
	_build_porch()
	_build_backdrops()
	_build_ceiling_dust()
	_build_points()
	_build_actors()
	return root


# ---- generic helpers ---------------------------------------------------------------------------


func _add(parent: Node, node: Node) -> Node:
	parent.add_child(node)
	node.owner = root
	return node


func _node3d(parent: Node, node_name: String) -> Node3D:
	var node: Node3D = Node3D.new()
	node.name = node_name
	_add(parent, node)
	return node


func _material(material_id: StringName) -> Material:
	if material_id == &"":
		return null
	if _materials.has(material_id):
		return _materials[material_id]
	var path: String = HouseLayout.material_path(material_id)
	var material: Material = null
	if ResourceLoader.exists(path):
		material = load(path) as Material
	if material == null:
		warnings.append("missing material %s" % path)
	_materials[material_id] = material
	return material


func _box(
	parent: Node, node_name: String, aabb: AABB, material_id: StringName, layers: int
) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = aabb.size
	mesh.material = _material(material_id)
	var node: MeshInstance3D = MeshInstance3D.new()
	node.name = node_name
	node.mesh = mesh
	node.layers = layers
	_add(parent, node)
	node.position = _to_local(parent, aabb.get_center())
	return node


func _quad(
	parent: Node,
	node_name: String,
	position: Vector3,
	yaw: float,
	size: Vector2,
	material_id: StringName,
	layers: int
) -> MeshInstance3D:
	var mesh: QuadMesh = QuadMesh.new()
	mesh.size = size
	mesh.material = _material(material_id)
	var node: MeshInstance3D = MeshInstance3D.new()
	node.name = node_name
	node.mesh = mesh
	node.layers = layers
	node.position = position
	node.rotation_degrees = Vector3(0.0, yaw, 0.0)
	_add(parent, node)
	return node


## Converts a world point into `parent` space (the tree is detached, so transforms are composed here).
func _to_local(parent: Node, world: Vector3) -> Vector3:
	return _world_transform(parent).affine_inverse() * world


func _world_transform(node: Node) -> Transform3D:
	var result: Transform3D = Transform3D.IDENTITY
	var current: Node = node
	while current != null:
		if current is Node3D:
			result = (current as Node3D).transform * result
		current = current.get_parent()
	return result


func _floor_surface(
	parent: Node,
	node_name: String,
	aabb: AABB,
	surface: String,
	material_id: StringName,
	layers: int
) -> FloorSurface:
	var body: FloorSurface = FloorSurface.new()
	body.name = node_name
	body.surface_id = surface
	body.collision_layer = Ids.LAYER_WORLD
	body.collision_mask = 0
	_add(parent, body)
	body.position = _to_local(parent, aabb.get_center())
	if material_id != &"":
		var local: AABB = AABB(-aabb.size * 0.5, aabb.size)
		var mesh: MeshInstance3D = _box(body, "Mesh", local, material_id, layers)
		mesh.position = Vector3.ZERO
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.name = "Shape"
	var box: BoxShape3D = BoxShape3D.new()
	box.size = aabb.size
	shape.shape = box
	_add(body, shape)
	return body


## Instances res://scenes/<relative> (or a full res:// path) under `parent`, or a placeholder Marker3D.
func _instance(
	parent: Node, scene_path: String, node_name: String, expected: String = ""
) -> Node3D:
	var path: String = scene_path
	if not path.begins_with("res://"):
		path = HouseLayout.SCENE_DIR + scene_path
	var node: Node3D = null
	if ResourceLoader.exists(path):
		var scene: PackedScene = load(path) as PackedScene
		if scene != null:
			var instance: Node = scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
			if (
				instance is Node3D
				and (
					expected == "" or instance.is_class(expected) or _is_script(instance, expected)
				)
			):
				node = instance as Node3D
			elif instance != null:
				instance.free()
	if node == null:
		node = Marker3D.new()
		node.set_meta(&"placeholder_scene", path)
		if not placeholders.has(path):
			placeholders.append(path)
	node.name = node_name
	_add(parent, node)
	if not _is_placeholder(node):
		instance_keys[String(root.get_path_to(node))] = ["transform"]
	return node


func _is_script(node: Node, global_class: String) -> bool:
	var script: Script = node.get_script() as Script
	while script != null:
		if String(script.get_global_name()) == global_class:
			return true
		script = script.get_base_script()
	return false


func _is_placeholder(node: Node) -> bool:
	return node.has_meta(&"placeholder_scene")


## Sets exported properties on an instance root; a missing property is a warning, typed arrays are
## converted to the property's element type.
func _set_props(node: Node, values: Dictionary) -> void:
	if _is_placeholder(node):
		return
	for key: String in values:
		if not key in node:
			warnings.append("%s has no property %s" % [node.name, key])
			continue
		var value: Variant = values[key]
		var current: Variant = node.get(key)
		if current is Array and (current as Array).is_typed() and value is Array:
			var typed: Array = (current as Array).duplicate()
			typed.clear()
			typed.append_array(value)
			value = typed
		node.set(key, value)
		var path: String = String(root.get_path_to(node))
		if instance_keys.has(path):
			(instance_keys[path] as Array).append(key)


func _place(node: Node3D, position: Vector3, yaw: float) -> void:
	node.position = position
	node.rotation_degrees = Vector3(0.0, yaw, 0.0)


func _room(room_id: StringName) -> Node3D:
	return _rooms[room_id]


func _part(room_id: StringName, part: String) -> Node3D:
	return _room(room_id).get_node(part) as Node3D


func _next_face(room_id: StringName) -> int:
	var n: int = _face_counts.get(room_id, 0)
	_face_counts[room_id] = n + 1
	return n


# ---- top level ---------------------------------------------------------------------------------


func _build_environment() -> void:
	var node: WorldEnvironment = WorldEnvironment.new()
	node.name = "Environment"
	var environment: Environment = Environment.new()
	HouseLevel.fill_environment(environment, LookSettings.get_default(), 1.0)
	node.environment = environment
	_add(root, node)


func _build_nav() -> void:
	var nav: NavigationRegion3D = NavigationRegion3D.new()
	nav.name = "Nav"
	var mesh: NavigationMesh = NavigationMesh.new()
	mesh.cell_size = 0.1
	mesh.cell_height = 0.1
	mesh.agent_radius = 0.2
	mesh.agent_height = 1.8
	mesh.agent_max_climb = 0.3
	mesh.agent_max_slope = 46.0
	mesh.region_min_size = 20.0
	mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	mesh.geometry_collision_mask = 1
	mesh.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_WITH_CHILDREN
	mesh.geometry_source_group_name = NAV_GROUP
	nav.navigation_mesh = mesh
	_add(root, nav)


func _build_rooms() -> void:
	var rooms: Node3D = _node3d(root, "Rooms")
	rooms.add_to_group(NAV_GROUP, true)
	for room_id: StringName in Ids.ROOMS:
		var room: Node3D = _node3d(rooms, String(room_id))
		_rooms[room_id] = room
		for part: String in ["Shell", "Props", "Interactables", "Lights", "Audio"]:
			_node3d(room, part)
		_build_volume(room, room_id)
		_node3d(room, "Points")


func _build_volume(room: Node3D, room_id: StringName) -> void:
	var data: Dictionary = HouseLayout.ROOMS[room_id]
	var volume: RoomVolume = RoomVolume.new()
	volume.name = "Volume"
	volume.room_id = room_id
	volume.floor_y = data["floor"]
	volume.ambience_layers = (data["ambience"] as Dictionary).duplicate()
	var reverb: Array = data["reverb"]
	volume.reverb_bus_enabled = true
	volume.reverb_bus_name = reverb[0]
	volume.reverb_bus_amount = reverb[1]
	volume.reverb_bus_uniformity = reverb[2]
	volume.collision_layer = Ids.LAYER_ROOMS
	volume.collision_mask = 0
	volume.monitoring = false
	_add(room, volume)
	var index: int = 0
	for box: AABB in HouseLayout.volume_boxes(room_id):
		var shape: CollisionShape3D = CollisionShape3D.new()
		shape.name = "Box_%d" % index
		var box_shape: BoxShape3D = BoxShape3D.new()
		box_shape.size = box.size
		shape.shape = box_shape
		shape.position = box.get_center()
		_add(volume, shape)
		index += 1


# ---- shell -------------------------------------------------------------------------------------


func _build_walls() -> void:
	var half: float = HouseLayout.WALL_THICKNESS * 0.5
	for n: int in HouseLayout.WALLS.size():
		var row: Array = HouseLayout.WALLS[n]
		var axis: String = row[0]
		var line: float = row[1]
		var low: StringName = row[6]
		var high: StringName = row[7]
		var openings: Array = row[8]
		var pieces: Array = wall_pieces(row[2], row[3], row[4], row[5], openings)
		var holder: StringName = first_room(low, high)
		var shell: Node3D = _part(holder, "Shell")
		var full: AABB = wall_box(axis, line, row[2], row[3], row[4], row[5], -half, half)
		var body: StaticBody3D = StaticBody3D.new()
		body.name = "Wall_%d" % n
		body.collision_layer = Ids.LAYER_WORLD
		body.collision_mask = 0
		body.position = full.get_center()
		_add(shell, body)
		for k: int in pieces.size():
			var piece: Array = pieces[k]
			var box: AABB = wall_box(
				axis, line, piece[0], piece[1], piece[2], piece[3], -half, half
			)
			var shape: CollisionShape3D = CollisionShape3D.new()
			shape.name = "Shape_%d" % k
			var box_shape: BoxShape3D = BoxShape3D.new()
			box_shape.size = box.size
			shape.shape = box_shape
			shape.position = box.get_center() - full.get_center()
			_add(body, shape)
		_build_wall_faces(n, axis, line, low, -half, 0.0, pieces, openings)
		_build_wall_faces(n, axis, line, high, 0.0, half, pieces, openings)
		_build_trims(n, axis, line, openings, low, high, shell, row[5])


## The face bands of one room side of a wall piece: [bottom, top, material id] (split finishes).
func _bands(room_id: StringName, bottom: float, top: float) -> Array:
	var data: Dictionary = HouseLayout.ROOMS[room_id]
	var split: float = data.get("split", -INF)
	var low_mat: StringName = data.get("wall_low", data["wall"])
	if bottom < split and split < top:
		return [[bottom, split, low_mat], [split, top, data["wall"]]]
	if top <= split:
		return [[bottom, top, low_mat]]
	return [[bottom, top, data["wall"]]]


## One room's visual half of a wall: a WallFace box per piece and finish band. Lintels over trimmed
## openings are left out here: they are part of that doorway's Trim mesh.
func _build_wall_faces(
	n: int,
	axis: String,
	line: float,
	room_id: StringName,
	d0: float,
	d1: float,
	pieces: Array,
	openings: Array
) -> void:
	if room_id == &"":
		return
	var shell: Node3D = _part(room_id, "Shell")
	var layers: int = room_bit(room_id)
	for piece: Array in pieces:
		if piece[4] == "lintel" and _trimmed_opening(openings, piece[0], piece[1]):
			continue
		var prefix: String = "Lintel" if piece[4] == "lintel" else "WallFace"
		for band: Array in _bands(room_id, piece[2], piece[3]):
			var box: AABB = wall_box(axis, line, piece[0], piece[1], band[0], band[1], d0, d1)
			var face_name: String = "%s_%d_%d" % [prefix, n, _next_face(room_id)]
			_box(shell, face_name, box, band[2], layers)


func _trimmed_opening(openings: Array, a: float, b: float) -> bool:
	for opening: Array in openings:
		if opening[4] and is_equal_approx(opening[0], a) and is_equal_approx(opening[1], b):
			return true
	return false


## A doorway (tech.md 7): trim_wood reveals (two jambs and a head) plus the wall faces above the opening
## on both sides, merged into one mesh "Trim_<n>_<k>" on both rooms' layers.
func _build_trims(
	n: int,
	axis: String,
	line: float,
	openings: Array,
	low: StringName,
	high: StringName,
	shell: Node3D,
	wall_top: float
) -> void:
	var half: float = HouseLayout.WALL_THICKNESS * 0.5
	var layers: int = room_bit(low) | room_bit(high)
	var k: int = 0
	for opening: Array in openings:
		if not opening[4]:
			continue
		var a: float = opening[0]
		var b: float = opening[1]
		var bottom: float = opening[2]
		var top: float = opening[3]
		var parts: Array = []  # [AABB (world), material id]
		parts.append([wall_box(axis, line, a, a + TRIM_M, bottom, top, -half, half), &"trim_wood"])
		parts.append([wall_box(axis, line, b - TRIM_M, b, bottom, top, -half, half), &"trim_wood"])
		parts.append([wall_box(axis, line, a, b, top - TRIM_M, top, -half, half), &"trim_wood"])
		if top < wall_top:
			for side: Array in [[low, -half, 0.0], [high, 0.0, half]]:
				if side[0] == &"":
					continue
				for band: Array in _bands(side[0], top, wall_top):
					var box: AABB = wall_box(axis, line, a, b, band[0], band[1], side[1], side[2])
					parts.append([box, band[2]])
		var centre: Vector3 = wall_box(axis, line, a, b, bottom, top, -half, half).get_center()
		var merged: Array = []
		for part: Array in parts:
			var box: AABB = part[0]
			var mesh: BoxMesh = BoxMesh.new()
			mesh.size = box.size
			merged.append([mesh, Transform3D(Basis.IDENTITY, box.get_center() - centre), part[1]])
		var node: MeshInstance3D = _merged_mesh(shell, "Trim_%d_%d" % [n, k], merged, layers)
		node.position = _to_local(shell, centre)
		k += 1


## One MeshInstance3D whose ArrayMesh holds the given primitive meshes, one surface per material.
## parts: [[PrimitiveMesh, Transform3D (node space), material id], ...]. UVs are kept, so box-mapped
## materials look as they do on a BoxMesh.
func _merged_mesh(parent: Node, node_name: String, parts: Array, layers: int) -> MeshInstance3D:
	var order: Array[StringName] = []
	var groups: Dictionary = {}
	for part: Array in parts:
		var material_id: StringName = part[2]
		if not groups.has(material_id):
			groups[material_id] = []
			order.append(material_id)
		(groups[material_id] as Array).append(part)
	var array_mesh: ArrayMesh = ArrayMesh.new()
	for material_id: StringName in order:
		var tool: SurfaceTool = SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for part: Array in groups[material_id]:
			tool.append_from(part[0] as Mesh, 0, part[1] as Transform3D)
		array_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tool.commit_to_arrays())
		array_mesh.surface_set_material(array_mesh.get_surface_count() - 1, _material(material_id))
	var node: MeshInstance3D = MeshInstance3D.new()
	node.name = node_name
	node.mesh = array_mesh
	node.layers = layers
	_add(parent, node)
	return node


func _build_thresholds() -> void:
	for row: Array in HouseLayout.THRESHOLDS:
		var top: float = row[5]
		var box: AABB = AABB(
			Vector3(row[1], top - HouseLayout.FLOOR_THICKNESS, row[3]),
			Vector3(row[2] - row[1], HouseLayout.FLOOR_THICKNESS, row[4] - row[3])
		)
		var layers: int = room_bit(row[8]) | room_bit(row[9])
		_floor_surface(_part(row[8], "Shell"), "Threshold_%s" % row[0], box, row[6], row[7], layers)


func _build_floors_and_ceilings() -> void:
	for room_id: StringName in Ids.ROOMS:
		var data: Dictionary = HouseLayout.ROOMS[room_id]
		var rect: Rect2 = data["rect"]
		var floor_y: float = data["floor"]
		var shell: Node3D = _part(room_id, "Shell")
		var layers: int = room_bit(room_id)
		var floor_box: AABB = AABB(
			Vector3(rect.position.x, floor_y - HouseLayout.FLOOR_THICKNESS, rect.position.y),
			Vector3(rect.size.x, HouseLayout.FLOOR_THICKNESS, rect.size.y)
		)
		_floor_surface(shell, "Floor", floor_box, data["surface"], data["floor_mat"], layers)
		if room_id != &"cellar_stairs":
			var ceiling: AABB = AABB(
				Vector3(rect.position.x, data["ceiling"], rect.position.y),
				Vector3(rect.size.x, HouseLayout.CEILING_THICKNESS, rect.size.y)
			)
			_box(shell, "Ceiling", ceiling, data["ceiling_mat"], layers)
	for row: Array in HouseLayout.FLOOR_PATCHES:
		var room_id: StringName = row[1]
		var floor_y: float = HouseLayout.ROOMS[room_id]["floor"]
		var box: AABB = AABB(
			Vector3(row[2], floor_y, row[4]), Vector3(row[3] - row[2], row[6], row[5] - row[4])
		)
		_floor_surface(_part(room_id, "Shell"), row[0], box, row[7], row[8], room_bit(room_id))


func _build_stairs() -> void:
	var s: Dictionary = HouseLayout.STAIRS
	var room_id: StringName = &"cellar_stairs"
	var shell: Node3D = _part(room_id, "Shell")
	var layers: int = room_bit(room_id)
	var z0: float = s["z0"]
	var z1: float = s["z1"]
	# The ramp: the only collider of the flight; its top face runs ramp_from -> ramp_to.
	var from: Vector2 = s["ramp_from"]
	var to: Vector2 = s["ramp_to"]
	var run: Vector2 = to - from
	var angle: float = atan2(run.y, run.x)
	var thickness: float = s["ramp_thickness"]
	var normal: Vector3 = Vector3(-sin(angle), cos(angle), 0.0)
	var top_mid: Vector3 = Vector3((from.x + to.x) * 0.5, (from.y + to.y) * 0.5, (z0 + z1) * 0.5)
	var ramp: FloorSurface = FloorSurface.new()
	ramp.name = "Ramp"
	ramp.surface_id = "stairs"
	ramp.collision_layer = Ids.LAYER_WORLD
	ramp.collision_mask = 0
	ramp.position = top_mid - normal * thickness * 0.5
	ramp.rotation = Vector3(0.0, 0.0, angle)
	_add(shell, ramp)
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.name = "Shape"
	var box_shape: BoxShape3D = BoxShape3D.new()
	box_shape.size = Vector3(run.length(), thickness, z1 - z0)
	shape.shape = box_shape
	_add(ramp, shape)
	# Visual treads (no collision; the creaky ones in floor_wood_creaky), merged into one mesh.
	var x0: float = s["x0"]
	var depth: float = s["tread_depth"]
	var rise: float = s["tread_rise"]
	var creaky: Array = s["creaky"]
	var flight_centre: Vector3 = Vector3(
		x0 + depth * float(s["treads"]) * 0.5,
		-rise * (float(s["treads"]) + 1.0) * 0.5,
		(z0 + z1) * 0.5
	)
	var treads: Array = []
	for n: int in range(1, int(s["treads"]) + 1):
		var top: float = -rise * n
		var box: AABB = AABB(
			Vector3(x0 + depth * (n - 1), top - rise, z0), Vector3(depth, rise, z1 - z0)
		)
		var tread: BoxMesh = BoxMesh.new()
		tread.size = box.size
		var material: StringName = &"floor_wood_creaky" if creaky.has(n) else &"stairs_wood"
		treads.append(
			[tread, Transform3D(Basis.IDENTITY, box.get_center() - flight_centre), material]
		)
	var tread_node: MeshInstance3D = _merged_mesh(shell, "Treads", treads, layers)
	tread_node.position = _to_local(shell, flight_centre)
	var shaft: Array = s["shaft_ceiling"]
	_box(shell, "Ceiling", _flat_box(shaft), &"ceiling_plaster", layers)
	var landing: Array = s["landing_ceiling"]
	_box(shell, "CeilingLanding", _flat_box(landing), &"ceiling_joists", layers)


## [x0, x1, z0, z1, y] -> a ceiling slab from y up.
func _flat_box(row: Array) -> AABB:
	return AABB(
		Vector3(row[0], row[4], row[2]),
		Vector3(row[1] - row[0], HouseLayout.CEILING_THICKNESS, row[3] - row[2])
	)


func _build_windows() -> void:
	for row: Array in HouseLayout.WINDOWS:
		var room_id: StringName = row[1]
		var window: Node3D = _node3d(_part(room_id, "Shell"), row[0])
		_place(window, row[2], row[3])
		var width: float = row[4]
		var height: float = row[5]
		var count: int = row[6]
		var gap: QuadMesh = QuadMesh.new()
		gap.size = Vector2(width, height)
		var parts: Array = [
			[gap, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, NIGHT_GAP_Z)), &"flat_night"]
		]
		for k: int in count:
			var offset: float = (k - (count - 1) * 0.5) * HouseLayout.BOARD_SPACING
			var board: BoxMesh = BoxMesh.new()
			board.size = Vector3(width + BOARD_OVERHANG, BOARD_HEIGHT, BOARD_DEPTH)
			var roll: float = HouseLayout.BOARD_ROLLS[k % HouseLayout.BOARD_ROLLS.size()]
			var basis: Basis = Basis(Vector3.BACK, deg_to_rad(roll))
			parts.append([board, Transform3D(basis, Vector3(0.0, offset, BOARD_Z)), row[7]])
		_merged_mesh(window, "Boards", parts, room_bit(room_id))


# ---- contents ----------------------------------------------------------------------------------


func _build_props() -> void:
	for row: Array in HouseLayout.PROPS:
		var prop: Node3D = _instance(_part(row[0], "Props"), HouseLayout.prop_path(row[1]), row[2])
		prop.position = row[3]
		prop.rotation_degrees = row[4]
	for row: Array in HouseLayout.DECO_QUADS:
		_quad(_part(row[0], "Props"), row[1], row[2], row[3], row[4], row[5], room_bit(row[0]))
	_build_deco_boxes()


## P0 deco boxes (HouseLayout.DECO_BOXES); rows that share a name become one merged mesh.
func _build_deco_boxes() -> void:
	var order: Array[String] = []
	var groups: Dictionary = {}
	for row: Array in HouseLayout.DECO_BOXES:
		var key: String = "%s/%s" % [row[0], row[1]]
		if not groups.has(key):
			groups[key] = []
			order.append(key)
		(groups[key] as Array).append(row)
	for key: String in order:
		var rows: Array = groups[key]
		var first: Array = rows[0]
		var parent: Node = _part(first[0], "Props")
		if rows.size() == 1:
			var one: AABB = AABB(first[2] - first[4] * 0.5, first[4])
			_box(parent, first[1], one, first[5], room_bit(first[0])).rotation_degrees.y = first[3]
			continue
		var parts: Array = []
		for row: Array in rows:
			var mesh: BoxMesh = BoxMesh.new()
			mesh.size = row[4]
			var basis: Basis = Basis(Vector3.UP, deg_to_rad(row[3]))
			parts.append([mesh, Transform3D(basis, _to_local(parent, row[2])), row[5]])
		_merged_mesh(parent, first[1], parts, room_bit(first[0]))


func _interactable(
	room_id: StringName,
	scene: String,
	id: String,
	position: Vector3,
	yaw: float,
	values: Dictionary
) -> Node3D:
	var path: String = "interactables/%s.tscn" % scene
	var node: Node3D = _instance(_part(room_id, "Interactables"), path, id)
	_place(node, position, yaw)
	var all: Dictionary = {"instance_id": StringName(id), "room_id": room_id}
	all.merge(values, true)
	_set_props(node, all)
	return node


func _build_interactables() -> void:
	for row: Array in HouseLayoutItems.INSPECTS:
		_interactable(
			row[0],
			row[1],
			row[2],
			row[3],
			row[4],
			{"thought_id": row[5], "inspect_loudness": row[6]}
		)
	for row: Array in HouseLayoutItems.STORAGES:
		var values: Dictionary = {"front_size": row[5]}
		if row[1] == "cabinet":
			values["hinge_side"] = HouseLayoutItems.CABINET_HINGE
		_interactable(row[0], row[1], row[2], row[3], row[4], values)
	for row: Array in HouseLayoutItems.PICKUPS:
		var values: Dictionary = {"item_id": row[5], "amount": row[6], "container_id": row[7]}
		_interactable(row[0], row[1], row[2], row[3], row[4], values)
	for row: Array in HouseLayoutItems.OBJECTS:
		_interactable(row[0], row[1], row[2], row[3], row[4], {})
	for row: Array in HouseLayoutItems.LIGHTS:
		var bulb_name: String = "%s_bulb" % row[1]
		_interactable(
			row[0],
			"light_switch",
			row[1],
			row[2],
			row[3],
			{"initial_state": row[4], "bulb_path": NodePath("../%s" % bulb_name)}
		)
		var bulb: Node3D = _instance(
			_part(row[0], "Interactables"), "interactables/ceiling_bulb.tscn", bulb_name
		)
		bulb.position = row[5]
		_set_props(
			bulb,
			{
				"room_id": row[0],
				"light_range": row[6],
				"light_energy": row[7],
				"light_color": row[8],
				"fixture": row[9],
				"flutter": row[10],
			}
		)
	for row: Array in HouseLayoutItems.HIDING:
		var eye: float = HouseLayoutItems.EYE_HEIGHT[row[5]]
		var stand: Vector3 = Vector3(0.0, 0.0, -float(row[8]))
		var values: Dictionary = {
			"kind": row[5],
			"size": row[6],
			"view_anchor_offset": Vector3(0.0, eye, row[7]),
			"exit_offset": stand,
			"inspect_offset": stand,
			"shell_visible": row[9],
		}
		_interactable(row[0], row[1], row[2], row[3], row[4], values)


func _build_other_lights() -> void:
	for row: Array in HouseLayout.OTHER_LIGHTS:
		var light: OmniLight3D = OmniLight3D.new()
		light.name = row[1]
		light.position = row[2]
		light.omni_range = row[3]
		light.light_energy = row[4]
		light.light_color = row[5]
		light.shadow_enabled = false
		light.light_cull_mask = room_bit(row[0]) | Ids.render_bit(Ids.RENDER_DYNAMIC)
		_add(_part(row[0], "Lights"), light)


func _build_emitters() -> void:
	for row: Array in HouseLayoutItems.EMITTERS:
		var emitter: SfxEmitter3D = SfxEmitter3D.new()
		emitter.name = row[0]
		emitter.position = row[2]
		emitter.sfx_group = row[3]
		emitter.mode = row[4]
		emitter.interval_min_s = row[5]
		emitter.interval_max_s = row[6]
		emitter.volume_db = row[7]
		emitter.stop_on_cue = HouseLayoutItems.EMITTER_STOP_CUE
		emitter.resume_on_cue = HouseLayoutItems.EMITTER_RESUME_CUE
		emitter.stop_fade_s = HouseLayoutItems.EMITTER_STOP_FADE_S
		emitter.resume_fade_s = HouseLayoutItems.EMITTER_RESUME_FADE_S
		emitter.end_on_cue = HouseLayoutItems.EMITTER_END_CUES.get(row[0], &"")
		_add(_part(row[1], "Audio"), emitter)


func _marker(parent: Node, node_name: String, position: Vector3, yaw: float) -> Marker3D:
	var marker: Marker3D = Marker3D.new()
	marker.name = node_name
	_place(marker, position, yaw)
	_add(parent, marker)
	return marker


func _build_patrol_points() -> void:
	for row: Array in HouseLayoutItems.PATROL_POINTS:
		_marker(_part(row[1], "Points"), row[0], row[2], row[3])


func _build_doors() -> void:
	var doors: Node3D = _node3d(root, "Doors")
	for row: Array in HouseLayoutItems.DOORS:
		var door: Node3D = _instance(doors, row[1], String(row[0]))
		_place(door, row[2], row[3])
		var overrides: Dictionary = row[4]
		var values: Dictionary = {"instance_id": row[0], "room_id": overrides["room_a"]}
		values.merge(overrides, true)
		_set_props(door, values)


func _build_openings() -> void:
	var openings: Node3D = _node3d(root, "Openings")
	for row: Array in HouseLayoutItems.OPENINGS:
		var opening: RoomOpening = RoomOpening.new()
		opening.name = row[0]
		opening.room_a = row[1]
		opening.room_b = row[2]
		opening.position = row[3]
		_add(openings, opening)


func _build_hazards() -> void:
	var hazards: Node3D = _node3d(root, "Hazards")
	for row: Array in HouseLayoutItems.HAZARDS:
		var room_id: StringName = row[2]
		var boxes: Array = row[3]
		var first: Array = boxes[0]
		var floor_y: float = HouseLayout.ROOMS[room_id]["floor"]
		var zone: HazardZone = HazardZone.new()
		zone.name = row[0]
		zone.instance_id = StringName(row[0])
		zone.zone_type = row[1]
		zone.active = row[4]
		zone.activate_on_cue = row[5]
		zone.collision_layer = Ids.LAYER_HAZARDS
		zone.collision_mask = 0
		zone.position = Vector3((first[0] + first[1]) * 0.5, floor_y, (first[4] + first[5]) * 0.5)
		_add(hazards, zone)
		for k: int in boxes.size():
			var b: Array = boxes[k]
			var low: Vector3 = Vector3(b[0], b[2], b[4])
			var high: Vector3 = Vector3(b[1], b[3], b[5])
			var shape: CollisionShape3D = CollisionShape3D.new()
			shape.name = "Box_%d" % k
			var box_shape: BoxShape3D = BoxShape3D.new()
			box_shape.size = high - low
			shape.shape = box_shape
			shape.position = (low + high) * 0.5 - zone.position
			_add(zone, shape)
		var material: StringName = row[6]
		if material == &"":
			continue
		var top: float = (
			HouseLayoutItems.CREAKY_VISUAL_TOP
			if row[1] == "creaky_board"
			else HouseLayoutItems.DEBRIS_VISUAL_TOP
		)
		var visual_box: AABB = AABB(
			Vector3(first[0], floor_y, first[4]),
			Vector3(first[1] - first[0], top, first[5] - first[4])
		)
		var visual: MeshInstance3D = _box(zone, "Visual", visual_box, material, room_bit(room_id))
		visual.visible = zone.active
		zone.visual_path = NodePath("Visual")


# ---- outside -----------------------------------------------------------------------------------


func _build_porch() -> void:
	var p: Dictionary = HouseLayout.PORCH
	var porch: Node3D = _node3d(root, "Porch")
	porch.visible = false
	var layers: int = Ids.render_bit(Ids.RENDER_PORCH)
	var f: Array = p["floor"]
	var floor_box: AABB = AABB(
		Vector3(f[0], f[4] - PORCH_FLOOR_THICKNESS, f[2]),
		Vector3(f[1] - f[0], PORCH_FLOOR_THICKNESS, f[3] - f[2])
	)
	_box(porch, "Floor", floor_box, &"floor_wood_porch", layers)
	var r: Array = p["roof"]
	var roof_box: AABB = AABB(
		Vector3(r[0], r[4], r[2]), Vector3(r[1] - r[0], PORCH_ROOF_THICKNESS, r[3] - r[2])
	)
	_box(porch, "Roof", roof_box, &"trim_wood", layers)
	var posts: Array = p["posts"]
	for k: int in posts.size():
		var at: Vector2 = posts[k]
		var bottom: float = f[4]
		var size: Vector3 = Vector3(PORCH_POST_SIZE, r[4] - bottom, PORCH_POST_SIZE)
		var post_box: AABB = AABB(
			Vector3(at.x, bottom, at.y) - Vector3(size.x, 0.0, size.z) * 0.5, size
		)
		_box(porch, "Post_%d" % (k + 1), post_box, &"trim_wood", layers)
	var light: OmniLight3D = OmniLight3D.new()
	light.name = "PorchLight"
	light.position = p["light_position"]
	light.light_color = p["light_color"]
	light.light_energy = p["light_energy"]
	light.omni_range = p["light_range"]
	light.shadow_enabled = false
	light.light_cull_mask = (layers | Ids.render_bit(Ids.RENDER_DYNAMIC) | room_bit(&"foyer"))
	_add(porch, light)
	_quad(
		porch,
		"Backdrop",
		p["backdrop_position"],
		180.0,
		p["backdrop_size"],
		&"backdrop_road",
		layers
	)
	var rain: Node3D = _instance(porch, HouseLayoutItems.RAIN_SCENE, "Rain")
	rain.position = p["rain_position"]
	if not _is_placeholder(rain) and &"layers" in rain:
		_set_props(rain, {"layers": layers})


func _build_backdrops() -> void:
	var backdrops: Node3D = _node3d(root, "Backdrops")
	var y: Dictionary = HouseLayout.YARD_BACKDROP
	_quad(
		backdrops,
		"YardBackdrop",
		y["position"],
		0.0,
		y["size"],
		&"backdrop_yard",
		Ids.render_bit(Ids.RENDER_PORCH)
	)
	var lightning: LightningFlash = LightningFlash.new()
	lightning.name = "Lightning"
	_add(backdrops, lightning)


func _build_ceiling_dust() -> void:
	var dust: CeilingDust = CeilingDust.new()
	dust.name = "CeilingDust"
	_add(root, dust)
	for k: int in HouseLayoutItems.CEILING_DUST_COUNT:
		_instance(dust, HouseLayoutItems.CEILING_DUST_SCENE, "Dust_%d" % (k + 1))


func _build_points() -> void:
	var points: Node3D = _node3d(root, "Points")
	for row: Array in HouseLayoutItems.POINTS:
		_marker(points, row[0], row[1], row[2])
	var t: Dictionary = HouseLayout.TITLE_CAMERA
	var camera: TitleCamera = TitleCamera.new()
	camera.name = "title_camera"
	var eye: Vector3 = t["eye"]
	camera.transform = Transform3D(Basis.IDENTITY, eye).looking_at(t["target"], Vector3.UP)
	camera.fov = t["fov"]
	camera.near = CAMERA_NEAR
	camera.far = CAMERA_FAR
	camera.look_target = t["target"]
	camera.glide_m = t["glide_m"]
	camera.glide_s = t["glide_s"]
	camera.glow_energy = t["glow_energy"]
	camera.glow_range = t["glow_range"]
	camera.glow_attenuation = t["glow_attenuation"]
	_add(points, camera)
	var glow: OmniLight3D = OmniLight3D.new()
	glow.name = "TitleGlow"
	glow.light_color = LookSettings.get_default().glow_color
	glow.light_energy = t["glow_energy"]
	glow.omni_range = t["glow_range"]
	glow.omni_attenuation = t["glow_attenuation"]
	glow.shadow_enabled = false
	glow.visible = false
	_add(camera, glow)


func _build_actors() -> void:
	var stalker: Node3D = _instance(root, HouseLayoutItems.STALKER_SCENE, "Stalker", "StalkerBase")
	_place(stalker, HouseLayoutItems.STALKER_SPAWN, HouseLayoutItems.STALKER_YAW)
	_set_props(stalker, {"horseshoe_points": HouseLayoutItems.HORSESHOE})
	var spawn: Array = HouseLayoutItems.POINTS[0]
	var player: Node3D = _instance(root, HouseLayoutItems.PLAYER_SCENE, "Player", "PlayerBase")
	_place(player, spawn[1], spawn[2])
