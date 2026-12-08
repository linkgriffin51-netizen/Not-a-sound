extends Node
## The sound player (tech.md 3.7). Autoload `Sfx`.
## Owns the manifest, group lookup, non-repeating variation picking, fallbacks, final volume / pitch
## and noise emission. Works with no backend at all; playback is forwarded to the SfxBackend scene
## (package audio_runtime) when it exists.

signal manifest_loaded(clip_count: int)
signal preload_finished
signal sound_played(group: StringName, clip: SfxClip, position: Vector3, loudness: float)

const MANIFEST_PATH: String = "res://assets/audio/sfx_manifest.json"
const BACKEND_SCENE: String = "res://scenes/audio/audio_runtime.tscn"
const NO_POSITION: Vector3 = Vector3.INF

var _groups: Dictionary = {}  # group -> Array[SfxClip]
var _bags: Dictionary = {}  # group -> Array[int] of clip indices still to play
var _last_index: Dictionary = {}  # group -> int, the clip index picked last
var _fallbacks: Dictionary = {}  # group -> { "group", "volume_db", "pitch" }
var _backend: SfxBackend = null
var _warned: Dictionary = {}  # warning key -> true (each warning once)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_manifest()
	manifest_loaded.emit(_clip_count())
	if ResourceLoader.exists(BACKEND_SCENE):
		var scene: PackedScene = load(BACKEND_SCENE) as PackedScene
		var node: Node = scene.instantiate() if scene != null else null
		if node is SfxBackend:
			set_backend(node as SfxBackend)
		else:
			push_error("Sfx: %s does not have an SfxBackend root" % BACKEND_SCENE)
			if node != null:
				node.free()


func has_group(group: StringName) -> bool:
	return _groups.has(group)


## Every group of the manifest (and registered clips), sorted by name. tech.md 3.7 fixes this name,
## but it shadows the native Node.get_groups(), and Godot 4.4 dispatches an ordinary `Sfx.get_groups()`
## call to the native method (this node's scene groups). So that every call form gives the sound
## groups, register_clip also puts this node in a scene group named after each sound group: the native
## method then returns the same names (unsorted); `Sfx.call(&"get_groups")` reaches this sorted one.
@warning_ignore("native_method_override")
func get_groups() -> Array[StringName]:
	var names: PackedStringArray = PackedStringArray()
	for group: StringName in _groups.keys():
		names.append(String(group))
	names.sort()  # by text: sorting StringNames in 4.4 does not sort alphabetically
	var result: Array[StringName] = []
	for group_name: String in names:
		result.append(StringName(group_name))
	return result


func get_clips(group: StringName) -> Array[SfxClip]:
	var result: Array[SfxClip] = []
	if _groups.has(group):
		result.assign(_groups[group])
	return result


## Manifest value of the group (0 if unknown).
func get_noise_loudness(group: StringName) -> float:
	var clips: Array = _groups.get(group, [])
	if clips.is_empty():
		return 0.0
	return (clips[0] as SfxClip).noise_loudness


## Has a clip that is not missing, or a fallback that has.
func is_playable(group: StringName) -> bool:
	if _has_available_clip(group):
		return true
	if _fallbacks.has(group):
		return _has_available_clip(StringName(_fallbacks[group].get("group", &"")))
	return false


## Adds a clip to its group (tests add clips without touching the manifest).
func register_clip(clip: SfxClip) -> void:
	if clip == null or clip.group == &"":
		push_warning("Sfx.register_clip: clip without a group")
		return
	if not _groups.has(clip.group):
		var clips: Array[SfxClip] = []
		_groups[clip.group] = clips
		add_to_group(clip.group)  # see get_groups()
	(_groups[clip.group] as Array).append(clip)
	_bags.erase(clip.group)


func has_backend() -> bool:
	return _backend != null and is_instance_valid(_backend)


func get_backend() -> SfxBackend:
	return _backend if has_backend() else null


## Attaches a playback backend (null detaches) and reads its fallback table. Sfx._ready calls it with
## the scene at BACKEND_SCENE; tests may swap in a stand-in. A replaced backend is taken out of the
## tree but not freed: whoever replaces it owns it.
func set_backend(backend: SfxBackend) -> void:
	if has_backend() and _backend != backend and _backend.get_parent() == self:
		remove_child(_backend)
	_backend = backend
	_fallbacks = {}
	if backend == null:
		return
	if backend.get_parent() == null:
		add_child(backend)
	_fallbacks = backend.get_fallback_groups()


