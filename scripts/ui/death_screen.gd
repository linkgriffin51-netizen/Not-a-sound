class_name DeathScreen
extends Control
## Death screen (brief 9.4, level_art B6.4). Its clock starts at Game.player_died: true black from the
## cut at Balance.DEATH_CUT_S, the death line of the cause fades in over line_fade_s after the
## DEATH_SILENCE_S of black, the time survived with it, and TRY AGAIN / TITLE DEATH_BUTTONS_DELAY_S
## later. No red, no skull.

@export var line_fade_s: float = 1.0
@export var time_alpha: float = 0.6
@export var sfx_tap: StringName = &"ui_tap"
## TRY AGAIN is the heavier knock: ui_tap at +3 dB, pitch 0.7 (sound.md 11).
@export var sfx_confirm: StringName = &"ui_tap"
@export var confirm_db: float = 3.0
@export var confirm_pitch: float = 0.7

var _t: float = -1.0

@onready var _line: Label = $Line
@onready var _time: Label = $Time
@onready var _try_again: Button = $TryAgain
@onready var _title: Button = $Title


func _ready() -> void:
	_try_again.text = GameText.get_text(GameText.SCREEN, &"try_again").to_upper()
	_title.text = GameText.get_text(GameText.SCREEN, &"to_title").to_upper()
	_try_again.pressed.connect(_on_try_again_pressed)
	_title.pressed.connect(_on_title_pressed)


func _process(delta: float) -> void:
	if _t < 0.0:
		return
	_t += delta
	_apply_time()


## Starts the death timeline (t = 0 is Game.player_died).
func begin(cause: StringName, run_time_s: float) -> void:
	_t = 0.0
	_line.text = GameText.get_text(GameText.DEATH_LINES, cause)
	_time.text = (
		"%s %s" % [GameText.get_text(GameText.SCREEN, &"time_survived"), format_time(run_time_s)]
	)
	_apply_time()


func reset() -> void:
	_t = -1.0
	visible = false


## Seconds since player_died (-1 when not running).
func get_elapsed() -> float:
	return _t


func get_line_text() -> String:
	return _line.text


func get_line_alpha() -> float:
	return _line.modulate.a


func get_time_text() -> String:
	return _time.text


func are_buttons_shown() -> bool:
	return _try_again.visible and _title.visible


func get_try_again_button() -> Button:
	return _try_again


func get_title_button() -> Button:
	return _title


## "m:ss".
static func format_time(seconds: float) -> String:
	var total: int = maxi(floori(seconds), 0)
	return "%d:%02d" % [floori(total / 60.0), total % 60]


func _apply_time() -> void:
	var line_at: float = Balance.DEATH_CUT_S + Balance.DEATH_SILENCE_S
	var k: float = clampf((_t - line_at) / maxf(line_fade_s, 0.001), 0.0, 1.0)
	_line.modulate.a = k
	_time.modulate.a = k * time_alpha
	var buttons: bool = _t >= line_at + Balance.DEATH_BUTTONS_DELAY_S
	_try_again.visible = buttons
	_title.visible = buttons


func _on_try_again_pressed() -> void:
	Sfx.play(sfx_confirm, Sfx.NO_POSITION, confirm_db, confirm_pitch)
	Game.start_run()


func _on_title_pressed() -> void:
	Sfx.play(sfx_tap)
	Game.go_to_title()
