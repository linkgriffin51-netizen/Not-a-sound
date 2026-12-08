class_name PlayerHiding
extends Node
## Enter / exit / peek and the view limits inside a hiding spot (tech.md 5.4; brief 7). The spot
## plays its own sounds; the player moves into the spot's view pose over the kind's enter time, out
## to its stand point over the exit time, and blends toward the peek pose while PEEK is held.

## Kind data (brief 7): Balance.HIDE_KIND_DATA; these exports only override the eye height used
## when a spot kind is unknown.
@export var default_eye_height_m: float = 1.55
## Standing / crouched eye heights after an exit (brief 5.1).
@export var stand_eye_m: float = 1.60
@export var crouch_eye_m: float = 0.95

var _spot: HidingSpotBase = null
var _phase: StringName = &""  # entering, inside, exiting
var _phase_elapsed_s: float = 0.0
var _phase_duration_s: float = 1.0
var _from_position: Vector3 = Vector3.ZERO
var _from_yaw_deg: float = 0.0
var _from_eye_m: float = 1.6
var _from_pitch_deg: float = 0.0
var _to_position: Vector3 = Vector3.ZERO
var _to_eye_m: float = 1.6
var _torn: bool = false
var _peek_amount: float = 0.0
var _peeking: bool = false

@onready var player: Player = owner as Player


func _ready() -> void:
	Controls.action_pressed.connect(_on_action_pressed)
	Controls.action_released.connect(_on_action_released)
	Controls.action_cancelled.connect(_on_action_cancelled)


func _physics_process(delta: float) -> void:
	if _spot == null:
		return
	if not is_instance_valid(_spot):
		_abandon()
		return
	if player.is_dead():
		return  # the death camera owns the view now
	match _phase:
		&"entering":
			_tick_enter(delta)
		&"inside":
			_tick_inside(delta)
		&"exiting":
			_tick_exit(delta)


func get_spot() -> HidingSpotBase:
	return _spot


## Inside and the entry has finished.
func is_inside() -> bool:
	return _phase == &"inside"


func is_torn() -> bool:
	return _torn


func get_peek_amount() -> float:
	return _peek_amount


## enter_hiding(spot) (tech.md 5.4): rejected if already hiding or busy.
func enter(spot: HidingSpotBase) -> void:
	if spot == null or _spot != null or player.is_hiding():
		return
	if player.get_flag(Ids.PFLAG_BUSY) or player.is_dead() or not Game.is_playing():
		return
	_spot = spot
	_torn = false
	_peek_amount = 0.0
	_peeking = false
	player.set_hiding_spot_internal(spot)
	player.set_movement_state(Ids.MOVE_HIDING)
	player.movement.cancel_sprint()
	player.flashlight.force_off_for_hiding()
	player.set_flag(Ids.PFLAG_PISTOL_DRAWN, false)
	player.set_flag(Ids.PFLAG_RELOADING, false)
	player.movement.disable_collision()
	player.velocity = Vector3.ZERO
	player.intended_velocity = Vector3.ZERO
	spot.tear_started.connect(_on_tear_started)
	spot.begin_enter(player)
	var view: Transform3D = spot.get_view_transform()
	_from_position = player.global_position
	_from_yaw_deg = player.get_yaw_deg()
	_from_eye_m = player.eye_height
	_from_pitch_deg = player.head.pitch_deg
	_to_eye_m = _kind_value(&"eye_height", default_eye_height_m)
	_to_position = view.origin - Vector3.UP * _to_eye_m
	_start_phase(&"entering", _kind_value(&"enter_s", 0.8))


## The `exit_hide` action: only once inside, not while torn open, not while peeking out of it.
func exit() -> void:
	if _phase != &"inside" or _torn or player.is_dead():
		return
	_end_peek_now()
	_spot.begin_exit(player)
	_from_position = player.global_position
	_from_yaw_deg = player.get_yaw_deg()
	_from_eye_m = player.eye_height
	_to_position = _spot.get_exit_position()
	_to_eye_m = crouch_eye_m if _is_under_bed() else stand_eye_m
	player.clear_view_limits()
	_start_phase(&"exiting", _kind_value(&"exit_s", 0.6))


func _start_phase(phase: StringName, duration_s: float) -> void:
	_phase = phase
	_phase_elapsed_s = 0.0
	_phase_duration_s = maxf(duration_s, 0.001)


func _tick_enter(delta: float) -> void:
	_phase_elapsed_s += delta
	var t: float = _smooth(clampf(_phase_elapsed_s / _phase_duration_s, 0.0, 1.0))
	var view_yaw: float = _yaw_of(_spot.get_view_transform())
	player.global_position = _from_position.lerp(_to_position, t)
	player.set_yaw_deg(_from_yaw_deg + wrapf(view_yaw - _from_yaw_deg, -180.0, 180.0) * t)
	player.eye_height = lerpf(_from_eye_m, _to_eye_m, t)
	player.head.set_pitch(lerpf(_from_pitch_deg, 0.0, t))
	if _phase_elapsed_s < _phase_duration_s:
		return
	_phase = &"inside"
	_apply_limits()
	_spot.finish_enter(player)
	player.hiding_entered.emit(_spot)
	Game.request_tutorial(Ids.TUT_PEEK)


