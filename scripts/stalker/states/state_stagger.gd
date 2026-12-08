extends StalkerState
## Stagger (brief 6.1, 6.6, S7): 2.5 s, deaf and harmless, stumbling in place. A house-wide
## door_front noise (a board coming free) during it is remembered: then straight to investigate of the
## door at alert speed (no retreat, no answer); otherwise retreat.

var _left_s: float = 0.0
var _step_left_s: float = 0.0
var _board: NoiseEvent = null


func enter(_data: Dictionary) -> void:
	_left_s = stalker.stagger_s
	_board = null
	stalker.locomotion.fast_turn = false
	stand(&"stagger")
	stalker.visual.set_head(&"fixed")
	stalker.audio.set_vocal_mode(&"")
	stalker.audio.play_stagger(stalker.get_hit_count())
	_step_left_s = _next_step_s()


func tick(delta: float) -> void:
	_left_s -= delta
	_step_left_s -= delta
	if _step_left_s <= 0.0 and _left_s > 0.0:
		_step_left_s = _next_step_s()
		var audio: StalkerAudio = stalker.audio
		audio.step_in_place(audio.stagger_step_db, audio.stagger_step_pitch)
	if _left_s > 0.0:
		return
	if _board != null:
		brain.trail_from_noise = true
		var speed: float = stalker.by_menace(stalker.investigate_speed_alert)
		brain.investigate_noise(_board, 1.0, speed)
		return
	brain.change_state(Ids.STALKER_RETREAT, {})


func on_raw_noise(event: NoiseEvent) -> void:
	if event.house_wide and brain.is_door_front_event(event):
		_board = event


func on_noticed(_cause: StringName) -> void:
	pass


func on_saw_hide(_spot: HidingSpotBase) -> void:
	pass


## Hits during stagger are wasted.
func on_hit() -> void:
	pass


func _next_step_s() -> float:
	var span: Vector2 = stalker.audio.stagger_step_interval_s
	return randf_range(span.x, span.y)
