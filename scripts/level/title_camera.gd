class_name TitleCamera
extends Camera3D
## The title-screen view (level_art A3, tech.md 7): the eye glides `glide_m` straight toward the look
## target over `glide_s` with a sine ease and back over the next `glide_s`, for ever, always aimed at the
## target; no cut. Its child `TitleGlow` (OmniLight3D) is on only in title mode (HouseLevel calls
## set_glow); its energy follows Settings.brightness and its colour LookSettings.glow_color.

@export var look_target: Vector3 = Vector3(7.95, 1.25, 8.2)  # the middle board of door_front
@export var glide_m: float = 0.4
@export var glide_s: float = 24.0
@export var glow_energy: float = 0.5
@export var glow_range: float = 4.5
@export var glow_attenuation: float = 1.5

var _origin: Vector3 = Vector3.ZERO
var _time_s: float = 0.0
var _glow_on: bool = false

@onready var _glow: OmniLight3D = get_node_or_null(^"TitleGlow") as OmniLight3D


func _ready() -> void:
	_origin = position
	Settings.changed.connect(_on_settings_changed)
	_apply_glow()
	_aim()


func _process(delta: float) -> void:
	_time_s = fmod(_time_s + delta, glide_s * 2.0)
	position = _origin + get_glide_direction() * get_glide_offset(_time_s)
	_aim()


## Metres travelled toward the target at `time_s` (0 at the start, glide_m at glide_s, back at 2 glide_s).
func get_glide_offset(time_s: float) -> float:
	if glide_s <= 0.0:
		return 0.0
	return glide_m * 0.5 * (1.0 - cos(PI * time_s / glide_s))


## Horizontal unit direction from the resting eye toward the look target (parent space).
func get_glide_direction() -> Vector3:
	var direction: Vector3 = look_target - _origin
	direction.y = 0.0
	if direction.length_squared() < 0.000001:
		return Vector3.ZERO
	return direction.normalized()


func set_glow(on: bool) -> void:
	_glow_on = on
	_apply_glow()


func is_glow_on() -> bool:
	return _glow != null and _glow.visible


func _apply_glow() -> void:
	if _glow == null:
		return
	var look: LookSettings = LookSettings.get_default()
	_glow.light_color = look.glow_color
	_glow.light_energy = glow_energy * Settings.brightness
	_glow.omni_range = glow_range
	_glow.omni_attenuation = glow_attenuation
	_glow.shadow_enabled = false
	_glow.visible = _glow_on


func _aim() -> void:
	var target: Vector3 = look_target
	if is_inside_tree() and get_parent() is Node3D:
		target = (get_parent() as Node3D).global_transform * look_target
		if global_position.is_equal_approx(target):
			return
		look_at(target, Vector3.UP)


func _on_settings_changed(key: StringName) -> void:
	if key == &"brightness":
		_apply_glow()
