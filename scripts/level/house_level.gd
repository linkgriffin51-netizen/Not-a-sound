class_name HouseLevel
extends Node3D
## The root of house.tscn (tech.md 6, 7, 8): fills the Environment from LookSettings, gives prop meshes
## their room's render layer, registers the points, bakes the navigation mesh and waits for the map,
## then picks the mode and calls Level.finish_setup(). Title mode (Game state `title`): the title camera
## is current and tracked, its glow is on, the player is hidden and not processing. Play mode: the
## player is tracked and its camera is current. The porch appears on cue front_door_started. Run as the
## current scene (Xogot's "play scene") it starts a run itself and applies `debug_start`.

const SOURCE_GROUP: StringName = &"navigation_mesh_source_group"
const NAV_WAIT_FRAMES: int = 10
const PRESETS: Array[StringName] = [&"start", &"after_breakout", &"armed", &"finale"]
const SCRATCH_PREFIX: String = "ScratchV2"  # P1 V2 decals under kitchen/Props, shown on s2_burst

@export var debug_start: StringName = &"start"  # start, after_breakout, armed, finale (direct run only)
@export var prop_cull_m: float = 0.0  # > 0: visibility_range_end of every prop mesh (level_art B2.2: 24)
@export var add_hud_in_direct_run: bool = true  # direct run: put Main.HUD_SCENE on a CanvasLayer
@export_group("Furnace glow")
@export var furnace_light_path: NodePath = ^"Rooms/cellar/Lights/FurnaceGlow"
@export var furnace_drift: float = 0.15  # level_art A5.4: energy drifts +/-15 %
@export var furnace_drift_hz_min: float = 0.4
@export var furnace_drift_hz_max: float = 0.9
@export_group("Debug start")
@export var finale_distance_m: float = 1.5  # in front of door_front, facing it

## Milliseconds the last navigation bake took (the level test reads it).
var nav_bake_ms: int = 0

var _title_mode: bool = false
var _direct_run: bool = false
var _ready_done: bool = false
var _furnace: OmniLight3D = null
var _furnace_energy: float = 0.0
var _drift_phase: float = 0.0
var _drift_hz: float = 0.6
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

@onready var _environment: WorldEnvironment = get_node_or_null(^"Environment") as WorldEnvironment
@onready var _nav: NavigationRegion3D = get_node_or_null(^"Nav") as NavigationRegion3D
@onready var _rooms: Node3D = get_node_or_null(^"Rooms") as Node3D
@onready var _porch: Node3D = get_node_or_null(^"Porch") as Node3D
@onready var _title_camera: Camera3D = get_node_or_null(^"Points/title_camera") as Camera3D


## The Environment values of tech.md 8 (fog, ambient, background), ambient x brightness.
static func fill_environment(env: Environment, look: LookSettings, brightness: float) -> void:
	env.background_mode = Environment.BG_COLOR
	env.background_color = look.background_color
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = look.ambient_color
	env.ambient_light_energy = look.ambient_energy * brightness
	env.ambient_light_sky_contribution = 0.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.0
	env.fog_enabled = true
	if look.fog_use_depth:
		env.fog_mode = Environment.FOG_MODE_DEPTH
		env.fog_depth_begin = 0.0
		env.fog_depth_end = look.fog_depth_end_m
		env.fog_depth_curve = 1.0
	else:
		env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
		env.fog_density = look.fog_density
	env.fog_light_color = look.background_color
	env.fog_light_energy = 1.0
	env.fog_sun_scatter = 0.0
	env.fog_sky_affect = 1.0
	env.fog_aerial_perspective = 0.0
	env.glow_enabled = false
	env.ssao_enabled = false
	env.ssr_enabled = false
	env.ssil_enabled = false
	env.sdfgi_enabled = false
	env.volumetric_fog_enabled = false
	env.adjustment_enabled = false


func _ready() -> void:
	_apply_environment()
	Settings.changed.connect(_on_settings_changed)
	Game.cue_fired.connect(_on_cue_fired)
	Game.state_changed.connect(_on_game_state_changed)
	_layer_props()
	_register_points()
	if _porch != null:
		_porch.visible = false
	_furnace = get_node_or_null(furnace_light_path) as OmniLight3D
	if _furnace != null:
		_furnace_energy = _furnace.light_energy
	_rng.randomize()
	# Until the bake is done: title mode if the game is on the title screen, so the player never runs.
	_set_title_mode(Game.state == Ids.STATE_TITLE)
	await _bake_navigation()
	if not is_inside_tree():
		return
	_direct_run = is_direct_run()
	_set_title_mode(not _direct_run and Game.state == Ids.STATE_TITLE)
	_ready_done = true
	Level.finish_setup()
	if _direct_run:
		_start_direct_run()


