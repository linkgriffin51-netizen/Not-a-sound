extends RefCounted
## Part two of the audio_runtime acceptance test (tech.md 10.2), driven by test_audio_runtime.gd and split
## out of it for gdlint's 1000-line limit (not a scene; loaded by path).
## (a) Every exported default of scenes/audio/audio_runtime.tscn, the pools and the Balance times the
## package relies on, against sound.md number by number (the expected values below are copied from
## sound.md 1, 2.3, 7.2, 7.3, 9.3-9.5, 10, 12.2 and 13 and tech.md 4.3-4.10 - not from the code).
## (b) Rules of sound.md / tech.md that the numbered items do not reach: leaving a run, level_cleared, the
## sash at run start, the listener at the feet, one-shot fades, the tension trim / S6 pause / swell /
## cut layer, the heartbeat levels, the quiet after a stir, cut thunder, escape layers, beds after death,
## and a level freed and re-created three times in a row (Main's retry / title reload) with every loop
## sounding each time.
## (c) Item 17's audit checks and the real manifest load.


## Level-owned 2D loops (beds) that fade out over 1.5 s when their level leaves the tree.
class LevelBeds:
	extends Node
	var count: int = 0
	var handles: Array[int] = []

	func _ready() -> void:
		for i: int in count:
			handles.append(Sfx.play_loop(&"t_loop2d", Sfx.NO_POSITION, 0.5, -20.0))

	func _exit_tree() -> void:
		for handle: int in handles:
			Sfx.stop(handle, 1.5)


## A node a 3D loop follows (like the stalker's breath) and that never stops it itself.
class Breather:
	extends Node3D
	var handle: int = -1

	func _ready() -> void:
		handle = Sfx.play_loop_on(&"t_emit_loop", self)


const BACKEND_SCENE: String = "res://scenes/audio/audio_runtime.tscn"
const OFF: float = -80.0
const SFX_ROOT: String = "res://assets/audio/sfx/"
const POOLS: Array = [
	["Shots3D", 16, "AudioStreamPlayer3D", Node.PROCESS_MODE_PAUSABLE],
	["Shots2D", 12, "AudioStreamPlayer", Node.PROCESS_MODE_PAUSABLE],
	["Loops3D", 10, "AudioStreamPlayer3D", Node.PROCESS_MODE_PAUSABLE],
	["Loops2D", 12, "AudioStreamPlayer", Node.PROCESS_MODE_ALWAYS],
	["Unpaused", 4, "AudioStreamPlayer", Node.PROCESS_MODE_ALWAYS],
]
const DIRECTOR_PARTS: Array[String] = ["Mixer", "Ambience", "Tension", "Heartbeat", "Thunder"]

var t: TestCase = null
var runtime: AudioRuntime = null
var director: AudioDirector = null
var player: PlayerBase = null
var stalker: StalkerBase = null
var spots: Dictionary = {}
var _log: Array[Dictionary] = []  # { "group", "frame", "position" }
var _cue_log: Array[Dictionary] = []  # { "cue", "frame" }


func _init(test: TestCase, backend: AudioRuntime) -> void:
	t = test
	runtime = backend
	director = backend.get_director()
	Sfx.sound_played.connect(_on_sound_played)
	Game.cue_fired.connect(_on_cue_fired)


func set_fixture(new_player: PlayerBase, new_stalker: StalkerBase, new_spots: Dictionary) -> void:
	player = new_player
	stalker = new_stalker
	spots = new_spots


# ---- (a) the exported tables against sound.md -------------------------------------------------


func check_tables() -> void:
	var scene: Node = (load(BACKEND_SCENE) as PackedScene).instantiate()
	t.check_eq(
		scene.process_mode, Node.PROCESS_MODE_ALWAYS, "tables AudioRuntime process_mode ALWAYS"
	)
	_check_props(scene, "AudioRuntime", _runtime_expected())
	_check_props(scene.get_node("Director"), "Director", _director_expected())
	_check_props(scene.get_node("Director/Ambience"), "Ambience", _settle_expected())
	_check_props(scene.get_node("Director/Tension"), "Tension", _tension_expected())
	_check_props(scene.get_node("Director/Heartbeat"), "Heartbeat", _heartbeat_expected())
	_check_props(
		scene.get_node("Director/Thunder"),
		"Thunder",
		{
			"sfx_thunder": "thunder_roll",
			"interval_s": Vector2(45, 80),
			"level_db": Vector2(-2, 2),
			"quiet_after_search_s": 25.0,
			"incoming_lead_s": 0.3,
		}
	)
	_check_pools(scene)
	scene.free()
	t.check_eq(Balance.DEATH_CUT_S, 0.9, "tables DEATH_CUT_S 0.9 (sound.md 7.3)")
	t.check_eq(Balance.DEATH_SILENCE_S, 2.0, "tables DEATH_SILENCE_S 2.0 (sound.md 7.3)")
	t.check_eq(Balance.ESCAPE_FADE_S, 0.5, "tables ESCAPE_FADE_S 0.5 (sound.md 9.5)")
	t.check_eq(Balance.ESCAPE_DOOR_CREAK_S, 4.0, "tables ESCAPE_DOOR_CREAK_S 4.0 (sound.md 9.5)")
	t.check_eq(Balance.THUNDER_ROLL_S, 4.0, "tables THUNDER_ROLL_S 4.0 (sound.md 9.4)")


