class_name Player
extends PlayerBase
## The player (tech.md 5.1). Applies yaw (unlimited; limited around the view direction while hiding),
## owns the flag dictionary (PlayerBase) and the player glow, and forwards the PlayerBase calls to its
## components. The components are its children (scenes/player/player.tscn).

## Look: degrees of turn per reference pixel of drag at sensitivity 1.0 (brief 5.1, tech.md 3.3).
@export var look_deg_per_px: float = 0.18
## Glow energy factor while hiding (level_art B2.4: halved inside hiding spots).
@export var glow_hiding_factor: float = 1.0

## Horizontal velocity the movement asked for this frame, before move_and_slide (the bump rule).
var intended_velocity: Vector3 = Vector3.ZERO
## Unwrapped yaw in degrees: every turn adds to it (the turn-scuff rule of sound.md 3.1).
var yaw_total_deg: float = 0.0

var _silenced: bool = false
var _view_limited: bool = false
var _view_center_yaw_deg: float = 0.0
var _view_offset_yaw_deg: float = 0.0
var _view_yaw_limit_deg: float = 180.0
var _look: LookSettings = null

@onready var head: PlayerHead = $Head as PlayerHead
@onready var camera: Camera3D = $Head/Camera as Camera3D
@onready var glow: OmniLight3D = $Head/Camera/Glow as OmniLight3D
@onready var viewmodel: PlayerViewmodel = $Head/Camera/Viewmodel as PlayerViewmodel
@onready
var flashlight: PlayerFlashlight = $Head/Camera/Viewmodel/TorchHand/Flashlight as PlayerFlashlight
@onready var movement: PlayerMovement = $Movement as PlayerMovement
@onready var footsteps: PlayerFootsteps = $Footsteps as PlayerFootsteps
@onready var interaction: PlayerInteraction = $Interaction as PlayerInteraction
@onready var hiding: PlayerHiding = $Hiding as PlayerHiding
@onready var breath: PlayerBreath = $Breath as PlayerBreath
@onready var death: PlayerDeath = $Death as PlayerDeath


func _ready() -> void:
	super()
	_look = LookSettings.get_default()
	camera.fov = _look.camera_fov
	camera.far = _look.camera_far
	camera.current = true
	glow.light_color = _look.glow_color
	glow.omni_range = _look.glow_range
	_update_glow()
	Settings.changed.connect(_on_settings_changed)
	hiding_entered.connect(_on_hiding_changed)
	hiding_exited.connect(_on_hiding_changed)
	Game.player_escaped.connect(_on_player_escaped)


func _physics_process(_delta: float) -> void:
	var look: Vector2 = Controls.consume_look()
	if get_movement_state() == Ids.MOVE_DEAD or look == Vector2.ZERO:
		return
	var scale: float = look_deg_per_px * Settings.look_sensitivity
	turn_by(-look.x * scale)
	head.add_pitch(-look.y * scale)


## Yaw in degrees (rotation of the body around +Y).
func get_yaw_deg() -> float:
	return rad_to_deg(rotation.y)


## Sets the yaw directly (hiding moves, the death camera). Counts toward yaw_total_deg.
func set_yaw_deg(yaw_deg: float) -> void:
	var delta_deg: float = wrapf(yaw_deg - get_yaw_deg(), -180.0, 180.0)
	yaw_total_deg += delta_deg
	rotation.y = deg_to_rad(yaw_deg)


## A look turn: free, or clamped around the view centre while limits are set (hiding).
func turn_by(delta_deg: float) -> void:
	if not _view_limited:
		set_yaw_deg(get_yaw_deg() + delta_deg)
		return
	_view_offset_yaw_deg = clampf(
		_view_offset_yaw_deg + delta_deg, -_view_yaw_limit_deg, _view_yaw_limit_deg
	)
	set_yaw_deg(_view_center_yaw_deg + _view_offset_yaw_deg)


## Hiding: look is clamped to yaw_limit_deg around center_yaw_deg and to the pitch range.
func set_view_limits(
	center_yaw_deg: float, yaw_limit_deg: float, pitch_min_deg: float, pitch_max_deg: float
) -> void:
	if not _view_limited:
		_view_offset_yaw_deg = 0.0
	_view_limited = true
	_view_center_yaw_deg = center_yaw_deg
	_view_yaw_limit_deg = maxf(yaw_limit_deg, 0.0)
	_view_offset_yaw_deg = clampf(_view_offset_yaw_deg, -_view_yaw_limit_deg, _view_yaw_limit_deg)
	set_yaw_deg(_view_center_yaw_deg + _view_offset_yaw_deg)
	head.set_pitch_limits(pitch_min_deg, pitch_max_deg)


func clear_view_limits() -> void:
	_view_limited = false
	_view_offset_yaw_deg = 0.0
	head.reset_pitch_limits()


func is_view_limited() -> bool:
	return _view_limited


func get_view_center_yaw_deg() -> float:
	return _view_center_yaw_deg


## Ground rule 8: true after player_escaped and from DEATH_CUT_S after player_died. The sound
## components play nothing and stop their timers while it is true.
func is_silenced() -> bool:
	return _silenced


func silence() -> void:
	if _silenced:
		return
	_silenced = true
	footsteps.silence()
	breath.silence()
	flashlight.silence()
	movement.silence()


func is_dead() -> bool:
	return get_movement_state() == Ids.MOVE_DEAD


func get_glow_energy() -> float:
	return glow.light_energy


func get_stamina_ratio() -> float:
	return movement.get_stamina_ratio()


func get_battery_ratio() -> float:
	return flashlight.get_charge_ratio()


func get_breath_ratio() -> float:
	return breath.get_breath_ratio()


func add_recoil(pitch_degrees: float, recover_s: float) -> void:
	head.add_recoil(pitch_degrees, recover_s)


func add_shake(roll_degrees: float, duration_s: float) -> void:
	head.add_shake(roll_degrees, duration_s)


func get_interaction_target() -> Interactable:
	return interaction.get_target()


## Called by the spot's interact(): the timed entry of tech.md 5.4.
func enter_hiding(spot: HidingSpotBase) -> void:
	hiding.enter(spot)


## The timed exit (the `exit_hide` action calls the same path).
func exit_hiding() -> void:
	hiding.exit()


func warp_to(position: Vector3, yaw_degrees: float) -> void:
	super(position, yaw_degrees)
	intended_velocity = Vector3.ZERO
	footsteps.reset_tracking()


## Hiding sets the spot first (entry running), clears it last (exit finished).
func set_hiding_spot_internal(spot: HidingSpotBase) -> void:
	_hiding_spot = spot
	_update_glow()


func _update_glow() -> void:
	var energy: float = _look.glow_energy * Settings.brightness
	if is_hiding():
		energy *= glow_hiding_factor
	glow.light_energy = energy


func _on_settings_changed(key: StringName) -> void:
	if key == &"brightness":
		_update_glow()


func _on_hiding_changed(_spot: HidingSpotBase) -> void:
	_update_glow()


func _on_player_escaped(_run_time_s: float) -> void:
	silence()
