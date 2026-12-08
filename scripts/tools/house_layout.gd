class_name HouseLayout
extends RefCounted
## The house as data (tech.md 7): constants only, transcribed from level_art.md Part A and C and from
## the room audio tables of sound.md (2.2, 9.1, 9.2). Plan coordinates are world coordinates: level_art's
## (x, z) is Godot's x / z, y is up (level_art A0). Positions below are written Vector3(x, y, z), i.e. in
## Godot order: where level_art writes (x, z, y) the middle and last numbers swap here.
## Yaw = rotation_degrees.y: 0 = the front (-Z) points north, +90 west, 180 south, -90 east (A0).
## The interactables, hazards, emitters and points are in HouseLayoutItems (house_layout_items.gd).

const SCENE_DIR: String = "res://scenes/"
const MATERIAL_DIR: String = "res://assets/materials/"
const PROP_DIR: String = "res://scenes/level/props/"
const WALL_THICKNESS: float = 0.2
const DOOR_HEAD_Y: float = 2.05  # level_art A0: door clear opening 0.9 x 2.05
const ARCH_HEAD_Y: float = 2.2  # level_art A0: cased openings are 2.2 high
const FLOOR_THICKNESS: float = 0.2
const CEILING_THICKNESS: float = 0.05

# ---- level_art A1.1 (rooms), B1.3 (finishes per room), sound.md 2.2 (reverb), 9.1 (beds) --------------
# rect = the clear inside, Rect2(x0, z0, width, depth). floor / ceiling = y. wall_low / split = a second
# finish below that height (bathroom, study, cellar_stairs). The kitchen's P1 tile band is not built.
const ROOMS: Dictionary = {
	&"utility_room":
	{
		"rect": Rect2(-3.2, 0.0, 3.0, 3.5),
		"floor": 0.0,
		"ceiling": 2.6,
		"surface": "tile",
		"floor_mat": &"floor_tile_utility",
		"ceiling_mat": &"ceiling_plaster",
		"wall": &"wall_plaster_utility",
		"reverb": [&"ReverbSmall", 0.40, 0.5],
		"ambience": {"amb_roomtone_house": -20.0, "amb_rain": -10.0},
	},
	&"kitchen":
	{
		"rect": Rect2(0.0, 0.0, 5.0, 4.5),
		"floor": 0.0,
		"ceiling": 2.6,
		"surface": "tile",
		"floor_mat": &"floor_tile",
		"ceiling_mat": &"ceiling_plaster",
		"wall": &"wall_plaster",
		"reverb": [&"ReverbSmall", 0.30, 0.6],
		"ambience": {"amb_roomtone_house": -18.0, "amb_rain": -18.0},
	},
	&"living_room":
	{
		"rect": Rect2(0.0, 4.7, 6.0, 5.0),
		"floor": 0.0,
		"ceiling": 2.6,
		"surface": "wood",
		"floor_mat": &"floor_wood",
		"ceiling_mat": &"ceiling_plaster",
		"wall": &"wall_wallpaper_a",
		"reverb": [&"ReverbMedium", 0.16, 0.5],
		"ambience": {"amb_roomtone_house": -20.0, "amb_rain": -20.0},
	},
	&"foyer":
	{
		"rect": Rect2(6.2, 4.7, 3.5, 3.5),
		"floor": 0.0,
		"ceiling": 2.6,
		"surface": "wood",
		"floor_mat": &"floor_wood",
		"ceiling_mat": &"ceiling_plaster",
		"wall": &"wall_wallpaper_a",
		"reverb": [&"ReverbMedium", 0.30, 0.5],
		"ambience": {"amb_roomtone_house": -20.0, "amb_rain": -12.0},
	},
	&"hallway":
	{
		"rect": Rect2(5.2, 2.9, 11.0, 1.6),
		"floor": 0.0,
		"ceiling": 2.6,
		"surface": "wood",
		"floor_mat": &"floor_wood",
		"ceiling_mat": &"ceiling_plaster",
		"wall": &"wall_wallpaper_a_hall",
		"reverb": [&"ReverbMedium", 0.22, 0.3],
		"ambience": {"amb_roomtone_house": -16.0, "amb_rain": -28.0},
	},
	&"bathroom":
	{
		"rect": Rect2(13.6, 4.7, 2.6, 3.0),
		"floor": 0.0,
		"ceiling": 2.6,
		"surface": "tile",
		"floor_mat": &"floor_tile_bathroom",
		"ceiling_mat": &"ceiling_plaster_dark",
		"wall": &"wall_plaster",
		"wall_low": &"wall_tile",
		"split": 1.4,
		"reverb": [&"ReverbSmall", 0.60, 0.7],
		"ambience": {"amb_roomtone_house": -20.0, "amb_rain": -22.0},
	},
	&"child_bedroom":
	{
		"rect": Rect2(16.4, 1.7, 3.5, 4.0),
		"floor": 0.0,
		"ceiling": 2.6,
		"surface": "carpet",
		"floor_mat": &"floor_carpet_child",
		"ceiling_mat": &"ceiling_plaster",
		"wall": &"wall_wallpaper_b",
		"reverb": [&"ReverbMedium", 0.06, 0.3],
		"ambience": {"amb_roomtone_house": -30.0, "amb_rain": -34.0},
	},
	&"master_bedroom":
	{
		"rect": Rect2(11.7, -1.8, 4.5, 4.5),
		"floor": 0.0,
		"ceiling": 2.6,
		"surface": "wood",
		"floor_mat": &"floor_wood",
		"ceiling_mat": &"ceiling_plaster",
		"wall": &"wall_wallpaper_b_master",
		"reverb": [&"ReverbMedium", 0.14, 0.4],
		"ambience": {"amb_roomtone_house": -20.0, "amb_rain": -18.0},
	},
	&"study":
	{
		"rect": Rect2(9.9, 4.7, 3.5, 4.0),
		"floor": 0.0,
		"ceiling": 2.6,
		"surface": "wood",
		"floor_mat": &"floor_wood_study",
		"ceiling_mat": &"ceiling_plaster_dark",
		"wall": &"wall_plaster_study",
		"wall_low": &"wall_wood_panel",
		"split": 1.0,
		"reverb": [&"ReverbMedium", 0.04, 0.3],
		"ambience": {"amb_roomtone_house": -24.0},
	},
	&"cellar_stairs":
	{
		# The flight (x 5.2..9.2) is built in STAIRS; its floor is the landing.
		"rect": Rect2(9.2, 0.0, 1.1, 1.1),
		"floor": -2.6,
		"ceiling": -0.4,
		"surface": "concrete",
		"floor_mat": &"floor_concrete",
		"ceiling_mat": &"ceiling_joists",
		"wall": &"wall_plaster",
		"wall_low": &"wall_brick",
		"split": 0.0,
		"reverb": [&"ReverbLarge", 0.35, 0.6],
		"ambience": {"amb_roomtone_house": -26.0, "amb_roomtone_cellar": -22.0, "amb_rain": -36.0},
	},
	&"cellar":
	{
		"rect": Rect2(0.3, 1.3, 10.0, 5.0),
		"floor": -2.6,
		"ceiling": -0.4,
		"surface": "concrete",
		"floor_mat": &"floor_concrete",
		"ceiling_mat": &"ceiling_joists",
		"wall": &"wall_brick",
		"reverb": [&"ReverbLarge", 0.65, 0.8],
		"ambience": {"amb_roomtone_cellar": -14.0},
	},
}