## Coroutine: preloads every clip that is not missing through the backend; emits preload_finished.
func preload_all() -> void:
	if has_backend():
		var clips: Array[SfxClip] = []
		for group: StringName in _groups.keys():
			for clip: SfxClip in _groups[group]:
				if not clip.missing:
					clips.append(clip)
		await _backend.preload_clips(clips)
	preload_finished.emit()


func play(
	group: StringName, position: Vector3 = NO_POSITION, volume_db: float = 0.0, pitch: float = 1.0
) -> int:
	return _play(group, position, null, volume_db, pitch, 0.0, false, -1.0)


func play_on(group: StringName, target: Node3D, volume_db: float = 0.0, pitch: float = 1.0) -> int:
	return _play(group, _target_position(target), target, volume_db, pitch, 0.0, false, -1.0)


## Plays exactly like play(), then emits a noise event at `position` with the group's manifest
## loudness (or `loudness` when >= 0) and tag = the group asked for.
func play_noise(
	group: StringName,
	position: Vector3,
	source: Node = null,
	loudness: float = -1.0,
	volume_db: float = 0.0,
	pitch: float = 1.0
) -> int:
	var known: bool = _is_known(group)
	var value: float = loudness if loudness >= 0.0 else get_noise_loudness(group)
	var handle: int = _play(group, position, null, volume_db, pitch, 0.0, false, value)
	if known or loudness >= 0.0:
		NoiseBus.emit_noise(position, value, source, group)
	return handle


func play_loop(
	group: StringName,
	position: Vector3 = NO_POSITION,
	fade_in_s: float = 0.0,
	volume_db: float = 0.0
) -> int:
	return _play(group, position, null, volume_db, 1.0, fade_in_s, true, -1.0)


func play_loop_on(
	group: StringName, target: Node3D, fade_in_s: float = 0.0, volume_db: float = 0.0
) -> int:
	return _play(group, _target_position(target), target, volume_db, 1.0, fade_in_s, true, -1.0)


func stop(handle: int, fade_out_s: float = 0.0) -> void:
	if handle > 0 and has_backend():
		_backend.stop_voice(handle, fade_out_s)


func set_volume(handle: int, volume_db: float, fade_s: float = 0.0) -> void:
	if handle > 0 and has_backend():
		_backend.set_voice_volume(handle, volume_db, fade_s)


func set_pitch(handle: int, pitch: float) -> void:
	if handle > 0 and has_backend():
		_backend.set_voice_pitch(handle, pitch)


func is_playing(handle: int) -> bool:
	return handle > 0 and has_backend() and _backend.is_voice_playing(handle)


func stop_all(fade_out_s: float = 0.0) -> void:
	if has_backend():
		_backend.stop_all_voices(fade_out_s)


## The one path every play* call takes. `loudness` is only reported in sound_played (-1 = not a noise).
func _play(
	group: StringName,
	position: Vector3,
	target: Node3D,
	volume_db: float,
	pitch: float,
	fade_in_s: float,
	looped: bool,
	loudness: float
) -> int:
	if not _is_known(group):
		_warn_once("unknown:" + String(group), "Sfx: unknown sound group '%s'" % group)
		return -1
	var picked: Dictionary = _pick(group)
	var clip: SfxClip = picked.get("clip") as SfxClip
	var report_loudness: float = maxf(loudness, 0.0)
	if clip == null:
		sound_played.emit(group, null, position, report_loudness)
		return -1
	var final_db: float = clip.volume_db + volume_db + float(picked.get("volume_db", 0.0))
	var final_pitch: float = pitch * float(picked.get("pitch", 1.0))
	if not looped and clip.pitch_random > 0.0:
		final_pitch *= 1.0 + randf_range(-clip.pitch_random, clip.pitch_random)
	if looped and not clip.loop:
		_warn_once("notloop:" + String(group), "Sfx: '%s' is not a loop clip" % group)
	var voice_position: Vector3 = NO_POSITION
	if clip.spatial_3d:
		if position.is_finite():
			voice_position = position
		elif target == null:
			_warn_once(
				"nopos:" + String(group), "Sfx: 3D group '%s' played without a position" % group
			)
	else:
		target = null
	sound_played.emit(group, clip, position, report_loudness)
	if not has_backend():
		return -1
	return _backend.start_voice(clip, voice_position, target, final_db, final_pitch, fade_in_s)


