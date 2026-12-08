class_name FrontDoor
extends DoorBase
## door_front, the finale (tech.md 5.6; brief S7; sound.md 4.3; level_art A2, A3). HOLD steps in a
## fixed order: boards 3, 2, 1 (crowbar, 3.0 s each, progress kept), the deadbolt (key_front_door,
## 1.5 s, restarts) and the drag (2.0 s, restarts). While the current step's requirement is missing
## it is a TAP: tried by hand (EVENT 0.30), the leaf jolts and a thought line shows. Every noise event
## passes the door itself as `source` (the stalker answers door_front noises, 5.7). ExitTrigger ends
## the level when the player body enters it and the door is open.
## Scene: Hinge/Leaf (AnimatableBody3D, 0.06 thick), Boards/Board1..3, BoardDustA / BoardDustB
## (FxBurst board_dust), Focus, Deadbolt, ExitTrigger (Area3D, mask 4).

enum Step { BOARD, DEADBOLT, DRAG, DONE }

const HALF_WIDTH_M: float = 0.45
const BOARD_COUNT: int = 3

@export_enum("left", "right") var hinge_side: String = "right"  # level_art A2: west jamb
@export_enum("room_a", "room_b") var swing_side: String = "room_a"  # into the foyer
@export var open_angle: float = 80.0  # degrees: it stops dragging on the floor at 80
@export var exit_trigger_offset: Vector3 = Vector3(0.0, 1.0, -0.05)  # local centre of the box
@export var exit_trigger_size: Vector3 = Vector3(0.9, 2.0, 0.2)
## Local rest positions of boards 1, 2, 3 (index 0 = board 1, the bottom one): standing on end
## against the foyer's west wall (level_art A2). The level sets them; these are the A2 values for
## the door at (7.95, 8.3) with yaw 180.
@export var board_rest_points: Array[Vector3] = [
	Vector3(1.65, 0.64, 0.46), Vector3(1.65, 0.64, 0.32), Vector3(1.65, 0.64, 0.18)
]

@export_group("Timing")
@export var board_s: float = 3.0
@export var deadbolt_s: float = 1.5
@export var drag_s: float = 2.0
@export var board_toss_s: float = 0.4
@export var board_lean_degrees: float = 10.0
@export var strain_at_s: float = 0.15  # the strain layer follows the pry start
@export var release_fade_s: float = 0.08
@export var jolt_m: float = 0.005  # tried by hand: the leaf jolts 5 mm twice in 0.3 s
@export var jolt_s: float = 0.3
@export var drag_back_s: float = 0.3  # a released drag sags back shut

@export_group("Text")
@export var boards_thought_id: StringName = &"think_boards"
@export var deadbolt_thought_id: StringName = &"think_deadbolt"
@export var objective_id: StringName = &"obj_front_door"

@export_group("Sound")
@export var sfx_locked: StringName = &"door_locked_rattle"
@export var sfx_boards_tried: StringName = &"board_pry_start"
@export var sfx_pry_start: StringName = &"board_pry_start"
@export var sfx_pry_strain: StringName = &"board_pry_strain"
@export var sfx_pry_slip: StringName = &"board_pry_start"
@export var sfx_board_free: StringName = &"board_break_free"
@export var sfx_board_drop: StringName = &"board_drop"
@export var sfx_deadbolt: StringName = &"deadbolt_turn"
@export var sfx_deadbolt_back: StringName = &"door_latch"
@export var sfx_drag: StringName = &"front_door_drag"
@export var sfx_drag_back: StringName = &"drawer_shut"
@export var tried_loudness: float = 0.30  # brief 6.3: door_front tried by hand
@export var boards_tried_pitch: float = 0.8
@export var pry_loudness: float = 0.30
@export var board_free_loudness: float = 0.90
@export var deadbolt_loudness: float = 0.20
@export var drag_loudness: float = 0.50
@export var strain_pitch_start: float = 0.90
@export var strain_pitch_end: float = 1.20
@export var pry_slip_db: float = -8.0
@export var pry_slip_pitch: float = 1.25
@export var deadbolt_back_db: float = -6.0
@export var deadbolt_back_pitch: float = 0.8
@export var drag_back_db: float = -12.0
@export var drag_back_pitch: float = 0.6

var _boards_left: int = BOARD_COUNT
var _deadbolt_open: bool = false
var _holding: bool = false
var _drag_started: bool = false
var _objective_shown: bool = false
var _serial: int = 0
var _strain_handle: int = -1
var _step_handle: int = -1
var _leaf_rest: Vector3 = Vector3.ZERO
var _leaf_tween: Tween = null
var _jolt_tween: Tween = null
var _boards: Array[Node3D] = []