func _duck(row: Array) -> Dictionary:
	return {
		"id": row[0],
		"start": row[1],
		"stop": row[2],
		"bus": row[3],
		"depth_db": row[4],
		"attack_s": row[5],
		"hold_s": row[6],
		"release_s": row[7],
	}


func _fallback(group: String, volume_db: float, pitch: float) -> Dictionary:
	return {"group": group, "volume_db": volume_db, "pitch": pitch}


func _runtime_expected() -> Dictionary:
	return {
		"world_bus": "World",
		"ambience_bus": "Ambience",
		"tension_bus": "Tension",
		"rain_bus": "Rain",
		"unpaused_buses": ["UI"],
		"end_state_buses": ["Tension", "UI", "Ambience", "Rain"],
		"wall_bus": "",
		"floor_bus": "",
		"wall_cutoff_hz": 1100.0,
		"wall_gain_db": -6.0,
		"wall_filter_db": AudioEffectFilter.FILTER_12DB,
		"wall_resonance": 0.5,
		"floor_cutoff_hz": 420.0,
		"floor_gain_db": -2.0,
		"floor_filter_db": AudioEffectFilter.FILTER_24DB,
		"floor_resonance": 0.6,
		"open_path_gain_db": -2.5,
		"hidden_cutoff_hz": {"closet": 1400, "locker": 1100, "under_bed": 2200},
		"hidden_cutoff_default_hz": 1400.0,
		"peek_cutoff_hz": 5200.0,
		"muffle_fade_s": 0.35,
		"ambience_fade_s": 1.5,
		"ducks":
		[
			_duck(["D1", "cue:s2_started", "cue:s2_emerged", "Ambience", -50, 0.3, -1, 4.0]),
			_duck(["D2a", "sound:pistol_shot", "", "Ambience", -12, 0.05, 0.4, 2.5]),
			_duck(["D2b", "sound:pistol_shot", "", "Footsteps", -6, 0.05, 0.4, 2.5]),
			_duck(["D3a", "sound:bank_smash", "", "Ambience", -8, 0.05, 0.5, 1.5]),
			_duck(["D3b", "sound:board_break_free", "", "Ambience", -8, 0.05, 0.5, 1.5]),
			_duck(["D4", "tension:2", "", "Ambience", -6, 0.5, -1, 3.0]),
			_duck(["D5", "breath_hold", "", "Ambience", -6, 0.3, -1, 0.8]),
			_duck(["D6", "state:reading", "", "Ambience", -6, 0.3, -1, 0.5]),
		],
		"rain_states":
		[
			{"on": "reset", "cutoff_hz": 1800, "gain_db": 0, "time_s": 0},
			{"on": "cue:front_door_opened", "cutoff_hz": 7000, "gain_db": 6, "time_s": 1.0},
			{"on": "state:escaped", "cutoff_hz": 20500, "gain_db": 6, "time_s": 0.5},
		],
		"escape_layers": {"amb_rain": 0.0},
		"fallback_groups":
		{
			"pickup_ammo": _fallback("pickup_battery", 0, 1),
			"pickup_pistol": _fallback("pickup_battery", 0, 1),
			"casing_soft": _fallback("casing_hard", -6, 1),
			"stalker_attack": _fallback("stalker_shriek", 0, 1),
			"stalker_retreat": _fallback("stalker_shriek", 0, 1),
			"ui_note_close": _fallback("note_pickup", 0, 1),
			"wood_splinter": _fallback("door_shove", -3, 1),
			"board_drop": _fallback("drawer_shut", 0, 0.7),
			"door_locked_rattle": _fallback("door_latch", 8, 0.85),  # sound.md F4
			"ear_ring": _fallback("breath_pressure", -6, 1.5),  # sound.md F4
		},
		"near_boost_db":
		{
			"Footsteps": 0,
			"Objects": 0,
			"Gun": 0,
			"StalkerFeet": 6,
			"StalkerVoice": 6,
			"StalkerClose": 3,
			"Emitters": 3,
		},
		"near_ceiling_db": 6.0,
	}


func _director_expected() -> Dictionary:
	return {
		"sfx_death_drone": "death_drone",
		"death_drone_fade_in_s": 1.5,
		"death_drone_fade_out_s": 0.5,
		"sfx_escape_creak": "escape_door_creak",
		"sfx_sash_drop": "door_slam",
		"sash_drop_db": -6.0,
		"sash_drop_pitch": 1.3,
		"sfx_sash_rattle": "window_rattle",
		"sash_rattle_db": 0.0,
		"sash_delay_s": 0.3,
		"sash_point_id": "window_utility",
		"leave_fade_s": 0.3,
		"leave_buses": ["World", "Body"],
	}