# ---- level_art A1.5: room volumes. Each room's rectangle grown 0.1 m on all four sides, floor to
# ceiling, plus these boxes. cellar_stairs is given as its two boxes and nothing else.
# Box = [x0, x1, y0, y1, z0, z1].
const VOLUME_GROW: float = 0.1
const VOLUME_EXTRA: Dictionary = {
	&"hallway": [[10.1, 11.3, 0.0, 2.1, 1.9, 2.8]],  # the closet niche
	&"foyer": [[7.5, 8.4, 0.0, 2.6, 8.3, 8.5]],  # the outer half of the front threshold
}
const VOLUME_OVERRIDE: Dictionary = {
	&"cellar_stairs": [[5.1, 9.2, -2.6, 2.6, -0.1, 1.2], [9.2, 10.4, -2.6, -0.4, -0.1, 1.2]],
}

# ---- level_art A1.1 / A1.2 / A1.3 (the maps) and A2: wall runs on the wall centre lines.
# [axis, line, from, to, y0, y1, room on the low side, room on the high side, openings]
# axis "x": the wall runs along x at z = line (low side = north). axis "z": along z at x = line (low side
# = west). A room id of &"" = outside or a solid block (no visual half there). An opening is
# [from, to, bottom y, top y, trim]: doors and cased openings have trim (reveals in trim_wood).
const WALLS: Array = [
	# utility_room (window_utility is a real hole: the backdrop is seen through its glass, A3)
	["x", -0.1, -3.3, -0.1, 0.0, 2.6, &"", &"utility_room", [[-2.2, -1.3, 1.0, 2.0, false]]],
	["z", -3.3, -0.1, 3.6, 0.0, 2.6, &"", &"utility_room", []],  # back_door_utility stays closed
	["x", 3.6, -3.3, -0.1, 0.0, 2.6, &"utility_room", &"", []],
	["z", -0.1, -0.1, 3.6, 0.0, 2.6, &"utility_room", &"kitchen", [[1.3, 2.2, 0.0, 2.05, true]]],
	["z", -0.1, 3.6, 4.6, 0.0, 2.6, &"", &"kitchen", []],
	# kitchen
	["x", -0.1, -0.1, 5.1, 0.0, 2.6, &"", &"kitchen", []],
	["z", 5.1, -0.1, 1.2, 0.0, 2.6, &"kitchen", &"cellar_stairs", [[0.1, 1.0, 0.0, 2.05, true]]],
	["z", 5.1, 1.2, 2.8, 0.0, 2.6, &"kitchen", &"", []],
	["z", 5.1, 2.8, 4.6, 0.0, 2.6, &"kitchen", &"hallway", [[3.25, 4.15, 0.0, 2.05, true]]],
	["x", 4.6, -0.1, 5.1, 0.0, 2.6, &"kitchen", &"living_room", [[1.6, 3.4, 0.0, 2.2, true]]],
	# the line z 4.6 east of the kitchen: hallway to the north
	["x", 4.6, 5.1, 6.1, 0.0, 2.6, &"hallway", &"living_room", []],
	["x", 4.6, 6.1, 9.8, 0.0, 2.6, &"hallway", &"foyer", [[7.15, 8.75, 0.0, 2.2, true]]],
	["x", 4.6, 9.8, 13.5, 0.0, 2.6, &"hallway", &"study", []],
	["x", 4.6, 13.5, 16.3, 0.0, 2.6, &"hallway", &"bathroom", [[14.3, 15.2, 0.0, 2.05, true]]],
	# living_room
	["z", -0.1, 4.6, 9.8, 0.0, 2.6, &"", &"living_room", []],
	["x", 9.8, -0.1, 6.1, 0.0, 2.6, &"living_room", &"", []],
	["z", 6.1, 4.6, 8.3, 0.0, 2.6, &"living_room", &"foyer", [[5.55, 7.35, 0.0, 2.2, true]]],
	["z", 6.1, 8.3, 9.8, 0.0, 2.6, &"living_room", &"", []],
	# foyer (door_front opens onto the porch)
	["x", 8.3, 6.1, 9.8, 0.0, 2.6, &"foyer", &"", [[7.5, 8.4, 0.0, 2.05, true]]],
	["z", 9.8, 4.6, 8.3, 0.0, 2.6, &"foyer", &"study", [[5.9, 6.8, 0.0, 2.05, true]]],
	# study
	["z", 9.8, 8.3, 8.8, 0.0, 2.6, &"", &"study", []],
	["x", 8.8, 9.8, 13.5, 0.0, 2.6, &"study", &"", []],
	["z", 13.5, 4.6, 7.8, 0.0, 2.6, &"study", &"bathroom", []],
	["z", 13.5, 7.8, 8.8, 0.0, 2.6, &"study", &"", []],
	# bathroom
	["x", 7.8, 13.5, 16.3, 0.0, 2.6, &"bathroom", &"", []],
	["z", 16.3, 4.6, 5.8, 0.0, 2.6, &"bathroom", &"child_bedroom", []],
	["z", 16.3, 5.8, 7.8, 0.0, 2.6, &"bathroom", &"", []],
	# hallway (the niche opening holds hide_hall_closet's door; its body fills the niche)
	["z", 16.3, 2.8, 4.6, 0.0, 2.6, &"hallway", &"child_bedroom", [[3.25, 4.15, 0.0, 2.05, true]]],
	["x", 2.8, 5.1, 11.6, 0.0, 2.6, &"", &"hallway", [[10.2, 11.2, 0.0, 2.05, false]]],
	[
		"x",
		2.8,
		11.6,
		16.3,
		0.0,
		2.6,
		&"master_bedroom",
		&"hallway",
		[[13.3, 14.2, 0.0, 2.05, true]]
	],
	# master_bedroom
	["x", -1.9, 11.6, 16.3, 0.0, 2.6, &"", &"master_bedroom", []],
	["z", 11.6, -1.9, 2.8, 0.0, 2.6, &"", &"master_bedroom", []],
	["z", 16.3, -1.9, 1.6, 0.0, 2.6, &"master_bedroom", &"", []],
	["z", 16.3, 1.6, 2.8, 0.0, 2.6, &"master_bedroom", &"child_bedroom", []],
	# child_bedroom
	["x", 1.6, 16.3, 20.0, 0.0, 2.6, &"", &"child_bedroom", []],
	["z", 20.0, 1.6, 5.8, 0.0, 2.6, &"child_bedroom", &"", []],
	["x", 5.8, 16.3, 20.0, 0.0, 2.6, &"child_bedroom", &"", []],
	# cellar_stairs (A1.4): the shaft x 5.2..9.6 open to y 2.6 over the flight, the landing to -0.4
	["x", -0.1, 5.1, 9.7, -2.6, 2.6, &"", &"cellar_stairs", []],
	["x", -0.1, 9.7, 10.4, -2.6, -0.4, &"", &"cellar_stairs", []],
	["x", 1.2, 5.1, 9.7, -0.4, 2.6, &"cellar_stairs", &"", []],
	["z", 9.7, -0.1, 1.2, -0.4, 2.6, &"cellar_stairs", &"", []],
	["z", 10.4, -0.1, 1.2, -2.6, -0.4, &"cellar_stairs", &"", []],
	# cellar (A1.3); the landing opening is 2.0 high, no door
	["x", 1.2, 0.2, 5.1, -2.6, -0.4, &"", &"cellar", []],
	["x", 1.2, 5.1, 10.4, -2.6, -0.4, &"cellar_stairs", &"cellar", [[9.2, 10.3, -2.6, -0.6, true]]],
	["z", 0.2, 1.2, 6.4, -2.6, -0.4, &"", &"cellar", []],
	["x", 6.4, 0.2, 10.4, -2.6, -0.4, &"cellar", &"", []],
	["z", 10.4, 1.2, 6.4, -2.6, -0.4, &"cellar", &"", []],
]

