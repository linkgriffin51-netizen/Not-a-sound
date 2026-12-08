class_name HouseLayoutItems
extends RefCounted
## The house as data, second half (tech.md 7): doors, openings, interactables with their per-instance
## overrides, lights, hazards, emitters and points. Transcribed from level_art A2, A3, A4, A5, A6, C1 and
## sound.md 4.1, 9.2. Positions are Vector3(x, y, z) in Godot order; yaw as in HouseLayout.
## Door yaw rule: the door scene's +Z side is room_a (DoorBase), so a door between a west room_a and an
## east room_b has yaw -90; "left" hinge = the jamb at local x -0.45.

# ---- level_art A2 (doors; brief 3.2 start states) and sound.md 4.1 (creak pitches).
# Every door: scene, position (doorway centre on the floor), yaw, overrides. The hinge sides put the
# pivot on the A2 hinge jamb and swing_side is the room the leaf parks in.
const DOORS: Array = [
	[
		&"door_utility",
		"interactables/door.tscn",
		Vector3(-0.1, 0.0, 1.75),
		-90.0,
		{
			"room_a": &"utility_room",
			"room_b": &"kitchen",
			"initial_state": "closed",
			"hinge_side": "right",  # south jamb (z 2.2)
			"swing_side": "room_b",  # into the kitchen
			"creak_pitch": 1.00,
		},
	],
	[
		&"door_kitchen_hall",
		"interactables/door.tscn",
		Vector3(5.1, 0.0, 3.7),
		-90.0,
		{
			"room_a": &"kitchen",
			"room_b": &"hallway",
			"initial_state": "closed",
			"hinge_side": "left",  # north jamb (z 3.25)
			"swing_side": "room_b",  # into the hallway
			"creak_pitch": 0.92,
		},
	],
	[
		&"door_cellar",
		"interactables/cellar_door.tscn",
		Vector3(5.1, 0.0, 0.55),
		-90.0,
		{
			"room_a": &"kitchen",
			"room_b": &"cellar_stairs",
			"initial_state": "locked",
			"hinge_side": "left",  # north jamb (z 0.1)
			"dip_light_id": &"light_kitchen",
		},
	],
	[
		&"door_bathroom",
		"interactables/door.tscn",
		Vector3(14.75, 0.0, 4.6),
		180.0,
		{
			"room_a": &"hallway",
			"room_b": &"bathroom",
			"initial_state": "open",
			"hinge_side": "left",  # east jamb (x 15.2)
			"swing_side": "room_b",
			"creak_pitch": 1.12,
		},
	],
	[
		&"door_master_bedroom",
		"interactables/door.tscn",
		Vector3(13.75, 0.0, 2.8),
		0.0,
		{
			"room_a": &"hallway",
			"room_b": &"master_bedroom",
			"initial_state": "open",
			"hinge_side": "left",  # west jamb (x 13.3)
			"swing_side": "room_b",
			"creak_pitch": 0.88,
		},
	],
	[
		&"door_child_bedroom",
		"interactables/door.tscn",
		Vector3(16.3, 0.0, 3.7),
		-90.0,
		{
			"room_a": &"hallway",
			"room_b": &"child_bedroom",
			"initial_state": "closed",
			"hinge_side": "left",  # north jamb (z 3.25)
			"swing_side": "room_b",
			"creak_pitch": 1.06,
			"strip_light_id": &"light_hallway",
			"strip_side": "room_b",  # on the bedroom carpet
		},
	],
	[
		&"door_study",
		"interactables/door.tscn",
		Vector3(9.8, 0.0, 6.35),
		-90.0,
		{
			"room_a": &"foyer",
			"room_b": &"study",
			"initial_state": "locked",
			"required_key": &"key_study",
			"hinge_side": "right",  # south jamb (z 6.8)
			"swing_side": "room_b",
			"creak_pitch": 0.96,
			"leaf_material": &"door_panel_study",
		},
	],
	[
		&"door_front",
		"interactables/front_door.tscn",
		Vector3(7.95, 0.0, 8.3),
		180.0,
		{
			"room_a": &"foyer",
			"room_b": &"",
			"initial_state": "locked",
			"hinge_side": "right",  # west jamb (x 7.5)
			"swing_side": "room_a",
			"open_angle": 80.0,
			"exit_trigger_offset": Vector3(0.0, 1.0, -0.05),  # A3: x 7.5..8.4, z 8.25..8.45, y 0..2
			"exit_trigger_size": Vector3(0.9, 2.0, 0.2),
			# boards 1, 2, 3 at rest against the foyer's west wall: (6.30, 7.84 / 7.98 / 8.12), A2
			"board_rest_points":
			[Vector3(1.65, 0.64, 0.46), Vector3(1.65, 0.64, 0.32), Vector3(1.65, 0.64, 0.18)],
		},
	],
]

