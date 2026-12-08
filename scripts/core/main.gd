class_name Main
extends Node
## Root scene (tech.md 3.10): sizes the low-resolution world view in whole device pixels, sets the look
## globals, and loads / reloads the level on Game.title_requested and Game.run_requested.

const LEVEL_SCENE: String = "res://scenes/level/house.tscn"
const HUD_SCENE: String = "res://scenes/ui/hud.tscn"
const SCREENS_SCENE: String = "res://scenes/ui/screens.tscn"
const POST_MATERIAL: String = "res://assets/materials/post_retro.tres"

var _pixel_scale: int = 1
var _level: Node = null
var _load_serial: int = 0
var _post_applied: bool = false
var _warned: Dictionary = {}
## The values last given to RenderingServer.global_shader_parameter_set (headless has no renderer to
## read them back from; test_foundation reads this).
var _last_globals: Dictionary = {}

@onready var _world_view: SubViewportContainer = $WorldView
@onready var _world_viewport: SubViewport = $WorldView/WorldViewport
@onready var _hud_layer: CanvasLayer = $HudLayer
@onready var _screen_layer: CanvasLayer = $ScreenLayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.title_requested.connect(_on_title_requested)
	Game.run_requested.connect(_on_run_requested)
	get_window().size_changed.connect(apply_look)
	apply_look()
	_add_ui(_hud_layer, HUD_SCENE, "HUD")
	_add_ui(_screen_layer, SCREENS_SCENE, "screens")
	await Sfx.preload_all()
	Game.go_to_title()


func get_world_viewport() -> SubViewport:
	return _world_viewport


func get_level() -> Node:
	if _level != null and not is_instance_valid(_level):
		_level = null
	return _level


## Device pixels per world pixel.
func get_pixel_scale() -> int:
	return _pixel_scale


## Re-reads LookSettings: sizes the view, sets the shader globals and the post uniforms.
func apply_look() -> void:
	var look: LookSettings = LookSettings.get_default()
	var window_px: Vector2i = get_window().size
	var rows: int = maxi(look.target_rows, 1)
	_pixel_scale = maxi(1, roundi(float(window_px.y) / rows))
	var n: int = _pixel_scale
	_world_viewport.size = Vector2i(ceili(window_px.x / float(n)), ceili(window_px.y / float(n)))
	var visible_width: float = get_viewport().get_visible_rect().size.x
	var canvas_scale: float = float(window_px.x) / visible_width if visible_width > 0.0 else 1.0
	_world_view.position = Vector2.ZERO
	_world_view.size = Vector2(_world_viewport.size)
	_world_view.scale = Vector2.ONE * (n / canvas_scale)
	RenderingServer.global_shader_parameter_set(&"psx_snap_rows", look.snap_rows)
	RenderingServer.global_shader_parameter_set(&"psx_affine_amount", look.affine_amount)
	_last_globals = {&"psx_snap_rows": look.snap_rows, &"psx_affine_amount": look.affine_amount}
	_apply_post(look)


func _apply_post(look: LookSettings) -> void:
	if not ResourceLoader.exists(POST_MATERIAL):
		_warn_once(
			"post", "Main: %s does not exist yet; the world view has no post shader" % POST_MATERIAL
		)
		return
	if not _post_applied:
		_world_view.material = load(POST_MATERIAL) as Material
		_post_applied = true
	var post: ShaderMaterial = _world_view.material as ShaderMaterial
	if post != null:
		post.set_shader_parameter(&"color_levels", look.color_levels)
		post.set_shader_parameter(&"dither_strength", 1.0 if look.dither_enabled else 0.0)


func _add_ui(layer: CanvasLayer, path: String, label: String) -> void:
	if layer.get_child_count() > 0:
		return
	if not ResourceLoader.exists(path):
		_warn_once(label, "Main: %s does not exist yet; running without the %s" % [path, label])
		return
	var scene: PackedScene = load(path) as PackedScene
	if scene != null:
		layer.add_child(scene.instantiate())


func _on_title_requested() -> void:
	_load_level(false)


func _on_run_requested() -> void:
	_load_level(true)


## Waits one frame (the UI has drawn black), frees the old level, clears Level, instances the level
## into WorldViewport and waits for Level.level_ready; for a run then calls Game.begin_play().
func _load_level(for_run: bool) -> void:
	_load_serial += 1
	var serial: int = _load_serial
	await get_tree().process_frame
	if serial != _load_serial:
		return
	var old: Node = get_level()
	if old != null:
		_world_viewport.remove_child(old)
		old.queue_free()
	_level = null
	Level.clear()
	if not ResourceLoader.exists(LEVEL_SCENE):
		_warn_once("level", "Main: %s does not exist yet; no level is loaded" % LEVEL_SCENE)
		if for_run:
			Game.begin_play()
		return
	var scene: PackedScene = load(LEVEL_SCENE) as PackedScene
	if scene == null:
		push_error("Main: could not load %s" % LEVEL_SCENE)
		return
	_level = scene.instantiate()
	_world_viewport.add_child(_level)
	if not Level.is_ready:
		await Level.level_ready
	if serial != _load_serial:
		return
	if for_run:
		Game.begin_play()


func _warn_once(key: String, message: String) -> void:
	if _warned.has(key):
		return
	_warned[key] = true
	push_warning(message)
