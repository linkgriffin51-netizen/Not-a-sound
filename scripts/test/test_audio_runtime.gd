extends TestCase
## Acceptance test of package `audio_runtime` (tech.md 10.2). Items 1-17 run on clips registered with
## Sfx.register_clip and tiny generated AudioStreamWAVs; foundation base classes stand in for the player,
## the stalker, rooms, a door and hiding spots. A last check loads the real manifest: every clip whose
## file exists loads as an AudioStream with the right loop flag; the missing ones are printed.
## Order: 1, 3, 2, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 15, 16 (+ house settling), 14, 17, manifest.


## A stalker stand-in whose inspect sub-step can be set (the base class has no setter).
class TestStalker:
	extends StalkerBase

	func set_inspecting(spot: HidingSpotBase) -> void:
		_inspected_spot = spot
		_sub_step = Ids.SUB_INSPECT if spot != null else &""
		sub_step_changed.emit(_sub_step)


## A node with broken sound hooks of every kind the audit walks.
class HookFixture:
	extends Node
	var sfx_bogus: StringName = &"no_such_group_hook"
	var sfxp_bogus: StringName = &"no_such_prefix_"
	var sfx_silent: StringName = &"t_silent"
	var tension_groups: Dictionary = {1: &"no_such_group_tension"}
	var ambience_layers: Dictionary = {"no_such_group_layer": -10.0}
	var fallback_groups: Dictionary = {
		&"no_such_group_fallback":
		{"group": &"no_such_group_target", "volume_db": 0.0, "pitch": 1.0}
	}
	var ducks: Array[Dictionary] = [{"start": "sound:no_such_group_duck", "bus": &"Ambience"}]


const SHORT_S: float = 0.3
const LONG_S: float = 4.0
const MIX_RATE: int = 8000
const STEP_POINT_B: Vector3 = Vector3(5.0, 0.5, 0.0)
const SFX_ROOT: String = "res://assets/audio/sfx/"

var runtime: AudioRuntime = null
var director: AudioDirector = null
var player: PlayerBase = null
var stalker: TestStalker = null
var door: DoorBase = null
var spots: Dictionary = {}  # kind -> HidingSpotBase
var _cue_log: Array[Dictionary] = []  # { "cue": StringName, "frame": int }
var _sound_log: Array[Dictionary] = []  # { "group": StringName, "frame": int, "position": Vector3 }
var _saved: Dictionary = {}  # node path -> { property: value } restored at the end


func run() -> void:
	runtime = Sfx.get_backend() as AudioRuntime
	check(Sfx.has_backend() and runtime != null, "1 Sfx has the AudioRuntime backend")
	if runtime == null:
		return
	director = runtime.get_director()
	Game.cue_fired.connect(
		func(cue_id: StringName) -> void: _cue_log.append({"cue": cue_id, "frame": _frame()})
	)
	Sfx.sound_played.connect(_on_sound_played)
	_register_clips()
	_quiet_schedulers()
	begin_test_run()
	await wait_frames(2)
	await _test_voices()
	await _test_pools()
	await _test_loop_and_follow()
	_build_house()
	await _test_occlusion()
	await _test_ambience()
	await _test_pause_rule()
	await _test_tension()
	await _test_heartbeat()
	await _test_muffle()
	await _test_ducks()
	await _test_rain()
	_test_fallbacks()
	await _test_thunder_and_settling()
	await _test_end_state()
	_test_audit()
	await _test_real_manifest()
	_restore()


func _register_clips() -> void:
	_clip("t_shot3d", "Objects", true, false, SHORT_S)
	_clip("t_shot2d", "Body", false, false, SHORT_S)
	_clip("t_long2d", "Body", false, false, LONG_S)
	_clip("t_long3d", "Objects", true, false, LONG_S, 0.0, 17.0)
	_clip("t_stalker3d", "StalkerFeet", true, false, LONG_S, -5.0, 30.0)
	_clip("t_loop2d", "Ambience", false, true, 1.0)
	_clip("t_steps", "Footsteps", true, false, LONG_S, -4.0, 20.0)
	_clip("t_amb_house", "Ambience", false, true, 1.0)
	_clip("t_amb_rain", "Rain", false, true, 1.0)
	_clip("t_tension_1", "Tension", false, true, 1.0)
	_clip("t_tension_2", "Tension", false, true, 1.0)
	_clip("t_heart", "Body", false, false, SHORT_S)
	_clip("t_ui", "UI", false, false, SHORT_S)
	_clip("t_drone", "Tension", false, true, 1.0)
	_clip("t_thunder", "Ambience", false, false, LONG_S)
	_clip("t_settle", "Emitters", true, false, SHORT_S, 0.0, 16.0)
	_clip("t_fb_target", "Objects", true, false, LONG_S, -10.0, 12.0)
	_missing_clip("t_fb_missing", "Objects")
	_missing_clip("t_silent", "Objects")


func _clip(
	group: String,
	bus: String,
	spatial: bool,
	looped: bool,
	length_s: float,
	volume_db: float = 0.0,
	max_distance: float = 20.0
) -> SfxClip:
	var clip: SfxClip = SfxClip.new()
	clip.id = StringName(group + "_01")
	clip.group = StringName(group)
	clip.category = &"test"
	clip.loop = looped
	clip.spatial_3d = spatial
	clip.bus = StringName(bus)
	clip.volume_db = volume_db
	clip.max_distance = max_distance if spatial else 0.0
	clip.missing = false
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_8_BITS
	wav.mix_rate = MIX_RATE
	var data: PackedByteArray = PackedByteArray()
	data.resize(int(length_s * MIX_RATE))
	wav.data = data
	clip.stream = wav
	Sfx.register_clip(clip)
	return clip


