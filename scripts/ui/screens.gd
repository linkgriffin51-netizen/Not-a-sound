class_name Screens
extends Control
## Screen switching by Game.state (tech.md 5.8, brief 9.4, level_art B6.4): title, pause, options,
## note, death and escape panels, and one true-black cover. The cover goes up on title_requested /
## run_requested and fades out on run_started or once the title view is loaded; it does the hard cut
## at Balance.DEATH_CUT_S and the Balance.ESCAPE_FADE_S fade. No shader is involved.

## Fades through black between screens (level_art B6.4).
@export var transition_s: float = 0.5
## The title waits for the level to be ready at most this long before its cover fades anyway.
@export var title_cover_max_s: float = 5.0
@export var sfx_tap: StringName = &"ui_tap"
## PAUSE pressed (pause screen opens): ui_tap at pitch 0.8 (sound.md 11).
@export var pause_open_pitch: float = 0.8

var _cover_alpha: float = 1.0
var _cover_target: float = 1.0
var _cover_rate: float = 0.0
var _title_waiting: bool = false
var _title_wait_s: float = 0.0
var _saw_level_clear: bool = false
var _death_t: float = -1.0
var _escape_t: float = -1.0
var _options_return: Control = null

@onready var title: TitleScreen = $Title
@onready var pause_screen: PauseScreen = $Pause
@onready var options: OptionsPanel = $Options
@onready var note: NoteScreen = $Note
@onready var death: DeathScreen = $Death
@onready var escape_screen: EscapeScreen = $Escape
@onready var cover: ColorRect = $Cover


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Game.state_changed.connect(_on_state_changed)
	Game.title_requested.connect(_on_title_requested)
	Game.run_requested.connect(_on_run_requested)
	Game.run_started.connect(_on_run_started)
	Game.note_opened.connect(_on_note_opened)
	Game.player_died.connect(_on_player_died)
	Game.player_escaped.connect(_on_player_escaped)
	Level.level_cleared.connect(_on_level_cleared)
	title.options_requested.connect(_open_options.bind(title))
	pause_screen.options_requested.connect(_open_options.bind(pause_screen))
	options.closed.connect(_on_options_closed)
	_show_panel(null)
	if Game.state == Ids.STATE_TITLE:
		_on_title_requested()
	else:
		_on_state_changed(Game.state, Game.state)
		set_cover(0.0)


func _process(delta: float) -> void:
	_cover_alpha = move_toward(_cover_alpha, _cover_target, _cover_rate * delta)
	_apply_cover()
	if _title_waiting:
		_title_wait_s += delta
		var loaded: bool = (
			(_saw_level_clear and Level.is_ready)
			or not ResourceLoader.exists(Main.LEVEL_SCENE)
			or _title_wait_s >= title_cover_max_s
		)
		if loaded:
			_title_waiting = false
			fade_cover(0.0, transition_s)
	if _death_t >= 0.0:
		_advance_death(delta)
	if _escape_t >= 0.0:
		_advance_escape(delta)


## Sets the black cover at once (0 = clear, 1 = opaque).
func set_cover(alpha: float) -> void:
	_cover_alpha = clampf(alpha, 0.0, 1.0)
	_cover_target = _cover_alpha
	_cover_rate = 0.0
	_apply_cover()


## Fades the black cover to `alpha` over `seconds`.
func fade_cover(alpha: float, seconds: float) -> void:
	_cover_target = clampf(alpha, 0.0, 1.0)
	if seconds <= 0.0:
		set_cover(_cover_target)
		return
	_cover_rate = 1.0 / seconds


func get_cover_alpha() -> float:
	return _cover_alpha if cover.visible else 0.0


## The panel on screen now, or null.
func get_active_panel() -> Control:
	for panel: Control in _panels():
		if panel.visible:
			return panel
	return null


func _panels() -> Array[Control]:
	return [title, pause_screen, options, note, death, escape_screen]


