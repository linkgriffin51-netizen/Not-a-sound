extends TestCase
## Package stalker, acceptance of tech.md 10.5 (items 1-16). The scene is its own mini level (no
## house.tscn): kitchen, foyer, a hallway corridor, living room, study, the stair ramp and the cellar,
## built from FloorSurface boxes and walls with touching RoomVolumes; a NavigationRegion3D baked here
## with the section 6 settings; door_living (closed), door_study (locked), door_cellar (broken) and a
## test door_front; three LightBases, a closet HidingSpotBase, a creaky board, the named points and a
## plain PlayerBase. A fresh stalker.tscn is spawned per case. Sounds are read from Sfx.sound_played
## and a recording SfxBackend (nothing plays). Items 9-16 are in test_stalker_cases.gd.


class RecordingBackend:
	extends SfxBackend
	var loops: Dictionary = {}
	var _next: int = 0

	func start_voice(
		clip: SfxClip,
		_position: Vector3,
		_target: Node3D,
		_volume_db: float,
		_pitch: float,
		_fade_in_s: float
	) -> int:
		_next += 1
		if clip.loop:
			loops[_next] = clip.group
		return _next

	func stop_voice(handle: int, _fade_out_s: float) -> void:
		loops.erase(handle)

	func is_voice_playing(handle: int) -> bool:
		return loops.has(handle)

	func stop_all_voices(_fade_out_s: float) -> void:
		loops.clear()


const STALKER_SCENE: String = "res://scenes/stalker/stalker.tscn"
const CASES_SCRIPT: String = "res://scripts/test/test_stalker_cases.gd"
const FAR: Vector3 = Vector3(30.0, 0.0, 30.0)

var stalker: Stalker = null
var cues: Array[Dictionary] = []  # { "id", "t" }
var sounds: Array[Dictionary] = []  # { "group", "t" }
var tutorials: Array[StringName] = []
var objectives: Array[Dictionary] = []

var _scene: PackedScene = null
var _recorder: RecordingBackend = null
var _old_backend: SfxBackend = null

@onready var player: PlayerBase = $Player as PlayerBase
@onready var nav: NavigationRegion3D = $Nav as NavigationRegion3D
@onready var spot: HidingSpotBase = $HideLivingCloset as HidingSpotBase
@onready var door_living: DoorBase = $Doors/DoorLiving as DoorBase
@onready var door_study: DoorBase = $Doors/DoorStudy as DoorBase
@onready var door_cellar: DoorBase = $Doors/DoorCellar as DoorBase
@onready var door_front: DoorBase = $Doors/DoorFront as DoorBase
@onready var light_kitchen: LightBase = $Lights/LightKitchen as LightBase
@onready var light_living: LightBase = $Lights/LightLiving as LightBase
@onready var light_stairs: LightBase = $Lights/LightStairs as LightBase
@onready var bank: Interactable = $PiggyBank as Interactable


func run() -> bool:
	await _setup()
	await _item_1()
	await _item_2()
	await _item_3()
	await _item_4()
	await _item_5()
	await _item_6()
	await _item_7()
	await _item_8()
	var cases: RefCounted = (load(CASES_SCRIPT) as GDScript).new(self)
	await cases.call(&"run_all")
	despawn()
	Sfx.set_backend(_old_backend)
	_recorder.free()  # taken out of Sfx's tree by set_backend, owned here
	return true


# --- harness ---


func _setup() -> void:
	_scene = load(STALKER_SCENE) as PackedScene
	_old_backend = Sfx.get_backend()
	_recorder = RecordingBackend.new()
	Sfx.set_backend(_recorder)
	Sfx.sound_played.connect(_on_sound_played)
	Game.cue_fired.connect(_on_cue)
	Game.tutorial_requested.connect(_on_tutorial)
	Game.objective_changed.connect(_on_objective)
	for door: DoorBase in [door_living, door_study, door_cellar, door_front]:
		door.state_changed.connect(_on_door_state.bind(door))
	nav.bake_navigation_mesh(false)
	var map: RID = nav.get_world_3d().navigation_map
	for i: int in 10:
		if NavigationServer3D.map_get_iteration_id(map) > 0:
			break
		await get_tree().physics_frame
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		NavigationServer3D.map_force_update(map)
	for point: Node in $Points.get_children():
		Level.register_point(point as Node3D)
	Level.finish_setup()
	begin_test_run()
	await wait_frames(2)


## Seconds of physics time since the scene started (exact with --fixed-fps 60).
func clock() -> float:
	return float(Engine.get_physics_frames()) / float(Engine.physics_ticks_per_second)


## Frees the stalker of the last case (it is halted first: nothing more is played).
func despawn() -> void:
	if stalker != null and is_instance_valid(stalker):
		stalker.halt()
		remove_child(stalker)
		stalker.free()
	stalker = null


