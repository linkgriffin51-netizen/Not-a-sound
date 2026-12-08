class_name BusMixer
extends Node
## The hiding muffle, the bus ducks and the rain states (tech.md 4.6; values: sound.md 2.3, 9.5, 12.2,
## held in the `hidden_cutoff_hz`, `ducks` and `rain_states` exports of the AudioRuntime root).
## Ducks are offsets added to a bus's own layout volume; offsets on one bus add up, their sum is clamped
## at -60 dB, every glide is linear in dB. Runs while the tree is paused (D6 ducks under a note).

## The open (unmuffled) cut-off of the World low-pass.
const OPEN_CUTOFF_HZ: float = 20500.0
const DUCK_FLOOR_DB: float = -60.0

var _runtime: AudioRuntime = null
var _director: AudioDirector = null
var _rows: Array[Dictionary] = []  # per ducks row: { "value": float, "engaged": bool, "hold_left": float }
var _rows_source: Array[Dictionary] = []  # the ducks export the state above was built from
var _frozen: bool = false  # after the escape no duck engages until the next run
var _release_override_s: float = -1.0  # a forced release (escape) glides over this
var _base_db: Dictionary = {}  # bus name -> its own volume before any duck
var _written_db: Dictionary = {}  # bus name -> the volume last written
var _player: PlayerBase = null
var _hidden_spot: HidingSpotBase = null
var _torn: bool = false
var _muffle_hz: float = OPEN_CUTOFF_HZ
var _muffle_from_hz: float = OPEN_CUTOFF_HZ
var _muffle_to_hz: float = OPEN_CUTOFF_HZ
var _muffle_t: float = 1.0
var _rain_cutoff_hz: float = 1800.0
var _rain_gain_db: float = 0.0
var _rain_from: Vector2 = Vector2(1800.0, 0.0)  # x cut-off, y gain
var _rain_to: Vector2 = Vector2(1800.0, 0.0)
var _rain_time_s: float = 0.0
var _rain_t: float = 1.0


func setup(runtime: AudioRuntime, director: AudioDirector) -> void:
	_runtime = runtime
	_director = director
	Game.cue_fired.connect(_on_cue_fired)
	Game.player_registered.connect(bind_player)
	Sfx.sound_played.connect(_on_sound_played)
	if Game.player != null and is_instance_valid(Game.player):
		bind_player(Game.player)
	_muffle_hz = _read_cutoff(_runtime.world_bus, true, OPEN_CUTOFF_HZ)
	_muffle_from_hz = _muffle_hz
	_muffle_to_hz = _muffle_hz
	reset()


func _process(delta: float) -> void:
	if _runtime == null:
		return
	_update_ducks(delta)
	_update_muffle(delta)
	_update_rain(delta)
	_write_buses()


## Listens to the hiding signals of the registered player.
func bind_player(player: PlayerBase) -> void:
	if _player == player:
		return
	if _player != null and is_instance_valid(_player):
		_player.hiding_entered.disconnect(_on_hiding_entered)
		_player.hiding_exited.disconnect(_on_hiding_exited)
	_set_hidden_spot(null)
	_player = player
	if player != null:
		player.hiding_entered.connect(_on_hiding_entered)
		player.hiding_exited.connect(_on_hiding_exited)
		if player.is_hiding():
			_set_hidden_spot(player.get_hiding_spot())


## Leaving a run or the title: every duck released at once, rain `reset` row, muffle open at once.
func reset() -> void:
	_frozen = false
	_release_override_s = -1.0
	_sync_rows()
	for state: Dictionary in _rows:
		state["value"] = 0.0
		state["engaged"] = false
	_apply_rain_row("reset")
	_torn = false
	_muffle_hz = OPEN_CUTOFF_HZ
	_muffle_to_hz = OPEN_CUTOFF_HZ
	_muffle_t = 1.0
	_set_cutoff(_runtime.world_bus, true, OPEN_CUTOFF_HZ)


## The escape: every duck releases over `fade_s` and none engages again until the next run.
func on_escape(fade_s: float) -> void:
	_frozen = true
	_release_override_s = maxf(fade_s, 0.001)
	for state: Dictionary in _rows:
		state["engaged"] = false


func on_state_changed(state: StringName) -> void:
	_on_trigger("state:" + String(state))


## The bus's volume before any duck or rain move (its layout value, read once).
func get_base_volume_db(bus: StringName) -> float:
	if not _base_db.has(bus):
		var index: int = AudioServer.get_bus_index(bus)
		_base_db[bus] = AudioServer.get_bus_volume_db(index) if index >= 0 else 0.0
	return float(_base_db[bus])


## The summed duck offset on `bus` right now (0 = not ducked).
func get_duck_db(bus: StringName) -> float:
	var total: float = 0.0
	for i: int in _rows.size():
		if StringName(str(_rows_source[i].get("bus", ""))) == bus:
			total += float(_rows[i]["value"])
	return maxf(total, DUCK_FLOOR_DB)