func _missing_clip(group: String, bus: String) -> void:
	var clip: SfxClip = SfxClip.new()
	clip.id = StringName(group + "_01")
	clip.group = StringName(group)
	clip.bus = StringName(bus)
	clip.spatial_3d = true
	clip.max_distance = 10.0
	clip.missing = true
	Sfx.register_clip(clip)


## Thunder and settling would fire at random during the long middle of the test.
func _quiet_schedulers() -> void:
	_save(director.thunder, ["interval_s", "sfx_thunder"])
	_save(director.ambience, ["settle_first_after_s", "settle_interval_s", "sfx_settle"])
	_save(director.tension, ["tension_groups"])
	_save(director.heartbeat, ["sfx_heartbeat"])
	_save(director, ["sfx_death_drone"])
	director.thunder.interval_s = Vector2(1.0e6, 1.0e6)
	director.thunder.reset()
	director.ambience.settle_first_after_s = 1.0e6
	director.ambience.settle_interval_s = Vector2(1.0e6, 1.0e6)
	director.tension.tension_groups = {1: &"t_tension_1", 2: &"t_tension_2"}
	director.heartbeat.sfx_heartbeat = &"t_heart"
	director.sfx_death_drone = &"t_drone"


func _save(node: Node, properties: Array[String]) -> void:
	var values: Dictionary = {}
	for property: String in properties:
		values[property] = node.get(property)
	_saved[node] = values


func _restore() -> void:
	for node: Node in _saved.keys():
		for property: String in (_saved[node] as Dictionary).keys():
			node.set(property, _saved[node][property])


## Rooms: kitchen (A) and hallway (B) side by side through a door, cellar (C) under A.
func _build_house() -> void:
	_room(&"kitchen", Vector3(0.0, 1.25, 0.0), {"t_amb_house": -20.0, "t_amb_rain": -10.0})
	_room(&"hallway", Vector3(5.0, 1.25, 0.0), {"t_amb_house": -16.0})
	_room(&"cellar", Vector3(0.0, -1.4, 0.0), {})
	door = DoorBase.new()
	door.name = "door_test"
	door.instance_id = &"door_test"
	door.room_a = &"kitchen"
	door.room_b = &"hallway"
	add_child(door)
	door.position = Vector3(2.5, 0.0, 0.0)
	for kind: String in ["closet", "locker", "under_bed"]:
		var spot: HidingSpotBase = HidingSpotBase.new()
		spot.kind = kind
		spot.instance_id = StringName("spot_" + kind)
		add_child(spot)
		spot.position = Vector3(-1.5, 0.0, -1.5)
		spots[kind] = spot
	player = PlayerBase.new()
	add_child(player)
	stalker = TestStalker.new()
	add_child(stalker)
	stalker.position = Vector3(40.0, 0.0, 0.0)
	stalker.set_state(Ids.STALKER_PATROL)
	Level.set_tracked(player)


func _room(room_id: StringName, center: Vector3, layers: Dictionary) -> RoomVolume:
	var volume: RoomVolume = RoomVolume.new()
	volume.room_id = room_id
	volume.floor_y = center.y - 1.25
	volume.ambience_layers = layers
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(5.0, 2.5, 5.0)
	shape.shape = box
	volume.add_child(shape)
	volume.position = center
	add_child(volume)
	return volume


func _frame() -> int:
	return int(Engine.get_physics_frames())


func _on_sound_played(
	group: StringName, _clip_played: SfxClip, position: Vector3, _loudness: float
) -> void:
	_sound_log.append({"group": group, "frame": _frame(), "position": position})


func _sounds(group: StringName) -> Array[Dictionary]:
	return _sound_log.filter(func(entry: Dictionary) -> bool: return entry["group"] == group)


func _cues(cue_id: StringName) -> Array[Dictionary]:
	return _cue_log.filter(func(entry: Dictionary) -> bool: return entry["cue"] == cue_id)


func _player_of(handle: int) -> Node:
	var voice: SfxVoice = runtime.get_voice(handle)
	return voice.player if voice != null else null


func _bus_of(handle: int) -> String:
	var node: Node = _player_of(handle)
	return str(node.get(&"bus")) if node != null else "<none>"


func _pool_use(pool_name: StringName) -> int:
	var pool: Node = runtime.get_pool(pool_name)
	var used: int = 0
	for handle: int in runtime.get_voice_handles():
		if runtime.get_voice(handle).pool == pool:
			used += 1
	return used


func _count_nodes(root: Node) -> int:
	var total: int = 1
	for child: Node in root.get_children():
		total += _count_nodes(child)
	return total


func _bus_db(bus: StringName) -> float:
	return AudioServer.get_bus_volume_db(AudioServer.get_bus_index(bus))


func _duck_offset(bus: StringName) -> float:
	return _bus_db(bus) - director.mixer.get_base_volume_db(bus)


func _low_pass_hz(bus: StringName) -> float:
	var index: int = AudioServer.get_bus_index(bus)
	for slot: int in AudioServer.get_bus_effect_count(index):
		var effect: AudioEffectLowPassFilter = (
			AudioServer.get_bus_effect(index, slot) as AudioEffectLowPassFilter
		)
		if effect != null:
			return effect.cutoff_hz
	return -1.0


