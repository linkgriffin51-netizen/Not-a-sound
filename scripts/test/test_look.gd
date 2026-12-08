extends TestCase
## Package `look` acceptance (tech.md 10.9): textures, materials, shaders, uniforms, effect scenes, budget.
## Headless: godot --headless --fixed-fps 60 --path projects/not-a-sound res://scenes/test/test_look.tscn
## A broken shader prints SHADER ERROR while its material sits on the visible boxes (check 5); the run
## fails on that string. Not headless, TestCase runs the scene as a sandbox and run() is not called.

const BUILDER: GDScript = preload("res://scripts/tools/build_textures.gd")
const SHADER_DIR: String = "res://assets/shaders/"
const MATERIAL_DIR: String = "res://assets/materials/"
const SHADERS: Array[String] = [
	"psx_lit", "psx_lit_double", "psx_lit_blend", "psx_unlit", "psx_unlit_blend", "psx_unlit_add"
]
const SURFACE_UNIFORMS: Array[String] = [
	"albedo_texture",
	"tint",
	"uv_mode",
	"tiles_per_metre",
	"grime_amount",
	"grime_range",
	"alpha_cut",
	"snap_rows",
	"min_light",
]
## level_art.md B1.2: name:WxH (55).
const WORLD_TEXTURES: Array[String] = [
	"floor_wood:64x64",
	"floor_wood_creaky:64x64",
	"floor_tile:64x64",
	"floor_carpet:64x64",
	"rug_pattern:64x64",
	"floor_concrete:64x64",
	"stairs_wood:64x32",
	"wall_plaster:64x64",
	"wall_wallpaper_a:64x64",
	"wall_wallpaper_b:64x64",
	"wall_tile:64x64",
	"wall_brick:64x64",
	"wall_wood_panel:64x64",
	"ceiling_plaster:64x64",
	"ceiling_lath:32x32",
	"ceiling_joists:64x64",
	"trim_wood:32x32",
	"door_panel:32x64",
	"door_cellar:64x64",
	"door_front:32x64",
	"wood_board:64x16",
	"closet_slats:32x64",
	"metal_locker:32x64",
	"metal_rust:32x32",
	"appliance_white:32x32",
	"kitchen_cabinet:32x32",
	"fabric_bed:32x32",
	"fabric_blanket:32x32",
	"fabric_sofa:32x32",
	"fabric_curtain:32x32",
	"books:64x32",
	"label_tins:32x32",
	"tool_wall:64x32",
	"picture_frames:64x64",
	"mirror_cracked:32x32",
	"crayon_drawing:64x48",
	"paper_note:32x32",
	"piggy_bank:32x32",
	"furnace_grate:32x32",
	"light_switch:16x16",
	"window_glass:32x32",
	"backdrop_yard:64x48",
	"backdrop_road:128x64",
	"rain_streak:16x64",
	"decal_atlas:128x64",
	"cobweb:32x32",
	"debris_glass:64x64",
	"debris_plaster:64x64",
	"debris_splinters:64x64",
	"pickup_atlas:32x32",
	"stalker_skin:32x32",
	"stalker_face:32x32",
	"viewmodel_atlas:64x32",
	"muzzle_flash:32x32",
	"flashlight_cookie:64x64"
]
## level_art.md B6.7 (23).
const ICONS: Array[String] = [
	"hand",
	"door",
	"page",
	"hide",
	"fire",
	"reload",
	"crouch",
	"sprint",
	"flashlight",
	"pistol",
	"pause",
	"peek",
	"breath",
	"exit",
	"headphones",
	"key_study",
	"key_front_door",
	"crowbar"
]
const OVERLAYS: Array[String] = [
	"ui_vignette:320x180",
	"ui_paper:96x96",
	"ui_slats_closet:320x180",
	"ui_slats_locker:320x180",
	"ui_underbed:320x180"
]
## level_art.md B1.3 (85).
const MATERIALS: Array[String] = [
	"floor_wood",
	"floor_wood_study",
	"floor_wood_porch",
	"floor_wood_creaky",
	"stairs_wood",
	"floor_tile",
	"floor_tile_utility",
	"floor_tile_bathroom",
	"floor_carpet_child",
	"rug_pattern",
	"rug_pattern_master",
	"floor_concrete",
	"wall_plaster",
	"wall_plaster_utility",
	"wall_plaster_study",
	"wall_wallpaper_a",
	"wall_wallpaper_a_hall",
	"wall_wallpaper_b",
	"wall_wallpaper_b_master",
	"wall_tile",
	"wall_brick",
	"brick_plain",
	"wall_wood_panel",
	"ceiling_plaster",
	"ceiling_plaster_dark",
	"ceiling_lath",
	"ceiling_joists",
	"trim_wood",
	"furniture_wood",
	"door_panel",
	"door_panel_study",
	"door_cellar",
	"door_front",
	"wood_board",
	"wood_board_black",
	"closet_slats",
	"closet_body",
	"metal_locker",
	"metal_rust",
	"appliance_white",
	"kitchen_cabinet",
	"light_switch",
	"fabric_bed",
	"nest_rags",
	"fabric_blanket_child",
	"fabric_blanket_master",
	"fabric_oilcloth",
	"fabric_sofa",
	"fabric_leather",
	"fabric_curtain",
	"books",
	"label_tins",
	"tool_wall",
	"picture_frames",
	"mirror_cracked",
	"crayon_drawing",
	"paper_note",
	"piggy_bank",
	"furnace_grate",
	"window_glass",
	"rain_streak",
	"backdrop_yard",
	"backdrop_road",
	"decal_atlas",
	"cobweb",
	"debris_glass",
	"debris_plaster",
	"debris_splinters",
	"pickup_atlas",
	"stalker_skin",
	"stalker_skin_pale",
	"stalker_face",
	"viewmodel_atlas",
	"viewmodel_atlas_world",
	"muzzle_flash",
	"flat_ink",
	"flat_night",
	"flat_soot",
	"flat_bulb_on",
	"flat_bulb_off",
	"flat_light_strip",
	"flat_lens_on",
	"flat_green",
	"flat_speck",
	"flat_spill"
]
## The flag table of tech.md section 8 applied to B1.3: every material not listed here is psx_lit.
const NOT_LIT: Dictionary = {
	"psx_lit_double":
	["closet_body", "metal_locker", "fabric_curtain", "paper_note", "cobweb", "flat_green"],
	"psx_lit_blend": ["window_glass"],
	"psx_unlit":
	[
		"furnace_grate",
		"backdrop_yard",
		"backdrop_road",
		"flat_ink",
		"flat_night",
		"flat_bulb_on",
		"flat_lens_on",
		"flat_speck"
	],
	"psx_unlit_blend": ["rain_streak", "flat_light_strip", "flat_spill"],
	"psx_unlit_add": ["muzzle_flash"],
}
## tech.md 5.9: scene -> [amount min, amount max, lifetime, one_shot, material].
const EFFECTS: Dictionary = {
	"bulb_specks": [6, 6, 0.5, true, "flat_speck"],
	"ceiling_dust": [4, 6, 0.8, true, "flat_speck"],
	"splinter_burst": [12, 12, 0.4, true, "flat_speck"],
	"bank_shards": [8, 8, 0.3, true, "flat_speck"],
	"board_dust": [8, 8, 0.2, true, "flat_speck"],
	"casing_speck": [1, 1, 0.3, true, "flat_speck"],
	"impact_specks": [4, 4, -1.0, true, "flat_speck"],
	"beam_dust": [12, 12, -1.0, false, "flat_speck"],
	"rain": [40, 40, 3.0 / 9.0, false, "rain_streak"],
}

