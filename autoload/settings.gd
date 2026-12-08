extends Node
## Options of brief 9.3, persisted to user://settings.cfg (tech.md 3.2). Autoload `Settings`.
## `brightness` is applied by the nodes that own the two lights it scales (level and player).

signal changed(key: StringName)

const FILE_PATH: String = "user://settings.cfg"
const SECTION: String = "settings"
const KEYS: Array[StringName] = [
	&"look_sensitivity", &"brightness", &"master_volume", &"noise_ring", &"vibration"
]

var look_sensitivity: float = 1.0  # 0.5 - 2.0
var brightness: float = 1.0  # 0.5 - 2.0 (level_art B2.2)
var master_volume: float = 1.0  # 0 - 1 linear; applied to AudioServer bus 0
var noise_ring: bool = true
var vibration: bool = true  # P2


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()


## Clamps, applies, saves, emits `changed`.
func set_value(key: StringName, value: Variant) -> void:
	if not KEYS.has(key):
		push_warning("Settings: unknown key '%s'" % key)
		return
	match key:
		&"look_sensitivity":
			look_sensitivity = clampf(float(value), 0.5, 2.0)
		&"brightness":
			brightness = clampf(float(value), 0.5, 2.0)
		&"master_volume":
			master_volume = clampf(float(value), 0.0, 1.0)
		&"noise_ring":
			noise_ring = bool(value)
		&"vibration":
			vibration = bool(value)
	_apply()
	save_settings()
	changed.emit(key)


func get_value(key: StringName) -> Variant:
	if not KEYS.has(key):
		push_warning("Settings: unknown key '%s'" % key)
		return null
	return get(key)


func load_settings() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(FILE_PATH) == OK:
		look_sensitivity = clampf(float(cfg.get_value(SECTION, "look_sensitivity", 1.0)), 0.5, 2.0)
		brightness = clampf(float(cfg.get_value(SECTION, "brightness", 1.0)), 0.5, 2.0)
		master_volume = clampf(float(cfg.get_value(SECTION, "master_volume", 1.0)), 0.0, 1.0)
		noise_ring = bool(cfg.get_value(SECTION, "noise_ring", true))
		vibration = bool(cfg.get_value(SECTION, "vibration", true))
	_apply()


## ConfigFile at user://settings.cfg.
func save_settings() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	for key: StringName in KEYS:
		cfg.set_value(SECTION, String(key), get(key))
	var err: Error = cfg.save(FILE_PATH)
	if err != OK:
		push_warning("Settings: could not save %s (error %d)" % [FILE_PATH, err])


func _apply() -> void:
	if AudioServer.bus_count > 0:
		AudioServer.set_bus_volume_db(0, linear_to_db(maxf(master_volume, 0.0001)))