# ---- level_art A1.5: the twelve threshold strips. [name, x0, x1, z0, z1, top y, surface id, material,
# Shell it is built with, the two rooms whose render layers it is on]
const THRESHOLDS: Array = [
	["door_utility", -0.2, 0.0, 1.3, 2.2, 0.0, "tile", &"floor_tile", &"kitchen", &"utility_room"],
	["door_kitchen_hall", 5.0, 5.2, 3.25, 4.15, 0.0, "wood", &"floor_wood", &"hallway", &"kitchen"],
	["door_cellar", 5.0, 5.2, 0.1, 1.0, 0.0, "tile", &"floor_tile", &"kitchen", &"cellar_stairs"],
	["door_bathroom", 14.3, 15.2, 4.5, 4.7, 0.0, "wood", &"floor_wood", &"hallway", &"bathroom"],
	[
		"door_master_bedroom",
		13.3,
		14.2,
		2.7,
		2.9,
		0.0,
		"wood",
		&"floor_wood",
		&"hallway",
		&"master_bedroom"
	],
	[
		"door_child_bedroom",
		16.2,
		16.4,
		3.25,
		4.15,
		0.0,
		"wood",
		&"floor_wood",
		&"hallway",
		&"child_bedroom"
	],
	["door_study", 9.7, 9.9, 5.9, 6.8, 0.0, "wood", &"floor_wood", &"foyer", &"study"],
	["door_front", 7.5, 8.4, 8.2, 8.4, 0.0, "wood", &"floor_wood", &"foyer", &"foyer"],
	[
		"kitchen_living_room",
		1.6,
		3.4,
		4.5,
		4.7,
		0.0,
		"wood",
		&"floor_wood",
		&"living_room",
		&"kitchen"
	],
	[
		"living_room_foyer",
		6.0,
		6.2,
		5.55,
		7.35,
		0.0,
		"wood",
		&"floor_wood",
		&"foyer",
		&"living_room"
	],
	["foyer_hallway", 7.15, 8.75, 4.5, 4.7, 0.0, "wood", &"floor_wood", &"hallway", &"foyer"],
	[
		"landing_cellar",
		9.2,
		10.3,
		1.1,
		1.3,
		-2.6,
		"concrete",
		&"floor_concrete",
		&"cellar",
		&"cellar_stairs"
	],
]

