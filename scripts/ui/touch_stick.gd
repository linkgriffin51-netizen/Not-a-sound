class_name TouchStick
extends Control
## Floating move stick (brief 9.2, level_art B6.3). The base appears where the left thumb lands and
## stays there; the knob follows the thumb up to the base ring. TouchControls feeds it and turns
## get_stick_vector() into Controls.set_move (dragging up = forward). Fades out 0.15 s after release.

@export var base_radius_px: float = 120.0
@export var knob_radius_px: float = 56.0
## Stick deflection that counts as full (tech.md 5.8: offset / 120).
@export var full_offset_px: float = 120.0
@export var base_alpha: float = 0.25
@export var knob_alpha: float = 0.3
@export var line_px: float = 3.0
@export var fade_s: float = 0.15
@export var color: Color = Color("e8e4d8")

var _active: bool = false
var _base: Vector2 = Vector2.ZERO
var _thumb: Vector2 = Vector2.ZERO
var _fade: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	var target: float = 1.0 if _active else 0.0
	if _active:
		_fade = 1.0
	else:
		_fade = move_toward(_fade, target, delta / maxf(fade_s, 0.001))
	queue_redraw()


func _draw() -> void:
	if _fade <= 0.0:
		return
	draw_arc(_base, base_radius_px, 0.0, TAU, 64, Color(color, base_alpha * _fade), line_px, true)
	draw_circle(get_knob_position(), knob_radius_px, Color(color, knob_alpha * _fade))


## A thumb landed at `point` (this node's coordinates): the base appears there.
func begin(point: Vector2) -> void:
	_active = true
	_base = point
	_thumb = point
	_fade = 1.0


func drag(point: Vector2) -> void:
	if _active:
		_thumb = point


func end() -> void:
	_active = false


func is_active() -> bool:
	return _active


func get_base_position() -> Vector2:
	return _base


## The knob centre, kept inside the base ring.
func get_knob_position() -> Vector2:
	return _base + (_thumb - _base).limit_length(base_radius_px)


## Raw stick for Controls.set_move: x right, y forward (up on screen), 1.0 at full_offset_px.
func get_stick_vector() -> Vector2:
	if not _active:
		return Vector2.ZERO
	var offset: Vector2 = _thumb - _base
	return Vector2(offset.x, -offset.y) / maxf(full_offset_px, 0.001)
