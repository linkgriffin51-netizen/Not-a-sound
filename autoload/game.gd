extends Node
## Game state, progress flags, menace, objectives, cues and the win / lose flow (tech.md 3.4).
## Autoload `Game`. process_mode ALWAYS; Controls.enabled follows (state == playing).

signal state_changed(state: StringName, previous: StringName)
signal title_requested  # go_to_title(): Main must load the level in title mode
signal run_requested  # start_run(): Main must (re)load the level
signal run_started  # begin_play(): state is `playing`, clock at 0
signal flag_changed(flag: StringName, value: Variant)
signal menace_changed(level: int)
signal objective_changed(objective_id: StringName, text: String)
signal thought_shown(thought_id: StringName, text: String)
signal tutorial_requested(tutorial_id: StringName, text: String)
signal note_opened(note_id: StringName, text: String)
signal note_closed(note_id: StringName)
signal cue_fired(cue_id: StringName)
signal player_died(cause: StringName)
signal player_escaped(run_time_s: float)
signal player_registered(player: PlayerBase)
signal stalker_registered(stalker: StalkerBase)
signal stalker_state_changed(state: StringName, previous: StringName)  # mirror of the registered stalker

const BOARDS_AT_START: int = 3
const MAX_MENACE: int = 3
## Seconds after begin_play() before the flashlight tutorial is asked for.
const FLASHLIGHT_TUTORIAL_DELAY_S: float = 4.0

var state: StringName = Ids.STATE_TITLE
var menace: int = 0
var run_time_s: float = 0.0  # advances only in `playing`
var player: PlayerBase = null
var stalker: StalkerBase = null
var death_cause: StringName = &""
var current_objective: StringName = &""

var _flags: Dictionary = {}
var _tutorials_shown: Dictionary = {}  # tutorial id -> true, once per app launch
var _open_note_id: StringName = &""
var _run_serial: int = 0  # invalidates timers of an earlier run


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Inventory.item_added.connect(_on_item_added)
	Controls.action_pressed.connect(_on_action_pressed)
	_flags[Ids.FLAG_BOARDS_LEFT] = BOARDS_AT_START
	Controls.enabled = state == Ids.STATE_PLAYING


func _physics_process(delta: float) -> void:
	if state == Ids.STATE_PLAYING:
		run_time_s += delta


func go_to_title() -> void:
	_run_serial += 1
	get_tree().paused = false
	_set_state(Ids.STATE_TITLE)
	title_requested.emit()


func start_run() -> void:
	_run_serial += 1
	get_tree().paused = false
	Inventory.reset()
	_flags.clear()
	_flags[Ids.FLAG_BOARDS_LEFT] = BOARDS_AT_START
	menace = 0
	menace_changed.emit(menace)
	run_time_s = 0.0
	death_cause = &""
	current_objective = &""
	_open_note_id = &""
	NoiseBus.clear()
	run_requested.emit()


## Called once the level is ready: state `playing`, run_started, the first objective and tutorials.
func begin_play() -> void:
	run_time_s = 0.0
	_set_state(Ids.STATE_PLAYING)
	run_started.emit()
	show_objective(&"obj_start")
	request_tutorial(Ids.TUT_MOVE)
	request_tutorial(Ids.TUT_LOOK)
	var timer: SceneTreeTimer = get_tree().create_timer(FLASHLIGHT_TUTORIAL_DELAY_S, false, true)
	timer.timeout.connect(_on_flashlight_tutorial_due.bind(_run_serial))


func pause() -> void:
	if state != Ids.STATE_PLAYING:
		return
	get_tree().paused = true
	_set_state(Ids.STATE_PAUSED)


func resume() -> void:
	if state != Ids.STATE_PAUSED:
		return
	get_tree().paused = false
	_set_state(Ids.STATE_PLAYING)


func open_note(note_id: StringName) -> void:
	if state != Ids.STATE_PLAYING:
		return
	get_tree().paused = true
	_open_note_id = note_id
	_set_state(Ids.STATE_READING)
	Inventory.add_item(note_id)
	note_opened.emit(note_id, GameText.get_text(GameText.NOTES, note_id))


func close_note() -> void:
	if state != Ids.STATE_READING:
		return
	var note_id: StringName = _open_note_id
	_open_note_id = &""
	get_tree().paused = false
	_set_state(Ids.STATE_PLAYING)
	note_closed.emit(note_id)
	if note_id == Ids.ITEM_NOTE_01:
		request_tutorial(Ids.TUT_CROUCH)
	elif note_id == Ids.ITEM_NOTE_02:
		show_objective(&"obj_chain")


