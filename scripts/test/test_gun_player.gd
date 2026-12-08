extends PlayerBase
## Stand-in player of test_gun.tscn (part of the gun package's test, tech.md 10.6): a PlayerBase that
## records add_recoil / add_shake calls, kicks its head up at once on add_recoil and eases it back (the
## harshest case for the pistol's aim), and turns its head with the look drag, so the scene also works
## as a thumb-driven sandbox in Xogot. Not a player implementation: no movement, no sounds.

const LOOK_DEG_PER_PX: float = 0.18
const PITCH_LIMIT_DEG: float = 75.0

var recoils: Array[Vector2] = []  # (pitch_degrees, recover_s) per add_recoil call
var shakes: int = 0
var pitch_deg: float = 0.0

var _recoil_deg: float = 0.0
var _recoil_recover_s: float = 0.3
var _recoil_time_s: float = 10.0

@onready var head: Node3D = $Head as Node3D


func _physics_process(delta: float) -> void:
	var look: Vector2 = Controls.consume_look() * LOOK_DEG_PER_PX * Settings.look_sensitivity
	rotation.y -= deg_to_rad(look.x)
	pitch_deg = clampf(pitch_deg - look.y, -PITCH_LIMIT_DEG, PITCH_LIMIT_DEG)
	_recoil_time_s += delta
	_apply_pitch()


func _apply_pitch() -> void:
	var recoil: float = 0.0
	if _recoil_time_s < _recoil_recover_s:
		var t: float = _recoil_time_s / _recoil_recover_s
		recoil = _recoil_deg * (1.0 - t) * (1.0 - t)
	head.rotation.x = deg_to_rad(pitch_deg + recoil)


func add_recoil(pitch_degrees: float, recover_s: float) -> void:
	recoils.append(Vector2(pitch_degrees, recover_s))
	_recoil_deg = pitch_degrees
	_recoil_recover_s = maxf(recover_s, 0.01)
	_recoil_time_s = 0.0
	_apply_pitch()


func add_shake(_roll_degrees: float, _duration_s: float) -> void:
	shakes += 1
