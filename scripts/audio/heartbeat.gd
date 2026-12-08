class_name Heartbeat
extends Node
## The player's heartbeat (tech.md 4.9; numbers: sound.md 7.2): the one-shot `sfx_heartbeat`, 2D on its
## clip's own bus (Body), retriggered every 60 / bpm s with
## bpm = lerp(bpm_near, bpm_far, clamp((d - 1) / 9, 0, 1)), d = distance to the stalker.
## Hiding: always on, louder and higher as it comes near, +hold_breath_db while holding breath.
## Not hiding: -10 dB within open_range_m of a stalker that is not in a quiet state; otherwise off.
## The HUD vignette beats on these plays through Sfx.sound_played. Beats only in state `playing`.

@export var sfx_heartbeat: StringName = &"heartbeat"
@export var bpm_near: float = 140.0
@export var bpm_far: float = 70.0
## d at which bpm_near is reached, and the span over which it falls to bpm_far.
@export var near_distance_m: float = 1.0
@export var falloff_m: float = 9.0
@export var hidden_far_db: float = -8.0
@export var hidden_near_db: float = 0.0
@export var near_pitch: float = 1.08
@export var hold_breath_db: float = 5.0
@export var open_db: float = -10.0
@export var open_range_m: float = 8.0
## Stalker states in which the open (not hiding) heartbeat is off.
@export var quiet_states: Array[StringName] = [&"dormant", &"stagger", &"retreat"]
## P2: one short vibration per beat while the stalker is this close (Settings.vibration).
@export var vibrate_range_m: float = 6.0
@export var vibrate_ms: int = 30

var _runtime: AudioRuntime = null
var _since_beat_s: float = INF
var _active: bool = false


func setup(runtime: AudioRuntime, _director: AudioDirector) -> void:
	_runtime = runtime


func _physics_process(delta: float) -> void:
	if _runtime == null:
		return
	var beat: Dictionary = get_beat()
	if beat.is_empty():
		_active = false
		_since_beat_s = INF
		return
	_since_beat_s += delta
	var interval: float = 60.0 / maxf(float(beat["bpm"]), 1.0)
	if _active and _since_beat_s + 0.0001 < interval:
		return
	# Keep the remainder so the beat clock does not drift by the frame rounding.
	_since_beat_s = maxf(_since_beat_s - interval, 0.0) if _active else 0.0
	_active = true
	Sfx.play(sfx_heartbeat, Sfx.NO_POSITION, float(beat["volume_db"]), float(beat["pitch"]))
	if Settings.vibration and float(beat["distance"]) < vibrate_range_m:
		Input.vibrate_handheld(vibrate_ms)


## What the heart does now: { bpm, volume_db, pitch, distance }, or {} when it is off.
func get_beat() -> Dictionary:
	var player: PlayerBase = Game.player
	if Game.state != Ids.STATE_PLAYING or player == null or not is_instance_valid(player):
		return {}
	var stalker: StalkerBase = Game.stalker
	var distance: float = INF
	if (
		stalker != null
		and is_instance_valid(stalker)
		and player.is_inside_tree()
		and stalker.is_inside_tree()
	):
		distance = player.global_position.distance_to(stalker.global_position)
	var t: float = clampf((distance - near_distance_m) / maxf(falloff_m, 0.001), 0.0, 1.0)
	var bpm: float = lerpf(bpm_near, bpm_far, t)
	var closeness: float = 1.0 - t
	if player.is_hiding():
		var volume: float = lerpf(hidden_far_db, hidden_near_db, closeness)
		if player.get_flag(Ids.PFLAG_HOLDING_BREATH):
			volume += hold_breath_db
		return {
			"bpm": bpm,
			"volume_db": volume,
			"pitch": lerpf(1.0, near_pitch, closeness),
			"distance": distance
		}
	if distance <= open_range_m and not quiet_states.has(stalker.get_state()):
		return {"bpm": bpm, "volume_db": open_db, "pitch": 1.0, "distance": distance}
	return {}


func reset() -> void:
	_active = false
	_since_beat_s = INF
