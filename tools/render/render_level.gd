extends SceneTree
## Software-render harness for package `level` (not game content; tools/ has a .gdignore). Loads
## res://scenes/level/house.tscn and saves PNGs: a top-down orthographic plan of each floor (ceilings
## hidden, temporary flood light), an eye-height view into each of the eleven rooms from its doorway
## (flood light), and four views with only the game's own lighting (player camera, torch on): the start
## position, the hallway, the foyer facing the boarded front door and the cellar. Run it like
## render_look.gd (README.md), with `-s res://tools/render/render_level.gd -- --out=<folder>`.

const OUT_DEFAULT: String = "/tmp/level_shots"
const HOUSE: String = "res://scenes/level/house.tscn"
const W: int = 1280
const H: int = 720
const SETTLE_FRAMES: int = 120
## name, camera position, look target (flood-lit, ceilings hidden).
const ROOM_VIEWS: Array = [
	["room_utility_room", Vector3(-0.45, 1.6, 1.75), Vector3(-2.4, 0.7, 2.2)],
	["room_kitchen", Vector3(4.85, 1.6, 3.9), Vector3(1.6, 0.6, 1.6)],
	["room_living_room", Vector3(5.85, 1.6, 6.45), Vector3(1.6, 0.6, 7.6)],
	["room_foyer", Vector3(7.95, 1.6, 4.85), Vector3(7.95, 0.8, 8.2)],
	["room_hallway", Vector3(5.45, 1.6, 3.7), Vector3(16.0, 1.0, 3.7)],
	["room_bathroom", Vector3(14.75, 1.6, 4.85), Vector3(14.6, 0.5, 7.4)],
	["room_child_bedroom", Vector3(16.6, 1.6, 3.7), Vector3(19.6, 0.6, 3.5)],
	["room_master_bedroom", Vector3(13.75, 1.6, 2.5), Vector3(14.0, 0.5, -1.2)],
	["room_study", Vector3(10.15, 1.6, 6.35), Vector3(12.6, 0.6, 7.2)],
	["room_cellar_stairs", Vector3(5.35, 1.4, 0.55), Vector3(9.4, -2.2, 0.55)],
	["room_cellar", Vector3(8.6, -0.9, 5.6), Vector3(1.0, -2.3, 4.6)],
	["room_cellar_north_aisle", Vector3(9.0, -0.9, 2.0), Vector3(0.6, -1.9, 2.4)],
]
## name, player feet position, yaw (degrees, A0: 0 north, +90 west), head pitch (degrees).
const GAME_VIEWS: Array = [
	["lit_start", Vector3(-1.5, 0.0, 0.8), 180.0, -12.0],
	["lit_hallway", Vector3(5.6, 0.0, 3.7), -90.0, -4.0],
	["lit_foyer_front_door", Vector3(7.95, 0.0, 6.2), 180.0, -6.0],
	["lit_cellar", Vector3(9.4, -2.6, 2.0), 110.0, -6.0],
]

var _out: String = OUT_DEFAULT
var _frame: int = 0
var _shot: int = 0
var _cam: Camera3D
var _house: Node3D
var _flood: Array[Light3D] = []
var _ceilings: Array[Node3D] = []
var _shots: Array[Dictionary] = []
var _env_saved: Dictionary = {}


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(_out)
	print("render_level: adapter=", RenderingServer.get_video_adapter_name())
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(W, H)
	# As Main does for its world viewport: the torch is the one shadow caster (tech.md 3.10).
	root.positional_shadow_atlas_size = 1024
	root.positional_shadow_atlas_quad_0 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_1


func _process(_delta: float) -> bool:
	_frame += 1
	if _house == null:
		# Built on the first frame: the autoloads exist by then.
		_house = (load(HOUSE) as PackedScene).instantiate() as Node3D
		root.add_child(_house)
		_plan_shots()
		return false
	if _shot >= _shots.size():
		_house.queue_free()
		return true
	if _shot == 0 and _frame < SETTLE_FRAMES:
		return false
	var s: Dictionary = _shots[_shot]
	if not s.has("_placed"):
		s["_placed"] = true
		_place(s)
		_frame = 0
		return false
	if _frame >= int(s.get("wait", 6)):
		var img: Image = root.get_texture().get_image()
		var path: String = "%s/%s.png" % [_out, s["name"]]
		img.save_png(path)
		print("render_level: saved ", path)
		_shot += 1
		_frame = 0
	return false


