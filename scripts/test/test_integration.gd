extends TestCase
## Full-loop smoke test (tech.md section 11 step 8). Boots main.tscn, then plays the loop twice in a row:
## title -> start_run -> level ready -> stir -> bank smash and breakout -> forced chase death -> restart
## -> hidden through a forced search (S3) -> both items, boards, deadbolt, drag -> escaped -> title.
## It needs every package merged. Before that it reports each missing scene as a TEST FAIL line and stops
## at the first stage that cannot run, instead of crashing.

const MAIN_SCENE: String = "res://scenes/main.tscn"
## "<path> <owning package>", every scene the full loop needs.
const REQUIRED: Array[String] = [
	"res://scenes/level/house.tscn level",
	"res://scenes/player/player.tscn player",
	"res://scenes/gun/pistol.tscn gun",
	"res://scenes/stalker/stalker.tscn stalker",
	"res://scenes/ui/hud.tscn ui",
	"res://scenes/ui/screens.tscn ui",
	"res://scenes/audio/audio_runtime.tscn audio",
	"res://assets/materials/post_retro.tres look",
]
const S2_CUES: Array[StringName] = [
	&"s2_started", &"s2_blow_1", &"s2_blow_2", &"s2_burst", &"s2_light_burst", &"s2_emerged"
]
const LOAD_TIMEOUT_S: float = 20.0

var _main: Main = null
var _played: Array[StringName] = []  # groups of world sounds Sfx.sound_played named, in order
var _cues: Array[StringName] = []
var _rain_db: float = 0.0


func run() -> bool:
	var missing: int = 0
	for line: String in REQUIRED:
		var parts: PackedStringArray = line.split(" ")
		if not ResourceLoader.exists(parts[0]):
			missing += 1
			check(false, "needs %s (package %s), which does not exist yet" % [parts[0], parts[1]])
	if not ResourceLoader.exists(MAIN_SCENE):
		check(false, "needs %s" % MAIN_SCENE)
		return true
	Sfx.sound_played.connect(_on_sound_played)
	Game.cue_fired.connect(_on_cue_fired)
	_main = (load(MAIN_SCENE) as PackedScene).instantiate() as Main
	add_child(_main)
	await wait_s(0.5)
	check_eq(Game.state, Ids.STATE_TITLE, "boot: main.tscn shows the title")
	var rain: int = AudioServer.get_bus_index(&"Rain")
	_rain_db = AudioServer.get_bus_volume_db(rain) if rain >= 0 else 0.0
	if missing > 0:
		check(false, "%d scene(s) missing: the loop stops after the boot checks" % missing)
	else:
		for pass_number: int in [1, 2]:
			if not await _play_loop(pass_number):
				break
	Sfx.sound_played.disconnect(_on_sound_played)
	Game.cue_fired.disconnect(_on_cue_fired)
	_main.queue_free()
	await wait_frames(1)
	return true


## One full loop. Returns false when a stage could not run (the reason is already a failure).
func _play_loop(n: int) -> bool:
	var tag: String = "pass %d: " % n
	Game.start_run()
	if not await _wait_until(
		func() -> bool: return Game.state == Ids.STATE_PLAYING, LOAD_TIMEOUT_S
	):
		check(false, tag + "start_run never reached playing")
		return false
	if not _check_level_ready(tag):
		return false
	var player: PlayerBase = Game.player
	var stalker: StalkerBase = Game.stalker
	# A stir on a 0.35 noise.
	_cues.clear()
	NoiseBus.emit_noise(player.get_feet_position(), 0.35, player, &"test_stir")
	await _wait_until(func() -> bool: return _cues.has(&"s1_stir"), 2.0)
	check(_cues.has(&"s1_stir"), tag + "a 0.35 noise stirs the dormant stalker")
	if not await _smash_bank(tag, player, stalker):
		return false
	# Forced chase next to the player -> dead, then the end-state silence.
	var at_player: Vector3 = player.get_feet_position() + Vector3(0.0, 0.0, 1.0)
	stalker.force_state(Ids.STALKER_CHASE, {"target": at_player})
	await _wait_until(func() -> bool: return Game.state == Ids.STATE_DEAD, 10.0)
	check_eq(Game.state, Ids.STATE_DEAD, tag + "a chase next to the player kills")
	check(Game.death_cause in Ids.DEATH_CAUSES, tag + "death has a cause (%s)" % Game.death_cause)
	await wait_s(Balance.DEATH_CUT_S + 0.2)
	_played.clear()
	await wait_s(2.0)
	check_eq(_played, [] as Array[StringName], tag + "silence after DEATH_CUT_S")
	return await _second_life(tag)