func _settle_expected() -> Dictionary:
	return {
		"sfx_settle": "house_settle",
		"settle_interval_s": Vector2(18, 45),
		"settle_first_after_s": 20.0,
		"settle_height_m": 2.4,
		"settle_height_cellar_m": 2.0,
		"settle_level_db": Vector2(-3, 3),
		"settle_quiet_after_search_s": 25.0,
		"settle_stalker_clear_m": 6.0,
		"settle_quiet_after_stir_s": 8.0,
	}


func _tension_expected() -> Dictionary:
	return {
		"tension_groups": {1: "tension_low", 2: "tension_high"},
		"tension_levels":
		{
			"dormant": 0,
			"breakout": 0,
			"patrol": 0,
			"stagger": 0,
			"retreat": 0,
			"investigate": 1,
			"search": 1,
			"chase": 2,
			"attack": 2,
		},
		"layer_targets":
		{
			"investigate": [-16, OFF],
			"search": [-12, OFF],
			"inspect_own": [OFF, OFF],
			"inspect_other": [-12, OFF],
			"chase": [-14, -5],
			"attack": [-14, -3],
		},
		"fade_s":
		{
			"up_0_1": 2.0,
			"up_1_2": 0.25,
			"down_2_1": 2.5,
			"down_1_0": 5.0,
			"stagger": 0.4,
			"inspect_own_in": 0.6,
			"inspect_own_out": 1.5,
			"s6_pause": 0.5,
		},
		"layer1_trim_db": 4.0,
		"trim_near_m": 3.0,
		"trim_far_m": 12.0,
		"s6_pause_hold_s": 3.0,
		"sfx_sting": "sting_spotted",
		"sfx_swell": "tension_swell",
		"swell_cooldown_s": 20.0,
	}


func _heartbeat_expected() -> Dictionary:
	return {
		"sfx_heartbeat": "heartbeat",
		"bpm_near": 140.0,
		"bpm_far": 70.0,
		"near_distance_m": 1.0,
		"falloff_m": 9.0,
		"hidden_far_db": -8.0,
		"hidden_near_db": 0.0,
		"near_pitch": 1.08,
		"hold_breath_db": 5.0,
		"open_db": -10.0,
		"open_range_m": 8.0,
		"quiet_states": ["dormant", "stagger", "retreat"],
		"vibrate_range_m": 6.0,
		"vibrate_ms": 30,
	}


func _check_props(node: Node, label: String, expected: Dictionary) -> void:
	for key: String in expected.keys():
		t.check_eq(
			_norm(node.get(key)), _norm(expected[key]), "tables %s.%s = sound.md" % [label, key]
		)


## A canonical text form: numbers to 3 decimals, String / StringName alike, Dictionary keys sorted.
func _norm(value: Variant) -> String:
	match typeof(value):
		TYPE_INT, TYPE_FLOAT:
			return "%.3f" % float(value)
		TYPE_VECTOR2:
			return "(%s, %s)" % [_norm(value.x), _norm(value.y)]
		TYPE_DICTIONARY:
			var parts: PackedStringArray = PackedStringArray()
			for key: Variant in (value as Dictionary).keys():
				parts.append("%s: %s" % [_norm(key), _norm(value[key])])
			parts.sort()
			return "{%s}" % ", ".join(parts)
		TYPE_ARRAY:
			var items: PackedStringArray = PackedStringArray()
			for item: Variant in value as Array:
				items.append(_norm(item))
			return "[%s]" % ", ".join(items)
	return str(value)


func _check_pools(scene: Node) -> void:
	for row: Array in POOLS:
		var pool: Node = scene.get_node_or_null(NodePath(str(row[0])))
		t.check(pool != null, "tables pool %s exists" % row[0])
		if pool == null:
			continue
		t.check_eq(pool.process_mode, int(row[3]), "tables %s process_mode" % row[0])
		t.check_eq(
			pool.get_child_count(), int(row[1]), "tables %s holds %d players" % [row[0], row[1]]
		)
		for child: Node in pool.get_children():
			t.check_eq(child.get_class(), str(row[2]), "tables %s/%s class" % [row[0], child.name])
			if child is AudioStreamPlayer3D:
				_check_3d_player(child as AudioStreamPlayer3D, "%s/%s" % [row[0], child.name])
	var parts: PackedStringArray = PackedStringArray()
	for child: Node in scene.get_node("Director").get_children():
		parts.append(str(child.name))
	t.check_eq(",".join(parts), ",".join(DIRECTOR_PARTS), "tables Director children (tech.md 4.3)")
	t.check_eq(
		scene.get_node("Director").process_mode, Node.PROCESS_MODE_ALWAYS, "tables Director ALWAYS"
	)


## tech.md 4.3 / sound.md 1: the fixed settings of every pooled 3D player.
func _check_3d_player(node: AudioStreamPlayer3D, label: String) -> void:
	var ok: bool = (
		node.area_mask == 32
		and node.attenuation_model == AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		and node.max_polyphony == 1
		and node.doppler_tracking == AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		and is_equal_approx(node.attenuation_filter_cutoff_hz, 5000.0)
		and is_equal_approx(node.attenuation_filter_db, -24.0)
		and is_equal_approx(node.panning_strength, 1.0)
	)
	t.check(
		ok, "tables %s: area_mask 32, inverse distance, polyphony 1, no doppler, 5000 / -24" % label
	)


