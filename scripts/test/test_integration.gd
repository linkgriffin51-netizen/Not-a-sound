extends TestCase
## Full-loop test of the joined game (tech.md section 11 step 8). Boots main.tscn and plays the loop twice
## in a row without relaunching: title (title camera, cover fades) -> BEGIN -> level ready (player and
## stalker registered, navmesh, 640 x 360 view with the post material, the run-start sash, the HUD from
## the first frame) -> a stir on a 0.35 noise -> the pistol at every step (pick up, draw, fire, dry fire,
## reload, hide) -> the bank smashed through its interactable: breakout cues, each blow heard once, cellar
## door broken, the stalker loose and heading for bank_point, shoving the closed doors on its way ->
## forced chase -> dead with a cause, then the silence rule -> TRY AGAIN -> a world identical to the first
## start -> a door shoved by the stalker -> hidden unseen through a forced search (S3 cues in order) ->
## both items, three boards (the stalker answers), deadbolt, drag (the porch appears) -> out through the
## exit trigger -> escaped, the silence rule -> back to the title. Then the debug starts of tech.md 7.
## Part two (HUD, gun, house, snapshot, debug starts) is test_integration_world.gd.

const WORLD: GDScript = preload("res://scripts/test/test_integration_world.gd")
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
const DEBUG_STARTS: Array[StringName] = [&"after_breakout", &"armed", &"finale"]

var _main: Main = null
var _world: RefCounted = null  # test_integration_world.gd
var _played: Array[StringName] = []  # groups of world sounds Sfx.sound_played named, in order
var _played_at: Array[Vector3] = []
var _cues: Array[StringName] = []
var _door_changes: Array[String] = []  # "<door id> <state>"
var _heard: Array[NoiseEvent] = []
var _first_world: Dictionary = {}


func run() -> bool:
	var missing: int = 0
	for line: String in REQUIRED:
		var parts: PackedStringArray = line.split(" ")
		if not ResourceLoader.exists(parts[0]):
			missing += 1
			check(false, "needs %s (package %s), which does not exist yet" % [parts[0], parts[1]])
	if not ResourceLoader.exists(MAIN_SCENE) or missing > 0:
		check(false, "the loop needs main.tscn and every scene above")
		return true
	Sfx.sound_played.connect(_on_sound_played)
	Game.cue_fired.connect(_on_cue_fired)
	Level.door_state_changed.connect(_on_door_state_changed)
	_main = (load(MAIN_SCENE) as PackedScene).instantiate() as Main
	add_child(_main)
	_world = WORLD.new(self, _main)
	await _wait_until(func() -> bool: return Game.state == Ids.STATE_TITLE and Level.is_ready, 10.0)
	check_eq(Game.state, Ids.STATE_TITLE, "boot: main.tscn shows the title")
	_world.check_seam_ui()
	for pass_number: int in [1, 2]:
		if not await _play_loop(pass_number):
			break
	if Game.state == Ids.STATE_TITLE:
		await _debug_starts()
	Sfx.sound_played.disconnect(_on_sound_played)
	Game.cue_fired.disconnect(_on_cue_fired)
	Level.door_state_changed.disconnect(_on_door_state_changed)
	_world = null
	_main.queue_free()
	await wait_frames(1)
	return true


## One full loop, from the title to the title. Returns false when a stage could not run.
func _play_loop(n: int) -> bool:
	var tag: String = "pass %d: " % n
	if not await _title_then_begin(tag):
		return false
	var player: PlayerBase = Game.player
	var stalker: StalkerBase = Game.stalker
	if n == 1:
		_world.check_house(tag)
	# A stir on a 0.35 noise.
	_cues.clear()
	NoiseBus.emit_noise(player.get_feet_position(), 0.35, player, &"test_stir")
	await _wait_until(func() -> bool: return _cues.has(&"s1_stir"), 2.0)
	check(_cues.has(&"s1_stir"), tag + "a 0.35 noise stirs the dormant stalker")
	if n == 1:
		await _walk_the_house(tag)
	await _world.gun_cycle(tag, _played)
	if not await _smash_bank(tag, player, stalker):
		return false
	if not await _die(tag, player, stalker):
		return false
	return await _second_life(tag, n)


