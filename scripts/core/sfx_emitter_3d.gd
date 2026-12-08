class_name SfxEmitter3D
extends Node3D
## A level-placed sound source (tech.md 3.9, 4.11). It calls Sfx only and holds no player node.
## `loop`: holds a Sfx.play_loop voice at its position only while the listener (the viewport's current
## camera) is within the clip's max_distance + 2 m, checked twice a second. `interval`: one Sfx.play
## every randf_range(interval_min_s, interval_max_s) s. Runs in game state `playing`, and in `title`
## only when it is in the tracked room. Pausable: `reading` and `paused` freeze it.

## Seconds between two range / state checks.
const CHECK_INTERVAL_S: float = 0.5
## Fade used when the voice starts or stops because of range or game state.
const RANGE_FADE_S: float = 0.5
## Extra listener range on top of the clip's max_distance.
const RANGE_MARGIN_M: float = 2.0
const END_FADE_S: float = 0.5

@export var sfx_group: StringName = &""
@export_enum("loop", "interval") var mode: String = "loop"
@export var interval_min_s: float = 2.0
@export var interval_max_s: float = 5.0
@export var volume_db: float = 0.0
@export var autostart: bool = true
@export var stop_on_cue: StringName = &""
@export var resume_on_cue: StringName = &""
@export var end_on_cue: StringName = &""  # optional: stop for good on this cue (0.5 s fade)
@export var stop_fade_s: float = 0.3
@export var resume_fade_s: float = 4.0

var _running: bool = false
var _ended: bool = false
var _held_by_cue: bool = false
var _voice_on: bool = false
var _handle: int = -1
var _check_left_s: float = 0.0
var _interval_left_s: float = 0.0
var _next_fade_s: float = RANGE_FADE_S
var _death_serial: int = 0


func _ready() -> void:
	add_to_group(&"sfx_emitters")
	Game.cue_fired.connect(_on_cue_fired)
	Game.player_escaped.connect(_on_player_escaped)
	Game.player_died.connect(_on_player_died)
	Game.run_requested.connect(_on_run_requested)
	Game.run_started.connect(_on_run_started)
	if autostart:
		start(RANGE_FADE_S)


func _exit_tree() -> void:
	_stop_voice(0.1)


func _physics_process(delta: float) -> void:
	if not _running:
		return
	if mode == "interval":
		_tick_interval(delta)
		return
	_check_left_s -= delta
	if _check_left_s <= 0.0:
		_check_left_s = CHECK_INTERVAL_S
		_update_loop()


func start(fade_in_s: float = 0.5) -> void:
	if _ended:
		return
	_held_by_cue = false
	if _running:
		return
	_running = true
	_next_fade_s = fade_in_s
	_check_left_s = CHECK_INTERVAL_S
	_interval_left_s = randf() * _random_interval()
	if mode == "loop" and is_inside_tree():
		_update_loop()


func stop(fade_out_s: float = 0.5) -> void:
	_running = false
	_stop_voice(fade_out_s)


func is_running() -> bool:
	return _running


func _tick_interval(delta: float) -> void:
	if not _state_allows():
		return
	_interval_left_s -= delta
	if _interval_left_s > 0.0:
		return
	_interval_left_s = _random_interval()
	if sfx_group != &"":
		Sfx.play(sfx_group, global_position, volume_db)


func _update_loop() -> void:
	var wanted: bool = _running and sfx_group != &"" and _state_allows() and _listener_in_range()
	if wanted:
		var lost: bool = _voice_on and _handle > 0 and not Sfx.is_playing(_handle)
		if not _voice_on or lost:
			_handle = Sfx.play_loop(sfx_group, global_position, _next_fade_s, volume_db)
			_voice_on = true
			_next_fade_s = RANGE_FADE_S
	elif _voice_on:
		_stop_voice(RANGE_FADE_S)


func _stop_voice(fade_out_s: float) -> void:
	if _handle > 0:
		Sfx.stop(_handle, fade_out_s)
	_handle = -1
	_voice_on = false


func _state_allows() -> bool:
	if Game.state == Ids.STATE_PLAYING:
		return true
	if Game.state == Ids.STATE_TITLE:
		return Level.player_room != &"" and Level.room_at(global_position) == Level.player_room
	return false


func _listener_in_range() -> bool:
	var viewport: Viewport = get_viewport()
	var camera: Camera3D = viewport.get_camera_3d() if viewport != null else null
	if camera == null:
		return true  # no listener to measure against: behave as if it were near
	var clips: Array[SfxClip] = Sfx.get_clips(sfx_group)
	var max_distance: float = clips[0].max_distance if not clips.is_empty() else 0.0
	return camera.global_position.distance_to(global_position) <= max_distance + RANGE_MARGIN_M


func _random_interval() -> float:
	return randf_range(minf(interval_min_s, interval_max_s), maxf(interval_min_s, interval_max_s))


func _on_cue_fired(cue_id: StringName) -> void:
	if cue_id == &"":
		return
	if cue_id == end_on_cue:
		stop(END_FADE_S)
		_ended = true
		_held_by_cue = false
	elif cue_id == stop_on_cue:
		if _running:
			stop(stop_fade_s)
			_held_by_cue = true
	elif cue_id == resume_on_cue:
		if _held_by_cue:
			start(resume_fade_s)


func _on_player_escaped(_run_time_s: float) -> void:
	_held_by_cue = false
	stop(END_FADE_S)


func _on_player_died(_cause: StringName) -> void:
	_death_serial += 1
	if not is_inside_tree():
		return
	var timer: SceneTreeTimer = get_tree().create_timer(Balance.DEATH_CUT_S, false, true)
	timer.timeout.connect(_on_death_cut.bind(_death_serial))


func _on_death_cut(serial: int) -> void:
	if serial == _death_serial and Game.state == Ids.STATE_DEAD:
		_held_by_cue = false
		stop(END_FADE_S)


func _on_run_requested() -> void:
	_death_serial += 1
	_ended = false


func _on_run_started() -> void:
	if autostart and not _running:
		start(RANGE_FADE_S)