@onready var _hinge: Node3D = $Hinge
@onready var _leaf: AnimatableBody3D = $Hinge/Leaf
@onready var _deadbolt: Node3D = $Hinge/Leaf/Deadbolt
@onready var _bolt: Node3D = $Hinge/Leaf/Deadbolt/Bolt
@onready var _dust_a: FxBurst = $BoardDustA
@onready var _dust_b: FxBurst = $BoardDustB
@onready var _focus: Node3D = $Focus
@onready var _exit_trigger: Area3D = $ExitTrigger
@onready var _exit_shape: CollisionShape3D = $ExitTrigger/Shape


func _ready() -> void:
	if interactable_type == &"":
		interactable_type = Ids.TYPE_FRONT_DOOR
	super()
	for i: int in BOARD_COUNT:
		_boards.append(get_node(NodePath("Boards/Board%d" % (i + 1))) as Node3D)
	_apply_layout()
	_leaf_rest = _leaf.position
	if get_state() == Ids.DOOR_OPEN:
		_boards_left = 0
		_deadbolt_open = true
		_hinge.rotation_degrees.y = _open_yaw()
		for board: Node3D in _boards:
			board.visible = false
	keep_hold_progress = _current_step() == Step.BOARD
	_update_collision()
	_exit_trigger.body_entered.connect(_on_exit_body_entered)


func get_kind(actor: PlayerBase) -> Kind:
	if _requirement_met(actor):
		return Kind.HOLD
	return Kind.TAP


func get_prompt(_actor: PlayerBase) -> String:
	match _current_step():
		Step.BOARD:
			return GameText.get_text(GameText.PROMPTS, &"pry")
		Step.DEADBOLT:
			return GameText.get_text(GameText.PROMPTS, &"unlock")
		Step.DRAG:
			return GameText.get_text(GameText.PROMPTS, &"drag_open")
	return ""


func can_interact(_actor: PlayerBase) -> bool:
	return enabled and _current_step() != Step.DONE


## TAP while the current step's requirement is missing: tried by hand.
func interact(actor: PlayerBase, mode: StringName) -> void:
	if not can_interact(actor):
		return
	super(actor, mode)
	_show_objective_once()
	if _requirement_met(actor):
		return
	if _current_step() == Step.BOARD:
		_noise(sfx_boards_tried, _focus.global_position, tried_loudness, 0.0, boards_tried_pitch)
		Game.show_thought(boards_thought_id)
	else:
		_noise(sfx_locked, _focus.global_position, tried_loudness, 0.0, 1.0)
		Game.show_thought(deadbolt_thought_id)
	_jolt_leaf()


func get_hold_duration(_actor: PlayerBase) -> float:
	match _current_step():
		Step.BOARD:
			return board_s
		Step.DEADBOLT:
			return deadbolt_s
		Step.DRAG:
			return drag_s
	return 1.0


func hold_begin(actor: PlayerBase) -> void:
	if not can_interact(actor) or not _requirement_met(actor):
		return
	keep_hold_progress = _current_step() == Step.BOARD
	super(actor)
	_show_objective_once()
	_holding = true
	_serial += 1
	match _current_step():
		Step.BOARD:
			_begin_pry()
		Step.DEADBOLT:
			_step_handle = _noise(
				sfx_deadbolt, _deadbolt.global_position, deadbolt_loudness, 0.0, 1.0
			)
		Step.DRAG:
			_step_handle = _noise(sfx_drag, _focus.global_position, drag_loudness, 0.0, 1.0)
			_update_collision()
			if not _drag_started:
				_drag_started = true
				Game.cue(Ids.CUE_FRONT_DOOR_STARTED)


func hold_tick(actor: PlayerBase, delta: float) -> void:
	if not _holding:
		return
	super(actor, delta)
	if not _holding:
		return
	var ratio: float = get_hold_progress()
	match _current_step():
		Step.BOARD:
			if _strain_handle > 0:
				Sfx.set_pitch(_strain_handle, lerpf(strain_pitch_start, strain_pitch_end, ratio))
		Step.DRAG:
			_hinge.rotation_degrees.y = _open_yaw() * ratio


