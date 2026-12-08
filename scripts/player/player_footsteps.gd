class_name PlayerFootsteps
extends Node
## Stride counter, surface probe, creaky zones, scuffs, landing and bumps (tech.md 5.1, 4.7;
## sound.md 3.1; brief 5.1, 6.3). Every footstep is an EVENT: Sfx.play_noise with the surface's walk
## loudness times the gait factor; the layers are Sfx.play only.

## Strides in metres by gait, on the flat and on the stair ramp (brief 5.1, sound.md 3.1).
@export var strides: Dictionary = {&"walk": 1.0, &"sprint": 1.5, &"crouch_walk": 0.7}
@export var stairs_strides: Dictionary = {&"walk": 0.667, &"sprint": 1.0, &"crouch_walk": 0.333}
## Footstep loudness factor by gait (brief 6.3).
@export var loudness_factors: Dictionary = {&"walk": 1.0, &"sprint": 2.4, &"crouch_walk": 0.3}
## Volume offset (dB) and pitch by gait (sound.md 3.1).
@export var gait_volume_db: Dictionary = {&"walk": 0.0, &"sprint": 6.0, &"crouch_walk": -10.0}
@export var gait_pitch: Dictionary = {&"walk": 1.0, &"sprint": 1.05, &"crouch_walk": 0.94}
## Alternate feet: odd steps x odd_foot_pitch, even steps x even_foot_pitch.
@export var odd_foot_pitch: float = 0.985
@export var even_foot_pitch: float = 1.015
## Every footstep caller adds a random +/- this many dB (sound.md 0.5).
@export var step_random_db: float = 1.0
## Cloth layers: crouched, 0.08 s after the step at -4 dB; sprinting, odd steps at +3 dB, pitch 1.15.
@export var crouch_cloth_delay_s: float = 0.08
@export var crouch_cloth_db: float = -4.0
@export var sprint_cloth_db: float = 3.0
@export var sprint_cloth_pitch: float = 1.15
## Creaky zones (brief 6.3): loudness by gait for creaky_board / creaky_tread, volume by gait.
@export var board_creak_loudness: Dictionary = {&"crouch_walk": 0.08, &"walk": 0.30, &"sprint": 0.45}
@export var tread_creak_loudness: Dictionary = {&"crouch_walk": 0.10, &"walk": 0.32, &"sprint": 0.50}
@export var creak_volume_db: Dictionary = {&"crouch_walk": -10.0, &"walk": 0.0, &"sprint": 4.0}
@export var creak_cooldown_s: float = 0.5
## No silent shuffling: after this long standing still the first step comes at half a stride.
@export var standstill_s: float = 1.0
## Stop step: horizontal speed under stop_speed for stop_hold_s.
@export var stop_speed: float = 0.2
@export var stop_hold_s: float = 0.12
## Turn scuff (sound.md 3.1): standing, yaw change >= turn_deg within turn_window_s, cooldown.
@export var turn_deg: float = 70.0
@export var turn_window_s: float = 0.6
@export var turn_cooldown_s: float = 1.2
@export var turn_loudness: float = 0.02
@export var turn_debris_db: float = -8.0
## Turn scuff by surface: [volume_db, pitch].
@export var turn_surface: Dictionary = {
	&"wood": [0.0, 1.0],
	&"stairs": [0.0, 1.0],
	&"tile": [0.0, 1.1],
	&"concrete": [0.0, 0.9],
	&"carpet": [-6.0, 0.8],
}
## Sprint stop: foot scuff at +6 dB with the last step (LAYER).
@export var sprint_stop_db: float = 6.0
## Landing after this long off the floor: surface group +4 dB, pitch 0.9, as one sprint step.
@export var landing_air_s: float = 0.25
@export var landing_db: float = 4.0
@export var landing_pitch: float = 0.9
## Bump into the house: normal against velocity (dot below bump_dot) at bump_speed or more.
@export var bump_dot: float = -0.7
@export var bump_speed: float = 2.0
@export var bump_cooldown_s: float = 1.0
@export var bump_cloth_db: float = 6.0
@export var bump_scuff_db: float = 2.0
@export var bump_chest_m: float = 1.2
@export var bump_sprint_db: float = 2.0
@export var bump_sprint_pitch: float = 0.8
## Sound hooks (sound.md Appendix A).
@export var sfxp_footstep: StringName = &"footstep_"
@export var sfx_creak_board: StringName = &"creak_board"
@export var sfx_creak_tread: StringName = &"creak_tread"
@export var sfx_scuff: StringName = &"foot_scuff"
@export var sfx_cloth: StringName = &"cloth_rustle"