## Restart after the death: everything reset, then hide, escape, back to the title.
func _second_life(tag: String) -> bool:
	Game.start_run()
	if not await _wait_until(
		func() -> bool: return Game.state == Ids.STATE_PLAYING, LOAD_TIMEOUT_S
	):
		check(false, tag + "restart never reached playing")
		return false
	if not _check_level_ready(tag + "restart: "):
		return false
	_check_reset(tag)
	if not await _hide_through_search(tag):
		return false
	if not await _escape(tag):
		return false
	_played.clear()
	await wait_s(1.0)
	check_eq(_played, [] as Array[StringName], tag + "no world sound after escaped")
	Game.go_to_title()
	await _wait_until(func() -> bool: return Level.is_ready, LOAD_TIMEOUT_S)
	await wait_frames(2)
	check_eq(Game.state, Ids.STATE_TITLE, tag + "go_to_title -> title")
	var title_camera: Camera3D = Level.get_point(&"title_camera") as Camera3D
	check(title_camera != null and title_camera.current, tag + "the title camera is current")
	return true


func _check_level_ready(tag: String) -> bool:
	check(Level.is_ready, tag + "level ready")
	check(Game.player != null, tag + "player registered")
	check(Game.stalker != null, tag + "stalker registered")
	var regions: Array[Node] = _main.get_level().find_children(
		"*", "NavigationRegion3D", true, false
	)
	var polygons: int = 0
	for region: Node in regions:
		var mesh: NavigationMesh = (region as NavigationRegion3D).navigation_mesh
		polygons += mesh.get_polygon_count() if mesh != null else 0
	check(polygons > 0, tag + "navmesh present (%d polygons)" % polygons)
	check_eq(_main.get_world_viewport().size, Vector2i(640, 360), tag + "world view 640 x 360")
	check(_main.get_node(^"WorldView").material != null, tag + "post material on the world view")
	return Level.is_ready and Game.player != null and Game.stalker != null


func _smash_bank(tag: String, player: PlayerBase, stalker: StalkerBase) -> bool:
	var bank: Interactable = Level.get_by_id(&"piggy_bank") as Interactable
	var cellar_door: DoorBase = Level.get_by_id(&"door_cellar") as DoorBase
	var bank_point: Node3D = Level.get_point(&"bank_point")
	if bank == null or cellar_door == null or bank_point == null:
		check(false, tag + "piggy_bank, door_cellar and bank_point exist")
		return false
	player.warp_to(bank_point.global_position, 0.0)
	await wait_frames(2)
	_cues.clear()
	_played.clear()
	await _use(bank, player)
	await _wait_until(func() -> bool: return _cues.has(&"s2_emerged"), 10.0)
	var order: Array[StringName] = []
	for cue: StringName in _cues:
		if cue in S2_CUES:
			order.append(cue)
	check_eq(order, S2_CUES, tag + "breakout cues in order")
	check_eq(_played.count(&"cellar_blow"), 2, tag + "each blow heard once")
	check_eq(cellar_door.get_state(), Ids.DOOR_BROKEN, tag + "cellar door broken")
	check(Game.get_flag(Ids.FLAG_STALKER_RELEASED) == true, tag + "stalker released")
	await wait_frames(2)
	var before: float = stalker.global_position.distance_to(bank_point.global_position)
	await wait_s(1.0)
	var after: float = stalker.global_position.distance_to(bank_point.global_position)
	check_eq(stalker.get_state(), Ids.STALKER_INVESTIGATE, tag + "stalker loose (investigate)")
	check(after < before, tag + "stalker heads for bank_point (%.1f -> %.1f m)" % [before, after])
	return true


func _check_reset(tag: String) -> void:
	check_eq(Game.get_flag(Ids.FLAG_BANK_SMASHED), false, tag + "restart clears flags")
	check_eq(Game.menace, 0, tag + "restart resets menace")
	check(Inventory.has_item(Ids.ITEM_FLASHLIGHT), tag + "restart gives the flashlight")
	check(not Inventory.has_item(&"key_study"), tag + "restart empties the inventory")
	check_eq(Game.stalker.get_state(), Ids.STALKER_DORMANT, tag + "stalker dormant again")
	for node: Node in get_tree().get_nodes_in_group(&"sfx_emitters"):
		var emitter: SfxEmitter3D = node as SfxEmitter3D
		if emitter != null and emitter.autostart:
			check(emitter.is_running(), tag + "emitter %s running again" % emitter.name)
	var rain: int = AudioServer.get_bus_index(&"Rain")
	if rain >= 0:
		check_near(AudioServer.get_bus_volume_db(rain), _rain_db, 0.01, tag + "rain bus reset")


