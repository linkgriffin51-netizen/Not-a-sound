class_name CeilingDust
extends Node3D
## P1 V1 dust (tech.md 5.9): while the player is in the cellar, each stalker footstep on the ground floor
## shakes plaster specks down from the cellar ceiling under it. Its children are a pool of FxBurst
## (scenes/fx/ceiling_dust.tscn), used in turn. Listens to Sfx.sound_played for `stalker_step_*`.

const STEP_PREFIX: String = "stalker_step_"

@export var cellar_rooms: Array[StringName] = [&"cellar"]
@export var ceiling_y: float = -0.45  # just under the cellar joists
@export var ground_floor_min_y: float = -0.3  # a step at or above this height is on the ground floor

var _next: int = 0


func _ready() -> void:
	Sfx.sound_played.connect(_on_sound_played)


## Plays the next pooled burst under `step_position`; returns false if the pool is empty.
func drop_at(step_position: Vector3) -> bool:
	var bursts: Array[FxBurst] = _bursts()
	if bursts.is_empty():
		return false
	var burst: FxBurst = bursts[_next % bursts.size()]
	_next += 1
	burst.play_at(Vector3(step_position.x, ceiling_y, step_position.z))
	return true


func _bursts() -> Array[FxBurst]:
	var result: Array[FxBurst] = []
	for child: Node in get_children():
		if child is FxBurst:
			result.append(child as FxBurst)
	return result


func _on_sound_played(
	group: StringName, _clip: SfxClip, position: Vector3, _loudness: float
) -> void:
	if not String(group).begins_with(STEP_PREFIX):
		return
	if position.y < ground_floor_min_y:
		return
	if not cellar_rooms.has(Level.player_room):
		return
	drop_at(position)