## Player meets level: real floors give the footsteps of brief 6.3, a creaky board adds its creak, and
## the cellar's dark_zone puts the torch out and gives it back on the way out (brief S5).
func _walk_the_house(tag: String) -> void:
	var player: PlayerBase = Game.player
	_heard.clear()
	NoiseBus.noise_emitted.connect(_on_noise_emitted)
	player.warp_to(Vector3(8.3, 0.0, 4.0), -90.0)  # hallway (wood), creaky_hall_2 ahead at x 9.5
	await wait_frames(2)
	Controls.set_move(Vector2(0.0, 1.0))
	await wait_s(1.2)
	Controls.set_move(Vector2.ZERO)
	await wait_s(0.5)
	NoiseBus.noise_emitted.disconnect(_on_noise_emitted)
	var steps: Array[float] = []
	var creaks: Array[float] = []
	for event: NoiseEvent in _heard:
		if event.tag == &"footstep_wood":
			steps.append(snappedf(event.loudness, 0.001))
		elif event.tag == &"creak_board":
			creaks.append(snappedf(event.loudness, 0.001))
	check(steps.size() >= 2, tag + "walk: footsteps on the hallway's wood (%s)" % [_heard_tags()])
	check(steps.all(func(v: float) -> bool: return is_equal_approx(v, 0.16)), tag + "walk: 0.16")
	check_eq(creaks, [0.3] as Array[float], tag + "walk: creaky_hall_2 creaks once at 0.30")
	var light: Array[StringName] = []
	var on_thought: Callable = func(id: StringName, _text: String) -> void: light.append(id)
	Game.thought_shown.connect(on_thought)
	check(player.get_flag(Ids.PFLAG_FLASHLIGHT_ON), tag + "dark zone: the torch shines before")
	player.warp_to(Level.get_point(&"stair_foot_point").global_position, 90.0)
	await wait_s(1.0)
	check(
		not player.get_flag(Ids.PFLAG_FLASHLIGHT_ON), tag + "dark zone: the cellar kills the torch"
	)
	check(light.has(&"think_dark_zone"), tag + "dark zone: think_dark_zone shown")
	player.warp_to(Level.get_point(&"patrol_kitchen_1").global_position, 0.0)
	await wait_s(1.0)
	Game.thought_shown.disconnect(on_thought)
	check(player.get_flag(Ids.PFLAG_FLASHLIGHT_ON), tag + "dark zone: it relights on the way out")


func _heard_tags() -> Array[String]:
	var tags: Array[String] = []
	for event: NoiseEvent in _heard:
		tags.append("%s %.3f" % [event.tag, event.loudness])
	return tags


## The title, its cover, then BEGIN as the player presses it; the run comes up in play mode.
func _title_then_begin(tag: String) -> bool:
	_world.check_title_mode(tag)
	var screens: Control = _world.screens()
	await _wait_until(func() -> bool: return float(screens.call(&"get_cover_alpha")) < 0.01, 5.0)
	check(float(screens.call(&"get_cover_alpha")) < 0.01, tag + "title: the cover has faded")
	var begin: Button = screens.get_node(^"Title").call(&"get_begin_button") as Button
	check(begin != null and begin.is_visible_in_tree(), tag + "title: BEGIN shown")
	_played.clear()
	_played_at.clear()
	begin.pressed.emit()
	if not await _wait_until(
		func() -> bool: return Game.state == Ids.STATE_PLAYING, LOAD_TIMEOUT_S
	):
		check(false, tag + "BEGIN never reached playing")
		return false
	await wait_frames(1)
	_world.check_hud_start(tag)
	if not _check_level_ready(tag):
		return false
	_world.check_play_mode(tag)
	_heard.clear()
	NoiseBus.noise_emitted.connect(_on_noise_emitted)
	await wait_s(0.5)
	NoiseBus.noise_emitted.disconnect(_on_noise_emitted)
	_check_sash(tag)
	check_eq(
		_heard_tags(), [] as Array[String], tag + "the sash makes no noise event (brief 13 B3.5)"
	)
	_world.check_run_audio(tag)
	if _first_world.is_empty():
		_first_world = _world.snapshot()
	else:
		_world.check_same_world(tag + "BEGIN again: ", _first_world)
	return true


