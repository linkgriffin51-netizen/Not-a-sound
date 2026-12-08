class_name CeilingBulb
extends Node3D
## A ceiling fixture (tech.md 5.6; sound.md 4.5; level_art A5.4, B4). Driven by its LightSwitch, which
## owns the state: set_lit, begin_dying, burst, dip. Shows one child of Fixture (`fixture`), lights its
## own room only (cull mask = the room's render layer + layer 1, fixture meshes on the room's layer),
## ticks while on, flickers while dying, flashes and drops its specks when it bursts.
## Scene: Fixture/<fixture id> (meshes; each has Bulb and Stub), Light (OmniLight3D 0.15 m below the
## origin, no shadow), Specks (FxBurst bulb_specks).

@export var room_id: StringName = &""
@export var light_range: float = 6.0
@export var light_energy: float = 1.4
@export var light_color: Color = Color("ffc98a")
@export var light_attenuation: float = 1.2
@export var cull_mask: int = 0  # 0 = automatic: the room's render layer + layer 1
@export_enum(
	"cone_shade",
	"glass_dome",
	"three_arm",
	"bare_tube",
	"paper_globe",
	"fringed_shade",
	"green_pendant"
)
var fixture: String = "cone_shade"
@export var flutter: bool = false  # light_bathroom: unsteady tube, cosmetic only
@export var bulb_on_material: Material = preload("res://assets/materials/flat_bulb_on.tres")
@export var bulb_off_material: Material = preload("res://assets/materials/flat_bulb_off.tres")

@export_group("Behaviour")
@export var dying_low: float = 0.15  # dying: energy jumps between this and 1.0 of normal
@export var dying_step_s: float = 0.05  # 20 Hz
@export var burst_flash: float = 2.5
@export var burst_flash_s: float = 0.05
@export var flutter_depth: float = 0.08  # +/-8 %
@export var flutter_hz_min: float = 6.0
@export var flutter_hz_max: float = 12.0
@export var dropout_s: float = 0.1
@export var dropout_every_min_s: float = 3.0
@export var dropout_every_max_s: float = 7.0

@export_group("Sound")
@export var sfx_flicker: StringName = &"bulb_flicker"
@export var sfx_burst: StringName = &"bulb_burst"
@export var idle_tick_db: float = -10.0
@export var idle_tick_min_s: float = 5.0
@export var idle_tick_max_s: float = 11.0
@export var tube_tick_db: float = -6.0  # flutter dropouts and the tube starting
@export var tube_tick_pitch: float = 1.2
@export var tube_start_ticks_s: Array[float] = [0.0, 0.25]
@export var dip_tick_db: float = -6.0
@export var dying_tick_min_s: float = 0.2
@export var dying_tick_max_s: float = 0.4
@export var dying_pitch_start: float = 1.0
@export var dying_pitch_end: float = 1.3

var _lit: bool = false
var _burst: bool = false
var _dying: bool = false
var _dying_total_s: float = 0.0
var _dying_elapsed_s: float = 0.0
var _dying_step_left_s: float = 0.0
var _dying_tick_left_s: float = 0.0
var _dying_factor: float = 1.0
var _flutter_factor: float = 1.0
var _flutter_step_left_s: float = 0.0
var _dropout_left_s: float = 0.0
var _next_dropout_s: float = 0.0
var _dip_ratio: float = 1.0
var _dip_left_s: float = 0.0
var _flash_left_s: float = 0.0
var _idle_tick_left_s: float = 0.0
var _ticks_held: bool = false  # between s2_started and s2_emerged

@onready var _fixture_root: Node3D = $Fixture
@onready var _light: OmniLight3D = $Light
@onready var _specks: FxBurst = $Specks


func _ready() -> void:
	for child: Node in _fixture_root.get_children():
		(child as Node3D).visible = child.name == fixture
	_light.omni_range = light_range
	_light.omni_attenuation = light_attenuation
	_light.light_color = light_color
	_light.shadow_enabled = false
	_light.light_cull_mask = get_cull_mask()
	var layer_bit: int = Ids.render_bit(Ids.room_render_layer(room_id))
	for mesh: Node in _fixture_root.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).layers = layer_bit
	_next_dropout_s = randf_range(dropout_every_min_s, dropout_every_max_s)
	_idle_tick_left_s = randf_range(idle_tick_min_s, idle_tick_max_s)
	Game.cue_fired.connect(_on_cue)
	_apply()


func _physics_process(delta: float) -> void:
	if not _lit and _flash_left_s <= 0.0:
		return
	_tick_dip(delta)
	if _flash_left_s > 0.0:
		_flash_left_s -= delta
		if _flash_left_s <= 0.0:
			_apply()
		return
	if _dying:
		_tick_dying(delta)
	elif flutter:
		_tick_flutter(delta)
	else:
		_tick_idle(delta)
	_apply()


## The light's own cull mask: the export, or the room's render layer + layer 1.
func get_cull_mask() -> int:
	if cull_mask != 0:
		return cull_mask
	return Ids.render_bit(Ids.room_render_layer(room_id)) | Ids.render_bit(Ids.RENDER_DYNAMIC)


## On or off. `announce` = a switch was flicked (the tube stutters into life).
func set_lit(on: bool, announce: bool = false) -> void:
	if _burst:
		return
	_lit = on
	_dying = false
	_dying_factor = 1.0
	_flutter_factor = 1.0
	_dropout_left_s = 0.0
	if on and announce and flutter:
		for at_s: float in tube_start_ticks_s:
			_later(at_s, _tube_tick)
	if is_node_ready():
		_apply()


