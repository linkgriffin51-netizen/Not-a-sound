class_name TensionLayer
extends Node
## Two looping drones and two one-shot textures driven by the stalker's state (tech.md 4.9; every
## number is sound.md 10). No music. A layer's voice exists only while its target is not off; off is
## stored as -80 dB in `layer_targets`. Layer 1 rises by up to `layer1_trim_db` as the stalker comes near.

const OFF_DB: float = -80.0
## A layer glided down to this level is stopped.
const SILENT_DB: float = -60.0
const KEY_INSPECT_OWN: StringName = &"inspect_own"
const KEY_INSPECT_OTHER: StringName = &"inspect_other"

## Layer index -> loop group.
@export var tension_groups: Dictionary = {1: &"tension_low", 2: &"tension_high"}
## Stalker state -> tension level (drives the fade choice, duck D4 and the settling gate).
@export var tension_levels: Dictionary = {
	&"dormant": 0,
	&"breakout": 0,
	&"patrol": 0,
	&"stagger": 0,
	&"retreat": 0,
	&"investigate": 1,
	&"search": 1,
	&"chase": 2,
	&"attack": 2,
}
## Key -> [layer 1 dB, layer 2 dB]; a state not listed is [off, off].
@export var layer_targets: Dictionary = {
	&"investigate": [-16.0, OFF_DB],
	&"search": [-12.0, OFF_DB],
	&"inspect_own": [OFF_DB, OFF_DB],
	&"inspect_other": [-12.0, OFF_DB],
	&"chase": [-14.0, -5.0],
	&"attack": [-14.0, -3.0],
}
## Fade time by kind of change.
@export var fade_s: Dictionary = {
	&"up_0_1": 2.0,
	&"up_1_2": 0.25,
	&"down_2_1": 2.5,
	&"down_1_0": 5.0,
	&"stagger": 0.4,
	&"inspect_own_in": 0.6,
	&"inspect_own_out": 1.5,
	&"s6_pause": 0.5,
}
@export var layer1_trim_db: float = 4.0
@export var trim_near_m: float = 3.0
@export var trim_far_m: float = 12.0
@export var s6_pause_hold_s: float = 3.0
@export var sfx_sting: StringName = &"sting_spotted"
@export var sfx_swell: StringName = &"tension_swell"
@export var swell_cooldown_s: float = 20.0

var _runtime: AudioRuntime = null
var _director: AudioDirector = null
var _key: StringName = &""
var _level: int = 0
var _silenced: bool = false  # after the death cut or the escape, until the next run
var _pause_left_s: float = 0.0  # cue s6_stair_pause hold
var _swell_left_s: float = 0.0
var _layers: Array[Dictionary] = []  # per layer: handle, current, goal, rate, tried


func setup(runtime: AudioRuntime, director: AudioDirector) -> void:
	_runtime = runtime
	_director = director
	for i: int in 2:
		_layers.append(
			{"handle": -1, "current": SILENT_DB, "goal": OFF_DB, "rate": 0.0, "tried": false}
		)
	Game.stalker_state_changed.connect(_on_stalker_state_changed)
	Game.stalker_registered.connect(_on_stalker_registered)
	Game.cue_fired.connect(_on_cue_fired)
	if Game.stalker != null and is_instance_valid(Game.stalker):
		_on_stalker_registered(Game.stalker)


func _process(delta: float) -> void:
	if _runtime == null:
		return
	if _swell_left_s > 0.0 and not get_tree().paused:
		_swell_left_s -= delta
	if _pause_left_s > 0.0 and not get_tree().paused:
		_pause_left_s -= delta
		if _pause_left_s <= 0.0:
			_retarget(_key, _fade(&"up_0_1"))
	_update_key()
	for i: int in _layers.size():
		_update_layer(i, delta)


## The tension level of the stalker's state (0 calm, 1 looking, 2 it has you).
func get_level() -> int:
	return _level


## Target dB of layer 1 or 2 (OFF_DB = off).
func get_layer_target(layer: int) -> float:
	return float(_layers[layer - 1]["goal"]) if layer >= 1 and layer <= _layers.size() else OFF_DB


