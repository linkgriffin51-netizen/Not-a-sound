class_name PlayerViewmodel
extends Node3D
## The left hand and torch (tech.md 5.1; level_art B5.2): visibility, sway, bob, drift, the click dip,
## the battery-swap drop, the sprint pose, the lens material and the hand fill light. Hides meshes
## only, never the lights. WeaponMount is left empty for the gun package (section 11).

## Trail of the camera rotation (seconds of lag; max offset in metres).
@export var trail_lag_s: float = 0.05
@export var trail_max_m: float = 0.01
## Metres of trail offset per degree of lag.
@export var trail_m_per_deg: float = 0.002
## Bob on each footstep (metres; walk value also used crouched).
@export var bob_walk_m: float = 0.006
@export var bob_sprint_m: float = 0.012
@export var bob_return_s: float = 0.3
## Breathing drift.
@export var drift_m: float = 0.002
@export var drift_hz: float = 0.25
## Click: the thumb presses, the torch dips.
@export var click_dip_m: float = 0.005
@export var click_dip_s: float = 0.08
## Battery swap (2.0 s): out of frame by swap_out_s, back by swap_back_s.
@export var swap_drop_m: float = 0.25
@export var swap_out_s: float = 0.2
@export var swap_back_s: float = 1.8
@export var swap_total_s: float = 2.0
## Sprint pose: drops and tilts outward; the beam swings with it.
@export var sprint_drop_m: float = 0.03
@export var sprint_tilt_deg: float = 15.0
@export var sprint_blend_s: float = 0.2
## Lens: lit material and the dark atlas cell used when off (level_art B5.2).
@export var lens_on_material: Material = preload("res://assets/materials/flat_lens_on.tres")
@export var lens_off_material: Material = preload("res://assets/materials/viewmodel_atlas.tres")

var _rest: Transform3D = Transform3D.IDENTITY
var _trail_basis: Quaternion = Quaternion.IDENTITY
var _trail_ready: bool = false
var _trail_offset: Vector3 = Vector3.ZERO
var _bob_amount: float = 0.0
var _bob_time_s: float = 10.0
var _drift_time_s: float = 0.0
var _click_time_s: float = 10.0
var _swap_time_s: float = -1.0
var _sprint_t: float = 0.0
var _lens_lit: bool = false

@onready var player: Player = owner as Player
@onready var torch_hand: Node3D = $TorchHand as Node3D
@onready var meshes: Node3D = $TorchHand/Meshes as Node3D
@onready var lens: MeshInstance3D = $TorchHand/Meshes/Lens as MeshInstance3D
@onready var flashlight: PlayerFlashlight = $TorchHand/Flashlight as PlayerFlashlight
@onready var hand_fill: OmniLight3D = $TorchHand/HandFill as OmniLight3D
@onready var beam_dust: CPUParticles3D = get_node_or_null(^"TorchHand/BeamDust") as CPUParticles3D


func _ready() -> void:
	_rest = torch_hand.transform
	player.stepped.connect(_on_stepped)
	flashlight.clicked.connect(_on_clicked)
	flashlight.swap_started.connect(_on_swap_started)
	flashlight.swap_finished.connect(_on_swap_finished)
	_set_lens(false)
	hand_fill.visible = false
	_update_visibility()


func _process(delta: float) -> void:
	_update_visibility()
	_update_lights()
	_bob_time_s += delta
	_drift_time_s += delta
	_click_time_s += delta
	if _swap_time_s >= 0.0:
		_swap_time_s += delta
	var sprint_target: float = 1.0 if player.get_movement_state() == Ids.MOVE_SPRINT else 0.0
	_sprint_t = move_toward(_sprint_t, sprint_target, delta / maxf(sprint_blend_s, 0.001))
	_update_trail(delta)
	var offset: Vector3 = _trail_offset
	offset.y += _bob_offset() + _drift_offset() + _click_offset() - _swap_offset()
	offset.y -= sprint_drop_m * _sprint_t
	var tilt: Basis = Basis(Vector3.UP, deg_to_rad(sprint_tilt_deg * _sprint_t))
	torch_hand.transform = Transform3D(tilt * _rest.basis, _rest.origin + offset)


## Meshes only while playing or paused and not hiding (never on the title, reading or dead).
func should_show() -> bool:
	var state: StringName = Game.state
	var shown_state: bool = state == Ids.STATE_PLAYING or state == Ids.STATE_PAUSED
	return shown_state and not player.is_hiding() and not player.is_dead()


func _update_visibility() -> void:
	meshes.visible = should_show()


func _update_lights() -> void:
	var lit: bool = flashlight.is_lit()
	hand_fill.visible = lit
	if lit != _lens_lit:
		_set_lens(lit)
	if beam_dust != null:
		# flat_speck is unshaded: specks still alive when the torch goes off would hang in the dark.
		var shining: bool = flashlight.is_shining()
		beam_dust.emitting = shining
		beam_dust.visible = shining


func _set_lens(lit: bool) -> void:
	_lens_lit = lit
	lens.material_override = lens_on_material if lit else lens_off_material


func _update_trail(delta: float) -> void:
	var camera: Node3D = get_parent() as Node3D
	if camera == null:
		return
	var current: Quaternion = camera.global_basis.get_rotation_quaternion()
	if not _trail_ready:
		_trail_basis = current
		_trail_ready = true
	var weight: float = 1.0 - exp(-delta / maxf(trail_lag_s, 0.001))
	_trail_basis = _trail_basis.slerp(current, weight).normalized()
	# The lagging direction, seen from the camera: the hand hangs back toward where it was looking.
	var lagging_forward: Vector3 = (
		camera.global_basis.inverse() * (Basis(_trail_basis) * Vector3.FORWARD)
	)
	var offset: Vector3 = Vector3(lagging_forward.x, lagging_forward.y, 0.0)
	var degrees: float = rad_to_deg(asin(clampf(offset.length(), 0.0, 1.0)))
	_trail_offset = (
		offset.normalized() * minf(degrees * trail_m_per_deg, trail_max_m)
		if degrees > 0.0
		else Vector3.ZERO
	)


func _bob_offset() -> float:
	if _bob_time_s >= bob_return_s:
		return 0.0
	return -_bob_amount * (1.0 - _bob_time_s / bob_return_s)


func _drift_offset() -> float:
	return sin(_drift_time_s * TAU * drift_hz) * drift_m


func _click_offset() -> float:
	return -click_dip_m if _click_time_s < click_dip_s else 0.0


func _swap_offset() -> float:
	if _swap_time_s < 0.0:
		return 0.0
	if _swap_time_s < swap_out_s:
		return swap_drop_m * (_swap_time_s / swap_out_s)
	var back_start: float = swap_back_s - swap_out_s
	if _swap_time_s < back_start:
		return swap_drop_m
	if _swap_time_s < swap_back_s:
		return swap_drop_m * (1.0 - (_swap_time_s - back_start) / swap_out_s)
	return 0.0


func _on_stepped(_surface: StringName, _hazard: StringName, _loudness: float) -> void:
	var sprinting: bool = player.get_movement_state() == Ids.MOVE_SPRINT
	_bob_amount = bob_sprint_m if sprinting else bob_walk_m
	_bob_time_s = 0.0


func _on_clicked() -> void:
	_click_time_s = 0.0


func _on_swap_started() -> void:
	_swap_time_s = 0.0


func _on_swap_finished() -> void:
	_swap_time_s = -1.0