# ---- level_art A2: cased openings (RoomOpening). [name, room_a, room_b, centre]
const OPENINGS: Array = [
	["kitchen_living_room", &"kitchen", &"living_room", Vector3(2.5, 0.0, 4.6)],
	["living_room_foyer", &"living_room", &"foyer", Vector3(6.1, 0.0, 6.45)],
	["foyer_hallway", &"foyer", &"hallway", Vector3(7.95, 0.0, 4.6)],
	["cellar_stairs_cellar", &"cellar_stairs", &"cellar", Vector3(9.75, -2.6, 1.2)],
]

# ---- level_art A4, A5.1-A5.4: interactables, in each room's Interactables node. instance_id = the
# node name. Origins: inspect props on the room face of the wall (A3); drawers and the cabinet at the
# centre of the front, which lies against the face of its furniture (the prop collider stops 0.02 short);
# pickups and notes at level_art's absolute position.

# A3 inspect props. [room, scene, id, position, yaw, thought_id, inspect_loudness]
const INSPECTS: Array = [
	[
		&"utility_room",
		"inspect_window",
		"window_utility",
		Vector3(-1.75, 1.5, 0.0),
		180.0,
		&"think_window",
		0.20
	],
	[
		&"utility_room",
		"inspect_back_door",
		"back_door_utility",
		Vector3(-3.2, 0.0, 1.75),
		-90.0,
		&"think_back_door",
		0.30
	],
]

# A4 drawers and the cabinet. [room, scene, id, front centre, yaw, front_size]
const STORAGES: Array = [
	[
		&"kitchen",
		"drawer",
		"drawer_kitchen_1",
		Vector3(0.5, 0.725, 0.59),
		180.0,
		Vector3(0.5, 0.15, 0.02)
	],
	[
		&"kitchen",
		"drawer",
		"drawer_kitchen_2",
		Vector3(1.1, 0.725, 0.59),
		180.0,
		Vector3(0.5, 0.15, 0.02)
	],
	[
		&"kitchen",
		"drawer",
		"drawer_kitchen_3",
		Vector3(2.5, 0.725, 0.59),
		180.0,
		Vector3(0.5, 0.15, 0.02)
	],
	[
		&"living_room",
		"drawer",
		"drawer_living_room",
		Vector3(4.1, 0.42, 9.16),
		0.0,
		Vector3(0.4, 0.12, 0.02)
	],
	[
		&"bathroom",
		"cabinet",
		"cabinet_bathroom",
		Vector3(13.74, 1.575, 5.8),
		-90.0,
		Vector3(0.6, 0.55, 0.02)
	],
	[
		&"child_bedroom",
		"drawer",
		"drawer_child_dresser",
		Vector3(17.45, 0.65, 2.14),
		180.0,
		Vector3(0.8, 0.18, 0.02)
	],
	[
		&"master_bedroom",
		"drawer",
		"drawer_master_nightstand_l",
		Vector3(12.825, 0.42, -1.36),
		180.0,
		Vector3(0.38, 0.12, 0.02)
	],
	[
		&"master_bedroom",
		"drawer",
		"drawer_master_nightstand_r",
		Vector3(15.075, 0.42, -1.36),
		180.0,
		Vector3(0.38, 0.12, 0.02)
	],
	[
		&"study",
		"drawer",
		"drawer_study_desk_l",
		Vector3(12.125, 0.60, 8.01),
		0.0,
		Vector3(0.45, 0.16, 0.02)
	],
	[
		&"study",
		"drawer",
		"drawer_study_desk_r",
		Vector3(11.175, 0.60, 8.01),
		0.0,
		Vector3(0.45, 0.16, 0.02)
	],
]
const CABINET_HINGE: String = "right"  # cabinet_bathroom: hinged on its south edge (yaw -90: local +x = south)