func _move_player(position: Vector3) -> void:
	player.global_position = position
	await wait_s(0.35)  # Level samples the tracked node at 10 Hz and needs two equal samples


func _test_voices() -> void:
	var handle: int = Sfx.play(&"t_shot3d", Vector3(1.0, 1.0, 1.0))
	check(handle > 0, "1 a 3D one-shot returns a handle (%d)" % handle)
	await wait_frames(1)
	check(Sfx.is_playing(handle), "1 is_playing on the next frame")
	for pool_name: StringName in [&"Shots3D", &"Loops3D"]:
		for node: Node in runtime.get_pool(pool_name).get_children():
			check_eq(
				(node as AudioStreamPlayer3D).area_mask,
				32,
				"3 %s/%s area_mask" % [pool_name, node.name]
			)
	var long_handle: int = Sfx.play(&"t_long3d", Vector3(2.0, 1.0, 0.0))
	var long_player: AudioStreamPlayer3D = _player_of(long_handle) as AudioStreamPlayer3D
	check(long_player != null, "3 a 3D clip plays on a 3D pool player")
	if long_player != null:
		check_near(long_player.max_distance, 17.0, 0.001, "3 max_distance follows the clip")
		check_near(long_player.unit_size, 17.0 / 4.0, 0.001, "3 unit_size = max_distance / 4")
		check_near(long_player.max_db, 0.0, 0.001, "3 Objects: max_db = v (near boost 0)")
	var stalker_player: AudioStreamPlayer3D = (
		_player_of(Sfx.play(&"t_stalker3d", Vector3(3.0, 1.0, 0.0))) as AudioStreamPlayer3D
	)
	if stalker_player != null:
		check_near(stalker_player.max_db, 1.0, 0.001, "3 StalkerFeet: max_db = min(v + 6, 6)")
	Sfx.stop_all(0.0)


func _test_pools() -> void:
	await wait_frames(1)
	var nodes_before: int = _count_nodes(runtime)
	for i: int in 60:
		if i % 2 == 0:
			Sfx.play(&"t_shot3d", Vector3(float(i % 7), 1.0, 0.0))
		else:
			Sfx.play(&"t_shot2d")
	check(runtime.get_voice_handles().size() <= 28, "2 60 shots use at most 28 players")
	check(_pool_use(&"Shots3D") <= 16 and _pool_use(&"Shots2D") <= 12, "2 pools never overfill")
	check_eq(_count_nodes(runtime), nodes_before, "2 no node was created")
	Sfx.stop_all(0.0)
	await wait_frames(1)
	var long_handle: int = Sfx.play(&"t_long2d")
	for i: int in 11:
		Sfx.play(&"t_shot2d")
	check_eq(_pool_use(&"Shots2D"), 12, "2 Shots2D full")
	var extra: int = Sfx.play(&"t_shot2d")
	check(extra > 0, "2 the next 2D shot plays")
	check(Sfx.is_playing(long_handle), "2 the long clip was not stolen")
	check_eq(_pool_use(&"Shots2D"), 12, "2 still 12 voices in Shots2D")
	Sfx.stop_all(0.0)


func _test_loop_and_follow() -> void:
	await wait_frames(1)
	var handle: int = Sfx.play_loop(&"t_loop2d", Sfx.NO_POSITION, 0.0, -3.0)
	await wait_frames(2)
	check(Sfx.is_playing(handle), "4 the loop plays")
	var loop_player: AudioStreamPlayer = _player_of(handle) as AudioStreamPlayer
	check(
		loop_player != null and loop_player.get_parent().name == "Loops2D",
		"4 a 2D loop is in Loops2D"
	)
	Sfx.set_volume(handle, -12.0)
	if loop_player != null:
		check_near(loop_player.volume_db, -12.0, 0.01, "4 set_volume")
	Sfx.stop(handle, 0.2)
	await wait_frames(3)
	check(Sfx.is_playing(handle), "4 still fading out")
	await wait_s(0.35)
	check(not Sfx.is_playing(handle), "4 silent and released within 0.4 s")
	if loop_player != null:
		check(loop_player.stream == null and not loop_player.playing, "4 the player is free again")
	var target: Node3D = Node3D.new()
	add_child(target)
	target.global_position = Vector3(2.0, 1.0, 2.0)
	var follow: int = Sfx.play_on(&"t_long3d", target)
	await wait_frames(1)
	target.global_position = Vector3(5.0, 1.0, -3.0)
	await wait_frames(2)
	var follow_player: Node3D = _player_of(follow) as Node3D
	check(follow_player != null, "5 play_on plays")
	if follow_player != null:
		check(
			follow_player.global_position.is_equal_approx(target.global_position),
			"5 the voice follows"
		)
	target.queue_free()
	await wait_s(0.25)
	check(not Sfx.is_playing(follow), "5 freeing the target stops the voice")


