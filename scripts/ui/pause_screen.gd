class_name PauseScreen
extends Control
## Pause screen (brief 9.4, level_art B6.4): the frozen frame under 70 % Ink, PAUSED, the current
## objective, RESUME, RESTART, OPTIONS, QUIT TO TITLE. RESTART and QUIT turn into "SURE?" and need a
## second tap within confirm_window_s.

signal options_requested

## Not in GameText (level_art B6.4 gives them): the heading and the confirm text.
@export var paused_text: String = "PAUSED"
@export var sure_text: String = "SURE?"
@export var confirm_window_s: float = 3.0
@export var sfx_tap: StringName = &"ui_tap"

var _armed: Button = null
var _armed_left_s: float = 0.0

@onready var _heading: Label = $Heading
@onready var _objective: Label = $Objective
@onready var _resume: Button = $Resume
@onready var _restart: Button = $Restart
@onready var _options: Button = $Options
@onready var _quit: Button = $Quit


func _ready() -> void:
	_heading.text = paused_text
	_resume.pressed.connect(_on_resume_pressed)
	_restart.pressed.connect(_on_restart_pressed)
	_options.pressed.connect(_on_options_pressed)
	_quit.pressed.connect(_on_quit_pressed)
	_reset_texts()


func _process(delta: float) -> void:
	if _armed == null:
		return
	_armed_left_s -= delta
	if _armed_left_s <= 0.0:
		_armed = null
		_reset_texts()


func open() -> void:
	visible = true
	_armed = null
	_reset_texts()
	_objective.text = ""
	if Game.current_objective != &"":
		_objective.text = GameText.get_text(GameText.OBJECTIVES, Game.current_objective)


func get_objective_text() -> String:
	return _objective.text


func get_button(id: StringName) -> Button:
	match id:
		&"resume":
			return _resume
		&"restart":
			return _restart
		&"options":
			return _options
		&"quit":
			return _quit
	return null


func _reset_texts() -> void:
	_resume.text = GameText.get_text(GameText.SCREEN, &"resume").to_upper()
	_restart.text = GameText.get_text(GameText.SCREEN, &"restart").to_upper()
	_options.text = GameText.get_text(GameText.SCREEN, &"options").to_upper()
	_quit.text = GameText.get_text(GameText.SCREEN, &"quit_to_title").to_upper()


## First tap arms the button ("SURE?"); a second within the window confirms.
func _confirmed(button: Button) -> bool:
	if _armed == button and _armed_left_s > 0.0:
		_armed = null
		_reset_texts()
		return true
	_reset_texts()
	_armed = button
	_armed_left_s = confirm_window_s
	button.text = sure_text
	return false


func _on_resume_pressed() -> void:
	Sfx.play(sfx_tap)
	Game.resume()


func _on_restart_pressed() -> void:
	Sfx.play(sfx_tap)
	if _confirmed(_restart):
		Game.start_run()


func _on_options_pressed() -> void:
	Sfx.play(sfx_tap)
	options_requested.emit()


func _on_quit_pressed() -> void:
	Sfx.play(sfx_tap)
	if _confirmed(_quit):
		Game.go_to_title()
