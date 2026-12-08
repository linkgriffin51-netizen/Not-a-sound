class_name FxBurst
extends CPUParticles3D
## A one-shot particle effect (tech.md 3.9, 5.9). The scenes under scenes/fx/ (package look) set
## one_shot, amount, lifetime and the look; the owner instances one and calls play() / play_at().
## Continuous effects (rain, beam dust) keep one_shot false and are switched with `emitting`.


func _ready() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layers = Ids.render_bit(Ids.RENDER_DYNAMIC)
	if one_shot:
		emitting = false


## Restarts the burst.
func play() -> void:
	restart()
	emitting = true


## Moves to `global_point` first, then plays.
func play_at(global_point: Vector3) -> void:
	global_position = global_point
	play()