## { "clip": SfxClip or null, "volume_db": float, "pitch": float } - the group's own bag first, then
## its fallback group's bag (one level).
func _pick(group: StringName) -> Dictionary:
	var clip: SfxClip = _pick_from(group)
	if clip != null:
		return {"clip": clip, "volume_db": 0.0, "pitch": 1.0}
	if _fallbacks.has(group):
		var row: Dictionary = _fallbacks[group]
		var fallback_clip: SfxClip = _pick_from(StringName(row.get("group", &"")))
		if fallback_clip != null:
			return {
				"clip": fallback_clip,
				"volume_db": float(row.get("volume_db", 0.0)),
				"pitch": float(row.get("pitch", 1.0)),
			}
	return {}


## Non-repeating pick: a shuffled bag of indices; a clip comes back only when the bag is empty, and
## the first clip of a new bag is never the last of the old one. Missing clips are never picked.
func _pick_from(group: StringName) -> SfxClip:
	if not _groups.has(group):
		return null
	var clips: Array = _groups[group]
	var bag: Array = _bags.get(group, [])
	while not bag.is_empty():
		var index: int = int(bag.pop_front())
		if index < clips.size() and not (clips[index] as SfxClip).missing:
			_bags[group] = bag
			_last_index[group] = index
			return clips[index] as SfxClip
	bag = []
	for i: int in clips.size():
		if not (clips[i] as SfxClip).missing:
			bag.append(i)
	if bag.is_empty():
		_bags[group] = bag
		return null
	bag.shuffle()
	var last: int = int(_last_index.get(group, -1))
	if bag.size() > 1 and int(bag[0]) == last:
		var swap_with: int = randi_range(1, bag.size() - 1)
		bag[0] = bag[swap_with]
		bag[swap_with] = last
	var picked: int = int(bag.pop_front())
	_bags[group] = bag
	_last_index[group] = picked
	return clips[picked] as SfxClip


func _has_available_clip(group: StringName) -> bool:
	for clip: SfxClip in _groups.get(group, []):
		if not clip.missing:
			return true
	return false


func _is_known(group: StringName) -> bool:
	return _groups.has(group) or _fallbacks.has(group)


func _target_position(target: Node3D) -> Vector3:
	if target != null and is_instance_valid(target) and target.is_inside_tree():
		return target.global_position
	return NO_POSITION


func _warn_once(key: String, message: String) -> void:
	if _warned.has(key):
		return
	_warned[key] = true
	push_warning(message)


func _clip_count() -> int:
	var total: int = 0
	for group: StringName in _groups.keys():
		total += (_groups[group] as Array).size()
	return total


func _load_manifest() -> void:
	for group: StringName in _groups.keys():
		remove_from_group(group)
	_groups.clear()
	_bags.clear()
	_last_index.clear()
	if not FileAccess.file_exists(MANIFEST_PATH):
		push_error("Sfx: manifest %s is missing" % MANIFEST_PATH)
		return
	var text: String = FileAccess.get_file_as_string(MANIFEST_PATH)
	var data: Variant = JSON.parse_string(text)
	if not (data is Dictionary) or not ((data as Dictionary).get("clips") is Array):
		push_error('Sfx: manifest %s is not {"version": 1, "clips": [...]}' % MANIFEST_PATH)
		return
	for entry: Variant in (data as Dictionary)["clips"]:
		if entry is Dictionary:
			var clip: SfxClip = _clip_from_entry(entry as Dictionary)
			if clip != null:
				register_clip(clip)


func _clip_from_entry(entry: Dictionary) -> SfxClip:
	if String(entry.get("group", "")) == "":
		push_warning("Sfx: manifest entry '%s' has no group" % entry.get("id", "?"))
		return null
	var clip: SfxClip = SfxClip.new()
	clip.id = StringName(str(entry.get("id", "")))
	clip.group = StringName(str(entry.get("group", "")))
	clip.category = StringName(str(entry.get("category", "")))
	clip.file = str(entry.get("file", ""))
	clip.loop = bool(entry.get("loop", false))
	clip.priority = StringName(str(entry.get("priority", "")))
	clip.spatial_3d = str(entry.get("spatial", "2d")) == "3d"
	clip.bus = StringName(str(entry.get("bus", "Master")))
	clip.volume_db = float(entry.get("volume_db", 0.0))
	clip.pitch_random = float(entry.get("pitch_random", 0.0))
	clip.max_distance = float(entry.get("max_distance", 0.0))
	clip.noise_loudness = float(entry.get("noise_loudness", 0.0))
	clip.missing = clip.file == "" or not ResourceLoader.exists(clip.file)
	return clip
