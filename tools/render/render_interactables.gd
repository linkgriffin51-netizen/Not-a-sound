extends SceneTree
## Software-render harness for package `interactables` (not game content; tools/ has a .gdignore).
## Lays every interactable scene out in small lit test stations (closed and, where it applies, open
## or in use), photographs each one and saves PNGs. Run it like render_look.gd (README.md), with
## `-s res://tools/render/render_interactables.gd -- --out=<folder>`.
## Stations sit 10 m apart along +X; a grey capsule 1.75 m tall stands in for a person.

const OUT_DEFAULT: String = "/tmp/interactable_shots"
const MAT: String = "res://assets/materials/%s.tres"
const DIR: String = "res://scenes/interactables/%s.tscn"
const W: int = 960
const H: int = 540
const SETTLE_FRAMES: int = 90

var _out: String = OUT_DEFAULT
var _frame: int = 0
var _shot: int = 0
var _cam: Camera3D
var _world: Node3D
var _shots: Array[Dictionary] = []
var _station: int = 0


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(_out)
	print("render_interactables: adapter=", RenderingServer.get_video_adapter_name())
	RenderingServer.global_shader_parameter_set(&"psx_snap_rows", 100000.0)
	RenderingServer.global_shader_parameter_set(&"psx_affine_amount", 0.0)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(W, H)


func _process(_delta: float) -> bool:
	_frame += 1
	if _world == null:
		# Built on the first frame: the root is in the tree and the autoloads exist by then.
		_world = Node3D.new()
		root.add_child(_world)
		_build_env()
		_build_stations()
		return false
	if _shot >= _shots.size():
		return true
	if _shot == 0 and _frame < SETTLE_FRAMES:
		return false
	var s: Dictionary = _shots[_shot]
	if not s.has("_placed"):
		s["_placed"] = true
		_cam.fov = float(s.get("fov", 60.0))
		_cam.global_position = s["pos"]
		_cam.look_at(
			s["look"],
			Vector3.UP if absf((s["look"] - s["pos"]).normalized().y) < 0.99 else Vector3.FORWARD
		)
		_frame = 0
		return false
	if _frame >= 4:
		var img: Image = root.get_texture().get_image()
		var path: String = "%s/%s.png" % [_out, s["name"]]
		img.save_png(path)
		print("render_interactables: saved ", path)
		_shot += 1
		_frame = 0
	return false


func _build_env() -> void:
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("101418")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("8090a0")
	env.ambient_light_energy = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	_world.add_child(we)
	_cam = Camera3D.new()
	_cam.near = 0.02
	_cam.far = 60.0
	_world.add_child(_cam)
	_cam.current = true


# ------------------------------------------------------------------ helpers
func _mat(id: String) -> Material:
	return load(MAT % id) as Material


func _box(parent: Node3D, size: Vector3, pos: Vector3, mat_id: String) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var m: BoxMesh = BoxMesh.new()
	m.size = size
	mi.mesh = m
	mi.material_override = _mat(mat_id)
	mi.position = pos
	parent.add_child(mi)
	return mi


func _person(parent: Node3D, feet: Vector3, lying: bool = false) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var m: CapsuleMesh = CapsuleMesh.new()
	m.radius = 0.22
	m.height = 1.75
	mi.mesh = m
	mi.material_override = _mat("appliance_white")
	if lying:
		mi.rotation_degrees = Vector3(90, 0, 0)
		mi.position = feet + Vector3(0, 0.22, 0)
	else:
		mi.position = feet + Vector3(0, 0.875, 0)
	parent.add_child(mi)


func _spawn(
	parent: Node3D, scene: String, props: Dictionary, pos: Vector3, yaw: float = 0.0
) -> Node3D:
	var node: Node3D = (load(DIR % scene) as PackedScene).instantiate() as Node3D
	for key: String in props:
		node.set(key, props[key])
	node.position = pos
	node.rotation_degrees.y = yaw
	parent.add_child(node)
	return node