func _check_sash(tag: String) -> void:
	var window: Node3D = Level.get_by_id(&"window_utility") as Node3D
	var drop: int = _played.find(&"door_slam")
	var rattle: int = _played.find(&"window_rattle")
	check(drop >= 0 and rattle >= 0, tag + "run start: the sash drops and rattles (%s)" % [_played])
	if window != null and drop >= 0 and rattle >= 0:
		check(
			_played_at[drop].distance_to(window.global_position) < 0.1,
			tag + "sash at window_utility"
		)
		check(
			_played_at[rattle].distance_to(window.global_position) < 0.1,
			tag + "rattle at the window"
		)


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
	check_eq(Game.stalker.get_state(), Ids.STALKER_DORMANT, tag + "stalker dormant at the start")
	return Level.is_ready and Game.player != null and Game.stalker != null


func _smash_bank(tag: String, player: PlayerBase, stalker: StalkerBase) -> bool:
	var bank: Interactable = Level.get_by_id(&"piggy_bank") as Interactable
	var cellar_door: DoorBase = Level.get_by_id(&"door_cellar") as DoorBase
	var bank_point: Node3D = Level.get_point(&"bank_point")
	if bank == null or cellar_door == null or bank_point == null:
		check(false, tag + "piggy_bank, door_cellar and bank_point exist")
		return false
	player.warp_to(bank_point.global_position, 90.0)
	await wait_frames(2)
	_cues.clear()
	_played.clear()
	_door_changes.clear()
	await _use(bank, player)
	await _wait_until(func() -> bool: return _cues.has(&"s2_emerged"), 10.0)
	var order: Array[StringName] = []
	for cue: StringName in _cues:
		if cue in S2_CUES:
			order.append(cue)
	check_eq(order, S2_CUES, tag + "breakout cues in order")
	check(
		not _cues.has(&"s1_stir"), tag + "the smash itself does not stir it (S1 ignores the bank)"
	)
	check_eq(_played.count(&"cellar_blow"), 2, tag + "each blow heard once")
	check_eq(_played.count(&"wood_splinter"), 1, tag + "the second blow splits the wood once")
	check_eq(_played.count(&"cellar_door_burst"), 1, tag + "the third blow bursts the door once")
	check_eq(_played.count(&"padlock_skitter"), 1, tag + "the padlock skitters once")
	check_eq(cellar_door.get_state(), Ids.DOOR_BROKEN, tag + "cellar door broken")
	check(_world.door_in_way(cellar_door) == null, tag + "the broken cellar door is not in the way")
	check(Game.get_flag(Ids.FLAG_STALKER_RELEASED) == true, tag + "stalker released")
	await wait_frames(2)
	var before: float = _path_length(stalker.global_position, bank_point.global_position)
	await wait_s(1.0)
	var after: float = _path_length(stalker.global_position, bank_point.global_position)
	check_eq(stalker.get_state(), Ids.STALKER_INVESTIGATE, tag + "stalker loose (investigate)")
	check(
		after < before - 1.0,
		tag + "stalker heads for bank_point (path %.1f -> %.1f m)" % [before, after]
	)
	# Note 4: on its way it meets the closed hall and bedroom doors and shoves them open.
	var bedroom: DoorBase = Level.get_by_id(&"door_child_bedroom") as DoorBase
	await _wait_until(func() -> bool: return bedroom.get_state() == Ids.DOOR_OPEN, 15.0)
	await wait_s(1.2)
	for id: String in ["door_kitchen_hall", "door_child_bedroom"]:
		var door: DoorBase = Level.get_by_id(StringName(id)) as DoorBase
		check(_door_changes.has(id + " open"), tag + "the stalker shoved %s open" % id)
		check(_world.door_in_way(door) == null, tag + id + ": the open leaf is out of the way")
	var shoves: int = _played.count(&"door_shove")
	check(shoves >= 2, tag + "each shove heard (%d)" % shoves)
	return true