## Released early: the step's release layer (no noise event); a board keeps its progress.
func hold_end(actor: PlayerBase) -> void:
	if not _holding:
		return
	_holding = false
	_serial += 1
	var step: Step = _current_step()
	super(actor)
	match step:
		Step.BOARD:
			_stop_handle(_strain_handle)
			_strain_handle = -1
			var board: Node3D = _current_board()
			_layer(sfx_pry_slip, board.global_position, pry_slip_db, pry_slip_pitch)
		Step.DEADBOLT:
			_stop_handle(_step_handle)
			_layer(
				sfx_deadbolt_back, _deadbolt.global_position, deadbolt_back_db, deadbolt_back_pitch
			)
		Step.DRAG:
			_stop_handle(_step_handle)
			_layer(sfx_drag_back, _focus.global_position, drag_back_db, drag_back_pitch)
			_swing_leaf(0.0, drag_back_s)
			_update_collision()
	_step_handle = -1


func hold_finished(_actor: PlayerBase) -> void:
	_holding = false
	_serial += 1
	match _current_step():
		Step.BOARD:
			_free_board()
		Step.DEADBOLT:
			_deadbolt_open = true
			_step_handle = -1
			_bolt.position.x = 0.0
			Game.set_flag(Ids.FLAG_DEADBOLT_UNLOCKED, true)
		Step.DRAG:
			_step_handle = -1
			_hinge.rotation_degrees.y = _open_yaw()
			set_state(Ids.DOOR_OPEN)
			_update_collision()
			Game.cue(Ids.CUE_FRONT_DOOR_OPENED)
			_check_exit_overlap()
	keep_hold_progress = _current_step() == Step.BOARD


## Never shoved open: the stalker cannot force the front door.
func can_be_forced() -> bool:
	return false


func force_open(_by: Node3D) -> void:
	pass


func set_state(new_state: StringName) -> void:
	super(new_state)
	if is_node_ready():
		_update_collision()


func get_boards_left() -> int:
	return _boards_left


func is_deadbolt_open() -> bool:
	return _deadbolt_open


## Board node of board `number` (1-3; tests and the level).
func get_board(number: int) -> Node3D:
	return _boards[clampi(number, 1, BOARD_COUNT) - 1]


func _current_step() -> Step:
	if _boards_left > 0:
		return Step.BOARD
	if not _deadbolt_open:
		return Step.DEADBOLT
	if get_state() != Ids.DOOR_OPEN:
		return Step.DRAG
	return Step.DONE


## The step's tool is carried (the drag needs none).
func _requirement_met(_actor: PlayerBase) -> bool:
	match _current_step():
		Step.BOARD:
			return Inventory.has_item(Ids.ITEM_CROWBAR)
		Step.DEADBOLT:
			return Inventory.has_item(Ids.ITEM_KEY_FRONT_DOOR)
	return true


## Board 3 (top) first, then 2, then 1.
func _current_board() -> Node3D:
	return _boards[clampi(_boards_left, 1, BOARD_COUNT) - 1]


func _begin_pry() -> void:
	var board: Node3D = _current_board()
	if get_hold_progress() <= 0.0:
		# First hold on this board: the only noise event of its pry (brief S7).
		_noise(sfx_pry_start, board.global_position, pry_loudness, 0.0, 1.0)
		_later(strain_at_s, _start_strain.bind(_serial))
	else:
		_start_strain(_serial)


func _start_strain(serial: int) -> void:
	if serial != _serial or not _holding or not _world_live():
		return
	var pitch: float = lerpf(strain_pitch_start, strain_pitch_end, get_hold_progress())
	_strain_handle = _layer(sfx_pry_strain, _current_board().global_position, 0.0, pitch)


func _free_board() -> void:
	_stop_handle(_strain_handle)
	_strain_handle = -1
	var number: int = _boards_left
	var board: Node3D = _current_board()
	_noise(sfx_board_free, board.global_position, board_free_loudness, 0.0, 1.0)
	_play_board_dust(board)
	_boards_left -= 1
	Game.set_flag(Ids.FLAG_BOARDS_LEFT, _boards_left)
	_toss_board(board, number)


## Both nail ends of the board.
func _play_board_dust(board: Node3D) -> void:
	var half: Vector3 = board.global_basis.x.normalized() * 0.6
	_dust_a.play_at(board.global_position - half)
	_dust_b.play_at(board.global_position + half)


## In 0.4 s the board travels to its rest pose against the wall; the drop sounds when it lands.
func _toss_board(board: Node3D, number: int) -> void:
	var index: int = number - 1
	var rest: Vector3 = board.position
	if index < board_rest_points.size():
		rest = board_rest_points[index]
	var target: Transform3D = Transform3D(_rest_basis(rest), rest)
	var tween: Tween = create_tween()
	tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(board, ^"transform", target, maxf(board_toss_s, 0.01))
	_later(board_toss_s, _on_board_landed.bind(board))


