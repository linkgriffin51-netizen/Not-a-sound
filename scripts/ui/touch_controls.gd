class_name TouchControls
extends Control
## Multi-touch router (tech.md 5.8, brief 9.2): the only writer of Controls besides the keyboard
## fallback. Each finger gets one role when it lands - a shown TouchButton under it, else the stick in
## the left zone, else look - and keeps it until it lifts. Mouse events are ignored (a desktop click
## reaches here as an emulated touch). Also lays the buttons out for the canvas and the safe area, and
## applies the visibility rules of brief 9.2.

const ROLE_BUTTON: int = 0
const ROLE_STICK: int = 1
const ROLE_LOOK: int = 2

## A finger that landed on a button feeds look once it is this far from its landing point; the first
## look_steal_px are thrown away.
@export var look_steal_px: float = 40.0
## Actions cancelled (not released) when their touch turned into a look and lifted within
## Balance.TAP_MAX_S of landing.
@export var flick_cancel_actions: Array[StringName] = [&"interact"]
## Left zone on the reference canvas: x 0 - 768 (plus the left safe-area extra), bottom 810 px.
@export var stick_zone_width_px: float = 768.0
@export var stick_zone_height_px: float = 810.0
## Safe-area insets (brief 9.2): extra = clamp(inset, 72, 170) - 72 at the sides, max(inset, 48) - 48
## at the top.
@export var min_side_inset_px: float = 72.0
@export var max_side_inset_px: float = 170.0
@export var min_top_inset_px: float = 48.0
## RELOAD shows only while the magazine holds fewer rounds than this (brief 5.4: 4).
@export var magazine_size: int = 4
## FIRE's ring turns Accent red for dry_fire_flash_s when this group plays (level_art B6.3).
@export var dry_fire_group: StringName = &"pistol_dry"
@export var dry_fire_flash_s: float = 0.1
## INTERACT icon by the target's interactable_type (level_art B6.3); anything else: hand.
@export var icon_hand: Texture2D = preload("res://assets/ui/icons/ui_icon_hand.png")
@export var icon_door: Texture2D = preload("res://assets/ui/icons/ui_icon_door.png")
@export var icon_page: Texture2D = preload("res://assets/ui/icons/ui_icon_page.png")
@export var icon_hide: Texture2D = preload("res://assets/ui/icons/ui_icon_hide.png")
@export
var door_types: Array[StringName] = [&"door", &"drawer", &"cabinet", &"front_door", &"cellar_door"]
@export var page_types: Array[StringName] = [&"note", &"inspect"]
@export var hide_types: Array[StringName] = [&"hiding_spot"]
## Prompt ids (GameText.PROMPTS) that show the open hand whatever the type (level_art B6.3: pickups,
## switches, smash, pry, unlock) - so the front door shows the hand while it is pried or unlocked.
@export var hand_prompts: Array[StringName] = [
	&"take", &"smash", &"pry", &"unlock", &"switch", &"carry_full"
]

## The player's interaction target; set by the HUD from PlayerBase.interaction_target_changed.
var interaction_target: Interactable = null
var extra_left: float = 0.0
var extra_right: float = 0.0
var extra_top: float = 0.0

## finger index -> { role, button, start, position, age_s, stealing }
var _fingers: Dictionary = {}
var _lesson_pulse: bool = false
var _hiding: bool = false
var _canvas_size: Vector2 = Vector2(1920.0, 1080.0)

@onready var _stick: TouchStick = $Stick
@onready var _interact: TouchButton = $Interact
@onready var _fire: TouchButton = $Fire
@onready var _reload: TouchButton = $Reload
@onready var _crouch: TouchButton = $Crouch
@onready var _sprint: TouchButton = $Sprint
@onready var _flashlight: TouchButton = $Flashlight
@onready var _pistol: TouchButton = $Pistol
@onready var _pause: TouchButton = $Pause
@onready var _peek: TouchButton = $Peek
@onready var _hold_breath: TouchButton = $HoldBreath
@onready var _exit: TouchButton = $Exit


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Game.cue_fired.connect(_on_cue_fired)
	Game.state_changed.connect(_on_state_changed)
	Game.run_started.connect(_on_run_started)
	Sfx.sound_played.connect(_on_sound_played)
	get_viewport().size_changed.connect(apply_layout)
	apply_layout()
	_update_visibility()
	for button: TouchButton in get_buttons():
		button.set_shown(button.is_shown(), true)


func _process(delta: float) -> void:
	for index: int in _fingers:
		var finger: Dictionary = _fingers[index]
		finger["age_s"] = float(finger["age_s"]) + delta
	_update_visibility()


