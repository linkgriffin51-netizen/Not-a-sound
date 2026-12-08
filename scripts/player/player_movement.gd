class_name PlayerMovement
extends Node
## Movement states, crouch, sprint, stamina, winded (tech.md 5.1; brief 5.1; sound.md 3.1, 7.1).
## Moves the Player body with move_and_slide in the physics frame. Reads Controls only.

signal stance_changed(crouched: bool)

## Speeds by state, m/s (brief 5.1). Digital: any stick deflection gives the full speed.
@export var walk_speed: float = 2.2
@export var sprint_speed: float = 4.6
@export var crouch_speed: float = 1.1
## Full speed in accel_time_s, stop in stop_time_s.
@export var accel_time_s: float = 0.15
@export var stop_time_s: float = 0.12
@export var gravity: float = 20.0
## Body and eyes (brief 5.1): capsule heights and eye heights standing / crouched.
@export var stand_height_m: float = 1.75
@export var crouch_height_m: float = 1.10
@export var stand_eye_m: float = 1.60
@export var crouch_eye_m: float = 0.95
@export var crouch_transition_s: float = 0.25
## Stamina (brief 5.1): seconds of sprint from full; regen delay; empty to full.
@export var stamina_s: float = 5.0
@export var stamina_regen_delay_s: float = 1.0
@export var stamina_refill_s: float = 8.0
## Winded: no sprint for winded_s, one EVENT pant per pant_interval_s (brief 5.1, 6.3).
@export var winded_s: float = 4.0
@export var pant_interval_s: float = 1.0
@export var pant_count: int = 4
@export var pant_loudness: float = 0.20
## Stance change (sound.md 3.1): cloth rustle as an EVENT of 0.02.
@export var stance_loudness: float = 0.02
@export var stance_pitch_crouch: float = 0.95
@export var stance_pitch_stand: float = 1.05
@export var stance_sound_height_m: float = 1.0
## Sound hooks (sound.md Appendix A).
@export var sfx_cloth: StringName = &"cloth_rustle"
@export var sfx_pant: StringName = &"pant_winded"

var _crouched: bool = false
var _sprinting: bool = false
var _stance_t: float = 0.0  # 0 standing .. 1 crouched (the 0.25 s transition)
var _stamina: float = 1.0
var _regen_wait_s: float = 0.0
var _winded_left_s: float = 0.0
var _pants_left: int = 0
var _pant_timer_s: float = 0.0
var _gait_speed: float = 2.2
var _silenced: bool = false
var _base_collision_layer: int = 4
var _base_collision_mask: int = 11

@onready var player: Player = owner as Player
@onready var body_shape: CollisionShape3D = owner.get_node(^"Body") as CollisionShape3D
@onready var headroom: ShapeCast3D = owner.get_node(^"Headroom") as ShapeCast3D


func _ready() -> void:
	_base_collision_layer = player.collision_layer
	_base_collision_mask = player.collision_mask
	player.eye_height = stand_eye_m
	Controls.action_pressed.connect(_on_action_pressed)
	player.flag_changed.connect(_on_flag_changed)
	Game.player_died.connect(_on_player_died)
	_apply_stance_shape()


func _physics_process(delta: float) -> void:
	_update_stance(delta)
	_update_stamina(delta)
	_update_winded(delta)
	var state: StringName = player.get_movement_state()
	if state == Ids.MOVE_HIDING or state == Ids.MOVE_DEAD:
		player.intended_velocity = Vector3.ZERO
		return
	var can_move: bool = Game.is_playing() and not player.get_flag(Ids.PFLAG_BUSY)
	var stick: Vector2 = Controls.move if can_move else Vector2.ZERO
	if stick == Vector2.ZERO and _sprinting:
		_set_sprinting(false)
	_update_state(stick != Vector2.ZERO)
	_move(stick, can_move, delta)


func is_crouched() -> bool:
	return _crouched


func is_sprinting() -> bool:
	return _sprinting


func get_stamina_ratio() -> float:
	return _stamina


## Tests and debug only: sets stamina 0..1.
func set_stamina_ratio(ratio: float) -> void:
	_stamina = clampf(ratio, 0.0, 1.0)
	player.stamina_changed.emit(_stamina)


## Exit from a hiding spot: the stance is set at once (under_bed -> crouched), no sound.
func set_stance_instant(crouched: bool) -> void:
	_crouched = crouched
	_stance_t = 1.0 if crouched else 0.0
	_apply_stance_shape()
	player.eye_height = crouch_eye_m if crouched else stand_eye_m


## Movement state after a hiding exit (tech.md 5.1: crouch_idle under a bed, else idle).
func restore_after_hiding(crouched: bool) -> void:
	set_stance_instant(crouched)
	player.set_movement_state(Ids.MOVE_CROUCH_IDLE if crouched else Ids.MOVE_IDLE)


func restore_collision() -> void:
	player.collision_layer = _base_collision_layer
	player.collision_mask = _base_collision_mask


func disable_collision() -> void:
	player.collision_layer = 0
	player.collision_mask = 0


func cancel_sprint() -> void:
	_set_sprinting(false)


func silence() -> void:
	_silenced = true
	_pants_left = 0


## Is there room to stand up? (the Headroom shape cast, mask world + doors)
func has_headroom() -> bool:
	headroom.force_shapecast_update()
	return not headroom.is_colliding()