## A lit station: floor, a back wall at z = -2.5 and a flood light. Returns its root (origin on the floor).
func _new_station(lit: bool = true) -> Node3D:
	var st: Node3D = Node3D.new()
	st.position = Vector3(_station * 10.0, 0.0, 0.0)
	_station += 1
	_world.add_child(st)
	_box(st, Vector3(8, 0.1, 8), Vector3(0, -0.05, 0), "floor_wood")
	if lit:
		_light(st, Vector3(1.0, 2.4, 2.5), 2.2, 9.0)
		_light(st, Vector3(-1.5, 1.6, -1.5), 1.0, 6.0)
	return st


func _light(parent: Node3D, pos: Vector3, energy: float, range_m: float) -> void:
	var l: OmniLight3D = OmniLight3D.new()
	l.light_color = Color("fff1d0")
	l.light_energy = energy
	l.omni_range = range_m
	l.omni_attenuation = 0.8
	l.position = pos
	parent.add_child(l)


## Wall along X centred on z (0.2 thick) with a doorway of `gap` at x 0 (2.05 high).
func _door_wall(parent: Node3D, z: float, gap: float = 0.9, mat: String = "wall_plaster") -> void:
	var half: float = gap * 0.5
	_box(parent, Vector3(3.0, 2.6, 0.2), Vector3(-half - 1.5, 1.3, z), mat)
	_box(parent, Vector3(3.0, 2.6, 0.2), Vector3(half + 1.5, 1.3, z), mat)
	_box(parent, Vector3(gap, 0.55, 0.2), Vector3(0, 2.325, z), mat)


func _add_shot(n: String, st: Node3D, pos: Vector3, look: Vector3, fov: float = 60.0) -> void:
	_shots.append({"name": n, "pos": st.to_global(pos), "look": st.to_global(look), "fov": fov})


# ------------------------------------------------------------------ stations
func _build_stations() -> void:
	_doors()
	_cellar_doors()
	_front_doors()
	_storage()
	_pickups_and_notes()
	_lights()
	_hiding()
	_bank_and_inspect()


func _doors() -> void:
	var st: Node3D = _new_station()
	_door_wall(st, 0.0)
	_spawn(st, "door", {"instance_id": &"shot_door_a"}, Vector3.ZERO)
	_add_shot("01_door_closed_room_a", st, Vector3(0.6, 1.5, 3.0), Vector3(0, 1.0, 0))
	var st2: Node3D = _new_station()
	_door_wall(st2, 0.0)
	_spawn(st2, "door", {"initial_state": "open"}, Vector3.ZERO)
	_person(st2, Vector3(0, 0, 1.2))
	_add_shot("02_door_open_left_room_a_top", st2, Vector3(0.0, 4.5, 2.5), Vector3(0, 0, 0.3))
	_add_shot("03_door_open_left_room_a_eye", st2, Vector3(1.8, 1.6, 3.2), Vector3(0, 1.0, 0))
	var st3: Node3D = _new_station()
	_door_wall(st3, 0.0)
	var light: Node3D = load("res://scripts/core/light_base.gd").new() as Node3D
	light.set(&"instance_id", &"shot_strip_light")
	light.set(&"initial_state", "on")
	st3.add_child(light)
	var props: Dictionary = {
		"initial_state": "open",
		"hinge_side": "right",
		"swing_side": "room_b",
		"strip_light_id": &"shot_strip_light",
		"strip_side": "room_a",
		"leaf_material": &"door_panel_study"
	}
	_spawn(st3, "door", props, Vector3.ZERO)
	_add_shot("04_door_open_right_room_b_top", st3, Vector3(0.0, 4.5, -2.5), Vector3(0, 0, -0.3))
	var st4: Node3D = _new_station()
	_door_wall(st4, 0.0)
	_spawn(st4, "door", {"strip_light_id": &"shot_strip_light"}, Vector3.ZERO)
	_add_shot("05_door_strip_room_b", st4, Vector3(0.3, 1.2, -2.2), Vector3(0, 0.2, 0))


