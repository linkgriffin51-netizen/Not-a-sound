class_name TextLines
extends Control
## Objective, thought and tutorial lines (brief 9.1, level_art B6.2). Texts arrive from Game's
## signals (GameText copy). Each line fades in and out over fade_s; objectives stay objective_s
## (obj_hide: 3 s), thoughts thought_s, a tutorial tutorial_s, and each tutorial id shows once.

@export var objective_s: float = 5.0
## Objective ids with their own time on screen (Game: obj_hide stays 3 s).
@export var objective_times: Dictionary = {&"obj_hide": 3.0}
@export var thought_s: float = 3.5
@export var tutorial_s: float = 4.0
## Tutorial pill at most this wide (level_art B6.2: 640 px); a longer text wraps.
@export var tutorial_max_px: float = 640.0
@export var fade_s: float = 0.3
@export var thought_alpha: float = 0.85

var _left_s: Dictionary = {}  # line node -> seconds of hold left
var _alpha: Dictionary = {}  # line node -> current alpha (0 - 1)
var _tutorials_seen: Dictionary = {}
## Tutorials asked for while another is up (Game.begin_play asks tut_move and tut_look together):
## each waits for the one before it, so none is lost.
var _tutorial_queue: Array[String] = []
var _base_offsets: Dictionary = {}

@onready var _objective: Label = $Objective
@onready var _thought: Label = $Thought
@onready var _tutorial: Control = $Tutorial
@onready var _tutorial_text: Label = $Tutorial/Text


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for line: Control in [_objective, _thought, _tutorial]:
		_left_s[line] = 0.0
		_alpha[line] = 0.0
		line.modulate.a = 0.0
		line.visible = false
	_base_offsets[_objective] = Vector2(_objective.offset_top, _objective.offset_bottom)
	Game.objective_changed.connect(_on_objective_changed)
	Game.thought_shown.connect(_on_thought_shown)
	Game.tutorial_requested.connect(_on_tutorial_requested)
	Game.run_requested.connect(clear_lines)


func _process(delta: float) -> void:
	for line: Control in [_objective, _thought, _tutorial]:
		var left: float = maxf(float(_left_s[line]) - delta, 0.0)
		_left_s[line] = left
		var wanted: float = 1.0 if left > 0.0 else 0.0
		var a: float = move_toward(float(_alpha[line]), wanted, delta / maxf(fade_s, 0.001))
		_alpha[line] = a
		var peak: float = thought_alpha if line == _thought else 1.0
		line.modulate.a = a * peak
		line.visible = a > 0.0
	if not _tutorial_queue.is_empty() and not _tutorial.visible:
		_start_tutorial(_tutorial_queue.pop_front())


## The objective line keeps its distance from the top (safe-area extra).
func apply_layout(extra_top: float) -> void:
	var base: Vector2 = _base_offsets[_objective]
	_objective.offset_top = base.x + extra_top
	_objective.offset_bottom = base.y + extra_top


## &"objective", &"thought" or &"tutorial": true while that line is on screen.
func is_line_shown(kind: StringName) -> bool:
	var line: Control = _line(kind)
	return line != null and line.visible


func get_line_text(kind: StringName) -> String:
	match kind:
		&"objective":
			return _objective.text
		&"thought":
			return _thought.text
		&"tutorial":
			return _tutorial_text.text
	return ""


func clear_lines() -> void:
	_tutorial_queue.clear()
	for line: Control in [_objective, _thought, _tutorial]:
		_left_s[line] = 0.0
		_alpha[line] = 0.0
		line.modulate.a = 0.0
		line.visible = false


func _line(kind: StringName) -> Control:
	match kind:
		&"objective":
			return _objective
		&"thought":
			return _thought
		&"tutorial":
			return _tutorial
	return null


func _show(line: Control, seconds: float) -> void:
	_left_s[line] = seconds
	line.visible = true


func _on_objective_changed(objective_id: StringName, text: String) -> void:
	if text == "":
		return
	_objective.text = text
	_show(_objective, float(objective_times.get(objective_id, objective_s)))


func _on_thought_shown(_thought_id: StringName, text: String) -> void:
	if text == "":
		return
	_thought.text = text
	_show(_thought, thought_s)


func _on_tutorial_requested(tutorial_id: StringName, text: String) -> void:
	if text == "" or _tutorials_seen.has(tutorial_id):
		return
	_tutorials_seen[tutorial_id] = true
	if _tutorial.visible:
		_tutorial_queue.append(text)
		return
	_start_tutorial(text)


func _start_tutorial(text: String) -> void:
	_tutorial_text.text = text
	_fit_tutorial()
	_show(_tutorial, tutorial_s)


## Re-centres the pill on its text, at most tutorial_max_px wide (wrapping a longer text); its lower
## edge stays where the scene put it.
func _fit_tutorial() -> void:
	_tutorial_text.autowrap_mode = TextServer.AUTOWRAP_OFF
	_tutorial_text.custom_minimum_size = Vector2.ZERO
	var need: Vector2 = _tutorial.get_combined_minimum_size()
	if need.x > tutorial_max_px:
		var margins: float = need.x - _tutorial_text.get_combined_minimum_size().x
		_tutorial_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_tutorial_text.custom_minimum_size = Vector2(tutorial_max_px - margins, 0.0)
		need = _tutorial.get_combined_minimum_size()
	_tutorial.offset_left = -need.x * 0.5
	_tutorial.offset_right = need.x * 0.5
	_tutorial.offset_top = _tutorial.offset_bottom - need.y