var _accumulator: float = 0.0
var _step_count: int = 0
var _still_s: float = 1000.0
var _slow_s: float = 0.0
var _air_s: float = 0.0
var _last_position: Vector3 = Vector3.ZERO
var _has_last: bool = false
var _gait: StringName = Ids.MOVE_WALK
var _current_zone: HazardZone = null
var _zone_creak_time: Dictionary = {}  # HazardZone instance id (int) -> time_s of its last creak
var _time_s: float = 0.0
var _turn_samples: Array[Vector2] = []  # x: time_s, y: yaw_total_deg
var _turn_cooldown_left_s: float = 0.0
var _bump_cooldown_left_s: float = 0.0
var _pending_cloth: Array[Vector2] = []  # x: due time_s, y: pitch (crouched cloth layer)
var _last_surface: StringName = Ids.SURFACE_WOOD
var _silenced: bool = false

@onready var player: Player = owner as Player


func _ready() -> void:
	player.movement_state_changed.connect(_on_movement_state_changed)


func _physics_process(delta: float) -> void:
	_time_s += delta
	_turn_cooldown_left_s = maxf(_turn_cooldown_left_s - delta, 0.0)
	_bump_cooldown_left_s = maxf(_bump_cooldown_left_s - delta, 0.0)
	_play_pending_cloth()
	var position: Vector3 = player.global_position
	if not _has_last:
		_last_position = position
		_has_last = true
	var travelled: Vector3 = position - _last_position
	travelled.y = 0.0
	_last_position = position
	var state: StringName = player.get_movement_state()
	if _silenced or state == Ids.MOVE_HIDING or state == Ids.MOVE_DEAD:
		_current_zone = null
		_turn_samples.clear()
		return
	if not player.is_on_floor():
		_air_s += delta
		return
	if _air_s >= landing_air_s:
		_land()
	_air_s = 0.0
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var distance: float = travelled.length()
	var moving: bool = distance > 0.0005
	_track_zone(space, moving)
	_check_bump()
	_check_turn(state)
	_count_stride(space, distance, delta)


## Warp: forget the last position so no distance is counted across the jump.
func reset_tracking() -> void:
	_has_last = false
	_current_zone = null
	_still_s = standstill_s
	_turn_samples.clear()


func silence() -> void:
	_silenced = true
	_pending_cloth.clear()


func get_stride(surface_id: StringName) -> float:
	var table: Dictionary = stairs_strides if surface_id == Ids.SURFACE_STAIRS else strides
	return float(table.get(_gait, 1.0))


## Lands one step of the current gait now (probe, EVENT, layers, `stepped`).
func land_step(
	space: PhysicsDirectSpaceState3D, volume_db: float = 0.0, pitch: float = 1.0
) -> SurfaceProbe.Hit:
	var feet: Vector3 = player.get_feet_position()
	var hit: SurfaceProbe.Hit = SurfaceProbe.probe(space, feet)
	var gait: StringName = _gait
	var group: StringName = StringName(String(sfxp_footstep) + String(hit.surface_id))
	var loudness: float = Sfx.get_noise_loudness(group) * float(loudness_factors.get(gait, 1.0))
	_step_count += 1
	var foot_pitch: float = odd_foot_pitch if _step_count % 2 == 1 else even_foot_pitch
	var db: float = (
		float(gait_volume_db.get(gait, 0.0))
		+ volume_db
		+ randf_range(-step_random_db, step_random_db)
	)
	var final_pitch: float = float(gait_pitch.get(gait, 1.0)) * foot_pitch * pitch
	Sfx.play_noise(group, feet, player, loudness, db, final_pitch)
	if gait == Ids.MOVE_CROUCH_WALK:
		_pending_cloth.append(Vector2(_time_s + crouch_cloth_delay_s, 1.0))
	elif gait == Ids.MOVE_SPRINT and _step_count % 2 == 1:
		Sfx.play(sfx_cloth, _chest(), sprint_cloth_db, sprint_cloth_pitch)
	player.stepped.emit(hit.surface_id, hit.hazard_type, loudness)
	return hit


func _count_stride(space: PhysicsDirectSpaceState3D, distance: float, delta: float) -> void:
	var speed: float = distance / maxf(delta, 0.0001)
	if speed < stop_speed:
		_slow_s += delta
	else:
		_slow_s = 0.0
	if distance <= 0.0005:
		_still_s += delta
		_check_stop_step(space)
		return
	var stride: float = get_stride(_surface_guess(space))
	if _is_moving_gait(player.get_movement_state()):
		if _still_s >= standstill_s:
			_accumulator = maxf(_accumulator, stride * 0.5)
		_still_s = 0.0
	_accumulator += distance
	if _accumulator >= stride:
		_accumulator -= stride
		land_step(space)
	_check_stop_step(space)


func _check_stop_step(space: PhysicsDirectSpaceState3D) -> void:
	if _slow_s < stop_hold_s or _accumulator <= 0.0:
		return
	if _gait != Ids.MOVE_WALK and _gait != Ids.MOVE_CROUCH_WALK:
		return
	if _accumulator >= get_stride(_last_surface) * 0.5:
		land_step(space)
		_accumulator = 0.0


