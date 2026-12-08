extends RefCounted
## Part two of the level acceptance test (tech.md 10.7), driven by test_level.gd and split out of it for
## gdlint's 1000-line limit (not a scene; loaded by path). It checks, against values copied here from
## level_art (A2, A4, A5.1, A5.3, A5.5, A6.1, A6.2) and sound.md 9.2 - not read back from HouseLayout:
## (a) every placed prop's collider covers its A4 footprint and top (items 3 / 8: solid props shape the
## navigation), with yaws as listed plus at most the P1 jitter of 2-8 degrees;
## (b) the side each door leaf parks on (A2);
## (c) hiding spot body sizes (A5.1), note positions (A5.3);
## (d) hazard rectangles (A5.5, A1.4) - item 5's "boxes";
## (e) positions and yaws of every named point (A6.1, A6.2) - item 4;
## (f) emitter mode, interval and volume (sound.md 9.2) - item 13 and the section 7 override table.

const TOLERANCE: float = 0.021
const STUDY_FLOOR: float = 0.0
const CELLAR_FLOOR: float = -2.6
# A4: node name under Rooms/<room>/Props -> [x0, x1, z0, z1, top above the room floor, roll (degrees)].
# The rectangle is the un-yawed footprint; colliders stop 0.02 short of a drawer face (A4 rule).
const PROPS: Dictionary = {
	"WashingMachine": [-1.7, -1.0, 2.9, 3.5, 0.9, Vector3.ZERO],
	"WaterHeater": [-0.88, -0.32, 0.22, 0.78, 1.6, Vector3.ZERO],
	"UtilitySink": [-0.8, -0.2, 2.6, 3.2, 0.85, Vector3.ZERO],
	"MopBucket": [-2.925, -2.575, 0.275, 0.625, 0.4, Vector3.ZERO],
	"KitchenCounter": [0.2, 2.8, 0.0, 0.58, 0.9, Vector3.ZERO],
	"Stove": [2.8, 3.4, 0.0, 0.6, 0.9, Vector3.ZERO],
	"Fridge": [0.05, 0.75, 3.75, 4.45, 1.7, Vector3.ZERO],
	"KitchenTable": [1.8, 3.2, 2.0, 2.8, 0.75, Vector3.ZERO],
	"ChairA": [2.3, 2.7, 2.95, 3.35, 0.9, Vector3.ZERO],
	"ChairB": [2.85, 3.75, 3.25, 3.65, 0.4, Vector3(0, 0, 90)],
	"Hutch": [4.6, 5.0, 1.3, 2.2, 1.9, Vector3.ZERO],
	"Fireplace": [0.0, 0.45, 6.4, 8.0, 2.6, Vector3.ZERO],  # chimney breast to the ceiling
	"Sofa": [1.7, 3.7, 8.85, 9.65, 0.85, Vector3.ZERO],
	"SideTable": [3.85, 4.35, 9.17, 9.65, 0.55, Vector3.ZERO],
	"Armchair": [4.5, 5.3, 7.8, 8.6, 0.9, Vector3.ZERO],
	"CoffeeTable": [2.1, 3.3, 7.0, 7.6, 0.4, Vector3.ZERO],
	"TvCabinet": [4.0, 5.0, 4.7, 5.2, 1.0, Vector3.ZERO],
	"Bookcase": [0.05, 0.45, 4.8, 5.9, 1.9, Vector3.ZERO],
	"CoatStand": [6.32, 6.68, 4.82, 5.18, 1.7, Vector3.ZERO],
	"Bath": [13.7, 15.3, 6.95, 7.65, 0.55, Vector3.ZERO],
	"Toilet": [15.6, 16.1, 6.9, 7.6, 0.9, Vector3.ZERO],
	"Basin": [13.6, 14.05, 5.5, 6.1, 0.85, Vector3.ZERO],
	"BedChild": [18.95, 19.85, 1.8, 3.7, 0.5, Vector3.ZERO],
	"Dresser": [17.0, 17.9, 1.7, 2.13, 0.8, Vector3.ZERO],
	"ToyChest": [18.2, 19.0, 5.3, 5.7, 0.45, Vector3.ZERO],
	"RockingHorse": [16.7, 17.0, 2.1, 2.9, 0.8, Vector3.ZERO],
	"BedMaster": [13.15, 14.75, -1.8, 0.2, 0.55, Vector3.ZERO],
	"NightstandL": [12.6, 13.05, -1.8, -1.37, 0.55, Vector3.ZERO],
	"NightstandR": [14.85, 15.3, -1.8, -1.37, 0.55, Vector3.ZERO],
	"DressingTable": [11.7, 12.2, 0.4, 1.6, 0.75, Vector3.ZERO],
	"Stool": [12.325, 12.775, 0.8, 1.2, 0.4, Vector3.ZERO],
	"RockingChair": [12.0, 12.6, 1.75, 2.55, 1.0, Vector3.ZERO],
	"Desk": [10.9, 12.4, 8.02, 8.7, 0.76, Vector3.ZERO],
	"DeskChair": [9.98, 10.38, 7.45, 8.35, 0.4, Vector3(90, 0, 0)],
	"Bookshelves": [13.0, 13.4, 5.0, 8.0, 2.1, Vector3.ZERO],
	"FilingCabinet": [9.95, 10.4, 4.75, 5.4, 1.3, Vector3.ZERO],
	"ArmchairLeather": [11.9, 12.7, 5.1, 5.9, 0.95, Vector3.ZERO],
	"Furnace": [3.4, 4.6, 3.2, 4.6, 1.7, Vector3.ZERO],
	"CellarShelving": [4.6, 7.4, 3.1, 4.7, 1.9, Vector3.ZERO],
	"Workbench": [0.3, 0.9, 1.6, 3.2, 0.9, Vector3.ZERO],
	"BulbCrate": [2.3, 2.8, 5.8, 6.3, 0.4, Vector3.ZERO],
	"CoalBin": [9.0, 10.3, 5.3, 6.3, 1.0, Vector3.ZERO],
	"SupportPost": [8.625, 8.775, 3.825, 3.975, 2.2, Vector3.ZERO],
	"Crates": [5.0, 6.0, 1.3, 1.7, 0.6, Vector3.ZERO],
	"NewspaperBundles": [5.5, 6.3, 6.1, 6.3, 0.5, Vector3.ZERO],
	"PressureTank": [8.4, 9.2, 1.35, 2.15, 1.6, Vector3.ZERO],
}
const PROP_YAWS: Dictionary = {
	"Armchair": 62.0, "RockingHorse": 20.0, "RockingChair": 40.0, "ArmchairLeather": 200.0
}
# A2: the direction (x, z) a leaf points from its hinge when parked open.
const PARKS: Dictionary = {
	&"door_utility": Vector2(1, 0),
	&"door_kitchen_hall": Vector2(1, 0),
	&"door_bathroom": Vector2(0, 1),
	&"door_master_bedroom": Vector2(0, -1),
	&"door_child_bedroom": Vector2(1, 0),
	&"door_study": Vector2(1, 0),
	&"door_front": Vector2(0, -1),  # into the foyer, stops at 80 degrees
}
# A5.1 bodies: width x height x depth (beds: width x depth only, height 0 = not checked).
const HIDING_SIZES: Dictionary = {
	&"hide_utility_locker": Vector3(0.6, 1.9, 0.5),
	&"hide_hall_closet": Vector3(1.0, 2.05, 0.9),
	&"hide_foyer_closet": Vector3(0.9, 2.05, 0.65),
	&"hide_child_closet": Vector3(1.0, 2.05, 0.65),
	&"hide_master_wardrobe": Vector3(1.0, 2.05, 0.65),
	&"hide_child_bed": Vector3(1.9, 0.0, 0.9),
	&"hide_master_bed": Vector3(1.6, 0.0, 2.0),
}
# A5.3 (x, y, z).
const NOTES: Dictionary = {
	&"note_01": Vector3(-1.35, 0.91, 3.15),
	&"note_02": Vector3(2.5, 0.76, 2.4),
	&"note_03": Vector3(19.4, 1.35, 1.7),
	&"note_04": Vector3(11.65, 0.77, 8.3),
	&"note_05": Vector3(13.6, 0.60, -1.45),
}
# A5.5 / A1.4: [x0, x1, z0, z1] of each patch (union of its boxes).
const HAZARDS: Dictionary = {
	&"creaky_hall_1": [6.2, 6.8, 2.9, 3.9],
	&"creaky_hall_2": [9.2, 9.8, 3.5, 4.5],
	&"creaky_hall_3": [13.6, 14.2, 3.5, 4.5],
	&"creaky_hall_4": [15.3, 15.9, 2.9, 3.9],
	&"creaky_foyer_1": [7.3, 7.9, 4.7, 5.7],
	&"creaky_foyer_2": [8.9, 9.5, 6.9, 7.9],
	&"creaky_living_1": [1.6, 2.6, 4.7, 5.3],
	&"creaky_living_2": [5.3, 5.9, 5.55, 6.55],
	&"creaky_study_1": [11.35, 11.95, 7.0, 8.0],
	&"creaky_master_1": [14.8, 15.4, -1.2, -0.2],
	&"debris_hall": [11.6, 12.8, 2.9, 3.86],
	&"debris_foyer": [7.0, 8.2, 7.2, 8.2],
	&"debris_kitchen": [3.5, 5.0, 0.05, 1.05],
}
# A1.4 dark zone boxes: [x0, x1, y0, y1, z0, z1].
const DARK_BOXES: Array = [[5.87, 10.3, -2.6, 2.6, 0.0, 1.1], [0.3, 10.3, -2.6, -0.4, 1.3, 6.3]]
# A6.1 / A6.2: id -> [x, z, floor y, yaw (NAN = no facing given)].
const POINTS: Dictionary = {
	&"player_spawn": [-1.5, 0.8, 0.0, 180.0],
	&"nest_point": [1.3, 5.5, CELLAR_FLOOR, NAN],
	&"stair_top_point": [5.5, 0.55, -0.2, NAN],
	&"stair_foot_point": [9.75, 0.55, CELLAR_FLOOR, NAN],
	&"tool_wall_point": [1.4, 2.4, CELLAR_FLOOR, 90.0],
	&"nest_route_a": [2.6, 2.3, CELLAR_FLOOR, NAN],
	&"bank_point": [19.0, 4.8, 0.0, -90.0],
	&"nest_search_1": [1.5, 2.7, CELLAR_FLOOR, NAN],
	&"nest_search_2": [2.8, 4.6, CELLAR_FLOOR, NAN],
	&"nest_search_3": [1.3, 5.5, CELLAR_FLOOR, NAN],
	&"nest_search_4": [3.0, 5.4, CELLAR_FLOOR, NAN],
	&"patrol_utility_room_1": [-1.6, 1.9, 0.0, 135.0],
	&"patrol_kitchen_1": [1.2, 3.3, 0.0, -45.0],
	&"patrol_living_room_1": [3.0, 6.3, 0.0, 180.0],
	&"patrol_living_room_2": [1.4, 8.3, 0.0, -90.0],
	&"patrol_foyer_1": [7.95, 6.3, 0.0, 180.0],
	&"patrol_hallway_1": [7.95, 3.7, 0.0, -90.0],
	&"patrol_hallway_2": [11.4, 3.2, 0.0, 90.0],
	&"patrol_hallway_3": [14.9, 3.7, 0.0, -90.0],
	&"patrol_bathroom_1": [14.9, 5.9, 0.0, 180.0],
	&"patrol_child_bedroom_1": [18.0, 4.1, 0.0, -90.0],
	&"patrol_master_bedroom_1": [15.8, -0.7, 0.0, -90.0],
	&"patrol_study_1": [11.6, 6.3, 0.0, 180.0],
	&"retreat_point_1": [-2.5, 0.9, 0.0, 45.0],
	&"retreat_point_2": [12.3, -0.8, 0.0, 90.0],
	&"retreat_point_3": [1.3, 5.5, CELLAR_FLOOR, 135.0],
}
# sound.md 9.2: node -> [mode, interval min, interval max, volume_db].
const EMITTERS: Dictionary = {
	&"emit_utility_rain_window": ["loop", 0.0, 0.0, 0.0],
	&"emit_utility_heater": ["interval", 3.0, 9.0, 0.0],
	&"emit_kitchen_fridge": ["loop", 0.0, 0.0, 0.0],
	&"emit_kitchen_fridge_shudder": ["interval", 50.0, 110.0, 0.0],
	&"emit_kitchen_tap": ["interval", 2.5, 6.0, 0.0],
	&"emit_living_chimney": ["loop", 0.0, 0.0, 0.0],
	&"emit_foyer_door_wind": ["interval", 5.0, 12.0, 0.0],
	&"emit_foyer_porch_rain": ["loop", 0.0, 0.0, -6.0],
	&"emit_hallway_settle_a": ["interval", 14.0, 32.0, -4.0],
	&"emit_hallway_settle_b": ["interval", 14.0, 32.0, -4.0],
	&"emit_bathroom_tap": ["interval", 1.8, 4.0, 2.0],
	&"emit_bathroom_pipes": ["interval", 14.0, 40.0, 0.0],
	&"emit_master_shutter": ["interval", 2.0, 9.0, 0.0],
	&"emit_cellar_furnace": ["loop", 0.0, 0.0, 0.0],
	&"emit_cellar_furnace_tick": ["interval", 1.5, 5.0, 2.0],
	&"emit_cellar_drip": ["interval", 3.0, 7.0, 0.0],
}