# ---- (b) rules the numbered items do not reach -------------------------------------------------


## tech.md 4.5 / sound.md 1: every twin has the export's cut-off, slope, resonance and gain, sends to its
## bus, and the 17 layout buses keep indices 0-16.
func check_twins() -> void:
	var layout_last: int = AudioServer.get_bus_index(&"UI")
	t.check_eq(layout_last, 16, "6 the layout buses keep their indices (UI is bus 16)")
	var buses: Dictionary = {}
	for group: StringName in Sfx.call(&"get_groups"):
		for clip: SfxClip in Sfx.get_clips(group):
			if clip.spatial_3d and clip.file.begins_with(SFX_ROOT):
				buses[String(clip.bus)] = true
	t.check_eq(buses.size(), 7, "6 seven manifest buses carry 3D clips (sound.md 1)")
	for bus: String in buses.keys():
		for twin: Array in [
			[".wall", runtime.wall_cutoff_hz, runtime.wall_filter_db, runtime.wall_resonance, -6.0],
			[
				".floor",
				runtime.floor_cutoff_hz,
				runtime.floor_filter_db,
				runtime.floor_resonance,
				-2.0
			],
		]:
			var index: int = AudioServer.get_bus_index(bus + str(twin[0]))
			t.check(index > layout_last, "6 twin %s%s exists after the layout" % [bus, twin[0]])
			if index < 0:
				continue
			var filter: AudioEffectLowPassFilter = (
				AudioServer.get_bus_effect(index, 0) as AudioEffectLowPassFilter
			)
			t.check(
				(
					filter != null
					and is_equal_approx(filter.cutoff_hz, float(twin[1]))
					and filter.db == int(twin[2])
					and is_equal_approx(filter.resonance, float(twin[3]))
					and is_equal_approx(AudioServer.get_bus_volume_db(index), float(twin[4]))
				),
				"6 twin %s%s: low-pass, slope, resonance, gain" % [bus, twin[0]]
			)


## tech.md 4.5, sound.md 2.3 and B2.14: the listener's level is the player's feet, not the eye.
func check_listener_at_feet() -> void:
	player.global_position = Vector3(0.0, -2.6, 0.0)  # cellar floor: eye at -1.0 is above the split
	var handle: int = Sfx.play(&"t_steps", Vector3(1.0, 0.5, 1.0))  # in the kitchen, above
	t.check_eq(
		_bus_of(handle),
		"Footsteps.floor",
		"B2.14 standing in the cellar hears the kitchen on .floor"
	)
	Sfx.stop(handle, 0.0)
	player.global_position = Vector3.ZERO
	await t.wait_s(0.35)


## tech.md 4.3: a 3D loop follows its target (the stalker's breath loops, play_loop_on); loops are never
## stolen - a loop that finds Loops3D full is refused and the playing ones go on.
func check_loop_pool() -> void:
	var clip: SfxClip = SfxClip.new()
	clip.id = &"t_loop3d_01"
	clip.group = &"t_loop3d"
	clip.loop = true
	clip.spatial_3d = true
	clip.bus = &"Emitters"
	clip.max_distance = 16.0
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.mix_rate = 8000
	var data: PackedByteArray = PackedByteArray()
	data.resize(8000)
	wav.data = data
	clip.stream = wav
	Sfx.register_clip(clip)
	var target: Node3D = Node3D.new()
	t.add_child(target)
	target.global_position = Vector3(1.0, 1.0, 1.0)
	var handles: Array[int] = [Sfx.play_loop_on(&"t_loop3d", target)]
	await t.wait_frames(1)
	target.global_position = Vector3(-1.0, 1.0, -2.0)
	await t.wait_frames(2)
	var voice: SfxVoice = runtime.get_voice(handles[0])
	t.check(
		voice != null and voice.pool == runtime.get_pool(&"Loops3D"), "4.3 a 3D loop is in Loops3D"
	)
	if voice != null:
		var at: Vector3 = (voice.player as Node3D).global_position
		t.check(at.is_equal_approx(target.global_position), "4.3 play_loop_on follows its target")
	var size: int = runtime.get_pool(&"Loops3D").get_child_count()
	for i: int in size - 1:
		handles.append(Sfx.play_loop(&"t_loop3d", Vector3(float(i), 1.0, 0.0)))
	t.check(handles.all(func(h: int) -> bool: return h > 0), "4.3 Loops3D takes %d loops" % size)
	t.check_eq(
		Sfx.play_loop(&"t_loop3d", Vector3.ZERO), -1, "4.3 a loop finding Loops3D full is refused"
	)
	t.check(handles.all(Sfx.is_playing), "4.3 no loop was stolen")
	for handle: int in handles:
		Sfx.stop(handle, 0.0)
	target.queue_free()


## sound.md 7.1 / B2.10: a one-shot stopped with a short fade fades, then is released.
func check_one_shot_fade() -> void:
	var handle: int = Sfx.play(&"t_long2d")
	await t.wait_frames(1)
	Sfx.stop(handle, 0.08)
	await t.wait_frames(2)
	t.check(Sfx.is_playing(handle), "B2.10 a one-shot stopped with 0.08 s is still fading")
	await t.wait_s(0.1)
	t.check(not Sfx.is_playing(handle), "B2.10 ... and released after 0.08 s")


