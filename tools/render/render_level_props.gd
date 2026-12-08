extends SceneTree
## Software-render harness for the prop scenes of package `level` (not game content; tools/ has a
## .gdignore). Lines every scene of res://scenes/level/props/ up in rows in a lit test room, each with
## a small label and, at the start of each row, a 1.75 m reference box, and saves PNGs. Run it like
## render_look.gd (README.md), with
## `-s res://tools/render/render_level_props.gd -- --out=<folder>`.
## Each prop is turned so that its front (the side the player uses) faces the camera (+Z); a second
## shot of every row looks from behind and above.

const OUT_DEFAULT: String = "/tmp/level_props_shots"
const MAT: String = "res://assets/materials/%s.tres"
const DIR: String = "res://scenes/level/props/"
const W: int = 1280
const H: int = 720
const SETTLE_FRAMES: int = 90
const PER_ROW: int = 5
const GAP: float = 0.7
const ROW_STRIDE: float = 40.0
## Yaw that turns each prop's front toward +Z (see the front column of the props list).
const FRONT_YAW: Dictionary = {
	"washing_machine": 180.0,
	"utility_sink": 90.0,
	"kitchen_counter": 0.0,
	"stove": 0.0,
	"fridge": -90.0,
	"chair_wood": 180.0,
	"hutch": 90.0,
	"fireplace": -90.0,
	"sofa": 180.0,
	"side_table": 180.0,
	"armchair": 180.0,
	"tv_cabinet": 0.0,
	"bookcase": -90.0,
	"bath": 180.0,
	"toilet": 180.0,
	"basin": -90.0,
	"bed_child": 90.0,
	"dresser": 0.0,
	"toy_chest": 180.0,
	"rocking_horse": 180.0,
	"bed_master": 0.0,
	"nightstand": 0.0,
	"dressing_table": -90.0,
	"stool": 0.0,
	"rocking_chair": 180.0,
	"desk": 180.0,
	"bookshelves": 90.0,
	"filing_cabinet": 0.0,
	"armchair_leather": 180.0,
	"furnace": 90.0,
	"workbench": -90.0,
	"bulb_crate": 180.0,
	"coal_bin": 180.0,
	"crates": 0.0,
	"newspaper_bundles": 180.0,
}

var _out: String = OUT_DEFAULT
var _frame: int = 0
var _shot: int = 0
var _cam: Camera3D
var _world: Node3D
var _shots: Array[Dictionary] = []


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(_out)
	print("render_level_props: adapter=", RenderingServer.get_video_adapter_name())
	RenderingServer.global_shader_parameter_set(&"psx_snap_rows", 100000.0)
	RenderingServer.global_shader_parameter_set(&"psx_affine_amount", 0.0)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(W, H)


func _process(_delta: float) -> bool:
	_frame += 1
	if _world == null:
		_world = Node3D.new()
		root.add_child(_world)
		_build_env()
		_build_rows()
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
		_cam.look_at(s["look"], Vector3.UP)
		_frame = 0
		return false
	if _frame >= 4:
		var img: Image = root.get_texture().get_image()
		var path: String = "%s/%s.png" % [_out, s["name"]]
		img.save_png(path)
		print("render_level_props: saved ", path)
		_shot += 1
		_frame = 0
	return false


func _build_env() -> void:
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("101418")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("8090a0")
	env.ambient_light_energy = 0.4
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	_world.add_child(we)
	_cam = Camera3D.new()
	_cam.near = 0.05
	_cam.far = 80.0
	_world.add_child(_cam)
	_cam.current = true


func _mat(id: String) -> Material:
	return load(MAT % id) as Material


func _box(size: Vector3, pos: Vector3, mat_id: String) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var m: BoxMesh = BoxMesh.new()
	m.size = size
	mi.mesh = m
	mi.material_override = _mat(mat_id)
	mi.position = pos
	_world.add_child(mi)
	return mi


func _light(pos: Vector3, energy: float, range_m: float) -> void:
	var l: OmniLight3D = OmniLight3D.new()
	l.light_color = Color("fff1d0")
	l.light_energy = energy
	l.omni_range = range_m
	l.omni_attenuation = 0.8
	l.position = pos
	_world.add_child(l)


func _label(text: String, pos: Vector3) -> void:
	var lb: Label3D = Label3D.new()
	lb.text = text
	lb.pixel_size = 0.004
	lb.font_size = 40
	lb.outline_size = 8
	lb.modulate = Color("e8e4d8")
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.position = pos
	_world.add_child(lb)


func _build_rows() -> void:
	var ids: PackedStringArray = []
	for f: String in DirAccess.get_files_at(DIR):
		if f.ends_with(".tscn"):
			ids.append(f.get_basename())
	ids.sort()
	var rows: int = ceili(float(ids.size()) / PER_ROW)
	for r: int in rows:
		# Each row is its own small room, side by side along X, so no wall stands in another row's view.
		var o: Vector3 = Vector3(r * ROW_STRIDE, 0.0, 0.0)
		_box(Vector3(0.3, 1.75, 0.3), o + Vector3(0.0, 0.875, 0.0), "appliance_white")
		_label("1.75 m", o + Vector3(0.0, 2.0, 0.0))
		var cursor: float = 0.15 + GAP
		var row_ids: PackedStringArray = ids.slice(r * PER_ROW, mini((r + 1) * PER_ROW, ids.size()))
		for id: String in row_ids:
			var node: Node3D = (load(DIR + id + ".tscn") as PackedScene).instantiate() as Node3D
			node.rotation_degrees.y = float(FRONT_YAW.get(id, 0.0))
			_world.add_child(node)
			var bb: AABB = _mesh_aabb(node)
			node.position = o + Vector3(cursor - bb.position.x, 0.0, -bb.get_center().z)
			_label(id, o + Vector3(cursor + bb.size.x * 0.5, maxf(bb.end.y, 1.0) + 0.35, 0.3))
			cursor += bb.size.x + GAP
		var x1: float = cursor - GAP
		var centre: Vector3 = o + Vector3(x1 * 0.5, 0.0, 0.0)
		_box(Vector3(x1 + 4.0, 0.1, 14.0), centre + Vector3(0.0, -0.05, 3.0), "floor_wood")
		_box(Vector3(x1 + 4.0, 2.6, 0.2), centre + Vector3(0.0, 1.3, -2.0), "wall_wallpaper_a")
		for f: float in [0.1, 0.5, 0.9]:
			_light(o + Vector3(x1 * f, 2.4, 2.2), 1.6, 7.0)
		_light(centre + Vector3(0.0, 2.2, -1.5), 0.8, 8.0)
		# Fit the row: horizontal half-FOV at 60 degrees vertical and 16:9 is about 45.8 degrees.
		var dist: float = x1 * 0.5 / 1.03 + 1.8
		var look: Vector3 = centre + Vector3(0.0, 0.55, 0.0)
		_shots.append(
			{"name": "row%d_front" % (r + 1), "pos": look + Vector3(0.0, 0.9, dist), "look": look}
		)
		(
			_shots
			. append(
				{
					"name": "row%d_above" % (r + 1),
					"pos": look + Vector3(1.5, 3.2, dist * 0.8),
					"look": look + Vector3(0.0, -0.4, -0.3),
				}
			)
		)


func _mesh_aabb(node: Node3D) -> AABB:
	var out: AABB = AABB()
	var first: bool = true
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is MeshInstance3D:
			var mi: MeshInstance3D = n as MeshInstance3D
			var bb: AABB = mi.global_transform * mi.mesh.get_aabb()
			out = bb if first else out.merge(bb)
			first = false
	out.position -= node.global_position
	return out
