class_name PromptLabel
extends Label
## Interaction prompt (brief 9.1, level_art B6.2): the target's verb, centred 90 px below the screen
## centre, shown only while an interactable is targeted. The text is the target's own
## get_prompt() (which reads GameText.PROMPTS), read every frame so "Open" turns into "Close".

@export var fade_s: float = 0.3

## Set by the HUD from PlayerBase.interaction_target_changed.
var target: Interactable = null
var player: PlayerBase = null

var _alpha: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	text = ""
	modulate.a = 0.0


func _process(delta: float) -> void:
	var line: String = ""
	if target != null and not is_instance_valid(target):
		target = null
	if player != null and not is_instance_valid(player):
		player = null
	if target != null:
		line = target.get_prompt(player)
	var wanted: float = 1.0 if line != "" else 0.0
	if line != "":
		text = line
	_alpha = move_toward(_alpha, wanted, delta / maxf(fade_s, 0.001))
	modulate.a = _alpha
	visible = _alpha > 0.0


## True while a prompt is up (or fading in).
func is_prompt_shown() -> bool:
	return target != null and is_instance_valid(target) and target.get_prompt(player) != ""
