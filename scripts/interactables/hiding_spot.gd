class_name HidingSpot
extends HidingSpotBase
## A closet, the locker or the gap under a bed (tech.md 5.6; brief 7; sound.md 4.7, 7.3; level_art
## A5.1, B6.6). TAP "hide": actor.enter_hiding(self). The front swings open and shut over the kind's
## enter / exit time with the kind's cue sheet (EVENT at t 0, layers after). While occupied the Front
## meshes are on render layer 15 (the player camera does not draw them; the HUD overlay does the
## slats). tear_open(): the tear sound tear_delay_s later, the front rips open by Balance.TEAR_RIP_S.
## Scene: Shell (StaticBody3D, layer 1; Shape + panel meshes), Front (hinge pivot with Door meshes;
## none under a bed), Hitbox (StaticBody3D, layer 16), Focus, ViewAnchor, PeekAnchor, ExitPoint,
## InspectPoint. Origin = floor centre of the front face; -Z points into the room; the body is +Z.

const PANEL_M: float = 0.03
const UNDER_BED_SHELL_M: float = 0.25  # the bed above the gap when a shell is shown

@export var size: Vector3 = Vector3(0.9, 2.05, 0.65)  # width, height, depth of the body
@export var view_anchor_offset: Vector3 = Vector3(0.0, 1.55, 0.35)
@export var exit_offset: Vector3 = Vector3(0.0, 0.0, -0.5)
@export var inspect_offset: Vector3 = Vector3(0.0, 0.0, -0.5)
@export var shell_visible: bool = true
@export_enum("left", "right") var hinge_side: String = "left"  # as seen from the room
@export var front_open_angle: float = 100.0
@export var tear_delay_s: float = 0.40

@export_group("Sound")
@export var noise_loudness: float = 0.15  # enter and exit (brief 6.3 / 7)
@export var sfx_door: StringName = &"closet_door"
@export var enter_pitch: float = 1.0
@export var exit_pitch: float = 1.04
@export var sfx_cloth: StringName = &"cloth_rustle"
@export var enter_cloth_at_s: float = 0.30  # < 0: no cloth layer
@export var enter_cloth_db: float = 4.0
@export var sfx_enter_shut: StringName = &"closet_door"
@export var enter_shut_at_s: float = 0.55
@export var enter_shut_db: float = -3.0
@export var enter_shut_pitch: float = 0.93
@export var sfx_exit_shut: StringName = &"closet_door"
@export var exit_shut_at_s: float = 0.42
@export var exit_shut_db: float = 0.0
@export var exit_shut_pitch: float = 1.0
@export var sfx_peek: StringName = &"peek_creak"
@export var peek_loudness: float = 0.04
@export var peek_db: float = 0.0
@export var peek_pitch: float = 1.0
@export var peek_end_db: float = -6.0
@export var peek_end_pitch: float = 0.9
@export var sfx_tear: StringName = &"wood_splinter"
@export var tear_db: float = 0.0
@export var tear_pitch: float = 1.0
@export var sfx_tear_layer: StringName = &""
@export var tear_layer_db: float = -3.0
@export var tear_layer_pitch: float = 1.1

var _serial: int = 0
var _front_tween: Tween = null

@onready var _shell: StaticBody3D = get_node_or_null(^"Shell") as StaticBody3D
@onready var _front: Node3D = get_node_or_null(^"Front") as Node3D
@onready var _hitbox: StaticBody3D = $Hitbox


func _ready() -> void:
	if interactable_type == &"":
		interactable_type = Ids.TYPE_HIDING_SPOT
	super()
	_apply_layout()
	_set_front_layer(Ids.RENDER_DYNAMIC)
	torn_open.connect(_on_torn_open)


func get_prompt(_actor: PlayerBase) -> String:
	return GameText.get_text(GameText.PROMPTS, &"hide")


func interact(actor: PlayerBase, mode: StringName) -> void:
	if not can_interact(actor) or actor == null:
		return
	super(actor, mode)
	actor.enter_hiding(self)


func begin_enter(player: PlayerBase) -> void:
	super(player)
	_serial += 1
	var serial: int = _serial
	_noise(sfx_door, 0.0, enter_pitch, noise_loudness)
	if enter_cloth_at_s >= 0.0:
		_later(enter_cloth_at_s, _play_layer.bind(serial, sfx_cloth, enter_cloth_db, 1.0))
	if enter_shut_at_s >= 0.0:
		var shut: Callable = _play_layer.bind(
			serial, sfx_enter_shut, enter_shut_db, enter_shut_pitch
		)
		_later(enter_shut_at_s, shut)
	_swing_open_and_shut(_kind_time(&"enter_s", 0.8))


