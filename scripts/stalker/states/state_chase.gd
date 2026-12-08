extends StalkerState
## Chase (brief 6.1; tech.md 5.7): a shriek, then it runs at the player, re-targeting 4 times a second
## and shoving through closed doors. Within 1.2 m horizontally on the same floor with a clear ray
## Head -> eye -> attack. No line of sight for 3.0 s -> the last known position, then search.

var _retarget_left_s: float = 0.0
var _lost_s: float = 0.0
var _last_known: Vector3 = Vector3.ZERO
var _giving_up: bool = false


func enter(_data: Dictionary) -> void:
	var audio: StalkerAudio = stalker.audio
	stalker.locomotion.fast_turn = true
	audio.stop_breath(0.2)
	audio.vocal(audio.sfx_shriek)
	audio.set_vocal_mode(&"chase")
	stalker.visual.set_head(&"fixed")
	_retarget_left_s = 0.0
	_lost_s = 0.0
	_giving_up = false
	var player: PlayerBase = brain.get_player()
	_last_known = player.global_position if player != null else stalker.global_position
	_run_to(_last_known)


func exit() -> void:
	stalker.locomotion.fast_turn = false


func tick(delta: float) -> void:
	var player: PlayerBase = brain.get_player()
	if player == null:
		return
	var senses: StalkerSenses = stalker.senses
	var hidden: bool = brain.get_player_spot() != null
	if senses.has_los and not hidden:
		_lost_s = 0.0
		_last_known = player.global_position
		if _giving_up:
			_giving_up = false
			_retarget_left_s = 0.0
	else:
		_lost_s += delta
	if not hidden and _in_reach(player):
		brain.change_state(Ids.STALKER_ATTACK, {"cause": brain.notice_cause})
		return
	if _lost_s >= stalker.chase_give_up_s and not _giving_up:
		_giving_up = true
		_run_to(_last_known)
		return
	if _giving_up:
		return
	_retarget_left_s -= delta
	if _retarget_left_s <= 0.0:
		_retarget_left_s = 1.0 / maxf(stalker.chase_retarget_hz, 0.1)
		if not stalker.locomotion.is_shoving():
			_run_to(_last_known)


## Heard noises refresh the last known position.
func on_noise(event: NoiseEvent, _perceived: float, _clear: bool) -> void:
	_last_known = event.position
	if _giving_up:
		_run_to(_last_known)


func on_noticed(_cause: StringName) -> void:
	pass


func on_saw_hide(spot: HidingSpotBase) -> void:
	var data: Dictionary = {"spot": spot, "cause": Ids.DEATH_SAW_HIDING, "from_chase": true}
	brain.change_state(Ids.STALKER_ATTACK, data)


func on_arrived() -> void:
	if not _giving_up:
		return
	var data: Dictionary = {"room": Level.room_at(stalker.global_position), "chase_lost": true}
	brain.trail_from_noise = false
	brain.change_state(Ids.STALKER_SEARCH, data)


func on_unreachable() -> void:
	if _giving_up:
		on_arrived()


func _run_to(point: Vector3) -> void:
	var speed: float = stalker.by_menace(stalker.chase_speed)
	walk_to(point, speed, &"chase", &"run", true)


## Within kill reach horizontally, on the same floor, and nothing between head and eye.
func _in_reach(player: PlayerBase) -> bool:
	var here: Vector3 = stalker.global_position
	var there: Vector3 = player.global_position
	if Vector2(there.x - here.x, there.z - here.z).length() > Balance.KILL_REACH_M:
		return false
	if Level.floor_at(here) != Level.floor_at(there):
		return false
	return stalker.senses.can_see_player_line(player)
