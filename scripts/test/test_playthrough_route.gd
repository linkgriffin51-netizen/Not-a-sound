extends TestCase
## Playthrough, first half: the route, with the stalker held still (see PlaythroughBot for how the bot
## plays). Boots main.tscn, presses BEGIN with a real touch, and walks the real house through the
## player's own controls: every room of both floors, every door both ways (tap and hold) and every
## locked door tried, every drawer, cabinet, pickup, note, switch, hiding spot and inspect prop, the
## flashlight, crouch and sprint - checking the prompt, the result, and every sound and noise event of
## sound.md Appendix A / brief 6.3 on the way. The course of the game (brief 2.1) is followed in order
## up to the bank.
##
## How the stalker is held (the one test-only measure): until the bank it is really dormant (the route
## simply does not smash the bank before it needs the study key). The smash and the whole breakout (S2)
## play for real; the frame it leaves `breakout` the test forces it into `retreat` with a duration of
## a day (StalkerBase.force_state data key `duration`), so it flees to a retreat point and cowers there,
## harmless and deaf to everything below 0.85, while the route goes on. The route makes no house-wide
## noise after that (no shot, no sprint over debris), and it stops before the first board of the
## front door: from there on the stalker must be awake (the second half).
##
## Run: godot --headless --fixed-fps 60 --path P res://scenes/test/test_playthrough_route.tscn
##      [-- --log-dir=<dir>]   (writes sounds.tsv and events.tsv there)

const CHECKS: GDScript = preload("res://scripts/test/test_playthrough_checks.gd")
const MAIN_SCENE: String = "res://scenes/main.tscn"
const BODY: GDScript = preload("res://scripts/test/test_playthrough_body.gd")
const SEED: int = 20261208
const HOLD_S: float = 86400.0

var bot: PlaythroughBot = null
var main: Main = null
var c: RefCounted = null  # test_playthrough_checks.gd
var body: RefCounted = null  # test_playthrough_body.gd
var _held: bool = false
var _debris_kitchen_s: float = INF


func run() -> bool:
	seed(SEED)
	main = (load(MAIN_SCENE) as PackedScene).instantiate() as Main
	add_child(main)
	bot = PlaythroughBot.new()
	add_child(bot)
	bot.start(_log_dir())
	c = CHECKS.new(self, bot, main)
	body = BODY.new(self, bot, c)
	await bot.wait_until(
		func() -> bool: return Game.state == Ids.STATE_TITLE and Level.is_ready, 15.0
	)
	check_eq(Game.state, Ids.STATE_TITLE, "boot: main.tscn shows the title")
	if await c.begin():
		await _route()
	for finding: String in bot.findings:
		check(false, "the bot could not play: " + finding)
	bot.stop()
	main.queue_free()
	await wait_frames(2)
	return true


func _route() -> void:
	var torch: Dictionary = body.drain_mark()
	await _utility_room()
	await _kitchen(torch)
	await _living_room()
	await _foyer()
	await _hallway()
	await _bathroom()
	await _master_bedroom()
	await _child_bedroom()
	await _bank()
	await _study()
	await _cellar()
	await _front_door()
	body.check_all_footsteps(_debris_kitchen_s)


func _hold_stalker(state: StringName, _previous: StringName) -> void:
	if state == Ids.STALKER_INVESTIGATE and not _held:
		_held = true
		bot.log_event("TEST: the stalker is held in retreat (the one test-only measure)")
		Game.stalker.force_state(Ids.STALKER_RETREAT, {"duration": HOLD_S})


# ------------------------------------------------------------------ rooms
func _utility_room() -> void:
	var note: Interactable = Level.get_by_id(&"note_01") as Interactable
	var t0: float = bot.clock_s
	await c.read_note(note, &"utility_room")
	await bot.wait_s(1.0)
	check(
		bot.events_since(t0, "cue s1_stir").size() == 1,
		"note_01: closing it makes the thing below stir once"
	)
	await bot.wait_s(2.0)
	await c.inspect(&"window_utility", &"think_window", &"window_rattle", 0.20)
	await c.inspect(&"back_door_utility", &"think_back_door", &"door_locked_rattle", 0.30)
	await body.turn_sounds()
	await body.torch_toggle()
	await body.hide_cycle(&"hide_utility_locker")
	await c.door_both_ways(&"door_utility", &"utility_room")