func _cellar_doors() -> void:
	var st: Node3D = _new_station()
	_door_wall(st, 0.0, 0.9, "wall_tile")
	_spawn(st, "cellar_door", {}, Vector3.ZERO)
	_add_shot("06_cellar_door_kitchen", st, Vector3(0.5, 1.5, 2.6), Vector3(0, 1.0, 0))
	_add_shot("07_cellar_padlock_close", st, Vector3(0.55, 1.25, 0.6), Vector3(0.42, 1.12, 0.0))
	var st2: Node3D = _new_station()
	_door_wall(st2, 0.0, 0.9, "wall_tile")
	var split: Node3D = _spawn(st2, "cellar_door", {}, Vector3.ZERO)
	(split.get_node("Hinge/Leaf/LeafFace") as Node3D).visible = false
	(split.get_node("Hinge/Leaf/LeafSplit") as Node3D).visible = true
	_add_shot("08_cellar_door_split", st2, Vector3(0.5, 1.5, 2.6), Vector3(0, 1.0, 0))
	# Broken, at its real place: door (5.1, 0.55) yaw -90 in the wall x 5.0..5.2; the debris patch
	# x 3.5..5.0, z 0.05..1.05 (drawn as an outline); the counter x 0.2..2.8, z 0..0.6.
	var st3: Node3D = _new_station()
	var base: Node3D = Node3D.new()
	base.position = Vector3(-3.0, 0.0, -0.5)
	st3.add_child(base)
	_box(base, Vector3(0.2, 2.6, 3.0), Vector3(5.1, 1.3, -1.45), "wall_tile")
	_box(base, Vector3(0.2, 2.6, 1.0), Vector3(5.1, 1.3, 1.5), "wall_tile")
	_box(base, Vector3(2.6, 0.9, 0.6), Vector3(1.5, 0.45, 0.3), "kitchen_cabinet")
	for edge: Array in [
		[Vector3(1.5, 0.01, 0.02), Vector3(4.25, 0.005, 0.05)],
		[Vector3(1.5, 0.01, 0.02), Vector3(4.25, 0.005, 1.05)],
		[Vector3(0.02, 0.01, 1.0), Vector3(3.5, 0.005, 0.55)],
		[Vector3(0.02, 0.01, 1.0), Vector3(5.0, 0.005, 0.55)]
	]:
		_box(base, edge[0], edge[1], "flat_bulb_on")
	_spawn(base, "cellar_door", {"initial_state": "broken"}, Vector3(5.1, 0, 0.55), -90.0)
	_add_shot("09_cellar_door_broken_top", st3, Vector3(0.6, 5.5, 1.2), Vector3(0.6, 0, 0.05), 55.0)


func _front_doors() -> void:
	var st: Node3D = _new_station()
	_door_wall(st, 0.0, 0.9, "wall_wallpaper_b")
	_spawn(st, "front_door", {}, Vector3.ZERO, 0.0)
	_add_shot("10_front_door_boarded", st, Vector3(0.4, 1.5, 3.0), Vector3(0, 1.1, 0))
	# The finale at its real place: door (7.95, 8.3) yaw 180 in the wall z 8.2..8.4; foyer west wall
	# face x 6.2; boards tossed, deadbolt drawn, door dragged open.
	var st2: Node3D = _new_station()
	var base: Node3D = Node3D.new()
	base.position = Vector3(-7.5, 0.0, -7.5)
	st2.add_child(base)
	_box(base, Vector3(1.3, 2.6, 0.2), Vector3(6.85, 1.3, 8.3), "wall_wallpaper_b")
	_box(base, Vector3(1.3, 2.6, 0.2), Vector3(9.05, 1.3, 8.3), "wall_wallpaper_b")
	_box(base, Vector3(0.9, 0.55, 0.2), Vector3(7.95, 2.325, 8.3), "wall_wallpaper_b")
	_box(base, Vector3(0.2, 2.6, 3.6), Vector3(6.1, 1.3, 6.4), "wall_wallpaper_b")
	var door: Node3D = _spawn(
		base, "front_door", {"instance_id": &"shot_front"}, Vector3(7.95, 0, 8.3), 180.0
	)
	for n: int in [3, 2, 1]:
		door.call(&"_toss_board", door.call(&"get_board", n), n)
	var hinge: Node3D = door.get_node("Hinge")
	hinge.rotation_degrees.y = float(door.call(&"_open_yaw"))
	_light(base, Vector3(7.5, 2.2, 6.5), 1.5, 6.0)
	_add_shot(
		"11_front_door_open_boards_top", st2, Vector3(-0.6, 4.2, -3.0), Vector3(-0.6, 0, 0.3), 60.0
	)
	_add_shot(
		"12_front_door_boards_rest_eye", st2, Vector3(0.3, 1.5, -3.8), Vector3(-1.4, 0.7, 0.5)
	)


