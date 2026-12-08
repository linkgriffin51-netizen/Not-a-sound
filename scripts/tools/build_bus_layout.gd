extends Node
## Writes res://default_bus_layout.tres from the bus table of sound.md section 1 (tech.md 4.1).
## Run headless: godot --headless --path projects/not-a-sound res://scenes/tools/build_bus_layout.tscn
## It rebuilds the layout in AudioServer (17 buses, in order, with sends, volumes and effects), saves
## AudioServer.generate_bus_layout() with ResourceSaver and quits with 0 / 1.

const OUTPUT_PATH: String = "res://default_bus_layout.tres"

## sound.md section 1, in order. A bus may only send to a lower index. Effects in slot order.
const BUSES: Array[Dictionary] = [
	{
		"name": &"Master",
		"send": &"",
		"volume_db": 0.0,
		"effects":
		[
			{"type": "hard_limiter", "ceiling_db": -1.0, "pre_gain_db": 0.0, "release": 0.1},
		],
	},
	{
		"name": &"World",
		"send": &"Master",
		"volume_db": 0.0,
		"effects":
		[
			{"type": "low_pass", "cutoff_hz": 20500.0, "resonance": 0.5, "db": "12"},
			{
				"type": "compressor",
				"threshold": -10.0,
				"ratio": 3.0,
				"attack_us": 5000.0,
				"release_ms": 200.0,
				"gain": 0.0,
				"mix": 1.0,
			},
		],
	},
	{"name": &"Ambience", "send": &"World", "volume_db": 0.0, "effects": []},
	{
		"name": &"Rain",
		"send": &"Ambience",
		"volume_db": 0.0,
		"effects": [{"type": "low_pass", "cutoff_hz": 1800.0, "resonance": 0.5, "db": "12"}],
	},
	{"name": &"Emitters", "send": &"Ambience", "volume_db": 0.0, "effects": []},
	{
		"name": &"ReverbSmall",
		"send": &"World",
		"volume_db": -5.0,
		"effects": [{"type": "reverb", "preset": "small_hard"}],
	},
	{
		"name": &"ReverbMedium",
		"send": &"World",
		"volume_db": -8.0,
		"effects": [{"type": "reverb", "preset": "medium_soft"}],
	},
	{
		"name": &"ReverbLarge",
		"send": &"World",
		"volume_db": -3.0,
		"effects": [{"type": "reverb", "preset": "large_stone"}],
	},
	{"name": &"Footsteps", "send": &"World", "volume_db": 0.0, "effects": []},
	{"name": &"Objects", "send": &"World", "volume_db": 0.0, "effects": []},
	{"name": &"Gun", "send": &"World", "volume_db": 0.0, "effects": []},
	{"name": &"StalkerFeet", "send": &"World", "volume_db": 2.0, "effects": []},
	{"name": &"StalkerVoice", "send": &"World", "volume_db": 0.0, "effects": []},
	{"name": &"StalkerClose", "send": &"Master", "volume_db": 3.0, "effects": []},
	{"name": &"Body", "send": &"Master", "volume_db": 0.0, "effects": []},
	{"name": &"Tension", "send": &"Master", "volume_db": 0.0, "effects": []},
	{"name": &"UI", "send": &"Master", "volume_db": -6.0, "effects": []},
]

## sound.md 2.1. All three are wet-only.
const REVERB_PRESETS: Dictionary = {
	"small_hard":
	{
		"room_size": 0.25,
		"damping": 0.35,
		"spread": 0.6,
		"hipass": 0.20,
		"predelay_msec": 20.0,
		"predelay_feedback": 0.10,
		"dry": 0.0,
		"wet": 1.0,
	},
	"medium_soft":
	{
		"room_size": 0.40,
		"damping": 0.75,
		"spread": 0.8,
		"hipass": 0.15,
		"predelay_msec": 25.0,
		"predelay_feedback": 0.10,
		"dry": 0.0,
		"wet": 1.0,
	},
	"large_stone":
	{
		"room_size": 0.80,
		"damping": 0.50,
		"spread": 1.0,
		"hipass": 0.05,
		"predelay_msec": 60.0,
		"predelay_feedback": 0.25,
		"dry": 0.0,
		"wet": 1.0,
	},
}


func _ready() -> void:
	var ok: bool = build()
	if ok:
		var err: Error = ResourceSaver.save(AudioServer.generate_bus_layout(), OUTPUT_PATH)
		ok = err == OK
		if ok:
			print("build_bus_layout: wrote %s (%d buses)" % [OUTPUT_PATH, AudioServer.bus_count])
		else:
			push_error("build_bus_layout: could not save %s (error %d)" % [OUTPUT_PATH, err])
	get_tree().quit(0 if ok else 1)


## Rebuilds the AudioServer layout from BUSES. Returns false on a bad table.
func build() -> bool:
	AudioServer.bus_count = 1
	while AudioServer.get_bus_effect_count(0) > 0:
		AudioServer.remove_bus_effect(0, 0)
	AudioServer.set_bus_name(0, "Master")
	for i: int in BUSES.size():
		var row: Dictionary = BUSES[i]
		if i > 0:
			AudioServer.add_bus(i)
		AudioServer.set_bus_name(i, String(row["name"]))
		AudioServer.set_bus_volume_db(i, float(row["volume_db"]))
		var send: StringName = row["send"]
		if i > 0:
			var send_index: int = AudioServer.get_bus_index(send)
			if send_index < 0 or send_index >= i:
				push_error(
					(
						"build_bus_layout: %s sends to %s, which is not an earlier bus"
						% [row["name"], send]
					)
				)
				return false
			AudioServer.set_bus_send(i, send)
		for effect_row: Dictionary in row["effects"]:
			var effect: AudioEffect = make_effect(effect_row)
			if effect == null:
				push_error("build_bus_layout: unknown effect %s" % effect_row)
				return false
			AudioServer.add_bus_effect(i, effect)
	return true


func make_effect(row: Dictionary) -> AudioEffect:
	match String(row["type"]):
		"hard_limiter":
			var limiter: AudioEffectHardLimiter = AudioEffectHardLimiter.new()
			limiter.ceiling_db = row["ceiling_db"]
			limiter.pre_gain_db = row["pre_gain_db"]
			limiter.release = row["release"]
			return limiter
		"low_pass":
			var low_pass: AudioEffectLowPassFilter = AudioEffectLowPassFilter.new()
			low_pass.cutoff_hz = row["cutoff_hz"]
			low_pass.resonance = row["resonance"]
			low_pass.db = (
				AudioEffectFilter.FILTER_12DB
				if row["db"] == "12"
				else AudioEffectFilter.FILTER_24DB
			)
			return low_pass
		"compressor":
			var compressor: AudioEffectCompressor = AudioEffectCompressor.new()
			compressor.threshold = row["threshold"]
			compressor.ratio = row["ratio"]
			compressor.attack_us = row["attack_us"]
			compressor.release_ms = row["release_ms"]
			compressor.gain = row["gain"]
			compressor.mix = row["mix"]
			return compressor
		"reverb":
			var reverb: AudioEffectReverb = AudioEffectReverb.new()
			var preset: Dictionary = REVERB_PRESETS[row["preset"]]
			for key: String in preset.keys():
				reverb.set(key, preset[key])
			return reverb
	return null