## The handle of a layer's voice, or -1 while it is off.
func get_layer_handle(layer: int) -> int:
	if layer < 1 or layer > _layers.size():
		return -1
	var handle: int = int(_layers[layer - 1]["handle"])
	return handle if Sfx.is_playing(handle) else -1


## The key of layer_targets in force (a stalker state, inspect_own or inspect_other).
func get_key() -> StringName:
	return _key


## Leaving a run: both layers out over `fade`, level 0.
func reset(fade: float) -> void:
	_silenced = false
	_pause_left_s = 0.0
	_swell_left_s = 0.0
	_key = &""
	_level = 0
	_set_goals(OFF_DB, OFF_DB, fade)


## Death cut (fade 0) or escape: both layers off and nothing more until the next run.
func silence(fade: float) -> void:
	_silenced = true
	_level = 0
	_set_goals(OFF_DB, OFF_DB, fade)
	if fade <= 0.0:
		for layer: Dictionary in _layers:
			Sfx.stop(int(layer["handle"]), 0.0)
			layer["handle"] = -1
			layer["current"] = SILENT_DB


func _compute_key() -> StringName:
	var stalker: StalkerBase = Game.stalker
	var live: bool = Game.state != Ids.STATE_TITLE and not _silenced
	if not live or stalker == null or not is_instance_valid(stalker):
		return &""
	if stalker.get_sub_step() == Ids.SUB_INSPECT:
		var spot: HidingSpotBase = stalker.get_inspected_spot()
		var player: PlayerBase = Game.player
		var own: bool = (
			spot != null
			and player != null
			and is_instance_valid(player)
			and player.get_hiding_spot() == spot
		)
		return KEY_INSPECT_OWN if own else KEY_INSPECT_OTHER
	return stalker.get_state()


func _update_key() -> void:
	var key: StringName = _compute_key()
	if key == _key:
		return
	var previous_key: StringName = _key
	var previous_level: int = _level
	_key = key
	_level = _level_of(key)
	_retarget(key, _pick_fade(previous_key, key, previous_level, _level))


func _level_of(key: StringName) -> int:
	if key == KEY_INSPECT_OWN or key == KEY_INSPECT_OTHER:
		key = Ids.STALKER_SEARCH if Game.stalker == null else Game.stalker.get_state()
	if tension_levels.has(key):
		return int(tension_levels[key])
	return int(tension_levels.get(String(key), 0))


func _pick_fade(
	previous_key: StringName, key: StringName, previous_level: int, level: int
) -> float:
	if key == Ids.STALKER_STAGGER:
		return _fade(&"stagger")
	if key == KEY_INSPECT_OWN:
		return _fade(&"inspect_own_in")
	if previous_key == KEY_INSPECT_OWN:
		return _fade(&"inspect_own_out")
	if level > previous_level:
		return _fade(&"up_1_2") if level >= 2 else _fade(&"up_0_1")
	if level < previous_level:
		return _fade(&"down_2_1") if level >= 1 else _fade(&"down_1_0")
	return _fade(&"up_1_2") if level >= 2 else _fade(&"up_0_1")


func _fade(kind: StringName) -> float:
	if fade_s.has(kind):
		return float(fade_s[kind])
	return float(fade_s.get(String(kind), 1.0))


func _retarget(key: StringName, fade: float) -> void:
	var row: Array = []
	if layer_targets.has(key):
		row = layer_targets[key]
	elif layer_targets.has(String(key)):
		row = layer_targets[String(key)]
	var first: float = float(row[0]) if row.size() > 0 else OFF_DB
	var second: float = float(row[1]) if row.size() > 1 else OFF_DB
	if _pause_left_s > 0.0:
		first = OFF_DB
		second = OFF_DB
	_set_goals(first, second, fade)


func _set_goals(first: float, second: float, fade: float) -> void:
	var goals: Array[float] = [first, second]
	for i: int in _layers.size():
		var layer: Dictionary = _layers[i]
		var goal: float = goals[i]
		layer["goal"] = goal
		layer["tried"] = false
		var span: float = absf(maxf(goal, SILENT_DB) - float(layer["current"]))
		layer["rate"] = INF if fade <= 0.0 else span / fade