## sound.md 9.5: leaving a run fades World and Body voices over 0.3 s, keeps the room beds and UI,
## releases every duck at once; then the sash drops 0.3 s after run_started (tech.md 4.8).
func check_leave_and_sash() -> void:
	var window: Node3D = Node3D.new()
	window.name = "window_utility"
	t.add_child(window)
	window.global_position = Vector3(-1.0, 1.2, 2.0)
	Level.register_point(window)
	var beds: Array[int] = _layer_handles()
	var world: int = Sfx.play(&"t_long3d", Vector3(1.0, 1.0, 1.0))
	var body: int = Sfx.play(&"t_long2d")
	Sfx.play(&"pistol_shot", Vector3(0.0, 1.0, 0.0))
	await t.wait_s(0.2)
	t.check(director.mixer.get_duck_db(runtime.ambience_bus) < -1.0, "9.5 fixture: a duck is down")
	Game.start_run()
	await t.wait_frames(2)
	t.check_near(
		director.mixer.get_duck_db(runtime.ambience_bus), 0.0, 0.01, "9.5 ducks released at once"
	)
	t.check(Sfx.is_playing(world) and Sfx.is_playing(body), "9.5 World / Body voices fade, not cut")
	await t.wait_s(0.35)
	t.check(not Sfx.is_playing(world), "9.5 a World voice is gone after 0.3 s")
	t.check(not Sfx.is_playing(body), "9.5 a Body voice is gone after 0.3 s")
	t.check(not beds.is_empty() and beds.all(Sfx.is_playing), "9.5 the room beds keep playing")
	_log.clear()
	Game.begin_play()
	var started: int = _frame()
	await t.wait_s(0.3 + 2.0 / 60.0)
	# group, clip dB + the export's offset (manifest door_slam -3, window_rattle -10), pitch
	for row: Array in [[&"door_slam", -3.0 - 6.0, 1.3], [&"window_rattle", -10.0, 1.0]]:
		var plays: Array[Dictionary] = _sounds(row[0])
		t.check_eq(plays.size(), 1, "4.8 the sash: one %s at run start" % row[0])
		if plays.is_empty():
			continue
		var delay: float = float(int(plays[0]["frame"]) - started) / 60.0
		t.check_near(delay, 0.3, 1.5 / 60.0, "4.8 %s 0.3 s after run_started" % row[0])
		var at: Vector3 = plays[0]["position"]
		t.check(at.is_equal_approx(window.global_position), "4.8 %s at window_utility" % row[0])
		var handles: Array[int] = runtime.get_voice_handles(row[0])
		t.check(not handles.is_empty(), "4.8 %s voice" % row[0])
		if not handles.is_empty():
			var voice: SfxVoice = runtime.get_voice(handles[0])
			t.check_near(voice.base_db, float(row[1]), 0.01, "4.8 %s level" % row[0])
			var pitch: float = float(voice.player.get(&"pitch_scale"))
			t.check(
				absf(pitch / float(row[2]) - 1.0) <= 0.051, "4.8 %s pitch %s" % [row[0], row[2]]
			)
	window.queue_free()


## tech.md 4.3: on Level.level_cleared the Shots3D / Shots2D / Loops3D voices fade over 0.3 s; Loops2D stays.
func check_level_cleared() -> void:
	var beds: Array[int] = _layer_handles()
	var world: int = Sfx.play(&"t_long3d", Vector3(1.0, 1.0, 1.0))
	var body: int = Sfx.play(&"t_long2d")
	Level.level_cleared.emit()
	await t.wait_frames(3)
	t.check(
		Sfx.is_playing(world) and Sfx.is_playing(body), "4.3 level_cleared: voices fade, not cut"
	)
	await t.wait_s(0.35)
	t.check(
		not Sfx.is_playing(world) and not Sfx.is_playing(body),
		"4.3 level_cleared: gone after 0.3 s"
	)
	t.check(
		not beds.is_empty() and beds.all(Sfx.is_playing), "4.3 level_cleared: Loops2D voices stay"
	)