func _kitchen(torch: Dictionary) -> void:
	await body.torch_on()
	var note: Interactable = Level.get_by_id(&"note_02") as Interactable
	await c.read_note(note, &"kitchen")
	check_eq(
		c.line_text(&"objective"),
		GameText.get_text(GameText.OBJECTIVES, &"obj_chain"),
		"note_02: obj_chain"
	)
	await c.use_storage(&"drawer_kitchen_1", true, true)
	await c.use_storage(&"drawer_kitchen_2", false, false)
	check_eq(Inventory.count(Ids.ITEM_BATTERY), 1, "battery_01 carried")
	await c.use_storage(&"drawer_kitchen_3", true, false)
	await c.flip_light(&"light_kitchen")
	await c.try_locked(&"door_cellar", &"kitchen", &"padlock_rattle", &"think_cellar_padlock")
	await body.gait_run(Vector3(0.6, 0, 1.4), Vector3(4.2, 0, 1.4), &"walk", "tile")
	body.check_drain(torch, "torch after the kitchen")
	await body.torch_toggle_off()
	await c.door_both_ways(&"door_kitchen_hall", &"kitchen")


func _living_room() -> void:
	await body.cross_creak(&"creaky_living_1", Vector3(2.1, 0, 3.9), Vector3(2.1, 0, 6.0))
	await body.gait_run(Vector3(1.0, 0, 6.3), Vector3(4.9, 0, 6.3), &"crouch", "carpet")
	await c.use_storage(&"drawer_living_room", false, true)
	check_eq(Inventory.count(Ids.ITEM_BATTERY), 2, "battery_03 carried")
	await c.flip_light(&"light_living_room")
	var loop: Array[Vector3] = [
		Vector3(1.3, 0, 6.3), Vector3(4.7, 0, 6.3), Vector3(4.7, 0, 7.1), Vector3(1.3, 0, 7.1)
	]
	await body.sprint_until_winded(loop)
	await body.winded_then_refill(Vector3(3.0, 0, 6.3))
	await body.cross_creak(
		&"creaky_living_2", Vector3(4.7, 0, 6.05), Vector3(6.5, 0, 6.05), &"crouch"
	)


func _foyer() -> void:
	await body.cross_creak(&"creaky_foyer_1", Vector3(6.8, 0, 5.2), Vector3(8.4, 0, 5.2))
	var t0: float = bot.clock_s
	await c.try_locked(&"door_front", &"foyer", &"board_pry_start", &"think_boards")
	check(
		bot.events_since(t0, "objective obj_front_door").size() == 1, "door_front: obj_front_door"
	)
	await c.try_locked(&"door_study", &"foyer", &"door_locked_rattle", &"think_study_locked")
	var t1: float = bot.clock_s
	await bot.walk_points([Vector3(6.5, 0, 7.7), Vector3(8.6, 0, 7.7)] as Array[Vector3])
	c.expect_noise(t1, &"footstep_debris", 0.36, 30.0, "debris_foyer walked over")
	await body.cross_creak(&"creaky_foyer_2", Vector3(8.5, 0, 7.4), Vector3(9.5, 0, 7.4), &"crouch")
	await body.hide_cycle(&"hide_foyer_closet")


