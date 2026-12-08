extends SceneTree
## Software-render harness for package `gun` (not game content; tools/ has a .gdignore).
## Instances the real scenes/player/player.tscn in a 6 x 6 m test room and, at run time only (the
## player scene is never saved), adds scenes/gun/pistol.tscn under Head/Camera/Viewmodel/WeaponMount.
## Renders the player camera into a 640 x 360 SubViewport drawn 2x through post_retro (like Main) and
## saves PNGs: holstered, drawn, mid-reload (out of frame) and coming back, the muzzle-flash frame in
## a dark room (plus the frame before it), and drawn against a wall (clipping).
## Run it like render_look.gd (README.md), with --fixed-fps 60 and
## `-s res://tools/render/render_gun.gd -- --out=<dir>`.

const OUT_DEFAULT: String = "/tmp/gun_shots"
const MAT: String = "res://assets/materials/%s.tres"
const PLAYER: String = "res://scenes/player/player.tscn"
const PISTOL: String = "res://scenes/gun/pistol.tscn"
const POST: String = "res://assets/materials/post_retro.tres"
const ROWS: int = 360
const SCALE: int = 2
const SETTLE_FRAMES: int = 40

var _out: String = OUT_DEFAULT
var _frame: int = 0
var _shot: int = -1
var _vp: SubViewport
var _world: Node3D
var _bulb: OmniLight3D
var _player: CharacterBody3D  # the Player; untyped calls (class_name scripts need the autoloads)
var _pistol: Node3D
var _shots: Array[Dictionary] = []


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(_out)
	print(
		"render_gun: adapter=",
		RenderingServer.get_video_adapter_name(),
		" method=",
		RenderingServer.get_current_rendering_method()
	)
	RenderingServer.global_shader_parameter_set(&"psx_snap_rows", 180.0)
	RenderingServer.global_shader_parameter_set(&"psx_affine_amount", 0.0)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(640 * SCALE, ROWS * SCALE)
	var container: SubViewportContainer = SubViewportContainer.new()
	container.stretch = true
	container.stretch_shrink = SCALE
	container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	container.size = Vector2(640 * SCALE, ROWS * SCALE)
	container.material = load(POST) as ShaderMaterial
	root.add_child(container)
	_vp = SubViewport.new()
	_vp.size = Vector2i(640, ROWS)
	_vp.positional_shadow_atlas_size = 1024
	_vp.positional_shadow_atlas_quad_0 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_1
	container.add_child(_vp)
	# name, bulb, torch, player position, action at frame 1, frames until the capture
	_shots = [
		_s("01_lit_holstered", true, false, Vector3.ZERO, &"", 20),
		_s("02_lit_drawn", true, false, Vector3.ZERO, &"pistol", 40),
		_s("03_lit_drawn_torch_on", true, true, Vector3.ZERO, &"", 20),
		_s("04_lit_reload_1s", true, false, Vector3.ZERO, &"reload", 61),
		_s("05_lit_reload_1_95s", true, false, Vector3.ZERO, &"", 57),
		_s("06_lit_reload_done", true, false, Vector3.ZERO, &"", 40),
		_s("07_dark_before_shot", false, false, Vector3.ZERO, &"", 50),
		_s("08_dark_flash", false, false, Vector3.ZERO, &"fire", 3),
		_s("09_dark_after_flash", false, false, Vector3.ZERO, &"", 10),
		_s("10_lit_drawn_against_wall", true, true, Vector3(0.0, 0.0, -2.68), &"", 40),
	]


func _s(n: String, bulb: bool, torch: bool, pos: Vector3, act: StringName, at: int) -> Dictionary:
	return {"name": n, "bulb": bulb, "torch": torch, "pos": pos, "action": act, "at": at}


