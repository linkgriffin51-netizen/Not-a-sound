class_name NoiseEvent
extends RefCounted
## One noise the stalker could hear (tech.md 3.6). Made by NoiseBus.emit_noise only.

var position: Vector3
var loudness: float  # 0 - 1
var source: Node  # who made it (may be null)
var tag: StringName  # sfx group or a label
var room_id: StringName  # Level.room_at(position) at emit time
var floor_level: int  # Level.floor_at(position)
var house_wide: bool  # loudness >= Balance.HOUSE_WIDE_LOUDNESS
var mask: float  # NoiseBus.mask at emit time (1.0 when house_wide)
var time_s: float  # Game.run_time_s
