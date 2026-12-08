class_name StalkerBase
extends CharacterBody3D
## Stalker contract (tech.md 3.9). Registers with Game in _ready (subclasses that override _ready /
## _exit_tree must call super()). Base: state `dormant`; set_state / force_state store and emit.

signal state_changed(state: StringName, previous: StringName)
signal sub_step_changed(sub_step: StringName)  # &"", listen, inspect
signal heard_noise(event: NoiseEvent, perceived: float)
signal noticed_player(cause: StringName)
signal was_hit(hit_number: int)

## Height of its head above its origin (metres).
const HEAD_HEIGHT_M: float = 1.85
## Heights of the aim points above its feet (metres).
const AIM_HEIGHTS_M: Array[float] = [0.5, 1.0, 1.5, 1.9]
## States in which it does not react to noise (brief 6.2) and cannot hurt the player.
const DEAF_STATES: Array[StringName] = [&"dormant", &"breakout", &"stagger", &"retreat"]
const HARMLESS_STATES: Array[StringName] = [&"dormant", &"breakout", &"stagger", &"retreat"]
## States in which a hit has no effect (brief 6.6).
const HIT_IMMUNE_STATES: Array[StringName] = [&"dormant", &"breakout", &"stagger", &"retreat"]

## Menace-3 patrol: ordered point ids, walked end to end and back (brief 6.5). Set by the level from
## level_art A6.2.
@export var horseshoe_points: Array[StringName] = []
## S6 way in; reversed = way out.
@export var s6_waypoints: Array[StringName] = [
	&"stair_top_point", &"stair_foot_point", &"nest_route_a", &"nest_point"
]

var _state: StringName = Ids.STALKER_DORMANT
var _sub_step: StringName = &""
var _hits: int = 0
var _inspected_spot: HidingSpotBase = null
var _forced_data: Dictionary = {}


func _ready() -> void:
	Game.register_stalker(self)


func _exit_tree() -> void:
	Game.unregister_stalker(self)


func get_state() -> StringName:
	return _state


func set_state(new_state: StringName) -> void:
	if new_state == _state:
		return
	var previous: StringName = _state
	_state = new_state
	if _sub_step != &"":
		_sub_step = &""
		sub_step_changed.emit(_sub_step)
	state_changed.emit(new_state, previous)


func get_sub_step() -> StringName:
	return _sub_step


func get_head_position() -> Vector3:
	return global_position + Vector3.UP * HEAD_HEIGHT_M


## Unit, horizontal: the way its face looks (-Z).
func get_facing() -> Vector3:
	var facing: Vector3 = -global_basis.z
	facing.y = 0.0
	if facing.length_squared() < 0.000001:
		return Vector3.FORWARD
	return facing.normalized()


## Global points on its body (feet + 0.5, 1.0, 1.5, 1.9 m).
func get_aim_points() -> PackedVector3Array:
	var points: PackedVector3Array = PackedVector3Array()
	for height: float in AIM_HEIGHTS_M:
		points.append(global_position + Vector3.UP * height)
	return points


## True if the hit had an effect (brief 6.6). Base: counts and emits was_hit unless the state is
## dormant, breakout, stagger or retreat.
@warning_ignore("unused_parameter")
# gdlint:ignore = unused-argument
func apply_hit(from_position: Vector3) -> bool:
	if HIT_IMMUNE_STATES.has(_state):
		return false
	_hits += 1
	was_hit.emit(_hits)
	return true


func is_deaf() -> bool:
	return DEAF_STATES.has(_state)


func is_harmless() -> bool:
	return HARMLESS_STATES.has(_state)


## Spot it is inspecting, or null.
func get_inspected_spot() -> HidingSpotBase:
	if _inspected_spot != null and not is_instance_valid(_inspected_spot):
		_inspected_spot = null
	return _inspected_spot


## Tests / debug start. Data keys: target (Vector3), spot (HidingSpotBase), duration (float).
## Base: stores the data and sets the state.
func force_state(new_state: StringName, data: Dictionary = {}) -> void:
	_forced_data = data.duplicate()
	set_state(new_state)