func _process(_delta: float) -> bool:
	_frame += 1
	if _world == null:
		_build_world()
		return false
	if _shot < 0:
		if _frame < SETTLE_FRAMES:
			return false
		_shot = 0
		_frame = 0
	if _shot >= _shots.size():
		return true
	var s: Dictionary = _shots[_shot]
	if _frame == 1:
		_bulb.visible = s["bulb"]
		if (s["pos"] as Vector3) != _player.global_position:
			_player.call(&"warp_to", s["pos"], 0.0)
		_set_torch(s["torch"])
		if s["action"] != &"":
			_controls().call(&"press", s["action"])
	elif _frame == 2:
		_controls().call(&"release", &"flashlight")
		if s["action"] != &"":
			_controls().call(&"release", s["action"])
	if _frame == int(s["at"]):
		var img: Image = root.get_texture().get_image()
		var path: String = "%s/%s.png" % [_out, s["name"]]
		img.save_png(path)
		_vp.get_texture().get_image().save_png("%s/%s_internal.png" % [_out, s["name"]])
		print(
			"render_gun: saved ",
			path,
			" state=",
			_pistol.call(&"get_state"),
			" magazine=",
			_pistol.call(&"get_magazine"),
			" flash_light=",
			(_pistol.get(&"muzzle_flash") as Node).call(&"is_light_on")
		)
		_shot += 1
		_frame = 0
	return false


func _set_torch(on: bool) -> void:
	if bool(_player.call(&"get_flag", &"flashlight_on")) != on:
		_controls().call(&"press", &"flashlight")  # released on the next frame: a tap


func _mat(id: String) -> Material:
	return load(MAT % id) as Material


func _box(size: Vector3, pos: Vector3, mat_id: String, solid: bool = true) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var m: BoxMesh = BoxMesh.new()
	m.size = size
	mi.mesh = m
	mi.material_override = _mat(mat_id)
	if not solid:
		mi.position = pos
		_world.add_child(mi)
		return
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = 1  # world
	body.position = pos
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.add_child(mi)
	_world.add_child(body)


func _build_world() -> void:
	_world = Node3D.new()
	_vp.add_child(_world)
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("050608")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("1a2230")
	env.ambient_light_energy = 0.10
	env.ambient_light_sky_contribution = 0.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.045
	env.fog_light_color = Color("050608")
	env.fog_sky_affect = 1.0
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	_world.add_child(we)
	# Room x -3..3, z -3..3, 2.6 m high; the player stands at the origin facing -Z: the wall is 3 m ahead.
	_box(Vector3(6, 0.1, 6), Vector3(0, -0.05, 0), "floor_wood")
	_box(Vector3(6, 0.1, 6), Vector3(0, 2.65, 0), "ceiling_plaster", false)
	_box(Vector3(6, 2.6, 0.1), Vector3(0, 1.3, -3.05), "wall_plaster")
	_box(Vector3(6, 2.6, 0.1), Vector3(0, 1.3, 3.05), "wall_plaster")
	_box(Vector3(0.1, 2.6, 6), Vector3(-3.05, 1.3, 0), "wall_wallpaper_a")
	_box(Vector3(0.1, 2.6, 6), Vector3(3.05, 1.3, 0), "wall_wallpaper_a")
	_box(Vector3(0.9, 2.0, 0.05), Vector3(1.6, 1.0, -2.97), "door_panel")
	_box(Vector3(1.2, 0.75, 0.6), Vector3(-1.7, 0.375, -2.6), "furniture_wood")
	_bulb = OmniLight3D.new()
	_bulb.light_color = Color("ffc98a")
	_bulb.light_energy = 1.0
	_bulb.omni_range = 6.0
	_bulb.position = Vector3(0.0, 2.3, -0.5)
	_world.add_child(_bulb)
	_player = (load(PLAYER) as PackedScene).instantiate() as CharacterBody3D
	_world.add_child(_player)
	_pistol = (load(PISTOL) as PackedScene).instantiate() as Node3D
	_player.get_node(^"Head/Camera/Viewmodel/WeaponMount").add_child(_pistol)
	_player.call(&"warp_to", Vector3.ZERO, 0.0)
	root.get_node(^"/root/Game").call(&"begin_play")
	var inventory: Node = root.get_node(^"/root/Inventory")
	inventory.call(&"add_item", &"pistol", 1)
	inventory.call(&"add_item", &"ammo", 4)


## Autoloads are not global identifiers in a `-s` script: reach them by path.
func _controls() -> Node:
	return root.get_node(^"/root/Controls")