## The World low-pass cut-off the muffle is at.
func get_muffle_hz() -> float:
	return _muffle_hz


func get_rain_cutoff_hz() -> float:
	return _rain_cutoff_hz


func get_rain_gain_db() -> float:
	return _rain_gain_db


## Rebuilds the per-row state when the ducks export was changed (tests, the Inspector).
func _sync_rows() -> void:
	if _rows_source == _runtime.ducks and _rows.size() == _runtime.ducks.size():
		return
	_rows_source = _runtime.ducks.duplicate(true)
	_rows.clear()
	for row: Dictionary in _rows_source:
		get_base_volume_db(StringName(str(row.get("bus", ""))))
		_rows.append({"value": 0.0, "engaged": false, "hold_left": float(row.get("hold_s", -1.0))})


func _update_ducks(delta: float) -> void:
	_sync_rows()
	for i: int in _rows.size():
		var row: Dictionary = _rows_source[i]
		var state: Dictionary = _rows[i]
		var start: String = str(row.get("start", ""))
		if _is_while_trigger(start) and not _frozen:
			state["engaged"] = _condition(start)
		var depth: float = minf(float(row.get("depth_db", 0.0)), 0.0)
		var value: float = float(state["value"])
		if bool(state["engaged"]):
			var attack: float = float(row.get("attack_s", 0.0))
			value = _glide(value, depth, absf(depth), attack, delta)
			var hold: float = float(row.get("hold_s", -1.0))
			if hold >= 0.0 and is_equal_approx(value, depth):
				state["hold_left"] = float(state["hold_left"]) - delta
				if float(state["hold_left"]) <= 0.0:
					state["engaged"] = false
		else:
			var release: float = float(row.get("release_s", 0.0))
			if _release_override_s > 0.0:
				release = _release_override_s
			value = _glide(value, 0.0, absf(depth), release, delta)
		state["value"] = value


## Moves `value` toward `goal` so that a full swing of `span` dB takes `time_s`.
func _glide(value: float, goal: float, span: float, time_s: float, delta: float) -> float:
	if time_s <= 0.0 or span <= 0.0:
		return goal
	return move_toward(value, goal, span / time_s * delta)


func _is_while_trigger(trigger: String) -> bool:
	return (
		trigger.begins_with("state:") or trigger.begins_with("tension:") or trigger == "breath_hold"
	)


func _condition(trigger: String) -> bool:
	if trigger.begins_with("state:"):
		return String(Game.state) == trigger.trim_prefix("state:")
	if trigger.begins_with("tension:"):
		return _director.tension.get_level() >= int(trigger.trim_prefix("tension:"))
	if trigger == "breath_hold":
		var player: PlayerBase = Game.player
		return (
			player != null
			and is_instance_valid(player)
			and player.is_hiding()
			and player.get_flag(Ids.PFLAG_HOLDING_BREATH)
		)
	return false


## An event trigger fired: rows that start on it engage (and restart their hold), rows that stop on
## it release, rain rows that react to it move.
func _on_trigger(trigger: String) -> void:
	_sync_rows()
	for i: int in _rows.size():
		var row: Dictionary = _rows_source[i]
		if not _frozen and str(row.get("start", "")) == trigger and not _is_while_trigger(trigger):
			_rows[i]["engaged"] = true
			_rows[i]["hold_left"] = float(row.get("hold_s", -1.0))
		elif str(row.get("stop", "")) == trigger and trigger != "":
			_rows[i]["engaged"] = false
	_apply_rain_row(trigger)


func _apply_rain_row(trigger: String) -> void:
	for row: Dictionary in _runtime.rain_states:
		if str(row.get("on", "")) != trigger:
			continue
		_rain_from = Vector2(_rain_cutoff_hz, _rain_gain_db)
		_rain_to = Vector2(float(row.get("cutoff_hz", 1800.0)), float(row.get("gain_db", 0.0)))
		_rain_time_s = float(row.get("time_s", 0.0))
		_rain_t = 0.0
		_update_rain(0.0)


func _update_rain(delta: float) -> void:
	if _rain_t >= 1.0:
		return
	_rain_t = 1.0 if _rain_time_s <= 0.0 else minf(_rain_t + delta / _rain_time_s, 1.0)
	_rain_cutoff_hz = lerpf(_rain_from.x, _rain_to.x, _rain_t)
	_rain_gain_db = lerpf(_rain_from.y, _rain_to.y, _rain_t)
	_set_cutoff(_runtime.rain_bus, false, _rain_cutoff_hz)


