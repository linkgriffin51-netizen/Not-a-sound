extends StalkerState
## Retreat (brief 6.1, 6.6): 5.5 m/s to the retreat point farthest from the player by path
## (retreat_point_3 in the cellar is allowed), then cowers there for 25 / 20 / 15 / 10 s by hit number.
## Harmless and deaf below 0.85; any house-wide noise ends it at once -> investigate that noise.

const RETREAT_PREFIX: String = "retreat_point_"

var _arrived: bool = false
var _left_s: float = 0.0


func enter(data: Dictionary) -> void:
	_arrived = false
	var audio: StalkerAudio = stalker.audio
	stalker.locomotion.fast_turn = false
	stalker.visual.set_head(&"fixed")
	audio.stop_breath(0.2)
	audio.set_vocal_mode(&"")
	audio.vocal(audio.sfx_retreat)
	var rows: PackedFloat32Array = stalker.retreat_stay_s
	var index: int = clampi(stalker.get_hit_count() - 1, 0, maxi(rows.size() - 1, 0))
	_left_s = rows[index] if not rows.is_empty() else 10.0
	if data.has("duration"):
		_left_s = float(data["duration"])  # StalkerBase.force_state data key (tests / debug)
	var point: Node3D = farthest_point()
	if point == null:
		_cower()
		return
	var target: Vector3 = point.global_position
	if not walk_to(target, stalker.retreat_speed, &"retreat", &"flee", Level.floor_at(target) < 0):
		_cower()


func tick(delta: float) -> void:
	if not _arrived:
		return
	_left_s -= delta
	if _left_s > 0.0:
		return
	if stalker.menace_index() >= 3 and stalker.senses.has_heard:
		var target: Vector3 = stalker.senses.last_heard_position
		var data: Dictionary = {
			"target": target,
			"room": Level.room_at(target),
			"perceived": 1.0,
			"speed": stalker.by_menace(stalker.investigate_speed_quiet),
			"from_noise": true,
		}
		brain.trail_from_noise = true
		brain.change_state(Ids.STALKER_INVESTIGATE, data)
		return
	brain.change_state(Ids.STALKER_PATROL, {"from_retreat": true})


## Any house-wide noise ends the retreat at once: investigate it (alert; a gunshot at chase speed).
func on_raw_noise(event: NoiseEvent) -> void:
	if not event.house_wide:
		return
	var speed: float = stalker.by_menace(stalker.investigate_speed_alert)
	if brain.is_gunshot(event):
		speed = stalker.by_menace(stalker.chase_speed)
	brain.trail_from_noise = true
	brain.investigate_noise(event, 1.0, speed)


func on_arrived() -> void:
	_cower()


func on_unreachable() -> void:
	_cower()


func on_noticed(_cause: StringName) -> void:
	pass


func on_saw_hide(_spot: HidingSpotBase) -> void:
	pass


func on_hit() -> void:
	pass


## The retreat point farthest from the player by path (from it, if there is no player).
func farthest_point() -> Node3D:
	var player: PlayerBase = brain.get_player()
	var from: Vector3 = player.global_position if player != null else stalker.global_position
	var best: Node3D = null
	var best_length: float = -1.0
	for point: Node3D in Level.get_points(RETREAT_PREFIX):
		var length: float = stalker.locomotion.path_length(from, point.global_position)
		if not is_finite(length):
			continue
		if length > best_length:
			best_length = length
			best = point
	return best


func _cower() -> void:
	if _arrived:
		return
	_arrived = true
	var audio: StalkerAudio = stalker.audio
	stand(&"cower")
	audio.set_breath(audio.sfx_breath_move, audio.breath_cower_db)
	audio.set_vocal_mode(&"cower")