func _test_occlusion() -> void:
	await _move_player(Vector3(0.0, 0.0, 0.0))
	check_eq(Level.player_room, &"kitchen", "6 fixture: the listener is in the kitchen")
	var handle: int = Sfx.play(&"t_steps", STEP_POINT_B)
	check_eq(_bus_of(handle), "Footsteps.wall", "6 behind the closed door -> wall bus")
	var step_player: AudioStreamPlayer3D = _player_of(handle) as AudioStreamPlayer3D
	if step_player != null:
		check_eq(step_player.area_mask, 0, "6 an occluded voice is dry")
	door.set_state(Ids.DOOR_OPEN)
	await wait_frames(1)
	check_eq(_bus_of(handle), "Footsteps", "6 door open -> clip bus within 0.3 s")
	if step_player != null:
		check_eq(step_player.area_mask, 32, "6 open path keeps the reverb send")
		check_near(
			step_player.volume_db, -4.0 + runtime.open_path_gain_db, 0.01, "6 open path gain"
		)
	var below: int = Sfx.play(&"t_steps", Vector3(0.0, -2.0, 0.0))
	check_eq(_bus_of(below), "Footsteps.floor", "6 the other floor -> floor bus")
	door.set_state(Ids.DOOR_CLOSED)
	await wait_frames(1)
	check_eq(_bus_of(handle), "Footsteps.wall", "6 door closed again -> wall bus at once")
	var buses: Dictionary = {}
	for group: StringName in Sfx.call(&"get_groups"):
		for clip: SfxClip in Sfx.get_clips(group):
			if clip.spatial_3d:
				buses[clip.bus] = true
	for bus: StringName in buses.keys():
		for twin: Array in [[".wall", runtime.wall_cutoff_hz], [".floor", runtime.floor_cutoff_hz]]:
			var index: int = AudioServer.get_bus_index(String(bus) + String(twin[0]))
			check(index >= 0, "6 twin %s%s exists" % [bus, twin[0]])
			if index >= 0:
				check_eq(
					AudioServer.get_bus_send(index), bus, "6 %s%s sends to %s" % [bus, twin[0], bus]
				)
				check_near(
					_low_pass_hz(StringName(String(bus) + String(twin[0]))),
					float(twin[1]),
					0.1,
					"6 twin cut"
				)
	Sfx.stop(handle, 0.0)
	Sfx.stop(below, 0.0)


func _layer_groups() -> Dictionary:
	var result: Dictionary = {}
	for handle: int in runtime.get_voice_handles():
		var voice: SfxVoice = runtime.get_voice(handle)
		if voice.tag == AudioRuntime.TAG_LAYER and not voice.stopping:
			result[voice.clip.group] = handle
	return result


func _test_ambience() -> void:
	await wait_s(runtime.ambience_fade_s + 0.1)
	var layers: Dictionary = _layer_groups()
	check_eq(layers.size(), 2, "7 kitchen: two layers")
	check(layers.has(&"t_amb_house") and layers.has(&"t_amb_rain"), "7 kitchen layer groups")
	if layers.has(&"t_amb_rain"):
		check_eq(
			_bus_of(int(layers[&"t_amb_rain"])),
			String(runtime.rain_bus),
			"7 the rain layer is on rain_bus"
		)
	if layers.has(&"t_amb_house"):
		check_eq(
			_bus_of(int(layers[&"t_amb_house"])), "Ambience", "7 the room tone is on its clip's bus"
		)
	await _move_player(Vector3(5.0, 0.0, 0.0))
	await wait_s(runtime.ambience_fade_s + 0.1)
	check_eq(Level.player_room, &"hallway", "7 fixture: the tracked node is in the hallway")
	check_eq(runtime.get_voice_handles(&"t_amb_rain").size(), 0, "7 the kitchen-only layer stopped")
	layers = _layer_groups()
	check_eq(layers.keys(), [&"t_amb_house"], "7 exactly the hallway's layers play")
	if layers.has(&"t_amb_house"):
		var bed: Node = _player_of(int(layers[&"t_amb_house"]))
		check_near(
			float(bed.get(&"volume_db")), -16.0, 0.05, "7 the shared layer glided to the new dB"
		)
	await _move_player(Vector3(50.0, 0.0, 50.0))
	check_eq(Level.player_room, &"hallway", "7 in no room: player_room keeps its value")
	check_eq(
		_layer_groups().keys(), [&"t_amb_house"], "7 in no room the last room's layers keep playing"
	)
	await _move_player(Vector3(0.0, 0.0, 0.0))
	await wait_s(runtime.ambience_fade_s + 0.1)


func _test_pause_rule() -> void:
	var layers: Dictionary = _layer_groups()
	check(not layers.is_empty(), "8 fixture: room layers play")
	var world: int = Sfx.play(&"t_long3d", Vector3(1.0, 1.0, 1.0))
	await wait_frames(2)
	Game.open_note(&"note_02")
	await wait_frames(2)
	check_eq(Game.state, Ids.STATE_READING, "8 fixture: reading")
	for handle: int in layers.values():
		check(not bool(_player_of(handle).get(&"stream_paused")), "8 reading: layers keep playing")
	check(
		bool(_player_of(world).get(&"stream_paused")),
		"8 reading: a world one-shot is stream_paused"
	)
	_check_ui_plays("8 reading")
	Game.close_note()
	Game.pause()
	await wait_frames(2)
	check_eq(Game.state, Ids.STATE_PAUSED, "8 fixture: paused")
	for handle: int in layers.values():
		check(bool(_player_of(handle).get(&"stream_paused")), "8 paused: layers are stream_paused")
	check(
		bool(_player_of(world).get(&"stream_paused")), "8 paused: a world one-shot is stream_paused"
	)
	_check_ui_plays("8 paused")
	Game.resume()
	await wait_frames(2)
	for handle: int in layers.values():
		check(not bool(_player_of(handle).get(&"stream_paused")), "8 resumed: layers play again")
	Sfx.stop(world, 0.0)