func _storage() -> void:
	var st: Node3D = _new_station()
	# A counter run 0.9 high whose front face is z 0; drawer fronts at y 0.725 in it.
	_box(st, Vector3(2.6, 0.9, 0.58), Vector3(0, 0.45, -0.31), "kitchen_cabinet")
	var shut: Node3D = _spawn(
		st,
		"drawer",
		{"instance_id": &"shot_drawer_1", "room_id": &"kitchen"},
		Vector3(-0.6, 0.725, 0.0)
	)
	var open: Node3D = _spawn(
		st,
		"drawer",
		{"instance_id": &"shot_drawer_2", "room_id": &"kitchen"},
		Vector3(0.6, 0.725, 0.0)
	)
	_spawn(
		st,
		"pickup_battery",
		{"instance_id": &"shot_bat_1", "container_id": &"shot_drawer_1"},
		Vector3(-0.6, 0.68, -0.25)
	)
	_spawn(
		st,
		"pickup_battery",
		{"instance_id": &"shot_bat_2", "container_id": &"shot_drawer_2"},
		Vector3(0.6, 0.68, -0.25)
	)
	open.call_deferred(&"interact", null, &"quick")
	shut.set_meta(&"keep", true)
	_add_shot("13_drawers_closed_open", st, Vector3(0.3, 1.6, 1.6), Vector3(0.2, 0.7, -0.1))
	var st2: Node3D = _new_station()
	_box(st2, Vector3(4.0, 2.6, 0.2), Vector3(0, 1.3, -0.1), "wall_tile")
	var cab_shut: Node3D = _spawn(
		st2, "cabinet", {"instance_id": &"shot_cab_1"}, Vector3(-0.6, 1.575, -0.15)
	)
	var cab_open: Node3D = _spawn(
		st2, "cabinet", {"instance_id": &"shot_cab_2"}, Vector3(0.6, 1.575, -0.15)
	)
	_spawn(
		st2,
		"pickup_battery",
		{"instance_id": &"shot_bat_3", "container_id": &"shot_cab_2"},
		Vector3(0.6, 1.36, -0.08)
	)
	cab_open.call_deferred(&"interact", null, &"quick")
	cab_shut.set_meta(&"keep", true)
	_add_shot("14_cabinets_closed_open", st2, Vector3(0.2, 1.6, 1.8), Vector3(0.1, 1.5, -0.1))


func _pickups_and_notes() -> void:
	var st: Node3D = _new_station()
	_box(st, Vector3(2.0, 0.76, 0.8), Vector3(0, 0.38, 0), "furniture_wood")
	var x: float = -0.8
	for row: Array in [
		["pickup_battery", &"battery"],
		["pickup_ammo", &"ammo"],
		["pickup_pistol", &"pistol"],
		["pickup_key", &"key_study"],
		["pickup_key", &"key_front_door"],
		["note", &""]
	]:
		var props: Dictionary = {}
		if row[1] != &"":
			props["item_id"] = row[1]
		else:
			props["instance_id"] = &"note_02"
		_spawn(st, row[0], props, Vector3(x, 0.76, 0.0), 20.0)
		x += 0.32
	_spawn(st, "pickup_crowbar", {}, Vector3(0, 0.76, 0.3))
	_add_shot("15_pickups_on_table", st, Vector3(0.0, 1.45, 0.9), Vector3(0.0, 0.76, 0.0), 50.0)
	_add_shot("16_pickups_close", st, Vector3(-0.3, 1.05, 0.45), Vector3(-0.3, 0.76, 0.0), 45.0)
	var st2: Node3D = _new_station()
	_box(st2, Vector3(4.0, 2.6, 0.2), Vector3(0, 1.3, -0.1), "wall_wallpaper_a")
	_spawn(st2, "note", {"instance_id": &"note_03"}, Vector3(0, 1.35, 0.0), 180.0)
	_add_shot("17_note_03_on_wall", st2, Vector3(0.0, 1.4, 0.9), Vector3(0, 1.35, 0.0), 45.0)