func _plan_shots() -> void:
	_cam = Camera3D.new()
	_cam.near = 0.02
	_cam.far = 60.0
	_house.add_child(_cam)
	for node: Node in _house.get_node("Rooms").find_children(
		"Ceiling", "MeshInstance3D", true, false
	):
		_ceilings.append(node as Node3D)
	_flood.append(_add_flood(Vector3(-50.0, -60.0, 0.0)))
	_flood.append(_add_flood(Vector3(-35.0, 140.0, 0.0)))
	(
		_shots
		. append(
			{
				"name": "plan_ground",
				"mode": "flood",
				"ortho": 13.5,
				"pos": Vector3(8.4, 6.0, 4.0),
				"look": Vector3(8.4, 0.0, 4.0),
				"far": 6.3,
			}
		)
	)
	(
		_shots
		. append(
			{
				"name": "plan_cellar",
				"mode": "flood",
				"ortho": 13.5,
				"pos": Vector3(5.2, -0.45, 3.2),
				"look": Vector3(5.2, -3.0, 3.2),
				"far": 2.5,
			}
		)
	)
	for row: Array in ROOM_VIEWS:
		_shots.append({"name": row[0], "mode": "flood", "pos": row[1], "look": row[2], "fov": 72.0})
	for row: Array in GAME_VIEWS:
		_shots.append(
			{
				"name": row[0],
				"mode": "game",
				"feet": row[1],
				"yaw": row[2],
				"pitch": row[3],
				"wait": 40
			}
		)


func _add_flood(rotation_deg: Vector3) -> DirectionalLight3D:
	var light: DirectionalLight3D = DirectionalLight3D.new()
	light.rotation_degrees = rotation_deg
	light.light_energy = 0.0
	light.light_color = Color("fff4e0")
	light.light_cull_mask = 0xFFFFF
	_house.add_child(light)
	return light


func _environment() -> Environment:
	var holder: WorldEnvironment = _house.get_node("Environment") as WorldEnvironment
	return holder.environment


func _set_flood(on: bool, plan: bool = false) -> void:
	for light: Light3D in _flood:
		light.light_energy = 1.1 if on else 0.0
	for ceiling: Node3D in _ceilings:
		ceiling.visible = not plan
	var env: Environment = _environment()
	if _env_saved.is_empty():
		_env_saved = {
			"fog": env.fog_enabled,
			"ambient": env.ambient_light_energy,
			"colour": env.ambient_light_color,
		}
	env.fog_enabled = false if on else bool(_env_saved["fog"])
	env.ambient_light_energy = 0.9 if on else float(_env_saved["ambient"])
	env.ambient_light_color = Color("a0a8b8") if on else Color(_env_saved["colour"])


func _place(s: Dictionary) -> void:
	if s["mode"] == "flood":
		_set_flood(true, s.has("ortho"))
		_cam.current = true
		if s.has("ortho"):
			_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			_cam.size = float(s["ortho"])
			_cam.far = float(s.get("far", 60.0))
		else:
			_cam.projection = Camera3D.PROJECTION_PERSPECTIVE
			_cam.fov = float(s.get("fov", 70.0))
			_cam.far = 60.0
		_cam.global_position = s["pos"]
		var up: Vector3 = Vector3.FORWARD if s.has("ortho") else Vector3.UP
		_cam.look_at(s["look"], up)
		return
	# Game lighting: the run is started so the house switches to play mode (player camera, torch on).
	_set_flood(false)
	var game: Node = root.get_node("Game")
	if game.get(&"state") != &"playing":
		game.call(&"start_run")
		game.call(&"begin_play")
	var player: Node3D = _house.get_node("Player") as Node3D
	player.global_position = s["feet"]
	player.rotation_degrees.y = float(s["yaw"])
	var head: Node3D = player.get_node("Head") as Node3D
	head.rotation_degrees.x = float(s["pitch"])
	var camera: Camera3D = player.get_node("Head/Camera") as Camera3D
	camera.current = true
	if not bool(player.call(&"get_flag", &"flashlight_on")):
		root.get_node("Controls").call(&"press", &"flashlight")
		await process_frame
		await process_frame
		root.get_node("Controls").call(&"release", &"flashlight")
	print("render_level: ", s["name"], " torch_flag=", player.call(&"get_flag", &"flashlight_on"))