# ---- level_art A1.1, A4: rugs and floor patches (FloorSurface on the floor, top 0.01 / 0.03 above it).
# [name, room, x0, x1, z0, z1, top above the room floor, surface id, material]
const FLOOR_PATCHES: Array = [
	["Rug", &"living_room", 0.8, 5.2, 5.5, 8.9, 0.01, "carpet", &"rug_pattern"],
	["Rug", &"master_bedroom", 12.4, 15.4, 0.3, 2.3, 0.01, "carpet", &"rug_pattern_master"],
	["Nest", &"cellar", 0.4, 2.3, 4.9, 6.2, 0.03, "carpet", &"nest_rags"],
]

# ---- level_art A1.4: the stairs. Tread n: x 5.2 + (n-1)/3 .. 5.2 + n/3, z 0.0..1.1, top y -0.2 n.
# The ramp (the only collider, surface `stairs`) runs from (x 5.2, y 0) to (x 9.2, y -2.6).
const STAIRS: Dictionary = {
	"x0": 5.2,
	"tread_depth": 1.0 / 3.0,
	"tread_rise": 0.2,
	"treads": 12,
	"z0": 0.0,
	"z1": 1.1,
	"creaky": [3, 6, 10],
	"ramp_from": Vector2(5.2, 0.0),  # (x, y)
	"ramp_to": Vector2(9.2, -2.6),
	"ramp_thickness": 0.3,
	"shaft_ceiling": [5.2, 9.6, 0.0, 1.1, 2.6],  # x0, x1, z0, z1, y: ceiling_plaster
	"landing_ceiling": [9.6, 10.3, 0.0, 1.1, -0.4],  # ceiling_joists over the landing
}