func _tick_inside(delta: float) -> void:
	var open_s: float = _kind_value(&"peek_open_s", 0.3)
	var close_s: float = _kind_value(&"peek_close_s", 0.2)
	if _peeking:
		_peek_amount = minf(_peek_amount + delta / maxf(open_s, 0.001), 1.0)
	else:
		_peek_amount = maxf(_peek_amount - delta / maxf(close_s, 0.001), 0.0)
	_spot.set_peek_amount(_peek_amount)
	var pose: Transform3D = _spot.get_view_transform().interpolate_with(
		_spot.get_peek_transform(), _peek_amount
	)
	player.global_position = pose.origin - Vector3.UP * player.eye_height
	_apply_limits()


func _tick_exit(delta: float) -> void:
	_phase_elapsed_s += delta
	var t: float = _smooth(clampf(_phase_elapsed_s / _phase_duration_s, 0.0, 1.0))
	player.global_position = _from_position.lerp(_to_position, t)
	player.eye_height = lerpf(_from_eye_m, _to_eye_m, t)
	if _phase_elapsed_s < _phase_duration_s:
		return
	var spot: HidingSpotBase = _spot
	_disconnect_spot()
	player.movement.restore_collision()
	spot.finish_exit(player)
	_spot = null
	_phase = &""
	player.set_hiding_spot_internal(null)
	player.movement.restore_after_hiding(_is_kind(spot, &"under_bed"))
	player.footsteps.reset_tracking()
	player.hiding_exited.emit(spot)


## Look limits around the view direction: the kind's normal range widened toward the peek range.
func _apply_limits() -> void:
	var yaw_limit: float = lerpf(
		_kind_value(&"yaw_deg", 25.0), _kind_value(&"peek_yaw_deg", 60.0), _peek_amount
	)
	var pitch_max: float = lerpf(
		_kind_value(&"pitch_max_deg", 15.0), _kind_value(&"peek_pitch_max_deg", 15.0), _peek_amount
	)
	var pose: Transform3D = _spot.get_view_transform().interpolate_with(
		_spot.get_peek_transform(), _peek_amount
	)
	player.set_view_limits(
		_yaw_of(pose), yaw_limit, _kind_value(&"pitch_min_deg", -15.0), pitch_max
	)


func _begin_peek() -> void:
	if _phase != &"inside" or _torn or _peeking:
		return
	_peeking = true
	player.set_flag(Ids.PFLAG_PEEKING, true)
	_spot.begin_peek()


func _end_peek_now() -> void:
	if not _peeking:
		return
	_peeking = false
	player.set_flag(Ids.PFLAG_PEEKING, false)
	if is_instance_valid(_spot):
		_spot.end_peek()


func _abandon() -> void:
	_spot = null
	_phase = &""
	_peeking = false
	_peek_amount = 0.0
	player.set_flag(Ids.PFLAG_PEEKING, false)
	player.set_hiding_spot_internal(null)
	player.clear_view_limits()
	player.movement.restore_collision()
	if not player.is_dead():
		player.movement.restore_after_hiding(false)


func _disconnect_spot() -> void:
	if is_instance_valid(_spot) and _spot.tear_started.is_connected(_on_tear_started):
		_spot.tear_started.disconnect(_on_tear_started)


func _kind_value(key: StringName, fallback: float) -> float:
	if _spot == null:
		return fallback
	var data: Dictionary = Balance.HIDE_KIND_DATA.get(StringName(_spot.kind), {})
	return float(data.get(String(key), fallback))


func _is_under_bed() -> bool:
	return _is_kind(_spot, &"under_bed")


func _is_kind(spot: HidingSpotBase, kind: StringName) -> bool:
	return spot != null and is_instance_valid(spot) and StringName(spot.kind) == kind


func _yaw_of(pose: Transform3D) -> float:
	var forward: Vector3 = -pose.basis.z
	return rad_to_deg(atan2(-forward.x, -forward.z))


func _smooth(t: float) -> float:
	return t * t * (3.0 - 2.0 * t)


func _on_tear_started() -> void:
	_torn = true


func _on_action_pressed(action: StringName) -> void:
	if _spot == null:
		return
	if action == &"exit_hide":
		exit()
	elif action == &"peek":
		_begin_peek()


func _on_action_released(action: StringName, _held_s: float) -> void:
	if action == &"peek" and not _torn:
		_end_peek_now()


func _on_action_cancelled(action: StringName) -> void:
	if action == &"peek" and not _torn:
		_end_peek_now()