func _hallway() -> void:
	await c.flip_light(&"light_hallway")
	await body.cross_creak(&"creaky_hall_1", Vector3(5.75, 0, 3.4), Vector3(7.3, 0, 3.4), &"crouch")
	await body.gait_run(Vector3(6.95, 0, 3.2), Vector3(11.45, 0, 3.2), &"walk", "wood")
	await body.gait_run(Vector3(11.45, 0, 3.2), Vector3(6.95, 0, 3.2), &"crouch", "wood")
	await body.gait_run(Vector3(6.95, 0, 3.2), Vector3(11.45, 0, 3.2), &"sprint", "wood")
	await body.cross_creak(&"creaky_hall_2", Vector3(8.8, 0, 4.0), Vector3(10.3, 0, 4.0))
	await body.hide_cycle(&"hide_hall_closet")
	var t0: float = bot.clock_s
	await bot.walk_points([Vector3(11.0, 0, 3.4), Vector3(13.3, 0, 3.4)] as Array[Vector3])
	c.expect_noise(t0, &"footstep_debris", 0.36, 30.0, "debris_hall walked over")
	var t1: float = bot.clock_s
	await bot.walk_points(
		[Vector3(13.3, 0, 3.4), Vector3(11.0, 0, 3.4)] as Array[Vector3], &"sprint"
	)
	c.expect_noise(t1, &"footstep_debris", 0.864, 30.0, "debris_hall sprinted over (house-wide)")
	await body.winded_then_refill(Vector3(10.5, 0, 3.5))
	await body.cross_creak(
		&"creaky_hall_3", Vector3(13.2, 0, 4.0), Vector3(14.6, 0, 4.0), &"sprint"
	)
	await body.cross_creak(&"creaky_hall_4", Vector3(15.0, 0, 3.4), Vector3(16.1, 0, 3.4))


func _bathroom() -> void:
	await c.door_both_ways(&"door_bathroom", &"hallway")
	await c.flip_light(&"light_bathroom")
	await c.use_storage(&"cabinet_bathroom", true, false)
	check_eq(Inventory.count(Ids.ITEM_BATTERY), 3, "battery_02 carried")


func _master_bedroom() -> void:
	await c.door_both_ways(&"door_master_bedroom", &"hallway")
	await c.flip_light(&"light_master_bedroom")
	await body.cross_creak(&"creaky_master_1", Vector3(15.1, 0, 0.35), Vector3(15.1, 0, -0.95))
	await c.use_storage(&"drawer_master_nightstand_r", false, true)
	await c.read_note(Level.get_by_id(&"note_05") as Interactable, &"master_bedroom")
	# The fourth battery: refused while three are carried, taken after a swap uses one.
	var stand: Storage = Level.get_by_id(&"drawer_master_nightstand_l") as Storage
	await c.use_storage(&"drawer_master_nightstand_l", true, true)
	check(stand.has_contents(), "battery_04: refused with three spares")
	await body.torch_on()
	await bot.wait_s(3.0)
	await body.swap_battery()
	if stand.has_contents():
		await c.take_from(stand, stand.get_contents()[0])
	if stand.is_open():
		await c.close_storage(&"drawer_master_nightstand_l", true)
	check_eq(Inventory.count(Ids.ITEM_BATTERY), 3, "battery_04 carried after the swap")
	await body.torch_toggle_off()
	await body.hide_cycle(&"hide_master_bed")
	await body.hide_cycle(&"hide_master_wardrobe")


func _child_bedroom() -> void:
	await c.door_both_ways(&"door_child_bedroom", &"hallway")
	await c.flip_light(&"light_child_bedroom")
	await c.use_storage(&"drawer_child_dresser", false, false)
	await c.read_note(Level.get_by_id(&"note_03") as Interactable, &"child_bedroom")
	await body.hide_cycle(&"hide_child_bed")
	await body.hide_cycle(&"hide_child_closet")


