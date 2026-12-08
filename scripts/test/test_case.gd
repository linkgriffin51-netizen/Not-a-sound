class_name TestCase
extends Node
## Headless assertion harness and phone sandbox (tech.md 3.11).
## Headless: sets the window to 1920 x 1080, awaits run(), prints `TEST PASS: <test_name>` or one
## `TEST FAIL: <label>` line per failed check, frees the scene and quits with 0 / 1. A watchdog fails
## the test after timeout_s * 60 physics frames. Not headless: run() is not called; the scene is an
## interactive sandbox (begin_test_run() and, if sandbox_hud, the touch HUD).

@export var test_name: String = ""
@export var timeout_s: float = 30.0  # game seconds = physics frames / 60, not wall-clock
@export var sandbox_hud: bool = true  # not headless: add the touch HUD so the phone can drive it

var _failures: PackedStringArray = PackedStringArray()
var _checks: int = 0
var _frames: int = 0
var _finished: bool = false


func _ready() -> void:
	if test_name == "":
		test_name = name
	if not is_headless():
		_start_sandbox()
		return
	get_window().size = Vector2i(1920, 1080)
	get_tree().physics_frame.connect(_on_watchdog_frame)
	await get_tree().process_frame
	await run()
	await _finish()


## Override; a coroutine; call the checks.
func run() -> void:
	pass


func check(condition: bool, label: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(label)


func check_eq(actual: Variant, expected: Variant, label: String) -> void:
	_checks += 1
	if not _values_equal(actual, expected):
		_failures.append("%s (got %s, expected %s)" % [label, str(actual), str(expected)])


func check_near(actual: float, expected: float, tolerance: float, label: String) -> void:
	_checks += 1
	if absf(actual - expected) > tolerance:
		_failures.append("%s (got %s, expected %s +/- %s)" % [label, actual, expected, tolerance])


## Coroutine; counts physics frames (exact with --fixed-fps 60).
func wait_s(seconds: float) -> void:
	await wait_frames(maxi(roundi(seconds * Engine.physics_ticks_per_second), 0))


## Coroutine; physics frames. Counts also while the tree is paused.
func wait_frames(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


## Game.start_run() + Game.begin_play().
func begin_test_run() -> void:
	Game.start_run()
	Game.begin_play()


func is_headless() -> bool:
	return DisplayServer.get_name() == "headless"


func _values_equal(actual: Variant, expected: Variant) -> bool:
	var numeric: Array[int] = [TYPE_INT, TYPE_FLOAT]
	if numeric.has(typeof(actual)) and numeric.has(typeof(expected)):
		return is_equal_approx(float(actual), float(expected))
	var stringy: Array[int] = [TYPE_STRING, TYPE_STRING_NAME]
	if stringy.has(typeof(actual)) and stringy.has(typeof(expected)):
		return String(actual) == String(expected)
	if typeof(actual) != typeof(expected):
		return false
	return actual == expected


func _on_watchdog_frame() -> void:
	if _finished:
		return
	_frames += 1
	if _frames > roundi(timeout_s * Engine.physics_ticks_per_second):
		_failures.append(
			"watchdog: test did not finish within %s s (%d frames)" % [timeout_s, _frames]
		)
		_finish()


func _finish() -> void:
	if _finished:
		return
	_finished = true
	if _failures.is_empty():
		print("TEST PASS: %s (%d checks)" % [test_name, _checks])
	else:
		for label: String in _failures:
			print("TEST FAIL: %s" % label)
	get_tree().paused = false
	for child: Node in get_children():
		child.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().quit(0 if _failures.is_empty() else 1)


func _start_sandbox() -> void:
	begin_test_run()
	if not sandbox_hud or not ResourceLoader.exists(Main.HUD_SCENE):
		return
	var scene: PackedScene = load(Main.HUD_SCENE) as PackedScene
	if scene == null:
		return
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "SandboxHud"
	layer.layer = 10
	add_child(layer)
	layer.add_child(scene.instantiate())
