extends StalkerState
## Attack (brief 6.1, 6.7; tech.md 5.7). Open player: the 0.6 s grab, then death with the recorded
## cause. Hidden player (data.spot): walk to the spot's stand point if not there (alert speed; chase
## speed from chase), tear_open(), death Balance.TEAR_OPEN_S later. A hit cancels it (-> stagger).

## Closer than this (horizontally) to the stand point it tears at once.
@export var at_spot_m: float = 0.6

var _spot: HidingSpotBase = null
var _cause: StringName = &""
var _torn: bool = false


func enter(data: Dictionary) -> void:
	stalker.locomotion.fast_turn = false
	stalker.visual.set_head(&"fixed")
	stalker.audio.set_vocal_mode(&"")
	_spot = data.get("spot") as HidingSpotBase
	_cause = data.get("cause", brain.notice_cause)
	_torn = false
	if _spot == null or not is_instance_valid(_spot):
		_grab()
		return
	var stand_point: Vector3 = _spot.get_exit_position()
	var here: Vector3 = stalker.global_position
	if Vector2(stand_point.x - here.x, stand_point.z - here.z).length() <= at_spot_m:
		_tear()
		return
	var speed: float = stalker.by_menace(stalker.investigate_speed_alert)
	if bool(data.get("from_chase", false)):
		speed = stalker.by_menace(stalker.chase_speed)
	if not walk_to(
		stand_point, speed, brain.gait_for_speed(speed), brain.anim_for_speed(speed), true
	):
		_tear()


func on_arrived() -> void:
	if _spot != null and not _torn:
		_tear()


func on_unreachable() -> void:
	if _spot != null and not _torn:
		_tear()


func on_noise(_event: NoiseEvent, _perceived: float, _clear: bool) -> void:
	pass


func on_noticed(_cause_id: StringName) -> void:
	pass


func on_saw_hide(_seen_spot: HidingSpotBase) -> void:
	pass


## The open grab (sound.md 8.1: stalker_attack at its start).
func _grab() -> void:
	stand(&"attack_grab")
	var player: PlayerBase = brain.get_player()
	if player != null:
		stalker.locomotion.face_toward(player.global_position)
	stalker.audio.vocal(stalker.audio.sfx_attack)
	brain.after(Balance.ATTACK_S, _kill, self)


func _tear() -> void:
	_torn = true
	stand(&"tear_open")
	if _spot == null or not is_instance_valid(_spot):
		_kill()
		return
	stalker.locomotion.face_toward(_spot.global_position)
	_spot.tear_open()
	stalker.audio.play_tear(_spot)
	brain.after(Balance.TEAR_OPEN_S, _kill, self)


func _kill() -> void:
	if is_active():
		brain.kill(_cause)