# A5.2 pickups. [room, scene, id, position, yaw, item_id, amount, container_id]
const PICKUPS: Array = [
	[
		&"kitchen",
		"pickup_battery",
		"battery_01",
		Vector3(1.10, 0.68, 0.35),
		0.0,
		&"battery",
		1,
		&"drawer_kitchen_2"
	],
	[
		&"bathroom",
		"pickup_battery",
		"battery_02",
		Vector3(13.68, 1.36, 5.8),
		0.0,
		&"battery",
		1,
		&"cabinet_bathroom"
	],
	[
		&"living_room",
		"pickup_battery",
		"battery_03",
		Vector3(4.10, 0.38, 9.30),
		0.0,
		&"battery",
		1,
		&"drawer_living_room"
	],
	[
		&"master_bedroom",
		"pickup_battery",
		"battery_04",
		Vector3(12.82, 0.38, -1.55),
		0.0,
		&"battery",
		1,
		&"drawer_master_nightstand_l"
	],
	[
		&"master_bedroom",
		"pickup_ammo",
		"ammo_01",
		Vector3(15.07, 0.38, -1.55),
		0.0,
		&"ammo",
		2,
		&"drawer_master_nightstand_r"
	],
	[&"cellar", "pickup_ammo", "ammo_02", Vector3(0.6, -1.69, 2.95), 0.0, &"ammo", 2, &""],
	[
		&"study",
		"pickup_pistol",
		"pistol",
		Vector3(11.17, 0.56, 8.25),
		0.0,
		&"pistol",
		1,
		&"drawer_study_desk_r"
	],
	[
		&"study",
		"pickup_key",
		"key_front_door",
		Vector3(12.12, 0.56, 8.25),
		0.0,
		&"key_front_door",
		1,
		&"drawer_study_desk_l"
	],
	[
		&"child_bedroom",
		"pickup_key",
		"key_study",
		Vector3(19.3, 0.02, 4.7),
		0.0,
		&"key_study",
		1,
		&"piggy_bank"
	],
	# the crowbar hangs along the tool wall (its bar lies along local x; yaw -90 turns it along z)
	[&"cellar", "pickup_crowbar", "crowbar", Vector3(0.36, -1.25, 2.4), -90.0, &"crowbar", 1, &""],
]

# A5.3 notes (note_03 stands on the wall facing south) and the A4 piggy bank (facing west).
# [room, scene, id, position, yaw]
const OBJECTS: Array = [
	[&"utility_room", "note", "note_01", Vector3(-1.35, 0.91, 3.15), 0.0],
	[&"kitchen", "note", "note_02", Vector3(2.5, 0.76, 2.4), 0.0],
	[&"child_bedroom", "note", "note_03", Vector3(19.4, 1.35, 1.7), 180.0],
	[&"study", "note", "note_04", Vector3(11.65, 0.77, 8.3), 0.0],
	[&"master_bedroom", "note", "note_05", Vector3(13.6, 0.60, -1.45), 0.0],
	[&"child_bedroom", "piggy_bank", "piggy_bank", Vector3(19.75, 1.27, 4.8), 90.0],
]

