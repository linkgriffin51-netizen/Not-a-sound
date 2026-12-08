class_name InspectProp
extends Interactable
## window_utility and back_door_utility (tech.md 5.6; brief 2.5, 6.3; sound.md 4.8; level_art A3).
## TAP "look": the thought line, and - when `sfx_inspect` is set - a rattle played as a noise event of
## `inspect_loudness`, with the prop's little jolt: everything under `Rattle` jumps by
## `rattle_offset` `rattle_count` times in `rattle_s`, everything under `Hop` by `hop_offset`.

@export var thought_id: StringName = &"think_window"
@export var sfx_inspect: StringName = &"window_rattle"
@export var inspect_loudness: float = 0.20
@export var inspect_pitch: float = 1.0
@export var inspect_db: float = 0.0

@export_group("Rattle")
@export var rattle_offset: Vector3 = Vector3(0.0, 0.01, 0.0)
@export var hop_offset: Vector3 = Vector3.ZERO
@export var rattle_count: int = 3
@export var rattle_s: float = 0.5

var _tweens: Array[Tween] = []

@onready var _rattle: Node3D = get_node_or_null(^"Rattle") as Node3D
@onready var _hop: Node3D = get_node_or_null(^"Hop") as Node3D
@onready var _rattle_rest: Vector3 = _rattle.position if _rattle != null else Vector3.ZERO
@onready var _hop_rest: Vector3 = _hop.position if _hop != null else Vector3.ZERO


func _ready() -> void:
	if interactable_type == &"":
		interactable_type = Ids.TYPE_INSPECT
	super()


func get_prompt(_actor: PlayerBase) -> String:
	return GameText.get_text(GameText.PROMPTS, &"look")


func interact(actor: PlayerBase, mode: StringName) -> void:
	if not can_interact(actor):
		return
	super(actor, mode)
	if thought_id != &"":
		Game.show_thought(thought_id)
	if sfx_inspect == &"":
		return
	Sfx.play_noise(
		sfx_inspect, get_focus_position(), self, inspect_loudness, inspect_db, inspect_pitch
	)
	for tween: Tween in _tweens:
		if tween != null and tween.is_valid():
			tween.kill()
	_tweens.clear()
	_jolt(_rattle, _rattle_rest, rattle_offset)
	_jolt(_hop, _hop_rest, hop_offset)


func _jolt(node: Node3D, rest: Vector3, offset: Vector3) -> void:
	if node == null or offset == Vector3.ZERO or rattle_count <= 0:
		return
	node.position = rest
	var step: float = rattle_s / float(rattle_count * 2)
	var tween: Tween = create_tween()
	tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	for i: int in rattle_count:
		tween.tween_property(node, ^"position", rest + offset, step)
		tween.tween_property(node, ^"position", rest, step)
	_tweens.append(tween)