## Brief 2.1: the bank is smashed (EVENT 1.00), the key drops, the thing breaks out (S2) while the
## player hides; then the stalker is held (see the header).
func _bank() -> void:
	var bank: Interactable = Level.get_by_id(&"piggy_bank") as Interactable
	check_eq(Game.stalker.get_state(), Ids.STALKER_DORMANT, "bank: the thing is still dormant")
	if not await bot.approach(bank, &"child_bedroom"):
		return
	c.expect_prompt(&"smash", "piggy_bank")
	# Deferred: state_changed comes before the new state's enter(), which would undo the force.
	Game.stalker.state_changed.connect(_hold_stalker, CONNECT_DEFERRED)
	var t0: float = bot.clock_s
	await bot.interact(bank, 1.3)
	c.expect_sound(t0 + 0.25, &"cloth_rustle", 0.2, "bank: the wind-up")
	# The hold counts from the press (0.8 s in all, brief 3.3).
	c.expect_event(t0 + 0.7, &"bank_smash", 1.0, 0.2, "bank: smashed after 0.8 s")
	_debris_kitchen_s = bot.clock_s + 5.0
	await bot.wait_s(0.8)
	c.expect_sound(t0 + 1.2, &"key_drop", 0.8, "bank: the key drops")
	check_eq(Game.stalker.get_state(), Ids.STALKER_BREAKOUT, "bank: the breakout starts (S2)")
	await c.take(&"key_study")
	await bot.approach(Level.get_by_id(&"hide_child_closet") as Interactable, &"child_bedroom")
	await bot.interact(Level.get_by_id(&"hide_child_closet") as Interactable)
	await bot.wait_until(func() -> bool: return _held, 40.0)
	for cue: String in [
		"s2_started", "s2_blow_1", "s2_blow_2", "s2_burst", "s2_light_burst", "s2_emerged"
	]:
		check(bot.events_since(t0, "cue " + cue).size() == 1, "S2: cue %s" % cue)
	check(bot.events_since(t0, "objective obj_hide").size() == 1, "S2: obj_hide")
	check(_held, "S2 ended: the stalker came up to investigate")
	await bot.wait_s(1.0)
	await bot.press(Ids.ACT_EXIT_HIDE)
	await bot.wait_s(1.0)


func _study() -> void:
	var door: Interactable = Level.get_by_id(&"door_study") as Interactable
	if not await bot.approach(door, &"foyer"):
		return
	c.expect_prompt(&"unlock", "door_study")
	var t0: float = bot.clock_s
	await bot.interact(door, 1.5)
	c.expect_event(t0 + 0.25, &"door_unlock", 0.15, 0.2, "door_study: unlocked")
	await bot.wait_s(0.5)
	check(Game.get_flag(&"study_unlocked"), "door_study: the study is unlocked")
	await c.door_both_ways(&"door_study", &"foyer")
	await c.flip_light(&"light_study")
	await body.cross_creak(&"creaky_study_1", Vector3(10.9, 0, 7.4), Vector3(12.4, 0, 7.4))
	await c.use_storage(&"drawer_study_desk_l", false, false)
	check(Inventory.has_item(Ids.ITEM_KEY_FRONT_DOOR), "key_front_door carried")
	await c.use_storage(&"drawer_study_desk_r", true, false)
	check(Inventory.has_item(Ids.ITEM_PISTOL), "pistol carried")
	await c.read_note(Level.get_by_id(&"note_04") as Interactable, &"study")
	await _pistol()


func _pistol() -> void:
	var pistol: Pistol = Game.player.find_child("Pistol", true, false) as Pistol
	var t0: float = bot.clock_s
	await bot.press(Ids.ACT_PISTOL)
	await bot.wait_s(0.8)
	c.expect_event(t0, &"pistol_draw", 0.05, 0.1, "pistol: drawn")
	check(pistol.is_drawn(), "pistol: in the hand")
	if pistol.can_reload():
		var full: int = mini(
			pistol.magazine_size, pistol.get_magazine() + Inventory.count(Ids.ITEM_AMMO)
		)
		var t1: float = bot.clock_s
		await bot.press(Ids.ACT_RELOAD)
		await bot.wait_s(2.5)
		c.expect_event(t1, &"reload_mag_out", 0.25, 0.1, "pistol: reload")
		check_eq(pistol.get_magazine(), full, "pistol: reloaded from the reserve")
	var t2: float = bot.clock_s
	await bot.press(Ids.ACT_PISTOL)
	await bot.wait_s(0.8)
	c.expect_event(t2, &"pistol_draw", 0.05, 0.1, "pistol: holstered")
	check(not pistol.is_drawn(), "pistol: away")