# A5.4 light switches (on the wall face, yaw = the way the plate faces) and their bulbs (the bulb node is
# <id>_bulb next to the switch). [room, id, switch position, switch yaw, start, fixture position,
# range, energy, colour, fixture look, flutter]
const LIGHTS: Array = [
	[
		&"kitchen",
		"light_kitchen",
		Vector3(0.0, 1.3, 1.05),
		-90.0,
		"on",
		Vector3(2.5, 2.4, 2.3),
		6.0,
		1.4,
		Color("ffc98a"),
		"cone_shade",
		false
	],
	[
		&"hallway",
		"light_hallway",
		Vector3(5.65, 1.3, 4.5),
		0.0,
		"on",
		Vector3(10.0, 2.5, 3.7),
		7.5,
		1.4,
		Color("ffc98a"),
		"glass_dome",
		false
	],
	[
		&"living_room",
		"light_living_room",
		Vector3(6.0, 1.3, 7.6),
		90.0,
		"off",
		Vector3(3.0, 2.35, 7.2),
		6.5,
		1.4,
		Color("ffc98a"),
		"three_arm",
		false
	],
	[
		&"bathroom",
		"light_bathroom",
		Vector3(14.1, 1.3, 4.7),
		180.0,
		"off",
		Vector3(14.9, 2.5, 6.2),
		4.5,
		1.2,
		Color("cfe4d8"),
		"bare_tube",
		true
	],
	[
		&"child_bedroom",
		"light_child_bedroom",
		Vector3(16.4, 1.3, 4.35),
		-90.0,
		"off",
		Vector3(18.15, 2.4, 3.7),
		5.0,
		1.3,
		Color("ffc98a"),
		"paper_globe",
		false
	],
	[
		&"master_bedroom",
		"light_master_bedroom",
		Vector3(14.4, 1.3, 2.7),
		0.0,
		"off",
		Vector3(13.95, 2.35, 0.9),
		5.5,
		1.3,
		Color("ffc98a"),
		"fringed_shade",
		false
	],
	[
		&"study",
		"light_study",
		Vector3(9.9, 1.3, 5.7),
		-90.0,
		"off",
		Vector3(11.65, 2.3, 6.7),
		5.0,
		1.2,
		Color("e8d9a0"),
		"green_pendant",
		false
	],
]

# A5.1 hiding spots (placement table). Origin = floor centre of the front face; the body is behind it
# (+Z). [room, scene, id, origin, yaw, kind, size (width, height, depth), camera depth behind the front,
# stand point in front, shell_visible]. Eye heights from brief 7: 1.55 standing, 0.25 under a bed.
const HIDING: Array = [
	[
		&"utility_room",
		"hiding_locker",
		"hide_utility_locker",
		Vector3(-2.7, 0.0, 3.15),
		-90.0,
		"locker",
		Vector3(0.6, 1.9, 0.5),
		0.25,
		0.5,
		true
	],
	[
		&"hallway",
		"hiding_closet",
		"hide_hall_closet",
		Vector3(10.7, 0.0, 2.9),
		180.0,
		"closet",
		Vector3(1.0, 2.05, 0.9),
		0.45,
		0.5,
		true
	],
	[
		&"foyer",
		"hiding_closet",
		"hide_foyer_closet",
		Vector3(9.25, 0.0, 5.35),
		180.0,
		"closet",
		Vector3(0.9, 2.05, 0.65),
		0.35,
		0.5,
		true
	],
	[
		&"child_bedroom",
		"hiding_under_bed",
		"hide_child_bed",
		Vector3(18.95, 0.0, 2.8),
		90.0,
		"under_bed",
		Vector3(1.9, 0.32, 0.9),
		0.20,
		0.45,
		false
	],
	[
		&"child_bedroom",
		"hiding_closet",
		"hide_child_closet",
		Vector3(17.05, 0.0, 5.05),
		0.0,
		"closet",
		Vector3(1.0, 2.05, 0.65),
		0.35,
		0.5,
		true
	],
	[
		&"master_bedroom",
		"hiding_under_bed",
		"hide_master_bed",
		Vector3(13.95, 0.0, 0.2),
		180.0,
		"under_bed",
		Vector3(1.6, 0.32, 2.0),
		0.30,
		0.45,
		false
	],
	[
		&"master_bedroom",
		"hiding_closet",
		"hide_master_wardrobe",
		Vector3(15.55, 0.0, 1.2),
		90.0,
		"closet",
		Vector3(1.0, 2.05, 0.65),
		0.35,
		0.5,
		true
	],
]
const EYE_HEIGHT: Dictionary = {"closet": 1.55, "locker": 1.55, "under_bed": 0.25}