func _process(delta: float) -> void:
	if _furnace == null:
		return
	_drift_phase += TAU * _drift_hz * delta
	if _drift_phase >= TAU:
		_drift_phase -= TAU
		_drift_hz = _rng.randf_range(furnace_drift_hz_min, furnace_drift_hz_max)
	_furnace.light_energy = _furnace_energy * (1.0 + furnace_drift * sin(_drift_phase))


## True when the house is the tree's current scene (run directly in Xogot), not loaded by Main.
func is_direct_run() -> bool:
	return get_tree().current_scene == self


func is_title_mode() -> bool:
	return _title_mode


func get_title_camera() -> Camera3D:
	return _title_camera


## Sets up the state of a debug_start preset (tech.md 7) through Game, Inventory and the contracts.
## Each preset includes the ones before it. Unknown ids do nothing.
func apply_debug_start(preset: StringName) -> void:
	var index: int = PRESETS.find(preset)
	if index <= 0:
		return
	_preset_after_breakout()
	if index >= 2:
		_preset_armed()
	if index >= 3:
		_preset_finale()


func _apply_environment() -> void:
	if _environment == null:
		return
	if _environment.environment == null:
		_environment.environment = Environment.new()
	fill_environment(_environment.environment, LookSettings.get_default(), Settings.brightness)


## Every MeshInstance3D below Rooms/<room_id>/Props gets that room's render layer (tech.md 7).
func _layer_props() -> void:
	if _rooms == null:
		return
	for room: Node in _rooms.get_children():
		var props: Node = room.get_node_or_null(^"Props")
		if props == null:
			continue
		var bit: int = Ids.render_bit(Ids.room_render_layer(StringName(room.name)))
		for node: Node in props.find_children("*", "MeshInstance3D", true, false):
			var mesh: MeshInstance3D = node as MeshInstance3D
			mesh.layers = bit
			if prop_cull_m > 0.0:
				mesh.visibility_range_end = prop_cull_m


func _register_points() -> void:
	var holders: Array[Node] = []
	var global_points: Node = get_node_or_null(^"Points")
	if global_points != null:
		holders.append(global_points)
	if _rooms != null:
		for room: Node in _rooms.get_children():
			var points: Node = room.get_node_or_null(^"Points")
			if points != null:
				holders.append(points)
	for holder: Node in holders:
		for child: Node in holder.get_children():
			if child is Node3D:
				Level.register_point(child as Node3D)


## tech.md 6.2: synchronous bake, then wait until the map has taken the mesh in.
func _bake_navigation() -> void:
	if _nav == null:
		push_error("HouseLevel: no Nav node")
		return
	var map: RID = get_world_3d().navigation_map
	var iteration_before: int = NavigationServer3D.map_get_iteration_id(map)
	var started_ms: int = Time.get_ticks_msec()
	_nav.bake_navigation_mesh(false)
	nav_bake_ms = Time.get_ticks_msec() - started_ms
	var mesh: NavigationMesh = _nav.navigation_mesh
	if mesh == null or mesh.get_polygon_count() == 0:
		push_error("HouseLevel: the navigation mesh has no polygons")
	await get_tree().physics_frame
	var frames: int = 1
	while (
		is_inside_tree()
		and NavigationServer3D.map_get_iteration_id(map) <= iteration_before
		and frames < NAV_WAIT_FRAMES
	):
		await get_tree().physics_frame
		frames += 1
	if is_inside_tree() and NavigationServer3D.map_get_iteration_id(map) <= iteration_before:
		NavigationServer3D.map_force_update(map)


func _set_title_mode(on: bool) -> void:
	_title_mode = on
	var player: PlayerBase = _get_player()
	if player != null:
		player.visible = not on
		player.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT
	if _title_camera != null:
		_title_camera.set_process(on)
		if _title_camera.has_method(&"set_glow"):
			_title_camera.call(&"set_glow", on)
		if on:
			_title_camera.make_current()
		else:
			_title_camera.clear_current(false)
	if on:
		if _title_camera != null:
			Level.set_tracked(_title_camera)
	elif player != null:
		var camera: Camera3D = player.get_camera()
		if camera != null:
			camera.make_current()
		Level.set_tracked(player)


func _get_player() -> PlayerBase:
	return get_node_or_null(^"Player") as PlayerBase


func _start_direct_run() -> void:
	if add_hud_in_direct_run and ResourceLoader.exists(Main.HUD_SCENE):
		var scene: PackedScene = load(Main.HUD_SCENE) as PackedScene
		if scene != null:
			var layer: CanvasLayer = CanvasLayer.new()
			layer.name = "DirectRunHud"
			layer.layer = 10
			add_child(layer)
			layer.add_child(scene.instantiate())
	Game.start_run()
	Game.begin_play()
	apply_debug_start(debug_start)


