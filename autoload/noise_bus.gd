extends Node
## The noise event system (tech.md 3.6). Autoload `NoiseBus` (`Noise` is an engine class).
## Sfx.play_noise reports here; the stalker's senses, the HUD noise ring and tests listen.
## The hearing formula of brief 6.2 lives here once: hearing_radius() and perceived().

signal noise_emitted(event: NoiseEvent)

const RECENT_SIZE: int = 32

var mask: float = 1.0  # thunder mask

var _recent: Array[NoiseEvent] = []  # newest last
var _mask_left_s: float = 0.0


func _physics_process(delta: float) -> void:
	# Pausable node: the mask timer stops while the tree is paused.
	if _mask_left_s <= 0.0:
		return
	_mask_left_s -= delta
	if _mask_left_s <= 0.0:
		_mask_left_s = 0.0
		mask = 1.0


## Emits a noise event. Returns null and emits nothing when loudness <= 0 or the game is not `playing`.
func emit_noise(
	position: Vector3, loudness: float, source: Node = null, tag: StringName = &""
) -> NoiseEvent:
	var value: float = clampf(loudness, 0.0, 1.0)
	if value <= 0.0 or Game.state != Ids.STATE_PLAYING:
		return null
	var event: NoiseEvent = NoiseEvent.new()
	event.position = position
	event.loudness = value
	event.source = source
	event.tag = tag
	event.room_id = Level.room_at(position)
	event.floor_level = Level.floor_at(position)
	event.house_wide = value >= Balance.HOUSE_WIDE_LOUDNESS
	event.mask = 1.0 if event.house_wide else mask
	event.time_s = Game.run_time_s
	_recent.append(event)
	if _recent.size() > RECENT_SIZE:
		_recent.remove_at(0)
	noise_emitted.emit(event)
	return event


## Multiplies hearing by `multiplier` for `duration_s` game seconds (pausable), then restores 1.0.
func set_mask(multiplier: float, duration_s: float) -> void:
	mask = maxf(multiplier, 0.0)
	_mask_left_s = maxf(duration_s, 0.0)
	if _mask_left_s <= 0.0:
		mask = 1.0


## 30 m x loudness x occlusion x hearing multiplier x the event's mask (brief 6.2).
func hearing_radius(
	event: NoiseEvent, listener_position: Vector3, hearing_multiplier: float
) -> float:
	if event == null:
		return 0.0
	var listener_room: StringName = Level.room_at(listener_position)
	var occlusion: float = Balance.OCCLUSION_OTHER_ROOM
	if event.room_id == listener_room or event.room_id == &"" or listener_room == &"":
		occlusion = Balance.OCCLUSION_SAME_ROOM
	elif event.floor_level != Level.floor_at(listener_position):
		occlusion = Balance.OCCLUSION_OTHER_FLOOR
	return (
		Balance.HEARING_BASE_RADIUS_M * event.loudness * occlusion * hearing_multiplier * event.mask
	)


## 1.0 for a house-wide event; else 1 - distance / radius, floored at 0 (0 = not heard).
func perceived(event: NoiseEvent, listener_position: Vector3, hearing_multiplier: float) -> float:
	if event == null:
		return 0.0
	if event.house_wide:
		return 1.0
	var radius: float = hearing_radius(event, listener_position, hearing_multiplier)
	if radius <= 0.0:
		return 0.0
	return maxf(1.0 - event.position.distance_to(listener_position) / radius, 0.0)


## Events no older than max_age_s (by Game.run_time_s), newest first; at most the last 32.
func get_recent(max_age_s: float) -> Array[NoiseEvent]:
	var result: Array[NoiseEvent] = []
	var now: float = Game.run_time_s
	for i: int in range(_recent.size() - 1, -1, -1):
		var event: NoiseEvent = _recent[i]
		if now - event.time_s <= max_age_s:
			result.append(event)
	return result


func clear() -> void:
	_recent.clear()
	mask = 1.0
	_mask_left_s = 0.0