# ---- level_art A5.5 / A1.4: hazards. [id, type, room, boxes [x0, x1, y0, y1, z0, z1], active, cue,
# visual material (a flush floor patch, top `visual_top` above the floor; "" = no visual)]
const HAZARDS: Array = [
	[
		"creaky_hall_1",
		"creaky_board",
		&"hallway",
		[[6.2, 6.8, -0.05, 0.5, 2.9, 3.9]],
		true,
		&"",
		&"floor_wood_creaky"
	],
	[
		"creaky_hall_2",
		"creaky_board",
		&"hallway",
		[[9.2, 9.8, -0.05, 0.5, 3.5, 4.5]],
		true,
		&"",
		&"floor_wood_creaky"
	],
	[
		"creaky_hall_3",
		"creaky_board",
		&"hallway",
		[[13.6, 14.2, -0.05, 0.5, 3.5, 4.5]],
		true,
		&"",
		&"floor_wood_creaky"
	],
	[
		"creaky_hall_4",
		"creaky_board",
		&"hallway",
		[[15.3, 15.9, -0.05, 0.5, 2.9, 3.9]],
		true,
		&"",
		&"floor_wood_creaky"
	],
	[
		"creaky_foyer_1",
		"creaky_board",
		&"foyer",
		[[7.3, 7.9, -0.05, 0.5, 4.7, 5.7]],
		true,
		&"",
		&"floor_wood_creaky"
	],
	[
		"creaky_foyer_2",
		"creaky_board",
		&"foyer",
		[[8.9, 9.5, -0.05, 0.5, 6.9, 7.9]],
		true,
		&"",
		&"floor_wood_creaky"
	],
	[
		"creaky_living_1",
		"creaky_board",
		&"living_room",
		[[1.6, 2.6, -0.05, 0.5, 4.7, 5.3]],
		true,
		&"",
		&"floor_wood_creaky"
	],
	[
		"creaky_living_2",
		"creaky_board",
		&"living_room",
		[[5.3, 5.9, -0.05, 0.5, 5.55, 6.55]],
		true,
		&"",
		&"floor_wood_creaky"
	],
	[
		"creaky_study_1",
		"creaky_board",
		&"study",
		[[11.35, 11.95, -0.05, 0.5, 7.0, 8.0]],
		true,
		&"",
		&"floor_wood_creaky"
	],
	[
		"creaky_master_1",
		"creaky_board",
		&"master_bedroom",
		[[14.8, 15.4, -0.05, 0.5, -1.2, -0.2]],
		true,
		&"",
		&"floor_wood_creaky"
	],
	# treads 3, 6, 10: the box holds the ramp and the tread top (A1.4)
	[
		"creaky_tread_3",
		"creaky_tread",
		&"cellar_stairs",
		[[5.8667, 6.2, -0.9, -0.1, 0.0, 1.1]],
		true,
		&"",
		&""
	],
	[
		"creaky_tread_6",
		"creaky_tread",
		&"cellar_stairs",
		[[6.8667, 7.2, -1.5, -0.7, 0.0, 1.1]],
		true,
		&"",
		&""
	],
	[
		"creaky_tread_10",
		"creaky_tread",
		&"cellar_stairs",
		[[8.2, 8.5333, -2.3, -1.5, 0.0, 1.1]],
		true,
		&"",
		&""
	],
	[
		"debris_hall",
		"debris_patch",
		&"hallway",
		[[11.6, 12.8, -0.05, 0.5, 2.9, 3.86]],
		true,
		&"",
		&"debris_glass"
	],
	[
		"debris_foyer",
		"debris_patch",
		&"foyer",
		[[7.0, 8.2, -0.05, 0.5, 7.2, 8.2]],
		true,
		&"",
		&"debris_plaster"
	],
	[
		"debris_kitchen",
		"debris_patch",
		&"kitchen",
		[[3.5, 5.0, -0.05, 0.5, 0.05, 1.05]],
		false,
		&"s2_burst",
		&"debris_splinters"
	],
	[
		"dark_zone",
		"dark_zone",
		&"cellar_stairs",
		[[5.87, 10.3, -2.6, 2.6, 0.0, 1.1], [0.3, 10.3, -2.6, -0.4, 1.3, 6.3]],
		true,
		&"",
		&""
	],
]
const CREAKY_VISUAL_TOP: float = 0.01  # creaky planks raised 1 cm (A4)
const DEBRIS_VISUAL_TOP: float = 0.02  # debris quads flush (top at most 0.03, tech.md 7)

