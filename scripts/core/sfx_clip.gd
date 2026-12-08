class_name SfxClip
extends RefCounted
## One entry of assets/audio/sfx_manifest.json (tech.md 3.7).

var id: StringName
var group: StringName
var category: StringName
var file: String
var loop: bool
var priority: StringName  # P0 / P1 / P2 (production priority, not used at runtime)
var spatial_3d: bool  # manifest "spatial" == "3d"
var bus: StringName
var volume_db: float
var pitch_random: float
var max_distance: float
var noise_loudness: float
var missing: bool  # true when `file` does not exist in the project (set when the manifest loads)
var stream: AudioStream  # filled by the backend on first use
