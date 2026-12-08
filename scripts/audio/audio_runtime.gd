class_name AudioRuntime
extends SfxBackend
## The audio backend (tech.md 4.1-4.5): pooled players, voices, loops, occlusion routing and the
## end-state gate. Loaded by the Sfx autoload from scenes/audio/audio_runtime.tscn. Every value here
## is sound.md's (section 1, 2.3, 9.5, 12.2, 13); tune them in the Inspector of the scene root.
## The Director child (audio_director.gd) owns the mixer, room layers, tension, heartbeat and thunder.

enum Gate { OPEN, CLOSED, END_STATE }

## Occlusion is re-checked this often for voices still playing (tech.md 4.5).
const RECLASSIFY_INTERVAL_S: float = 0.25
## On Level.level_cleared the world pools fade out over this (sound.md 9.5).
const LEVEL_CLEARED_FADE_S: float = 0.3
## Every pooled 3D player listens to the RoomVolume reverb areas on this layer (tech.md 1).
const ROOMS_AREA_MASK: int = 32
## Listener height above the player's feet (tech.md 4.5).
const LISTENER_LIFT_M: float = 0.3
const TAG_LAYER: StringName = &"layer"
## Real time the audio thread needs to drop the playbacks of stopped players: a few mix steps of the
## driver (about 23 ms each). The engine shuts audio down without draining them, so a playback still
## queued when the app quits is reported as "resources still in use at exit".
const RELEASE_WAIT_MS: int = 150

@export_group("Buses")
@export var world_bus: StringName = &"World"
@export var ambience_bus: StringName = &"Ambience"
@export var tension_bus: StringName = &"Tension"
@export var rain_bus: StringName = &"Rain"
## Buses whose one-shots keep playing while the tree is paused.
@export var unpaused_buses: Array[StringName] = [&"UI"]
## The only buses a clip may start on after death's cut and after the escape (tech.md 4.6).
@export var end_state_buses: Array[StringName] = [&"Tension", &"UI", &"Ambience", &"Rain"]

@export_group("Occlusion")
## Empty = twin mode: `<B>.wall` / `<B>.floor` are created for every 3D bus (sound.md 1 requires it).
@export var wall_bus: StringName = &""
@export var floor_bus: StringName = &""
@export var wall_cutoff_hz: float = 1100.0
@export var wall_gain_db: float = -6.0
@export var wall_filter_db: AudioEffectFilter.FilterDB = AudioEffectFilter.FILTER_12DB
@export var wall_resonance: float = 0.5
@export var floor_cutoff_hz: float = 420.0
@export var floor_gain_db: float = -2.0
@export var floor_filter_db: AudioEffectFilter.FilterDB = AudioEffectFilter.FILTER_24DB
@export var floor_resonance: float = 0.6
@export var open_path_gain_db: float = -2.5

@export_group("Hiding muffle")
@export
var hidden_cutoff_hz: Dictionary = {&"closet": 1400.0, &"locker": 1100.0, &"under_bed": 2200.0}
@export var hidden_cutoff_default_hz: float = 1400.0
@export var peek_cutoff_hz: float = 5200.0
@export var muffle_fade_s: float = 0.35

