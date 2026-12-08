extends TestCase
## Package level, acceptance of tech.md 10.7 (items 1-16). Instances scenes/level/house.tscn, awaits
## Level.level_ready and checks the built house against values transcribed here from level_art (A1.5,
## A2, A5, A6, C1) and sound.md (2.2, 4.1, 9.1, 9.2) independently of HouseLayout. Item 16 runs the house
## as the tree's current scene once per debug_start preset.

const HOUSE: String = "res://scenes/level/house.tscn"
const SPEC: GDScript = preload("res://scripts/test/test_level_spec.gd")  # part two (A4, A2, A5, A6)
const BUILDER_SCRIPT: String = "res://scripts/tools/build_house.gd"
const UP: Vector3 = Vector3(0.0, 0.05, 0.0)
const WORKING_SPOT: Vector3 = Vector3(8.45, 0.0, 7.65)  # level_art A4 door_front

# A1.5: [x0, x1, y0, y1, z0, z1] per room.
const VOLUMES: Dictionary = {
	&"utility_room": [[-3.3, -0.1, 0.0, 2.6, -0.1, 3.6]],
	&"kitchen": [[-0.1, 5.1, 0.0, 2.6, -0.1, 4.6]],
	&"living_room": [[-0.1, 6.1, 0.0, 2.6, 4.6, 9.8]],
	&"foyer": [[6.1, 9.8, 0.0, 2.6, 4.6, 8.3], [7.5, 8.4, 0.0, 2.6, 8.3, 8.5]],
	&"hallway": [[5.1, 16.3, 0.0, 2.6, 2.8, 4.6], [10.1, 11.3, 0.0, 2.1, 1.9, 2.8]],
	&"bathroom": [[13.5, 16.3, 0.0, 2.6, 4.6, 7.8]],
	&"child_bedroom": [[16.3, 20.0, 0.0, 2.6, 1.6, 5.8]],
	&"master_bedroom": [[11.6, 16.3, 0.0, 2.6, -1.9, 2.8]],
	&"study": [[9.8, 13.5, 0.0, 2.6, 4.6, 8.8]],
	&"cellar_stairs": [[5.1, 9.2, -2.6, 2.6, -0.1, 1.2], [9.2, 10.4, -2.6, -0.4, -0.1, 1.2]],
	&"cellar": [[0.2, 10.4, -2.6, -0.4, 1.2, 6.4]],
}
# sound.md 2.2: [bus, amount, uniformity]; 9.1: group -> dB.
const REVERB: Dictionary = {
	&"utility_room": [&"ReverbSmall", 0.40, 0.5],
	&"kitchen": [&"ReverbSmall", 0.30, 0.6],
	&"bathroom": [&"ReverbSmall", 0.60, 0.7],
	&"hallway": [&"ReverbMedium", 0.22, 0.3],
	&"foyer": [&"ReverbMedium", 0.30, 0.5],
	&"living_room": [&"ReverbMedium", 0.16, 0.5],
	&"master_bedroom": [&"ReverbMedium", 0.14, 0.4],
	&"child_bedroom": [&"ReverbMedium", 0.06, 0.3],
	&"study": [&"ReverbMedium", 0.04, 0.3],
	&"cellar_stairs": [&"ReverbLarge", 0.35, 0.6],
	&"cellar": [&"ReverbLarge", 0.65, 0.8],
}
const BEDS: Dictionary = {
	&"utility_room": {"amb_roomtone_house": -20.0, "amb_rain": -10.0},
	&"kitchen": {"amb_roomtone_house": -18.0, "amb_rain": -18.0},
	&"living_room": {"amb_roomtone_house": -20.0, "amb_rain": -20.0},
	&"foyer": {"amb_roomtone_house": -20.0, "amb_rain": -12.0},
	&"hallway": {"amb_roomtone_house": -16.0, "amb_rain": -28.0},
	&"bathroom": {"amb_roomtone_house": -20.0, "amb_rain": -22.0},
	&"child_bedroom": {"amb_roomtone_house": -30.0, "amb_rain": -34.0},
	&"master_bedroom": {"amb_roomtone_house": -20.0, "amb_rain": -18.0},
	&"study": {"amb_roomtone_house": -24.0},
	&"cellar_stairs":
	{"amb_roomtone_house": -26.0, "amb_roomtone_cellar": -22.0, "amb_rain": -36.0},
	&"cellar": {"amb_roomtone_cellar": -14.0},
}
# A2: [id, hinge jamb (x, z), room the leaf parks in, start state]; sound.md 4.1 creak pitch (0 = n/a).
const DOORS: Array = [
	[&"door_utility", Vector2(-0.1, 2.2), &"kitchen", &"closed", 1.00],
	[&"door_kitchen_hall", Vector2(5.1, 3.25), &"hallway", &"closed", 0.92],
	[&"door_cellar", Vector2(5.1, 0.1), &"", &"locked", 0.0],
	[&"door_bathroom", Vector2(15.2, 4.6), &"bathroom", &"open", 1.12],
	[&"door_master_bedroom", Vector2(13.3, 2.8), &"master_bedroom", &"open", 0.88],
	[&"door_child_bedroom", Vector2(16.3, 3.25), &"child_bedroom", &"closed", 1.06],
	[&"door_study", Vector2(9.8, 6.8), &"study", &"locked", 0.96],
	[&"door_front", Vector2(7.5, 8.3), &"foyer", &"locked", 0.0],
]
# A4: drawer / cabinet front sizes (width, height).
const STORAGES: Dictionary = {
	&"drawer_kitchen_1": Vector2(0.5, 0.15),
	&"drawer_kitchen_2": Vector2(0.5, 0.15),
	&"drawer_kitchen_3": Vector2(0.5, 0.15),
	&"drawer_living_room": Vector2(0.4, 0.12),
	&"cabinet_bathroom": Vector2(0.6, 0.55),
	&"drawer_child_dresser": Vector2(0.8, 0.18),
	&"drawer_master_nightstand_l": Vector2(0.38, 0.12),
	&"drawer_master_nightstand_r": Vector2(0.38, 0.12),
	&"drawer_study_desk_l": Vector2(0.45, 0.16),
	&"drawer_study_desk_r": Vector2(0.45, 0.16),
}
# A5.2: [id, item, amount, container, position (x, y, z)].
const PICKUPS: Array = [
	[&"battery_01", &"battery", 1, &"drawer_kitchen_2", Vector3(1.10, 0.68, 0.35)],
	[&"battery_02", &"battery", 1, &"cabinet_bathroom", Vector3(13.68, 1.36, 5.8)],
	[&"battery_03", &"battery", 1, &"drawer_living_room", Vector3(4.10, 0.38, 9.30)],
	[&"battery_04", &"battery", 1, &"drawer_master_nightstand_l", Vector3(12.82, 0.38, -1.55)],
	[&"ammo_01", &"ammo", 2, &"drawer_master_nightstand_r", Vector3(15.07, 0.38, -1.55)],
	[&"ammo_02", &"ammo", 2, &"", Vector3(0.6, -1.69, 2.95)],
	[&"pistol", &"pistol", 1, &"drawer_study_desk_r", Vector3(11.17, 0.56, 8.25)],
	[&"key_front_door", &"key_front_door", 1, &"drawer_study_desk_l", Vector3(12.12, 0.56, 8.25)],
	[&"key_study", &"key_study", 1, &"piggy_bank", Vector3(19.3, 0.02, 4.7)],
	[&"crowbar", &"crowbar", 1, &"", Vector3(0.36, -1.25, 2.4)],
]
# A5.4: [switch id, room, start, fixture (x, y, z), range, energy, colour].
const LIGHTS: Array = [
	[&"light_kitchen", &"kitchen", &"on", Vector3(2.5, 2.4, 2.3), 6.0, 1.4, Color("ffc98a")],
	[&"light_hallway", &"hallway", &"on", Vector3(10.0, 2.5, 3.7), 7.5, 1.4, Color("ffc98a")],
	[
		&"light_living_room",
		&"living_room",
		&"off",
		Vector3(3.0, 2.35, 7.2),
		6.5,
		1.4,
		Color("ffc98a")
	],
	[&"light_bathroom", &"bathroom", &"off", Vector3(14.9, 2.5, 6.2), 4.5, 1.2, Color("cfe4d8")],
	[
		&"light_child_bedroom",
		&"child_bedroom",
		&"off",
		Vector3(18.15, 2.4, 3.7),
		5.0,
		1.3,
		Color("ffc98a")
	],
	[
		&"light_master_bedroom",
		&"master_bedroom",
		&"off",
		Vector3(13.95, 2.35, 0.9),
		5.5,
		1.3,
		Color("ffc98a")
	],
	[&"light_study", &"study", &"off", Vector3(11.65, 2.3, 6.7), 5.0, 1.2, Color("e8d9a0")],
]
# A5.1: [id, kind, stand point (x, z), hidden camera (x, y, z), shell visible].
const HIDING: Array = [
	[&"hide_utility_locker", "locker", Vector2(-2.2, 3.15), Vector3(-2.95, 1.55, 3.15), true],
	[&"hide_hall_closet", "closet", Vector2(10.7, 3.4), Vector3(10.7, 1.55, 2.45), true],
	[&"hide_foyer_closet", "closet", Vector2(9.25, 5.85), Vector3(9.25, 1.55, 5.0), true],
	[&"hide_child_bed", "under_bed", Vector2(18.5, 2.8), Vector3(19.15, 0.25, 2.8), false],
	[&"hide_child_closet", "closet", Vector2(17.05, 4.55), Vector3(17.05, 1.55, 5.4), true],
	[&"hide_master_bed", "under_bed", Vector2(13.95, 0.65), Vector3(13.95, 0.25, -0.1), false],
	[&"hide_master_wardrobe", "closet", Vector2(15.05, 1.2), Vector3(15.9, 1.55, 1.2), true],
]
const OTHER_IDS: Array[StringName] = [
	&"note_01",
	&"note_02",
	&"note_03",
	&"note_04",
	&"note_05",
	&"piggy_bank",
	&"window_utility",
	&"back_door_utility"
]
# A5.5: [id, room, centre (x, z)] of the creaky boards and debris patches.
const PATCHES: Array = [
	[&"creaky_hall_1", &"hallway", Vector2(6.5, 3.4)],
	[&"creaky_hall_2", &"hallway", Vector2(9.5, 4.0)],
	[&"creaky_hall_3", &"hallway", Vector2(13.9, 4.0)],
	[&"creaky_hall_4", &"hallway", Vector2(15.6, 3.4)],
	[&"creaky_foyer_1", &"foyer", Vector2(7.6, 5.2)],
	[&"creaky_foyer_2", &"foyer", Vector2(9.2, 7.4)],
	[&"creaky_living_1", &"living_room", Vector2(2.1, 5.0)],
	[&"creaky_living_2", &"living_room", Vector2(5.6, 6.05)],
	[&"creaky_study_1", &"study", Vector2(11.65, 7.5)],
	[&"creaky_master_1", &"master_bedroom", Vector2(15.1, -0.7)],
	[&"debris_hall", &"hallway", Vector2(12.2, 3.38)],
	[&"debris_foyer", &"foyer", Vector2(7.6, 7.7)],
	[&"debris_kitchen", &"kitchen", Vector2(4.25, 0.55)],
]
# A1.5 thresholds: centre (x, y, z) -> surface id.
const THRESHOLDS: Array = [
	[Vector3(-0.1, 0.0, 1.75), &"tile"],
	[Vector3(5.1, 0.0, 3.7), &"wood"],
	[Vector3(5.1, 0.0, 0.55), &"tile"],
	[Vector3(14.75, 0.0, 4.6), &"wood"],
	[Vector3(13.75, 0.0, 2.8), &"wood"],
	[Vector3(16.3, 0.0, 3.7), &"wood"],
	[Vector3(9.8, 0.0, 6.35), &"wood"],
	[Vector3(7.95, 0.0, 8.3), &"wood"],
	[Vector3(2.5, 0.0, 4.6), &"wood"],
	[Vector3(6.1, 0.0, 6.45), &"wood"],
	[Vector3(7.95, 0.0, 4.6), &"wood"],
	[Vector3(9.75, -2.6, 1.2), &"concrete"],
]
# level_art C1 positions (x, y, z) and sound.md 9.2 groups.
const EMITTERS: Array = [
	[&"emit_utility_rain_window", &"utility_room", Vector3(-1.75, 1.4, 0.05), &"amb_rain_window"],
	[&"emit_utility_heater", &"utility_room", Vector3(-0.6, 1.0, 0.5), &"metal_tick"],
	[&"emit_kitchen_fridge", &"kitchen", Vector3(0.4, 1.0, 4.1), &"amb_fridge_hum"],
	[&"emit_kitchen_fridge_shudder", &"kitchen", Vector3(0.4, 1.0, 4.1), &"fridge_shudder"],
	[&"emit_kitchen_tap", &"kitchen", Vector3(1.8, 1.0, 0.3), &"tap_drip"],
	[&"emit_living_chimney", &"living_room", Vector3(0.5, 0.8, 7.2), &"amb_wind_chimney"],
	[&"emit_foyer_door_wind", &"foyer", Vector3(7.95, 1.2, 8.1), &"wind_boards"],
	[&"emit_foyer_porch_rain", &"foyer", Vector3(7.95, 2.4, 8.0), &"amb_rain_window"],
	[&"emit_hallway_settle_a", &"hallway", Vector3(8.85, 2.5, 3.7), &"house_settle"],
	[&"emit_hallway_settle_b", &"hallway", Vector3(12.55, 2.5, 3.7), &"house_settle"],
	[&"emit_bathroom_tap", &"bathroom", Vector3(13.8, 0.95, 5.8), &"tap_drip"],
	[&"emit_bathroom_pipes", &"bathroom", Vector3(13.8, 1.5, 5.8), &"pipes_knock"],
	[&"emit_master_shutter", &"master_bedroom", Vector3(16.0, 1.5, -0.7), &"shutter_knock"],
	[&"emit_cellar_furnace", &"cellar", Vector3(3.35, -2.0, 3.9), &"amb_furnace_hiss"],
	[&"emit_cellar_furnace_tick", &"cellar", Vector3(4.0, -1.6, 3.9), &"metal_tick"],
	[&"emit_cellar_drip", &"cellar", Vector3(8.1, -2.55, 1.4), &"cellar_drip"],
]
const REQUIRED_POINTS: Array[StringName] = [
	&"player_spawn",
	&"nest_point",
	&"stair_top_point",
	&"stair_foot_point",
	&"tool_wall_point",
	&"nest_route_a",
	&"nest_search_1",
	&"nest_search_2",
	&"nest_search_3",
	&"nest_search_4",
	&"bank_point",
	&"retreat_point_1",
	&"retreat_point_2",
	&"retreat_point_3"
]
const GROUND_ROOMS: Array[StringName] = [
	&"utility_room",
	&"kitchen",
	&"living_room",
	&"foyer",
	&"hallway",
	&"bathroom",
	&"child_bedroom",
	&"master_bedroom",
	&"study"
]
const DEAD_ENDS: Array[StringName] = [
	&"utility_room", &"bathroom", &"child_bedroom", &"master_bedroom", &"study", &"cellar"
]
const HORSESHOE: Array[StringName] = [
	&"patrol_hallway_2", &"patrol_kitchen_1", &"patrol_living_room_2"
]
# Cased openings: [id, centre, axis across the opening].
const OPENINGS: Array = [
	[&"kitchen_living_room", Vector3(2.5, 0.0, 4.6), Vector3.BACK],
	[&"living_room_foyer", Vector3(6.1, 0.0, 6.45), Vector3.RIGHT],
	[&"foyer_hallway", Vector3(7.95, 0.0, 4.6), Vector3.BACK],
	[&"cellar_stairs_cellar", Vector3(9.75, -2.6, 1.2), Vector3.BACK],
]

