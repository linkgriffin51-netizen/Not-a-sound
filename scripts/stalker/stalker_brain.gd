class_name StalkerBrain
extends Node
## State machine host (tech.md 5.7). Children: the nine state nodes, one script each. Holds the
## memory the states share (the S3, S4 and S6 bookkeeping, the menace-3 horseshoe, the notice cause)
## and a small pausable scheduler. Ticks only while the game is `playing` and until halted.

## Child node name of each state.
const STATE_NODES: Dictionary = {
	&"dormant": ^"Dormant",
	&"breakout": ^"Breakout",
	&"patrol": ^"Patrol",
	&"investigate": ^"Investigate",
	&"search": ^"Search",
	&"chase": ^"Chase",
	&"attack": ^"Attack",
	&"stagger": ^"Stagger",
	&"retreat": ^"Retreat",
}
const DOOR_FRONT_ID: StringName = &"door_front"

## State the stalker starts in (&"": no state is entered - tests drive the parts by hand).
@export var start_state: StringName = Ids.STALKER_DORMANT

var stalker: Stalker = null
var current: StalkerState = null
var halted: bool = false
## Death cause recorded when it last noticed the player (brief 13 ruling 2).
var notice_cause: StringName = Ids.DEATH_SAW_CLOSE
## The current investigate / search trail was started by a noise.
var trail_from_noise: bool = false
## S7: holding the answer (no "saw you go in" while true).
var answering: bool = false
# S3 / S4.
var s3_used: bool = false
var first_search_done: bool = false
var s4_until_s: float = -1.0
var s4_first_pending: bool = false
# Patrol bookkeeping.
var last_near_time_s: float = 0.0
var patrol_count: int = 0
var horseshoe_index: int = -1
var horseshoe_step: int = 1
var last_patrol_point: Node3D = null
## Lights that already lured it (LightBase; typed by the native base - an array typed by a
## script class keeps the script alive at exit in Godot 4.4).
var lured_lights: Array[Node] = []
# S6 nest return.
var nest_pending: bool = false
var nest_active: bool = false
var nest_given: bool = false
var nest_index: int = 0
var nest_pause_done: bool = false
var crowbar_time_s: float = 0.0
## Time of the player's last gasp (S3: the found meter does not fill during the lockout).
var last_gasp_time_s: float = -INF

var _states: Dictionary = {}  # state id -> StalkerState
var _timers: Array[Dictionary] = []  # { "left": float, "call": Callable, "owner": Object }


func setup(owner_stalker: Stalker) -> void:
	stalker = owner_stalker
	for id: StringName in STATE_NODES.keys():
		var node: StalkerState = get_node_or_null(STATE_NODES[id]) as StalkerState
		if node == null:
			push_warning("StalkerBrain: state node for '%s' is missing" % id)
			continue
		node.setup(self)
		_states[id] = node
	stalker.senses.noise_heard.connect(_on_noise_heard)
	stalker.senses.player_noticed.connect(_on_player_noticed)
	stalker.senses.saw_player_hide.connect(_on_saw_player_hide)
	stalker.locomotion.arrived.connect(_on_arrived)
	stalker.locomotion.unreachable.connect(_on_unreachable)
	NoiseBus.noise_emitted.connect(_on_noise_emitted)
	Inventory.item_added.connect(_on_item_added)
	Level.light_state_changed.connect(_on_light_state_changed)
	Game.player_registered.connect(_connect_player)
	if Game.player != null:
		_connect_player(Game.player)


func start() -> void:
	last_near_time_s = Game.run_time_s
	if start_state != &"":
		change_state(start_state, {})


func get_state_node(id: StringName) -> StalkerState:
	return _states.get(id) as StalkerState


## Leaves the current state and enters `id` with `data`. A state calling this must return at once.
func change_state(id: StringName, data: Dictionary = {}) -> void:
	if halted:
		return
	var next: StalkerState = _states.get(id) as StalkerState
	if next == null:
		push_warning("StalkerBrain: unknown state '%s'" % id)
		return
	if current != null:
		current.exit()
		cancel_timers(current)
	answering = false
	stalker.set_sub_step(&"")
	stalker.set_inspected_spot(null)
	current = next
	stalker.apply_state(id)
	next.enter(data)


## Runs `call` after `seconds` of play (pausable, stops when halted). `owner` = the state whose exit
## cancels it (null: survives state changes).
func after(seconds: float, call: Callable, owner: Object = null) -> void:
	_timers.append({"left": seconds, "call": call, "owner": owner})


func cancel_timers(owner: Object) -> void:
	for i: int in range(_timers.size() - 1, -1, -1):
		if _timers[i]["owner"] == owner:
			_timers.remove_at(i)


func halt() -> void:
	halted = true
	_timers.clear()


func on_hit() -> void:
	if current != null and not halted:
		current.on_hit()


## The player, if there is one in the tree.
func get_player() -> PlayerBase:
	var player: PlayerBase = Game.player
	if player == null or not is_instance_valid(player) or not player.is_inside_tree():
		return null
	return player


## The spot the player is inside once the entry has finished, else null.
func get_player_spot() -> HidingSpotBase:
	var player: PlayerBase = get_player()
	if player == null or not player.is_hiding():
		return null
	var spot: HidingSpotBase = player.get_hiding_spot()
	if spot == null or not is_instance_valid(spot) or spot.get_occupant() != player:
		return null
	return spot


func is_door_front_event(event: NoiseEvent) -> bool:
	if event == null or event.source == null or not is_instance_valid(event.source):
		return false
	var door: Node = Level.get_by_id(DOOR_FRONT_ID)
	return door != null and event.source == door