func _preset_after_breakout() -> void:
	Game.set_flag(Ids.FLAG_STALKER_RELEASED, true)
	Game.set_menace(1)
	# The stalker leaves dormant first: bank_smashed would otherwise start a second breakout (cue
	# s2_started holds every emitter and ducks the ambience until an s2_emerged that never comes).
	_place_stalker(&"patrol_kitchen_1")
	Game.set_flag(Ids.FLAG_BANK_SMASHED, true)
	var bank: Interactable = Level.get_by_id(&"piggy_bank") as Interactable
	if bank != null:
		bank.enabled = false
	var cellar: DoorBase = Level.get_by_id(&"door_cellar") as DoorBase
	if cellar != null:
		cellar.break_open()
	for light_id: StringName in [&"light_kitchen", &"light_hallway"]:
		var light: LightBase = Level.get_by_id(light_id) as LightBase
		if light != null:
			light.burst()
	var debris: HazardZone = Level.get_by_id(&"debris_kitchen") as HazardZone
	if debris != null:
		debris.set_active(true)
	_give(Ids.ITEM_KEY_STUDY, 1, &"key_study")
	_warp_player(&"bank_point")


func _preset_armed() -> void:
	var study: DoorBase = Level.get_by_id(&"door_study") as DoorBase
	if study != null:
		study.set_state(Ids.DOOR_CLOSED)
	Game.set_flag(Ids.FLAG_STUDY_UNLOCKED, true)
	_give(Ids.ITEM_PISTOL, 1, &"pistol")
	_give(Ids.ITEM_AMMO, 2, &"ammo_01")
	_give(Ids.ITEM_KEY_FRONT_DOOR, 1, &"key_front_door")
	_warp_player(&"patrol_study_1")


func _preset_finale() -> void:
	# The flag first: the stalker gives no S6 order for a crowbar taken after S6 has been played.
	Game.set_flag(Ids.FLAG_NEST_RETURN_DONE, true)
	_give(Ids.ITEM_CROWBAR, 1, &"crowbar")
	var door: DoorBase = Level.get_by_id(&"door_front") as DoorBase
	var player: PlayerBase = _get_player()
	if door != null and player != null:
		var doorway: Vector3 = door.get_doorway_position()
		var inward: Vector3 = -door.get_doorway_normal()  # from outside toward room_a (the foyer)
		var spot: Vector3 = doorway + inward * finale_distance_m
		spot.y = doorway.y
		var to_door: Vector3 = doorway - spot
		player.warp_to(spot, rad_to_deg(atan2(-to_door.x, -to_door.z)))
	var stalker: StalkerBase = Game.stalker
	if stalker != null and not stalker.horseshoe_points.is_empty():
		_place_stalker(stalker.horseshoe_points[0])


## Puts an item into the Inventory and frees the pickup that would have handed it out.
func _give(item_id: StringName, amount: int, pickup_id: StringName) -> void:
	Inventory.add_item(item_id, amount)
	var pickup: Node = Level.get_by_id(pickup_id)
	if pickup != null:
		pickup.queue_free()


func _warp_player(point_id: StringName) -> void:
	var point: Node3D = Level.get_point(point_id)
	var player: PlayerBase = _get_player()
	if point == null or player == null:
		return
	player.warp_to(point.global_position, point.global_rotation_degrees.y)


func _place_stalker(point_id: StringName) -> void:
	var point: Node3D = Level.get_point(point_id)
	var stalker: StalkerBase = Game.stalker
	if point == null or stalker == null:
		return
	stalker.global_position = point.global_position
	stalker.force_state(Ids.STALKER_PATROL, {"target": point.global_position})


func _on_settings_changed(key: StringName) -> void:
	if key == &"brightness":
		_apply_environment()


func _on_cue_fired(cue_id: StringName) -> void:
	if cue_id == Ids.CUE_FRONT_DOOR_STARTED and _porch != null:
		_porch.visible = true
	elif cue_id == Ids.CUE_S2_BURST:
		_show_scratches()


func _show_scratches() -> void:
	var props: Node = get_node_or_null(^"Rooms/kitchen/Props")
	if props == null:
		return
	for child: Node in props.get_children():
		if child is Node3D and String(child.name).begins_with(SCRATCH_PREFIX):
			(child as Node3D).visible = true


func _on_game_state_changed(state: StringName, _previous: StringName) -> void:
	if not _ready_done:
		return
	if state == Ids.STATE_TITLE and not _title_mode:
		_set_title_mode(true)
	elif state == Ids.STATE_PLAYING and _title_mode:
		_set_title_mode(false)