var t: TestCase = null
var house: Node3D = null


func run_all(test: TestCase, house_node: Node3D) -> void:
	t = test
	house = house_node
	_test_props()
	_test_door_parks()
	_test_hiding_and_notes()
	_test_hazard_boxes()
	_test_point_places()
	_test_emitter_settings()


func _node(id: StringName) -> Node:
	var node: Node = Level.get_by_id(id)
	return node if node != null and is_instance_valid(node) else null


# ---- (a) props ---------------------------------------------------------------------------------


func _test_props() -> void:
	var seen: Dictionary = {}
	for room: Node in house.get_node("Rooms").get_children():
		var props: Node = room.get_node_or_null("Props")
		if props == null:
			continue
		var floor_y: float = CELLAR_FLOOR if room.name == &"cellar" else STUDY_FLOOR
		for child: Node in props.get_children():
			if not child.scene_file_path.begins_with("res://scenes/level/props/"):
				continue
			var key: String = child.name
			t.check(PROPS.has(key), "3a: prop %s/%s is an A4 placement" % [room.name, key])
			if not PROPS.has(key):
				continue
			seen[key] = true
			t.check(child is StaticBody3D, "3a: %s is a solid StaticBody3D" % key)
			if child is StaticBody3D:
				_check_prop(child as StaticBody3D, PROPS[key], floor_y)
	for key: String in PROPS:
		t.check(seen.has(key), "3a: prop %s is placed" % key)