var _stage: Node3D = null


func run() -> bool:
	_stage = Node3D.new()
	_stage.name = "Stage"
	add_child(_stage)
	_check_generator()
	_check_texture_files()
	_check_materials()
	_check_uniforms()
	await _check_on_screen()
	await _check_effects()
	return true


## 1 + 2: the generator's in-memory output equals the PNGs on disk (it is deterministic: one seeded
## RNG per texture); sizes match level_art's tables.
func _check_generator() -> void:
	var builder: Node = BUILDER.new()
	var jobs: Array[Array] = builder.call(&"get_jobs")
	check_eq(jobs.size(), 78, "generator: 78 textures")
	for job: Array in jobs:
		var path: String = "%s%s.png" % [job[0], job[1]]
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = String(job[1]).hash()
		var img: Image = (job[3] as Object).call(job[1], rng)
		if img.detect_alpha() == Image.ALPHA_NONE:
			img.convert(Image.FORMAT_RGB8)
		var disk: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
		var same: bool = disk != null and disk.get_size() == img.get_size()
		same = same and disk.get_format() == img.get_format() and disk.get_data() == img.get_data()
		check(same, "generator: %s on disk equals a fresh run" % path)
	builder.free()


func _check_texture_files() -> void:
	var expected: Dictionary = {}
	for entry: String in WORLD_TEXTURES:
		expected["res://assets/textures/%s.png" % entry.get_slice(":", 0)] = entry.get_slice(":", 1)
	for icon: String in ICONS:
		expected["res://assets/ui/icons/ui_icon_%s.png" % icon] = "64x64"
	for entry: String in OVERLAYS:
		expected["res://assets/ui/overlays/%s.png" % entry.get_slice(":", 0)] = entry.get_slice(
			":", 1
		)
	check_eq(expected.size(), 78, "texture list: 55 world + 23 UI")
	var on_disk: int = 0
	for dir: String in [
		"res://assets/textures/", "res://assets/ui/icons/", "res://assets/ui/overlays/"
	]:
		for file: String in DirAccess.get_files_at(dir):
			if file.ends_with(".png"):
				on_disk += 1
	check(on_disk <= 80, "budget: %d PNG files (<= 80)" % on_disk)
	check_eq(on_disk, 78, "exactly the 78 PNGs of level_art")
	var decoded: int = 0
	for path: String in expected:
		var tex: Texture2D = load(path) as Texture2D
		if tex == null:
			check(false, "texture loads: %s" % path)
			continue
		var img: Image = tex.get_image()
		var size: String = "%dx%d" % [img.get_width(), img.get_height()]
		check_eq(size, expected[path], "size of %s" % path)
		check(img.get_width() <= 128 or path.contains("/ui/"), "%s at most 128 px" % path)
		check(not img.has_mipmaps(), "%s has no mipmaps" % path)
		check(not img.is_compressed(), "%s is not compressed" % path)
		decoded += img.get_data_size()
	check(decoded < 4 * 1024 * 1024, "budget: decoded textures %d bytes (< 4 MB)" % decoded)