var _house: HouseLevel = null
var _map: RID = RID()


func run() -> void:
	_test_builder_file()
	Level.clear()
	Game.go_to_title()
	_house = (load(HOUSE) as PackedScene).instantiate() as HouseLevel
	add_child(_house)
	if not Level.is_ready:
		await Level.level_ready
	_map = _house.get_world_3d().navigation_map
	# Item 8: the first path query after level_ready succeeds (before any other frame).
	var first: PackedVector3Array = NavigationServer3D.map_get_path(
		_map, Vector3(-1.5, 0.0, 0.8), Vector3(7.95, 0.0, 6.3), true
	)
	check(_reaches(first, Vector3(7.95, 0.0, 6.3)), "8: the first path query after level_ready")
	await get_tree().physics_frame
	_test_volumes()
	_test_instances()
	_test_points()
	_test_hazards()
	_test_start_states()
	_test_room_graph()
	_test_navmesh()
	_test_path_lengths()
	_test_surfaces()
	_test_bodies()
	_test_render_layers()
	_test_emitters()
	_test_budgets()
	SPEC.new().call(&"run_all", self, _house)
	await _test_title_and_porch()
	await _free_house()
	await _test_debug_start()
	# Teardown: no level is left; end the run and stop every voice still fading so nothing plays at exit.
	Game.go_to_title()
	Sfx.stop_all(0.0)
	await wait_frames(3)
	OS.delay_msec(250)  # the audio thread releases stopped playbacks in real time, not per frame
	await wait_frames(3)