# ---- level_art A3: boarded windows (night gap + boards in the room's Shell; P0 has no reveal).
# [name, room, centre Vector3 on the room face of the wall, yaw (the room side is local +Z), width,
# height, boards, board material]
const WINDOWS: Array = [
	["WindowKitchen", &"kitchen", Vector3(1.8, 1.55, 0.0), 0.0, 1.0, 0.9, 3, &"wood_board"],
	["WindowLivingWest", &"living_room", Vector3(1.3, 1.5, 9.7), 180.0, 1.0, 1.2, 4, &"wood_board"],
	["WindowLivingEast", &"living_room", Vector3(4.7, 1.5, 9.7), 180.0, 1.0, 1.2, 4, &"wood_board"],
	["SidelightWest", &"foyer", Vector3(7.225, 1.45, 8.2), 180.0, 0.25, 1.1, 2, &"wood_board"],
	["SidelightEast", &"foyer", Vector3(8.675, 1.45, 8.2), 180.0, 0.25, 1.1, 2, &"wood_board"],
	["WindowStudy", &"study", Vector3(11.65, 1.55, 8.7), 180.0, 0.9, 0.9, 3, &"wood_board"],
	["WindowBathroom", &"bathroom", Vector3(14.5, 1.75, 7.7), 180.0, 0.6, 0.5, 2, &"wood_board"],
	[
		"WindowChild",
		&"child_bedroom",
		Vector3(18.7, 1.45, 5.7),
		180.0,
		1.0,
		1.1,
		4,
		&"wood_board_black"
	],
	[
		"WindowMaster",
		&"master_bedroom",
		Vector3(16.2, 1.5, -0.7),
		-90.0,
		1.0,
		1.2,
		4,
		&"wood_board"
	],
]
const BOARD_ROLLS: Array = [3.0, -4.0, 2.0, -5.0]  # degrees, 2-5 with alternating sign (A3)
const BOARD_SPACING: float = 0.2  # 0.15 boards with 5 cm gaps (A3: 3-6 cm)