func finish_enter(player: PlayerBase) -> void:
	super(player)
	_set_front_layer(Ids.RENDER_HIDDEN)


func begin_exit(player: PlayerBase) -> void:
	super(player)
	_serial += 1
	var serial: int = _serial
	_noise(sfx_door, 0.0, exit_pitch, noise_loudness)
	if exit_shut_at_s >= 0.0:
		var shut: Callable = _play_layer.bind(serial, sfx_exit_shut, exit_shut_db, exit_shut_pitch)
		_later(exit_shut_at_s, shut)
	_swing_open_and_shut(_kind_time(&"exit_s", 0.6))


func finish_exit(player: PlayerBase) -> void:
	super(player)
	_set_front_layer(Ids.RENDER_DYNAMIC)


## Peek start: an EVENT of 0.04 (under a bed: the cloth, with the loudness passed).
func begin_peek() -> void:
	super()
	_noise(sfx_peek, peek_db, peek_pitch, peek_loudness)


## Peek end: a LAYER.
func end_peek() -> void:
	super()
	if sfx_peek != &"" and _world_live():
		Sfx.play(sfx_peek, _sound_position(), peek_end_db, peek_end_pitch)


func tear_open() -> void:
	_serial += 1
	var serial: int = _serial
	super()
	_later(tear_delay_s, _on_tear_lands.bind(serial))


## Global transform of a named anchor (tests and the level).
func get_anchor(anchor_name: String) -> Node3D:
	return get_node_or_null(NodePath(anchor_name)) as Node3D


## The hand lands on the door: the tear sound(s); the front rips open by TEAR_RIP_S.
func _on_tear_lands(serial: int) -> void:
	if serial != _serial:
		return
	if _world_live():
		if sfx_tear != &"":
			Sfx.play(sfx_tear, _sound_position(), tear_db, tear_pitch)
		if sfx_tear_layer != &"":
			Sfx.play(sfx_tear_layer, _sound_position(), tear_layer_db, tear_layer_pitch)
	if _front == null:
		return
	if _front_tween != null:
		_front_tween.kill()
	_front_tween = create_tween()
	_front_tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	var rip_s: float = maxf(Balance.TEAR_RIP_S - tear_delay_s, 0.01)
	_front_tween.tween_property(_front, ^"rotation_degrees:y", _open_yaw(), rip_s)


func _on_torn_open() -> void:
	if _front != null:
		_front.rotation_degrees.y = _open_yaw()
	_set_front_layer(Ids.RENDER_DYNAMIC)


## The front swings open for the first 40 % of the time, then shuts behind the player.
func _swing_open_and_shut(duration_s: float) -> void:
	if _front == null:
		return
	if _front_tween != null:
		_front_tween.kill()
	_front_tween = create_tween()
	_front_tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	var time: float = maxf(duration_s, 0.02)
	_front_tween.tween_property(_front, ^"rotation_degrees:y", _open_yaw(), time * 0.4)
	_front_tween.tween_property(_front, ^"rotation_degrees:y", 0.0, time * 0.6)


## Swings out toward -Z, away from the hinge (seen from the room, "left" is local +X).
func _open_yaw() -> float:
	return -front_open_angle if hinge_side == "left" else front_open_angle


func _kind_time(key: String, fallback: float) -> float:
	var data: Dictionary = Balance.HIDE_KIND_DATA.get(StringName(kind), {})
	return float(data.get(key, fallback))


func _apply_layout() -> void:
	_place(^"ViewAnchor", view_anchor_offset)
	_place(^"PeekAnchor", Vector3(view_anchor_offset.x, view_anchor_offset.y, 0.0))
	_place(^"ExitPoint", exit_offset)
	_place(^"InspectPoint", inspect_offset)
	var front_height: float = size.y
	_place(^"Focus", Vector3(0.0, minf(size.y * 0.5, 1.2), 0.0))
	_size_box(_hitbox, Vector3(size.x, front_height, 0.04), Vector3(0.0, front_height * 0.5, -0.03))
	_hitbox.collision_layer = Ids.LAYER_INTERACTABLES
	_hitbox.collision_mask = 0
	_layout_shell()
	_layout_front()