# ---- helpers -----------------------------------------------------------------------------------


func _node(id: StringName) -> Node:
	var node: Node = Level.get_by_id(id)
	return node if node != null and is_instance_valid(node) else null


func _path(from: Vector3, to: Vector3) -> PackedVector3Array:
	return NavigationServer3D.map_get_path(_map, from, to, true)


func _length(path: PackedVector3Array) -> float:
	var total: float = 0.0
	for i: int in range(1, path.size()):
		total += path[i - 1].distance_to(path[i])
	return total


## The path ends within `tolerance` (horizontally, and 0.4 m vertically) of `target`.
func _reaches(path: PackedVector3Array, target: Vector3, tolerance: float = 0.5) -> bool:
	if path.size() < 2:
		return false
	var end: Vector3 = path[path.size() - 1]
	var flat: Vector2 = Vector2(end.x - target.x, end.z - target.z)
	return flat.length() <= tolerance and absf(end.y - target.y) <= 0.4


func _path_length(from: Vector3, to: Vector3) -> float:
	var path: PackedVector3Array = _path(from, to)
	return _length(path) if _reaches(path, to, 0.6) else INF


func _point(id: StringName) -> Vector3:
	var point: Node3D = Level.get_point(id)
	return point.global_position if point != null else Vector3(INF, INF, INF)


func _aabb(row: Array) -> AABB:
	var low: Vector3 = Vector3(row[0], row[2], row[4])
	return AABB(low, Vector3(row[1], row[3], row[5]) - low)


func _box_aabbs(area: Node) -> Array[AABB]:
	var result: Array[AABB] = []
	for child: Node in area.get_children():
		var shape: CollisionShape3D = child as CollisionShape3D
		if shape != null and shape.shape is BoxShape3D:
			var size: Vector3 = (shape.shape as BoxShape3D).size
			result.append(AABB(shape.global_position - size * 0.5, size))
	return result


func _aabb_near(a: AABB, b: AABB) -> bool:
	return a.position.distance_to(b.position) < 0.002 and a.size.distance_to(b.size) < 0.002


func _room_bit(room_id: StringName) -> int:
	return Ids.render_bit(Ids.room_render_layer(room_id))


func _in_instance(node: Node) -> bool:
	return node.owner != _house


## Frees the house and stops the voices its emitters and actors left fading, so the next house starts
## with free voice pools (the test builds five houses back to back).
func _free_house() -> void:
	if _house != null:
		_house.queue_free()
		_house = null
	await wait_frames(2)
	Level.clear()
	Sfx.stop_all(0.0)
	await wait_frames(1)


# ---- 1. builder --------------------------------------------------------------------------------


