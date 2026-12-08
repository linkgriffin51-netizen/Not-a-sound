class_name AudioDirector
extends Node
## Reacts to Game / Level / player / stalker signals and owns the mixer, the room layers, the tension
## layer, the heartbeat and the thunder (tech.md 4.3, 4.6, 4.8). It also runs the game-state
## transitions of sound.md 9.5 and 7.3: the pause rule, leaving a run, the sash at run start, the death
## cut with its silence and drone, and the escape. Its own timers are game time (they stand still
## while the tree is paused).

const TAG_DEATH_DRONE: StringName = &"death_drone"

@export var sfx_death_drone: StringName = &"death_drone"
@export var death_drone_fade_in_s: float = 1.5
## The death drone fades out over this when a run starts or the title loads (sound.md 9.5).
@export var death_drone_fade_out_s: float = 0.5
@export var sfx_escape_creak: StringName = &"escape_door_creak"
## The sash dropping shut behind the player, played 0.3 s after run_started (sound.md 9.5).
@export var sfx_sash_drop: StringName = &"door_slam"
@export var sash_drop_db: float = -6.0
@export var sash_drop_pitch: float = 1.3
@export var sfx_sash_rattle: StringName = &"window_rattle"
@export var sash_rattle_db: float = 0.0
@export var sash_delay_s: float = 0.3
@export var sash_point_id: StringName = &"window_utility"
## Voices on World and Body fade over this when a run or the title is requested (sound.md 9.5).
@export var leave_fade_s: float = 0.3
## The buses (and everything that sends into them) faded when leaving a run (sound.md 9.5).
@export var leave_buses: Array[StringName] = [&"World", &"Body"]

var runtime: AudioRuntime = null

var _jobs: Array[Dictionary] = []  # { "left": float, "call": Callable, "serial": int }
var _serial: int = 0  # invalidates the jobs of an earlier run
var _death_drone: int = -1
var _in_s2: bool = false
var _cue_times: Dictionary = {}  # cue id -> Game.run_time_s when it last fired

@onready var mixer: BusMixer = $Mixer
@onready var ambience: AmbienceLayers = $Ambience
@onready var tension: TensionLayer = $Tension
@onready var heartbeat: Heartbeat = $Heartbeat
@onready var thunder: Thunder = $Thunder


## Called by AudioRuntime._ready (after every child is ready).
func setup(backend: AudioRuntime) -> void:
	runtime = backend
	Game.state_changed.connect(_on_state_changed)
	Game.run_requested.connect(_on_leave)
	Game.title_requested.connect(_on_leave)
	Game.run_started.connect(_on_run_started)
	Game.player_died.connect(_on_player_died)
	Game.player_escaped.connect(_on_player_escaped)
	Game.cue_fired.connect(_on_cue_fired)
	for part: Node in [mixer, ambience, tension, heartbeat, thunder]:
		part.call(&"setup", backend, self)


func _physics_process(delta: float) -> void:
	if get_tree().paused or _jobs.is_empty():
		return
	var due: Array[Callable] = []
	for job: Dictionary in _jobs:
		job["left"] = float(job["left"]) - delta
		if float(job["left"]) <= 0.0 and int(job["serial"]) == _serial:
			due.append(job["call"] as Callable)
	_jobs = _jobs.filter(func(job: Dictionary) -> bool: return float(job["left"]) > 0.0)
	_jobs = _jobs.filter(func(job: Dictionary) -> bool: return int(job["serial"]) == _serial)
	for call: Callable in due:
		call.call()


## True between cues s2_started and s2_emerged (the S2 silence).
func is_in_s2() -> bool:
	return _in_s2


## Game seconds since `cue_id` last fired in this run; INF if it has not.
func seconds_since_cue(cue_id: StringName) -> float:
	if not _cue_times.has(cue_id):
		return INF
	return Game.run_time_s - float(_cue_times[cue_id])


## Player and stalker are both on the cellar level (no settling, no thunder: sound.md 8.4).
func both_on_cellar_level() -> bool:
	var player: PlayerBase = Game.player
	var stalker: StalkerBase = Game.stalker
	if not _valid(player) or not _valid(stalker):
		return false
	return (
		Level.floor_at(player.get_feet_position()) < 0
		and Level.floor_at(stalker.global_position) < 0
	)


## The current death drone voice, or -1.
func get_death_drone_handle() -> int:
	return _death_drone if Sfx.is_playing(_death_drone) else -1