# ---- level_art A4: solid props, one scene per prop id (scenes/level/props/<prop_id>.tscn).
# [room, prop id, node name, origin Vector3 (footprint centre on the floor), rotation degrees]. The
# rolled chairs give the origin that puts the rolled footprint where A4 lists it. P1 yaw jitter: the
# three free-standing kitchen / living-room pieces.
const PROPS: Array = [
	[&"utility_room", &"washing_machine", "WashingMachine", Vector3(-1.35, 0.0, 3.2), Vector3.ZERO],
	[&"utility_room", &"water_heater", "WaterHeater", Vector3(-0.6, 0.0, 0.5), Vector3.ZERO],
	[&"utility_room", &"utility_sink", "UtilitySink", Vector3(-0.5, 0.0, 2.9), Vector3.ZERO],
	[&"utility_room", &"mop_bucket", "MopBucket", Vector3(-2.75, 0.0, 0.45), Vector3.ZERO],
	[&"kitchen", &"kitchen_counter", "KitchenCounter", Vector3(1.5, 0.0, 0.3), Vector3.ZERO],
	[&"kitchen", &"stove", "Stove", Vector3(3.1, 0.0, 0.3), Vector3.ZERO],
	[&"kitchen", &"fridge", "Fridge", Vector3(0.4, 0.0, 4.1), Vector3.ZERO],
	[&"kitchen", &"kitchen_table", "KitchenTable", Vector3(2.5, 0.0, 2.4), Vector3(0, 4, 0)],
	[&"kitchen", &"chair_wood", "ChairA", Vector3(2.5, 0.0, 3.15), Vector3(0, 6, 0)],
	# Chair B: rolled 90 degrees onto its side, 0.9 x 0.4 at (3.3, 3.45), top 0.4
	[&"kitchen", &"chair_wood", "ChairB", Vector3(3.75, 0.2, 3.45), Vector3(0, 0, 90)],
	[&"kitchen", &"hutch", "Hutch", Vector3(4.8, 0.0, 1.75), Vector3.ZERO],
	[&"living_room", &"fireplace", "Fireplace", Vector3(0.225, 0.0, 7.2), Vector3.ZERO],
	[&"living_room", &"sofa", "Sofa", Vector3(2.7, 0.0, 9.25), Vector3.ZERO],
	[&"living_room", &"side_table", "SideTable", Vector3(4.1, 0.0, 9.4), Vector3.ZERO],
	[&"living_room", &"armchair", "Armchair", Vector3(4.9, 0.0, 8.2), Vector3(0, 62, 0)],
	[&"living_room", &"coffee_table", "CoffeeTable", Vector3(2.7, 0.0, 7.3), Vector3(0, -3, 0)],
	[&"living_room", &"tv_cabinet", "TvCabinet", Vector3(4.5, 0.0, 4.95), Vector3.ZERO],
	[&"living_room", &"bookcase", "Bookcase", Vector3(0.25, 0.0, 5.35), Vector3.ZERO],
	[&"foyer", &"coat_stand", "CoatStand", Vector3(6.5, 0.0, 5.0), Vector3.ZERO],
	[&"bathroom", &"bath", "Bath", Vector3(14.5, 0.0, 7.3), Vector3.ZERO],
	[&"bathroom", &"toilet", "Toilet", Vector3(15.85, 0.0, 7.25), Vector3.ZERO],
	[&"bathroom", &"basin", "Basin", Vector3(13.825, 0.0, 5.8), Vector3.ZERO],
	[&"child_bedroom", &"bed_child", "BedChild", Vector3(19.4, 0.0, 2.75), Vector3.ZERO],
	[&"child_bedroom", &"dresser", "Dresser", Vector3(17.45, 0.0, 1.925), Vector3.ZERO],
	[&"child_bedroom", &"toy_chest", "ToyChest", Vector3(18.6, 0.0, 5.5), Vector3.ZERO],
	[
		&"child_bedroom",
		&"rocking_horse",
		"RockingHorse",
		Vector3(16.85, 0.0, 2.5),
		Vector3(0, 20, 0)
	],
	[&"master_bedroom", &"bed_master", "BedMaster", Vector3(13.95, 0.0, -0.8), Vector3.ZERO],
	[&"master_bedroom", &"nightstand", "NightstandL", Vector3(12.825, 0.0, -1.575), Vector3.ZERO],
	[&"master_bedroom", &"nightstand", "NightstandR", Vector3(15.075, 0.0, -1.575), Vector3.ZERO],
	[&"master_bedroom", &"dressing_table", "DressingTable", Vector3(11.95, 0.0, 1.0), Vector3.ZERO],
	[&"master_bedroom", &"stool", "Stool", Vector3(12.55, 0.0, 1.0), Vector3.ZERO],
	[
		&"master_bedroom",
		&"rocking_chair",
		"RockingChair",
		Vector3(12.3, 0.0, 2.15),
		Vector3(0, 40, 0)
	],
	[&"study", &"desk", "Desk", Vector3(11.65, 0.0, 8.35), Vector3.ZERO],
	# the kitchen chair on its side along the west wall: 0.4 x 0.9 at (10.18, 7.9), top 0.4
	[&"study", &"chair_wood", "DeskChair", Vector3(10.18, 0.2, 7.45), Vector3(90, 0, 0)],
	[&"study", &"bookshelves", "Bookshelves", Vector3(13.2, 0.0, 6.5), Vector3.ZERO],
	[&"study", &"filing_cabinet", "FilingCabinet", Vector3(10.175, 0.0, 5.075), Vector3.ZERO],
	[&"study", &"armchair_leather", "ArmchairLeather", Vector3(12.3, 0.0, 5.5), Vector3(0, 200, 0)],
	[&"cellar", &"furnace", "Furnace", Vector3(4.0, -2.6, 3.9), Vector3.ZERO],
	[&"cellar", &"cellar_shelving", "CellarShelving", Vector3(6.0, -2.6, 3.9), Vector3.ZERO],
	[&"cellar", &"workbench", "Workbench", Vector3(0.6, -2.6, 2.4), Vector3.ZERO],
	[&"cellar", &"bulb_crate", "BulbCrate", Vector3(2.55, -2.6, 6.05), Vector3.ZERO],
	[&"cellar", &"coal_bin", "CoalBin", Vector3(9.65, -2.6, 5.8), Vector3.ZERO],
	[&"cellar", &"support_post", "SupportPost", Vector3(8.7, -2.6, 3.9), Vector3.ZERO],
	[&"cellar", &"crates", "Crates", Vector3(5.5, -2.6, 1.5), Vector3.ZERO],
	[&"cellar", &"newspaper_bundles", "NewspaperBundles", Vector3(5.9, -2.6, 6.2), Vector3.ZERO],
	[&"cellar", &"pressure_tank", "PressureTank", Vector3(8.8, -2.6, 1.75), Vector3.ZERO],
]