func _input(event: InputEvent) -> void:
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	if touch != null:
		if touch.pressed:
			_on_finger_down(touch.index, touch.position)
		else:
			_on_finger_up(touch.index, touch.canceled)
		return
	var drag: InputEventScreenDrag = event as InputEventScreenDrag
	if drag != null:
		_on_finger_drag(drag.index, drag.position, drag.relative)


## Every round button, in hit-test order.
func get_buttons() -> Array[TouchButton]:
	return [
		_pause,
		_interact,
		_fire,
		_reload,
		_crouch,
		_sprint,
		_flashlight,
		_pistol,
		_peek,
		_hold_breath,
		_exit,
	]


## The button bound to `action`, or null.
func get_button(action: StringName) -> TouchButton:
	for button: TouchButton in get_buttons():
		if button.action == action:
			return button
	return null


func get_stick() -> TouchStick:
	return _stick


## True while HOLD BREATH pulses (cue s3_lesson_started until s3_lesson_ended).
func is_lesson_pulsing() -> bool:
	return _lesson_pulse


## Number of fingers that currently own a role.
func get_finger_count() -> int:
	return _fingers.size()


## Device safe-area insets in canvas pixels (left, right, top); all 0 unless on a mobile OS that
## reports a safe area.
func get_device_insets() -> Vector3:
	if not OS.has_feature("mobile"):
		return Vector3.ZERO
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	if safe.size.x <= 0 or safe.size.y <= 0:
		return Vector3.ZERO
	var window_px: Vector2i = get_window().size
	var canvas: Vector2 = get_viewport_rect().size
	if window_px.x <= 0 or canvas.x <= 0.0:
		return Vector3.ZERO
	var px_per_unit: float = float(window_px.x) / canvas.x
	var left: float = float(safe.position.x) / px_per_unit
	var right: float = float(window_px.x - safe.end.x) / px_per_unit
	var top: float = float(safe.position.y) / px_per_unit
	return Vector3(maxf(left, 0.0), maxf(right, 0.0), maxf(top, 0.0))


## Lays the buttons out for the current visible canvas (recomputed on size_changed).
func apply_layout() -> void:
	apply_layout_for(get_viewport_rect().size, get_device_insets())


## Lays the buttons out for `canvas_size` with device insets (left, right, top) in canvas pixels.
func apply_layout_for(canvas_size: Vector2, insets: Vector3) -> void:
	_canvas_size = canvas_size
	extra_left = clampf(insets.x, min_side_inset_px, max_side_inset_px) - min_side_inset_px
	extra_right = clampf(insets.y, min_side_inset_px, max_side_inset_px) - min_side_inset_px
	extra_top = maxf(insets.z, min_top_inset_px) - min_top_inset_px
	for button: TouchButton in get_buttons():
		button.place(canvas_size, extra_left, extra_right, extra_top)


## True if `point` (canvas) is in the move-stick zone.
func is_in_stick_zone(point: Vector2) -> bool:
	return (
		point.x >= 0.0
		and point.x < stick_zone_width_px + extra_left
		and point.y >= _canvas_size.y - stick_zone_height_px
	)


func _on_finger_down(index: int, point: Vector2) -> void:
	if _fingers.has(index):
		_on_finger_up(index, false)
	if not Game.is_playing() or not is_visible_in_tree():
		return
	var finger: Dictionary = {
		"role": ROLE_LOOK,
		"button": null,
		"start": point,
		"position": point,
		"age_s": 0.0,
		"stealing": false,
	}
	var button: TouchButton = _button_at(point)
	if button != null:
		finger["role"] = ROLE_BUTTON
		finger["button"] = button
		button.down = true
		_fingers[index] = finger
		Controls.press(button.action)
		return
	if not _hiding and not _stick.is_active() and is_in_stick_zone(point):
		finger["role"] = ROLE_STICK
		_stick.begin(point)
		Controls.set_move(Vector2.ZERO)
	_fingers[index] = finger


func _on_finger_drag(index: int, point: Vector2, relative: Vector2) -> void:
	if not _fingers.has(index):
		return
	var finger: Dictionary = _fingers[index]
	finger["position"] = point
	match int(finger["role"]):
		ROLE_STICK:
			_stick.drag(point)
			Controls.set_move(_stick.get_stick_vector())
		ROLE_LOOK:
			Controls.add_look(relative)
		ROLE_BUTTON:
			_steal_look(finger, point, relative)


## A button touch that has travelled past look_steal_px also turns the view; the first look_steal_px
## are discarded, so the view starts from zero at that moment.
func _steal_look(finger: Dictionary, point: Vector2, relative: Vector2) -> void:
	if bool(finger["stealing"]):
		Controls.add_look(relative)
		return
	var travel: Vector2 = point - Vector2(finger["start"])
	if travel.length() <= look_steal_px:
		return
	finger["stealing"] = true
	Controls.add_look(travel - travel.normalized() * look_steal_px)


