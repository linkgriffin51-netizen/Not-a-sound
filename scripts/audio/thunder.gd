class_name Thunder
extends Node
## Thunder (P1; tech.md 4.10, sound.md 9.4). When the timer runs out in state `playing`, outside S2,
## outside the quiet after the first search and unless player and stalker are both on the cellar level:
## cue thunder_incoming, `incoming_lead_s` later the roll with cue thunder_started and the NoiseBus
## hearing mask for Balance.THUNDER_ROLL_S, then cue thunder_ended. If the group cannot play (it was cut)
## the scheduler does nothing at all: no cue, no mask.

@export var sfx_thunder: StringName = &"thunder_roll"
@export var interval_s: Vector2 = Vector2(45.0, 80.0)
@export var level_db: Vector2 = Vector2(-2.0, 2.0)
@export var quiet_after_search_s: float = 25.0
## Cue thunder_incoming comes this long before the roll (the lightning flash).
@export var incoming_lead_s: float = 0.3

var _director: AudioDirector = null
var _left_s: float = 0.0
var _rolling: bool = false


func setup(_runtime: AudioRuntime, director: AudioDirector) -> void:
	_director = director
	reset()


func _physics_process(delta: float) -> void:
	if _director == null or Game.state != Ids.STATE_PLAYING or _rolling:
		return
	_left_s -= delta
	if _left_s > 0.0:
		return
	_left_s = _random_interval()
	if not _allowed() or not Sfx.is_playable(sfx_thunder):
		return
	_rolling = true
	Game.cue(Ids.CUE_THUNDER_INCOMING)
	_director.schedule(incoming_lead_s, _roll)


func reset() -> void:
	_rolling = false
	_left_s = _random_interval()


func on_run_started() -> void:
	reset()


func _allowed() -> bool:
	if _director.is_in_s2() or _director.both_on_cellar_level():
		return false
	return _director.seconds_since_cue(Ids.CUE_FIRST_SEARCH_ENDED) >= quiet_after_search_s


func _roll() -> void:
	if Game.state != Ids.STATE_PLAYING:
		_rolling = false
		return
	Sfx.play(sfx_thunder, Sfx.NO_POSITION, randf_range(level_db.x, level_db.y))
	Game.cue(Ids.CUE_THUNDER_STARTED)
	NoiseBus.set_mask(Balance.THUNDER_MASK, Balance.THUNDER_ROLL_S)
	_director.schedule(Balance.THUNDER_ROLL_S, _end_roll)


func _end_roll() -> void:
	_rolling = false
	Game.cue(Ids.CUE_THUNDER_ENDED)


func _random_interval() -> float:
	return randf_range(minf(interval_s.x, interval_s.y), maxf(interval_s.x, interval_s.y))