# ---- level_art A4 (cellar): the tool wall pegboard (P0 deco quad on the west wall, z 1.6..3.2,
# 1.0..2.0 above the cellar floor). [room, name, centre, yaw (quad faces local +Z), size, material]
const DECO_QUADS: Array = [
	[&"cellar", "ToolWall", Vector3(0.31, -1.1, 2.4), 90.0, Vector2(1.6, 1.0), &"tool_wall"],
]

# ---- level_art A4: P0 deco boxes (no collision, no script) in the room's Props node.
# [room, name, centre, yaw, size, material]; rows that share a name are one merged mesh (mesh budget,
# tech.md 9). The child's shelf (plank on two brackets on the east wall,
# top y 1.25, it carries the bank) and the heap on the nest (a gutted mattress and 3 squashed rag boxes up
# to 0.25 high, on the 0.03 slab at x 0.4..2.3, z 4.9..6.2). Materials are not named in A4 for the plank,
# brackets and mattress: furniture_wood, metal_rust and fabric_bed.
const DECO_BOXES: Array = [
	[
		&"child_bedroom",
		"Shelf",
		Vector3(19.775, 1.235, 4.8),
		0.0,
		Vector3(0.25, 0.03, 1.0),
		&"furniture_wood"
	],
	[
		&"child_bedroom",
		"Shelf",
		Vector3(19.81, 1.16, 4.45),
		0.0,
		Vector3(0.18, 0.12, 0.025),
		&"metal_rust"
	],
	[
		&"child_bedroom",
		"Shelf",
		Vector3(19.81, 1.16, 5.15),
		0.0,
		Vector3(0.18, 0.12, 0.025),
		&"metal_rust"
	],
	[
		&"cellar",
		"NestHeap",
		Vector3(1.35, -2.51, 5.55),
		12.0,
		Vector3(1.3, 0.09, 0.8),
		&"fabric_bed"
	],
	[&"cellar", "NestHeap", Vector3(0.8, -2.445, 5.2), 20.0, Vector3(0.5, 0.25, 0.4), &"nest_rags"],
	[
		&"cellar",
		"NestHeap",
		Vector3(1.95, -2.48, 5.85),
		-30.0,
		Vector3(0.45, 0.18, 0.35),
		&"nest_rags"
	],
	[&"cellar", "NestHeap", Vector3(1.85, -2.47, 5.2), 10.0, Vector3(0.4, 0.2, 0.4), &"nest_rags"],
]

