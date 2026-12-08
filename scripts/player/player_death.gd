class_name PlayerDeath
extends Node
## The death camera (tech.md 3.4, 5.1; brief 5.5; level_art B4). On Game.player_died the view is
## wrenched to the stalker's face over Balance.DEATH_WRENCH_S and keeps facing it; at
## Balance.DEATH_CUT_S the player's sound components are switched off (ground rule 8).

## Seconds to turn the camera to its face (Balance.DEATH_WRENCH_S).
@export var wrench_s: float = Balance.DEATH_WRENCH_S
## From player_died to the hard cut: the player's sounds stop (Balance.DEATH_CUT_S).
@export var cut_s: float = Balance.DEATH_CUT_S

var _elapsed_s: float = -1.0
var _from_yaw_deg: float = 0.0
var _from_pitch_deg: float = 0.0
var _cut_done: bool = false

@onready var player: Player = owner as Player


func _ready() -> void:
	Game.player_died.connect(_on_player_died)


func _physics_process(delta: float) -> void:
	if _elapsed_s < 0.0:
		return
	_elapsed_s += delta
	_face_stalker()
	if not _cut_done and _elapsed_s >= cut_s - 0.0001:
		_cut_done = true
		player.silence()


func is_running() -> bool:
	return _elapsed_s >= 0.0


func _face_stalker() -> void:
	var stalker: StalkerBase = Game.stalker
	if stalker == null or not is_instance_valid(stalker) or not stalker.is_inside_tree():
		return
	var eye: Vector3 = player.get_camera().global_position
	var to_face: Vector3 = stalker.get_head_position() - eye
	if to_face.length_squared() < 0.0001:
		return
	var flat: float = Vector2(to_face.x, to_face.z).length()
	var yaw_target: float = rad_to_deg(atan2(-to_face.x, -to_face.z))
	var pitch_target: float = rad_to_deg(atan2(to_face.y, flat))
	var t: float = clampf(_elapsed_s / maxf(wrench_s, 0.001), 0.0, 1.0)
	t = 1.0 - (1.0 - t) * (1.0 - t)
	var yaw_delta: float = wrapf(yaw_target - _from_yaw_deg, -180.0, 180.0)
	player.set_yaw_deg(_from_yaw_deg + yaw_delta * t)
	player.head.force_pitch(lerpf(_from_pitch_deg, pitch_target, t))


func _on_player_died(_cause: StringName) -> void:
	if _elapsed_s >= 0.0:
		return
	_elapsed_s = 0.0
	_cut_done = false
	_from_yaw_deg = player.get_yaw_deg()
	_from_pitch_deg = player.head.pitch_deg
