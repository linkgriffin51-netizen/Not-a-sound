class_name StalkerState
extends Node
## Base class of the nine stalker states (tech.md 5.7). Each state is a child node of the Brain with
## one script; the Brain calls enter / exit / tick and forwards what the senses, the locomotion and
## the world report. A state changes the state with `brain.change_state(id, data)` and must return
## at once after that call.

## The state id this node stands for (one of Ids.STALKER_STATES).
@export var state_id: StringName = &""

var stalker: Stalker = null
var brain: StalkerBrain = null


## Called once by the Brain before the first enter().
func setup(owner_brain: StalkerBrain) -> void:
	brain = owner_brain
	stalker = owner_brain.stalker


func enter(_data: Dictionary) -> void:
	pass


func exit() -> void:
	pass


func tick(_delta: float) -> void:
	pass


## A noise that passed the hearing formula while the state is not deaf (Senses.noise_heard).
func on_noise(_event: NoiseEvent, _perceived: float, _clear: bool) -> void:
	pass


## Every noise event emitted in the house, heard or not, also while deaf (dormant stirs, breakout
## memory, the board during stagger, house-wide noises ending a retreat).
func on_raw_noise(_event: NoiseEvent) -> void:
	pass


## The senses noticed the player (default: chase).
func on_noticed(cause: StringName) -> void:
	brain.notice_cause = cause
	brain.change_state(Ids.STALKER_CHASE, {})


## "Saw you go in" or the peek rule (default: the hidden kill path).
func on_saw_hide(spot: HidingSpotBase) -> void:
	brain.change_state(Ids.STALKER_ATTACK, {"spot": spot, "cause": Ids.DEATH_SAW_HIDING})


## A hit from the gun landed (apply_hit already counted it). Default: stagger.
func on_hit() -> void:
	brain.change_state(Ids.STALKER_STAGGER, {})


## The player gasped inside `spot` (PlayerBase.gasped).
func on_gasped(_spot: HidingSpotBase) -> void:
	pass


## A light was switched on (Level.light_state_changed).
func on_light_on(_light: LightBase) -> void:
	pass


func on_arrived() -> void:
	pass


func on_unreachable() -> void:
	pass


## True while this state is the Brain's current state.
func is_active() -> bool:
	return brain != null and brain.current == self


## Walks to `target` with the footsteps of `gait` and the animation `anim` (false: refused).
func walk_to(
	target: Vector3, speed: float, gait: StringName, anim: StringName, allow_cellar: bool = false
) -> bool:
	stalker.audio.set_gait(gait)
	stalker.visual.play(anim)
	return stalker.locomotion.move_to(target, speed, allow_cellar)


## Stops where it is: no footsteps, plays `anim`.
func stand(anim: StringName) -> void:
	stalker.locomotion.stop()
	stalker.audio.set_gait(&"")
	stalker.visual.play(anim)


func now() -> float:
	return Game.run_time_s