func _layout_shell() -> void:
	if _shell == null:
		return
	var under_bed: bool = kind == "under_bed"
	var bottom: float = size.y if under_bed else 0.0
	var height: float = UNDER_BED_SHELL_M if under_bed else size.y
	var centre: Vector3 = Vector3(0.0, bottom + height * 0.5, size.z * 0.5)
	_size_box(_shell, Vector3(size.x, height, size.z), centre)
	_size_mesh(
		^"Shell/Back", Vector3(size.x, height, PANEL_M), centre + Vector3(0, 0, size.z * 0.5)
	)
	var side: Vector3 = Vector3(PANEL_M, height, size.z)
	_size_mesh(^"Shell/Left", side, centre + Vector3(size.x * 0.5, 0.0, 0.0))
	_size_mesh(^"Shell/Right", side, centre - Vector3(size.x * 0.5, 0.0, 0.0))
	var top_size: Vector3 = Vector3(size.x, PANEL_M, size.z)
	if under_bed:
		top_size = Vector3(size.x, height, size.z)
	_size_mesh(^"Shell/Top", top_size, Vector3(0.0, bottom + height - top_size.y * 0.5, centre.z))
	_shell.visible = shell_visible
	_shell.collision_layer = Ids.LAYER_WORLD if shell_visible else 0
	_shell.collision_mask = 0
	for child: Node in _shell.get_children():
		if child is CollisionShape3D:
			(child as CollisionShape3D).disabled = not shell_visible


func _layout_front() -> void:
	if _front == null:
		return
	var hinge_x: float = size.x * 0.5 if hinge_side == "left" else -size.x * 0.5
	_front.position = Vector3(hinge_x, 0.0, -PANEL_M * 0.5)
	var door: MeshInstance3D = _front.get_node_or_null(^"Door") as MeshInstance3D
	if door != null:
		var box: BoxMesh = (door.mesh as BoxMesh).duplicate() as BoxMesh
		box.size = Vector3(size.x, size.y, PANEL_M)
		door.mesh = box
		door.position = Vector3(-hinge_x, size.y * 0.5, 0.0)
	var knob: Node3D = _front.get_node_or_null(^"Knob") as Node3D
	if knob != null:
		knob.position = Vector3(-hinge_x * 1.8, knob.position.y, knob.position.z)


func _set_front_layer(layer: int) -> void:
	if _front == null:
		return
	for mesh: Node in _front.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).layers = Ids.render_bit(layer)


func _place(path: NodePath, offset: Vector3) -> void:
	var node: Node3D = get_node_or_null(path) as Node3D
	if node != null:
		node.position = offset


func _size_box(body: StaticBody3D, box_size: Vector3, centre: Vector3) -> void:
	var shape_node: CollisionShape3D = body.get_node_or_null(^"Shape") as CollisionShape3D
	if shape_node == null:
		return
	var box: BoxShape3D = BoxShape3D.new()
	box.size = box_size
	shape_node.shape = box
	shape_node.position = centre


func _size_mesh(path: NodePath, box_size: Vector3, centre: Vector3) -> void:
	var node: MeshInstance3D = get_node_or_null(path) as MeshInstance3D
	if node == null or not node.mesh is BoxMesh:
		return
	var box: BoxMesh = (node.mesh as BoxMesh).duplicate() as BoxMesh
	box.size = box_size
	node.mesh = box
	node.position = centre


func _sound_position() -> Vector3:
	return get_focus_position()


func _noise(group: StringName, volume_db: float, pitch: float, loudness: float) -> void:
	if group != &"":
		Sfx.play_noise(group, _sound_position(), self, loudness, volume_db, pitch)


func _play_layer(serial: int, group: StringName, volume_db: float, pitch: float) -> void:
	if serial == _serial and group != &"" and _world_live():
		Sfx.play(group, _sound_position(), volume_db, pitch)


func _later(delay_s: float, callback: Callable) -> void:
	if delay_s <= 0.0 or not is_inside_tree():
		callback.call()
		return
	get_tree().create_timer(delay_s, false, true).timeout.connect(callback)


func _world_live() -> bool:
	return Game.state != Ids.STATE_DEAD and Game.state != Ids.STATE_ESCAPED
