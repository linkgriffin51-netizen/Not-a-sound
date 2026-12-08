class_name OptionsPanel
extends Control
## Options (brief 9.3, level_art B6.4): look sensitivity 0.5-2.0, brightness 0.5-2.0, master volume,
## noise ring, vibration. Every change goes through Settings.set_value (which saves). A slider ticks
## (ui_tap -8 dB, pitch 1.3) on each 10 % step; toggles and BACK tap (sound.md 11).

signal closed

## Not in GameText: the BACK button.
@export var back_text: String = "BACK"
@export var sfx_tap: StringName = &"ui_tap"
@export var slider_tick_db: float = -8.0
@export var slider_tick_pitch: float = 1.3
@export var slider_ticks: int = 10

var _syncing: bool = false
var _tick_index: Dictionary = {}  # HSlider -> last 10 % step

@onready var _sensitivity: HSlider = $Panel/Rows/Sensitivity/Slider
@onready var _brightness: HSlider = $Panel/Rows/Brightness/Slider
@onready var _volume: HSlider = $Panel/Rows/Volume/Slider
@onready var _noise_ring: Button = $Panel/Rows/NoiseRing/Toggle
@onready var _vibration: Button = $Panel/Rows/Vibration/Toggle
@onready var _back: Button = $Panel/Rows/Back


func _ready() -> void:
	$Panel/Rows/Sensitivity/Label.text = GameText.get_text(GameText.SCREEN, &"look_sensitivity")
	$Panel/Rows/Brightness/Label.text = GameText.get_text(GameText.SCREEN, &"brightness")
	$Panel/Rows/Volume/Label.text = GameText.get_text(GameText.SCREEN, &"master_volume")
	$Panel/Rows/NoiseRing/Label.text = GameText.get_text(GameText.SCREEN, &"noise_ring")
	$Panel/Rows/Vibration/Label.text = GameText.get_text(GameText.SCREEN, &"vibration")
	_back.text = back_text
	_sensitivity.value_changed.connect(_on_slider_changed.bind(_sensitivity, &"look_sensitivity"))
	_brightness.value_changed.connect(_on_slider_changed.bind(_brightness, &"brightness"))
	_volume.value_changed.connect(_on_slider_changed.bind(_volume, &"master_volume"))
	_noise_ring.toggled.connect(_on_toggled.bind(&"noise_ring"))
	_vibration.toggled.connect(_on_toggled.bind(&"vibration"))
	_back.pressed.connect(_on_back_pressed)
	sync_from_settings()


## Shows the panel with the current Settings values.
func open() -> void:
	sync_from_settings()
	visible = true


func sync_from_settings() -> void:
	_syncing = true
	_sensitivity.value = Settings.look_sensitivity
	_brightness.value = Settings.brightness
	_volume.value = Settings.master_volume
	_noise_ring.button_pressed = Settings.noise_ring
	_vibration.button_pressed = Settings.vibration
	for slider: HSlider in [_sensitivity, _brightness, _volume]:
		_tick_index[slider] = _tick_of(slider)
	_syncing = false


## &"look_sensitivity", &"brightness", &"master_volume" -> its slider.
func get_slider(key: StringName) -> HSlider:
	match key:
		&"look_sensitivity":
			return _sensitivity
		&"brightness":
			return _brightness
		&"master_volume":
			return _volume
	return null


## &"noise_ring", &"vibration" -> its toggle.
func get_toggle(key: StringName) -> Button:
	match key:
		&"noise_ring":
			return _noise_ring
		&"vibration":
			return _vibration
	return null


func get_back_button() -> Button:
	return _back


func _tick_of(slider: HSlider) -> int:
	var span: float = slider.max_value - slider.min_value
	if span <= 0.0:
		return 0
	return floori((slider.value - slider.min_value) / span * slider_ticks + 0.0001)


func _on_slider_changed(value: float, slider: HSlider, key: StringName) -> void:
	if _syncing:
		return
	Settings.set_value(key, value)
	var tick: int = _tick_of(slider)
	if tick != int(_tick_index.get(slider, tick)):
		Sfx.play(sfx_tap, Sfx.NO_POSITION, slider_tick_db, slider_tick_pitch)
	_tick_index[slider] = tick


func _on_toggled(on: bool, key: StringName) -> void:
	if _syncing:
		return
	Sfx.play(sfx_tap)
	Settings.set_value(key, on)


func _on_back_pressed() -> void:
	Sfx.play(sfx_tap)
	visible = false
	closed.emit()