## Forced chase next to the player -> dead with a cause, then the end-state silence (ground rule 8).
func _die(tag: String, player: PlayerBase, stalker: StalkerBase) -> bool:
	if Game.state == Ids.STATE_PLAYING:
		var at_player: Vector3 = player.get_feet_position() + Vector3(0.0, 0.0, 1.0)
		stalker.force_state(Ids.STALKER_CHASE, {"target": at_player})
	await _wait_until(func() -> bool: return Game.state == Ids.STATE_DEAD, 10.0)
	check_eq(Game.state, Ids.STATE_DEAD, tag + "the chase kills")
	check(Game.death_cause in Ids.DEATH_CAUSES, tag + "death has a cause (%s)" % Game.death_cause)
	_world.check_gun_agrees(tag, "dead")
	await wait_s(Balance.DEATH_CUT_S + 0.2)
	_world.check_live_voices(tag + "dead: ", false)
	await _check_silence(tag + "dead: ", 3.0)
	var death: Node = _world.screens().get_node(^"Death")
	await _wait_until(func() -> bool: return bool(death.call(&"are_buttons_shown")), 6.0)
	var again: Button = death.call(&"get_try_again_button") as Button
	if again == null or not again.is_visible_in_tree():
		check(false, tag + "TRY AGAIN shown")
		return false
	var old_level: Node = _main.get_level()
	again.pressed.emit()
	if not await _wait_until(
		func() -> bool: return Game.state == Ids.STATE_PLAYING, LOAD_TIMEOUT_S
	):
		check(false, tag + "TRY AGAIN never reached playing")
		return false
	await wait_frames(1)
	_world.check_hud_start(tag + "retry: ")
	check(not is_instance_valid(old_level), tag + "retry: the old level is freed")
	if not _check_level_ready(tag + "retry: "):
		return false
	_played.clear()
	_played_at.clear()
	await wait_s(0.5)
	_check_sash(tag + "retry: ")
	_world.check_run_audio(tag + "retry: ")
	_world.check_same_world(tag + "retry: ", _first_world)
	return true


## Nothing sounds, moves or thinks in the world for `seconds` (ground rule 8).
func _check_silence(tag: String, seconds: float) -> void:
	_played.clear()
	var player: PlayerBase = Game.player
	var stalker: StalkerBase = Game.stalker
	var player_at: Vector3 = player.global_position
	var stalker_at: Vector3 = stalker.global_position
	var stalker_state: StringName = stalker.get_state()
	_heard.clear()
	NoiseBus.noise_emitted.connect(_on_noise_emitted)
	await wait_s(seconds)
	NoiseBus.noise_emitted.disconnect(_on_noise_emitted)
	check_eq(_played, [] as Array[StringName], tag + "no world sound")
	check_eq(_heard.size(), 0, tag + "no noise event")
	check(player.global_position.distance_to(player_at) < 0.01, tag + "the player does not move")
	check(stalker.global_position.distance_to(stalker_at) < 0.01, tag + "the stalker does not move")
	check_eq(stalker.get_state(), stalker_state, tag + "the stalker does not change state")


## After the death: a door the stalker meets, hidden through a search, the finale, the title.
func _second_life(tag: String, n: int) -> bool:
	await _shove_utility_door(tag)
	if not await _hide_through_search(tag):
		return false
	await _shoot_the_stalker(tag)
	if not await _escape(tag, n):
		return false
	await _check_silence(tag + "escaped: ", 1.5)
	_world.check_live_voices(tag + "escaped: ", true)
	var escape: Node = _world.screens().get_node(^"Escape")
	await _wait_until(func() -> bool: return bool(escape.call(&"are_buttons_shown")), 8.0)
	var title: Button = escape.call(&"get_title_button") as Button
	if title == null or not title.is_visible_in_tree():
		check(false, tag + "the escape screen's title button is shown")
		return false
	title.pressed.emit()
	await _wait_until(
		func() -> bool: return Game.state == Ids.STATE_TITLE and Level.is_ready, LOAD_TIMEOUT_S
	)
	await wait_frames(2)
	check_eq(Game.state, Ids.STATE_TITLE, tag + "back to the title")
	var title_camera: Camera3D = Level.get_point(&"title_camera") as Camera3D
	check(title_camera != null and title_camera.current, tag + "the title camera is current")
	return Game.state == Ids.STATE_TITLE