## The muffle target: the spot kind's cut-off while hidden, the peek cut-off while peeking, open
## otherwise (also from tear_started until the player is out).
func _update_muffle(delta: float) -> void:
	var goal: float = OPEN_CUTOFF_HZ
	if _hidden_spot != null and is_instance_valid(_hidden_spot) and not _torn:
		goal = _kind_cutoff(_hidden_spot.kind)
		if _player != null and is_instance_valid(_player) and _player.get_flag(Ids.PFLAG_PEEKING):
			goal = _runtime.peek_cutoff_hz
	if not is_equal_approx(goal, _muffle_to_hz):
		_muffle_from_hz = _muffle_hz
		_muffle_to_hz = goal
		_muffle_t = 0.0
	if _muffle_t >= 1.0:
		return
	var fade: float = _runtime.muffle_fade_s
	_muffle_t = 1.0 if fade <= 0.0 else minf(_muffle_t + delta / fade, 1.0)
	# Glide in log frequency: an even sweep to the ear, arriving in exactly muffle_fade_s.
	var from_log: float = log(maxf(_muffle_from_hz, 1.0))
	var to_log: float = log(maxf(_muffle_to_hz, 1.0))
	_muffle_hz = exp(lerpf(from_log, to_log, _muffle_t))
	if _muffle_t >= 1.0:
		_muffle_hz = _muffle_to_hz
	_set_cutoff(_runtime.world_bus, true, _muffle_hz)


func _kind_cutoff(kind: String) -> float:
	var table: Dictionary = _runtime.hidden_cutoff_hz
	if table.has(StringName(kind)):
		return float(table[StringName(kind)])
	return float(table.get(kind, _runtime.hidden_cutoff_default_hz))


## Writes every ducked bus: its base + the clamped duck sum (+ the rain gain on the rain bus).
func _write_buses() -> void:
	var targets: Dictionary = {}
	for i: int in _rows.size():
		var bus: StringName = StringName(str(_rows_source[i].get("bus", "")))
		targets[bus] = float(targets.get(bus, 0.0)) + float(_rows[i]["value"])
	targets[_runtime.rain_bus] = float(targets.get(_runtime.rain_bus, 0.0))
	for bus: StringName in targets.keys():
		var offset: float = maxf(float(targets[bus]), DUCK_FLOOR_DB)
		if bus == _runtime.rain_bus:
			offset += _rain_gain_db
		var volume: float = get_base_volume_db(bus) + offset
		if _written_db.has(bus) and is_equal_approx(float(_written_db[bus]), volume):
			continue
		var index: int = AudioServer.get_bus_index(bus)
		if index >= 0:
			AudioServer.set_bus_volume_db(index, volume)
			_written_db[bus] = volume


func _find_low_pass(bus: StringName, add_if_missing: bool) -> AudioEffectLowPassFilter:
	var index: int = AudioServer.get_bus_index(bus)
	if index < 0:
		return null
	for slot: int in AudioServer.get_bus_effect_count(index):
		var effect: AudioEffectLowPassFilter = (
			AudioServer.get_bus_effect(index, slot) as AudioEffectLowPassFilter
		)
		if effect != null:
			return effect
	if not add_if_missing:
		return null
	var filter: AudioEffectLowPassFilter = AudioEffectLowPassFilter.new()
	filter.cutoff_hz = OPEN_CUTOFF_HZ
	AudioServer.add_bus_effect(index, filter, 0)
	return filter


func _set_cutoff(bus: StringName, add_if_missing: bool, cutoff_hz: float) -> void:
	var filter: AudioEffectLowPassFilter = _find_low_pass(bus, add_if_missing)
	if filter != null:
		filter.cutoff_hz = cutoff_hz


func _read_cutoff(bus: StringName, add_if_missing: bool, default_hz: float) -> float:
	var filter: AudioEffectLowPassFilter = _find_low_pass(bus, add_if_missing)
	return filter.cutoff_hz if filter != null else default_hz


func _set_hidden_spot(spot: HidingSpotBase) -> void:
	if _hidden_spot != null and is_instance_valid(_hidden_spot):
		if _hidden_spot.tear_started.is_connected(_on_tear_started):
			_hidden_spot.tear_started.disconnect(_on_tear_started)
	_hidden_spot = spot
	_torn = false
	if spot != null and not spot.tear_started.is_connected(_on_tear_started):
		spot.tear_started.connect(_on_tear_started)


func _on_hiding_entered(spot: HidingSpotBase) -> void:
	_set_hidden_spot(spot)


func _on_hiding_exited(_spot: HidingSpotBase) -> void:
	_set_hidden_spot(null)


func _on_tear_started() -> void:
	_torn = true


func _on_cue_fired(cue_id: StringName) -> void:
	_on_trigger("cue:" + String(cue_id))


func _on_sound_played(
	group: StringName, _clip: SfxClip, _position: Vector3, _loudness: float
) -> void:
	_on_trigger("sound:" + String(group))