@export_group("Mix")
## Room-layer crossfade (sound.md 9.1).
@export var ambience_fade_s: float = 1.5
## Bus ducks as data, rows D1-D6 of sound.md 12.2 (format: tech.md 4.6).
@export var ducks: Array[Dictionary] = [
	{
		"id": "D1",
		"start": "cue:s2_started",
		"stop": "cue:s2_emerged",
		"bus": &"Ambience",
		"depth_db": -50.0,
		"attack_s": 0.3,
		"hold_s": -1.0,
		"release_s": 4.0,
	},
	{
		"id": "D2a",
		"start": "sound:pistol_shot",
		"stop": "",
		"bus": &"Ambience",
		"depth_db": -12.0,
		"attack_s": 0.05,
		"hold_s": 0.4,
		"release_s": 2.5,
	},
	{
		"id": "D2b",
		"start": "sound:pistol_shot",
		"stop": "",
		"bus": &"Footsteps",
		"depth_db": -6.0,
		"attack_s": 0.05,
		"hold_s": 0.4,
		"release_s": 2.5,
	},
	{
		"id": "D3a",
		"start": "sound:bank_smash",
		"stop": "",
		"bus": &"Ambience",
		"depth_db": -8.0,
		"attack_s": 0.05,
		"hold_s": 0.5,
		"release_s": 1.5,
	},
	{
		"id": "D3b",
		"start": "sound:board_break_free",
		"stop": "",
		"bus": &"Ambience",
		"depth_db": -8.0,
		"attack_s": 0.05,
		"hold_s": 0.5,
		"release_s": 1.5,
	},
	{
		"id": "D4",
		"start": "tension:2",
		"stop": "",
		"bus": &"Ambience",
		"depth_db": -6.0,
		"attack_s": 0.5,
		"hold_s": -1.0,
		"release_s": 3.0,
	},
	{
		"id": "D5",
		"start": "breath_hold",
		"stop": "",
		"bus": &"Ambience",
		"depth_db": -6.0,
		"attack_s": 0.3,
		"hold_s": -1.0,
		"release_s": 0.8,
	},
	{
		"id": "D6",
		"start": "state:reading",
		"stop": "",
		"bus": &"Ambience",
		"depth_db": -6.0,
		"attack_s": 0.3,
		"hold_s": -1.0,
		"release_s": 0.5,
	},
]
## Rain bus filter / gain moves (sound.md 9.5; format: tech.md 4.6). "reset" applies on
## run_requested and title_requested.
@export var rain_states: Array[Dictionary] = [
	{"on": "reset", "cutoff_hz": 1800.0, "gain_db": 0.0, "time_s": 0.0},
	{"on": "cue:front_door_opened", "cutoff_hz": 7000.0, "gain_db": 6.0, "time_s": 1.0},
	{"on": "state:escaped", "cutoff_hz": 20500.0, "gain_db": 6.0, "time_s": 0.5},
]
## Room layers that stay on the escape screen, glided to their dB (group -> dB; sound.md 9.5).
@export var escape_layers: Dictionary = {&"amb_rain": 0.0}
## A group whose files are all missing -> what plays instead, one level deep (sound.md 13 and F4).
@export var fallback_groups: Dictionary = {
	&"pickup_ammo": {"group": &"pickup_battery", "volume_db": 0.0, "pitch": 1.0},
	&"pickup_pistol": {"group": &"pickup_battery", "volume_db": 0.0, "pitch": 1.0},
	&"casing_soft": {"group": &"casing_hard", "volume_db": -6.0, "pitch": 1.0},
	&"stalker_attack": {"group": &"stalker_shriek", "volume_db": 0.0, "pitch": 1.0},
	&"stalker_retreat": {"group": &"stalker_shriek", "volume_db": 0.0, "pitch": 1.0},
	&"ui_note_close": {"group": &"note_pickup", "volume_db": 0.0, "pitch": 1.0},
	&"wood_splinter": {"group": &"door_shove", "volume_db": -3.0, "pitch": 1.0},
	&"board_drop": {"group": &"drawer_shut", "volume_db": 0.0, "pitch": 0.7},
	&"door_locked_rattle": {"group": &"door_latch", "volume_db": 8.0, "pitch": 0.85},
	&"ear_ring": {"group": &"breath_pressure", "volume_db": -6.0, "pitch": 1.5},
}
## Near-field boost per bus for each 3D voice's max_db; twins use their bus's value (sound.md 1).
@export var near_boost_db: Dictionary = {
	&"Footsteps": 0.0,
	&"Objects": 0.0,
	&"Gun": 0.0,
	&"StalkerFeet": 6.0,
	&"StalkerVoice": 6.0,
	&"StalkerClose": 3.0,
	&"Emitters": 3.0,
}
@export var near_ceiling_db: float = 6.0

var _voices: Dictionary = {}  # handle -> SfxVoice
var _busy: Dictionary = {}  # player instance id -> SfxVoice
var _next_handle: int = 1
var _next_order: int = 0
var _gate: Gate = Gate.OPEN
var _reclassify_left_s: float = RECLASSIFY_INTERVAL_S
var _warned: Dictionary = {}
var _last_release_ms: int = -RELEASE_WAIT_MS  # Time.get_ticks_msec() of the last player stopped

@onready var _shots_3d: Node = $Shots3D
@onready var _shots_2d: Node = $Shots2D
@onready var _loops_3d: Node = $Loops3D
@onready var _loops_2d: Node = $Loops2D
@onready var _unpaused: Node = $Unpaused
@onready var _director: AudioDirector = $Director


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for pool: Node in [_shots_3d, _loops_3d]:
		for child: Node in pool.get_children():
			_configure_3d(child as AudioStreamPlayer3D)
	_create_manifest_twins()
	Level.door_state_changed.connect(_on_door_state_changed)
	Level.player_room_changed.connect(_on_player_room_changed)
	Level.level_cleared.connect(_on_level_cleared)
	_director.setup(self)


