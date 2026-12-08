class_name PlayerInteraction
extends Node
## Targeting, tap / hold logic and `busy` (tech.md 5.2; brief 5.2, 9.2). Nothing happens on the press
## of INTERACT: TAP acts on release, QUICK_SLOW on release (quick) or at 0.3 s (slow), HOLD begins at
## 0.3 s. A cancelled press (a look flick that started on the button) does nothing.

## Targeting rate (Hz) and reach (brief 5.2).
@export var target_rate_hz: float = 15.0
@export var reach_m: float = Balance.INTERACT_REACH_M
@export var cone_deg: float = Balance.INTERACT_CONE_DEG
## Line of sight is tested to a point this far short of the focus position.
@export var los_short_m: float = 0.05
## Interaction ray / cone line of sight: world + doors + interactables.
@export_flags_3d_physics var ray_mask: int = 19

var _target: Interactable = null
var _target_timer_s: float = 0.0
var _pressing: bool = false
var _decided: bool = false  # the 0.3 s point has been handled (slow fired or hold begun)
var _hold_target: Interactable = null
var _hold_finished: bool = false
var _showed_progress: bool = false

@onready var player: Player = owner as Player


func _ready() -> void:
	Controls.action_pressed.connect(_on_action_pressed)
	Controls.action_released.connect(_on_action_released)
	Controls.action_cancelled.connect(_on_action_cancelled)
	Game.player_died.connect(_on_player_died)


func _physics_process(delta: float) -> void:
	_update_targeting(delta)
	if _pressing:
		_update_press(delta)


func get_target() -> Interactable:
	if _target != null and not is_instance_valid(_target):
		_target = null
	return _target


## True while a HOLD action is running (between hold_begin and its end).
func is_holding() -> bool:
	return _hold_target != null


func _update_targeting(delta: float) -> void:
	var allowed: bool = (
		Game.is_playing() and not player.is_hiding() and not player.get_flag(Ids.PFLAG_BUSY)
	)
	if player.get_flag(Ids.PFLAG_BUSY):
		return
	if not allowed:
		_set_target(null)
		return
	_target_timer_s -= delta
	if _target_timer_s > 0.0:
		return
	_target_timer_s += 1.0 / maxf(target_rate_hz, 1.0)
	_set_target(_find_target())


func _find_target() -> Interactable:
	var camera: Camera3D = player.get_camera()
	if camera == null:
		return null
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var origin: Vector3 = camera.global_position
	var forward: Vector3 = -camera.global_basis.z.normalized()
	var hit: Dictionary = _ray(space, origin, origin + forward * reach_m)
	if not hit.is_empty():
		var item: Interactable = Interactable.find_for(hit.get("collider") as Node)
		if item != null and item.can_interact(player):
			return item
	var best: Interactable = null
	var best_angle: float = deg_to_rad(cone_deg)
	for item: Interactable in Level.get_interactables():
		if (
			not is_instance_valid(item)
			or not item.is_inside_tree()
			or not item.can_interact(player)
		):
			continue
		var to_focus: Vector3 = item.get_focus_position() - origin
		var distance: float = to_focus.length()
		if distance > reach_m or distance < 0.001:
			continue
		var angle: float = forward.angle_to(to_focus / distance)
		if angle > best_angle:
			continue
		if not _line_clear(space, origin, to_focus / distance, distance, item):
			continue
		best = item
		best_angle = angle
	return best


func _line_clear(
	space: PhysicsDirectSpaceState3D,
	origin: Vector3,
	direction: Vector3,
	distance: float,
	item: Interactable
) -> bool:
	var end: Vector3 = origin + direction * maxf(distance - los_short_m, 0.0)
	var hit: Dictionary = _ray(space, origin, end)
	if hit.is_empty():
		return true
	return Interactable.find_for(hit.get("collider") as Node) == item


func _ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> Dictionary:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, ray_mask)
	query.exclude = [player.get_rid()]
	query.collide_with_areas = false
	return space.intersect_ray(query)


