extends SceneTree
## Software-render harness for package `look` (not game content; tools/ has a .gdignore).
## Builds a small test room from the look materials, renders it into a 640 x 360 SubViewport,
## draws that 2x through post_retro (like Main does) and saves PNG screenshots.
## See README.md in this folder for how to run it.

const OUT_DEFAULT: String = "/tmp/look_shots"
const MAT: String = "res://assets/materials/%s.tres"
const ROWS: int = 360
const POST: String = "res://assets/materials/post_retro.tres"
const SCALE: int = 2

var _out: String = OUT_DEFAULT
var _frame: int = 0
var _shot: int = 0
var _vp: SubViewport
var _container: SubViewportContainer
var _cam: Camera3D
var _torch: SpotLight3D
var _glow: OmniLight3D
var _env: Environment
var _flood: OmniLight3D
var _panel: MeshInstance3D
var _post: ShaderMaterial
var _shots: Array[Dictionary] = []


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(_out)
	print(
		"render_look: adapter=",
		RenderingServer.get_video_adapter_name(),
		" api=",
		RenderingServer.get_video_adapter_api_version(),
		" method=",
		RenderingServer.get_current_rendering_method()
	)
	RenderingServer.global_shader_parameter_set(&"psx_snap_rows", 180.0)
	RenderingServer.global_shader_parameter_set(&"psx_affine_amount", 0.0)
	# One window pixel per canvas unit (the project's canvas_items stretch would rescale the view).
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(640 * SCALE, ROWS * SCALE)
	_container = SubViewportContainer.new()
	_container.stretch = true
	_container.stretch_shrink = SCALE
	_container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_container.size = Vector2(640 * SCALE, ROWS * SCALE)
	_post = load(POST) as ShaderMaterial
	_container.material = _post
	root.add_child(_container)
	_vp = SubViewport.new()
	_vp.size = Vector2i(640, ROWS)
	_vp.positional_shadow_atlas_size = 1024
	_container.add_child(_vp)
	_build_world()
	var room_pos: Vector3 = Vector3(0, 1.6, 3.2)
	var room_look: Vector3 = Vector3(0.3, 1.0, -2.0)
	_shots = [
		_s("01_torch_room", room_pos, room_look, true, false),
		_s("02_torch_room_no_post", room_pos, room_look, true, false, false),
		_s("03_dark_room", room_pos, room_look, false, false),
		_s("04_room_flood", Vector3(0, 1.6, 3.5), Vector3(0, 1.4, -30.0), false, true),
		_s("05_material_wall_flood", Vector3(6.0, 1.2, 2.4), Vector3(6.0, 1.2, -1.0), false, true),
		_s("06_snap_closeup", Vector3(-1.2, 0.9, 0.2), Vector3(-0.2, 0.5, -1.5), true, false),
		_s(
			"07_snap_off",
			Vector3(-1.2, 0.9, 0.2),
			Vector3(-0.2, 0.5, -1.5),
			true,
			false,
			true,
			100000.0
		),
		_s(
			"08_snap_violent_60",
			Vector3(-1.2, 0.9, 0.2),
			Vector3(-0.2, 0.5, -1.5),
			true,
			false,
			true,
			60.0
		),
		# T1: torch off, plaster wall 1 m ahead, a table 2 m to the side, glow only.
		_s("09_t1_dark_wall_1m", Vector3(2.0, 1.5, 1.6), Vector3(3.0, 1.2, 1.4), false, false),
		_s("10_t1_furniture", Vector3(0.0, 1.5, 0.2), Vector3(-1.6, 0.5, -1.8), false, false),
		# T3: torch on down the corridor: plaster panel at 3 m, doors facing at 12 m and 18 m.
		_s("11_t3_panel_3m", Vector3(0, 1.4, -3.5), Vector3(0, 1.3, -6.5), true, false),
		_s("12_t3_corridor", Vector3(0, 1.4, -3.5), Vector3(0, 1.0, -30.0), true, false),
		# Every material file on a cube (compiles every shader variant on this driver).
		_s("13_all_materials", Vector3(-20.0, 1.6, 12.0), Vector3(-20.0, 1.6, 20.0), false, false),
	]


func _s(
	n: String,
	pos: Vector3,
	at: Vector3,
	torch: bool,
	flood: bool,
	post: bool = true,
	snap: float = 180.0
) -> Dictionary:
	return {
		"name": n,
		"pos": pos,
		"look": at,
		"torch": torch,
		"flood": flood,
		"post": post,
		"snap": snap
	}