## A new run (flags, menace, clock reset), the world reset, and a fresh stalker at `where`.
## `start` = the Brain's start state (&"": none, the parts are driven by hand).
func spawn(
	where: Vector3, yaw_deg: float, start: StringName, menace: int = 1, overrides: Dictionary = {}
) -> Stalker:
	despawn()
	reset_world()
	Game.start_run()
	Game.set_menace(menace)
	Game.begin_play()
	var instance: Stalker = _scene.instantiate() as Stalker
	instance.position = where
	instance.rotation.y = deg_to_rad(yaw_deg)
	(instance.get_node(^"Brain") as StalkerBrain).start_state = start
	for key: String in overrides.keys():
		instance.set(key, overrides[key])
	add_child(instance)
	stalker = instance
	return instance


func reset_world() -> void:
	leave_spot()
	place_player(FAR, 0.0)
	for door: DoorBase in [door_living, door_front]:
		door.set_state(Ids.DOOR_CLOSED)
	door_study.set_state(Ids.DOOR_LOCKED)
	door_cellar.set_state(Ids.DOOR_BROKEN)
	for light: LightBase in [light_kitchen, light_living, light_stairs]:
		light.switch_to(false)
		# A burst bulb cannot be switched back: tests reset it by hand.
		light._state = Ids.LIGHT_OFF
		light._dying = false


## The player standing at `where`, looking along its -Z turned by `yaw_deg`.
func place_player(
	where: Vector3, yaw_deg: float, crouched: bool = false, torch: bool = false
) -> void:
	player.global_position = where
	player.rotation.y = deg_to_rad(yaw_deg)
	player.set_movement_state(Ids.MOVE_CROUCH_IDLE if crouched else Ids.MOVE_IDLE)
	player.set_flag(Ids.PFLAG_FLASHLIGHT_ON, torch)
	player.set_flag(Ids.PFLAG_HOLDING_BREATH, false)
	player.set_flag(Ids.PFLAG_PEEKING, false)


## The two-step entry of a real player: movement state hiding, spot not yet occupied.
func begin_hide(target: HidingSpotBase) -> void:
	player.set_flag(Ids.PFLAG_FLASHLIGHT_ON, false)
	player.global_position = target.get_exit_position()
	player._hiding_spot = target
	player.set_movement_state(Ids.MOVE_HIDING)
	target.begin_enter(player)


func finish_hide(target: HidingSpotBase) -> void:
	target.finish_enter(player)
	player.hiding_entered.emit(target)


func hide_now(target: HidingSpotBase) -> void:
	begin_hide(target)
	finish_hide(target)


func leave_spot() -> void:
	var current: HidingSpotBase = player.get_hiding_spot()
	if current != null and is_instance_valid(current):
		current.finish_exit(player)
	player._hiding_spot = null
	player.set_movement_state(Ids.MOVE_IDLE)


## Stalker loops (stalker_*) the recording backend holds as playing.
func stalker_loop_count() -> int:
	var count: int = 0
	for group: StringName in _recorder.loops.values():
		if String(group).begins_with("stalker_"):
			count += 1
	return count


## Sounds of the stalker's own hooks (its audio exports) played at or after `since`.
func stalker_sound_count(since: float, until: float = INF) -> int:
	var groups: Array[StringName] = []
	for prop: Dictionary in stalker.audio.get_property_list():
		var key: String = prop["name"]
		if key.begins_with("sfx_") or key.begins_with("sfxp_"):
			groups.append(StringName(stalker.audio.get(key)))
	var count: int = 0
	for entry: Dictionary in sounds:
		var t: float = float(entry["t"])
		if t < since - 0.0001 or t >= until:
			continue
		for group: StringName in groups:
			if String(entry["group"]).begins_with(String(group)):
				count += 1
				break
	return count


func patrol_state() -> StalkerState:
	return stalker.brain.get_state_node(Ids.STALKER_PATROL)


## Patrol, standing still where it was spawned for `seconds`.
func hold_patrol(seconds: float = 100.0) -> void:
	patrol_state().call(&"pause_here", seconds)


func noise(where: Vector3, loudness: float, source: Node = null, tag: StringName = &"test") -> void:
	NoiseBus.emit_noise(where, loudness, source if source != null else player, tag)


## Coroutine: waits until `condition` is true (checked every physics frame) or `max_s` passes.
func wait_until(condition: Callable, max_s: float) -> bool:
	var frames: int = roundi(max_s * Engine.physics_ticks_per_second)
	for i: int in frames:
		if condition.call():
			return true
		await get_tree().physics_frame
	return bool(condition.call())


func state() -> StringName:
	return stalker.get_state() if stalker != null else &""


func flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func point(id: StringName) -> Vector3:
	return Level.get_point(id).global_position


## Times (clock) of cue `id` fired at or after `since`.
func cue_times(id: StringName, since: float) -> Array[float]:
	var result: Array[float] = []
	for entry: Dictionary in cues:
		if entry["id"] == id and float(entry["t"]) >= since - 0.0001:
			result.append(float(entry["t"]))
	return result


func cue_ids(since: float) -> Array[StringName]:
	var result: Array[StringName] = []
	for entry: Dictionary in cues:
		if float(entry["t"]) >= since - 0.0001:
			result.append(entry["id"])
	return result


