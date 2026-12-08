extends SceneTree
## Software-render harness for package `ui` (not game content; tools/ has a .gdignore).
## Instances scenes/ui/hud.tscn (CanvasLayer 10) and scenes/ui/screens.tscn (CanvasLayer 20) over a
## mid-grey 3D background, drives Game / Inventory / a PlayerBase stand-in into each state and saves
## PNGs: the play layout with every button, the hiding layout, the HUD with a prompt, objective,
## thought, tutorial and a low battery, each screen (title, pause, options, note, note_03, death,
## escape), then the play layout again on an iPad-shaped 1920 x 1440 canvas.
## Run it like render_look.gd (README.md), with a 1920 x 1440 xvfb screen and --fixed-fps 60:
##   xvfb-run -a -s "-screen 0 1920x1440x24" godot --path projects/not-a-sound --rendering-driver vulkan
##     --rendering-method mobile --resolution 1920x1080 --audio-driver Dummy --fixed-fps 60
##     -s res://tools/render/render_ui.gd -- --out=<folder>
## Autoloads and class_name scripts are only touched at run time (untyped), as in render_player.gd.

const OUT_DEFAULT: String = "/tmp/ui_shots"
const HUD: String = "res://scenes/ui/hud.tscn"
const SCREENS: String = "res://scenes/ui/screens.tscn"
const STAND_IN: String = """extends PlayerBase
var stamina: float = 1.0
var battery: float = 1.0
var breath: float = 1.0
func get_stamina_ratio() -> float:
	return stamina
func get_battery_ratio() -> float:
	return battery
func get_breath_ratio() -> float:
	return breath
func get_interaction_target() -> Interactable:
	return null
"""
const TARGET: String = """extends Interactable
var prompt_id: StringName = &"open"
func get_prompt(_actor: PlayerBase) -> String:
	return GameText.get_text(GameText.PROMPTS, prompt_id)
"""

var _out: String = OUT_DEFAULT
var _frame: int = 0
var _step: int = -1
var _wait: int = 0
var _hud: Control
var _screens: Control
var _player: CharacterBody3D
var _target: Node3D
var _spot: Node3D
var _steps: Array[Callable] = []


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(_out)
	print("render_ui: adapter=", RenderingServer.get_video_adapter_name())
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1920, 1080)
	_steps = [
		_shot_play,
		_shot_hiding,
		_shot_hud_lines,
		_shot_title,
		_shot_pause,
		_shot_options,
		_shot_note,
		_shot_note_03,
		_shot_death,
		_shot_escape,
		_shot_ipad,
	]


func _process(_delta: float) -> bool:
	_frame += 1
	if _hud == null:
		_build()
		return false
	if _wait > 0:
		_wait -= 1
		if _wait == 0:
			_save("%02d_%s" % [_step + 1, _steps[_step].get_method().substr(6)])
		return false
	_step += 1
	if _step >= _steps.size():
		print("render_ui: done")
		return true
	_wait = int(_steps[_step].call())
	return false


func _g(name: String) -> Node:
	return root.get_node(NodePath("/root/" + name))


func _build() -> void:
	var cam: Camera3D = Camera3D.new()
	root.add_child(cam)
	cam.current = true
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.5, 0.5, 0.5)
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	_hud = _layer(HUD, 10)
	_screens = _layer(SCREENS, 20)
	var stand_in: GDScript = GDScript.new()
	stand_in.source_code = STAND_IN
	stand_in.reload()
	_player = CharacterBody3D.new()
	_player.set_script(stand_in)
	root.add_child(_player)
	var target_script: GDScript = GDScript.new()
	target_script.source_code = TARGET
	target_script.reload()
	_target = Node3D.new()
	_target.set_script(target_script)
	_target.set(&"interactable_type", &"door")
	root.add_child(_target)
	_spot = Node3D.new()
	_spot.set_script(load("res://scripts/core/hiding_spot_base.gd"))
	_spot.set(&"kind", "closet")
	_spot.set(&"instance_id", &"render_spot")
	root.add_child(_spot)