func _update_layer(index: int, delta: float) -> void:
	var layer: Dictionary = _layers[index]
	var goal: float = float(layer["goal"])
	var handle: int = int(layer["handle"])
	var playing: bool = Sfx.is_playing(handle)
	if goal <= SILENT_DB and not playing:
		layer["current"] = SILENT_DB
		return
	var trim: float = _trim_db() if index == 0 else 0.0
	if not playing:
		# One start per target: a cut group (no file, no fallback) or a full pool is not retried
		# every frame, which would emit Sfx.sound_played 60 times a second.
		if bool(layer["tried"]):
			return
		layer["tried"] = true
		var group: StringName = _group_of(index + 1)
		layer["current"] = SILENT_DB
		handle = Sfx.play_loop(group, Sfx.NO_POSITION, 0.0, SILENT_DB) if group != &"" else -1
		layer["handle"] = handle
		if handle < 0:
			return
	var current: float = move_toward(
		float(layer["current"]), maxf(goal, SILENT_DB), float(layer["rate"]) * delta
	)
	layer["current"] = current
	if goal <= SILENT_DB and current <= SILENT_DB:
		Sfx.stop(handle, 0.0)
		layer["handle"] = -1
		return
	Sfx.set_volume(handle, current + trim)


func _group_of(layer: int) -> StringName:
	if tension_groups.has(layer):
		return StringName(str(tension_groups[layer]))
	return StringName(str(tension_groups.get(str(layer), "")))


## 0 dB at trim_far_m or more from the stalker, rising linearly to layer1_trim_db at trim_near_m.
func _trim_db() -> float:
	var player: PlayerBase = Game.player
	var stalker: StalkerBase = Game.stalker
	if (
		player == null
		or stalker == null
		or not is_instance_valid(player)
		or not is_instance_valid(stalker)
	):
		return 0.0
	if not player.is_inside_tree() or not stalker.is_inside_tree():
		return 0.0
	var distance: float = player.global_position.distance_to(stalker.global_position)
	var span: float = maxf(trim_far_m - trim_near_m, 0.001)
	return layer1_trim_db * clampf((trim_far_m - distance) / span, 0.0, 1.0)


func _on_stalker_registered(stalker: StalkerBase) -> void:
	if not stalker.sub_step_changed.is_connected(_on_sub_step_changed):
		stalker.sub_step_changed.connect(_on_sub_step_changed)


func _on_sub_step_changed(_sub_step: StringName) -> void:
	_update_key()


## The stingers: `sfx_sting` when the state becomes chase; `sfx_swell` when it becomes search while
## the player hides in the room the stalker is in (cooldown).
func _on_stalker_state_changed(state: StringName, previous: StringName) -> void:
	if _silenced or Game.state == Ids.STATE_TITLE:
		return
	if state == Ids.STALKER_CHASE and previous != Ids.STALKER_CHASE:
		Sfx.play(sfx_sting)
	if state == Ids.STALKER_SEARCH and _player_hides_near_stalker():
		_play_swell()
	_update_key()


func _player_hides_near_stalker() -> bool:
	var player: PlayerBase = Game.player
	var stalker: StalkerBase = Game.stalker
	if (
		player == null
		or stalker == null
		or not is_instance_valid(player)
		or not is_instance_valid(stalker)
	):
		return false
	if not player.is_hiding():
		return false
	var room: StringName = Level.room_at(stalker.global_position)
	return room != &"" and room == Level.room_at(player.get_feet_position() + Vector3.UP * 0.3)


func _play_swell() -> void:
	if _swell_left_s > 0.0:
		return
	_swell_left_s = swell_cooldown_s
	Sfx.play(sfx_swell)


func _on_cue_fired(cue_id: StringName) -> void:
	if _silenced:
		return
	if cue_id == Ids.CUE_S6_STARTED:
		_play_swell()
	elif cue_id == Ids.CUE_S6_STAIR_PAUSE:
		_pause_left_s = s6_pause_hold_s
		_set_goals(OFF_DB, OFF_DB, _fade(&"s6_pause"))