## Sounds played at or after `since` (before `until` when given) whose group starts with `prefix`.
func sound_count(prefix: String, since: float, until: float = INF) -> int:
	var count: int = 0
	for entry: Dictionary in sounds:
		var t: float = float(entry["t"])
		if t >= since - 0.0001 and t < until and String(entry["group"]).begins_with(prefix):
			count += 1
	return count


func _on_sound_played(group: StringName, _clip: SfxClip, _position: Vector3, _loud: float) -> void:
	sounds.append({"group": group, "t": clock()})


func _on_cue(id: StringName) -> void:
	cues.append({"id": id, "t": clock()})


func _on_tutorial(id: StringName, _text: String) -> void:
	tutorials.append(id)


func _on_objective(id: StringName, _text: String) -> void:
	objectives.append({"id": id, "t": clock()})


## The test level's door leaves stop blocking once a door is open or broken.
func _on_door_state(_state: StringName, _previous: StringName, door: DoorBase) -> void:
	var leaf: StaticBody3D = door.get_node_or_null(^"Leaf") as StaticBody3D
	if leaf != null:
		leaf.collision_layer = 0 if door.is_passable() else Ids.LAYER_DOORS


# --- 1. Exported defaults, front, triangle budget ---


func _item_1() -> void:
	var s: Stalker = spawn(Vector3(3.0, 0.0, 1.5), 0.0, &"")
	await wait_frames(2)
	var rows: Dictionary = {
		"patrol_speed": [0.0, 1.5, 1.8, 2.1],
		"patrol_pause_min_s": [0.0, 4.0, 3.0, 2.0],
		"patrol_pause_max_s": [0.0, 7.0, 5.0, 3.0],
		"investigate_speed_quiet": [0.0, 2.6, 2.8, 3.0],
		"investigate_speed_alert": [0.0, 3.4, 3.6, 3.8],
		"chase_speed": [0.0, 4.2, 4.2, 4.4],
		"hearing_multiplier": [1.0, 1.0, 1.15, 1.3],
		"search_duration_s": [0.0, 20.0, 30.0, 40.0],
		"inspect_count": [0.0, 1.0, 2.0, 3.0],
		"inspect_time_s": [0.0, 3.0, 4.0, 5.0],
		"stay_close_after_s": [0.0, 45.0, 30.0, 0.0],
		"retreat_stay_s": [25.0, 20.0, 15.0, 10.0],
	}
	for key: String in rows.keys():
		check_eq(s.get(key), PackedFloat32Array(rows[key]), "1 default " + key)
	var values: Dictionary = {
		"body_radius_m": 0.35,
		"door_shove_s": 1.0,
		"chase_give_up_s": 3.0,
		"retreat_speed": 5.5,
		"stagger_s": 2.5,
		"stay_close_range_m": 12.0,
		"patrol_min_path_m": 6.0,
		"sense_fov_deg": 120.0,
		"sight_flashlight_m": 14.0,
		"sight_lit_room_m": 9.0,
		"sight_dark_standing_m": 3.0,
		"sight_dark_crouched_m": 1.5,
		"notice_near_m": 5.0,
		"notice_near_s": 0.5,
		"notice_far_s": 1.0,
		"notice_alert_factor": 0.5,
		"beam_range_m": 10.0,
		"beam_angle_deg": 12.0,
		"beam_notice_s": 0.3,
		"bulb_kill_radius_m": 4.0,
		"bulb_dying_s": 1.5,
		"lure_search_s": 8.0,
		"listen_s": 2.0,
		"second_noise_window_s": 6.0,
		"noise_accuracy_m": 2.0,
		"saw_go_in_window_s": 1.5,
		"saw_go_in_stand_m": 3.0,
		"saw_go_in_height_m": 1.0,
		"found_meter_s": 1.0,
		"peek_kill_range_m": 6.0,
		"peek_kill_facing_deg": 60.0,
		"peek_kill_s": 0.7,
		"search_move_min_s": 3.0,
		"search_move_max_s": 5.0,
		"stir_loudness": 0.30,
		"stir_cooldown_s": 10.0,
		"note_stir_delay_s": 0.6,
		"s2_emerge_s": 7.0,
		"s2_first_speed": 2.6,
		"s3_found_meter_s": 2.0,
		"s3_gasp_lockout_s": 2.0,
		"s4_breathing_room_s": 25.0,
		"s4_keep_away_m": 10.0,
		"answer_s": 3.0,
		"s6_speed": 2.6,
		"s6_min_delay_s": 6.0,
		"s6_pause_s": 3.0,
		"s6_search_s": 12.0,
	}
	for key: String in values.keys():
		check_eq(s.get(key), values[key], "1 default " + key)
	# sound.md Appendix A, stalker / audio: every hook default.
	var hooks: Dictionary = {
		"sfxp_footstep": &"stalker_step_",
		"sfx_creak_board": &"creak_board",
		"sfx_creak_tread": &"creak_tread",
		"sfx_breath_move": &"stalker_breath_rattle",
		"sfx_breath_close": &"stalker_breath_close",
		"sfx_stir": &"stalker_stir",
		"sfx_hasp": &"padlock_rattle",
		"sfx_click": &"stalker_click",
		"sfx_inhale": &"stalker_inhale",
		"sfx_hiss": &"stalker_hiss",
		"sfx_hand_drag": &"stalker_hand_drag",
		"sfx_joint": &"stalker_joint",
		"sfx_shriek": &"stalker_shriek",
		"sfx_snarl": &"stalker_snarl",
		"sfx_attack": &"stalker_attack",
		"sfx_stagger": &"stalker_stagger",
		"sfx_retreat": &"stalker_retreat",
		"sfx_death_crack": &"death_crack",
		"sfx_palm_closet": &"closet_door",
		"sfx_palm_locker": &"locker_door",
		"sfx_nest_paw": &"cloth_rustle",
	}
	for key: String in hooks.keys():
		check_eq(s.audio.get(key), hooks[key], "1 hook " + key)
	var strides: Dictionary = {
		"patrol": 0.9,
		"search": 0.9,
		"investigate": 1.0,
		"investigate_alert": 1.15,
		"chase": 1.0,
		"retreat": 1.2,
	}
	check_eq(s.audio.strides, strides, "1 strides of sound.md 3.2")
	check_eq(s.audio.strides.get("patrol"), 0.9, "1 patrol stride")
	check_eq(s.audio.stairs_stride_m, 0.45, "1 stairs stride")
	check_eq(s.senses.gunshot_tag, &"pistol_shot", "1 gunshot tag")
	check(s.is_in_group(&"stalker"), "1 group stalker")
	check_eq(s.collision_layer, Ids.LAYER_STALKER, "1 layer 8")
	check_eq(s.collision_mask, 0, "1 mask 0")
	var capsule: CapsuleShape3D = (s.get_node(^"Body") as CollisionShape3D).shape as CapsuleShape3D
	check(capsule != null and is_equal_approx(capsule.radius, 0.35), "1 capsule radius 0.35")
	check(capsule != null and is_equal_approx(capsule.height, 2.0), "1 capsule height 2.0")
	check_near(s.head.position.y, 1.85, 0.001, "1 head marker y 1.85")
	check_eq(s.nav_agent.radius, 0.35, "1 nav agent radius")
	check_eq(s.nav_agent.height, 1.8, "1 nav agent height")
	check_eq(s.nav_agent.path_desired_distance, 0.4, "1 path_desired_distance")
	check_eq(s.nav_agent.target_desired_distance, 0.5, "1 target_desired_distance")
	check_eq(s.nav_agent.path_max_distance, 1.5, "1 path_max_distance")
	check(not s.nav_agent.avoidance_enabled, "1 avoidance off")
	check_eq(s.door_ray.target_position, Vector3(0.0, 0.0, -1.1), "1 door ray 1.1 m forward")
	check_eq(s.door_ray.collision_mask, Ids.LAYER_DOORS, "1 door ray mask 2")
	check_near(s.door_ray.position.y, 1.0, 0.001, "1 door ray from y 1.0")
	# The front is -Z: the face half of the head and the toes lie on the -Z side of the origin.
	var face: MeshInstance3D = (
		s.get_node(^"Visual/Hips/Spine/Chest/Neck/Head/Face") as MeshInstance3D
	)
	var back: MeshInstance3D = (
		s.get_node(^"Visual/Hips/Spine/Chest/Neck/Head/BackOfHead") as MeshInstance3D
	)
	var foot: MeshInstance3D = s.get_node(^"Visual/Hips/HipL/KneeL/AnkleL/FootL") as MeshInstance3D
	check(_local_centre(s, face).z < -0.08, "1 face on the -Z side")
	check(_local_centre(s, back).z > _local_centre(s, face).z + 0.05, "1 back of head behind")
	check(_local_centre(s, foot).z < -0.03, "1 toes toward -Z")
	check_near(_local_centre(s, face).y, 1.72, 0.12, "1 head at about 1.72 m")
	check(s.get_facing().is_equal_approx(Vector3(0.0, 0.0, -1.0)), "1 get_facing is -Z")
	var triangles: int = s.visual.get_triangle_count()
	check(triangles < 450, "1 triangles < 450 (got %d)" % triangles)
	check(triangles > 300, "1 the body is built (triangles %d)" % triangles)
	for mesh: MeshInstance3D in s.visual.get_meshes():
		check_eq(mesh.layers, 1, "1 render layer 1: " + String(mesh.name))


