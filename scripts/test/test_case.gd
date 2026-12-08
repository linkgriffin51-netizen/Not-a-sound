class_name TestCase
extends Node
## Headless assertion harness and phone sandbox (tech.md 3.11).
## Headless: sets the window to 1920 x 1080, awaits run(), frees the test scene, then prints
## `TEST PASS: <test_name> (<n> checks)` or one `TEST FAIL: <label>` line per failed check and quits with
## 0 / 1. A watchdog fails the test after timeout_s * 60 physics frames. Not headless: run() is not
## called; the scene is an interactive sandbox (begin_test_run() and, if sandbox_hud, the touch HUD).
##
## A script error does not stop a GDScript test: the function it happens in is abandoned (it returns the
## default of its return type) and its caller carries on, so checks are silently skipped. Two guards make
## such a run fail:
## 1. run() returns bool and its last statement is `return true`. A script error inside run() itself
##    makes it return false -> "TEST FAIL: run() did not reach its end".
## 2. Before printing the result the harness reads this run's engine log (user://logs/godot.log, or the
##    --log-file path) and fails on every line holding a failure string of tech.md 3.11 (SCRIPT ERROR,
##    ERROR:, Parse Error, SHADER ERROR). That catches errors in awaited helpers, in the test's part-two
##    scripts and in game code the test drives, which guard 1 cannot see. If the log cannot be read the
##    test fails too: a run whose errors cannot be seen never passes.
## Self-test of the harness: scenes/test/selftest/ (run by tools/run_tests.sh, never a real test).

## The failure strings of tech.md 3.11 / tools/run_tests.sh.
const FAILURE_MARKERS: Array[String] = ["SCRIPT ERROR", "ERROR:", "Parse Error", "SHADER ERROR"]
## Failure lines quoted from the log; the rest are counted.
const MAX_LOG_LINES: int = 8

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
	var reached_end: bool = await run()
	if not reached_end and not _finished:
		_failures.append("run() did not reach its end: a script error stopped it part-way")
	await _finish()


## Override; a coroutine; call the checks. The last statement must be `return true`: a script error in
## run() makes it return false instead, which fails the test.
func run() -> bool:
	return true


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


## The failure lines of this run's engine log so far (guard 2). null when the log cannot be read.
func read_log_failures() -> Variant:
	var path: String = _log_path()
	var file: FileAccess = FileAccess.open(path, FileAccess.READ) if path != "" else null
	if file == null:
		return null
	var found: PackedStringArray = PackedStringArray()
	var lines: PackedStringArray = file.get_as_text().split("\n")
	for i: int in lines.size():
		for marker: String in FAILURE_MARKERS:
			if lines[i].contains(marker):
				var where: String = lines[i + 1].strip_edges() if i + 1 < lines.size() else ""
				var suffix: String = " (%s)" % where if where.begins_with("at:") else ""
				found.append(lines[i].strip_edges() + suffix)
				break
	return found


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
	get_tree().paused = false
	for child: Node in get_children():
		child.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	_check_log()
	if _failures.is_empty():
		print("TEST PASS: %s (%d checks)" % [test_name, _checks])
	else:
		for label: String in _failures:
			print("TEST FAIL: %s" % label)
	get_tree().quit(0 if _failures.is_empty() else 1)


func _check_log() -> void:
	var found: Variant = read_log_failures()
	if found == null:
		_failures.append(
			"harness: cannot read the engine log '%s' to look for errors" % _log_path()
		)
		return
	var lines: PackedStringArray = found
	for i: int in mini(lines.size(), MAX_LOG_LINES):
		_failures.append("the log holds an error: %s" % lines[i])
	if lines.size() > MAX_LOG_LINES:
		_failures.append("... and %d more error lines in the log" % (lines.size() - MAX_LOG_LINES))


func _log_path() -> String:
	var args: PackedStringArray = OS.get_cmdline_args()
	var at: int = args.find("--log-file")
	if at >= 0 and at + 1 < args.size():
		return args[at + 1]
	return str(ProjectSettings.get_setting("debug/file_logging/log_path", "user://logs/godot.log"))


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
