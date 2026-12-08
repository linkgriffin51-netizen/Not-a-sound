extends SceneTree
## Software-render harness for package `stalker` (not game content; tools/ has a .gdignore).
## Instances scenes/stalker/stalker.tscn (its Brain idle: start_state &"") in a lit 8 x 8 m test room
## next to a 1.75 m reference box, and saves PNGs of its patrol (`walk`), chase (`run`) and attack
## (`attack_grab`) poses from the front, the side and three-quarters; then once in the dark room lit only
## by a SpotLight3D standing in for the torch, 4 m in front of it. Renders into a 640 x 360 SubViewport
## drawn 2x through post_retro (like Main). Run it like render_look.gd (README.md), with
## `-s res://tools/render/render_stalker.gd -- --out=<dir>` and `--fixed-fps 60`.

const OUT_DEFAULT: String = "/tmp/stalker_shots"
const MAT: String = "res://assets/materials/%s.tres"
const STALKER: String = "res://scenes/stalker/stalker.tscn"
const POST: String = "res://assets/materials/post_retro.tres"
const ROWS: int = 360
const SCALE: int = 2
const SETTLE_FRAMES: int = 30
const SHOT_FRAMES: int = 40
const LOOK_AT: Vector3 = Vector3(0.0, 1.0, 0.0)

var _out: String = OUT_DEFAULT
var _frame: int = 0
var _shot: int = -1
var _vp: SubViewport
var _world: Node3D
var _bulb: OmniLight3D
var _fill: OmniLight3D
var _torch: SpotLight3D
var _camera: Camera3D
var _stalker: Node3D  # untyped calls (class_name scripts need the autoloads)
var _shots: Array[Dictionary] = []


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(_out)
	print(
		"render_stalker: adapter=",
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
	var front: Vector3 = Vector3(0.0, 1.3, -4.2)
	var side: Vector3 = Vector3(4.2, 1.3, 0.0)
	var three: Vector3 = Vector3(3.0, 1.4, -3.0)
	for pose: String in ["walk", "run", "attack_grab"]:
		_shots.append(_s("%s_front" % pose, pose, front, true))
		_shots.append(_s("%s_side" % pose, pose, side, true))
		_shots.append(_s("%s_three_quarter" % pose, pose, three, true))
	_shots.append(_s("dark_torch_4m_walk", "walk", Vector3(0.0, 1.5, -4.0), false))
	_shots.append(_s("dark_torch_4m_run", "run", Vector3(0.0, 1.5, -4.0), false))
	_shots.append(_s("lit_close_face", "listen", Vector3(0.0, 1.75, -1.4), true))


func _s(n: String, pose: String, cam: Vector3, lit: bool) -> Dictionary:
	return {"name": n, "pose": pose, "cam": cam, "lit": lit}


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
	var visual: Node = _stalker.get_node(^"Visual")
	if _frame == 1:
		_bulb.visible = s["lit"]
		_fill.visible = s["lit"]
		_torch.visible = not s["lit"]
		_camera.position = s["cam"]
		var target: Vector3 = LOOK_AT
		if s["name"] == "lit_close_face":
			target = Vector3(0.0, 1.65, 0.0)
		_camera.look_at(target, Vector3.UP)
		_torch.global_transform = _camera.global_transform
		visual.call(&"play", StringName(s["pose"]))
		visual.call(&"set_head", &"fixed")
	elif _frame == 10 and String(s["pose"]) in ["walk", "run"]:
		visual.call(&"on_step", false)  # one plant: a mid-stride pose
	elif _frame == SHOT_FRAMES:
		var img: Image = root.get_texture().get_image()
		var path: String = "%s/%s.png" % [_out, s["name"]]
		img.save_png(path)
		_vp.get_texture().get_image().save_png("%s/%s_internal.png" % [_out, s["name"]])
		print("render_stalker: saved ", path, " anim=", visual.get(&"current"))
		_shot += 1
		_frame = 0
	return false


func _mat(id: String) -> Material:
	return load(MAT % id) as Material


func _box(size: Vector3, pos: Vector3, mat_id: String) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var m: BoxMesh = BoxMesh.new()
	m.size = size
	mi.mesh = m
	mi.material_override = _mat(mat_id)
	mi.position = pos
	_world.add_child(mi)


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
	# Room x -5..5, z -6..4, 2.6 m high, the stalker at the origin facing -Z.
	_box(Vector3(10, 0.1, 10), Vector3(0, -0.05, -1), "floor_wood")
	_box(Vector3(10, 2.6, 0.1), Vector3(0, 1.3, 4.05), "wall_plaster")
	_box(Vector3(10, 2.6, 0.1), Vector3(0, 1.3, -6.05), "wall_plaster")
	_box(Vector3(0.1, 2.6, 10), Vector3(-5.05, 1.3, -1), "wall_wallpaper_a")
	_box(Vector3(0.1, 2.6, 10), Vector3(5.05, 1.3, -1), "wall_wallpaper_a")
	# The 1.75 m reference box, behind its left shoulder.
	_box(Vector3(0.3, 1.75, 0.3), Vector3(-0.85, 0.875, 0.7), "wall_plaster")
	_bulb = OmniLight3D.new()
	_bulb.light_color = Color("ffc98a")
	_bulb.light_energy = 1.6
	_bulb.omni_range = 9.0
	_bulb.position = Vector3(1.5, 2.4, -2.0)
	_world.add_child(_bulb)
	_fill = OmniLight3D.new()
	_fill.light_color = Color("ffc98a")
	_fill.light_energy = 0.8
	_fill.omni_range = 8.0
	_fill.position = Vector3(-2.5, 2.2, 1.5)
	_world.add_child(_fill)
	_camera = Camera3D.new()
	_camera.fov = 60.0
	_camera.current = true
	_world.add_child(_camera)
	_torch = SpotLight3D.new()  # the flashlight values of level_art B2.5
	_torch.light_color = Color("fff1d0")
	_torch.light_energy = 3.0
	_torch.spot_angle = 24.0
	_torch.spot_attenuation = 0.7
	_torch.spot_range = 16.0
	_torch.shadow_enabled = true
	_world.add_child(_torch)
	var scene: PackedScene = load(STALKER) as PackedScene
	_stalker = scene.instantiate() as Node3D
	_stalker.get_node(^"Brain").set(&"start_state", &"")
	_world.add_child(_stalker)
	print("render_stalker: triangles=", _stalker.get_node(^"Visual").call(&"get_triangle_count"))
