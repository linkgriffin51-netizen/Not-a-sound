@tool
class_name TouchButton
extends Control
## One round on-screen button (tech.md 5.8, brief 9.2, level_art B6.1 / B6.3). It draws itself and
## knows where it belongs; TouchControls owns the touches and calls Controls. A button that is not
## shown takes no touch (hits() is false at once; the picture fades out in fade_s).

## Controls action this button presses (Ids.ACT_*).
@export var action: StringName = &""
## Diameter in reference pixels (brief 9.2).
@export var size_px: float = 124.0:
	set = _set_size_px
## Centre on the 1920 x 1080 reference canvas (brief 9.2).
@export var ref_position: Vector2 = Vector2(960.0, 540.0)
@export_enum("left", "right") var h_anchor: String = "right"
@export_enum("top", "bottom") var v_anchor: String = "bottom"
@export var icon: Texture2D
@export var idle_alpha: float = 0.35
@export var active_alpha: float = 0.8
@export var pressed_alpha: float = 0.9
@export var pressed_fill_alpha: float = 0.15
@export var pressed_scale: float = 0.94
@export var fade_s: float = 0.15
@export var line_px: float = 3.0
## The circle hit test reaches this far outside the ring (tech.md 5.8: radius = size / 2 + 12 px).
@export var hit_margin_px: float = 12.0
## Lesson pulse (level_art B6.3, HOLD BREATH): scale 1.0 - pulse_scale at pulse_hz.
@export var pulse_scale: float = 1.08
@export var pulse_hz: float = 1.5
@export var color: Color = Color("e8e4d8")
@export var alert_color: Color = Color("a32a22")

## Toggle state is on (80 %).
var active: bool = false
## A finger is on it (90 %, 15 % fill, scale 0.94).
var down: bool = false
## Scale pulse on (HOLD BREATH during the S3 lesson).
var pulsing: bool = false

var _shown: bool = true
var _fade: float = 1.0
var _pulse_t: float = 0.0
var _alert_left_s: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_size()
	_fade = 1.0 if _shown else 0.0


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var target: float = 1.0 if _shown else 0.0
	var step: float = delta / maxf(fade_s, 0.001)
	_fade = move_toward(_fade, target, step)
	visible = _fade > 0.0
	_alert_left_s = maxf(_alert_left_s - delta, 0.0)
	if pulsing:
		_pulse_t += delta
	else:
		_pulse_t = 0.0
	pivot_offset = size * 0.5
	var s: float = 1.0
	if down:
		s = pressed_scale
	elif pulsing:
		s = 1.0 + (pulse_scale - 1.0) * 0.5 * (1.0 - cos(TAU * pulse_hz * _pulse_t))
	scale = Vector2(s, s)
	queue_redraw()


func _draw() -> void:
	var centre: Vector2 = size * 0.5
	var radius: float = size_px * 0.5 - line_px * 0.5
	var alpha: float = idle_alpha
	if down:
		alpha = pressed_alpha
	elif active:
		alpha = active_alpha
	var fade: float = 1.0 if Engine.is_editor_hint() else _fade
	var ring: Color = alert_color if _alert_left_s > 0.0 else color
	if down:
		draw_circle(centre, radius, Color(color, pressed_fill_alpha * fade))
	draw_arc(centre, radius, 0.0, TAU, 64, Color(ring, alpha * fade), line_px, true)
	if icon != null:
		var icon_size: Vector2 = Vector2(size_px, size_px) * 0.5
		draw_texture_rect(
			icon, Rect2(centre - icon_size * 0.5, icon_size), false, Color(color, alpha * fade)
		)


## Shows or hides the button. Hidden: no touches at once, the picture fades out over fade_s.
func set_shown(value: bool, instant: bool = false) -> void:
	_shown = value
	if not value:
		down = false
	if instant:
		_fade = 1.0 if value else 0.0
		visible = value


func is_shown() -> bool:
	return _shown


## Current opacity factor of the show / hide fade (0 - 1).
func get_fade() -> float:
	return _fade


## Centre in the parent's (the canvas') coordinates.
func get_centre() -> Vector2:
	return position + size * 0.5


## Circle hit test in the parent's coordinates; always false while not shown.
func hits(point: Vector2) -> bool:
	if not _shown:
		return false
	return point.distance_to(get_centre()) <= size_px * 0.5 + hit_margin_px


## Ring flashes Accent red for duration_s (FIRE on a dry fire).
func flash_alert(duration_s: float) -> void:
	_alert_left_s = maxf(duration_s, 0.0)


func is_alerting() -> bool:
	return _alert_left_s > 0.0


## Puts the centre where tech.md 5.8's anchoring formula says for this canvas size and these extras.
func place(canvas_size: Vector2, extra_left: float, extra_right: float, extra_top: float) -> void:
	var x: float = ref_position.x + extra_left
	if h_anchor == "right":
		x = canvas_size.x - (1920.0 - ref_position.x) - extra_right
	var y: float = canvas_size.y - (1080.0 - ref_position.y)
	if v_anchor == "top":
		y = ref_position.y + extra_top
	_apply_size()
	position = Vector2(x, y) - size * 0.5


func _set_size_px(value: float) -> void:
	size_px = value
	if is_inside_tree():
		_apply_size()


func _apply_size() -> void:
	custom_minimum_size = Vector2(size_px, size_px)
	size = Vector2(size_px, size_px)
	pivot_offset = size * 0.5
	queue_redraw()