func _check_prop(body: StaticBody3D, row: Array, floor_y: float) -> void:
	var key: String = body.name
	var roll: Vector3 = row[5]
	var yaw: float = PROP_YAWS.get(key, 0.0)
	# Measure in the un-yawed frame A4 gives (the roll of a chair on its side is kept).
	var frame: Transform3D = Transform3D(
		Basis.from_euler(roll * PI / 180.0), body.global_transform.origin
	)
	var box: AABB = _collider_aabb(body, frame)
	var got: Array[float] = [box.position.x, box.end.x, box.position.z, box.end.z]
	var ok: bool = box.size != Vector3.ZERO
	for i: int in 4:
		ok = ok and absf(got[i] - float(row[i])) <= TOLERANCE
	ok = ok and absf(box.end.y - floor_y - float(row[4])) <= TOLERANCE
	ok = ok and absf(box.position.y - floor_y) <= 0.01
	t.check(
		ok,
		(
			"3a: %s covers A4 x %.2f..%.2f z %.2f..%.2f top %.2f (got %s)"
			% [key, row[0], row[1], row[2], row[3], row[4], box]
		)
	)
	t.check(box.size.y >= 0.35 - 0.001, "3a: %s collider at least 0.35 m high" % key)
	var rotation: Vector3 = body.rotation_degrees
	var jitter: float = absf(wrapf(rotation.y - roll.y - yaw, -180.0, 180.0))
	var tilt_ok: bool = (
		absf(wrapf(rotation.x - roll.x, -180.0, 180.0)) < 0.01
		and absf(wrapf(rotation.z - roll.z, -180.0, 180.0)) < 0.01
	)
	t.check(
		tilt_ok and (jitter < 0.01 or (jitter >= 1.99 and jitter <= 8.01)),
		"3a: %s yaw %.1f (A4 %.1f + 0 or 2-8 jitter), roll %s" % [key, rotation.y, yaw, rotation]
	)