## sound.md 10: the layer-1 distance trim, the S6 stair pause, the swell and a cut layer group.
func check_tension_rules() -> void:
	var tension: TensionLayer = director.tension
	stalker.global_position = Vector3(3.0, 0.0, 0.0)
	stalker.set_state(Ids.STALKER_SEARCH)
	await t.wait_s(2.2)
	t.check_near(_volume(tension.get_layer_handle(1)), -12.0 + 4.0, 0.1, "10 layer 1 +4 dB at 3 m")
	stalker.global_position = Vector3(7.5, 0.0, 0.0)
	await t.wait_frames(2)
	t.check_near(
		_volume(tension.get_layer_handle(1)), -12.0 + 2.0, 0.1, "10 layer 1 +2 dB at 7.5 m"
	)
	stalker.global_position = Vector3(20.0, 0.0, 0.0)
	await t.wait_frames(2)
	t.check_near(
		_volume(tension.get_layer_handle(1)), -12.0, 0.1, "10 layer 1 +0 dB at 12 m or more"
	)
	Game.cue(Ids.CUE_S6_STAIR_PAUSE)
	await t.wait_s(0.6)
	t.check_eq(tension.get_layer_handle(1), -1, "10 s6_stair_pause: layer 1 out in 0.5 s")
	await t.wait_s(2.2)
	t.check_eq(tension.get_layer_target(1), OFF, "10 s6_stair_pause: off for 3.0 s")
	await t.wait_s(0.4)
	t.check_near(
		tension.get_layer_target(1), -12.0, 0.01, "10 s6_stair_pause: back to the state's target"
	)
	_log.clear()
	tension.reset(0.0)
	Game.cue(Ids.CUE_S6_STARTED)
	Game.cue(Ids.CUE_S6_STARTED)
	t.check_eq(_sounds(tension.sfx_swell).size(), 1, "10 swell on s6_started, then its cooldown")
	tension.reset(0.0)
	player.enter_hiding(spots["closet"])
	stalker.set_state(Ids.STALKER_PATROL)
	stalker.global_position = Vector3(40.0, 0.0, 0.0)
	stalker.set_state(Ids.STALKER_SEARCH)
	t.check_eq(_sounds(tension.sfx_swell).size(), 1, "10 no swell: search in another room")
	stalker.set_state(Ids.STALKER_PATROL)
	stalker.global_position = Vector3(1.0, 0.0, 1.0)
	stalker.set_state(Ids.STALKER_SEARCH)
	t.check_eq(
		_sounds(tension.sfx_swell).size(), 2, "10 swell: search in the room the player hides in"
	)
	player.exit_hiding()
	var groups: Dictionary = tension.tension_groups
	tension.tension_groups = {1: groups[1], 2: &"t_silent"}
	stalker.set_state(Ids.STALKER_CHASE)
	await t.wait_s(0.5)
	t.check(_sounds(&"t_silent").size() <= 1, "10 a cut layer group is tried once, not every frame")
	tension.tension_groups = groups
	stalker.set_state(Ids.STALKER_PATROL)
	stalker.global_position = Vector3(40.0, 0.0, 0.0)
	await t.wait_s(5.2)


## sound.md 7.2: level and pitch of each beat (tech.md 4.9's formula).
func check_heartbeat_levels() -> void:
	var heart: Heartbeat = director.heartbeat
	player.enter_hiding(spots["closet"])
	stalker.set_state(Ids.STALKER_SEARCH)
	for row: Array in [[12.0, 70.0, -8.0, 1.0], [1.0, 140.0, 0.0, 1.08], [5.5, 105.0, -4.0, 1.04]]:
		stalker.global_position = player.global_position + Vector3(float(row[0]), 0.0, 0.0)
		var beat: Dictionary = heart.get_beat()
		var label: String = "7.2 hiding, %s m" % row[0]
		t.check_near(float(beat.get("bpm", 0.0)), float(row[1]), 0.01, label + ": bpm")
		t.check_near(float(beat.get("volume_db", 99.0)), float(row[2]), 0.01, label + ": level")
		t.check_near(float(beat.get("pitch", 0.0)), float(row[3]), 0.001, label + ": pitch")
	player.set_flag(Ids.PFLAG_HOLDING_BREATH, true)
	t.check_near(
		float(heart.get_beat().get("volume_db", 99.0)), -4.0 + 5.0, 0.01, "7.2 holding breath +5 dB"
	)
	player.set_flag(Ids.PFLAG_HOLDING_BREATH, false)
	player.exit_hiding()
	stalker.global_position = Vector3(5.0, 0.0, 0.0)
	var open: Dictionary = heart.get_beat()
	t.check_near(float(open.get("volume_db", 99.0)), -10.0, 0.01, "7.2 open, 5 m: -10 dB")
	t.check_near(float(open.get("pitch", 0.0)), 1.0, 0.001, "7.2 open: pitch 1.00")
	stalker.global_position = Vector3(9.0, 0.0, 0.0)
	t.check(heart.get_beat().is_empty(), "7.2 open, beyond 8 m: off")
	for state: StringName in [Ids.STALKER_DORMANT, Ids.STALKER_STAGGER, Ids.STALKER_RETREAT]:
		stalker.set_state(state)
		stalker.global_position = Vector3(3.0, 0.0, 0.0)
		t.check(heart.get_beat().is_empty(), "7.2 open, %s at 3 m: off" % state)
	stalker.set_state(Ids.STALKER_PATROL)
	stalker.global_position = Vector3(40.0, 0.0, 0.0)