func _test_builder_file() -> void:
	var text: String = FileAccess.get_file_as_string(HOUSE)
	check(
		text.contains("instance=ExtResource("), "1: house.tscn holds instance=ExtResource entries"
	)
	check(text.contains('[node name="door_front"'), "1: house.tscn holds named nodes")
	var script: GDScript = load(BUILDER_SCRIPT) as GDScript
	check(not script.call(&"may_write", true, false), "1: no overwrite without --force")
	check(script.call(&"may_write", true, true), "1: --force overwrites")
	check(script.call(&"may_write", false, false), "1: a missing file is written")
	var before_hash: String = FileAccess.get_md5(HOUSE)
	var before_time: int = FileAccess.get_modified_time(HOUSE)
	var builder: Node = script.new() as Node
	var code: int = builder.call(&"run", PackedStringArray())
	builder.free()
	check_eq(code, 1, "1: a run without --force refuses")
	check_eq(FileAccess.get_md5(HOUSE), before_hash, "1: a run without --force leaves the file")
	check_eq(FileAccess.get_modified_time(HOUSE), before_time, "1: ... and its time")


# ---- 2. volumes --------------------------------------------------------------------------------


func _test_volumes() -> void:
	var total: float = 0.0
	var all_boxes: Array = []  # [room, AABB]
	for room_id: StringName in Ids.ROOMS:
		var volume: RoomVolume = Level.get_room(room_id)
		check(volume != null, "2: %s has a RoomVolume" % room_id)
		if volume == null:
			continue
		var boxes: Array[AABB] = _box_aabbs(volume)
		var expected: Array = VOLUMES[room_id]
		check_eq(boxes.size(), expected.size(), "2: %s box count" % room_id)
		for row: Array in expected:
			var want: AABB = _aabb(row)
			var found: bool = false
			for box: AABB in boxes:
				found = found or _aabb_near(box, want)
			check(found, "2: %s has box %s" % [room_id, want])
		for box: AABB in boxes:
			all_boxes.append([room_id, box])
		total += volume.get_area_m2()
		var reverb: Array = REVERB[room_id]
		check(volume.reverb_bus_enabled, "2: %s reverb enabled" % room_id)
		check_eq(volume.reverb_bus_name, reverb[0], "2: %s reverb bus" % room_id)
		check_near(volume.reverb_bus_amount, reverb[1], 0.001, "2: %s reverb amount" % room_id)
		check_near(volume.reverb_bus_uniformity, reverb[2], 0.001, "2: %s uniformity" % room_id)
		check_eq(volume.ambience_layers, BEDS[room_id], "2: %s ambience_layers" % room_id)
	check(total < 250.0, "2: summed floor area %.1f < 250 m2" % total)
	for i: int in all_boxes.size():
		for j: int in range(i + 1, all_boxes.size()):
			if all_boxes[i][0] == all_boxes[j][0]:
				continue
			var overlap: AABB = (all_boxes[i][1] as AABB).intersection(all_boxes[j][1])
			var depth: float = minf(overlap.size.x, minf(overlap.size.y, overlap.size.z))
			check(
				overlap.size == Vector3.ZERO or depth <= 0.001,
				"2: volumes of %s and %s overlap" % [all_boxes[i][0], all_boxes[j][0]]
			)


# ---- 3. instances and overrides ----------------------------------------------------------------


func _test_instances() -> void:
	for row: Array in DOORS:
		var door: DoorBase = _node(row[0]) as DoorBase
		check(door != null, "3: door %s exists" % row[0])
		if door == null:
			continue
		var side: float = -0.45 if door.get(&"hinge_side") == "left" else 0.45
		var jamb: Vector3 = door.global_transform * Vector3(side, 0.0, 0.0)
		check(
			Vector2(jamb.x, jamb.z).distance_to(row[1]) < 0.02,
			"3: %s hinge jamb at %s (got %s)" % [row[0], row[1], jamb]
		)
		if row[2] != &"":
			var swing: String = door.get(&"swing_side")
			check_eq(door.get(StringName(swing)), row[2], "3: %s parks in %s" % [row[0], row[2]])
		if row[4] > 0.0:
			check_near(door.get(&"creak_pitch"), row[4], 0.001, "3: %s creak_pitch" % row[0])
	var study: DoorBase = _node(&"door_study") as DoorBase
	if study != null:
		check_eq(study.get(&"leaf_material"), &"door_panel_study", "3: door_study leaf")
		check_eq(study.required_key, &"key_study", "3: door_study key")
	var child: Node = _node(&"door_child_bedroom")
	if child != null:
		check_eq(child.get(&"strip_light_id"), &"light_hallway", "3: child door strip light")
	var cellar: DoorBase = _node(&"door_cellar") as DoorBase
	if cellar != null:
		check_eq(cellar.get(&"dip_light_id"), &"light_kitchen", "3: cellar dip light")
		check_eq([cellar.room_a, cellar.room_b], [&"kitchen", &"cellar_stairs"], "3: cellar rooms")
	var front: DoorBase = _node(&"door_front") as DoorBase
	if front != null:
		check_eq([front.room_a, front.room_b], [&"foyer", &""], "3: front door rooms")
		check_near(front.get(&"open_angle"), 80.0, 0.001, "3: front door open_angle")
		check_eq((front.get(&"board_rest_points") as Array).size(), 3, "3: three board rests")
	for id: StringName in STORAGES:
		var storage: Node = _node(id)
		check(storage is Storage, "3: storage %s exists" % id)
		if storage is Storage:
			var size: Vector3 = (storage as Storage).front_size
			check(Vector2(size.x, size.y).distance_to(STORAGES[id]) < 0.001, "3: %s front" % id)
	for row: Array in PICKUPS:
		var pickup: Pickup = _node(row[0]) as Pickup
		check(pickup != null, "3: pickup %s exists" % row[0])
		if pickup == null:
			continue
		check_eq(pickup.item_id, row[1], "3: %s item" % row[0])
		check_eq(pickup.amount, row[2], "3: %s amount" % row[0])
		check_eq(pickup.container_id, row[3], "3: %s container" % row[0])
		check(pickup.global_position.distance_to(row[4]) < 0.01, "3: %s position" % row[0])
	for row: Array in LIGHTS:
		var light: LightBase = _node(row[0]) as LightBase
		check(light != null, "3: light %s exists" % row[0])
		var bulb: CeilingBulb = null
		if light != null:
			bulb = light.get_node_or_null(light.get(&"bulb_path")) as CeilingBulb
		check(bulb != null, "3: %s has its bulb" % row[0])
		if bulb == null:
			continue
		check_eq(bulb.room_id, row[1], "3: %s bulb room" % row[0])
		check(bulb.global_position.distance_to(row[3]) < 0.01, "3: %s fixture position" % row[0])
		check_near(bulb.light_range, row[4], 0.001, "3: %s range" % row[0])
		check_near(bulb.light_energy, row[5], 0.001, "3: %s energy" % row[0])
		check(bulb.light_color.is_equal_approx(row[6]), "3: %s colour" % row[0])
	var bathroom_bulb: CeilingBulb = null
	var bath_switch: Node = _node(&"light_bathroom")
	if bath_switch != null:
		bathroom_bulb = bath_switch.get_node_or_null(bath_switch.get(&"bulb_path")) as CeilingBulb
	check(bathroom_bulb != null and bathroom_bulb.flutter, "3: the bathroom tube flutters")
	for row: Array in HIDING:
		var spot: HidingSpotBase = _node(row[0]) as HidingSpotBase
		check(spot != null, "3: hiding %s exists" % row[0])
		if spot == null:
			continue
		check_eq(spot.kind, row[1], "3: %s kind" % row[0])
		var stand: Vector3 = spot.get_exit_position()
		check(Vector2(stand.x, stand.z).distance_to(row[2]) < 0.02, "3: %s stand point" % row[0])
		var eye: Vector3 = spot.get_view_transform().origin
		check(eye.distance_to(row[3]) < 0.02, "3: %s hidden camera (got %s)" % [row[0], eye])
		check_eq(spot.get(&"shell_visible"), row[4], "3: %s shell_visible" % row[0])
	var hall: Node = _node(&"hide_hall_closet")
	if hall != null:
		check_eq(hall.get(&"size"), Vector3(1.0, 2.05, 0.9), "3: hide_hall_closet size")
	for id: StringName in OTHER_IDS:
		check(_node(id) != null, "3: %s exists" % id)
	var placeholders: int = 0
	for node: Node in _house.find_children("*", "Marker3D", true, false):
		if node.has_meta(&"placeholder_scene"):
			placeholders += 1
	check_eq(placeholders, 0, "3: no placeholders in the house")