func _collider_aabb(body: StaticBody3D, frame: Transform3D) -> AABB:
	var result: AABB = AABB()
	var first: bool = true
	for node: Node in body.find_children("*", "CollisionShape3D", true, false):
		var shape: CollisionShape3D = node as CollisionShape3D
		var local: Transform3D = body.global_transform.affine_inverse() * shape.global_transform
		var box: AABB = AABB()
		if shape.shape is BoxShape3D:
			var size: Vector3 = (shape.shape as BoxShape3D).size
			box = AABB(-size * 0.5, size)
		elif shape.shape is CylinderShape3D:
			var cylinder: CylinderShape3D = shape.shape as CylinderShape3D
			var r: float = cylinder.radius
			box = AABB(
				Vector3(-r, -cylinder.height * 0.5, -r), Vector3(r * 2, cylinder.height, r * 2)
			)
		else:
			t.check(false, "3a: %s has a box or cylinder shape" % body.name)
			continue
		box = (frame * local) * box
		result = box if first else result.merge(box)
		first = false
	return result


# ---- (b) doors -----------------------------------------------------------------------------------


func _test_door_parks() -> void:
	for id: StringName in PARKS:
		var door: DoorBase = _node(id) as DoorBase
		if door == null:
			t.check(false, "3b: door %s exists" % id)
			continue
		var hinge_left: bool = door.get(&"hinge_side") == "left"
		var latch: Vector3 = Vector3(1.0 if hinge_left else -1.0, 0.0, 0.0)
		var open_yaw: float = door.call(&"_open_yaw")
		var local: Vector3 = Basis(Vector3.UP, deg_to_rad(open_yaw)) * latch
		var world: Vector3 = door.global_basis * local
		var direction: Vector2 = Vector2(world.x, world.z).normalized()
		var want: Vector2 = PARKS[id]
		t.check(
			direction.dot(want) > 0.9, "3b: %s parks pointing %s (got %s)" % [id, want, direction]
		)
		if door.get_state() == Ids.DOOR_OPEN and door.has_method(&"get_leaf_center"):
			var hinge: Vector3 = (
				door.global_transform * Vector3(-0.45 if hinge_left else 0.45, 0, 0)
			)
			var centre: Vector3 = door.call(&"get_leaf_center")
			var expected: Vector2 = Vector2(hinge.x, hinge.z) + want * 0.45
			t.check(
				Vector2(centre.x, centre.z).distance_to(expected) < 0.08,
				"3b: %s open leaf centre at %s (got %s)" % [id, expected, centre]
			)


