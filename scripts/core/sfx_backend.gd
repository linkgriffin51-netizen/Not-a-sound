class_name SfxBackend
extends Node
## The playback engine the Sfx autoload drives (tech.md 3.7). This base class plays nothing: every
## voice call is refused (-1 / false). Package audio_runtime extends it (scenes/audio/audio_runtime.tscn);
## tests extend it to fake a backend.

## Number of streams preload_clips loads per frame.
const PRELOAD_PER_FRAME: int = 8

## Starts a voice. Returns a handle > 0, or -1 when nothing plays. Base: -1.
# gdlint: disable=unused-argument
@warning_ignore("unused_parameter")
func start_voice(
	clip: SfxClip,
	position: Vector3,
	target: Node3D,
	volume_db: float,
	pitch: float,
	fade_in_s: float
) -> int:
	return -1


# gdlint: enable=unused-argument

@warning_ignore("unused_parameter")
# gdlint:ignore = unused-argument
func stop_voice(handle: int, fade_out_s: float) -> void:
	pass


@warning_ignore("unused_parameter")
# gdlint:ignore = unused-argument
func set_voice_volume(handle: int, volume_db: float, fade_s: float) -> void:
	pass


@warning_ignore("unused_parameter")
# gdlint:ignore = unused-argument
func set_voice_pitch(handle: int, pitch: float) -> void:
	pass


@warning_ignore("unused_parameter")
# gdlint:ignore = unused-argument
func is_voice_playing(handle: int) -> bool:
	return false


@warning_ignore("unused_parameter")
# gdlint:ignore = unused-argument
func stop_all_voices(fade_out_s: float) -> void:
	pass


## Coroutine: loads the streams of the given clips (never a missing one), a few per frame.
func preload_clips(clips: Array[SfxClip]) -> void:
	var loaded_this_frame: int = 0
	for clip: SfxClip in clips:
		if clip == null or clip.missing or clip.stream != null:
			continue
		var res: Resource = load(clip.file)
		if res is AudioStream:
			clip.stream = res as AudioStream
		loaded_this_frame += 1
		if loaded_this_frame >= PRELOAD_PER_FRAME and is_inside_tree():
			loaded_this_frame = 0
			await get_tree().process_frame


## group -> { "group": StringName, "volume_db": float, "pitch": float }. Base: no fallbacks.
func get_fallback_groups() -> Dictionary:
	return {}