# ---- 4. points ---------------------------------------------------------------------------------


func _test_points() -> void:
	for id: StringName in REQUIRED_POINTS:
		check(Level.get_point(id) != null, "4: point %s registered" % id)
	check(Level.get_point(&"title_camera") is TitleCamera, "4: title_camera registered")
	check_eq(
		Level.room_at(_point(&"stair_top_point") + UP), &"cellar_stairs", "4: stair_top_point room"
	)
	check_eq(Level.room_at(_point(&"player_spawn") + UP), &"utility_room", "4: player_spawn room")
	check_eq(Level.room_at(_point(&"nest_point") + UP), &"cellar", "4: nest_point room")
	var patrols: Array[Node3D] = Level.get_points("patrol_")
	check_eq(patrols.size(), 12, "4: 12 patrol points")
	var per_room: Dictionary = {}
	for point: Node3D in patrols:
		var room: StringName = Level.room_at(point.global_position + UP)
		per_room[room] = per_room.get(room, 0) + 1
	for room_id: StringName in GROUND_ROOMS:
		check(per_room.get(room_id, 0) >= 1, "4: a patrol point in %s" % room_id)
	check(per_room.get(&"hallway", 0) >= 3, "4: 3 patrol points in hallway")
	var stalker: StalkerBase = Game.stalker
	check(stalker != null, "4: the stalker is registered")
	if stalker != null:
		check_eq(stalker.horseshoe_points, HORSESHOE, "4: horseshoe_points")


# ---- 5. hazards --------------------------------------------------------------------------------


func _test_hazards() -> void:
	var counts: Dictionary = {}
	for zone: HazardZone in Level.get_hazards():
		counts[zone.zone_type] = counts.get(zone.zone_type, 0) + 1
	check_eq(counts.get("creaky_board", 0), 10, "5: 10 creaky boards")
	check_eq(counts.get("creaky_tread", 0), 3, "5: 3 creaky treads")
	check_eq(counts.get("debris_patch", 0), 3, "5: 3 debris patches")
	check_eq(counts.get("dark_zone", 0), 1, "5: 1 dark zone")
	var per_room: Dictionary = {}
	for row: Array in PATCHES:
		var zone: HazardZone = _node(row[0]) as HazardZone
		check(zone != null, "5: hazard %s exists" % row[0])
		if zone == null:
			continue
		var floor_y: float = Level.get_room(row[1]).floor_y
		var centre: Vector3 = Vector3(row[2].x, floor_y, row[2].y)
		check(zone.contains_point(centre + UP), "5: %s covers its A5.5 centre" % row[0])
		check_eq(Level.room_at(centre + UP), row[1], "5: %s in %s" % [row[0], row[1]])
		if zone.zone_type == "creaky_board":
			per_room[row[1]] = per_room.get(row[1], 0) + 1
	check_eq(
		[per_room.get(&"hallway"), per_room.get(&"foyer"), per_room.get(&"living_room")],
		[4, 2, 2],
		"5: creaky boards per room (hallway, foyer, living_room)"
	)
	check_eq([per_room.get(&"study"), per_room.get(&"master_bedroom")], [1, 1], "5: study, master")
	for n: int in range(1, 13):
		var top: Vector3 = Vector3(5.2 + (n - 0.5) / 3.0, -0.2 * n, 0.55)
		var hit: bool = false
		for zone: HazardZone in Level.get_hazards(&"creaky_tread"):
			hit = hit or zone.contains_point(top + UP)
		check_eq(hit, n in [3, 6, 10], "5: creaky tread on tread %d" % n)
	var kitchen: HazardZone = _node(&"debris_kitchen") as HazardZone
	if kitchen != null:
		check(not kitchen.active, "5: debris_kitchen starts inactive")
		check_eq(kitchen.activate_on_cue, &"s2_burst", "5: debris_kitchen cue")
	var dark: HazardZone = _node(&"dark_zone") as HazardZone
	check(dark != null and _box_aabbs(dark).size() == 2, "5: dark_zone has two boxes")


# ---- 6, 7. start states and the room graph -----------------------------------------------------


func _test_start_states() -> void:
	for row: Array in DOORS:
		var door: DoorBase = _node(row[0]) as DoorBase
		if door != null:
			check_eq(door.get_state(), row[3], "6: %s starts %s" % [row[0], row[3]])
	for row: Array in LIGHTS:
		var light: LightBase = _node(row[0]) as LightBase
		if light != null:
			check_eq(light.get_state(), row[2], "6: %s starts %s" % [row[0], row[2]])


func _test_room_graph() -> void:
	var loop: Array[StringName] = [&"kitchen", &"hallway", &"foyer", &"living_room", &"kitchen"]
	for i: int in range(loop.size() - 1):
		check(
			Level.get_adjacent_rooms(loop[i]).has(loop[i + 1]),
			"7: %s - %s connected" % [loop[i], loop[i + 1]]
		)
	for room_id: StringName in DEAD_ENDS:
		var adjacent: Array[StringName] = Level.get_adjacent_rooms(room_id)
		check_eq(adjacent.size(), 1, "7: dead end %s has one connection %s" % [room_id, adjacent])


# ---- 8, 9. navigation --------------------------------------------------------------------------