## The tree is being torn down (the app quits; the Sfx autoload frees its backend): stop every pooled
## player while it still exists and give the audio thread the real time it needs to release the
## playbacks, so no stream outlives its player.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		release_all_players()


func _process(delta: float) -> void:
	for handle: int in _voices.keys():
		var voice: SfxVoice = _voices[handle]
		if not voice.tick(delta):
			_forget(voice)
	_reclassify_left_s -= delta
	if _reclassify_left_s <= 0.0:
		_reclassify_left_s = RECLASSIFY_INTERVAL_S
		reclassify_all()


func start_voice(
	clip: SfxClip,
	position: Vector3,
	target: Node3D,
	volume_db: float,
	pitch: float,
	fade_in_s: float
) -> int:
	if clip == null or clip.missing:
		return -1
	var bus: StringName = _resolve_bus(clip.bus)
	if not is_bus_allowed(bus):
		return -1
	var stream: AudioStream = prepare_stream(clip)
	if stream == null:
		return -1
	var has_target: bool = target != null and is_instance_valid(target) and target.is_inside_tree()
	var positional: bool = clip.spatial_3d and (position.is_finite() or has_target)
	var pool: Node = _pool_for(clip.loop, positional, bus)
	var player: Node = _take_player(pool, clip.loop)
	if player == null:
		push_warning("AudioRuntime: pool %s is full; loop '%s' refused" % [pool.name, clip.group])
		return -1
	var voice: SfxVoice = SfxVoice.new(_next_handle, player, pool, clip)
	_next_handle += 1
	voice.order = _next_order
	_next_order += 1
	voice.bus = bus
	voice.positional = positional
	voice.near_boost_db = _near_boost(bus)
	voice.near_ceiling_db = near_ceiling_db
	player.set(&"stream", stream)
	player.set(&"bus", bus)
	player.set(&"pitch_scale", maxf(pitch, 0.01))
	if positional:
		_place_3d(
			player as AudioStreamPlayer3D,
			clip,
			position if position.is_finite() else target.global_position
		)
		_classify(voice)
	_voices[voice.handle] = voice
	_busy[player.get_instance_id()] = voice
	voice.begin(volume_db, fade_in_s, target if has_target else null)
	return voice.handle


func stop_voice(handle: int, fade_out_s: float) -> void:
	var voice: SfxVoice = _voices.get(handle) as SfxVoice
	if voice == null:
		return
	voice.stop(fade_out_s)
	if voice.is_finished():
		_forget(voice)


func set_voice_volume(handle: int, volume_db: float, fade_s: float) -> void:
	var voice: SfxVoice = _voices.get(handle) as SfxVoice
	if voice != null:
		voice.set_base(volume_db, fade_s)


func set_voice_pitch(handle: int, pitch: float) -> void:
	var voice: SfxVoice = _voices.get(handle) as SfxVoice
	if voice != null:
		voice.player.set(&"pitch_scale", maxf(pitch, 0.01))


func is_voice_playing(handle: int) -> bool:
	var voice: SfxVoice = _voices.get(handle) as SfxVoice
	return voice != null and not voice.is_finished()


func stop_all_voices(fade_out_s: float) -> void:
	for voice: SfxVoice in _voices.values():
		voice.stop(fade_out_s)
		if voice.is_finished():
			_forget(voice)


## Loads 8 streams per frame and sets their loop flags (tech.md 4.3).
func preload_clips(clips: Array[SfxClip]) -> void:
	var loaded_this_frame: int = 0
	for clip: SfxClip in clips:
		if clip == null or clip.missing or clip.stream != null:
			continue
		prepare_stream(clip)
		loaded_this_frame += 1
		if loaded_this_frame >= PRELOAD_PER_FRAME and is_inside_tree():
			loaded_this_frame = 0
			await get_tree().process_frame