## 4: every material loads as a ShaderMaterial on the right shader; spot checks.
func _check_materials() -> void:
	for id: String in MATERIALS:
		var mat: ShaderMaterial = load(MATERIAL_DIR + id + ".tres") as ShaderMaterial
		if mat == null or mat.shader == null:
			check(false, "material %s loads as a ShaderMaterial" % id)
			continue
		check_eq(
			mat.shader.resource_path,
			SHADER_DIR + _expected_shader(id) + ".gdshader",
			"shader of %s" % id
		)
	var files: int = 0
	for file: String in DirAccess.get_files_at(MATERIAL_DIR):
		if file.ends_with(".tres") and file != "post_retro.tres":
			files += 1
	check_eq(files, 85, "85 material files besides post_retro")
	_check_param("floor_wood_study", &"tint", Color(0.8, 0.8, 0.8, 1.0))
	_check_param("wall_brick", &"grime_amount", 0.35)
	_check_param("wall_brick", &"grime_range", Vector2(-2.6, -0.4))
	_check_param("wall_plaster", &"grime_range", Vector2(0.0, 2.6))
	_check_param("debris_glass", &"alpha_cut", 0.5)
	_check_param("viewmodel_atlas", &"snap_rows", 360.0)
	_check_param("viewmodel_atlas", &"min_light", 0.06)
	_check_param("flat_lens_on", &"snap_rows", 360.0)
	_check_param("flat_night", &"tint", Color("0e131a"))
	_check_param("wall_wood_panel", &"tiles_per_metre", 1.0)
	_check_param("floor_wood", &"uv_mode", 1)
	var night: ShaderMaterial = load(MATERIAL_DIR + "flat_night.tres") as ShaderMaterial
	check(night.get_shader_parameter(&"albedo_texture") == null, "flat_night has no texture")
	var post: ShaderMaterial = load(Main.POST_MATERIAL) as ShaderMaterial
	check(post != null and post.shader.get_mode() == Shader.MODE_CANVAS_ITEM, "post_retro material")


func _expected_shader(id: String) -> String:
	for shader: String in NOT_LIT:
		if (NOT_LIT[shader] as Array).has(id):
			return shader
	return "psx_lit"


func _check_param(id: String, param: StringName, expected: Variant) -> void:
	var mat: ShaderMaterial = load(MATERIAL_DIR + id + ".tres") as ShaderMaterial
	var value: Variant = mat.get_shader_parameter(param) if mat != null else null
	if expected is Color and value is Color:
		var c: Color = value
		check(c.is_equal_approx(expected), "%s %s (got %s)" % [id, param, c])
	elif expected is Vector2 and value is Vector2:
		check((value as Vector2).is_equal_approx(expected), "%s %s (got %s)" % [id, param, value])
	else:
		check_eq(value, expected, "%s %s" % [id, param])