func _check_ui_plays(label: String) -> void:
	var handle: int = Sfx.play(&"t_ui")
	check(handle > 0, label + ": a UI clip plays")
	var node: Node = _player_of(handle)
	if node != null:
		check(
			not bool(node.get(&"stream_paused")) and node.can_process(),
			label + ": the UI voice is not paused"
		)


func _targets(key: StringName) -> Array:
	var table: Dictionary = director.tension.layer_targets
	var row: Variant = table.get(
		key, table.get(String(key), [TensionLayer.OFF_DB, TensionLayer.OFF_DB])
	)
	return row as Array


func _check_tension(key: StringName, label: String) -> void:
	var row: Array = _targets(key)
	check_near(director.tension.get_layer_target(1), float(row[0]), 0.01, label + " layer 1 target")
	check_near(director.tension.get_layer_target(2), float(row[1]), 0.01, label + " layer 2 target")


func _check_tension_voices(key: StringName, label: String) -> void:
	var row: Array = _targets(key)
	for layer: int in [1, 2]:
		var on: bool = float(row[layer - 1]) > TensionLayer.SILENT_DB
		check_eq(
			director.tension.get_layer_handle(layer) > 0, on, "%s layer %d voice" % [label, layer]
		)


func _test_tension() -> void:
	var sting_before: int = _sounds(director.tension.sfx_sting).size()
	var longest_fade: float = 0.0
	for value: Variant in director.tension.fade_s.values():
		longest_fade = maxf(longest_fade, float(value))
	for state: StringName in [
		Ids.STALKER_PATROL, Ids.STALKER_SEARCH, Ids.STALKER_CHASE, Ids.STALKER_PATROL
	]:
		stalker.set_state(state)
		await wait_frames(2)
		_check_tension(state, "9 %s" % state)
		await wait_s(longest_fade + 0.1)
		_check_tension_voices(state, "9 %s" % state)
	check_eq(
		_sounds(director.tension.sfx_sting).size() - sting_before,
		1,
		"9 one sting: the move into chase"
	)
	player.enter_hiding(spots["closet"])
	stalker.set_state(Ids.STALKER_SEARCH)
	await wait_s(longest_fade + 0.1)
	stalker.set_inspecting(spots["closet"])
	await wait_frames(2)
	_check_tension(TensionLayer.KEY_INSPECT_OWN, "9 inspect of the player's own spot")
	await wait_s(longest_fade + 0.1)
	_check_tension_voices(TensionLayer.KEY_INSPECT_OWN, "9 inspect own: silent")
	stalker.set_inspecting(spots["locker"])
	await wait_frames(2)
	_check_tension(TensionLayer.KEY_INSPECT_OTHER, "9 inspect of another spot")
	stalker.set_inspecting(null)
	stalker.set_state(Ids.STALKER_PATROL)
	player.exit_hiding()
	await wait_s(longest_fade + 0.1)


func _beat_intervals(from_frame: int) -> Array[float]:
	var frames: Array[int] = []
	for entry: Dictionary in _sounds(director.heartbeat.sfx_heartbeat):
		if int(entry["frame"]) >= from_frame:
			frames.append(int(entry["frame"]))
	var result: Array[float] = []
	for i: int in range(1, frames.size()):
		result.append(float(frames[i] - frames[i - 1]) / 60.0)
	return result


func _test_heartbeat() -> void:
	player.enter_hiding(spots["closet"])
	for case: Array in [[12.0, 0.86], [1.0, 0.43]]:
		stalker.global_position = player.global_position + Vector3(float(case[0]), 0.0, 0.0)
		await wait_s(1.0)
		var start: int = _frame()
		await wait_s(3.0)
		var intervals: Array[float] = _beat_intervals(start)
		check(intervals.size() >= 2, "10 beats at %s m (%d)" % [case[0], intervals.size()])
		for interval: float in intervals:
			check_near(interval, float(case[1]), 0.05, "10 interval at %s m" % case[0])
	var buses: Dictionary = {}
	for handle: int in runtime.get_voice_handles(director.heartbeat.sfx_heartbeat):
		buses[_bus_of(handle)] = true
	check(buses.has("Body"), "10 the heartbeat plays on its clip's bus Body")
	check(not buses.has(String(runtime.tension_bus)), "10 never on the tension bus")
	player.exit_hiding()
	stalker.global_position = Vector3(40.0, 0.0, 0.0)


func _test_muffle() -> void:
	var wait: float = runtime.muffle_fade_s + 2.0 / 60.0
	for kind: Variant in runtime.hidden_cutoff_hz.keys():
		var spot: HidingSpotBase = spots.get(str(kind)) as HidingSpotBase
		check(spot != null, "11 fixture: a spot of kind %s" % kind)
		if spot == null:
			continue
		player.enter_hiding(spot)
		await wait_s(wait)
		check_near(
			_low_pass_hz(runtime.world_bus),
			float(runtime.hidden_cutoff_hz[kind]),
			1.0,
			"11 %s" % kind
		)
		player.set_flag(Ids.PFLAG_PEEKING, true)
		await wait_s(wait)
		check_near(
			_low_pass_hz(runtime.world_bus), runtime.peek_cutoff_hz, 1.0, "11 %s peeking" % kind
		)
		player.set_flag(Ids.PFLAG_PEEKING, false)
		player.exit_hiding()
		await wait_s(wait)
		check(_low_pass_hz(runtime.world_bus) >= 20000.0, "11 %s exit -> open" % kind)
	player.enter_hiding(spots["closet"])
	await wait_s(wait)
	spots["closet"].tear_open()
	await wait_s(wait)
	check(_low_pass_hz(runtime.world_bus) >= 20000.0, "11 tear_started opens the muffle")
	player.exit_hiding()