# ---- (c) hiding sizes and notes ------------------------------------------------------------------


func _test_hiding_and_notes() -> void:
	for id: StringName in HIDING_SIZES:
		var spot: Node = _node(id)
		if spot == null:
			t.check(false, "3c: %s exists" % id)
			continue
		var size: Vector3 = spot.get(&"size")
		var want: Vector3 = HIDING_SIZES[id]
		var ok: bool = absf(size.x - want.x) < 0.01 and absf(size.z - want.z) < 0.01
		if want.y > 0.0:
			ok = ok and absf(size.y - want.y) < 0.01
		t.check(ok, "3c: %s body size %s (got %s)" % [id, want, size])
	for id: StringName in NOTES:
		var note: Node3D = _node(id) as Node3D
		t.check(
			note != null and note.global_position.distance_to(NOTES[id]) < 0.02,
			"3c: %s at %s (got %s)" % [id, NOTES[id], note.global_position if note else null]
		)


# ---- (d) hazards ---------------------------------------------------------------------------------


func _box_union(area: Node) -> AABB:
	var result: AABB = AABB()
	var first: bool = true
	for child: Node in area.get_children():
		var shape: CollisionShape3D = child as CollisionShape3D
		if shape == null or not shape.shape is BoxShape3D:
			continue
		var size: Vector3 = (shape.shape as BoxShape3D).size
		var box: AABB = shape.global_transform * AABB(-size * 0.5, size)
		result = box if first else result.merge(box)
		first = false
	return result