## sound.md 9.3 (B2.12): no settling for 8 s after an S1 stir, none at tension 1. sound.md 9.4: a cut
## thunder does nothing at all. Uses the main test's t_settle and t_silent groups.
func check_settle_quiet_and_cut_thunder() -> void:
	var ambience: AmbienceLayers = director.ambience
	ambience.sfx_settle = &"t_settle"
	ambience.settle_first_after_s = 0.0
	ambience.settle_interval_s = Vector2(0.5, 0.5)
	ambience.reset_run()
	Game.cue(Ids.CUE_S1_STIR)
	_log.clear()
	await t.wait_s(7.6)
	t.check(_sounds(&"t_settle").is_empty(), "9.3 no settling within 8 s of an S1 stir")
	await t.wait_s(1.0)
	t.check(not _sounds(&"t_settle").is_empty(), "9.3 settling again after 8 s")
	stalker.global_position = Vector3(30.0, 0.0, 30.0)
	stalker.set_state(Ids.STALKER_INVESTIGATE)
	await t.wait_frames(2)
	_log.clear()
	await t.wait_s(1.2)
	t.check(_sounds(&"t_settle").is_empty(), "9.3 no settling at tension level 1")
	stalker.set_state(Ids.STALKER_PATROL)
	stalker.global_position = Vector3(40.0, 0.0, 0.0)
	ambience.settle_first_after_s = 1.0e6
	ambience.settle_interval_s = Vector2(1.0e6, 1.0e6)
	ambience.reset_run()
	var thunder: Thunder = director.thunder
	thunder.sfx_thunder = &"t_silent"
	thunder.interval_s = Vector2(0.5, 0.5)
	thunder.reset()
	_cue_log.clear()
	await t.wait_s(1.6)
	t.check(_cue_log.is_empty(), "9.4 a cut thunder: no cue, no mask")
	t.check_near(NoiseBus.mask, 1.0, 0.001, "9.4 a cut thunder: the mask stays 1.0")
	thunder.interval_s = Vector2(1.0e6, 1.0e6)
	thunder.reset()
	await t.wait_s(5.0)  # the tension layer's down_1_0 fade


## sound.md 9.5: on the escape the escape_layers glide to their dB and the other room layers fade out;
## the next run brings the beds back (tech.md 4.8, also after the death cut stopped them).
func check_escape_layers() -> void:
	var saved: Dictionary = runtime.escape_layers
	runtime.escape_layers = {&"t_amb_rain": 0.0}
	await t.wait_s(runtime.ambience_fade_s + 0.1)
	var layers: Dictionary = director.ambience.get_active_layers()
	t.check(layers.has(&"t_amb_rain") and layers.has(&"t_amb_house"), "9.5 fixture: kitchen beds")
	Game.escape()
	await t.wait_s(Balance.ESCAPE_FADE_S + 0.1)
	layers = director.ambience.get_active_layers()
	t.check_eq(layers.keys(), [&"t_amb_rain"], "9.5 escaped: only the escape layer is left")
	if layers.has(&"t_amb_rain"):
		t.check_near(
			_volume(int(layers[&"t_amb_rain"])), 0.0, 0.05, "9.5 escaped: the rain layer at 0 dB"
		)
	runtime.escape_layers = saved
	t.begin_test_run()
	await check_beds_back("9.5 after the escape")


func check_beds_back(label: String) -> void:
	await t.wait_s(runtime.ambience_fade_s + 0.1)
	var layers: Dictionary = director.ambience.get_active_layers()
	t.check(
		layers.has(&"t_amb_rain") and layers.has(&"t_amb_house"), label + ": the beds play again"
	)
	if layers.has(&"t_amb_house"):
		t.check_near(
			_volume(int(layers[&"t_amb_house"])), -20.0, 0.05, label + ": at the room's dB"
		)


## The level is freed and re-created as Main does on RETRY and on the way to the title (remove the old
## level, level_cleared, add the new one in the same frame), three times in a row, while playing: the
## voices the freed level left fading (its emitters' loops, its beds, a loop whose followed node is gone)
## must not block the new level's loops. Emitters: 6 loop emitters and a followed loop (Loops3D, 10);
## beds: 6 level loops next to the director's room layers (Loops2D, 12).
func check_level_recreate() -> void:
	var clip: SfxClip = SfxClip.new()
	clip.id = &"t_emit_loop_01"
	clip.group = &"t_emit_loop"
	clip.loop = true
	clip.spatial_3d = true
	clip.bus = &"Emitters"
	clip.max_distance = 16.0
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.mix_rate = 8000
	var data: PackedByteArray = PackedByteArray()
	data.resize(8000)
	wav.data = data
	clip.stream = wav
	Sfx.register_clip(clip)
	t.check_eq(Game.state, Ids.STATE_PLAYING, "recreate fixture: playing")
	var room_beds: Array[int] = _layer_handles()
	var level: Node3D = null
	for cycle: int in [1, 2, 3]:
		if level != null:
			t.remove_child(level)
			level.queue_free()
		Level.level_cleared.emit()
		level = _recreate_level()
		t.add_child(level)
		await t.wait_frames(2)
		var label: String = "level re-created (%d of 3): " % cycle
		var loops: Array[int] = []
		for i: int in 6:
			loops.append(int(level.get_node("Emitter%d" % i).get(&"_handle")))
		loops.append((level.get_node(^"Breather") as Breather).handle)
		loops.append_array((level.get_node(^"Beds") as LevelBeds).handles)
		t.check(loops.all(_sounding), label + "every emitter, followed and bed loop sounds")
		t.check(not room_beds.is_empty() and room_beds.all(_sounding), label + "room layers stay")
	t.remove_child(level)
	level.queue_free()
	Level.level_cleared.emit()
	await t.wait_s(1.6)