func _hide_through_search(tag: String) -> bool:
	var player: PlayerBase = Game.player
	var spot: HidingSpotBase = Level.get_by_id(&"hide_hall_closet") as HidingSpotBase
	if spot == null:
		check(false, tag + "hide_hall_closet exists")
		return false
	player.warp_to(spot.get_exit_position(), 0.0)
	await wait_frames(2)
	player.enter_hiding(spot)
	await _wait_until(func() -> bool: return player.is_hiding(), 5.0)
	check(player.is_hiding(), tag + "player hidden")
	_cues.clear()
	var room_point: Vector3 = spot.get_inspect_position()
	Game.stalker.force_state(Ids.STALKER_SEARCH, {"target": room_point, "duration": 12.0})
	await _wait_until(func() -> bool: return _cues.has(&"s3_lesson_started"), 20.0)
	Controls.press(Ids.ACT_HOLD_BREATH)
	await _wait_until(func() -> bool: return _cues.has(&"s3_lesson_ended"), 20.0)
	Controls.release(Ids.ACT_HOLD_BREATH)
	var s3: Array[StringName] = []
	for cue: StringName in _cues:
		if cue in [&"s3_lesson_started", &"s3_lesson_ended"]:
			s3.append(cue)
	check_eq(s3, [&"s3_lesson_started", &"s3_lesson_ended"], tag + "S3 cues in order")
	check_eq(Game.state, Ids.STATE_PLAYING, tag + "unseen through the search")
	player.exit_hiding()
	await _wait_until(func() -> bool: return not player.is_hiding(), 5.0)
	return Game.state == Ids.STATE_PLAYING


func _escape(tag: String) -> bool:
	var player: PlayerBase = Game.player
	var door: DoorBase = Level.get_by_id(&"door_front") as DoorBase
	if door == null:
		check(false, tag + "door_front exists")
		return false
	Game.stalker.force_state(Ids.STALKER_PATROL)
	Inventory.add_item(Ids.ITEM_CROWBAR)
	Inventory.add_item(Ids.ITEM_KEY_FRONT_DOOR)
	player.warp_to(door.get_doorway_position() + door.get_doorway_normal() * -1.0, 0.0)
	await wait_frames(2)
	var heard: Array[NoiseEvent] = []
	var on_heard: Callable = func(event: NoiseEvent, _p: float) -> void: heard.append(event)
	Game.stalker.heard_noise.connect(on_heard)
	for board: int in 3:
		await _use(door as Interactable, player)
	check_eq(Game.get_flag(Ids.FLAG_BOARDS_LEFT), 0, tag + "three boards off")
	check(heard.size() > 0, tag + "the stalker answers the board noise")
	Game.stalker.heard_noise.disconnect(on_heard)
	await _use(door as Interactable, player)
	check(Game.get_flag(Ids.FLAG_DEADBOLT_UNLOCKED) == true, tag + "deadbolt unlocked")
	Game.stalker.force_state(Ids.STALKER_PATROL)
	await _use(door as Interactable, player)
	check_eq(door.get_state(), Ids.DOOR_OPEN, tag + "front door dragged open")
	player.warp_to(door.get_doorway_position() + door.get_doorway_normal() * 0.6, 0.0)
	await _wait_until(func() -> bool: return Game.state == Ids.STATE_ESCAPED, 3.0)
	check_eq(Game.state, Ids.STATE_ESCAPED, tag + "the exit trigger -> escaped")
	return Game.state == Ids.STATE_ESCAPED


## Uses an interactable through its API the way the player would: tap, quick, or a full hold.
func _use(item: Interactable, player: PlayerBase) -> void:
	match item.get_kind(player):
		Interactable.Kind.HOLD:
			item.hold_begin(player)
			var left_s: float = item.get_hold_duration(player) + 0.1
			while left_s > 0.0 and item.get_hold_progress() < 1.0:
				await wait_frames(1)
				item.hold_tick(player, 1.0 / 60.0)
				left_s -= 1.0 / 60.0
			item.hold_end(player)
		_:
			item.interact(player, Ids.MODE_QUICK)
	await wait_s(0.5)


func _wait_until(condition: Callable, limit_s: float) -> bool:
	var frames: int = int(limit_s * 60.0)
	for i: int in frames:
		if condition.call():
			return true
		await wait_frames(1)
	return condition.call()


## Records world sounds only: clips on the UI bus or on the backend's `end_state_buses` are allowed in
## the end states (tech.md ground rule 8).
func _on_sound_played(group: StringName, clip: SfxClip, _at: Vector3, _loudness: float) -> void:
	var allowed: Array = [&"UI"]
	var backend: SfxBackend = Sfx.get_backend()
	if backend != null and backend.get(&"end_state_buses") is Array:
		allowed.append_array(backend.get(&"end_state_buses"))
	if clip == null or not (clip.bus in allowed or String(clip.bus) in allowed):
		_played.append(group)


func _on_cue_fired(cue_id: StringName) -> void:
	_cues.append(cue_id)