func _local_centre(s: Stalker, mesh: MeshInstance3D) -> Vector3:
	var centre: Vector3 = mesh.global_transform * mesh.mesh.get_aabb().get_center()
	return s.to_local(centre)


# --- 2. Navigation ---


func _item_2() -> void:
	check(nav.navigation_mesh.get_polygon_count() > 0, "2 navmesh has polygons")
	var s: Stalker = spawn(Vector3(2.0, 0.0, 3.0), -90.0, &"")
	await wait_frames(2)
	var arrived: Array[int] = [0]
	s.locomotion.arrived.connect(func() -> void: arrived[0] += 1)
	var target: Vector3 = Vector3(14.0, 0.0, 3.0)
	check(s.locomotion.move_to(target, 3.0), "2 kitchen -> hallway accepted")
	await wait_until(func() -> bool: return arrived[0] > 0, 10.0)
	check_eq(arrived[0], 1, "2 arrived once")
	check(flat_distance(s.global_position, target) <= 0.6, "2 arrives within 0.6 m")
	check_eq(Level.room_at(s.global_position), Ids.ROOM_HALLWAY, "2 in the other room")
	# A noise on the table top (0.75 m up) snaps to the floor, not to the island on the table.
	var table: Vector3 = Vector3(3.0, 0.75, 4.9)
	var naive: Vector3 = NavigationServer3D.map_get_closest_point(
		s.get_world_3d().navigation_map, Vector3(3.0, 0.0, 4.9)
	)
	check(naive.y > 0.5, "2 the table top is an island of the mesh (y %.2f)" % naive.y)
	var resolved: Vector3 = s.locomotion.resolve_target(table)
	check(absf(resolved.y) <= 0.3, "2 table target re-snapped to the floor (y %.2f)" % resolved.y)
	check(flat_distance(resolved, table) <= 2.0, "2 re-snapped next to the table")
	arrived[0] = 0
	check(s.locomotion.move_to(table, 3.0), "2 table target accepted")
	await wait_until(func() -> bool: return arrived[0] > 0, 10.0)
	check(arrived[0] > 0, "2 arrives at the re-snapped point")
	check(absf(s.global_position.y) <= 0.3, "2 it stands on the floor")