## Brings a trigger about (on) or ends it (off), the way the game would.
func _fire(trigger: String, on: bool) -> void:
	if trigger.begins_with("cue:"):
		Game.cue(StringName(trigger.trim_prefix("cue:")))
	elif trigger.begins_with("sound:"):
		Sfx.play(StringName(trigger.trim_prefix("sound:")), Vector3(0.0, 1.0, 0.0))
	elif trigger == "state:reading" and on:
		Game.open_note(&"note_02")
	elif trigger == "state:reading":
		Game.close_note()
	elif trigger == "state:paused" and on:
		Game.pause()
	elif trigger == "state:paused":
		Game.resume()
	elif trigger == "state:escaped":
		Game.escape()
	elif trigger.begins_with("tension:"):
		stalker.set_state(
			_state_at_level(int(trigger.trim_prefix("tension:"))) if on else Ids.STALKER_PATROL
		)
	elif trigger == "breath_hold":
		if on:
			player.enter_hiding(spots["closet"])
		player.set_flag(Ids.PFLAG_HOLDING_BREATH, on)
		if not on:
			player.exit_hiding()
	else:
		check(false, "test cannot bring about trigger '%s'" % trigger)


func _state_at_level(level: int) -> StringName:
	for state: Variant in director.tension.tension_levels.keys():
		if int(director.tension.tension_levels[state]) >= level:
			return StringName(str(state))
	return Ids.STALKER_PATROL


func _test_ducks() -> void:
	for row: Dictionary in runtime.ducks:
		var bus: StringName = StringName(str(row.get("bus", "")))
		var label: String = "12 %s" % row.get("id", "?")
		var depth: float = float(row.get("depth_db", 0.0))
		var hold: float = float(row.get("hold_s", -1.0))
		check_near(_duck_offset(bus), 0.0, 0.05, label + " starts undocked")
		_fire(str(row.get("start", "")), true)
		await wait_s(float(row.get("attack_s", 0.0)) + 2.0 / 60.0)
		check_near(
			_duck_offset(bus), depth, 0.5, label + " lowers %s by its depth in its attack" % bus
		)
		if hold >= 0.0:
			await wait_s(hold)
		else:
			var stop: String = str(row.get("stop", ""))
			_fire(stop if stop != "" else str(row.get("start", "")), false)
		await wait_s(float(row.get("release_s", 0.0)) + 0.1)
		check_near(_duck_offset(bus), 0.0, 0.1, label + " release restores %s" % bus)


func _test_rain() -> void:
	var reset_row: Dictionary = {}
	for row: Dictionary in runtime.rain_states:
		if str(row.get("on", "")) == "reset":
			reset_row = row
	for row: Dictionary in runtime.rain_states:
		var trigger: String = str(row.get("on", ""))
		if trigger == "reset":
			continue
		_fire(trigger, true)
		await wait_s(float(row.get("time_s", 0.0)) + 2.0 / 60.0)
		var cut: float = float(row.get("cutoff_hz", 0.0))
		check_near(_low_pass_hz(runtime.rain_bus), cut, 1.0, "13 %s: rain cut-off" % trigger)
		check_near(
			_duck_offset(runtime.rain_bus),
			float(row.get("gain_db", 0.0)),
			0.05,
			"13 %s: rain gain" % trigger
		)
		begin_test_run()
		await wait_frames(2)
		check_near(
			_low_pass_hz(runtime.rain_bus),
			float(reset_row.get("cutoff_hz", 0.0)),
			1.0,
			"13 reset cut-off"
		)
		check_near(
			_duck_offset(runtime.rain_bus),
			float(reset_row.get("gain_db", 0.0)),
			0.05,
			"13 reset gain"
		)


func _test_fallbacks() -> void:
	var table: Dictionary = runtime.get_fallback_groups()
	check_eq(table.size(), runtime.fallback_groups.size(), "15 every fallback row reaches Sfx")
	for group: StringName in table.keys():
		check(
			Sfx.has_group(table[group]["group"]),
			"15 the fallback of %s is a manifest group" % group
		)
	runtime.fallback_groups[&"t_fb_missing"] = {
		"group": &"t_fb_target", "volume_db": -6.0, "pitch": 0.7
	}
	Sfx.set_backend(runtime)
	check(Sfx.is_playable(&"t_fb_missing"), "15 a cut group with a fallback row is playable")
	var handle: int = Sfx.play(&"t_fb_missing", Vector3(0.0, 1.0, 0.0))
	var voice: SfxVoice = runtime.get_voice(handle)
	check(voice != null, "15 the cut group plays its fallback")
	if voice != null:
		check_eq(voice.clip.group, &"t_fb_target", "15 the fallback group's clip plays")
		check_near(voice.base_db, -10.0 - 6.0, 0.01, "15 with the row's volume")
		check_near(float(voice.player.get(&"pitch_scale")), 0.7, 0.001, "15 with the row's pitch")
	Sfx.stop(handle, 0.0)
	runtime.fallback_groups.erase(&"t_fb_missing")
	Sfx.set_backend(runtime)
	check(not Sfx.is_playable(&"t_fb_missing"), "15 fixture: row removed again")