## Flicker until the switch bursts it (LightBase.start_dying times the burst).
func begin_dying(duration_s: float) -> void:
	if not _lit or _burst:
		return
	_dying = true
	_dying_total_s = maxf(duration_s, 0.01)
	_dying_elapsed_s = 0.0
	_dying_step_left_s = 0.0
	_dying_tick_left_s = 0.0


## One flash at 2.5x for 0.05 s, then dark for good; bulb swapped for the stub; specks fall.
func burst() -> void:
	if _burst:
		return
	var was_lit: bool = _lit
	_burst = true
	_lit = false
	_dying = false
	if sfx_burst != &"" and _world_live():
		Sfx.play(sfx_burst, _light.global_position)
	_specks.play()
	_flash_left_s = burst_flash_s if was_lit else 0.0
	_apply()


## Cosmetic: output x ratio for duration_s; the S1 dip ticks the filament.
func dip(ratio: float, duration_s: float) -> void:
	if not _lit:
		return
	_dip_ratio = clampf(ratio, 0.0, 1.0)
	_dip_left_s = maxf(duration_s, 0.0)
	if sfx_flicker != &"" and _world_live():
		Sfx.play(sfx_flicker, _light.global_position, dip_tick_db)
	_apply()


## Current output factor 0 - 1 (dying flicker, flutter, dropouts, dips); 0 when off or burst.
func get_factor() -> float:
	if not _lit:
		return 0.0
	return clampf(_dying_factor * _flutter_factor * _dip_ratio, 0.0, 1.0)


func is_lit() -> bool:
	return _lit


func is_burst() -> bool:
	return _burst


func is_dying() -> bool:
	return _dying


func get_light() -> OmniLight3D:
	return _light


func _tick_dip(delta: float) -> void:
	if _dip_left_s <= 0.0:
		return
	_dip_left_s -= delta
	if _dip_left_s <= 0.0:
		_dip_ratio = 1.0


func _tick_dying(delta: float) -> void:
	_dying_elapsed_s += delta
	_dying_step_left_s -= delta
	if _dying_step_left_s <= 0.0:
		_dying_step_left_s += dying_step_s
		_dying_factor = randf_range(dying_low, 1.0)
	_dying_tick_left_s -= delta
	if _dying_tick_left_s <= 0.0:
		_dying_tick_left_s = randf_range(dying_tick_min_s, dying_tick_max_s)
		var t: float = clampf(_dying_elapsed_s / _dying_total_s, 0.0, 1.0)
		if sfx_flicker != &"" and _world_live():
			Sfx.play(
				sfx_flicker,
				_light.global_position,
				0.0,
				lerpf(dying_pitch_start, dying_pitch_end, t)
			)


func _tick_flutter(delta: float) -> void:
	if _dropout_left_s > 0.0:
		_dropout_left_s -= delta
		_flutter_factor = 0.0 if _dropout_left_s > 0.0 else 1.0
		return
	_next_dropout_s -= delta
	if _next_dropout_s <= 0.0:
		_next_dropout_s = randf_range(dropout_every_min_s, dropout_every_max_s)
		_dropout_left_s = dropout_s
		_flutter_factor = 0.0
		_tube_tick()
		return
	_flutter_step_left_s -= delta
	if _flutter_step_left_s <= 0.0:
		_flutter_step_left_s = 1.0 / randf_range(flutter_hz_min, flutter_hz_max)
		_flutter_factor = minf(1.0 + randf_range(-flutter_depth, flutter_depth), 1.0)


func _tick_idle(delta: float) -> void:
	_idle_tick_left_s -= delta
	if _idle_tick_left_s > 0.0:
		return
	_idle_tick_left_s = randf_range(idle_tick_min_s, idle_tick_max_s)
	if sfx_flicker != &"" and not _ticks_held and _world_live():
		Sfx.play(sfx_flicker, _light.global_position, idle_tick_db)


func _tube_tick() -> void:
	if _lit and sfx_flicker != &"" and not _ticks_held and _world_live():
		Sfx.play(sfx_flicker, _light.global_position, tube_tick_db, tube_tick_pitch)


## Light energy and the bulb mesh follow the state.
func _apply() -> void:
	var factor: float = get_factor()
	var shining: bool = _lit or _flash_left_s > 0.0
	if _flash_left_s > 0.0:
		factor = burst_flash
	_light.visible = shining and factor > 0.0
	_light.light_energy = light_energy * factor
	var shown: Node3D = _fixture_root.get_node_or_null(NodePath(fixture)) as Node3D
	if shown == null:
		return
	var bulb: MeshInstance3D = shown.get_node_or_null(^"Bulb") as MeshInstance3D
	var stub: MeshInstance3D = shown.get_node_or_null(^"Stub") as MeshInstance3D
	if bulb != null:
		bulb.visible = not _burst
		var glowing: bool = shining and (factor >= 0.5 or not _dying)
		bulb.material_override = bulb_on_material if glowing else bulb_off_material
	if stub != null:
		stub.visible = _burst


func _on_cue(cue_id: StringName) -> void:
	if cue_id == Ids.CUE_S2_STARTED:
		_ticks_held = true
	elif cue_id == Ids.CUE_S2_EMERGED:
		_ticks_held = false


func _later(delay_s: float, callback: Callable) -> void:
	if delay_s <= 0.0 or not is_inside_tree():
		callback.call()
		return
	get_tree().create_timer(delay_s, false, true).timeout.connect(callback)


func _world_live() -> bool:
	return Game.state != Ids.STATE_DEAD and Game.state != Ids.STATE_ESCAPED
