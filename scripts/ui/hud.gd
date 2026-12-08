class_name Hud
extends Control
## HUD root (tech.md 5.8, brief 9.1). Follows Game.player (a PlayerBase, or none), forwards its
## signals to the parts, applies the anchoring of level_art B6 on every size change and the visibility
## of brief 9.1: the HUD is hidden on the title; the touch controls take touches only while playing.
## Reads only Game, Game.player, Game.stalker, Inventory, NoiseBus, Sfx, Settings and Controls.

## Game states in which the HUD is drawn (the screens cover it in the others' end phases).
@export
var visible_states: Array[StringName] = [&"playing", &"paused", &"reading", &"dead", &"escaped"]

var player: PlayerBase = null
var target: Interactable = null

@onready var hiding_overlay: HidingOverlay = $HidingOverlay
@onready var vignette: Vignette = $Vignette
@onready var reticle: Reticle = $Reticle
@onready var prompt: PromptLabel = $Prompt
@onready var status_panel: StatusPanel = $StatusPanel
@onready var text_lines: TextLines = $TextLines
@onready var touch_controls: TouchControls = $TouchControls


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_panel.touch_controls = touch_controls
	Game.player_registered.connect(_bind_player)
	Game.state_changed.connect(_on_state_changed)
	get_viewport().size_changed.connect(apply_layout)
	_bind_player(Game.player)
	_on_state_changed(Game.state, Game.state)
	apply_layout()


func _process(_delta: float) -> void:
	var current: PlayerBase = Game.player
	if current != null and not is_instance_valid(current):
		current = null
	if current != player or (player != null and not is_instance_valid(player)):
		_bind_player(current)
	if target != null and not is_instance_valid(target):
		_on_target_changed(null)
	var drawn: bool = player != null and player.get_flag(Ids.PFLAG_PISTOL_DRAWN)
	if drawn and not player.is_hiding():
		reticle.mode = Reticle.Mode.CROSS
	elif target != null:
		reticle.mode = Reticle.Mode.RING
	else:
		reticle.mode = Reticle.Mode.DOT


## Re-anchors every part for the current canvas and safe area (also on size_changed).
func apply_layout() -> void:
	touch_controls.apply_layout()
	_apply_extras()


## As apply_layout, for an explicit canvas size and device insets (left, right, top) - tests.
func apply_layout_for(canvas_size: Vector2, insets: Vector3) -> void:
	touch_controls.apply_layout_for(canvas_size, insets)
	_apply_extras()


func _apply_extras() -> void:
	var tc: TouchControls = touch_controls
	status_panel.apply_layout(tc.extra_left, tc.extra_right, tc.extra_top)
	text_lines.apply_layout(tc.extra_top)


func _bind_player(new_player: PlayerBase) -> void:
	if new_player != null and not is_instance_valid(new_player):
		new_player = null
	if player != null and is_instance_valid(player):
		_connect_player(player, false)
	player = new_player
	hiding_overlay.hide_overlay()
	reticle.hold_progress = 0.0
	var new_target: Interactable = null
	if player != null:
		_connect_player(player, true)
		new_target = player.get_interaction_target()
		if player.is_hiding():
			hiding_overlay.show_for(player.get_hiding_spot())
	prompt.player = player
	_on_target_changed(new_target)


func _connect_player(p: PlayerBase, on: bool) -> void:
	var links: Array[Array] = [
		[p.interaction_target_changed, _on_target_changed],
		[p.hold_progress_changed, _on_hold_progress_changed],
		[p.hiding_entered, _on_hiding_entered],
		[p.hiding_exited, _on_hiding_exited],
	]
	for link: Array in links:
		var sig: Signal = link[0]
		var callable: Callable = link[1]
		if on and not sig.is_connected(callable):
			sig.connect(callable)
		elif not on and sig.is_connected(callable):
			sig.disconnect(callable)


func _on_target_changed(new_target: Interactable) -> void:
	target = new_target
	touch_controls.interaction_target = new_target
	prompt.target = new_target
	if new_target == null:
		reticle.hold_progress = 0.0


func _on_hold_progress_changed(ratio: float) -> void:
	reticle.hold_progress = ratio


func _on_hiding_entered(spot: HidingSpotBase) -> void:
	hiding_overlay.show_for(spot)


func _on_hiding_exited(_spot: HidingSpotBase) -> void:
	hiding_overlay.hide_overlay()


func _on_state_changed(state: StringName, _previous: StringName) -> void:
	visible = visible_states.has(state)
	touch_controls.visible = state == Ids.STATE_PLAYING
	# The HUD is pausable: redraw now so the arcs that belong to the (now hidden) buttons go too.
	status_panel.queue_redraw()