# ---- sound.md 9.2 (settings) and level_art C1 (positions): the 16 emitters.
# [name, room, position, group, mode, interval min, interval max, volume_db]
const EMITTERS: Array = [
	[
		"emit_utility_rain_window",
		&"utility_room",
		Vector3(-1.75, 1.4, 0.05),
		&"amb_rain_window",
		"loop",
		2.0,
		5.0,
		0.0
	],
	[
		"emit_utility_heater",
		&"utility_room",
		Vector3(-0.6, 1.0, 0.5),
		&"metal_tick",
		"interval",
		3.0,
		9.0,
		0.0
	],
	[
		"emit_kitchen_fridge",
		&"kitchen",
		Vector3(0.4, 1.0, 4.1),
		&"amb_fridge_hum",
		"loop",
		2.0,
		5.0,
		0.0
	],
	[
		"emit_kitchen_fridge_shudder",
		&"kitchen",
		Vector3(0.4, 1.0, 4.1),
		&"fridge_shudder",
		"interval",
		50.0,
		110.0,
		0.0
	],
	[
		"emit_kitchen_tap",
		&"kitchen",
		Vector3(1.8, 1.0, 0.3),
		&"tap_drip",
		"interval",
		2.5,
		6.0,
		0.0
	],
	[
		"emit_living_chimney",
		&"living_room",
		Vector3(0.5, 0.8, 7.2),
		&"amb_wind_chimney",
		"loop",
		2.0,
		5.0,
		0.0
	],
	[
		"emit_foyer_door_wind",
		&"foyer",
		Vector3(7.95, 1.2, 8.1),
		&"wind_boards",
		"interval",
		5.0,
		12.0,
		0.0
	],
	[
		"emit_foyer_porch_rain",
		&"foyer",
		Vector3(7.95, 2.4, 8.0),
		&"amb_rain_window",
		"loop",
		2.0,
		5.0,
		-6.0
	],
	[
		"emit_hallway_settle_a",
		&"hallway",
		Vector3(8.85, 2.5, 3.7),
		&"house_settle",
		"interval",
		14.0,
		32.0,
		-4.0
	],
	[
		"emit_hallway_settle_b",
		&"hallway",
		Vector3(12.55, 2.5, 3.7),
		&"house_settle",
		"interval",
		14.0,
		32.0,
		-4.0
	],
	[
		"emit_bathroom_tap",
		&"bathroom",
		Vector3(13.8, 0.95, 5.8),
		&"tap_drip",
		"interval",
		1.8,
		4.0,
		2.0
	],
	[
		"emit_bathroom_pipes",
		&"bathroom",
		Vector3(13.8, 1.5, 5.8),
		&"pipes_knock",
		"interval",
		14.0,
		40.0,
		0.0
	],
	[
		"emit_master_shutter",
		&"master_bedroom",
		Vector3(16.0, 1.5, -0.7),
		&"shutter_knock",
		"interval",
		2.0,
		9.0,
		0.0
	],
	[
		"emit_cellar_furnace",
		&"cellar",
		Vector3(3.35, -2.0, 3.9),
		&"amb_furnace_hiss",
		"loop",
		2.0,
		5.0,
		0.0
	],
	[
		"emit_cellar_furnace_tick",
		&"cellar",
		Vector3(4.0, -1.6, 3.9),
		&"metal_tick",
		"interval",
		1.5,
		5.0,
		2.0
	],
	[
		"emit_cellar_drip",
		&"cellar",
		Vector3(8.1, -2.55, 1.4),
		&"cellar_drip",
		"interval",
		3.0,
		7.0,
		0.0
	],
]
const EMITTER_STOP_CUE: StringName = &"s2_started"
const EMITTER_RESUME_CUE: StringName = &"s2_emerged"
const EMITTER_STOP_FADE_S: float = 0.3
const EMITTER_RESUME_FADE_S: float = 4.0
const EMITTER_END_CUES: Dictionary = {"emit_foyer_door_wind": &"front_door_opened"}

