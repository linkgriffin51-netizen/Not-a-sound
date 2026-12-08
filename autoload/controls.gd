extends Node
## Input state for the world (tech.md 3.3). Autoload `Controls`. Touch is routed here by the HUD's
## TouchControls; tests drive it directly; a keyboard / mouse fallback for desktop testing lives here
## too (raw key checks, no InputMap). Nothing in the 3D world reads input any other way.

signal action_pressed(action: StringName)
signal action_released(action: StringName, held_s: float)
signal action_cancelled(action: StringName)

const DEAD_ZONE: float = 0.15
## Keyboard fallback: key -> action (tech.md section 1).
const KEY_ACTIONS: Dictionary = {
	KEY_E: &"interact",
	KEY_CTRL: &"fire",
	KEY_R: &"reload",
	KEY_C: &"crouch",
	KEY_SHIFT: &"sprint",
	KEY_F: &"flashlight",
	KEY_Q: &"pistol",
	KEY_ESCAPE: &"pause",
	KEY_V: &"peek",
	KEY_SPACE: &"hold_breath",
	KEY_X: &"exit_hide",
}

var enabled: bool = true:  # Game sets it: true only in state `playing`
	set = _set_enabled
var move: Vector2 = Vector2.ZERO  # x: +right, y: +forward. ZERO or unit length (speed is digital)

var _look: Vector2 = Vector2.ZERO
var _held: Dictionary = {}  # action (StringName) -> seconds held (float)
var _keys_down: Dictionary = {}  # Key -> bool, keyboard fallback edge detection
var _keyboard_moving: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _physics_process(delta: float) -> void:
	for action: StringName in _held.keys():
		_held[action] = float(_held[action]) + delta
	_poll_keyboard()


func _input(event: InputEvent) -> void:
	# Desktop fallback: hold the right mouse button and move to look. Event positions are already in
	# canvas units of the 1920-wide reference canvas.
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null and (motion.button_mask & MOUSE_BUTTON_MASK_RIGHT) != 0:
		add_look(motion.relative)


## Raw stick -1..1; applies the 15 % dead zone, normalises.
func set_move(stick: Vector2) -> void:
	if not enabled or stick.length() < DEAD_ZONE:
		move = Vector2.ZERO
	else:
		move = stick.normalized()


## Drag delta in reference pixels (1920-wide canvas units).
func add_look(delta_px: Vector2) -> void:
	if enabled:
		_look += delta_px


## Returns the accumulated look delta and clears it.
func consume_look() -> Vector2:
	var result: Vector2 = _look
	_look = Vector2.ZERO
	return result


func press(action: StringName) -> void:
	if not enabled and action != &"pause":
		return
	if _held.has(action):
		return
	_held[action] = 0.0
	action_pressed.emit(action)


func release(action: StringName) -> void:
	if not _held.has(action):
		return
	var held_s: float = float(_held[action])
	_held.erase(action)
	action_released.emit(action, held_s)


## Ends a held action as "never mind": emits action_cancelled, not action_released.
func cancel(action: StringName) -> void:
	if not _held.has(action):
		return
	_held.erase(action)
	action_cancelled.emit(action)


func is_held(action: StringName) -> bool:
	return _held.has(action)


func get_held_time(action: StringName) -> float:
	return float(_held.get(action, 0.0))


func release_all() -> void:
	for action: StringName in _held.keys():
		release(action)


func _set_enabled(value: bool) -> void:
	enabled = value
	if enabled:
		return
	move = Vector2.ZERO
	_look = Vector2.ZERO
	# Whatever was held when input was switched off never completes as a release.
	for action: StringName in _held.keys():
		if action != &"pause":
			cancel(action)


func _poll_keyboard() -> void:
	if DisplayServer.get_name() == "headless":
		return
	for key: Key in KEY_ACTIONS.keys():
		var down: bool = Input.is_physical_key_pressed(key)
		if down == bool(_keys_down.get(key, false)):
			continue
		_keys_down[key] = down
		var action: StringName = KEY_ACTIONS[key]
		if down:
			press(action)
		else:
			release(action)
	var stick: Vector2 = Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A):
		stick.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D):
		stick.x += 1.0
	if Input.is_physical_key_pressed(KEY_W):
		stick.y += 1.0
	if Input.is_physical_key_pressed(KEY_S):
		stick.y -= 1.0
	if stick != Vector2.ZERO:
		_keyboard_moving = true
		set_move(stick)
	elif _keyboard_moving:
		_keyboard_moving = false
		set_move(Vector2.ZERO)