## Standing on end, its top leaning toward the wall (away from the doorway), its edge to the wall.
func _rest_basis(rest: Vector3) -> Basis:
	var away: Vector3 = Vector3(rest.x, 0.0, rest.z)
	if away.length_squared() < 0.0001:
		away = Vector3.RIGHT
	away = away.normalized()
	var lean: float = deg_to_rad(board_lean_degrees)
	var up: Vector3 = (Vector3.UP * cos(lean) + away * sin(lean)).normalized()
	var thin: Vector3 = away.cross(Vector3.UP).normalized()
	var wide: Vector3 = thin.cross(up).normalized()
	return Basis(up, wide, thin)


func _on_board_landed(board: Node3D) -> void:
	if _world_live():
		_layer(sfx_board_drop, board.global_position, 0.0, 1.0)


func _show_objective_once() -> void:
	if _objective_shown or objective_id == &"":
		return
	_objective_shown = true
	Game.show_objective(objective_id)


## Tried by hand: the leaf jolts 5 mm twice in 0.3 s; the boards do not move.
func _jolt_leaf() -> void:
	if _jolt_tween != null:
		_jolt_tween.kill()
	_leaf.position = _leaf_rest
	var step: float = jolt_s / 4.0
	_jolt_tween = create_tween()
	_jolt_tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	for i: int in 2:
		_jolt_tween.tween_property(_leaf, ^"position:z", _leaf_rest.z + jolt_m, step)
		_jolt_tween.tween_property(_leaf, ^"position:z", _leaf_rest.z, step)


func _swing_leaf(target_yaw: float, duration_s: float) -> void:
	if _leaf_tween != null:
		_leaf_tween.kill()
	_leaf_tween = create_tween()
	_leaf_tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_leaf_tween.tween_property(_hinge, ^"rotation_degrees:y", target_yaw, maxf(duration_s, 0.01))


## Signed yaw of the open leaf, ending on `swing_side` (+Z = room_a), as Door does.
func _open_yaw() -> float:
	var hinge_sign: float = -1.0 if hinge_side == "left" else 1.0
	var side_sign: float = 1.0 if swing_side == "room_a" else -1.0
	return hinge_sign * side_sign * open_angle


func _apply_layout() -> void:
	var hinge_x: float = -HALF_WIDTH_M if hinge_side == "left" else HALF_WIDTH_M
	_hinge.position.x = hinge_x
	_leaf.position.x = -hinge_x
	_deadbolt.position.x = -hinge_x * 0.8  # the latch edge, opposite the hinge
	_bolt.position.x = -signf(hinge_x) * 0.05
	_exit_trigger.position = exit_trigger_offset
	var box: BoxShape3D = BoxShape3D.new()
	box.size = exit_trigger_size
	_exit_shape.shape = box


## Layer 2 while shut, 16 while being dragged or open (tech.md section 1).
func _update_collision() -> void:
	if _leaf == null:
		return
	var shut: bool = get_state() == Ids.DOOR_CLOSED or get_state() == Ids.DOOR_LOCKED
	if get_state() == Ids.DOOR_BROKEN:
		_leaf.collision_layer = 0
	elif shut and not (_holding and _current_step() == Step.DRAG):
		_leaf.collision_layer = Ids.LAYER_DOORS
	else:
		_leaf.collision_layer = Ids.LAYER_INTERACTABLES
	_leaf.collision_mask = 0


func _on_exit_body_entered(body: Node3D) -> void:
	if body is PlayerBase and get_state() == Ids.DOOR_OPEN:
		Game.escape()


func _check_exit_overlap() -> void:
	for body: Node3D in _exit_trigger.get_overlapping_bodies():
		_on_exit_body_entered(body)


func _noise(
	group: StringName, position: Vector3, loudness: float, volume_db: float, pitch: float
) -> int:
	if group == &"":
		return -1
	return Sfx.play_noise(group, position, self, loudness, volume_db, pitch)


func _layer(group: StringName, position: Vector3, volume_db: float, pitch: float) -> int:
	if group == &"":
		return -1
	return Sfx.play(group, position, volume_db, pitch)


func _stop_handle(handle: int) -> void:
	if handle > 0:
		Sfx.stop(handle, release_fade_s)


func _later(delay_s: float, callback: Callable) -> void:
	if delay_s <= 0.0 or not is_inside_tree():
		callback.call()
		return
	get_tree().create_timer(delay_s, false, true).timeout.connect(callback)


func _world_live() -> bool:
	return Game.state != Ids.STATE_DEAD and Game.state != Ids.STATE_ESCAPED