## group -> { "group": StringName, "volume_db": float, "pitch": float } (tech.md 3.7).
func get_fallback_groups() -> Dictionary:
	var result: Dictionary = {}
	for key: Variant in fallback_groups.keys():
		var row: Variant = fallback_groups[key]
		if not (row is Dictionary):
			continue
		var data: Dictionary = row as Dictionary
		result[StringName(str(key))] = {
			"group": StringName(str(data.get("group", ""))),
			"volume_db": float(data.get("volume_db", 0.0)),
			"pitch": float(data.get("pitch", 1.0)),
		}
	return result


## The clip's stream, loaded on first use (never for a missing clip), with its loop flag set in code.
func prepare_stream(clip: SfxClip) -> AudioStream:
	if clip == null or clip.missing:
		return null
	if clip.stream == null:
		if clip.file == "" or not ResourceLoader.exists(clip.file):
			_warn_once(
				"load:" + clip.file, "AudioRuntime: '%s' has no file %s" % [clip.id, clip.file]
			)
			return null
		var resource: Resource = load(clip.file)
		if not (resource is AudioStream):
			_warn_once("load:" + clip.file, "AudioRuntime: %s is not an AudioStream" % clip.file)
			return null
		clip.stream = resource as AudioStream
	_apply_loop(clip.stream, clip.loop)
	return clip.stream


func get_director() -> AudioDirector:
	return _director


func get_gate() -> Gate:
	return _gate


func set_gate(mode: Gate) -> void:
	_gate = mode


## Whether a clip on `bus` may start now (the end-state gate, tech.md 4.3).
func is_bus_allowed(bus: StringName) -> bool:
	match _gate:
		Gate.CLOSED:
			return false
		Gate.END_STATE:
			return end_state_buses.has(bus)
	return true


## The pool node by name (Shots3D, Shots2D, Loops3D, Loops2D, Unpaused).
func get_pool(pool_name: StringName) -> Node:
	return get_node_or_null(NodePath(String(pool_name)))


func get_voice(handle: int) -> SfxVoice:
	return _voices.get(handle) as SfxVoice


## Handles of the live voices, optionally only those of one group (tests, the director).
func get_voice_handles(group: StringName = &"") -> Array[int]:
	var result: Array[int] = []
	for voice: SfxVoice in _voices.values():
		if not voice.is_finished() and (group == &"" or voice.clip.group == group):
			result.append(voice.handle)
	return result


## Marks a voice as owned by the director (room layers, the death drone).
func tag_voice(handle: int, tag: StringName) -> void:
	var voice: SfxVoice = _voices.get(handle) as SfxVoice
	if voice != null:
		voice.tag = tag


## Fades out every live voice for which `predicate(voice)` is true.
func fade_out_where(fade_s: float, predicate: Callable) -> void:
	for voice: SfxVoice in _voices.values():
		if not voice.is_finished() and bool(predicate.call(voice)):
			voice.stop(fade_s)
			if voice.is_finished():
				_forget(voice)


## Pauses or resumes the streams of one pool (the Director pauses Loops2D in state `paused`).
func set_pool_paused(pool_name: StringName, paused: bool) -> void:
	var pool: Node = get_pool(pool_name)
	if pool == null:
		return
	for child: Node in pool.get_children():
		child.set(&"stream_paused", paused and _busy.has(child.get_instance_id()))


## True when `bus` is `target` or sends into it, directly or through other buses.
func bus_routes_to(bus: StringName, target: StringName) -> bool:
	var current: StringName = bus
	for i: int in AudioServer.bus_count:
		if current == target:
			return true
		if current == &"" or AudioServer.get_bus_index(current) < 0:
			return false
		current = AudioServer.get_bus_send(AudioServer.get_bus_index(current))
	return false


## Where occlusion listens from: the player's feet + 0.3 m, else the current camera (tech.md 4.5).
## Vector3.INF when there is neither.
func get_listener_position() -> Vector3:
	var player: PlayerBase = Game.player
	if player != null and is_instance_valid(player) and player.is_inside_tree():
		return player.get_feet_position() + Vector3.UP * LISTENER_LIFT_M
	var camera: Camera3D = _find_camera()
	return camera.global_position if camera != null else Vector3.INF


## The bus an occluded voice of `bus` plays on (twin, or the shared bus when one is set).
## `acoustic` is a Level.Acoustic value.
func get_occlusion_bus(bus: StringName, acoustic: int) -> StringName:
	if acoustic == Level.Acoustic.BLOCKED:
		if wall_bus != &"":
			return wall_bus
		_ensure_twins(bus)
		return StringName(String(bus) + ".wall")
	if acoustic == Level.Acoustic.OTHER_FLOOR:
		if floor_bus != &"":
			return floor_bus
		_ensure_twins(bus)
		return StringName(String(bus) + ".floor")
	return bus