func _cellar() -> void:
	# Kitchen debris (from S2) on the way to the cellar door, which the breakout left open.
	await bot.walk_to(Vector3(3.0, 0, 0.55))
	await bot.set_crouched(true)
	await bot.walk_to(Vector3(5.5, -0.2, 0.55), &"crouch")
	await bot.set_crouched(false)
	await body.torch_on()
	var t0: float = bot.clock_s
	await body.gait_run(Vector3(5.5, -0.2, 0.55), Vector3(9.1, -2.45, 0.55), &"walk", "stairs")
	var treads: Array[Dictionary] = bot.noises_since(t0, &"creak_tread")
	check_eq(treads.size(), 3, "stairs down: three creaky treads")
	for n: Dictionary in treads:
		check_near(float(n["loudness"]), 0.32, 0.002, "stairs down: a tread creaks at 0.32")
	await _dark_zone(t0)
	await bot.walk_to(Vector3(9.6, -2.6, 2.0))
	await c.take(&"crowbar")
	await c.take(&"ammo_02")
	var t1: float = bot.clock_s
	await body.gait_run(Vector3(8.9, -2.4, 0.55), Vector3(5.25, -0.02, 0.55), &"crouch", "stairs")
	await bot.wait_until(
		func() -> bool: return bot.events_since(t1, "dark zone out").size() > 0, 3.0
	)
	await bot.wait_s(0.3)
	var out_s: float = INF
	for e: Dictionary in bot.events:
		if float(e["t"]) >= t1 and e["what"] == "dark zone out":
			out_s = float(e["t"])
	check(is_finite(out_s), "dark zone: left on the way up")
	if is_finite(out_s):
		c.expect_sound(
			out_s, &"flashlight_click", 0.1, "dark zone: out of it the torch lights again"
		)
		check_eq(
			bot.noises_since(out_s - 0.01, &"flashlight_click").size(),
			0,
			"dark zone: the relight is no noise"
		)
		check(Game.player.get_flag(Ids.PFLAG_FLASHLIGHT_ON), "dark zone: lit again on the stairs")
	var up: Array[Dictionary] = bot.noises_since(t1, &"creak_tread")
	check_eq(up.size(), 3, "stairs up crouched: three creaky treads")
	for n: Dictionary in up:
		check_near(float(n["loudness"]), 0.10, 0.002, "stairs up crouched: a tread creaks at 0.10")


## The dark zone: the lit torch gutters (three stutters) and dies (EVENT 0.04) with its thought; the
## button gives a glimmer and a click; out of the zone it lights again with a click.
func _dark_zone(t0: float) -> void:
	var p: PlayerBase = Game.player
	check(bot.events_since(t0, "dark zone in").size() >= 1, "dark zone: entered")
	check(bot.sounds_since(t0, &"flashlight_stutter").size() >= 3, "dark zone: the torch stutters")
	c.expect_noise(t0, &"flashlight_die", 0.04, 30.0, "dark zone: the torch dies")
	check(bot.events_since(t0, "thought think_dark_zone").size() == 1, "dark zone: think_dark_zone")
	check(not p.get_flag(Ids.PFLAG_FLASHLIGHT_ON), "dark zone: no light")
	var t1: float = bot.clock_s
	await bot.press(Ids.ACT_FLASHLIGHT)
	await bot.wait_s(0.6)
	c.expect_event(t1, &"flashlight_click", 0.04, 0.1, "dark zone: the button clicks")
	check(bot.sounds_since(t1, &"flashlight_stutter").size() >= 1, "dark zone: a glimmer")
	check(not p.get_flag(Ids.PFLAG_FLASHLIGHT_ON), "dark zone: still no light")


## The end of the first half: the front door asks for the pry bar now carried. The stalker must be
## awake from the first board on.
func _front_door() -> void:
	var door: Interactable = Level.get_by_id(&"door_front") as Interactable
	if not await bot.approach(door, &"foyer"):
		return
	c.expect_prompt(&"pry", "door_front with the crowbar")
	check(Inventory.has_item(Ids.ITEM_CROWBAR), "door_front: the crowbar is carried")
	check_eq(Game.state, Ids.STATE_PLAYING, "the first half ends with the run still going")
	bot.log_event("TEST: first half done at the front door")


func _log_dir() -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--log-dir="):
			return arg.trim_prefix("--log-dir=")
	return ""