func kill_player(cause: StringName) -> void:
	if state != Ids.STATE_PLAYING:
		return
	death_cause = cause
	_set_state(Ids.STATE_DEAD)
	player_died.emit(cause)


func escape() -> void:
	if state != Ids.STATE_PLAYING:
		return
	_set_state(Ids.STATE_ESCAPED)
	player_escaped.emit(run_time_s)


func is_playing() -> bool:
	return state == Ids.STATE_PLAYING


func set_flag(flag: StringName, value: Variant = true) -> void:
	if _flags.has(flag):
		var old: Variant = _flags[flag]
		if typeof(old) == typeof(value) and old == value:
			return
	_flags[flag] = value
	flag_changed.emit(flag, value)
	if flag == Ids.FLAG_BOARDS_LEFT and int(value) < BOARDS_AT_START:
		set_menace(3)


func get_flag(flag: StringName, default_value: Variant = false) -> Variant:
	return _flags.get(flag, default_value)


## Only ever raises (and never above 3).
func set_menace(level: int) -> void:
	var value: int = mini(level, MAX_MENACE)
	if value <= menace:
		return
	menace = value
	menace_changed.emit(menace)


func show_objective(objective_id: StringName) -> void:
	current_objective = objective_id
	objective_changed.emit(objective_id, GameText.get_text(GameText.OBJECTIVES, objective_id))


func show_thought(thought_id: StringName) -> void:
	thought_shown.emit(thought_id, GameText.get_text(GameText.THOUGHTS, thought_id))


## Emits once per app launch per id.
func request_tutorial(tutorial_id: StringName) -> void:
	if _tutorials_shown.has(tutorial_id):
		return
	_tutorials_shown[tutorial_id] = true
	tutorial_requested.emit(tutorial_id, GameText.get_text(GameText.TUTORIALS, tutorial_id))


func cue(cue_id: StringName) -> void:
	cue_fired.emit(cue_id)


func register_player(p: PlayerBase) -> void:
	player = p
	player_registered.emit(p)


func register_stalker(s: StalkerBase) -> void:
	if stalker != null and is_instance_valid(stalker) and stalker != s:
		_disconnect_stalker(stalker)
	stalker = s
	if not s.state_changed.is_connected(_on_stalker_state_changed):
		s.state_changed.connect(_on_stalker_state_changed)
	stalker_registered.emit(s)


func unregister_player(p: PlayerBase) -> void:
	if player == p:
		player = null


func unregister_stalker(s: StalkerBase) -> void:
	_disconnect_stalker(s)
	if stalker == s:
		stalker = null


func _set_state(new_state: StringName) -> void:
	var previous: StringName = state
	state = new_state
	Controls.enabled = state == Ids.STATE_PLAYING
	if previous != new_state:
		state_changed.emit(new_state, previous)


func _disconnect_stalker(s: StalkerBase) -> void:
	if (
		s != null
		and is_instance_valid(s)
		and s.state_changed.is_connected(_on_stalker_state_changed)
	):
		s.state_changed.disconnect(_on_stalker_state_changed)


func _on_stalker_state_changed(new_state: StringName, previous: StringName) -> void:
	stalker_state_changed.emit(new_state, previous)


func _on_flashlight_tutorial_due(serial: int) -> void:
	if serial == _run_serial and (state == Ids.STATE_PLAYING or state == Ids.STATE_READING):
		request_tutorial(Ids.TUT_FLASHLIGHT)


func _on_action_pressed(action: StringName) -> void:
	if action == Ids.ACT_PAUSE:
		pause()


func _on_item_added(item_id: StringName, _amount: int) -> void:
	match item_id:
		Ids.ITEM_PISTOL:
			set_flag(Ids.FLAG_HAS_PISTOL, true)
			request_tutorial(Ids.TUT_PISTOL)
		Ids.ITEM_KEY_FRONT_DOOR:
			set_flag(Ids.FLAG_HAS_KEY_FRONT_DOOR, true)
			_on_exit_item_taken()
		Ids.ITEM_CROWBAR:
			set_flag(Ids.FLAG_HAS_CROWBAR, true)
			_on_exit_item_taken()


## First of key_front_door / crowbar raises menace to 2; then the objective of brief 2.5.
func _on_exit_item_taken() -> void:
	set_menace(2)
	var has_key: bool = Inventory.has_item(Ids.ITEM_KEY_FRONT_DOOR)
	var has_crowbar: bool = Inventory.has_item(Ids.ITEM_CROWBAR)
	if has_key and has_crowbar:
		show_objective(&"obj_exit")
	elif has_key:
		show_objective(&"obj_need_crowbar")
	else:
		show_objective(&"obj_need_key")