func _move(stick: Vector2, can_move: bool, delta: float) -> void:
	var basis: Basis = player.global_basis
	var forward: Vector3 = -basis.z
	forward.y = 0.0
	var right: Vector3 = basis.x
	right.y = 0.0
	var direction: Vector3 = right.normalized() * stick.x + forward.normalized() * stick.y
	var speed: float = _state_speed()
	var horizontal: Vector3 = Vector3(player.velocity.x, 0.0, player.velocity.z)
	if not can_move:
		horizontal = Vector3.ZERO
	elif direction.length_squared() > 0.0:
		_gait_speed = speed
		var target: Vector3 = direction.normalized() * speed
		horizontal = horizontal.move_toward(target, speed / maxf(accel_time_s, 0.001) * delta)
	else:
		horizontal = horizontal.move_toward(
			Vector3.ZERO, _gait_speed / maxf(stop_time_s, 0.001) * delta
		)
	player.intended_velocity = horizontal
	var vertical: float = player.velocity.y
	if player.is_on_floor():
		vertical = minf(vertical, 0.0)
	vertical -= gravity * delta
	player.velocity = Vector3(horizontal.x, vertical, horizontal.z)
	player.move_and_slide()


func _state_speed() -> float:
	if _crouched:
		return crouch_speed
	if _sprinting:
		return sprint_speed
	return walk_speed


func _update_state(moving: bool) -> void:
	var state: StringName = Ids.MOVE_IDLE
	if _crouched:
		state = Ids.MOVE_CROUCH_WALK if moving else Ids.MOVE_CROUCH_IDLE
	elif moving:
		state = Ids.MOVE_SPRINT if _sprinting else Ids.MOVE_WALK
	player.set_movement_state(state)


func _update_stance(delta: float) -> void:
	var target: float = 1.0 if _crouched else 0.0
	if is_equal_approx(_stance_t, target):
		return
	var step: float = delta / maxf(crouch_transition_s, 0.001)
	_stance_t = move_toward(_stance_t, target, step)
	_apply_stance_shape()
	if player.get_movement_state() != Ids.MOVE_HIDING:
		player.eye_height = lerpf(stand_eye_m, crouch_eye_m, _stance_t)


func _apply_stance_shape() -> void:
	var capsule: CapsuleShape3D = body_shape.shape as CapsuleShape3D
	if capsule == null:
		return
	var height: float = lerpf(stand_height_m, crouch_height_m, _stance_t)
	capsule.height = height
	body_shape.position.y = height * 0.5


func _update_stamina(delta: float) -> void:
	var before: float = _stamina
	if _sprinting and player.get_movement_state() == Ids.MOVE_SPRINT:
		_stamina = maxf(_stamina - delta / maxf(stamina_s, 0.001), 0.0)
		_regen_wait_s = stamina_regen_delay_s
		if _stamina <= 0.0:
			_become_winded()
	elif _regen_wait_s > 0.0:
		_regen_wait_s -= delta
	else:
		_stamina = minf(_stamina + delta / maxf(stamina_refill_s, 0.001), 1.0)
	if not is_equal_approx(before, _stamina):
		player.stamina_changed.emit(_stamina)


func _become_winded() -> void:
	_set_sprinting(false)
	_winded_left_s = winded_s
	_pants_left = pant_count
	_pant_timer_s = 0.0
	player.set_flag(Ids.PFLAG_WINDED, true)


func _update_winded(delta: float) -> void:
	if _winded_left_s <= 0.0:
		return
	if _pants_left > 0 and not _silenced:
		_pant_timer_s -= delta
		if _pant_timer_s <= 0.0:
			_pant_timer_s += pant_interval_s
			_pants_left -= 1
			Sfx.play_noise(sfx_pant, player.get_eye_position(), player, pant_loudness)
	_winded_left_s -= delta
	if _winded_left_s <= 0.0:
		_winded_left_s = 0.0
		player.set_flag(Ids.PFLAG_WINDED, false)


func _set_sprinting(value: bool) -> void:
	if _sprinting == value:
		return
	_sprinting = value
	if value:
		Game.request_tutorial(Ids.TUT_SPRINT)


func _set_crouched(value: bool) -> void:
	if _crouched == value:
		return
	_crouched = value
	if value:
		_set_sprinting(false)
	var pitch: float = stance_pitch_crouch if value else stance_pitch_stand
	if not _silenced:
		var at: Vector3 = player.global_position + Vector3.UP * stance_sound_height_m
		Sfx.play_noise(sfx_cloth, at, player, stance_loudness, 0.0, pitch)
	stance_changed.emit(value)


func _can_act() -> bool:
	var state: StringName = player.get_movement_state()
	return Game.is_playing() and state != Ids.MOVE_HIDING and state != Ids.MOVE_DEAD


func _on_action_pressed(action: StringName) -> void:
	if not _can_act():
		return
	if action == &"crouch":
		if not _crouched:
			_set_crouched(true)
		elif has_headroom():
			_set_crouched(false)
	elif action == &"sprint":
		_on_sprint_pressed()


func _on_sprint_pressed() -> void:
	if _sprinting:
		_set_sprinting(false)
		return
	if _crouched:
		if not has_headroom():
			return
		_set_crouched(false)
	var moving: bool = Controls.move != Vector2.ZERO
	var allowed: bool = (
		moving
		and _stamina > 0.0
		and not player.get_flag(Ids.PFLAG_WINDED)
		and not player.get_flag(Ids.PFLAG_BUSY)
	)
	if allowed:
		_set_sprinting(true)


func _on_flag_changed(flag: StringName, value: bool) -> void:
	if flag == Ids.PFLAG_BUSY and value:
		_set_sprinting(false)


func _on_player_died(_cause: StringName) -> void:
	_set_sprinting(false)
	player.velocity = Vector3.ZERO
	player.intended_velocity = Vector3.ZERO
	player.set_movement_state(Ids.MOVE_DEAD)