func _set_target(target: Interactable) -> void:
	if target == _target and (target == null or is_instance_valid(target)):
		return
	_target = target
	player.interaction_target_changed.emit(target)
	if target == null:
		return
	if target.interactable_type == Ids.TYPE_DOOR:
		Game.request_tutorial(Ids.TUT_DOOR)
	elif target.interactable_type == Ids.TYPE_HIDING_SPOT:
		Game.request_tutorial(Ids.TUT_HIDE)


func _update_press(delta: float) -> void:
	if _hold_target != null:
		_tick_hold(delta)
		return
	if _decided:
		return
	var held: float = Controls.get_held_time(&"interact")
	var target: Interactable = get_target()
	var kind: Interactable.Kind = Interactable.Kind.TAP
	if target != null:
		kind = target.get_kind(player)
	if kind == Interactable.Kind.HOLD and held < Balance.TAP_MAX_S - 0.0001:
		var duration: float = maxf(target.get_hold_duration(player), 0.001)
		_showed_progress = true
		player.hold_progress_changed.emit(clampf(held / duration, 0.0, 1.0))
	if held < Balance.TAP_MAX_S - 0.0001:
		return
	_decided = true
	if target == null or not target.can_interact(player):
		return
	if kind == Interactable.Kind.QUICK_SLOW:
		var mode: StringName = Ids.MODE_SLOW
		if player.get_movement_state() == Ids.MOVE_SPRINT:
			mode = Ids.MODE_QUICK
		target.interact(player, mode)
	elif kind == Interactable.Kind.HOLD:
		_begin_hold(target)


func _begin_hold(target: Interactable) -> void:
	_hold_target = target
	_hold_finished = false
	player.set_flag(Ids.PFLAG_BUSY, true)
	player.movement.cancel_sprint()
	target.hold_begin(player)
	_advance_hold(Balance.TAP_MAX_S)


func _tick_hold(delta: float) -> void:
	if _hold_finished:
		return
	var target: Interactable = _hold_target
	if not is_instance_valid(target) or not target.can_interact(player) or target != get_target():
		_end_hold(true)
		return
	_advance_hold(delta)


func _advance_hold(delta: float) -> void:
	var target: Interactable = _hold_target
	target.hold_tick(player, delta)
	if not is_instance_valid(target):
		_hold_finished = true
		_release_busy()
		return
	_showed_progress = true
	player.hold_progress_changed.emit(target.get_hold_progress())
	if target.get_hold_progress() >= 1.0:
		_hold_finished = true
		_release_busy()


## Ends a running hold: hold_end if it is not finished; busy cleared.
func _end_hold(lost: bool) -> void:
	var target: Interactable = _hold_target
	if target != null and is_instance_valid(target) and not _hold_finished:
		target.hold_end(player)
		player.hold_progress_changed.emit(target.get_hold_progress())
	_hold_target = null
	_hold_finished = false
	_release_busy()
	if lost:
		_pressing = false


func _release_busy() -> void:
	player.set_flag(Ids.PFLAG_BUSY, false)


func _reset_press() -> void:
	if _showed_progress and _hold_target == null:
		player.hold_progress_changed.emit(0.0)
	_pressing = false
	_decided = false
	_showed_progress = false


func _on_action_pressed(action: StringName) -> void:
	if action != &"interact":
		return
	_pressing = true
	_decided = false
	_showed_progress = false


func _on_action_released(action: StringName, _held_s: float) -> void:
	if action != &"interact" or not _pressing:
		return
	if _hold_target != null:
		_end_hold(false)
		_reset_press()
		return
	var decided: bool = _decided
	_reset_press()
	if not Game.is_playing() or player.is_hiding():
		return
	var target: Interactable = get_target()
	if target == null or not target.can_interact(player):
		return
	var kind: Interactable.Kind = target.get_kind(player)
	if kind == Interactable.Kind.TAP:
		target.interact(player, Ids.MODE_QUICK)
	elif kind == Interactable.Kind.QUICK_SLOW and not decided:
		target.interact(player, Ids.MODE_QUICK)


func _on_action_cancelled(action: StringName) -> void:
	if action != &"interact" or not _pressing:
		return
	if _hold_target != null:
		_end_hold(false)
	_reset_press()


func _on_player_died(_cause: StringName) -> void:
	if _hold_target != null:
		_end_hold(false)
	_reset_press()
	_set_target(null)
