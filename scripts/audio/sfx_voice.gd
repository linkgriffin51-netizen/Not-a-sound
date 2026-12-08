class_name SfxVoice
extends RefCounted
## One playing sound of the audio backend (tech.md 4.3): its handle, the pooled player node it holds,
## its fades (linear in dB, floor -60 dB) and the node it follows. AudioRuntime ticks every voice in
## _process; a voice whose player cannot process (a pausable pool while the tree is paused) or whose
## stream is paused stands still, fades included.

## The floor of every fade: a voice faded to this level is silent.
const SILENT_DB: float = -60.0
## A one-shot that reports `playing == false` this long after its start has finished.
const START_GRACE_S: float = 0.05
## Fade used when the followed node is freed (tech.md 3.7).
const TARGET_LOST_FADE_S: float = 0.1
## A stream shorter than this is a small sound that may be stolen first (tech.md 4.3).
const SHORT_STREAM_S: float = 1.5

var handle: int = -1
var player: Node = null  # AudioStreamPlayer or AudioStreamPlayer3D of a pool
var pool: Node = null
var clip: SfxClip = null
var order: int = 0  # start order: lower = older
var bus: StringName = &""  # the clip's own (resolved) bus; occlusion may route the player elsewhere
var positional: bool = false
var looped: bool = false
var target: Node3D = null
var tag: StringName = &""  # set by the director for the voices it owns (room layers, death drone)
var base_db: float = 0.0  # v: clip level + caller offset (what set_volume changes)
var current_db: float = SILENT_DB
var occlusion: int = 0  # Level.Acoustic
var occlusion_gain_db: float = 0.0
var near_boost_db: float = 0.0
var near_ceiling_db: float = 6.0
var age_s: float = 0.0
var stopping: bool = false

var _goal_db: float = 0.0
var _rate_db_s: float = 0.0
var _finished: bool = false
var _follows: bool = false


func _init(new_handle: int, new_player: Node, new_pool: Node, new_clip: SfxClip) -> void:
	handle = new_handle
	player = new_player
	pool = new_pool
	clip = new_clip
	looped = new_clip.loop if new_clip != null else false


## Starts the player at `volume_db` (v), from silence when `fade_in_s` > 0.
func begin(volume_db: float, fade_in_s: float, follow: Node3D) -> void:
	base_db = volume_db
	target = follow
	_follows = follow != null
	if fade_in_s > 0.0:
		current_db = SILENT_DB
		fade_to(volume_db, fade_in_s)
	else:
		current_db = volume_db
		_goal_db = volume_db
		_rate_db_s = 0.0
	apply_volume()
	player.call(&"play")


## Glides the level to `db` over `time_s` (linear in dB).
func fade_to(db: float, time_s: float) -> void:
	_goal_db = maxf(db, SILENT_DB)
	if time_s <= 0.0:
		current_db = _goal_db
		_rate_db_s = 0.0
		apply_volume()
	else:
		_rate_db_s = absf(_goal_db - current_db) / time_s


## set_volume: a new v (the near-field max_db follows it), reached over `fade_s`.
func set_base(volume_db: float, fade_s: float) -> void:
	base_db = volume_db
	if not stopping:
		fade_to(volume_db, fade_s)
	apply_volume()


## Fades out and finishes; with no fade it finishes at once.
func stop(fade_out_s: float) -> void:
	stopping = true
	if fade_out_s <= 0.0:
		finish()
	else:
		fade_to(SILENT_DB, fade_out_s)


## Stops the player and gives it back to its pool.
func finish() -> void:
	if _finished:
		return
	_finished = true
	stopping = true
	if player != null and is_instance_valid(player):
		player.call(&"stop")
		player.set(&"stream_paused", false)
		player.set(&"stream", null)


func is_finished() -> bool:
	return _finished


func is_paused() -> bool:
	if player == null or not is_instance_valid(player):
		return false
	return bool(player.get(&"stream_paused")) or not player.can_process()


## True when the voice no longer has a claim on its player: it is fading out (stopped by its owner, by
## level_cleared or on leaving a run), or the node it follows is gone. Such a voice never blocks a new
## request for a player of its pool (AudioRuntime._take_player).
func is_releasable() -> bool:
	if _finished or stopping:
		return true
	return (
		_follows
		and (target == null or not is_instance_valid(target) or not target.is_inside_tree())
	)


## True for a stream shorter than SHORT_STREAM_S.
func is_short() -> bool:
	var stream: AudioStream = player.get(&"stream") as AudioStream if player != null else null
	return stream != null and stream.get_length() < SHORT_STREAM_S


## Writes the level (fade + occlusion gain) and the per-voice near-field max_db (sound.md 1).
func apply_volume() -> void:
	if player == null or not is_instance_valid(player):
		return
	player.set(&"volume_db", current_db + occlusion_gain_db)
	var player_3d: AudioStreamPlayer3D = player as AudioStreamPlayer3D
	if player_3d != null:
		player_3d.max_db = maxf(base_db, minf(base_db + near_boost_db, near_ceiling_db))


## One frame. Returns false once the voice has finished (the runtime then forgets it).
func tick(delta: float) -> bool:
	if _finished:
		return false
	if player == null or not is_instance_valid(player):
		_finished = true
		return false
	if is_paused():
		return true
	_follow_target()
	age_s += delta
	if _rate_db_s > 0.0 and not is_equal_approx(current_db, _goal_db):
		current_db = move_toward(current_db, _goal_db, _rate_db_s * delta)
		apply_volume()
	if stopping and current_db <= SILENT_DB + 0.001:
		finish()
		return false
	if not looped and age_s > START_GRACE_S and not bool(player.get(&"playing")):
		finish()
		return false
	return true


func _follow_target() -> void:
	if not _follows:
		return
	if target == null or not is_instance_valid(target) or not target.is_inside_tree():
		_follows = false
		target = null
		stop(TARGET_LOST_FADE_S)
		return
	var player_3d: AudioStreamPlayer3D = player as AudioStreamPlayer3D
	if player_3d != null:
		player_3d.global_position = target.global_position
