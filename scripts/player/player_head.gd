class_name PlayerHead
extends Node3D
## Pitch, head bob, screen shake and recoil (tech.md 5.1; level_art B4). Sits at the eye height; the
## yaw is on the Player body. Bob and shake are applied to the Head itself, so the camera, the glow
## and the viewmodel move with it.

## Pitch range in degrees (brief 5.1).
@export var pitch_min_deg: float = -75.0
@export var pitch_max_deg: float = 75.0
## Head bob: the dip on each footstep, by gait (level_art B4).
@export var bob_walk_m: float = 0.02
@export var bob_sprint_m: float = 0.04
@export var bob_crouch_m: float = 0.012
## The dip returns over the step interval of the gait (brief 5.1; sound.md 3.1 on the stairs).
@export var step_interval_s: Dictionary = {&"walk": 0.45, &"sprint": 0.33, &"crouch_walk": 0.64}
@export
var stairs_step_interval_s: Dictionary = {&"walk": 0.30, &"sprint": 0.22, &"crouch_walk": 0.30}
## One short roll kick on these cues, felt anywhere in the house (tech.md 5.1, level_art B4).
@export var cue_shake_roll_deg: float = 0.4
@export var cue_shake_s: float = 0.15
@export var shake_cues: Array[StringName] = [&"s2_blow_1", &"s2_blow_2", &"s2_burst"]

var pitch_deg: float = 0.0

var _limit_min_deg: float = -75.0
var _limit_max_deg: float = 75.0
var _bob_amount_m: float = 0.0
var _bob_interval_s: float = 0.45
var _bob_time_s: float = 0.0
var _shake_roll_deg: float = 0.0
var _shake_duration_s: float = 0.0
var _shake_time_s: float = 0.0
var _recoil_deg: float = 0.0
var _recoil_recover_s: float = 0.3
var _recoil_time_s: float = 0.0
var _last_gait: StringName = Ids.MOVE_WALK

@onready var player: Player = owner as Player


func _ready() -> void:
	_limit_min_deg = pitch_min_deg
	_limit_max_deg = pitch_max_deg
	player.stepped.connect(_on_stepped)
	player.movement_state_changed.connect(_on_movement_state_changed)
	Game.cue_fired.connect(_on_cue_fired)


func _physics_process(delta: float) -> void:
	_bob_time_s += delta
	_shake_time_s += delta
	_recoil_time_s += delta
	position.y = player.eye_height + get_bob_offset()
	rotation.x = deg_to_rad(pitch_deg + _get_recoil_offset())
	rotation.z = deg_to_rad(get_shake_roll())


## A look change in degrees, clamped to the current pitch range.
func add_pitch(delta_deg: float) -> void:
	set_pitch(pitch_deg + delta_deg)


func set_pitch(value_deg: float) -> void:
	pitch_deg = clampf(value_deg, _limit_min_deg, _limit_max_deg)


## Hiding narrows the pitch range to the spot kind's (brief 7).
func set_pitch_limits(min_deg: float, max_deg: float) -> void:
	_limit_min_deg = min_deg
	_limit_max_deg = max_deg
	set_pitch(pitch_deg)


func reset_pitch_limits() -> void:
	_limit_min_deg = pitch_min_deg
	_limit_max_deg = pitch_max_deg
	set_pitch(pitch_deg)


## Death camera: any pitch, ignoring the limits.
func force_pitch(value_deg: float) -> void:
	pitch_deg = clampf(value_deg, -89.0, 89.0)


## Instant pitch kick that eases back over recover_s (brief 5.4: 3 degrees, 0.3 s).
func add_recoil(pitch_degrees: float, recover_s: float) -> void:
	_recoil_deg = pitch_degrees
	_recoil_recover_s = maxf(recover_s, 0.01)
	_recoil_time_s = 0.0


## One roll kick that decays to zero in duration_s. Kicks do not stack beyond the largest.
func add_shake(roll_degrees: float, duration_s: float) -> void:
	if absf(roll_degrees) < absf(get_shake_roll()):
		return
	var sign_value: float = 1.0 if randf() < 0.5 else -1.0
	_shake_roll_deg = absf(roll_degrees) * sign_value
	_shake_duration_s = maxf(duration_s, 0.01)
	_shake_time_s = 0.0


## Current roll of the shake in degrees.
func get_shake_roll() -> float:
	if _shake_time_s >= _shake_duration_s:
		return 0.0
	return _shake_roll_deg * (1.0 - _shake_time_s / _shake_duration_s)


## Current vertical bob offset in metres (<= 0: the camera dips, then returns).
func get_bob_offset() -> float:
	if _bob_time_s >= _bob_interval_s:
		return 0.0
	var t: float = _bob_time_s / _bob_interval_s
	return -_bob_amount_m * (1.0 - t * t * (3.0 - 2.0 * t))


func _get_recoil_offset() -> float:
	if _recoil_time_s >= _recoil_recover_s:
		return 0.0
	var t: float = _recoil_time_s / _recoil_recover_s
	return _recoil_deg * (1.0 - t) * (1.0 - t)


func _on_stepped(surface_id: StringName, _hazard_type: StringName, _loudness: float) -> void:
	var gait: StringName = _last_gait
	var amount: float = bob_walk_m
	if gait == Ids.MOVE_SPRINT:
		amount = bob_sprint_m
	elif gait == Ids.MOVE_CROUCH_WALK:
		amount = bob_crouch_m
	var table: Dictionary = (
		stairs_step_interval_s if surface_id == Ids.SURFACE_STAIRS else step_interval_s
	)
	_bob_amount_m = amount
	_bob_interval_s = maxf(float(table.get(gait, 0.45)), 0.05)
	_bob_time_s = 0.0


func _on_movement_state_changed(state: StringName, _previous: StringName) -> void:
	if state == Ids.MOVE_WALK or state == Ids.MOVE_SPRINT or state == Ids.MOVE_CROUCH_WALK:
		_last_gait = state


func _on_cue_fired(cue_id: StringName) -> void:
	if shake_cues.has(cue_id) and Game.is_playing():
		add_shake(cue_shake_roll_deg, cue_shake_s)