## Note 4: the closed utility door as the stalker meets it from the kitchen: shoved, walked through.
func _shove_utility_door(tag: String) -> void:
	var door: DoorBase = Level.get_by_id(&"door_utility") as DoorBase
	var spawn: Node3D = Level.get_point(&"player_spawn")
	var kitchen: Node3D = Level.get_point(&"patrol_kitchen_1")
	var away: Node3D = Level.get_point(&"patrol_hallway_3")
	if door == null or spawn == null or kitchen == null or away == null:
		check(false, tag + "door_utility, player_spawn and the patrol points exist")
		return
	Game.player.warp_to(away.global_position, 0.0)
	Game.stalker.global_position = kitchen.global_position
	_played.clear()
	_door_changes.clear()
	Game.stalker.force_state(Ids.STALKER_INVESTIGATE, {"target": spawn.global_position})
	await _wait_until(
		func() -> bool: return Level.room_at(Game.stalker.global_position) == &"utility_room", 20.0
	)
	check(_door_changes.has("door_utility open"), tag + "door_utility shoved open")
	check(_played.has(&"door_shove"), tag + "the shove is heard")
	check_eq(
		Level.room_at(Game.stalker.global_position),
		&"utility_room",
		tag + "the stalker walks through"
	)


func _hide_through_search(tag: String) -> bool:
	var player: PlayerBase = Game.player
	var spot: HidingSpotBase = Level.get_by_id(&"hide_hall_closet") as HidingSpotBase
	if spot == null:
		check(false, tag + "hide_hall_closet exists")
		return false
	# Unseen: the stalker is far off while the player gets in.
	var nest: Node3D = Level.get_point(&"nest_point")
	Game.stalker.global_position = nest.global_position
	Game.stalker.force_state(Ids.STALKER_PATROL)
	player.warp_to(spot.get_exit_position(), 0.0)
	await wait_frames(2)
	await _use(spot as Interactable, player)
	await _wait_until(func() -> bool: return player.is_hiding(), 5.0)
	check(player.is_hiding(), tag + "player hidden")
	await wait_s(1.0)
	check(
		_world.shown(Ids.ACT_HOLD_BREATH) and _world.shown(Ids.ACT_EXIT_HIDE),
		tag + "the hiding buttons are shown"
	)
	await wait_s(1.0)
	# The search comes from the far end of the hallway (a forced search starts where it stands).
	Game.stalker.global_position = Level.get_point(&"patrol_hallway_3").global_position
	_cues.clear()
	Game.stalker.force_state(Ids.STALKER_SEARCH, {"target": spot.get_inspect_position()})
	await _wait_until(func() -> bool: return _cues.has(&"s3_lesson_started"), 20.0)
	await wait_frames(2)
	check(_world.touch().is_lesson_pulsing(), tag + "HOLD BREATH pulses during the lesson")
	Controls.press(Ids.ACT_HOLD_BREATH)
	await _wait_until(func() -> bool: return _cues.has(&"s3_lesson_ended"), 20.0)
	Controls.release(Ids.ACT_HOLD_BREATH)
	var s3: Array[StringName] = []
	for cue: StringName in _cues:
		if cue in [&"s3_lesson_started", &"s3_lesson_ended"]:
			s3.append(cue)
	check_eq(s3, [&"s3_lesson_started", &"s3_lesson_ended"], tag + "S3 cues in order")
	check_eq(Game.state, Ids.STATE_PLAYING, tag + "unseen through the search")
	await wait_s(3.0)
	player.exit_hiding()
	await _wait_until(func() -> bool: return not player.is_hiding(), 5.0)
	return Game.state == Ids.STATE_PLAYING