# --- 3. Doors ---


func _item_3() -> void:
	var s: Stalker = spawn(Vector3(13.0, 0.0, 3.0), -90.0, &"")
	await wait_frames(2)
	var shoved: Array[float] = [-1.0]
	var opened: Array[float] = [-1.0]
	s.locomotion.door_shoved.connect(func(_d: DoorBase) -> void: shoved[0] = clock())
	var on_open: Callable = func(new_state: StringName, _old: StringName) -> void:
		if new_state == Ids.DOOR_OPEN and opened[0] < 0.0:
			opened[0] = clock()
	door_living.state_changed.connect(on_open)
	var target: Vector3 = Vector3(19.0, 0.0, 3.0)
	s.locomotion.move_to(target, 2.0)
	await wait_until(func() -> bool: return shoved[0] >= 0.0, 6.0)
	check(shoved[0] >= 0.0, "3 door_shoved emitted")
	var stopped_at: Vector3 = s.global_position
	await wait_s(0.95)
	check(s.global_position.distance_to(stopped_at) < 0.01, "3 stands still during the shove")
	check_near(opened[0] - shoved[0], 0.5, 0.05, "3 force_open 0.5 s after door_shoved")
	await wait_s(0.2)
	check(s.global_position.distance_to(stopped_at) > 0.05, "3 moving again after 1.0 s")
	door_living.state_changed.disconnect(on_open)
	await wait_s(4.0)
	check_eq(Level.room_at(s.global_position), Ids.ROOM_LIVING_ROOM, "3 through the shoved door")
	# Locked door: refused, unreachable, never passes.
	s = spawn(Vector3(11.0, 0.0, 3.0), 180.0, &"")
	await wait_frames(2)
	var refused: Array[int] = [0]
	s.locomotion.unreachable.connect(func() -> void: refused[0] += 1)
	check(not s.locomotion.move_to(Vector3(11.0, 0.0, 6.5), 2.0), "3 target behind locked door")
	await wait_s(2.0)
	check_eq(refused[0], 1, "3 unreachable emitted once")
	check(s.global_position.z < 4.0, "3 never passes the locked door")
	# The same with a brain: investigate behind the locked door ends in a search on this side.
	s.force_state(Ids.STALKER_INVESTIGATE, {"target": Vector3(11.0, 0.0, 6.5), "exact": true})
	await wait_s(0.5)
	check_eq(state(), Ids.STALKER_SEARCH, "3 unreachable investigate -> search where it stands")
	check(s.global_position.z < 4.0, "3 still on the hallway side")


# --- 4. Dormant ---