func _show_panel(panel: Control) -> void:
	for p: Control in _panels():
		p.visible = p == panel


func _apply_cover() -> void:
	cover.color = Color(0.0, 0.0, 0.0, _cover_alpha)
	cover.visible = _cover_alpha > 0.0
	cover.mouse_filter = (
		Control.MOUSE_FILTER_STOP if _cover_alpha > 0.5 else Control.MOUSE_FILTER_IGNORE
	)


func _advance_death(delta: float) -> void:
	var before: float = _death_t
	_death_t += delta
	if before < Balance.DEATH_CUT_S and _death_t >= Balance.DEATH_CUT_S:
		set_cover(1.0)
		_show_panel(death)
	var black_end: float = Balance.DEATH_CUT_S + Balance.DEATH_SILENCE_S
	if before < black_end and _death_t >= black_end:
		# The death panel is true black itself; its line now fades in over it.
		set_cover(0.0)
		_death_t = -1.0


func _advance_escape(delta: float) -> void:
	var before: float = _escape_t
	_escape_t += delta
	if before < Balance.ESCAPE_FADE_S and _escape_t >= Balance.ESCAPE_FADE_S:
		_show_panel(escape_screen)
		set_cover(0.0)
		_escape_t = -1.0


func _open_options(from: Control) -> void:
	_options_return = from
	# Options keep the backdrop of the screen they came from: the pause screen's 70 % Ink over the
	# frozen frame, the title's 30 % wash over the title view (level_art B6.4).
	var shade: ColorRect = options.get_node(^"Shade") as ColorRect
	var backdrop: ColorRect = from.get_node_or_null(^"Shade") as ColorRect
	if backdrop == null:
		backdrop = from.get_node_or_null(^"Wash") as ColorRect
	if shade != null and backdrop != null:
		shade.color = backdrop.color
	_show_panel(options)
	options.open()


func _on_options_closed() -> void:
	var back: Control = _options_return
	_options_return = null
	if back == title and Game.state == Ids.STATE_TITLE:
		_show_panel(title)
	elif back == pause_screen and Game.state == Ids.STATE_PAUSED:
		_show_panel(pause_screen)
		pause_screen.open()
	else:
		_show_panel(null)


func _on_state_changed(state: StringName, previous: StringName) -> void:
	match state:
		Ids.STATE_TITLE:
			_show_panel(title)
			title.open()
		Ids.STATE_PLAYING:
			_show_panel(null)
		Ids.STATE_PAUSED:
			_show_panel(pause_screen)
			pause_screen.open()
			if previous == Ids.STATE_PLAYING:
				Sfx.play(sfx_tap, Sfx.NO_POSITION, 0.0, pause_open_pitch)


func _on_title_requested() -> void:
	_reset_endings()
	set_cover(1.0)
	_title_waiting = true
	_title_wait_s = 0.0
	_saw_level_clear = false
	_show_panel(title)
	title.open()


func _on_run_requested() -> void:
	_reset_endings()
	_title_waiting = false
	set_cover(1.0)
	_show_panel(null)


func _on_run_started() -> void:
	_title_waiting = false
	_show_panel(null)
	fade_cover(0.0, transition_s)


func _on_level_cleared() -> void:
	_saw_level_clear = true


func _on_note_opened(note_id: StringName, text: String) -> void:
	_show_panel(note)
	note.open(note_id, text)


func _on_player_died(cause: StringName) -> void:
	_escape_t = -1.0
	_death_t = 0.0
	death.begin(cause, Game.run_time_s)


func _on_player_escaped(run_time_s: float) -> void:
	_death_t = -1.0
	_escape_t = 0.0
	escape_screen.begin(run_time_s)
	fade_cover(1.0, Balance.ESCAPE_FADE_S)


func _reset_endings() -> void:
	_death_t = -1.0
	_escape_t = -1.0
	death.reset()
	escape_screen.reset()