## Re-decides the occlusion of every playing positional voice (also on door and room changes).
func reclassify_all() -> void:
	for voice: SfxVoice in _voices.values():
		if voice.positional and not voice.is_finished() and not voice.is_paused():
			_classify(voice)


func _classify(voice: SfxVoice) -> void:
	var player_3d: AudioStreamPlayer3D = voice.player as AudioStreamPlayer3D
	if player_3d == null:
		return
	var listener: Vector3 = get_listener_position()
	var acoustic: int = Level.Acoustic.SAME_ROOM
	if listener.is_finite():
		acoustic = Level.get_acoustic(listener, player_3d.global_position)
	voice.occlusion = acoustic
	var occluded: bool = (
		acoustic == Level.Acoustic.BLOCKED or acoustic == Level.Acoustic.OTHER_FLOOR
	)
	player_3d.bus = get_occlusion_bus(voice.bus, acoustic)
	player_3d.area_mask = 0 if occluded else ROOMS_AREA_MASK
	voice.occlusion_gain_db = open_path_gain_db if acoustic == Level.Acoustic.OPEN_PATH else 0.0
	voice.apply_volume()


func _pool_for(looped: bool, positional: bool, bus: StringName) -> Node:
	if looped:
		return _loops_3d if positional else _loops_2d
	if positional:
		return _shots_3d
	return _unpaused if unpaused_buses.has(bus) else _shots_2d


## A free player of the pool. When the pool is full, a voice that is fading out or whose followed node
## is gone gives up its player first (the quietest of them), so voices left behind by a freed level never
## block the next level's loops. Only then: a full one-shot pool steals the oldest short live voice, else
## the oldest live voice; a full loop pool returns null (live loops are never stolen).
func _take_player(pool: Node, looped: bool) -> Node:
	for child: Node in pool.get_children():
		if not _busy.has(child.get_instance_id()):
			return child
	var released: SfxVoice = null
	for voice: SfxVoice in _voices.values():
		if voice.pool == pool and voice.is_releasable():
			if released == null or voice.current_db < released.current_db:
				released = voice
	if released != null:
		released.finish()
		_forget(released)
		return released.player
	if looped:
		return null
	var oldest: SfxVoice = null
	var oldest_short: SfxVoice = null
	for voice: SfxVoice in _voices.values():
		if voice.pool != pool:
			continue
		if oldest == null or voice.order < oldest.order:
			oldest = voice
		if voice.is_short() and (oldest_short == null or voice.order < oldest_short.order):
			oldest_short = voice
	var victim: SfxVoice = oldest_short if oldest_short != null else oldest
	if victim == null:
		return null
	victim.finish()
	_forget(victim)
	return victim.player


## Stops every voice and every pooled player at once and waits (real time, blocking) until the audio
## thread has had RELEASE_WAIT_MS since the last player was stopped. Called on teardown.
func release_all_players() -> void:
	for voice: SfxVoice in _voices.values():
		voice.finish()
		_last_release_ms = Time.get_ticks_msec()
	_voices.clear()
	_busy.clear()
	for pool_name: StringName in [&"Shots3D", &"Shots2D", &"Loops3D", &"Loops2D", &"Unpaused"]:
		var pool: Node = get_node_or_null(NodePath(String(pool_name)))
		if pool == null:
			continue
		for child: Node in pool.get_children():
			if child.get(&"stream") != null or bool(child.get(&"playing")):
				child.call(&"stop")
				child.set(&"stream", null)
				_last_release_ms = Time.get_ticks_msec()
	var wait_ms: int = _last_release_ms + RELEASE_WAIT_MS - Time.get_ticks_msec()
	if wait_ms > 0:
		OS.delay_msec(wait_ms)


func _forget(voice: SfxVoice) -> void:
	voice.finish()
	_last_release_ms = Time.get_ticks_msec()
	if _voices.get(voice.handle) == voice:
		_voices.erase(voice.handle)
	if voice.player != null and is_instance_valid(voice.player):
		var key: int = voice.player.get_instance_id()
		if _busy.get(key) == voice:
			_busy.erase(key)
		var player_3d: AudioStreamPlayer3D = voice.player as AudioStreamPlayer3D
		if player_3d != null:
			player_3d.area_mask = ROOMS_AREA_MASK