func _item_4() -> void:
	var s: Stalker = spawn(point(&"nest_point"), 0.0, Ids.STALKER_DORMANT, 0)
	await wait_frames(3)
	var t0: float = clock()
	check(s.audio.is_breath_playing(s.audio.sfx_breath_close), "4 dormant breath loop")
	noise(Vector3(3.0, 0.0, 3.0), 0.35)
	check_eq(cue_times(Ids.CUE_S1_STIR, t0).size(), 1, "4 a 0.35 noise fires s1_stir")
	check_eq(sound_count("stalker_stir", t0), 1, "4 stir sound")
	await wait_s(0.5)
	check_eq(sound_count("padlock_rattle", t0), 1, "4 hasp 0.35 s later")
	await wait_s(2.0)
	noise(Vector3(3.0, 0.0, 3.0), 0.35)
	check_eq(cue_times(Ids.CUE_S1_STIR, t0).size(), 1, "4 a second one inside 10 s does not")
	await wait_s(8.0)
	noise(Vector3(3.0, 0.0, 3.0), 0.2)
	check_eq(cue_times(Ids.CUE_S1_STIR, t0).size(), 1, "4 a 0.2 noise does not")
	noise(Vector3(3.0, 0.0, 3.0), 0.35)
	check_eq(cue_times(Ids.CUE_S1_STIR, t0).size(), 2, "4 after the cooldown it stirs again")
	# Forced once, 0.6 s after note_01 is closed (cooldown or not).
	Game.open_note(Ids.ITEM_NOTE_01)
	await wait_frames(2)
	Game.close_note()
	var closed: float = clock()
	await wait_s(0.5)
	check_eq(cue_times(Ids.CUE_S1_STIR, closed).size(), 0, "4 not before 0.6 s")
	await wait_s(0.2)
	check_eq(cue_times(Ids.CUE_S1_STIR, closed).size(), 1, "4 forced stir after note_01")
	check_eq(state(), Ids.STALKER_DORMANT, "4 still dormant")
	check(s.global_position.distance_to(point(&"nest_point")) < 0.1, "4 stays at nest_point")


# --- 5. Breakout ---


func _item_5() -> void:
	var s: Stalker = spawn(point(&"nest_point"), 0.0, Ids.STALKER_DORMANT, 0)
	light_kitchen.switch_to(true)
	await wait_frames(3)
	var t0: float = clock()
	# The real order (breakable.gd): the smash's noise event, then the flag.
	noise(bank.global_position, 1.0, bank, &"bank_smash")
	Game.set_flag(Ids.FLAG_BANK_SMASHED, true)
	check_eq(state(), Ids.STALKER_BREAKOUT, "5 breakout on bank_smashed")
	check_eq(cue_times(Ids.CUE_S1_STIR, t0).size(), 0, "5 the smash itself makes no stir")
	await wait_s(0.5)
	check_eq(sound_count("stalker_stir", t0), 0, "5 no stir sound in the silence")
	check_eq(sound_count("padlock_rattle", t0), 0, "5 no hasp in the silence")
	await wait_s(0.5)
	var loud: Vector3 = Vector3(13.0, 0.0, 3.0)
	noise(Vector3(1.5, 0.0, 1.5), 0.40)
	await wait_s(1.0)
	noise(loud, 0.60)
	var samples: Array[float] = [2.55, 4.0, 5.5, 6.95]
	var at_top: bool = true
	var top: Vector3 = point(&"stair_top_point")
	for t: float in samples:
		await wait_until(func() -> bool: return clock() - t0 >= t, 8.0)
		if s.global_position.distance_to(top) > 0.6:
			at_top = false
	check(at_top, "5 at stair_top_point from 2.5 to 7.0")
	await wait_until(func() -> bool: return clock() - t0 >= 7.2, 2.0)
	var expected: Dictionary = {
		Ids.CUE_S2_STARTED: 0.0,
		Ids.CUE_S2_BLOW_1: 2.5,
		Ids.CUE_S2_BLOW_2: 4.0,
		Ids.CUE_S2_BURST: 5.5,
		Ids.CUE_S2_LIGHT_BURST: 6.5,
		Ids.CUE_S2_EMERGED: 7.0,
	}
	for id: StringName in expected.keys():
		var times: Array[float] = cue_times(id, t0)
		check_eq(times.size(), 1, "5 cue %s once" % id)
		if not times.is_empty():
			check_near(times[0] - t0, float(expected[id]), 0.15, "5 cue %s time" % id)
	var hide_shown: float = -1.0
	for entry: Dictionary in objectives:
		if entry["id"] == &"obj_hide" and float(entry["t"]) >= t0:
			hide_shown = float(entry["t"]) - t0
	check_near(hide_shown, 6.0, 0.15, "5 obj_hide at 6.0")
	check(light_kitchen.is_dying() or not light_kitchen.is_on(), "5 light_kitchen dying at 5.5")
	check_eq(sound_count("stalker_step_", t0, t0 + 6.9), 0, "5 no footsteps in the breakout")
	check_eq(sound_count("stalker_inhale", t0 + 6.9), 1, "5 the inhale at 7.0")
	check_eq(state(), Ids.STALKER_INVESTIGATE, "5 then investigate")
	check_eq(Game.menace, 1, "5 menace 1")
	check(bool(Game.get_flag(Ids.FLAG_STALKER_RELEASED)), "5 flag stalker_released")
	var goal: Vector3 = s.locomotion.get_target()
	check(flat_distance(goal, loud) <= 0.35, "5 heads for the 0.60 noise (%s)" % goal)
	# Only the bank's own smash: it heads for bank_point.
	s = spawn(point(&"nest_point"), 0.0, Ids.STALKER_DORMANT, 0)
	await wait_frames(3)
	noise(bank.global_position, 1.0, bank, &"bank_smash")
	Game.set_flag(Ids.FLAG_BANK_SMASHED, true)
	await wait_s(7.2)
	check_eq(state(), Ids.STALKER_INVESTIGATE, "5 quiet case: investigate")
	goal = s.locomotion.get_target()
	check(flat_distance(goal, point(&"bank_point")) <= 0.35, "5 quiet case heads for bank_point")
	check_near(s.locomotion.speed, 2.6, 0.001, "5 at 2.6 m/s")