## Creaky zones are never missed and never doubled (tech.md 5.1 rule 3).
func _track_zone(space: PhysicsDirectSpaceState3D, moving: bool) -> void:
	var zone: HazardZone = SurfaceProbe.creaky_at(space, player.get_feet_position())
	if zone == _current_zone:
		return
	_current_zone = zone
	if zone == null or not moving:
		return
	var key: int = zone.get_instance_id()
	var last: float = float(_zone_creak_time.get(key, -1000.0))
	if _time_s - last < creak_cooldown_s:
		return
	_zone_creak_time[key] = _time_s
	land_step(space)
	var tread: bool = zone.zone_type == "creaky_tread"
	var table: Dictionary = tread_creak_loudness if tread else board_creak_loudness
	var group: StringName = sfx_creak_tread if tread else sfx_creak_board
	var loudness: float = float(table.get(_gait, 0.30))
	var db: float = float(creak_volume_db.get(_gait, 0.0))
	Sfx.play_noise(group, player.get_feet_position(), zone, loudness, db)
	_accumulator = 0.0


func _check_turn(state: StringName) -> void:
	var standing: bool = state == Ids.MOVE_IDLE or state == Ids.MOVE_WALK
	var crouched: bool = state == Ids.MOVE_CROUCH_IDLE or state == Ids.MOVE_CROUCH_WALK
	_turn_samples.append(Vector2(_time_s, player.yaw_total_deg))
	while not _turn_samples.is_empty() and _time_s - _turn_samples[0].x > turn_window_s:
		_turn_samples.remove_at(0)
	if (not standing and not crouched) or _turn_cooldown_left_s > 0.0:
		return
	var turned: float = absf(player.yaw_total_deg - _turn_samples[0].y)
	if turned < turn_deg:
		return
	_turn_cooldown_left_s = turn_cooldown_s
	_turn_samples.clear()
	var feet: Vector3 = player.get_feet_position()
	if crouched:
		Sfx.play(sfx_cloth, _chest())
		return
	var hit: SurfaceProbe.Hit = SurfaceProbe.probe(player.get_world_3d().direct_space_state, feet)
	if hit.surface_id == Ids.SURFACE_DEBRIS:
		var group: StringName = StringName(String(sfxp_footstep) + String(hit.surface_id))
		Sfx.play_noise(group, feet, player, turn_loudness, turn_debris_db)
		return
	var row: Array = turn_surface.get(hit.surface_id, [0.0, 1.0])
	Sfx.play_noise(sfx_scuff, feet, player, turn_loudness, float(row[0]), float(row[1]))


func _check_bump() -> void:
	if _bump_cooldown_left_s > 0.0:
		return
	var wanted: Vector3 = player.intended_velocity
	var speed: float = wanted.length()
	if speed < bump_speed:
		return
	for i: int in player.get_slide_collision_count():
		var collision: KinematicCollision3D = player.get_slide_collision(i)
		var normal: Vector3 = collision.get_normal()
		normal.y = 0.0
		if normal.length_squared() < 0.0001:
			continue
		if normal.normalized().dot(wanted / speed) >= bump_dot:
			continue
		_bump_cooldown_left_s = bump_cooldown_s
		if player.get_movement_state() == Ids.MOVE_SPRINT:
			land_step(player.get_world_3d().direct_space_state, bump_sprint_db, bump_sprint_pitch)
			_accumulator = 0.0
		else:
			Sfx.play(sfx_cloth, _chest(), bump_cloth_db)
			Sfx.play(sfx_scuff, collision.get_position(), bump_scuff_db)
		return


func _land() -> void:
	var saved: StringName = _gait
	_gait = Ids.MOVE_SPRINT
	land_step(player.get_world_3d().direct_space_state, landing_db, landing_pitch)
	_gait = saved
	_accumulator = 0.0


func _play_pending_cloth() -> void:
	while not _pending_cloth.is_empty() and _pending_cloth[0].x <= _time_s:
		var item: Vector2 = _pending_cloth.pop_front()
		if not _silenced:
			Sfx.play(sfx_cloth, _chest(), crouch_cloth_db, item.y)


func _chest() -> Vector3:
	return player.global_position + Vector3.UP * minf(bump_chest_m, player.eye_height)


## Surface for the stride length only: the stairs strides apply on the stair ramp.
func _surface_guess(space: PhysicsDirectSpaceState3D) -> StringName:
	var hit: SurfaceProbe.Hit = SurfaceProbe.probe(space, player.get_feet_position())
	_last_surface = hit.surface_id
	return hit.surface_id


func _is_moving_gait(state: StringName) -> bool:
	return state == Ids.MOVE_WALK or state == Ids.MOVE_SPRINT or state == Ids.MOVE_CROUCH_WALK


func _on_movement_state_changed(state: StringName, previous: StringName) -> void:
	if _is_moving_gait(state):
		_gait = state
	if previous == Ids.MOVE_SPRINT and state == Ids.MOVE_IDLE and not _silenced:
		Sfx.play(sfx_scuff, player.get_feet_position(), sprint_stop_db)