func _test_hazard_boxes() -> void:
	for id: StringName in HAZARDS:
		var zone: Node = _node(id)
		if zone == null:
			t.check(false, "5d: %s exists" % id)
			continue
		var box: AABB = _box_union(zone)
		var row: Array = HAZARDS[id]
		var got: Array[float] = [box.position.x, box.end.x, box.position.z, box.end.z]
		var ok: bool = true
		for i: int in 4:
			ok = ok and absf(got[i] - float(row[i])) <= 0.011
		t.check(ok, "5d: %s rectangle %s (got %s)" % [id, row, box])
	for n: int in [3, 6, 10]:
		var tread: Node = _node(StringName("creaky_tread_%d" % n))
		if tread == null:
			t.check(false, "5d: creaky_tread_%d exists" % n)
			continue
		var box: AABB = _box_union(tread)
		var x0: float = 5.2 + (n - 1) / 3.0
		t.check(
			absf(box.position.x - x0) < 0.011 and absf(box.end.x - (x0 + 1.0 / 3.0)) < 0.011,
			"5d: creaky_tread_%d spans x %.2f..%.2f (got %s)" % [n, x0, x0 + 1.0 / 3.0, box]
		)
		t.check(
			box.position.z <= 0.011 and box.end.z >= 1.089,
			"5d: creaky_tread_%d is full width (got %s)" % [n, box]
		)
	var dark: Node = _node(&"dark_zone")
	if dark == null:
		return
	for row: Array in DARK_BOXES:
		var want: AABB = AABB(
			Vector3(row[0], row[2], row[4]),
			Vector3(row[1] - row[0], row[3] - row[2], row[5] - row[4])
		)
		var found: bool = false
		for child: Node in dark.get_children():
			var shape: CollisionShape3D = child as CollisionShape3D
			if shape != null and shape.shape is BoxShape3D:
				var size: Vector3 = (shape.shape as BoxShape3D).size
				var box: AABB = shape.global_transform * AABB(-size * 0.5, size)
				found = (
					found
					or (
						box.position.distance_to(want.position) < 0.011
						and box.size.distance_to(want.size) < 0.011
					)
				)
		t.check(found, "5d: dark_zone has box %s" % want)


# ---- (e) points ----------------------------------------------------------------------------------


func _test_point_places() -> void:
	for id: StringName in POINTS:
		var point: Node3D = Level.get_point(id)
		if point == null:
			t.check(false, "4e: point %s registered" % id)
			continue
		var row: Array = POINTS[id]
		var at: Vector3 = point.global_position
		t.check(
			(
				Vector2(at.x, at.z).distance_to(Vector2(row[0], row[1])) < 0.02
				and absf(at.y - float(row[2])) < 0.05
			),
			"4e: %s at (%.2f, %.2f) y %.2f (got %s)" % [id, row[0], row[1], row[2], at]
		)
		if is_nan(float(row[3])):
			continue
		var yaw: float = deg_to_rad(float(row[3]))
		var want: Vector3 = Vector3(-sin(yaw), 0.0, -cos(yaw))
		var facing: Vector3 = -point.global_basis.z
		t.check(
			facing.dot(want) > 0.99, "4e: %s faces yaw %.0f (local -Z %s)" % [id, row[3], facing]
		)


# ---- (f) emitters --------------------------------------------------------------------------------


func _test_emitter_settings() -> void:
	for node: Node in house.find_children("emit_*", "SfxEmitter3D", true, false):
		var emitter: SfxEmitter3D = node as SfxEmitter3D
		var id: StringName = emitter.name
		t.check(EMITTERS.has(id), "13f: %s is a sound.md 9.2 emitter" % id)
		if not EMITTERS.has(id):
			continue
		var row: Array = EMITTERS[id]
		t.check_eq(emitter.mode, row[0], "13f: %s mode" % id)
		if row[0] == "interval":
			t.check_near(emitter.interval_min_s, row[1], 0.001, "13f: %s interval min" % id)
			t.check_near(emitter.interval_max_s, row[2], 0.001, "13f: %s interval max" % id)
		t.check_near(emitter.volume_db, row[3], 0.001, "13f: %s volume_db" % id)
		t.check_near(emitter.stop_fade_s, 0.3, 0.001, "13f: %s stop_fade_s" % id)
		t.check_near(emitter.resume_fade_s, 4.0, 0.001, "13f: %s resume_fade_s" % id)
		var ends: StringName = &"front_door_opened" if id == &"emit_foyer_door_wind" else &""
		t.check_eq(emitter.end_on_cue, ends, "13f: %s end_on_cue" % id)