## Gun meets stalker in the real house: the pistol (through Controls) hits the loose stalker 6 m down
## the hallway; it hears the shot first, then reels (stagger 2.5 s) and flees (retreat), brief 6.6.
func _shoot_the_stalker(tag: String) -> void:
	var player: PlayerBase = Game.player
	var stalker: StalkerBase = Game.stalker
	var gun: Node3D = _world.pistol()
	Inventory.add_item(Ids.ITEM_PISTOL)
	Inventory.add_item(Ids.ITEM_AMMO, 2)
	stalker.global_position = Level.get_point(&"nest_point").global_position
	stalker.force_state(Ids.STALKER_PATROL)
	player.warp_to(Vector3(8.5, 0.0, 3.5), -90.0)  # hallway, facing +X along it
	await wait_frames(2)
	await _world.tap(Ids.ACT_PISTOL)
	await wait_s(0.6)
	check_eq(gun.call(&"get_state"), &"ready", tag + "shot: the pistol is drawn")
	stalker.global_position = Vector3(14.5, 0.0, 3.5)
	stalker.force_state(Ids.STALKER_PATROL)
	_heard.clear()
	var hits: Array[int] = []
	var on_hit: Callable = func(count: int) -> void: hits.append(count)
	stalker.was_hit.connect(on_hit)
	stalker.heard_noise.connect(_on_heard)
	await wait_frames(1)
	await _world.tap(Ids.ACT_FIRE)
	stalker.heard_noise.disconnect(_on_heard)
	check_eq(hits.size(), 1, tag + "shot: the stalker 6 m ahead is hit once")
	var shot_heard: bool = _heard.any(func(e: NoiseEvent) -> bool: return e.tag == &"pistol_shot")
	check(shot_heard, tag + "shot: it hears the pistol_shot noise")
	check_eq(stalker.get_state(), Ids.STALKER_STAGGER, tag + "shot: it reels (stagger)")
	await wait_s(2.7)
	stalker.was_hit.disconnect(on_hit)
	check_eq(stalker.get_state(), Ids.STALKER_RETREAT, tag + "shot: then it flees (retreat)")
	check_eq(Game.state, Ids.STATE_PLAYING, tag + "shot: the player lives")
	await _world.tap(Ids.ACT_PISTOL)
	await wait_s(0.5)


## The finale through the interactable API, then out through the exit trigger. Pass 2 fires a shot
## just before the last step out, so the gun's delayed sounds meet the end state.
func _escape(tag: String, n: int) -> bool:
	var player: PlayerBase = Game.player
	var door: DoorBase = Level.get_by_id(&"door_front") as DoorBase
	var stalker: StalkerBase = Game.stalker
	if door == null:
		check(false, tag + "door_front exists")
		return false
	# Both items as the finale debug start gives them, S6 already played out (in this second life
	# the cellar door is still padlocked, so the stalker could not reach its nest).
	Game.set_flag(Ids.FLAG_NEST_RETURN_DONE, true)
	Inventory.add_item(Ids.ITEM_CROWBAR)
	Inventory.add_item(Ids.ITEM_KEY_FRONT_DOOR)
	_send_to_far_end()
	var inward: Vector3 = -door.get_doorway_normal()
	var facing: float = rad_to_deg(atan2(inward.x, inward.z))
	player.warp_to(door.get_doorway_position() + inward * 0.9, facing)
	await wait_frames(2)
	var porch: Node3D = _main.get_level().get_node(^"Porch") as Node3D
	_heard.clear()
	stalker.heard_noise.connect(_on_heard)
	for board: int in 3:
		await _use(door as Interactable, player)
		if board == 0:
			check_eq(Game.menace, 3, tag + "menace 3 after the first board")
			check(_is_answering(), tag + "the stalker answers the first board")
			var at: Vector3 = stalker.global_position
			await wait_s(2.0)
			check(
				stalker.global_position.distance_to(at) < 0.2,
				tag + "it holds still while it answers"
			)
		_send_to_far_end()
	stalker.heard_noise.disconnect(_on_heard)
	check_eq(Game.get_flag(Ids.FLAG_BOARDS_LEFT), 0, tag + "three boards off")
	check(_heard.size() >= 3, tag + "the stalker heard the boards (%d)" % _heard.size())
	await _use(door as Interactable, player)
	check(Game.get_flag(Ids.FLAG_DEADBOLT_UNLOCKED) == true, tag + "deadbolt unlocked")
	check(not porch.visible, tag + "porch still hidden before the drag")
	_send_to_far_end()
	await _use(door as Interactable, player)
	check_eq(door.get_state(), Ids.DOOR_OPEN, tag + "front door dragged open")
	check(porch.visible, tag + "porch shown once the drag started")
	_world.check_board_rests(tag)
	if n == 2:
		await _fire_then_step_out(tag, door)
	else:
		# Walk out through the doorway (the exit trigger sits in the door plane).
		player.warp_to(door.get_doorway_position() + inward * 0.9, facing)
		await wait_frames(2)
		Controls.set_move(Vector2(0.0, 1.0))
		await _wait_until(func() -> bool: return Game.state == Ids.STATE_ESCAPED, 3.0)
		Controls.set_move(Vector2.ZERO)
	check_eq(Game.state, Ids.STATE_ESCAPED, tag + "the exit trigger -> escaped")
	return Game.state == Ids.STATE_ESCAPED