func _lights() -> void:
	var st: Node3D = _new_station(false)
	_box(st, Vector3(8.0, 0.1, 3.0), Vector3(0, 2.65, 0), "ceiling_plaster")
	_box(st, Vector3(8.0, 2.6, 0.2), Vector3(0, 1.3, -1.2), "wall_plaster")
	_light(st, Vector3(0, 1.5, 3.0), 0.8, 8.0)
	var fixtures: Array[String] = [
		"cone_shade",
		"glass_dome",
		"three_arm",
		"bare_tube",
		"paper_globe",
		"fringed_shade",
		"green_pendant"
	]
	var heights: Array[float] = [2.4, 2.5, 2.35, 2.5, 2.4, 2.35, 2.3]
	for i: int in fixtures.size():
		var bulb: Node3D = _spawn(
			st,
			"ceiling_bulb",
			{
				"fixture": fixtures[i],
				"room_id": &"kitchen",
				"light_range": 2.0,
				"light_energy": 1.0
			},
			Vector3(-3.0 + i * 1.0, heights[i], 0.0)
		)
		bulb.name = "Bulb%d" % i
		var sw: Node3D = _spawn(
			st,
			"light_switch",
			{
				"instance_id": StringName("shot_light_%d" % i),
				"initial_state": "off" if i == 6 else "on",
				"bulb_path": NodePath("../Bulb%d" % i)
			},
			Vector3(-3.0 + i * 1.0, 1.3, -1.1)
		)
		if i == 5:
			sw.call_deferred(&"burst")
	_add_shot("18_bulbs_row", st, Vector3(0.0, 1.5, 3.0), Vector3(0.0, 2.2, 0.0), 70.0)
	_add_shot("19_switches_close", st, Vector3(2.5, 1.4, 0.0), Vector3(2.5, 1.3, -1.1), 50.0)