func _test_thunder_and_settling() -> void:
	var thunder: Thunder = director.thunder
	thunder.sfx_thunder = &"t_thunder"
	thunder.interval_s = Vector2(1.0, 1.0)
	Game.go_to_title()
	_cue_log.clear()
	await wait_s(2.5)
	check(_cues(Ids.CUE_THUNDER_INCOMING).is_empty(), "16 no thunder in title")
	begin_test_run()
	Game.cue(Ids.CUE_S2_STARTED)
	_cue_log.clear()
	await wait_s(2.5)
	check(_cues(Ids.CUE_THUNDER_INCOMING).is_empty(), "16 no thunder during S2")
	Game.cue(Ids.CUE_S2_EMERGED)
	await wait_s(1.5)
	var incoming: Array[Dictionary] = _cues(Ids.CUE_THUNDER_INCOMING)
	var rolls: Array[Dictionary] = _sounds(&"t_thunder")
	check(incoming.size() == 1 and rolls.size() == 1, "16 one thunder after S2")
	if incoming.size() == 1 and rolls.size() == 1:
		var lead: float = float(int(rolls[0]["frame"]) - int(incoming[0]["frame"])) / 60.0
		check_near(
			lead, thunder.incoming_lead_s, 1.5 / 60.0, "16 thunder_incoming 0.3 s before the roll"
		)
		check_eq(_cues(Ids.CUE_THUNDER_STARTED).size(), 1, "16 thunder_started")
		var roll_frame: int = int(rolls[0]["frame"])
		thunder.interval_s = Vector2(1.0e6, 1.0e6)
		check_near(NoiseBus.mask, Balance.THUNDER_MASK, 0.001, "16 mask during the roll")
		await wait_frames(roll_frame + roundi(Balance.THUNDER_ROLL_S * 60.0) - 6 - _frame())
		check_near(NoiseBus.mask, Balance.THUNDER_MASK, 0.001, "16 mask until THUNDER_ROLL_S")
		await wait_frames(12)
		check_near(NoiseBus.mask, 1.0, 0.001, "16 mask restored after THUNDER_ROLL_S")
		check_eq(_cues(Ids.CUE_THUNDER_ENDED).size(), 1, "16 thunder_ended")
	thunder.interval_s = Vector2(1.0e6, 1.0e6)
	thunder.reset()
	await _test_settling()


## Not an item of 10.2: house settling plays next door, lifted, and never while the player hides.
func _test_settling() -> void:
	var ambience: AmbienceLayers = director.ambience
	ambience.sfx_settle = &"t_settle"
	ambience.settle_first_after_s = 0.0
	ambience.settle_interval_s = Vector2(0.5, 0.5)
	ambience.reset_run()
	await wait_s(1.2)
	var plays: Array[Dictionary] = _sounds(&"t_settle")
	check(plays.size() >= 1, "settle: the house settles")
	if not plays.is_empty():
		var at: Vector3 = plays[0]["position"]
		check_eq(
			Level.room_at(Vector3(at.x, 1.0, at.z)),
			&"hallway",
			"settle: in a room next to the player's"
		)
		check_near(at.y, ambience.settle_height_m, 0.01, "settle: lifted to settle_height_m")
	player.enter_hiding(spots["closet"])
	var before: int = _sounds(&"t_settle").size()
	await wait_s(1.2)
	check_eq(_sounds(&"t_settle").size(), before, "settle: never while the player hides")
	player.exit_hiding()
	ambience.settle_first_after_s = 1.0e6
	ambience.settle_interval_s = Vector2(1.0e6, 1.0e6)
	ambience.reset_run()


func _end_state_group(bus: StringName) -> StringName:
	var group: StringName = StringName("t_end_" + String(bus))
	if not Sfx.has_group(group):
		_clip(String(group), String(bus), false, false, SHORT_S)
	return group


func _check_end_buses(label: String, allowed: bool) -> void:
	for bus: StringName in runtime.end_state_buses:
		var handle: int = Sfx.play(_end_state_group(bus))
		check_eq(
			handle > 0,
			allowed,
			"%s: a clip on %s %s" % [label, bus, "plays" if allowed else "is refused"]
		)


func _test_end_state() -> void:
	begin_test_run()
	await wait_frames(2)
	stalker.set_state(Ids.STALKER_CHASE)
	Sfx.play(&"pistol_shot", Vector3(0.0, 1.0, 0.0))
	await wait_s(0.6)
	check(director.tension.get_layer_handle(2) > 0, "14 fixture: the tension layers play")
	check(director.mixer.get_duck_db(runtime.ambience_bus) < -1.0, "14 fixture: Ambience is ducked")
	var world: int = Sfx.play(&"t_steps", Vector3(1.0, 0.5, 1.0))
	Game.escape()
	await wait_frames(1)
	var voices: int = runtime.get_voice_handles().size()
	check_eq(
		Sfx.play(&"t_steps", Vector3(1.0, 0.5, 1.0)), -1, "14 escaped: a Footsteps clip is refused"
	)
	check_eq(
		runtime.get_voice_handles().size(), voices, "14 escaped: no voice for the refused clip"
	)
	_check_end_buses("14 escaped", true)
	await wait_s(Balance.ESCAPE_FADE_S + 0.1)
	for row: Dictionary in runtime.ducks:
		var bus: StringName = StringName(str(row.get("bus", "")))
		check_near(
			director.mixer.get_duck_db(bus),
			0.0,
			0.01,
			"14 escaped: duck %s released" % row.get("id")
		)
	for layer: int in [1, 2]:
		check_eq(
			director.tension.get_layer_handle(layer),
			-1,
			"14 escaped: tension layer %d silent" % layer
		)
	check(not Sfx.is_playing(world), "14 escaped: world voices faded out")
	await wait_s(Balance.ESCAPE_DOOR_CREAK_S - Balance.ESCAPE_FADE_S)
	check_eq(_sounds(director.sfx_escape_creak).size(), 1, "14 escaped: the door creak at 4.0 s")
	stalker.set_state(Ids.STALKER_PATROL)
	begin_test_run()
	await wait_frames(2)
	var opened: int = Sfx.play(&"t_steps", Vector3(1.0, 0.5, 1.0))
	check(opened > 0, "14 run_requested opens the gate")
	await _test_death()


