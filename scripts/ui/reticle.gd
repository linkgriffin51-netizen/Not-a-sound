class_name Reticle
extends Control
## Centre dot / target ring / pistol cross, the hold progress ring and the noise ring (brief 9.1,
## level_art B6.2). Everything is drawn by code at the centre of this full-rect control. Noise-ring
## pulses are kept as data, not nodes; one pulse per NoiseBus event while Settings.noise_ring is on.

enum Mode { DOT, RING, CROSS }

@export var color: Color = Color("e8e4d8")
@export var alert_color: Color = Color("a32a22")
@export var dot_px: float = 6.0
@export var dot_alpha: float = 0.6
@export var ring_px: float = 22.0
@export var ring_line_px: float = 3.0
@export var ring_alpha: float = 0.8
@export var cross_arm_px: float = 10.0
@export var cross_line_px: float = 2.0
@export var cross_gap_px: float = 6.0
@export var cross_alpha: float = 0.8
@export var hold_ring_px: float = 64.0
@export var hold_line_px: float = 5.0
@export var hold_track_alpha: float = 0.2
@export var hold_alpha: float = 0.9
@export var noise_start_px: float = 30.0
@export var noise_grow_px: float = 330.0
@export var noise_s: float = 0.4
@export var noise_start_alpha: float = 0.5
@export var noise_line_px: float = 3.0
@export var noise_double_gap_px: float = 6.0

var mode: Mode = Mode.DOT
## 0 - 1; the ring shows while 0 < progress < 1.
var hold_progress: float = 0.0

var _pulses: Array[Dictionary] = []  # { "t": float, "loudness": float, "wide": bool }


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	NoiseBus.noise_emitted.connect(_on_noise_emitted)


func _process(delta: float) -> void:
	for pulse: Dictionary in _pulses:
		pulse["t"] = float(pulse["t"]) + delta
	_pulses = _pulses.filter(func(p: Dictionary) -> bool: return float(p["t"]) < noise_s)
	queue_redraw()


func _draw() -> void:
	var centre: Vector2 = size * 0.5
	for pulse: Dictionary in _pulses:
		_draw_pulse(centre, pulse)
	match mode:
		Mode.DOT:
			draw_circle(centre, dot_px * 0.5, Color(color, dot_alpha))
		Mode.RING:
			draw_arc(
				centre,
				(ring_px - ring_line_px) * 0.5,
				0.0,
				TAU,
				48,
				Color(color, ring_alpha),
				ring_line_px,
				true
			)
		Mode.CROSS:
			_draw_cross(centre)
	if hold_progress > 0.0 and hold_progress < 1.0:
		var r: float = (hold_ring_px - hold_line_px) * 0.5
		draw_arc(centre, r, 0.0, TAU, 64, Color(color, hold_track_alpha), hold_line_px, true)
		var start: float = -PI * 0.5
		draw_arc(
			centre,
			r,
			start,
			start + TAU * hold_progress,
			64,
			Color(color, hold_alpha),
			hold_line_px,
			true
		)


## Live noise-ring pulses.
func get_pulse_count() -> int:
	return _pulses.size()


## Diameter (px) of a pulse of `loudness` at its largest.
func get_pulse_max_px(loudness: float) -> float:
	return noise_start_px + noise_grow_px * loudness


func _draw_cross(centre: Vector2) -> void:
	var c: Color = Color(color, cross_alpha)
	var near: float = cross_gap_px * 0.5
	var far: float = near + cross_arm_px
	for dir: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		draw_line(centre + dir * near, centre + dir * far, c, cross_line_px)


func _draw_pulse(centre: Vector2, pulse: Dictionary) -> void:
	var k: float = clampf(float(pulse["t"]) / maxf(noise_s, 0.001), 0.0, 1.0)
	var diameter: float = lerpf(noise_start_px, get_pulse_max_px(float(pulse["loudness"])), k)
	var alpha: float = noise_start_alpha * (1.0 - k)
	var wide: bool = bool(pulse["wide"])
	var c: Color = Color(alert_color if wide else color, alpha)
	var r: float = diameter * 0.5
	draw_arc(centre, r, 0.0, TAU, 64, c, noise_line_px, true)
	if wide:
		draw_arc(centre, r + noise_double_gap_px, 0.0, TAU, 64, c, noise_line_px, true)


func _on_noise_emitted(event: NoiseEvent) -> void:
	if not Settings.noise_ring or event == null:
		return
	var wide: bool = event.loudness >= Balance.HOUSE_WIDE_LOUDNESS
	_pulses.append({"t": 0.0, "loudness": event.loudness, "wide": wide})