func _test_navmesh() -> void:
	check(_house.nav_bake_ms < 2000, "8: bake took %d ms (< 2000)" % _house.nav_bake_ms)
	var mesh: NavigationMesh = (_house.get_node("Nav") as NavigationRegion3D).navigation_mesh
	check(mesh.get_polygon_count() > 0, "8: the navmesh has polygons")
	var vertices: PackedVector3Array = mesh.get_vertices()
	var bad: Array[String] = []
	for i: int in mesh.get_polygon_count():
		var polygon: PackedInt32Array = mesh.get_polygon(i)
		var centre: Vector3 = Vector3.ZERO
		for index: int in polygon:
			centre += vertices[index]
		centre /= float(polygon.size())
		var room_id: StringName = Level.room_at(centre + UP)
		if room_id == &"":
			bad.append("outside every room at %s" % centre)
		elif room_id != &"cellar_stairs" and centre.y - Level.get_room(room_id).floor_y > 0.3:
			bad.append("%.2f m above the %s floor at %s" % [centre.y, room_id, centre])
	check(bad.is_empty(), "8: navmesh polygons on room floors: %s" % ", ".join(bad))
	var nest: Vector3 = _point(&"nest_point")
	for point: Node3D in Level.get_points("patrol_"):
		check(
			_reaches(_path(nest, point.global_position), point.global_position),
			"8: path nest_point -> %s" % point.name
		)
	var front: DoorBase = _node(&"door_front") as DoorBase
	var doorway: Vector3 = front.get_doorway_position()
	check(_reaches(_path(_point(&"player_spawn"), doorway), doorway, 0.4), "8: spawn -> door_front")
	for door: DoorBase in Level.get_doors():
		if door.room_b == &"":
			continue
		var normal: Vector3 = door.get_doorway_normal()
		_check_crossing(String(door.instance_id), door.get_doorway_position(), normal)
	for row: Array in OPENINGS:
		_check_crossing(String(row[0]), row[1], row[2])
	var outside: Vector3 = Vector3(7.95, 0.0, 11.0)
	var out_path: PackedVector3Array = _path(_point(&"patrol_foyer_1"), outside)
	var outside_points: Array[Vector3] = []
	for p: Vector3 in out_path:
		if Level.room_at(p + UP) == &"":
			outside_points.append(p)
	check(
		out_path.size() >= 2 and outside_points.is_empty(),
		"8: no path leaves the house through door_front %s" % [outside_points]
	)
	var porch: Vector3 = NavigationServer3D.map_get_closest_point(_map, Vector3(7.95, -0.05, 9.2))
	check(porch.z < 8.5, "8: no navmesh on the porch (closest %s)" % porch)


func _check_crossing(label: String, centre: Vector3, normal: Vector3) -> void:
	var a: Vector3 = NavigationServer3D.map_get_closest_point(_map, centre - normal * 0.8)
	var b: Vector3 = NavigationServer3D.map_get_closest_point(_map, centre + normal * 0.8)
	var path: PackedVector3Array = _path(a, b)
	var ok: bool = _reaches(path, b, 0.2) and _length(path) < 2.6
	check(ok and a.distance_to(b) > 1.2, "8: a path crosses %s (%s -> %s)" % [label, a, b])


func _test_path_lengths() -> void:
	var cellar: Vector3 = (_node(&"door_cellar") as DoorBase).get_doorway_position()
	var child: Vector3 = (_node(&"door_child_bedroom") as DoorBase).get_doorway_position()
	var a: float = _path_length(cellar, child)
	check(a >= 13.0 and a < INF, "9: door_cellar -> door_child_bedroom %.2f m >= 13" % a)
	var b: float = _path_length(_point(&"stair_foot_point"), _point(&"tool_wall_point"))
	check(b >= 9.0 and b < INF, "9: stair_foot_point -> tool_wall_point %.2f m >= 9" % b)
	var closet: HidingSpotBase = _node(&"hide_foyer_closet") as HidingSpotBase
	var front: DoorBase = _node(&"door_front") as DoorBase
	var c: float = _path_length(closet.get_exit_position(), front.get_doorway_position())
	check(c >= 2.0 and c <= 3.0, "9: foyer closet stand point -> door_front %.2f m in 2..3" % c)
	for id: StringName in HORSESHOE:
		var d: float = _path_length(WORKING_SPOT, _point(id))
		check(d >= 6.0 and d < INF, "9: working spot -> %s %.2f m >= 6" % [id, d])


# ---- 10, 11. surfaces and bodies ---------------------------------------------------------------


func _test_surfaces() -> void:
	var space: PhysicsDirectSpaceState3D = _house.get_world_3d().direct_space_state
	var seen: Dictionary = {}
	var probes: Array = []  # [label, point, expected or &""]
	for point: Node3D in Level.get_points("patrol_"):
		probes.append([String(point.name), point.global_position, &""])
	probes.append(["player_spawn", _point(&"player_spawn"), &"tile"])
	for row: Array in THRESHOLDS:
		probes.append(["threshold %s" % row[0], row[0], row[1]])
	for row: Array in probes:
		var hit: SurfaceProbe.Hit = SurfaceProbe.probe(space, row[1])
		var body: Node = _floor_body(space, row[1])
		check(body is FloorSurface, "10: a FloorSurface under %s" % row[0])
		if row[2] != &"":
			check_eq(hit.surface_id, row[2], "10: surface under %s" % row[0])
		seen[hit.surface_id] = true
	for node: Node in _house.find_children("*", "FloorSurface", true, false):
		seen[StringName((node as FloorSurface).surface_id)] = true
	var debris: SurfaceProbe.Hit = SurfaceProbe.probe(space, Vector3(12.2, 0.0, 3.38))
	seen[debris.surface_id] = true
	for surface: StringName in Ids.SURFACES:
		check(seen.has(surface), "10: surface %s occurs" % surface)


func _floor_body(space: PhysicsDirectSpaceState3D, at: Vector3) -> Node:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		at + Vector3.UP * 0.5, at + Vector3.DOWN * 0.5, Ids.LAYER_WORLD
	)
	var result: Dictionary = space.intersect_ray(query)
	return result.get("collider") as Node if not result.is_empty() else null


func _test_bodies() -> void:
	var rooms: Node = _house.get_node("Rooms")
	var stray: Array[String] = []
	for node: Node in _house.find_children("*", "CollisionObject3D", true, false):
		var body: CollisionObject3D = node as CollisionObject3D
		if body.collision_layer & Ids.LAYER_WORLD and not rooms.is_ancestor_of(body):
			stray.append(String(_house.get_path_to(body)))
	check(stray.is_empty(), "11: layer-1 bodies only under Rooms: %s" % ", ".join(stray))
	var porch: Node = _house.get_node("Porch")
	check(
		(
			porch.find_children("*", "CollisionObject3D", true, false).is_empty()
			and porch.find_children("*", "CollisionShape3D", true, false).is_empty()
		),
		"11: Porch has no collider"
	)
	var trigger: CollisionShape3D = _house.get_node_or_null("Doors/door_front/ExitTrigger/Shape")
	check(trigger != null and trigger.shape is BoxShape3D, "11: the escape trigger exists")
	if trigger != null and trigger.shape is BoxShape3D:
		var size: Vector3 = (trigger.shape as BoxShape3D).size
		var centre: Vector3 = trigger.global_position
		var basis: Basis = trigger.global_basis
		var half_x: float = absf((basis * Vector3(size.x * 0.5, 0.0, 0.0)).x)
		var half_z: float = absf((basis * Vector3(0.0, 0.0, size.z * 0.5)).z)
		check(
			absf(centre.x - 7.95) < 0.01 and absf(half_x - 0.45) < 0.01,
			"11: trigger spans x 7.5..8.4"
		)
		check(
			centre.z - half_z < 8.4 and centre.z + half_z > 8.2,
			"11: trigger lies across the front threshold (z %.2f +/- %.2f)" % [centre.z, half_z]
		)