# ---- level_art A3: the porch and what is seen through window_utility and door_front.
const PORCH: Dictionary = {
	"floor": [6.2, 9.7, 8.4, 9.9, -0.05],  # x0, x1, z0, z1, top y; floor_wood_porch, visual only
	"roof": [6.2, 9.7, 8.4, 9.9, 2.4],  # P1, trim_wood
	"posts": [Vector2(6.4, 9.8), Vector2(9.5, 9.8)],  # P1, 0.12 square, trim_wood
	"light_position": Vector3(7.95, 1.9, 9.6),
	"light_color": Color("6f86a8"),
	"light_energy": 1.0,
	"light_range": 6.0,
	"backdrop_position": Vector3(7.95, 1.5, 12.5),
	"backdrop_size": Vector2(8.0, 4.0),
	"rain_position": Vector3(7.95, 2.9, 10.65),  # the top centre of the 3.5 x 1.5 x 3 rain box
}
const YARD_BACKDROP: Dictionary = {
	"position": Vector3(-1.75, 1.5, -0.4),  # 0.4 m behind the glass of window_utility
	"size": Vector2(2.0, 1.4),
}

# ---- level_art A5.4: the lights that are not room bulbs. [room, name, position, range, energy, colour]
const OTHER_LIGHTS: Array = [
	[&"cellar", "FurnaceGlow", Vector3(3.0, -1.9, 3.9), 5.5, 0.7, Color("ff6a1f")],
	[&"cellar_stairs", "StairSlit", Vector3(9.75, -1.0, 0.55), 3.0, 0.25, Color("6c7a8c")],
]

# ---- level_art A3: the title camera and its glow.
const TITLE_CAMERA: Dictionary = {
	"eye": Vector3(7.95, 1.45, 5.5),
	"target": Vector3(7.95, 1.25, 8.2),
	"fov": 55.0,
	"glide_m": 0.4,
	"glide_s": 24.0,
	"glow_energy": 0.5,
	"glow_range": 4.5,
	"glow_attenuation": 1.5,
}


static func material_path(material_id: StringName) -> String:
	return MATERIAL_DIR + String(material_id) + ".tres"


static func prop_path(prop_id: StringName) -> String:
	return PROP_DIR + String(prop_id) + ".tscn"


## The A1.5 volume boxes of a room as AABBs.
static func volume_boxes(room_id: StringName) -> Array[AABB]:
	var result: Array[AABB] = []
	var rows: Array = []
	if VOLUME_OVERRIDE.has(room_id):
		rows = VOLUME_OVERRIDE[room_id]
	else:
		var room: Dictionary = ROOMS[room_id]
		var rect: Rect2 = room["rect"]
		var g: float = VOLUME_GROW
		rows.append(
			[
				rect.position.x - g,
				rect.end.x + g,
				room["floor"],
				room["ceiling"],
				rect.position.y - g,
				rect.end.y + g
			]
		)
		rows.append_array(VOLUME_EXTRA.get(room_id, []))
	for row: Array in rows:
		var low: Vector3 = Vector3(row[0], row[2], row[4])
		var high: Vector3 = Vector3(row[1], row[3], row[5])
		result.append(AABB(low, high - low))
	return result
