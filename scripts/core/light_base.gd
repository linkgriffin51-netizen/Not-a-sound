class_name LightBase
extends Interactable
## Light contract (tech.md 3.9): one entity per brief id light_<room>; the switch owns the state.
## Default: switch_to / burst change state at once and notify Level; start_dying waits delay_s
## (pausable) then bursts; get_brightness is 1.0 when on (x the dip ratio during a dip), else 0.

signal state_changed(state: StringName, previous: StringName)

@export_enum("off", "on") var initial_state: String = "off"

var _state: StringName = Ids.LIGHT_OFF
var _dying: bool = false
var _dip_ratio: float = 1.0
var _dip_serial: int = 0
var _dying_serial: int = 0


func _ready() -> void:
	_state = StringName(initial_state)
	super()


## off / on / burst.
func get_state() -> StringName:
	return _state


func is_on() -> bool:
	return _state == Ids.LIGHT_ON


## No effect once burst; calls Level.notify_light_state.
@warning_ignore("unused_parameter")
# gdlint:ignore = unused-argument
func switch_to(on: bool, by: Node3D = null) -> void:
	if _state == Ids.LIGHT_BURST:
		return
	if not on:
		_dying = false
		_dying_serial += 1
	_change_state(Ids.LIGHT_ON if on else Ids.LIGHT_OFF)


## Flicker, then burst(); ignored if not on or already dying.
func start_dying(delay_s: float = 1.5) -> void:
	if not is_on() or _dying:
		return
	_dying = true
	_dying_serial += 1
	if delay_s <= 0.0 or not is_inside_tree():
		burst()
		return
	var timer: SceneTreeTimer = get_tree().create_timer(delay_s, false, true)
	timer.timeout.connect(_on_dying_done.bind(_dying_serial))


func is_dying() -> bool:
	return _dying


func burst() -> void:
	if _state == Ids.LIGHT_BURST:
		return
	_dying = false
	_dying_serial += 1
	_dip_ratio = 1.0
	_change_state(Ids.LIGHT_BURST)


## Cosmetic: output x ratio for duration_s (S1: 0.8, 0.15). Pausable.
func dip(ratio: float, duration_s: float) -> void:
	_dip_ratio = clampf(ratio, 0.0, 1.0)
	_dip_serial += 1
	if duration_s <= 0.0 or not is_inside_tree():
		_dip_ratio = 1.0
		return
	var timer: SceneTreeTimer = get_tree().create_timer(duration_s, false, true)
	timer.timeout.connect(_on_dip_done.bind(_dip_serial))


## 0 when off / burst, 1 when on and steady; follows dips (subclasses add flicker and flutter).
func get_brightness() -> float:
	if not is_on():
		return 0.0
	return _dip_ratio


## Base: own global position.
func get_bulb_position() -> Vector3:
	return global_position


func _change_state(new_state: StringName) -> void:
	if new_state == _state:
		return
	var previous: StringName = _state
	_state = new_state
	state_changed.emit(new_state, previous)
	Level.notify_light_state(self)


func _on_dying_done(serial: int) -> void:
	if serial == _dying_serial and _dying:
		burst()


func _on_dip_done(serial: int) -> void:
	if serial == _dip_serial:
		_dip_ratio = 1.0