func _process(_delta: float) -> bool:
	_frame += 1
	if _shot >= _shots.size():
		return true
	var s: Dictionary = _shots[_shot]
	if _frame == 1:
		_cam.position = s["pos"]
		_cam.look_at(s["look"])
		_torch.visible = s["torch"]
		_flood.visible = s["flood"]
		_panel.visible = s["name"] != "12_t3_corridor"
		RenderingServer.global_shader_parameter_set(&"psx_snap_rows", s["snap"])
		_container.material = _post if s["post"] else null
	elif _frame == 6:
		var img: Image = root.get_texture().get_image()
		var path: String = "%s/%s.png" % [_out, s["name"]]
		img.save_png(path)
		var raw: Image = _vp.get_texture().get_image()
		raw.save_png("%s/%s_internal.png" % [_out, s["name"]])
		print("render_look: saved ", path, " ", img.get_size(), " colours=", _count_colours(img))
		_shot += 1
		_frame = 0
	return false


func _count_colours(img: Image) -> int:
	var seen: Dictionary = {}
	for y: int in range(0, img.get_height(), 2):
		for x: int in range(0, img.get_width(), 2):
			seen[img.get_pixel(x, y).to_rgba32()] = true
	return seen.size()


func _mat(id: String) -> Material:
	return load(MAT % id) as Material


func _box(
	parent: Node, size: Vector3, pos: Vector3, mat_id: String, rot_y: float = 0.0
) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var m: BoxMesh = BoxMesh.new()
	m.size = size
	mi.mesh = m
	mi.material_override = _mat(mat_id)
	mi.position = pos
	mi.rotation.y = deg_to_rad(rot_y)
	parent.add_child(mi)
	return mi


