class_name EscapeScreen
extends Control
## Escape screen (brief 9.4, level_art B6.4). Its clock starts at Game.player_escaped: true black with
## a faint 2D rain overlay, "YOU GOT OUT." and the run time; at Balance.ESCAPE_DOOR_CREAK_S (with the
## audio's door creak) "You left the door open." fades in over door_line_fade_s; PLAY AGAIN and TITLE
## at Balance.ESCAPE_BUTTONS_S.

@export var door_line_fade_s: float = 2.0
@export var door_line_alpha: float = 0.7
@export var rain_alpha: float = 0.15
## The rain_streak tile is drawn this many times its size and falls at rain_speed_px a second.
@export var rain_scale: float = 4.0
@export var rain_speed_px: float = 900.0
@export var sfx_tap: StringName = &"ui_tap"
## PLAY AGAIN is the heavier knock: ui_tap at +3 dB, pitch 0.7 (sound.md 11).
@export var sfx_confirm: StringName = &"ui_tap"
@export var confirm_db: float = 3.0
@export var confirm_pitch: float = 0.7

var _t: float = -1.0

@onready var _rain: TextureRect = $Rain
@onready var _heading: Label = $Heading
@onready var _run_time: Label = $RunTime
@onready var _door_line: Label = $DoorLine
@onready var _play_again: Button = $PlayAgain
@onready var _title: Button = $Title


func _ready() -> void:
	_heading.text = GameText.get_text(GameText.SCREEN, &"escaped")
	_door_line.text = GameText.get_text(GameText.SCREEN, &"door_left_open")
	_play_again.text = GameText.get_text(GameText.SCREEN, &"play_again").to_upper()
	_title.text = GameText.get_text(GameText.SCREEN, &"to_title").to_upper()
	_play_again.pressed.connect(_on_play_again_pressed)
	_title.pressed.connect(_on_title_pressed)
	_rain.modulate.a = rain_alpha


func _process(delta: float) -> void:
	if _t < 0.0:
		return
	_t += delta
	_apply_time()
	_move_rain()


## Starts the escape timeline (t = 0 is Game.player_escaped).
func begin(run_time_s: float) -> void:
	_t = 0.0
	_run_time.text = DeathScreen.format_time(run_time_s)
	_apply_time()


func reset() -> void:
	_t = -1.0
	visible = false


func get_elapsed() -> float:
	return _t


func get_heading_text() -> String:
	return _heading.text


func get_run_time_text() -> String:
	return _run_time.text


func get_door_line_alpha() -> float:
	return _door_line.modulate.a


func get_door_line_text() -> String:
	return _door_line.text


func are_buttons_shown() -> bool:
	return _play_again.visible and _title.visible


func get_play_again_button() -> Button:
	return _play_again


func get_title_button() -> Button:
	return _title


func _apply_time() -> void:
	var k: float = clampf(
		(_t - Balance.ESCAPE_DOOR_CREAK_S) / maxf(door_line_fade_s, 0.001), 0.0, 1.0
	)
	_door_line.modulate.a = k * door_line_alpha
	var buttons: bool = _t >= Balance.ESCAPE_BUTTONS_S
	_play_again.visible = buttons
	_title.visible = buttons


func _move_rain() -> void:
	if _rain.texture == null:
		return
	var tile: float = _rain.texture.get_height() * rain_scale
	var view: Vector2 = size
	_rain.scale = Vector2(rain_scale, rain_scale)
	_rain.size = Vector2(
		view.x / rain_scale + 1.0, view.y / rain_scale + _rain.texture.get_height()
	)
	_rain.position = Vector2(0.0, fmod(_t * rain_speed_px, tile) - tile)


func _on_play_again_pressed() -> void:
	Sfx.play(sfx_confirm, Sfx.NO_POSITION, confirm_db, confirm_pitch)
	Game.start_run()


func _on_title_pressed() -> void:
	Sfx.play(sfx_tap)
	Game.go_to_title()