# ---- level_art A6.2: patrol points (in their room's Points node). [id, room, position, yaw]
const PATROL_POINTS: Array = [
	["patrol_utility_room_1", &"utility_room", Vector3(-1.6, 0.0, 1.9), 135.0],
	["patrol_kitchen_1", &"kitchen", Vector3(1.2, 0.0, 3.3), -45.0],
	["patrol_living_room_1", &"living_room", Vector3(3.0, 0.0, 6.3), 180.0],
	["patrol_living_room_2", &"living_room", Vector3(1.4, 0.0, 8.3), -90.0],
	["patrol_foyer_1", &"foyer", Vector3(7.95, 0.0, 6.3), 180.0],
	["patrol_hallway_1", &"hallway", Vector3(7.95, 0.0, 3.7), -90.0],
	["patrol_hallway_2", &"hallway", Vector3(11.4, 0.0, 3.2), 90.0],
	["patrol_hallway_3", &"hallway", Vector3(14.9, 0.0, 3.7), -90.0],
	["patrol_bathroom_1", &"bathroom", Vector3(14.9, 0.0, 5.9), 180.0],
	["patrol_child_bedroom_1", &"child_bedroom", Vector3(18.0, 0.0, 4.1), -90.0],
	["patrol_master_bedroom_1", &"master_bedroom", Vector3(15.8, 0.0, -0.7), -90.0],
	["patrol_study_1", &"study", Vector3(11.6, 0.0, 6.3), 180.0],
]

# ---- level_art A6.1, A6.2: the named points under House/Points. [id, position, yaw]
const POINTS: Array = [
	["player_spawn", Vector3(-1.5, 0.0, 0.8), 180.0],
	["nest_point", Vector3(1.3, -2.6, 5.5), 0.0],
	["retreat_point_1", Vector3(-2.5, 0.0, 0.9), 45.0],
	["retreat_point_2", Vector3(12.3, 0.0, -0.8), 90.0],
	["retreat_point_3", Vector3(1.3, -2.6, 5.5), 135.0],
	["stair_top_point", Vector3(5.5, -0.2, 0.55), 90.0],
	["stair_foot_point", Vector3(9.75, -2.6, 0.55), 0.0],
	["bank_point", Vector3(19.0, 0.0, 4.8), -90.0],
	["tool_wall_point", Vector3(1.4, -2.6, 2.4), 90.0],
	["nest_route_a", Vector3(2.6, -2.6, 2.3), 0.0],
	["nest_search_1", Vector3(1.5, -2.6, 2.7), 0.0],
	["nest_search_2", Vector3(2.8, -2.6, 4.6), 0.0],
	["nest_search_3", Vector3(1.3, -2.6, 5.5), 0.0],
	["nest_search_4", Vector3(3.0, -2.6, 5.4), 0.0],
]

# ---- level_art A6.2: the menace-3 horseshoe, in order.
const HORSESHOE: Array[StringName] = [
	&"patrol_hallway_2", &"patrol_kitchen_1", &"patrol_living_room_2"
]

# ---- level_art A6.1: the stalker spawns dormant in the nest, head to the west.
const STALKER_SPAWN: Vector3 = Vector3(1.3, -2.6, 5.5)
const STALKER_YAW: float = 90.0
const PLAYER_SCENE: String = "player/player.tscn"
const STALKER_SCENE: String = "stalker/stalker.tscn"
const CEILING_DUST_SCENE: String = "fx/ceiling_dust.tscn"
const RAIN_SCENE: String = "fx/rain.tscn"
const CEILING_DUST_COUNT: int = 3
