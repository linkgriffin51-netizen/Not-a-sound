class_name TitleScreen
extends Control
## Title screen (brief 9.4, level_art B6.4): the live title view under a 30 % Ink wash, the name with
## one letter failing like a bulb every 9-14 s, BEGIN and OPTIONS. Texts are GameText.SCREEN's.

signal options_requested

@export var flicker_min_s: float = 9.0
@export var flicker_max_s: float = 14.0
@export var flicker_s: float = 0.1
@export var flicker_alpha: float = 0.3
@export var color: Color = Color("e8e4d8")
@export var sfx_tap: StringName = &"ui_tap"
## BEGIN is the heavier knock: ui_tap at +3 dB, pitch 0.7 (sound.md 11).
@export var sfx_confirm: StringName = &"ui_tap"
@export var confirm_db: float = 3.0
@export var confirm_pitch: float = 0.7

var _title_text: String = ""
var _next_flicker_s: float = 0.0
var _flicker_left_s: float = 0.0
var _flicker_index: int = -1

@onready var _heading: RichTextLabel = $Heading
@onready var _chapter: Label = $Chapter
@onready var _begin: Button = $Begin
@onready var _options: Button = $Options
@onready var _headphones: Label = $Headphones/Text


func _ready() -> void:
	_title_text = GameText.get_text(GameText.SCREEN, &"title")
	_chapter.text = GameText.get_text(GameText.SCREEN, &"chapter")
	_begin.text = GameText.get_text(GameText.SCREEN, &"begin").to_upper()
	_options.text = GameText.get_text(GameText.SCREEN, &"options").to_upper()
	_headphones.text = GameText.get_text(GameText.SCREEN, &"headphones")
	_begin.pressed.connect(_on_begin_pressed)
	_options.pressed.connect(_on_options_pressed)
	_schedule_flicker()
	_render_heading()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if _flicker_left_s > 0.0:
		_flicker_left_s -= delta
		if _flicker_left_s <= 0.0:
			_flicker_index = -1
			_render_heading()
		return
	_next_flicker_s -= delta
	if _next_flicker_s <= 0.0:
		_start_flicker()


func open() -> void:
	visible = true
	_flicker_index = -1
	_flicker_left_s = 0.0
	_schedule_flicker()
	_render_heading()


func get_begin_button() -> Button:
	return _begin


func get_options_button() -> Button:
	return _options


## The title as shown (tests).
func get_title_text() -> String:
	return _title_text


func _schedule_flicker() -> void:
	_next_flicker_s = randf_range(flicker_min_s, flicker_max_s)


func _start_flicker() -> void:
	var letters: Array[int] = []
	for i: int in _title_text.length():
		if _title_text[i] != " ":
			letters.append(i)
	if letters.is_empty():
		_schedule_flicker()
		return
	_flicker_index = letters.pick_random()
	_flicker_left_s = flicker_s
	_schedule_flicker()
	_render_heading()


func _render_heading() -> void:
	var dim: String = Color(color, flicker_alpha).to_html(true)
	var out: String = "[center]"
	for i: int in _title_text.length():
		var letter: String = _title_text[i]
		if letter == "[":
			letter = "[lb]"
		if i == _flicker_index:
			out += "[color=#%s]%s[/color]" % [dim, letter]
		else:
			out += letter
	_heading.text = out + "[/center]"


func _on_begin_pressed() -> void:
	Sfx.play(sfx_confirm, Sfx.NO_POSITION, confirm_db, confirm_pitch)
	Game.start_run()


func _on_options_pressed() -> void:
	Sfx.play(sfx_tap)
	options_requested.emit()