func _quad(
	parent: Node, size: Vector2, pos: Vector3, mat_id: String, rot: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var m: QuadMesh = QuadMesh.new()
	m.size = size
	mi.mesh = m
	mi.material_override = _mat(mat_id)
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi


func _build_world() -> void:
	var w: Node3D = Node3D.new()
	_vp.add_child(w)
	_build_all_materials(w)
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color("050608")
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color("1a2230")
	_env.ambient_light_energy = 0.10
	_env.ambient_light_sky_contribution = 0.0
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_env.tonemap_exposure = 1.0
	_env.fog_enabled = true
	_env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	_env.fog_density = 0.045
	_env.fog_light_color = Color("050608")
	_env.fog_light_energy = 1.0
	_env.fog_sun_scatter = 0.0
	_env.fog_sky_affect = 1.0
	_env.fog_aerial_perspective = 0.0
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = _env
	w.add_child(we)
	_cam = Camera3D.new()
	_cam.fov = 68.0
	_cam.near = 0.05
	_cam.far = 30.0
	w.add_child(_cam)
	_glow = OmniLight3D.new()
	_glow.light_color = Color("5a6a82")
	var look: Resource = load("res://assets/look/look.tres")
	_glow.light_energy = float(look.get("glow_energy"))
	_glow.omni_range = float(look.get("glow_range"))
	_glow.omni_attenuation = 0.5  # player.tscn Head/Camera/Glow
	_glow.light_specular = 0.0
	_cam.add_child(_glow)
	_torch = SpotLight3D.new()
	_torch.light_color = Color("fff1d0")
	_torch.light_energy = 3.0
	_torch.spot_angle = 24.0
	_torch.spot_angle_attenuation = 0.7
	_torch.spot_range = 16.0
	_torch.spot_attenuation = 1.0
	_torch.shadow_enabled = true
	_torch.shadow_bias = 0.05
	_torch.position = Vector3(-0.10, -0.11, -0.22)
	_cam.add_child(_torch)
	_flood = OmniLight3D.new()
	_flood.light_color = Color("ffc98a")
	_flood.light_energy = 1.0
	_flood.omni_range = 7.0
	_flood.omni_attenuation = 1.0
	_flood.position = Vector3(1.5, 2.3, 0.5)
	w.add_child(_flood)
	# Room: 6 m wide (x -3..3), 6 m deep (z -3..3), 2.6 m high, open to the +z side; a corridor runs -z.
	_box(w, Vector3(6, 0.1, 6), Vector3(0, -0.05, 0), "floor_wood")
	_box(w, Vector3(6, 0.1, 6), Vector3(0, 2.65, 0), "ceiling_plaster")
	_box(w, Vector3(0.1, 2.6, 6), Vector3(-3.05, 1.3, 0), "wall_wallpaper_a")
	_box(w, Vector3(0.1, 2.6, 6), Vector3(3.05, 1.3, 0), "wall_plaster")
	_box(w, Vector3(2.3, 2.6, 0.1), Vector3(-1.85, 1.3, -3.05), "wall_wallpaper_a")
	_box(w, Vector3(2.3, 2.6, 0.1), Vector3(1.85, 1.3, -3.05), "wall_wallpaper_a")
	# Corridor 1.4 m wide, 24 m long, beyond the back wall.
	_box(w, Vector3(1.4, 0.1, 24), Vector3(0, -0.05, -15), "floor_wood")
	_box(w, Vector3(0.1, 2.6, 24), Vector3(-0.75, 1.3, -15), "wall_wallpaper_a_hall")
	_box(w, Vector3(0.1, 2.6, 24), Vector3(0.75, 1.3, -15), "wall_wallpaper_a_hall")
	for i: int in 6:
		_box(w, Vector3(0.9, 2.0, 0.05), Vector3(0, 1.0, -6.0 - i * 4.0), "door_panel")
		w.get_child(w.get_child_count() - 1).position.x = -0.7 + 0.01 if i % 2 == 0 else 0.7 - 0.01
		w.get_child(w.get_child_count() - 1).rotation.y = PI * 0.5
	# T3 targets facing the camera: plaster panel 3 m, doors 12 m and 18 m from z = -3.5.
	_panel = _box(w, Vector3(0.5, 0.6, 0.05), Vector3(0.0, 1.3, -6.5), "wall_plaster")
	_box(w, Vector3(0.6, 2.0, 0.05), Vector3(-0.35, 1.0, -15.5), "door_panel")
	_box(w, Vector3(0.6, 2.0, 0.05), Vector3(0.35, 1.0, -21.5), "door_panel")
	# Props in the room.
	_box(w, Vector3(1.2, 0.75, 0.7), Vector3(-1.6, 0.375, -1.8), "furniture_wood")
	_box(w, Vector3(0.9, 2.0, 0.6), Vector3(2.4, 1.0, -2.0), "closet_slats")
	_box(w, Vector3(0.6, 0.85, 0.6), Vector3(2.5, 0.425, 1.6), "appliance_white")
	_box(w, Vector3(0.8, 1.8, 0.3), Vector3(-2.8, 0.9, 0.6), "books", 90.0)
	_box(w, Vector3(0.3, 0.3, 0.3), Vector3(-1.4, 0.9, -1.7), "piggy_bank", 20.0)
	_box(w, Vector3(0.15, 0.04, 0.08), Vector3(-1.9, 0.77, -1.6), "pickup_atlas", 30.0)
	_quad(w, Vector2(1.2, 1.2), Vector3(0.6, 0.004, -0.6), "debris_plaster", Vector3(-90, 0, 0))
	_quad(w, Vector2(1.2, 1.2), Vector3(-0.8, 0.004, 0.8), "debris_glass", Vector3(-90, 0, 0))
	_quad(w, Vector2(0.9, 0.9), Vector3(-2.99, 2.1, -2.4), "cobweb", Vector3(0, 90, 0))
	_quad(w, Vector2(0.64, 0.48), Vector3(-2.99, 1.5, -1.0), "crayon_drawing", Vector3(0, 90, 0))
	_quad(w, Vector2(0.8, 0.8), Vector3(2.99, 1.5, 0.2), "window_glass", Vector3(0, -90, 0))
	_quad(w, Vector2(0.6, 0.6), Vector3(2.995, 1.5, 0.2), "flat_night", Vector3(0, -90, 0))
	var bulb: MeshInstance3D = MeshInstance3D.new()
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = 0.05
	sm.height = 0.1
	sm.radial_segments = 6
	sm.rings = 3
	bulb.mesh = sm
	bulb.material_override = _mat("flat_bulb_on")
	bulb.position = Vector3(0, 2.3, 0)
	w.add_child(bulb)
	# A material wall for the flood shot: a row of 0.8 m cubes along x 3.5 .. 8.5 (outside the room).
	var ids: PackedStringArray = [
		"wall_brick",
		"floor_tile",
		"rug_pattern",
		"wall_wallpaper_b",
		"metal_locker",
		"fabric_sofa",
		"door_front",
		"kitchen_cabinet",
		"wood_board",
		"metal_rust",
		"stalker_face",
		"stalker_skin",
	]
	for i: int in ids.size():
		_box(
			w,
			Vector3(0.8, 0.8, 0.8),
			Vector3(3.6 + (i % 6) * 0.95, 0.5 + (i / 6) * 0.95, -0.6),
			ids[i]
		)
	var flood2: OmniLight3D = OmniLight3D.new()
	flood2.light_color = Color("fff1d0")
	flood2.light_energy = 2.0
	flood2.omni_range = 6.0
	flood2.position = Vector3(4.5, -0.8, 1.0)  # (6.0, 1.5, 1.5) in the world
	_flood.add_child(flood2)


func _build_all_materials(w: Node3D) -> void:
	var files: PackedStringArray = DirAccess.get_files_at("res://assets/materials")
	var ids: PackedStringArray = []
	for f: String in files:
		if f.ends_with(".tres") and f != "post_retro.tres":
			ids.append(f.get_basename())
	ids.sort()
	for i: int in ids.size():
		var col: int = i % 12
		var row: int = i / 12
		_box(w, Vector3(0.4, 0.4, 0.4), Vector3(-17.5 - col * 0.45, 3.2 - row * 0.45, 16.0), ids[i])
	var light: OmniLight3D = OmniLight3D.new()
	light.light_color = Color("fff1d0")
	light.light_energy = 2.0
	light.omni_range = 8.0
	light.position = Vector3(-20.0, 1.6, 13.0)
	w.add_child(light)
	print("render_look: %d materials on cubes" % ids.size())
