class_name Vignette
extends TextureRect
## The one vignette of the game (tech.md 5.8, level_art B6.2): ui_vignette over the 3D view at 25 %
## in play, 70 % while hiding, 85 % while hiding and holding breath, blended over blend_s. While the
## breath is held it beats with the heart: every Sfx.sound_played of group sfx_heartbeat jumps it to
## pulse_scale and eases back to 1.0 in pulse_s. No bpm arithmetic here, so picture and sound agree.

@export var play_alpha: float = 0.25
@export var hiding_alpha: float = 0.70
@export var holding_breath_alpha: float = 0.85
@export var blend_s: float = 0.3
@export var pulse_scale: float = 1.03
@export var pulse_s: float = 0.15
## Not played here: the group whose playback drives the beat (sound.md Appendix A, director).
@export var sfx_heartbeat: StringName = &"heartbeat"

var _pulse_left_s: float = 0.0
var _pulse_count: int = 0
var _blend_target: float = -1.0
var _blend_rate: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	modulate.a = play_alpha
	Sfx.sound_played.connect(_on_sound_played)


func _process(delta: float) -> void:
	var target: float = get_target_alpha()
	if target != _blend_target:
		# Every change of opacity takes blend_s, whatever the distance (0.3 s blends).
		_blend_target = target
		_blend_rate = absf(target - modulate.a) / maxf(blend_s, 0.001)
	modulate.a = move_toward(modulate.a, target, _blend_rate * delta)
	_pulse_left_s = maxf(_pulse_left_s - delta, 0.0)
	var k: float = _pulse_left_s / maxf(pulse_s, 0.001)
	var s: float = lerpf(1.0, pulse_scale, ease(k, 2.0))
	pivot_offset = size * 0.5
	scale = Vector2(s, s)


## The opacity the vignette is heading to now.
func get_target_alpha() -> float:
	var player: PlayerBase = Game.player
	if player == null or not is_instance_valid(player) or not player.is_hiding():
		return play_alpha
	if player.get_flag(Ids.PFLAG_HOLDING_BREATH):
		return holding_breath_alpha
	return hiding_alpha


## Heartbeat pulses started so far (tests).
func get_pulse_count() -> int:
	return _pulse_count


func _is_holding_breath() -> bool:
	var player: PlayerBase = Game.player
	return (
		player != null
		and is_instance_valid(player)
		and player.is_hiding()
		and player.get_flag(Ids.PFLAG_HOLDING_BREATH)
	)


func _on_sound_played(
	group: StringName, _clip: SfxClip, _position: Vector3, _loudness: float
) -> void:
	if group != sfx_heartbeat or not _is_holding_breath():
		return
	_pulse_left_s = pulse_s
	_pulse_count += 1