func _layer(path: String, index: int) -> Control:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = index
	root.add_child(layer)
	var node: Control = (load(path) as PackedScene).instantiate() as Control
	layer.add_child(node)
	return node


func _save(shot_name: String) -> void:
	var path: String = "%s/%s.png" % [_out, shot_name]
	root.get_texture().get_image().save_png(path)
	print("render_ui: saved ", path, " ", root.size)


func _play() -> void:
	var game: Node = _g("Game")
	if game.get(&"state") != &"playing":
		game.call(&"start_run")
		game.call(&"begin_play")


# ---- shots (each returns the frames to wait before the screenshot)


func _shot_play() -> int:
	_play()
	var inv: Node = _g("Inventory")
	inv.call(&"add_item", &"pistol")
	inv.call(&"add_item", &"ammo", 2)
	inv.call(&"add_item", &"battery", 2)
	inv.call(&"add_item", &"key_study")
	inv.call(&"add_item", &"crowbar")
	_player.call(&"set_magazine", 2)
	_player.call(&"set_flag", &"pistol_drawn", true)
	_player.call(&"set_flag", &"flashlight_on", true)
	_player.set(&"stamina", 0.6)
	_player.set(&"battery", 0.8)
	_player.emit_signal(&"interaction_target_changed", _target)
	return 150


func _shot_hiding() -> int:
	_player.emit_signal(&"interaction_target_changed", null)
	_player.call(&"set_flag", &"pistol_drawn", false)
	_player.call(&"set_flag", &"flashlight_on", false)
	_player.call(&"enter_hiding", _spot)
	_player.set(&"breath", 0.6)
	_player.call(&"set_flag", &"holding_breath", true)
	return 60


func _shot_hud_lines() -> int:
	_player.call(&"set_flag", &"holding_breath", false)
	_player.call(&"exit_hiding")
	_player.set(&"battery", 0.15)
	_player.call(&"set_flag", &"flashlight_on", true)
	_target.set(&"prompt_id", &"pry")
	_target.set(&"interactable_type", &"front_door")
	_player.emit_signal(&"interaction_target_changed", _target)
	var game: Node = _g("Game")
	game.call(&"show_objective", &"obj_chain")
	game.call(&"show_thought", &"think_boards")
	game.emit_signal(&"tutorial_requested", &"render_tut", "Tap: open. Hold: open quietly")
	return 65


func _shot_title() -> int:
	_player.emit_signal(&"interaction_target_changed", null)
	_g("Game").call(&"go_to_title")
	_screens.set(&"_title_waiting", false)
	_screens.call(&"fade_cover", 0.0, 0.3)
	return 60


func _shot_pause() -> int:
	_play()
	_g("Game").call(&"pause")
	return 40


func _shot_options() -> int:
	_screens.get_node(^"Pause").emit_signal(&"options_requested")
	return 30


func _shot_note() -> int:
	_screens.get_node(^"Options").call(&"_on_back_pressed")
	_g("Game").call(&"resume")
	_g("Game").call(&"open_note", &"note_02")
	return 40


func _shot_note_03() -> int:
	_g("Game").call(&"close_note")
	_g("Game").call(&"open_note", &"note_03")
	return 40


func _shot_death() -> int:
	_g("Game").call(&"close_note")
	_g("Game").set(&"run_time_s", 402.0)
	_g("Game").call(&"kill_player", &"saw_light")
	return 290


func _shot_escape() -> int:
	_play()
	_g("Game").set(&"run_time_s", 611.0)
	_g("Game").call(&"escape")
	return 380


func _shot_ipad() -> int:
	_play()
	root.size = Vector2i(1920, 1440)
	_player.call(&"set_flag", &"pistol_drawn", true)
	_player.call(&"set_flag", &"flashlight_on", true)
	_player.set(&"battery", 0.8)
	_target.set(&"prompt_id", &"open")
	_target.set(&"interactable_type", &"door")
	_player.emit_signal(&"interaction_target_changed", _target)
	return 90