func _hiding() -> void:
	var st: Node3D = _new_station()
	_box(st, Vector3(8.0, 2.6, 0.2), Vector3(0, 1.3, -1.0), "wall_wallpaper_a")
	var shut: Node3D = _spawn(
		st,
		"hiding_closet",
		{"instance_id": &"shot_closet_1"},
		Vector3(-2.6, 0, -0.9) + Vector3(0, 0, 0.0),
		0.0
	)
	shut.position.z = -0.9 - 0.65
	var open: Node3D = _spawn(
		st, "hiding_closet", {"instance_id": &"shot_closet_2"}, Vector3(-1.4, 0, -0.9 - 0.65)
	)
	(open.get_node("Front") as Node3D).rotation_degrees.y = float(open.call(&"_open_yaw"))
	_person(st, Vector3(-1.4, 0, -0.9 - 0.65 + 0.35))
	var lshut: Node3D = _spawn(
		st, "hiding_locker", {"instance_id": &"shot_locker_1"}, Vector3(0.0, 0, -0.9 - 0.5)
	)
	var lopen: Node3D = _spawn(
		st, "hiding_locker", {"instance_id": &"shot_locker_2"}, Vector3(1.0, 0, -0.9 - 0.5)
	)
	(lopen.get_node("Front") as Node3D).rotation_degrees.y = float(lopen.call(&"_open_yaw"))
	_person(st, Vector3(1.0, 0, -0.9 - 0.5 + 0.25))
	lshut.set_meta(&"keep", true)
	_add_shot("20_closets_lockers", st, Vector3(-0.6, 1.6, 3.2), Vector3(-0.6, 1.0, -1.2), 65.0)
	# Under a bed: the bed (frame 0.32 above the floor) is a level prop; the spot has no shell.
	var st2: Node3D = _new_station()
	var bed: Node3D = Node3D.new()
	bed.position = Vector3(0, 0, 0)
	st2.add_child(bed)
	_box(bed, Vector3(1.9, 0.2, 0.9), Vector3(0, 0.42, 0.45), "fabric_bed")
	_box(bed, Vector3(1.9, 0.1, 0.9), Vector3(0, 0.57, 0.45), "fabric_blanket_child")
	for corner: Vector3 in [
		Vector3(-0.9, 0.16, 0.05),
		Vector3(0.9, 0.16, 0.05),
		Vector3(-0.9, 0.16, 0.85),
		Vector3(0.9, 0.16, 0.85)
	]:
		_box(bed, Vector3(0.06, 0.32, 0.06), corner, "furniture_wood")
	_spawn(st2, "hiding_under_bed", {"instance_id": &"shot_bed"}, Vector3.ZERO)
	var lying: MeshInstance3D = MeshInstance3D.new()
	var cap: CapsuleMesh = CapsuleMesh.new()
	cap.radius = 0.14
	cap.height = 1.75
	lying.mesh = cap
	lying.material_override = _mat("appliance_white")
	lying.rotation_degrees = Vector3(0, 0, 90)
	lying.position = Vector3(0.0, 0.15, 0.45)
	st2.add_child(lying)
	_add_shot("21_under_bed", st2, Vector3(0.8, 0.9, 2.2), Vector3(0, 0.3, 0.4), 60.0)


func _bank_and_inspect() -> void:
	var st: Node3D = _new_station()
	_box(st, Vector3(4.0, 2.6, 0.2), Vector3(0, 1.3, -0.35), "wall_wallpaper_a")
	_box(st, Vector3(1.4, 0.03, 0.25), Vector3(0, 1.255, -0.125), "furniture_wood")
	_spawn(st, "piggy_bank", {}, Vector3(-0.35, 1.27, -0.1), 0.0)
	var smashed: Node3D = _spawn(
		st, "piggy_bank", {"instance_id": &"shot_bank_2"}, Vector3(0.35, 1.27, -0.1), 0.0
	)
	smashed.call_deferred(&"hold_finished", null)
	_add_shot("22_piggy_banks", st, Vector3(0.0, 1.5, 0.8), Vector3(0.0, 1.3, -0.1), 45.0)
	_add_shot("23_bank_floor_shards", st, Vector3(0.35, 0.6, 0.9), Vector3(0.35, 0.0, -0.1), 45.0)
	var st2: Node3D = _new_station()
	_box(st2, Vector3(1.6, 2.6, 0.2), Vector3(-1.25, 1.3, 0.1), "wall_plaster_utility")
	_box(st2, Vector3(1.6, 2.6, 0.2), Vector3(1.25, 1.3, 0.1), "wall_plaster_utility")
	_box(st2, Vector3(0.9, 1.0, 0.2), Vector3(0, 0.5, 0.1), "wall_plaster_utility")
	_box(st2, Vector3(0.9, 0.6, 0.2), Vector3(0, 2.3, 0.1), "wall_plaster_utility")
	_spawn(st2, "inspect_window", {}, Vector3(0, 1.5, 0.0), 0.0)
	_add_shot("24_inspect_window", st2, Vector3(0.3, 1.5, -1.8), Vector3(0, 1.5, 0.0), 55.0)
	var st3: Node3D = _new_station()
	_door_wall(st3, -0.1, 0.9, "wall_plaster_utility")
	_spawn(st3, "inspect_back_door", {}, Vector3(0, 0, 0.0), 180.0)
	_add_shot("25_inspect_back_door", st3, Vector3(0.5, 1.5, 2.6), Vector3(0, 1.0, 0.0), 55.0)