# ---- 12. render layers ---------------------------------------------------------------------------


func _test_render_layers() -> void:
	var wrong: Array[String] = []
	for room_id: StringName in Ids.ROOMS:
		var room: Node = _house.get_node("Rooms/%s" % room_id)
		var bit: int = _room_bit(room_id)
		for node: Node in room.find_children("*", "MeshInstance3D", true, false):
			var mesh: MeshInstance3D = node as MeshInstance3D
			var under_props: bool = room.get_node("Props").is_ancestor_of(mesh)
			if _in_instance(mesh) and not under_props:
				continue
			var mesh_name: String = mesh.name
			var ok: bool = mesh.layers == bit
			if (
				mesh_name.begins_with("Threshold_")
				or mesh_name.begins_with("Trim_")
				or (mesh.get_parent().name.begins_with("Threshold_"))
			):
				ok = mesh.layers & bit != 0 and _room_layers_only(mesh.layers)
			if not ok:
				wrong.append("%s (%d)" % [_house.get_path_to(mesh), mesh.layers])
	check(wrong.is_empty(), "12: room meshes on their room's layer: %s" % ", ".join(wrong))
	_check_two_layers()
	var outside: Array[String] = []
	for top: String in ["Porch", "Backdrops"]:
		for node: Node in _house.get_node(top).find_children("*", "MeshInstance3D", true, false):
			if (node as MeshInstance3D).layers != Ids.render_bit(Ids.RENDER_PORCH):
				outside.append(String(node.name))
	check(outside.is_empty(), "12: porch and backdrops on layer 13: %s" % ", ".join(outside))
	var dynamic: int = Ids.render_bit(Ids.RENDER_DYNAMIC)
	var furnace: Light3D = _house.get_node("Rooms/cellar/Lights/FurnaceGlow") as Light3D
	check_eq(furnace.light_cull_mask, _room_bit(&"cellar") | dynamic, "12: furnace glow cull mask")
	var slit: Light3D = _house.get_node("Rooms/cellar_stairs/Lights/StairSlit") as Light3D
	check_eq(
		slit.light_cull_mask, _room_bit(&"cellar_stairs") | dynamic, "12: stair slit cull mask"
	)
	var porch: Light3D = _house.get_node("Porch/PorchLight") as Light3D
	check_eq(
		porch.light_cull_mask,
		Ids.render_bit(Ids.RENDER_PORCH) | dynamic | _room_bit(&"foyer"),
		"12: porch light cull mask"
	)
	for top: String in ["Rooms", "Doors", "Hazards"]:
		for node: Node in _house.get_node(top).find_children("*", "Light3D", true, false):
			check(not (node as Light3D).shadow_enabled, "12: %s casts no shadow" % node.name)


func _room_layers_only(layers: int) -> bool:
	for room_id: StringName in Ids.ROOMS:
		layers &= ~_room_bit(room_id)
	return layers == 0


func _check_two_layers() -> void:
	var pairs: Dictionary = {
		"Threshold_door_utility": [&"kitchen", &"utility_room"],
		"Threshold_door_cellar": [&"kitchen", &"cellar_stairs"],
		"Threshold_kitchen_living_room": [&"living_room", &"kitchen"],
		"Threshold_landing_cellar": [&"cellar", &"cellar_stairs"],
	}
	for node_name: String in pairs:
		var found: Array[Node] = _house.find_children(node_name, "FloorSurface", true, false)
		check(found.size() == 1, "12: %s exists" % node_name)
		if found.size() != 1:
			continue
		var mesh: MeshInstance3D = found[0].get_node_or_null("Mesh") as MeshInstance3D
		var want: int = _room_bit(pairs[node_name][0]) | _room_bit(pairs[node_name][1])
		check(mesh != null and mesh.layers == want, "12: %s on both rooms' layers" % node_name)


# ---- 13, 14. emitters and budgets --------------------------------------------------------------


func _test_emitters() -> void:
	var count: int = _house.find_children("emit_*", "SfxEmitter3D", true, false).size()
	check_eq(count, 16, "13: 16 emit_* nodes")
	for row: Array in EMITTERS:
		var emitter: SfxEmitter3D = (
			_house.get_node_or_null("Rooms/%s/Audio/%s" % [row[1], row[0]]) as SfxEmitter3D
		)
		check(emitter != null, "13: %s exists in %s" % row.slice(0, 2))
		if emitter == null:
			continue
		check(emitter.global_position.distance_to(row[2]) < 0.001, "13: %s position" % row[0])
		check(
			Level.get_room(row[1]).contains_point(emitter.global_position), "13: %s inside" % row[0]
		)
		check_eq(emitter.sfx_group, row[3], "13: %s group" % row[0])
		check_eq(emitter.stop_on_cue, &"s2_started", "13: %s stop_on_cue" % row[0])
		check_eq(emitter.resume_on_cue, &"s2_emerged", "13: %s resume_on_cue" % row[0])
	var wind: SfxEmitter3D = (
		_house.get_node("Rooms/foyer/Audio/emit_foyer_door_wind") as SfxEmitter3D
	)
	check_eq(wind.end_on_cue, &"front_door_opened", "13: door wind ends on front_door_opened")


func _test_budgets() -> void:
	var visible: int = 0
	var total: int = 0
	var triangles: int = 0
	for node: Node in _house.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node as MeshInstance3D
		total += 1
		if not mesh.is_visible_in_tree() or mesh.mesh == null:
			continue
		visible += 1
		triangles += mesh.mesh.get_faces().size()
	triangles = roundi(triangles / 3.0)
	print("test_level: %d MeshInstance3D (%d visible), %d triangles" % [total, visible, triangles])
	check(visible <= 600, "14: %d visible MeshInstance3D <= 600" % visible)
	check(triangles < 25000, "14: %d triangles < 25000" % triangles)
	var lights: Array[String] = []
	var actors: Array[Node] = [_house.get_node("Player"), _house.get_node("Stalker")]
	for node: Node in _house.find_children("*", "Light3D", true, false):
		if not actors[0].is_ancestor_of(node) and not actors[1].is_ancestor_of(node):
			lights.append(String(node.name))
	check_eq(lights.size(), 11, "14: 11 light nodes in the level %s" % [lights])


# ---- 15. title and porch -----------------------------------------------------------------------


