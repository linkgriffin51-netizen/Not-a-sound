class_name LookSettings
extends Resource
## The owner-tunable look (tech.md 3.12). The instance is res://assets/look/look.tres: open it in
## Xogot's inspector, change a number, run. Defaults are level_art.md B2.2's values.

const PATH: String = "res://assets/look/look.tres"

static var _cached: LookSettings = null

## Internal resolution in rows (270 / 216 are the slow-phone fallbacks).
@export_range(240, 540) var target_rows: int = 360
## Vertex snap grid, rows; cells are square.
@export_range(120.0, 360.0) var snap_rows: float = 180.0
@export_range(0.0, 0.25) var affine_amount: float = 0.0
## Colour levels per channel (32 = 5 bits).
@export var color_levels: int = 32
@export var dither_enabled: bool = true
@export var background_color: Color = Color("050608")
## Exponential fog (the look).
@export var fog_density: float = 0.045
## level_art B2.2 fallback: depth fog 0 m .. fog_depth_end_m, curve 1.0.
@export var fog_use_depth: bool = false
@export var fog_depth_end_m: float = 30.0
@export var ambient_color: Color = Color("1a2230")
@export var ambient_energy: float = 0.10
@export var glow_color: Color = Color("5a6a82")
@export var glow_energy: float = 0.12
@export var glow_range: float = 3.2
@export var flashlight_color: Color = Color("fff1d0")
@export var flashlight_energy: float = 3.0
@export var camera_fov: float = 68.0
@export var camera_far: float = 30.0


## Loads PATH once and caches it; a fresh instance with the defaults if the file is missing.
static func get_default() -> LookSettings:
	if _cached == null:
		_cached = load_or_default(PATH)
	return _cached


## The LookSettings stored at `path`, or a fresh default instance if there is none (not cached).
static func load_or_default(path: String) -> LookSettings:
	if ResourceLoader.exists(path):
		var res: Resource = load(path)
		if res is LookSettings:
			return res as LookSettings
		push_warning("LookSettings: %s is not a LookSettings resource; using defaults" % path)
	return LookSettings.new()