# ---- (c) the audit and the real manifest -------------------------------------------------------


func check_audit(hook_fixture: Node) -> void:
	var audit: AuditSfx = AuditSfx.new()
	audit.run_on_ready = false
	t.add_child(audit)
	audit.audit_manifest(AuditSfx.MANIFEST_PATH)
	t.check(
		audit.errors.is_empty(), "17 the manifest passes the audit: %s" % ", ".join(audit.errors)
	)
	audit.clear()
	audit.audit_scene_file("res://scenes/audio/audio_runtime.tscn")
	t.check(
		not _has_error(audit, "unknown group"),
		"17 audio_runtime.tscn hooks: %s" % ", ".join(audit.errors)
	)
	for group: String in [
		"tension_low", "pickup_battery", "amb_rain", "death_drone", "thunder_roll"
	]:
		t.check(audit.referenced.has(group), "17 walks the director's hooks and tables: %s" % group)
	t.check(audit.referenced.has("pistol_shot"), "17 walks the ducks triggers")
	audit.clear()
	audit.audit_node_tree(hook_fixture, "fixture")
	audit.audit_references()
	hook_fixture.free()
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
		t.check(_has_error(audit, needle), "17 the audit reports %s" % needle)
	t.check_eq(audit.exit_code(false), 0, "17 with errors, non-strict mode exits 0")
	t.check_eq(audit.exit_code(true), 1, "17 with errors, --strict exits 1")
	audit.queue_free()


func check_real_manifest() -> void:
	await Sfx.preload_all()
	var missing: PackedStringArray = PackedStringArray()
	var loaded: int = 0
	for group: StringName in Sfx.call(&"get_groups"):
		for clip: SfxClip in Sfx.get_clips(group):
			if not clip.file.begins_with(SFX_ROOT):
				continue
			if clip.missing:
				t.check(
					not ResourceLoader.exists(clip.file),
					"manifest: %s marked missing but exists" % clip.id
				)
				missing.append(String(clip.id))
				continue
			var stream: AudioStream = runtime.prepare_stream(clip)
			t.check(stream != null, "manifest: %s loads and is prepared by the backend" % clip.id)
			if stream != null:
				loaded += 1
				t.check_eq(
					_loops(stream), clip.loop, "manifest: %s loops iff it is a loop clip" % clip.id
				)
	missing.sort()
	print(
		(
			"Real manifest: %d clips load, %d missing: %s"
			% [loaded, missing.size(), ", ".join(missing)]
		)
	)
	t.check(loaded > 0, "manifest: clips load")


# ---- helpers ----------------------------------------------------------------------------------


func _frame() -> int:
	return int(Engine.get_physics_frames())


func _on_sound_played(
	group: StringName, _clip: SfxClip, position: Vector3, _loudness: float
) -> void:
	_log.append({"group": group, "frame": _frame(), "position": position})


func _on_cue_fired(cue_id: StringName) -> void:
	_cue_log.append({"cue": cue_id, "frame": _frame()})


func _sounds(group: StringName) -> Array[Dictionary]:
	return _log.filter(func(entry: Dictionary) -> bool: return entry["group"] == group)


func _bus_of(handle: int) -> String:
	var voice: SfxVoice = runtime.get_voice(handle)
	return str(voice.player.get(&"bus")) if voice != null else "<none>"


func _volume(handle: int) -> float:
	var voice: SfxVoice = runtime.get_voice(handle)
	return float(voice.player.get(&"volume_db")) if voice != null else -999.0


func _recreate_level() -> Node3D:
	var level: Node3D = Node3D.new()
	for i: int in 6:
		var emitter: SfxEmitter3D = SfxEmitter3D.new()
		emitter.name = "Emitter%d" % i
		emitter.sfx_group = &"t_emit_loop"
		emitter.position = Vector3(float(i) - 2.5, 1.0, 1.0)
		level.add_child(emitter)
	var breather: Breather = Breather.new()
	breather.name = "Breather"
	breather.position = Vector3(1.0, 1.5, -1.0)
	level.add_child(breather)
	var beds: LevelBeds = LevelBeds.new()
	beds.name = "Beds"
	beds.count = 6
	level.add_child(beds)
	return level


## A live voice: playing and not fading out.
func _sounding(handle: int) -> bool:
	var voice: SfxVoice = runtime.get_voice(handle)
	return Sfx.is_playing(handle) and voice != null and not voice.stopping


func _layer_handles() -> Array[int]:
	var result: Array[int] = []
	for handle: Variant in director.ambience.get_active_layers().values():
		result.append(int(handle))
	return result


func _has_error(audit: AuditSfx, needle: String) -> bool:
	for line: String in audit.errors:
		if line.contains(needle):
			return true
	return false


func _loops(stream: AudioStream) -> bool:
	if stream is AudioStreamWAV:
		return (stream as AudioStreamWAV).loop_mode != AudioStreamWAV.LOOP_DISABLED
	return bool(stream.get(&"loop")) if &"loop" in stream else false