func _on_finger_up(index: int, canceled: bool) -> void:
	if not _fingers.has(index):
		return
	var finger: Dictionary = _fingers[index]
	_fingers.erase(index)
	match int(finger["role"]):
		ROLE_STICK:
			_stick.end()
			Controls.set_move(Vector2.ZERO)
		ROLE_BUTTON:
			var button: TouchButton = finger["button"]
			button.down = _button_has_other_finger(button)
			var flick: bool = (
				flick_cancel_actions.has(button.action)
				and bool(finger["stealing"])
				and float(finger["age_s"]) < Balance.TAP_MAX_S
			)
			if canceled or flick:
				Controls.cancel(button.action)
			else:
				Controls.release(button.action)


func _button_has_other_finger(button: TouchButton) -> bool:
	for index: int in _fingers:
		if _fingers[index]["button"] == button:
			return true
	return false


func _button_at(point: Vector2) -> TouchButton:
	for button: TouchButton in get_buttons():
		if button.hits(point):
			return button
	return null


## Drops every finger role (state left `playing`: Controls has already cancelled held actions; a held
## PAUSE is released here).
func _drop_fingers() -> void:
	for index: int in _fingers.keys():
		var finger: Dictionary = _fingers[index]
		if int(finger["role"]) == ROLE_BUTTON:
			var button: TouchButton = finger["button"]
			button.down = false
			Controls.release(button.action)
	_fingers.clear()
	_stick.end()
	Controls.set_move(Vector2.ZERO)


## Brief 9.2 / tech.md 5.8 visibility rules, read every frame.
func _update_visibility() -> void:
	var player: PlayerBase = Game.player
	if player != null and not is_instance_valid(player):
		player = null
	_hiding = player != null and player.is_hiding()
	var playing: bool = not _hiding
	var drawn: bool = player != null and player.get_flag(Ids.PFLAG_PISTOL_DRAWN)
	var target: Interactable = interaction_target
	# A freed target compares equal to null but is no null: test validity alone (a taken pickup).
	if not is_instance_valid(target):
		target = null
		interaction_target = null
	_interact.set_shown(playing and target != null)
	_fire.set_shown(playing and drawn)
	_reload.set_shown(
		(
			playing
			and drawn
			and player.get_magazine() < magazine_size
			and Inventory.count(Ids.ITEM_AMMO) > 0
		)
	)
	_crouch.set_shown(playing)
	_sprint.set_shown(playing)
	_flashlight.set_shown(playing)
	_pistol.set_shown(playing and Inventory.has_item(Ids.ITEM_PISTOL))
	_pause.set_shown(true)
	_peek.set_shown(_hiding)
	_hold_breath.set_shown(_hiding)
	_exit.set_shown(_hiding)
	_hold_breath.pulsing = _lesson_pulse and _hiding
	_interact.icon = _icon_for(target)
	if player != null:
		_crouch.active = player.is_crouched()
		_sprint.active = player.get_movement_state() == Ids.MOVE_SPRINT
		_flashlight.active = player.get_flag(Ids.PFLAG_FLASHLIGHT_ON)
		_pistol.active = drawn
		_peek.active = player.get_flag(Ids.PFLAG_PEEKING)
		_hold_breath.active = player.get_flag(Ids.PFLAG_HOLDING_BREATH)


func _icon_for(target: Interactable) -> Texture2D:
	if target == null:
		return icon_hand
	var prompt: String = target.get_prompt(Game.player)
	for prompt_id: StringName in hand_prompts:
		if prompt != "" and prompt == str(GameText.PROMPTS.get(prompt_id, "")):
			return icon_hand
	var kind: StringName = target.interactable_type
	if door_types.has(kind):
		return icon_door
	if page_types.has(kind):
		return icon_page
	if hide_types.has(kind):
		return icon_hide
	return icon_hand


func _on_cue_fired(cue_id: StringName) -> void:
	if cue_id == Ids.CUE_S3_LESSON_STARTED:
		_lesson_pulse = true
	elif cue_id == Ids.CUE_S3_LESSON_ENDED:
		_lesson_pulse = false


func _on_state_changed(state: StringName, _previous: StringName) -> void:
	if state != Ids.STATE_PLAYING:
		_drop_fingers()


func _on_run_started() -> void:
	_lesson_pulse = false
	_drop_fingers()


func _on_sound_played(
	group: StringName, _clip: SfxClip, _position: Vector3, _loudness: float
) -> void:
	if group == dry_fire_group:
		_fire.flash_alert(dry_fire_flash_s)
