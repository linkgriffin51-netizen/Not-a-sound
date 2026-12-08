class_name AmbienceLayers
extends Node
## Room layers and house settling (tech.md 4.8; values: sound.md 9.1, 9.3).
## Room layers: the `ambience_layers` (group -> dB) of the RoomVolume the tracked node is in are 2D loops
## on their own clip's bus; on Level.player_room_changed they crossfade over `ambience_fade_s` (an export
## of the AudioRuntime root). While the tracked node is in no room the last room's mix stays.
## House settling: one `sfx_settle` clip at a random point of a room next to the player's, now and then,
## only when nothing it could be mistaken for is going on.

@export var sfx_settle: StringName = &"house_settle"
@export var settle_interval_s: Vector2 = Vector2(18.0, 45.0)
@export var settle_first_after_s: float = 20.0
@export var settle_height_m: float = 2.4
@export var settle_height_cellar_m: float = 2.0
@export var settle_level_db: Vector2 = Vector2(-3.0, 3.0)
@export var settle_quiet_after_search_s: float = 25.0
@export var settle_stalker_clear_m: float = 6.0
@export var settle_quiet_after_stir_s: float = 8.0

var _runtime: AudioRuntime = null
var _director: AudioDirector = null
var _layers: Dictionary = {}  # group -> handle of its loop voice
var _settle_left_s: float = 0.0


func setup(runtime: AudioRuntime, director: AudioDirector) -> void:
	_runtime = runtime
	_director = director
	Level.player_room_changed.connect(_on_player_room_changed)
	reset_run()


func _physics_process(delta: float) -> void:
	if _runtime == null or Game.state != Ids.STATE_PLAYING:
		return
	_settle_left_s -= delta
	if _settle_left_s > 0.0:
		return
	_settle_left_s = _random_interval()
	if Game.run_time_s < settle_first_after_s:
		_settle_left_s = maxf(_settle_left_s, settle_first_after_s - Game.run_time_s)
		return
	_try_settle()


## Makes the layer set of `room_id` the target (tech.md 4.8). An unknown room keeps the current mix.
func apply_room(room_id: StringName) -> void:
	if Game.state == Ids.STATE_DEAD or Game.state == Ids.STATE_ESCAPED:
		return
	var volume: RoomVolume = Level.get_room(room_id)
	if volume == null:
		return
	var fade: float = _runtime.ambience_fade_s
	var wanted: Dictionary = {}
	for key: Variant in volume.ambience_layers.keys():
		wanted[StringName(str(key))] = float(volume.ambience_layers[key])
	for group: StringName in get_active_layers().keys():
		if not wanted.has(group):
			Sfx.stop(int(_layers[group]), fade)
			_layers.erase(group)
	for group: StringName in wanted.keys():
		_set_layer(group, float(wanted[group]), fade)


## group -> handle of every room layer that is playing.
func get_active_layers() -> Dictionary:
	for group: StringName in _layers.keys():
		if not Sfx.is_playing(int(_layers[group])):
			_layers.erase(group)
	return _layers.duplicate()


## The escape (sound.md 9.5): the named layers glide (or fade in) to their dB over `fade_s`, every
## other layer fades out. Returns the handles that keep playing.
func escape(layers: Dictionary, fade_s: float) -> Array[int]:
	var keep: Array[int] = []
	var wanted: Dictionary = {}
	for key: Variant in layers.keys():
		wanted[StringName(str(key))] = float(layers[key])
	for group: StringName in get_active_layers().keys():
		if not wanted.has(group):
			Sfx.stop(int(_layers[group]), fade_s)
			_layers.erase(group)
	for group: StringName in wanted.keys():
		_set_layer(group, float(wanted[group]), fade_s)
		if _layers.has(group):
			keep.append(int(_layers[group]))
	return keep


## The death cut stopped every voice: forget the handles.
func forget_all() -> void:
	_layers.clear()


## A run or the title was requested: the beds keep playing; the settling timer starts over.
func reset_run() -> void:
	_settle_left_s = _random_interval()


## A new run: the settling timer restarts, and the tracked room's layers are applied again. The room
## change of a reload can arrive while the state is still `dead` or `escaped` (begin_play comes after
## level_ready), when apply_room ignores it; without this a restart after death would have no beds.
func on_run_started() -> void:
	_settle_left_s = maxf(_random_interval(), settle_first_after_s)
	if Level.player_room != &"":
		apply_room(Level.player_room)


func _set_layer(group: StringName, volume_db: float, fade_s: float) -> void:
	var handle: int = int(_layers.get(group, -1))
	if Sfx.is_playing(handle):
		Sfx.set_volume(handle, volume_db, fade_s)
		return
	handle = Sfx.play_loop(group, Sfx.NO_POSITION, fade_s, volume_db)
	if handle > 0:
		_runtime.tag_voice(handle, AudioRuntime.TAG_LAYER)
		_layers[group] = handle
	else:
		_layers.erase(group)


func _random_interval() -> float:
	return randf_range(
		minf(settle_interval_s.x, settle_interval_s.y),
		maxf(settle_interval_s.x, settle_interval_s.y)
	)


## sound.md 9.3: every condition must hold, otherwise the timer simply restarts.
func _try_settle() -> void:
	if not _settle_allowed():
		return
	var rooms: Array[StringName] = Level.get_adjacent_rooms(Level.player_room)
	if rooms.is_empty():
		return
	var volume: RoomVolume = Level.get_room(rooms[randi() % rooms.size()])
	if volume == null:
		return
	var point: Vector3 = volume.get_random_point()
	var cellar: bool = Level.floor_at(point) < 0
	point += Vector3.UP * (settle_height_cellar_m if cellar else settle_height_m)
	var stalker: StalkerBase = Game.stalker
	if stalker != null and is_instance_valid(stalker) and stalker.is_inside_tree():
		if stalker.global_position.distance_to(point) <= settle_stalker_clear_m:
			return
	Sfx.play(sfx_settle, point, randf_range(settle_level_db.x, settle_level_db.y))


func _settle_allowed() -> bool:
	if _director.tension.get_level() != 0 or _director.is_in_s2():
		return false
	if _director.seconds_since_cue(Ids.CUE_FIRST_SEARCH_ENDED) < settle_quiet_after_search_s:
		return false
	if _director.seconds_since_cue(Ids.CUE_S1_STIR) < settle_quiet_after_stir_s:
		return false
	var player: PlayerBase = Game.player
	if player != null and is_instance_valid(player) and player.is_hiding():
		return false
	return not _director.both_on_cellar_level()


func _on_player_room_changed(room_id: StringName, _previous: StringName) -> void:
	apply_room(room_id)