## 6: uniform names.
func _check_uniforms() -> void:
	var post: Shader = load(SHADER_DIR + "post_retro.gdshader") as Shader
	check_eq(_uniform_names(post), ["color_levels", "dither_strength"], "post_retro uniforms")
	for name_id: String in SHADERS:
		var shader: Shader = load(SHADER_DIR + name_id + ".gdshader") as Shader
		check_eq(_uniform_names(shader), SURFACE_UNIFORMS, "%s uniforms" % name_id)
		check_eq(shader.get_mode(), Shader.MODE_SPATIAL, "%s is spatial" % name_id)


func _uniform_names(shader: Shader) -> Array[String]:
	var names: Array[String] = []
	for entry: Dictionary in RenderingServer.get_shader_parameter_list(shader.get_rid()):
		names.append(String(entry["name"]))
	return names


## 5: every shader, then every material, on a visible box (post shader on a ColorRect) for two frames.
func _check_on_screen() -> void:
	var camera: Camera3D = Camera3D.new()
	camera.position = Vector3(0, 2, 14)
	_stage.add_child(camera)
	var light: OmniLight3D = OmniLight3D.new()
	light.position = Vector3(0, 4, 6)
	light.omni_range = 30.0
	_stage.add_child(light)
	var boxes: Array[MeshInstance3D] = []
	for name_id: String in SHADERS:
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = load(SHADER_DIR + name_id + ".gdshader") as Shader
		boxes.append(_add_box(mat, boxes.size()))
	var rect: ColorRect = ColorRect.new()
	rect.size = Vector2(64, 64)
	rect.material = load(Main.POST_MATERIAL) as Material
	add_child(rect)
	await wait_frames(2)
	for id: String in MATERIALS:
		boxes.append(_add_box(load(MATERIAL_DIR + id + ".tres") as Material, boxes.size()))
	var probe: MeshInstance3D = boxes[boxes.size() - 1]
	probe.set_instance_shader_parameter(&"uv_rect", Vector4(0.5, 0.0, 0.5, 1.0))
	var rect_value: Variant = probe.get_instance_shader_parameter(&"uv_rect")
	check(
		(
			rect_value is Vector4
			and (rect_value as Vector4).is_equal_approx(Vector4(0.5, 0.0, 0.5, 1.0))
		),
		"uv_rect settable"
	)
	await wait_frames(2)
	check_eq(boxes.size(), SHADERS.size() + MATERIALS.size(), "every shader and material shown")


func _add_box(mat: Material, index: int) -> MeshInstance3D:
	var box: MeshInstance3D = MeshInstance3D.new()
	box.mesh = BoxMesh.new()
	box.material_override = mat
	box.position = Vector3((index % 13) * 1.2 - 7.2, (index / 13) * 1.2, 0.0)
	_stage.add_child(box)
	return box


## 7: effect scenes.
func _check_effects() -> void:
	for fx_id: String in EFFECTS:
		var spec: Array = EFFECTS[fx_id]
		var scene: PackedScene = load("res://scenes/fx/%s.tscn" % fx_id) as PackedScene
		if scene == null:
			check(false, "effect %s loads" % fx_id)
			continue
		var fx: FxBurst = scene.instantiate() as FxBurst
		if fx == null:
			check(false, "effect %s root is an FxBurst" % fx_id)
			continue
		_stage.add_child(fx)
		var mesh: Mesh = fx.mesh
		var mat: Material = mesh.surface_get_material(0) if mesh != null else null
		var mat_path: String = mat.resource_path if mat != null else ""
		check_eq(mat_path, MATERIAL_DIR + spec[4] + ".tres", "%s material" % fx_id)
		check(fx.amount >= spec[0] and fx.amount <= spec[1], "%s amount %d" % [fx_id, fx.amount])
		if spec[2] > 0.0:
			check_near(fx.lifetime, spec[2], 0.001, "%s lifetime" % fx_id)
		check_eq(fx.one_shot, spec[3], "%s one_shot" % fx_id)
		if fx.one_shot:
			check(not fx.emitting, "%s is not emitting at start" % fx_id)
			fx.play()
			check(fx.emitting, "%s emits after play()" % fx_id)
	await wait_frames(2)