## Runs `call` after `delay_s` game seconds, unless a run or the title is requested before that.
func schedule(delay_s: float, call: Callable) -> void:
	_jobs.append({"left": delay_s, "call": call, "serial": _serial})


func _valid(node: Node3D) -> bool:
	return node != null and is_instance_valid(node) and node.is_inside_tree()


## The pause rule (tech.md 4.3): Loops2D keeps playing in `reading`, is paused in `paused` only.
func _on_state_changed(state: StringName, previous: StringName) -> void:
	if state == Ids.STATE_PAUSED or previous == Ids.STATE_PAUSED:
		runtime.set_pool_paused(&"Loops2D", state == Ids.STATE_PAUSED)
	mixer.on_state_changed(state)


## run_requested / title_requested (sound.md 9.5): World and Body voices fade over 0.3 s, the death
## drone over 0.5 s, ducks released, rain reset, the gate opens. The room beds keep playing.
func _on_leave() -> void:
	_serial += 1
	_jobs.clear()
	_in_s2 = false
	_cue_times.clear()
	runtime.set_gate(AudioRuntime.Gate.OPEN)
	runtime.set_pool_paused(&"Loops2D", false)
	runtime.fade_out_where(leave_fade_s, _is_leave_voice)
	if _death_drone > 0:
		Sfx.stop(_death_drone, death_drone_fade_out_s)
	_death_drone = -1
	mixer.reset()
	tension.reset(leave_fade_s)
	heartbeat.reset()
	thunder.reset()
	ambience.reset_run()


func _is_leave_voice(voice: SfxVoice) -> bool:
	if voice.tag != &"":
		return false
	for bus: StringName in leave_buses:
		if runtime.bus_routes_to(voice.bus, bus):
			return true
	return false


func _on_run_started() -> void:
	ambience.on_run_started()
	thunder.on_run_started()
	schedule(sash_delay_s, _play_sash)


func _play_sash() -> void:
	var point: Node3D = Level.get_by_id(sash_point_id) as Node3D
	if point == null or not point.is_inside_tree():
		return
	Sfx.play(sfx_sash_drop, point.global_position, sash_drop_db, sash_drop_pitch)
	Sfx.play(sfx_sash_rattle, point.global_position, sash_rattle_db)


func _on_player_died(_cause: StringName) -> void:
	schedule(Balance.DEATH_CUT_S, _death_cut)


## sound.md 7.3: at DEATH_CUT_S every voice stops, director layers included, and the gate closes.
func _death_cut() -> void:
	if Game.state != Ids.STATE_DEAD:
		return
	runtime.stop_all_voices(0.0)
	runtime.set_gate(AudioRuntime.Gate.CLOSED)
	ambience.forget_all()
	tension.silence(0.0)
	heartbeat.reset()
	_death_drone = -1
	schedule(Balance.DEATH_SILENCE_S, _start_death_drone)


func _start_death_drone() -> void:
	if Game.state != Ids.STATE_DEAD:
		return
	runtime.set_gate(AudioRuntime.Gate.END_STATE)
	_death_drone = Sfx.play_loop(sfx_death_drone, Sfx.NO_POSITION, death_drone_fade_in_s)
	runtime.tag_voice(_death_drone, TAG_DEATH_DRONE)


## sound.md 9.5: only the end-state buses may start; every other voice, the tension layers and the
## room layers not in escape_layers fade over ESCAPE_FADE_S; the named layers glide to their dB.
func _on_player_escaped(_run_time_s: float) -> void:
	runtime.set_gate(AudioRuntime.Gate.END_STATE)
	var fade: float = Balance.ESCAPE_FADE_S
	var keep: Array[int] = ambience.escape(runtime.escape_layers, fade)
	var spared: Array[StringName] = runtime.unpaused_buses
	runtime.fade_out_where(
		fade,
		func(voice: SfxVoice) -> bool:
			return not keep.has(voice.handle) and not spared.has(voice.bus)
	)
	tension.silence(fade)
	heartbeat.reset()
	mixer.on_escape(fade)
	schedule(Balance.ESCAPE_DOOR_CREAK_S, _play_escape_creak)


func _play_escape_creak() -> void:
	if Game.state == Ids.STATE_ESCAPED:
		Sfx.play(sfx_escape_creak)


func _on_cue_fired(cue_id: StringName) -> void:
	_cue_times[cue_id] = Game.run_time_s
	if cue_id == Ids.CUE_S2_STARTED:
		_in_s2 = true
	elif cue_id == Ids.CUE_S2_EMERGED:
		_in_s2 = false