func _configure_3d(player: AudioStreamPlayer3D) -> void:
	if player == null:
		return
	player.area_mask = ROOMS_AREA_MASK
	player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	player.max_polyphony = 1
	player.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
	player.attenuation_filter_cutoff_hz = 5000.0
	player.attenuation_filter_db = -24.0
	player.panning_strength = 1.0


func _place_3d(player: AudioStreamPlayer3D, clip: SfxClip, position: Vector3) -> void:
	player.global_position = position
	player.max_distance = maxf(clip.max_distance, 0.0)
	player.unit_size = clampf(clip.max_distance / 4.0, 1.0, 10.0)
	player.area_mask = ROOMS_AREA_MASK


func _near_boost(bus: StringName) -> float:
	var base: String = String(bus).trim_suffix(".wall").trim_suffix(".floor")
	if near_boost_db.has(StringName(base)):
		return float(near_boost_db[StringName(base)])
	return float(near_boost_db.get(base, 0.0))


func _resolve_bus(bus: StringName) -> StringName:
	if bus != &"" and AudioServer.get_bus_index(bus) >= 0:
		return bus
	_warn_once("bus:" + String(bus), "AudioRuntime: unknown bus '%s'; using Master" % bus)
	return &"Master"


func _apply_loop(stream: AudioStream, looped: bool) -> void:
	var wav: AudioStreamWAV = stream as AudioStreamWAV
	if wav != null:
		if not looped:
			wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
		elif wav.loop_mode == AudioStreamWAV.LOOP_DISABLED:
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			wav.loop_end = int(wav.get_length() * wav.mix_rate)
		return
	if &"loop" in stream:
		stream.set(&"loop", looped)


## Twin buses for every bus a 3D clip of the manifest uses (tech.md 4.5, twin mode).
func _create_manifest_twins() -> void:
	var groups: Array = Sfx.call(&"get_groups")
	for group: StringName in groups:
		for clip: SfxClip in Sfx.get_clips(group):
			if clip.spatial_3d:
				_ensure_twins(_resolve_bus(clip.bus))


func _ensure_twins(bus: StringName) -> void:
	if wall_bus == &"":
		_ensure_twin(bus, ".wall", wall_cutoff_hz, wall_gain_db, wall_filter_db, wall_resonance)
	if floor_bus == &"":
		_ensure_twin(
			bus, ".floor", floor_cutoff_hz, floor_gain_db, floor_filter_db, floor_resonance
		)


func _ensure_twin(
	bus: StringName,
	suffix: String,
	cutoff_hz: float,
	gain_db: float,
	slope: AudioEffectFilter.FilterDB,
	resonance: float
) -> void:
	var twin: String = String(bus) + suffix
	if AudioServer.get_bus_index(twin) >= 0:
		return
	var index: int = AudioServer.bus_count
	AudioServer.add_bus(index)
	AudioServer.set_bus_name(index, twin)
	AudioServer.set_bus_send(index, bus)
	AudioServer.set_bus_volume_db(index, gain_db)
	var filter: AudioEffectLowPassFilter = AudioEffectLowPassFilter.new()
	filter.cutoff_hz = cutoff_hz
	filter.db = slope
	filter.resonance = resonance
	AudioServer.add_bus_effect(index, filter)


func _find_camera() -> Camera3D:
	var main: Main = get_tree().current_scene as Main if is_inside_tree() else null
	if main != null and main.get_world_viewport() != null:
		var world_camera: Camera3D = main.get_world_viewport().get_camera_3d()
		if world_camera != null:
			return world_camera
	return get_viewport().get_camera_3d() if is_inside_tree() else null


func _warn_once(key: String, message: String) -> void:
	if _warned.has(key):
		return
	_warned[key] = true
	push_warning(message)


func _on_door_state_changed(_door: DoorBase, _state: StringName) -> void:
	reclassify_all()


func _on_player_room_changed(_room_id: StringName, _previous: StringName) -> void:
	reclassify_all()


## The world pools fade out over 0.3 s; Loops2D voices belong to the Director (tech.md 4.3).
func _on_level_cleared() -> void:
	var world_pools: Array[Node] = [_shots_3d, _shots_2d, _loops_3d]
	fade_out_where(
		LEVEL_CLEARED_FADE_S, func(voice: SfxVoice) -> bool: return world_pools.has(voice.pool)
	)