# --- 6. Hearing ---


func _item_6() -> void:
	var s: Stalker = spawn(Vector3(8.0, 0.0, 3.0), -90.0, Ids.STALKER_PATROL)
	await wait_frames(2)
	hold_patrol()
	var steps: Array[Dictionary] = []
	s.sub_step_changed.connect(
		func(sub: StringName) -> void: steps.append({"s": sub, "t": clock()})
	)
	noise(Vector3(12.0, 0.0, 3.0), 0.2)
	var t0: float = clock()
	check_eq(s.get_sub_step(), &"listen", "6 faint noise -> listen")
	await wait_s(2.2)
	check_eq(s.get_sub_step(), &"", "6 listen ends")
	check_eq(state(), Ids.STALKER_PATROL, "6 patrol resumes")
	var ended: float = -1.0
	for entry: Dictionary in steps:
		if entry["s"] == &"" and ended < 0.0:
			ended = float(entry["t"])
	check_near(ended - t0, 2.0, 0.1, "6 listen lasts 2.0 s")
	s = spawn(Vector3(8.0, 0.0, 3.0), -90.0, Ids.STALKER_PATROL)
	await wait_frames(2)
	hold_patrol()
	noise(Vector3(12.0, 0.0, 3.0), 0.2)
	await wait_s(1.0)
	check_eq(state(), Ids.STALKER_PATROL, "6 one faint noise: still patrol")
	noise(Vector3(12.0, 0.0, 3.0), 0.2)
	check_eq(state(), Ids.STALKER_INVESTIGATE, "6 two faint noises within 6 s -> investigate")
	s = spawn(Vector3(8.0, 0.0, 3.0), -90.0, Ids.STALKER_PATROL)
	await wait_frames(2)
	hold_patrol()
	var contract: Array[float] = [-1.0]
	s.heard_noise.connect(func(_e: NoiseEvent, p: float) -> void: contract[0] = p)
	noise(Vector3(12.0, 0.0, 3.0), 0.6)
	check_eq(state(), Ids.STALKER_INVESTIGATE, "6 one clear noise -> investigate at once")
	# NoiseBus's formula: 30 x 0.6 x 1.0 (same room) x 1.0 = 18 m; 4 m away -> 1 - 4 / 18.
	check_near(contract[0], 1.0 - 4.0 / 18.0, 0.01, "6 StalkerBase.heard_noise with perceived")
	s = spawn(Vector3(8.0, 0.0, 3.0), -90.0, Ids.STALKER_PATROL)
	await wait_frames(2)
	s.force_state(Ids.STALKER_STAGGER)
	var heard: Array[int] = [0]
	s.senses.noise_heard.connect(func(_e: NoiseEvent, _p: float, _c: bool) -> void: heard[0] += 1)
	s.heard_noise.connect(func(_e: NoiseEvent, _p: float) -> void: heard[0] += 1)
	noise(Vector3(9.0, 0.0, 3.0), 0.6)
	await wait_s(1.0)
	check_eq(heard[0], 0, "6 in stagger nothing is heard")
	check_eq(state(), Ids.STALKER_STAGGER, "6 still staggering")


# --- 7. Sight ---


func _sight_case(
	at: Vector3, yaw: float, player_at: Vector3, player_yaw: float, crouched: bool, torch: bool
) -> Dictionary:
	var s: Stalker = spawn(at, yaw, Ids.STALKER_PATROL)
	await wait_frames(2)
	hold_patrol()
	var result: Dictionary = {"t": -1.0, "cause": &""}
	s.noticed_player.connect(
		func(cause: StringName) -> void:
			if float(result["t"]) < 0.0:
				result["t"] = clock()
				result["cause"] = cause
	)
	var t0: float = clock()
	place_player(player_at, player_yaw, crouched, torch)
	await wait_until(func() -> bool: return float(result["t"]) >= 0.0, 3.0)
	if float(result["t"]) >= 0.0:
		result["t"] = float(result["t"]) - t0
	result["state"] = state()
	return result


