class_name LightSwitch
extends LightBase
## A room's light: the switch owns the state of the brief id light_<room> (tech.md 3.9, 5.6;
## sound.md 4.5; level_art A5.4). TAP "switch": flips off <-> on unless burst; it always clicks
## (EVENT 0.05; pitch 1.0 on, 0.9 off, 0.85 on a burst light). Drives the CeilingBulb at `bulb_path`
## and reports its brightness (flicker, flutter, dips).
## Scene: Plate (mesh), Nub (pivot with its mesh; up = on), Body (StaticBody3D, layer 16).

@export var bulb_path: NodePath
@export var nub_degrees: float = 20.0

@export_group("Sound")
@export var sfx_switch: StringName = &"light_switch"
@export var switch_loudness: float = -1.0  # -1 = the manifest value (0.05, brief 6.3)
@export var on_pitch: float = 1.0
@export var off_pitch: float = 0.9
@export var burst_pitch: float = 0.85

var _bulb: CeilingBulb = null

@onready var _nub: Node3D = $Nub


func _ready() -> void:
	if interactable_type == &"":
		interactable_type = Ids.TYPE_LIGHT_SWITCH
	super()
	_bulb = get_bulb()
	_sync(false)


func get_prompt(_actor: PlayerBase) -> String:
	return GameText.get_text(GameText.PROMPTS, &"switch")


func interact(actor: PlayerBase, mode: StringName) -> void:
	if not can_interact(actor):
		return
	super(actor, mode)
	var pitch: float = burst_pitch
	if get_state() == Ids.LIGHT_ON:
		pitch = off_pitch
	elif get_state() == Ids.LIGHT_OFF:
		pitch = on_pitch
	if sfx_switch != &"":
		Sfx.play_noise(sfx_switch, global_position, self, switch_loudness, 0.0, pitch)
	if get_state() != Ids.LIGHT_BURST:
		switch_to(not is_on(), actor)


func switch_to(on: bool, by: Node3D = null) -> void:
	var before: StringName = get_state()
	super(on, by)
	if get_state() != before:
		_sync(true)


func start_dying(delay_s: float = 1.5) -> void:
	var was_dying: bool = is_dying()
	super(delay_s)
	var bulb: CeilingBulb = get_bulb()
	if is_dying() and not was_dying and bulb != null:
		bulb.begin_dying(delay_s)


func burst() -> void:
	var before: StringName = get_state()
	super()
	var bulb: CeilingBulb = get_bulb()
	if get_state() != before and bulb != null:
		bulb.burst()


func dip(ratio: float, duration_s: float) -> void:
	super(ratio, duration_s)
	var bulb: CeilingBulb = get_bulb()
	if is_on() and bulb != null:
		bulb.dip(ratio, duration_s)


## 0 when off / burst; else the bulb's factor (flicker, flutter, dropouts, dips).
func get_brightness() -> float:
	var bulb: CeilingBulb = get_bulb()
	if not is_on() or bulb == null:
		return super()
	return bulb.get_factor()


func get_bulb_position() -> Vector3:
	var bulb: CeilingBulb = get_bulb()
	if bulb == null:
		return super()
	return bulb.get_light().global_position if bulb.is_node_ready() else bulb.global_position


func get_bulb() -> CeilingBulb:
	if _bulb != null and is_instance_valid(_bulb):
		return _bulb
	_bulb = null
	if bulb_path != NodePath() and is_inside_tree():
		_bulb = get_node_or_null(bulb_path) as CeilingBulb
	return _bulb


## The bulb and the nub follow the state.
func _sync(announce: bool) -> void:
	_nub.rotation_degrees.x = -nub_degrees if is_on() else nub_degrees
	var bulb: CeilingBulb = get_bulb()
	if bulb == null:
		return
	if get_state() == Ids.LIGHT_BURST:
		bulb.burst()
	else:
		bulb.set_lit(is_on(), announce)