func is_gunshot(event: NoiseEvent) -> bool:
	return event != null and event.tag == stalker.senses.gunshot_tag


func is_clear(event: NoiseEvent, perceived: float) -> bool:
	return perceived >= stalker.clear_perceived or event.loudness >= stalker.clear_loudness


## Brief 6.2: quiet speed below 0.5 loudness, alert at or above, chase speed for a gunshot.
func investigate_speed_for(event: NoiseEvent) -> float:
	if is_gunshot(event):
		return stalker.by_menace(stalker.chase_speed)
	if event.loudness >= stalker.clear_loudness:
		return stalker.by_menace(stalker.investigate_speed_alert)
	return stalker.by_menace(stalker.investigate_speed_quiet)


## Footstep gait key for a walking speed (sound.md 3.2: chase strides whenever at chase speed).
func gait_for_speed(speed: float) -> StringName:
	if speed >= stalker.by_menace(stalker.chase_speed) - 0.01:
		return &"chase"
	if speed >= stalker.by_menace(stalker.investigate_speed_alert) - 0.01:
		return &"investigate_alert"
	return &"investigate"


## Walk-type animation for a walking speed (level_art B3.3).
func anim_for_speed(speed: float) -> StringName:
	if speed >= stalker.by_menace(stalker.chase_speed) - 0.01:
		return &"run"
	if speed >= stalker.by_menace(stalker.investigate_speed_alert) - 0.01:
		return &"walk_alert"
	return &"walk"


## investigate the noise: data for the Investigate state (6.2 accuracy and speed).
func investigate_noise(event: NoiseEvent, perceived: float, speed: float = -1.0) -> void:
	var data: Dictionary = {
		"target": event.position,
		"room": event.room_id,
		"perceived": perceived,
		"speed": speed if speed > 0.0 else investigate_speed_for(event),
		"from_noise": true,
	}
	if event.source is HidingSpotBase:
		data["priority_spot"] = event.source
	change_state(Ids.STALKER_INVESTIGATE, data)


func kill(cause: StringName) -> void:
	if halted:
		return
	Game.kill_player(cause)


## S6: the order is given (crowbar picked up) and starts now.
func start_nest_order() -> void:
	nest_pending = false
	nest_active = true
	nest_index = 0
	nest_pause_done = false
	Game.cue(&"s6_started")
	change_state(Ids.STALKER_INVESTIGATE, {"nest": true})


## The S6 waypoints that exist in the level, in order (way in).
func get_nest_waypoints() -> Array[Node3D]:
	var result: Array[Node3D] = []
	for id: StringName in stalker.s6_waypoints:
		var point: Node3D = Level.get_point(id)
		if point != null:
			result.append(point)
	return result


func _physics_process(delta: float) -> void:
	if halted or not Game.is_playing() or current == null:
		return
	var player: PlayerBase = get_player()
	if player != null:
		var near: float = stalker.global_position.distance_to(player.global_position)
		if near <= stalker.stay_close_range_m:
			last_near_time_s = Game.run_time_s
	_run_timers(delta)
	if current != null and not halted:
		current.tick(delta)


func _run_timers(delta: float) -> void:
	if _timers.is_empty():
		return
	var due: Array[Callable] = []
	for i: int in range(_timers.size() - 1, -1, -1):
		var timer: Dictionary = _timers[i]
		timer["left"] = float(timer["left"]) - delta
		if float(timer["left"]) <= 0.0:
			due.push_front(timer["call"] as Callable)
			_timers.remove_at(i)
	for call: Callable in due:
		if halted:
			return
		if call.is_valid():
			call.call()


func _connect_player(player: PlayerBase) -> void:
	if player == null:
		return
	if not player.gasped.is_connected(_on_player_gasped):
		player.gasped.connect(_on_player_gasped)


func _on_noise_heard(event: NoiseEvent, perceived: float, clear: bool) -> void:
	if halted or current == null:
		return
	current.on_noise(event, perceived, clear)


func _on_noise_emitted(event: NoiseEvent) -> void:
	if halted or current == null:
		return
	current.on_raw_noise(event)


func _on_player_noticed(cause: StringName) -> void:
	if halted or current == null:
		return
	stalker.noticed_player.emit(cause)
	current.on_noticed(cause)


func _on_saw_player_hide(spot: HidingSpotBase) -> void:
	if halted or current == null:
		return
	current.on_saw_hide(spot)


func _on_arrived() -> void:
	if halted or current == null:
		return
	current.on_arrived()


func _on_unreachable() -> void:
	if halted or current == null:
		return
	current.on_unreachable()


func _on_player_gasped(spot: HidingSpotBase) -> void:
	last_gasp_time_s = Game.run_time_s
	if halted or current == null:
		return
	current.on_gasped(spot)


func _on_light_state_changed(light: LightBase, state: StringName) -> void:
	if halted or current == null or state != Ids.LIGHT_ON:
		return
	current.on_light_on(light)


func _on_item_added(item_id: StringName, _amount: int) -> void:
	if item_id != Ids.ITEM_CROWBAR or nest_given or halted:
		return
	nest_given = true
	if bool(Game.get_flag(Ids.FLAG_NEST_RETURN_DONE)):
		return  # once per run: a debug start that has already played S6 gives no second order
	nest_pending = true
	crowbar_time_s = Game.run_time_s
	var state: StringName = stalker.get_state()
	if (
		state == Ids.STALKER_PATROL
		or state == Ids.STALKER_INVESTIGATE
		or state == Ids.STALKER_SEARCH
	):
		start_nest_order()