func _item_7() -> void:
	var r: Dictionary = await _sight_case(
		Vector3(8.0, 0.0, 3.0), -90.0, Vector3(10.5, 0.0, 3.0), 90.0, false, false
	)
	check_eq(r["state"], Ids.STALKER_CHASE, "7 standing 2.5 m in front in the dark -> chase")
	check_near(float(r["t"]), 0.5, 0.15, "7 after ~0.5 s")
	check_eq(r["cause"], Ids.DEATH_SAW_CLOSE, "7 cause saw_close")
	check_eq(stalker.brain.notice_cause, Ids.DEATH_SAW_CLOSE, "7 cause recorded")
	r = await _sight_case(Vector3(8.0, 0.0, 3.0), -90.0, Vector3(10.5, 0.0, 3.0), 90.0, true, false)
	check(float(r["t"]) < 0.0, "7 crouched at 2.5 m: not noticed in 3 s")
	r = await _sight_case(
		Vector3(3.0, 0.0, 3.0), -90.0, Vector3(15.0, 0.0, 3.0), -90.0, false, true
	)
	check_eq(r["state"], Ids.STALKER_CHASE, "7 flashlight at 12 m -> noticed")
	check_near(float(r["t"]), 1.0, 0.15, "7 after ~1.0 s")
	check_eq(r["cause"], Ids.DEATH_SAW_LIGHT, "7 cause saw_light")
	r = await _sight_case(Vector3(9.0, 0.0, 3.3), 180.0, Vector3(9.0, 0.0, 6.0), 0.0, false, true)
	check(float(r["t"]) < 0.0, "7 behind a wall: never")
	r = await _sight_case(Vector3(11.0, 0.0, 3.3), 180.0, Vector3(11.0, 0.0, 6.0), 0.0, false, true)
	check(float(r["t"]) < 0.0, "7 behind the closed (locked) door: never")
	r = await _sight_case(Vector3(8.0, 0.0, 3.0), -90.0, Vector3(5.5, 0.0, 3.0), 90.0, false, false)
	check(float(r["t"]) < 0.0, "7 behind its back: never")
	r = await _sight_case(Vector3(9.0, 0.0, 3.0), -90.0, Vector3(1.0, 0.0, 3.0), -90.0, false, true)
	check_eq(r["state"], Ids.STALKER_CHASE, "7 beam from behind at 8 m -> noticed")
	check_near(float(r["t"]), 0.3, 0.15, "7 beam after ~0.3 s")
	check_eq(r["cause"], Ids.DEATH_SAW_LIGHT, "7 beam cause saw_light")


# --- 8. Chase and attack ---


func _item_8() -> void:
	var s: Stalker = spawn(Vector3(8.0, 0.0, 3.0), -90.0, &"")
	place_player(Vector3(12.0, 0.0, 3.0), 90.0)
	await wait_frames(2)
	s.brain.notice_cause = Ids.DEATH_SAW_CLOSE
	s.force_state(Ids.STALKER_CHASE)
	check_eq(sound_count("stalker_shriek", clock()), 1, "8 shriek on entry")
	await wait_until(func() -> bool: return state() == Ids.STALKER_ATTACK, 4.0)
	var attack_t: float = clock()
	check_eq(state(), Ids.STALKER_ATTACK, "8 chase -> attack")
	check(flat_distance(s.global_position, player.global_position) <= 1.2, "8 within 1.2 m")
	await wait_until(func() -> bool: return Game.state == Ids.STATE_DEAD, 1.5)
	check_near(clock() - attack_t, 0.6, 0.05, "8 dead 0.6 s after the attack starts")
	check_eq(Game.death_cause, Ids.DEATH_SAW_CLOSE, "8 recorded cause")
	# Within 1.2 m behind a wall: no attack; no line of sight for 3 s -> search.
	s = spawn(Vector3(9.0, 0.0, 3.4), 180.0, &"")
	place_player(Vector3(9.0, 0.0, 4.5), 0.0)
	await wait_frames(2)
	s.force_state(Ids.STALKER_CHASE)
	var start: float = clock()
	var attacked: bool = await wait_until(func() -> bool: return state() == Ids.STALKER_ATTACK, 2.5)
	check(not attacked, "8 behind a wall: no attack")
	check(flat_distance(s.global_position, player.global_position) <= 1.2, "8 (it is within 1.2 m)")
	await wait_until(func() -> bool: return state() == Ids.STALKER_SEARCH, 2.0)
	check_eq(state(), Ids.STALKER_SEARCH, "8 no sight for 3 s -> search")
	check(clock() - start >= 2.95, "8 not before 3.0 s")
	# Behind the locked door: no attack.
	s = spawn(Vector3(11.0, 0.0, 3.5), 180.0, &"")
	place_player(Vector3(11.0, 0.0, 4.5), 0.0)
	await wait_frames(2)
	s.force_state(Ids.STALKER_CHASE)
	attacked = await wait_until(func() -> bool: return state() == Ids.STALKER_ATTACK, 2.0)
	check(not attacked, "8 behind the locked door: no attack")
	# Behind a closed door it shoves it: no attack until the door is open.
	s = spawn(Vector3(15.3, 0.0, 3.0), -90.0, &"")
	place_player(Vector3(16.4, 0.0, 3.0), -90.0)
	await wait_frames(2)
	s.force_state(Ids.STALKER_CHASE)
	var early: bool = false
	for i: int in 25:
		if state() == Ids.STALKER_ATTACK and door_living.blocks_sound():
			early = true
		await get_tree().physics_frame
	check(not early, "8 behind the closed door: no attack while it is closed")
	await wait_until(func() -> bool: return state() == Ids.STALKER_ATTACK, 2.0)
	check(not door_living.blocks_sound(), "8 the door was shoved open first")