func _fire_then_step_out(tag: String, door: DoorBase) -> void:
	var player: PlayerBase = Game.player
	Inventory.add_item(Ids.ITEM_PISTOL)
	await wait_frames(2)
	await _world.tap(Ids.ACT_PISTOL)
	await wait_s(0.5)
	_played.clear()
	await _world.tap(Ids.ACT_FIRE)
	check(_played.has(&"pistol_shot"), tag + "a last shot before the door")
	var trigger: Node3D = door.get_node(^"ExitTrigger") as Node3D
	var at: Vector3 = trigger.global_position
	player.warp_to(Vector3(at.x, door.get_doorway_position().y, at.z), 0.0)
	await _wait_until(func() -> bool: return Game.state == Ids.STATE_ESCAPED, 1.0)


func _send_to_far_end() -> void:
	var stalker: StalkerBase = Game.stalker
	var far: Node3D = Level.get_point(stalker.horseshoe_points[0])
	stalker.global_position = far.global_position
	stalker.force_state(Ids.STALKER_PATROL)


func _is_answering() -> bool:
	var brain: Object = Game.stalker.get(&"brain") as Object
	return brain != null and bool(brain.get(&"answering"))


## Plays the debug starts of tech.md 7 on runs loaded by Main (note 6).
func _debug_starts() -> void:
	for preset: StringName in DEBUG_STARTS:
		Game.start_run()
		if not await _wait_until(
			func() -> bool: return Game.state == Ids.STATE_PLAYING, LOAD_TIMEOUT_S
		):
			check(false, "debug_start %s: the run never started" % preset)
			return
		await wait_s(0.5)
		await _world.check_debug_start(preset, _cues)
	Game.go_to_title()
	await _wait_until(
		func() -> bool: return Game.state == Ids.STATE_TITLE and Level.is_ready, LOAD_TIMEOUT_S
	)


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


## Length of the navigation path between two points (INF when there is none).
func _path_length(from: Vector3, to: Vector3) -> float:
	var map: RID = Game.stalker.get_world_3d().navigation_map
	var path: PackedVector3Array = NavigationServer3D.map_get_path(
		map,
		NavigationServer3D.map_get_closest_point(map, from),
		NavigationServer3D.map_get_closest_point(map, to),
		true
	)
	if path.is_empty():
		return INF
	var total: float = 0.0
	for i: int in range(1, path.size()):
		total += path[i - 1].distance_to(path[i])
	return total


func _wait_until(condition: Callable, limit_s: float) -> bool:
	var frames: int = int(limit_s * 60.0)
	for i: int in frames:
		if condition.call():
			return true
		await wait_frames(1)
	return condition.call()


## Records world sounds only: clips on the UI bus or on the backend's `end_state_buses` are allowed in
## the end states (tech.md ground rule 8).
func _on_sound_played(group: StringName, clip: SfxClip, at: Vector3, _loudness: float) -> void:
	var allowed: Array = [&"UI"]
	var backend: SfxBackend = Sfx.get_backend()
	if backend != null and backend.get(&"end_state_buses") is Array:
		allowed.append_array(backend.get(&"end_state_buses"))
	if clip == null or not (clip.bus in allowed or String(clip.bus) in allowed):
		_played.append(group)
		_played_at.append(at)


func _on_cue_fired(cue_id: StringName) -> void:
	_cues.append(cue_id)


func _on_door_state_changed(door: DoorBase, state: StringName) -> void:
	_door_changes.append("%s %s" % [door.instance_id, state])


func _on_heard(event: NoiseEvent, _perceived: float) -> void:
	_heard.append(event)


func _on_noise_emitted(event: NoiseEvent) -> void:
	_heard.append(event)