func _test_title_and_porch() -> void:
	var camera: TitleCamera = _house.get_title_camera() as TitleCamera
	var player: PlayerBase = _house.get_node("Player") as PlayerBase
	check(_house.is_title_mode(), "15: title mode in state title")
	check(camera != null and camera.is_current(), "15: the title camera is current")
	check(camera != null and camera.is_glow_on(), "15: TitleGlow is on")
	check(player != null and not player.visible, "15: the player is hidden")
	check(player != null and not player.can_process(), "15: the player is not processing")
	check(camera != null and is_equal_approx(camera.fov, 55.0), "15: title camera FOV 55")
	if camera != null:
		check_near(camera.get_glide_offset(24.0), 0.4, 0.001, "15: the glide reaches 0.4 m at 24 s")
		check_near(camera.get_glide_offset(48.0), 0.0, 0.001, "15: ... and is back at 48 s")
	check(not (_house.get_node("Porch") as Node3D).visible, "15: Porch hidden at start")
	Game.start_run()
	Game.begin_play()
	await wait_frames(2)
	check(not _house.is_title_mode(), "15: play mode in state playing")
	check(camera != null and not camera.is_glow_on(), "15: TitleGlow is off in play")
	check(camera != null and not camera.is_current(), "15: the title camera is not current in play")
	check(player != null and player.visible and player.can_process(), "15: the player plays")
	check(not (_house.get_node("Porch") as Node3D).visible, "15: Porch hidden in play")
	Game.cue(Ids.CUE_FRONT_DOOR_STARTED)
	check((_house.get_node("Porch") as Node3D).visible, "15: Porch shown on front_door_started")


# ---- 16. debug_start ---------------------------------------------------------------------------


func _test_debug_start() -> void:
	# Loaded the way Main loads it (not the current scene): the export is ignored.
	Game.go_to_title()
	var house: HouseLevel = (load(HOUSE) as PackedScene).instantiate() as HouseLevel
	house.debug_start = &"finale"
	add_child(house)
	if not Level.is_ready:
		await Level.level_ready
	await wait_frames(3)
	check_eq(Game.state, Ids.STATE_TITLE, "16: loaded by Main: still on the title")
	check(not Game.get_flag(Ids.FLAG_BANK_SMASHED), "16: loaded by Main: debug_start ignored")
	check(not Inventory.has_item(Ids.ITEM_CROWBAR), "16: loaded by Main: no items")
	_house = house
	await _free_house()
	for preset: StringName in [&"start", &"after_breakout", &"armed", &"finale"]:
		await _run_preset(preset)


func _run_preset(preset: StringName) -> void:
	var house: HouseLevel = (load(HOUSE) as PackedScene).instantiate() as HouseLevel
	house.debug_start = preset
	get_tree().root.add_child(house)
	get_tree().current_scene = house
	if not Level.is_ready:
		await Level.level_ready
	await wait_frames(3)
	_house = house
	var label: String = "16 %s:" % preset
	check(house.is_direct_run(), "%s runs as the current scene" % label)
	check_eq(Game.state, Ids.STATE_PLAYING, "%s playing" % label)
	var breakout: bool = preset != &"start"
	var armed: bool = preset == &"armed" or preset == &"finale"
	var finale: bool = preset == &"finale"
	check_eq(Game.get_flag(Ids.FLAG_BANK_SMASHED), breakout, "%s bank_smashed" % label)
	check_eq(Game.get_flag(Ids.FLAG_STALKER_RELEASED), breakout, "%s stalker_released" % label)
	check_eq(Game.menace, 2 if armed else (1 if breakout else 0), "%s menace" % label)
	var cellar: DoorBase = _node(&"door_cellar") as DoorBase
	check_eq(
		cellar.get_state(), Ids.DOOR_BROKEN if breakout else Ids.DOOR_LOCKED, "%s cellar" % label
	)
	for id: StringName in [&"light_kitchen", &"light_hallway"]:
		var light: LightBase = _node(id) as LightBase
		check_eq(
			light.get_state(), Ids.LIGHT_BURST if breakout else Ids.LIGHT_ON, "%s %s" % [label, id]
		)
	check_eq((_node(&"debris_kitchen") as HazardZone).active, breakout, "%s debris_kitchen" % label)
	check_eq(Inventory.has_item(Ids.ITEM_KEY_STUDY), breakout, "%s key_study" % label)
	check_eq(_node(&"key_study") == null, breakout, "%s key_study pickup freed" % label)
	var study: DoorBase = _node(&"door_study") as DoorBase
	check_eq(
		study.get_state(), Ids.DOOR_CLOSED if armed else Ids.DOOR_LOCKED, "%s door_study" % label
	)
	check_eq(Game.get_flag(Ids.FLAG_STUDY_UNLOCKED), armed, "%s study_unlocked" % label)
	check_eq(Inventory.count(Ids.ITEM_PISTOL), 1 if armed else 0, "%s pistol" % label)
	check_eq(Inventory.count(Ids.ITEM_AMMO), 2 if armed else 0, "%s ammo" % label)
	check_eq(Inventory.has_item(Ids.ITEM_KEY_FRONT_DOOR), armed, "%s key_front_door" % label)
	check_eq(_node(&"pistol") == null, armed, "%s pistol pickup freed" % label)
	check_eq(Inventory.has_item(Ids.ITEM_CROWBAR), finale, "%s crowbar" % label)
	check_eq(Game.get_flag(Ids.FLAG_NEST_RETURN_DONE), finale, "%s nest_return_done" % label)
	var player: PlayerBase = house.get_node("Player") as PlayerBase
	var stalker: StalkerBase = Game.stalker
	var want_player: Vector3 = Vector3(-1.5, 0.0, 0.8)
	var want_stalker: Vector3 = Vector3(1.3, -2.6, 5.5)
	if finale:
		want_player = Vector3(7.95, 0.0, 6.8)
		want_stalker = Vector3(11.4, 0.0, 3.2)
	elif armed:
		want_player = Vector3(11.6, 0.0, 6.3)
		want_stalker = Vector3(1.2, 0.0, 3.3)
	elif breakout:
		want_player = Vector3(19.0, 0.0, 4.8)
		want_stalker = Vector3(1.2, 0.0, 3.3)
	var feet: Vector3 = player.get_feet_position()
	check(
		feet.distance_to(want_player) < 0.3, "%s player at %s (got %s)" % [label, want_player, feet]
	)
	if finale:
		var look: Vector3 = player.get_look_direction()
		check(look.z > 0.9, "%s the player faces door_front (%s)" % [label, look])
	check(stalker != null, "%s stalker registered" % label)
	if stalker != null:
		var at: Vector3 = stalker.global_position
		check(
			at.distance_to(want_stalker) < 1.0,
			"%s stalker at %s (got %s)" % [label, want_stalker, at]
		)
		if breakout:
			check_eq(stalker.get_state(), Ids.STALKER_PATROL, "%s stalker patrols" % label)
	get_tree().current_scene = self
	await _free_house()