func _test_death() -> void:
	var world: int = Sfx.play(&"t_steps", Vector3(1.0, 0.5, 1.0))
	var body: int = Sfx.play(&"t_long2d")
	Game.kill_player(&"heard")
	await wait_s(Balance.DEATH_CUT_S - 0.1)
	check(Sfx.is_playing(world) and Sfx.is_playing(body), "14 died: voices play until the cut")
	await wait_s(0.1 + 3.0 / 60.0)
	check(runtime.get_voice_handles().is_empty(), "14 died: every voice stopped at the cut")
	check_eq(
		Sfx.play(&"t_steps", Vector3(1.0, 0.5, 1.0)), -1, "14 died: a Footsteps clip is refused"
	)
	_check_end_buses("14 death silence", false)
	await wait_s(Balance.DEATH_SILENCE_S - 0.2)
	check(runtime.get_voice_handles().is_empty(), "14 died: total silence for DEATH_SILENCE_S")
	await wait_s(0.3)
	var drone: int = director.get_death_drone_handle()
	check(drone > 0, "14 died: then the death drone")
	check_eq(_bus_of(drone), String(runtime.tension_bus), "14 the death drone is on Tension")
	check_eq(
		Sfx.play(&"t_steps", Vector3(1.0, 0.5, 1.0)),
		-1,
		"14 after the silence Footsteps stays refused"
	)
	_check_end_buses("14 after the silence", true)
	begin_test_run()
	await wait_frames(2)
	check(
		Sfx.play(&"t_steps", Vector3(1.0, 0.5, 1.0)) > 0,
		"14 run_requested opens the gate after death"
	)
	await wait_s(director.death_drone_fade_out_s + 0.1)
	check(not Sfx.is_playing(drone), "14 the death drone fades out on run_requested")


func _has_error(audit: AuditSfx, needle: String) -> bool:
	for line: String in audit.errors:
		if line.contains(needle):
			return true
	return false


func _test_audit() -> void:
	var audit: AuditSfx = AuditSfx.new()
	audit.run_on_ready = false
	add_child(audit)
	audit.audit_manifest(AuditSfx.MANIFEST_PATH)
	check(audit.errors.is_empty(), "17 the manifest passes the audit: %s" % ", ".join(audit.errors))
	audit.clear()
	audit.audit_scene_file("res://scenes/audio/audio_runtime.tscn")
	check(
		not _has_error(audit, "unknown group"),
		"17 audio_runtime.tscn hooks: %s" % ", ".join(audit.errors)
	)
	check(
		audit.referenced.has("tension_low") and audit.referenced.has("pickup_battery"),
		"17 walks Dictionaries"
	)
	check(audit.referenced.has("pistol_shot"), "17 walks the ducks triggers")
	audit.clear()
	var fixture: HookFixture = HookFixture.new()
	audit.audit_node_tree(fixture, "fixture")
	audit.audit_references()
	fixture.free()
	for needle: String in [
		"sfx_bogus",
		"no_such_prefix_wood",
		"no_such_group_tension",
		"no_such_group_layer",
		"no_such_group_fallback",
		"no_such_group_target",
		"no_such_group_duck",
		"silent: group 't_silent'",
	]:
		check(_has_error(audit, needle), "17 the audit reports %s" % needle)
	audit.queue_free()


func _loops(stream: AudioStream) -> bool:
	if stream is AudioStreamWAV:
		return (stream as AudioStreamWAV).loop_mode != AudioStreamWAV.LOOP_DISABLED
	return bool(stream.get(&"loop")) if &"loop" in stream else false


func _test_real_manifest() -> void:
	await Sfx.preload_all()
	var missing: PackedStringArray = PackedStringArray()
	var loaded: int = 0
	for group: StringName in Sfx.call(&"get_groups"):
		for clip: SfxClip in Sfx.get_clips(group):
			if not clip.file.begins_with(SFX_ROOT):
				continue
			if clip.missing:
				check(
					not ResourceLoader.exists(clip.file),
					"manifest: %s marked missing but exists" % clip.id
				)
				missing.append(String(clip.id))
				continue
			check(load(clip.file) is AudioStream, "manifest: %s loads as an AudioStream" % clip.id)
			var stream: AudioStream = runtime.prepare_stream(clip)
			check(stream != null, "manifest: %s is prepared by the backend" % clip.id)
			if stream != null:
				loaded += 1
				check_eq(
					_loops(stream), clip.loop, "manifest: %s loops iff it is a loop clip" % clip.id
				)
	missing.sort()
	print(
		(
			"Real manifest: %d clips load, %d missing: %s"
			% [loaded, missing.size(), ", ".join(missing)]
		)
	)
	check(loaded > 0, "manifest: clips load")
