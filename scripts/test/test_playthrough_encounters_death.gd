extends RefCounted
## Part two of test_playthrough_encounters.gd: cases 3 and 4 (seen going in, caught in the open) and
## the death and RETRY checks the later cases share. `t` is the test: its checks carry the case's name,
## its helpers drive the bot.

var t: PlaythroughEncountersTest = null


func _init(test: PlaythroughEncountersTest) -> void:
	t = test


# ------------------------------------------------------------------ case 3: seen going in
## after_breakout: the bot waits at the hall closet with the torch on; the moment it is sensed it gets
## in. Brief 6.7: it saw the bot go in - it walks straight to the spot and tears it open after 1.0 s
## (sound.md 7.3 inside a spot), death `saw_hiding`.
## after_breakout: lie low in the child's room until it is far off, then to the hall closet's front.
func _to_the_hall_closet() -> bool:
	if not await t.start_preset(&"after_breakout"):
		return false
	await t.torch(false)
	if not await t.open_door(&"door_child_bedroom", &"child_bedroom"):
		return false
	var spot: HidingSpotBase = Level.get_by_id(&"hide_hall_closet") as HidingSpotBase
	var far: Callable = func() -> bool:
		var room: StringName = Level.room_at(t.stalker().global_position)
		return room != &"hallway" and room != &"foyer" and t.stalker_path_m() >= 12.0
	if not await t.lie_low(&"hide_child_closet", far, 240.0, 8.0, 10.0):
		t.check(false, "it goes far off (child's room)")
		return false
	if not await t.bot.walk_points(t.hallway_points(16.1, 11.2)):
		return false
	return await t.bot.approach(spot, &"hallway", spot.get_exit_position())


func case_seen() -> void:
	if not await _to_the_hall_closet():
		return
	var spot: HidingSpotBase = Level.get_by_id(&"hide_hall_closet") as HidingSpotBase
	# Torch off until it is in view down the hallway, then on: it senses the light at up to 14 m.
	var senses: StalkerSenses = t.stalker().senses
	var in_view: Callable = func() -> bool:
		var d: float = t.bot.stalker_distance()
		return senses.can_see_player_line(Game.player) and d <= 12.0 and d >= 4.0 and t.facing_me()
	var seen: bool = await t.bot.wait_until(in_view, 240.0)
	t.check(seen, "it comes into view down the hallway")
	if not seen:
		return
	await t.torch(true)
	var sensed: bool = await t.bot.wait_until(
		func() -> bool: return Game.run_time_s - senses.last_sensed_time_s < 0.05, 3.0
	)
	t.check(sensed, "it senses the torch")
	if not sensed:
		return
	t.bot.log_event(
		(
			"TEST: it senses the bot %.1f m away (%s); the bot gets in"
			% [t.bot.stalker_distance(), t.stalker().get_state()]
		)
	)
	await t.bot.interact(spot)
	var t_in: float = INF
	if await t.bot.wait_until(func() -> bool: return spot.get_occupant() == Game.player, 3.0):
		t_in = t.bot.clock_s
	var torn: bool = await t.bot.wait_until(
		func() -> bool: return is_finite(t.event_time(t_in - 0.1, "stalker attack")), 4.0
	)
	t.check(torn, "brief 6.7: it saw the bot go in -> attack on the spot")
	var t_a: float = t.event_time(t_in - 0.2, "stalker attack")
	t.check(t_a - t_in <= 0.05, "it acts on the entry at once")
	await t.bot.wait_until(func() -> bool: return Game.state == Ids.STATE_DEAD, 15.0)
	var t_d: float = t.event_time(t_a, "PLAYER DIED")
	t.check_eq(Game.death_cause, Ids.DEATH_SAW_HIDING, "the cause is saw_hiding")
	# The tear (sound.md 7.3 inside a hiding spot; T = tear_started).
	var tear_t: float = t_d - 1.0
	t.bot.log_event("TEST: tear at %.2f, death at %.2f" % [tear_t, t_d])
	t.check(
		t._flat(t.stalker().global_position, spot.get_exit_position()) <= 0.8,
		"it tore it open from the stand point"
	)
	t.expect_sound_once(
		&"stalker_snarl",
		tear_t,
		0.05,
		Vector3.INF,
		0.0,
		"7.3 T 0.00 its snarl",
		Vector2(tear_t - 0.1, t_d)
	)
	t.expect_sound_once(
		&"wood_splinter",
		tear_t + 0.40,
		0.05,
		spot.global_position,
		1.2,
		"7.3 T 0.40 the closet torn",
		Vector2(tear_t, t_d)
	)
	t.expect_sound_once(
		&"breath_gasp",
		tear_t + 0.55,
		0.05,
		Vector3.INF,
		0.0,
		"7.3 T 0.55 the gasp",
		Vector2(tear_t, t_d)
	)
	t.check(
		t.bot.noises_since(tear_t, &"breath_gasp").is_empty(),
		"7.3: the gasp of the tear is no noise event"
	)
	t.expect_sound_once(
		&"stalker_attack",
		tear_t + 0.80,
		0.05,
		Vector3.INF,
		0.0,
		"7.3 T 0.80 its attack",
		Vector2(tear_t, t_d)
	)
	await check_death(t_d, Ids.DEATH_SAW_HIDING)


# ------------------------------------------------------------------ case 4: caught in the open
## after_breakout: the bot stands just inside the child's room with the door open and the torch on,
## looking out; when it gives chase the bot slams the door and backs off. Brief 6.1 chase (speed,
## shriek, the door shoved through), 5.5 / sound.md 7.3 the death in the open, the death screen, the
## silence, then RETRY by a touch: a clean new run.
func case_caught() -> void:
	if not await t.start_preset(&"after_breakout"):
		return
	await t.torch(true)
	if not await t.open_door(&"door_child_bedroom", &"child_bedroom"):
		return
	var door: DoorBase = Level.get_by_id(&"door_child_bedroom") as DoorBase
	if not await t.bot.walk_to(Vector3(17.2, 0, 3.7)):
		return
	await t.bot.aim(door)
	var chased: bool = await t.bot.wait_until(
		func() -> bool: return t.stalker().get_state() == Ids.STALKER_CHASE, 180.0
	)
	t.check(chased, "it sees the light and gives chase")
	if not chased:
		return
	var t_c: float = t.bot.clock_s
	var d0: float = t.bot.stalker_distance()
	t.bot.log_event("TEST: chase starts %.1f m away; the bot slams the door" % d0)
	t.expect_sound_once(
		&"stalker_shriek",
		t_c,
		0.05,
		Vector3.INF,
		0.0,
		"8.1 chase: the shriek",
		Vector2(t_c - 0.1, t_c + 0.1)
	)
	t.expect_sound_once(
		&"sting_spotted",
		t_c,
		0.1,
		Vector3.INF,
		0.0,
		"10 T1: the sting",
		Vector2(t_c - 0.1, t_c + 0.2)
	)
	await t.bot.interact(door)
	var slammed: bool = await t.bot.wait_until(
		func() -> bool: return door.get_state() == Ids.DOOR_CLOSED, 1.5
	)
	t.check(slammed, "the bot slams the door in its face")
	if slammed:
		t.c.expect_event(t_c, &"door_slam", 0.55, 1.5, "the slam (EVENT 0.55)")
	await t.bot.walk_to(Vector3(18.6, 0, 4.4))
	await t.bot.face_point(door.get_doorway_position())
	await t.bot.wait_until(func() -> bool: return Game.state == Ids.STATE_DEAD, 20.0)
	var t_d: float = t.event_time(t_c, "PLAYER DIED")
	t.check(is_finite(t_d), "it kills the player")
	if not is_finite(t_d):
		return
	var t_open: float = t.event_time(t_c, "door door_child_bedroom open")
	if slammed:
		t.check(is_finite(t_open) and t_open < t_d, "brief 6.1: it bursts through the closed door")
		t.expect_sound_once(
			&"door_shove",
			t_open,
			1.0,
			door.get_focus_position(),
			1.5,
			"8.1 chase: the shove",
			Vector2(t_c + 0.4, t_d)
		)
		t.expect_sound_once(
			&"wood_splinter",
			t_open,
			1.0,
			door.get_focus_position(),
			1.5,
			"8.1 chase: splinters",
			Vector2(t_c + 0.4, t_d)
		)
	var run_speed: float = t._mean_speed(t_c + 0.5, minf(t_open, t_d) - 0.6)
	t.bot.log_event("TEST: it ran at %.2f m/s" % run_speed)
	t.check_near(run_speed, 4.2, 0.4, "brief 6.5: chase speed at menace 1")
	t.check(
		not t.sounds_in(&"stalker_snarl", t_c + 1.0, t_d).is_empty(),
		"8.1 chase: it snarls as it runs"
	)
	t.check(
		t.sounds_in(&"stalker_breath_rattle", t_c + 0.3, t_d).is_empty(),
		"8.1 chase: no breath loop"
	)
	t.expect_event_at("tension chase", t_c, 0.1, "sound.md 10: level 2 in the chase")
	var t_a: float = t.event_time(t_c, "stalker attack")
	t.check_near(t_d - t_a, 0.6, 0.05, "brief 5.5: the grab takes 0.6 s")
	t.expect_sound_once(
		&"stalker_attack",
		t_a,
		0.05,
		Vector3.INF,
		0.0,
		"8.1: its attack at the grab",
		Vector2(t_a - 0.1, t_d)
	)
	t.check(
		t._flat(t.stalker().global_position, Game.player.global_position) <= 1.3,
		"it grabbed from within 1.2 m"
	)
	t.check_eq(Game.death_cause, Ids.DEATH_SAW_LIGHT, "the cause is saw_light (torch on)")
	await check_death(t_d, Ids.DEATH_SAW_LIGHT)
	await retry_by_touch()


## Brief 5.5 / sound.md 7.3 / tech.md 3.4: the open-death sounds, the cut at 0.9 s, 2.0 s of total
## silence, the line by cause, the time survived, the buttons at 4.4 s; no world sound after the cut.
func check_death(t_d: float, cause: StringName) -> void:
	var run_s: float = Game.run_time_s
	var torch_lit: bool = true
	for e: Dictionary in t.bot.events:
		if float(e["t"]) <= t_d and String(e["what"]).begins_with("player flag flashlight_on"):
			torch_lit = String(e["what"]).ends_with(" on")
	await t.bot.wait_until(func() -> bool: return t.bot.clock_s >= t_d + 4.6, 6.0)
	t.expect_sound_once(
		&"stalker_shriek",
		t_d,
		0.05,
		t.stalker().get_head_position(),
		1.0,
		"7.3 death 0.00 its shriek",
		Vector2(t_d - 0.01, t_d + 1.0)
	)
	# The torch dies at 0.3 s if it was still lit (a hidden player's is already off, brief 7).
	if torch_lit:
		t.expect_sound_once(
			&"flashlight_die",
			t_d + 0.3,
			0.05,
			Vector3.INF,
			0.0,
			"7.3 death 0.30 the torch dies",
			Vector2(t_d, t_d + 1.0)
		)
	t.expect_sound_once(
		&"death_crack",
		t_d + 0.55,
		0.05,
		Vector3.INF,
		0.0,
		"7.3 death 0.55 the crack",
		Vector2(t_d, t_d + 1.0)
	)
	var after_cut: Array[String] = []
	for s: Dictionary in t.bot.sounds_since(t_d + Balance.DEATH_CUT_S + 0.02):
		if float(s["t"]) > t_d + 4.5:
			continue
		if s["group"] == &"death_drone":
			continue
		after_cut.append(
			"%.2f %s%s" % [float(s["t"]) - t_d, s["group"], " (refused)" if s["blocked"] else ""]
		)
	t.check(
		after_cut.is_empty(),
		"ground rule 8: nothing is played after the cut (asked for: %s)" % [after_cut]
	)
	var drone: Array[Dictionary] = t.sounds_in(&"death_drone", t_d, t_d + 4.5)
	t.check(
		drone.size() == 1 and absf(float(drone[0]["t"]) - t_d - 2.9) <= 0.05,
		"7.3: the death drone at 2.9 s"
	)
	var live: Array[String] = t.live_groups()
	t.check(
		live.size() == 1 and live[0] == "death_drone",
		"after the cut only the death drone sounds (%s)" % [live]
	)
	var death: DeathScreen = t.c.screens().get_node(^"Death") as DeathScreen
	t.check(death.is_visible_in_tree(), "the death screen shows")
	t.check_eq(
		death.get_line_text(),
		GameText.get_text(GameText.DEATH_LINES, cause),
		"the death line for %s" % cause
	)
	t.check_eq(
		death.get_time_text(),
		(
			"%s %s"
			% [GameText.get_text(GameText.SCREEN, &"time_survived"), DeathScreen.format_time(run_s)]
		),
		"the time survived"
	)
	t.check(death.are_buttons_shown(), "the buttons at 4.4 s")
	t.bot.log_event(
		'TEST: death screen "%s" / "%s"' % [death.get_line_text(), death.get_time_text()]
	)


## RETRY by a real touch on the button: a clean new run (brief 5.5 "full restart").
func retry_by_touch() -> void:
	var death: DeathScreen = t.c.screens().get_node(^"Death") as DeathScreen
	var button: Button = death.get_try_again_button()
	var t0: float = t.bot.clock_s
	await t.bot.touch_screen(button.get_global_rect().get_center())
	var ok: bool = await t.bot.wait_until(
		func() -> bool: return Game.state == Ids.STATE_PLAYING, 30.0
	)
	t.check(ok, "TRY AGAIN by a touch starts a new run")
	if not ok:
		return
	t.c.expect_sound(t0, &"ui_tap", 0.2, "TRY AGAIN knocks (ui_tap)")
	var t_run: float = t.bot.clock_s
	t.check_near(Game.player.get_battery_ratio(), 1.0, 0.005, "new run: the battery full")
	await t.bot.wait_s(5.0)
	check_fresh_run(t_run)


## Everything as at the start of a run (brief 2.3, 3.2, 6.4; tech.md 3.4 start_run).
func check_fresh_run(t_run: float) -> void:
	var p: PlayerBase = Game.player
	for item: StringName in [
		Ids.ITEM_BATTERY,
		Ids.ITEM_AMMO,
		Ids.ITEM_PISTOL,
		Ids.ITEM_KEY_STUDY,
		Ids.ITEM_KEY_FRONT_DOOR,
		Ids.ITEM_CROWBAR
	]:
		t.check_eq(Inventory.count(item), 0, "new run: no %s" % item)
	for flag: StringName in [
		Ids.FLAG_BANK_SMASHED,
		Ids.FLAG_STALKER_RELEASED,
		Ids.FLAG_STUDY_UNLOCKED,
		Ids.FLAG_HAS_PISTOL
	]:
		t.check(not bool(Game.get_flag(flag)), "new run: %s cleared" % flag)
	t.check_eq(int(Game.get_flag(Ids.FLAG_BOARDS_LEFT, 3)), 3, "new run: three boards")
	t.check_eq(Game.menace, 0, "new run: menace 0")
	var doors: Dictionary = {
		&"door_utility": Ids.DOOR_CLOSED,
		&"door_kitchen_hall": Ids.DOOR_CLOSED,
		&"door_child_bedroom": Ids.DOOR_CLOSED,
		&"door_bathroom": Ids.DOOR_OPEN,
		&"door_master_bedroom": Ids.DOOR_OPEN,
		&"door_study": Ids.DOOR_LOCKED,
		&"door_cellar": Ids.DOOR_LOCKED,
		&"door_front": Ids.DOOR_LOCKED,
	}
	for id: StringName in doors.keys():
		t.check_eq((Level.get_by_id(id) as DoorBase).get_state(), doors[id], "new run: %s" % id)
	for light: LightBase in Level.get_lights():
		var on: bool = (
			light.instance_id == &"light_kitchen" or light.instance_id == &"light_hallway"
		)
		t.check_eq(
			light.get_state(),
			Ids.LIGHT_ON if on else Ids.LIGHT_OFF,
			"new run: %s" % light.instance_id
		)
	for id: StringName in [
		&"battery_01",
		&"battery_02",
		&"battery_03",
		&"battery_04",
		&"ammo_01",
		&"ammo_02",
		&"pistol",
		&"key_front_door",
		&"key_study",
		&"crowbar",
		&"note_01",
		&"note_02",
		&"note_03",
		&"note_04",
		&"note_05",
		&"piggy_bank"
	]:
		t.check(Level.get_by_id(id) != null, "new run: %s is back" % id)
	var s: Stalker = t.stalker()
	t.check_eq(s.get_state(), Ids.STALKER_DORMANT, "new run: the stalker sleeps again")
	t.check(
		t._flat(s.global_position, Level.get_point(&"nest_point").global_position) < 0.5,
		"new run: at its nest"
	)
	t.check_eq(Level.player_room, &"utility_room", "new run: the player in utility_room")
	t.check(p.get_flag(Ids.PFLAG_FLASHLIGHT_ON), "new run: the torch on")
	t.check(not p.is_hiding() and p.get_movement_state() == Ids.MOVE_IDLE, "new run: standing")
	for group: StringName in [&"amb_rain_window", &"metal_tick"]:
		t.check(
			not t.sounds_in(group, t_run - 0.5, t.bot.clock_s).is_empty(),
			"new run: the emitter %s sounds" % group
		)
	var live: Array[String] = t.live_groups()
	t.check(live.has("amb_rain_window"), "new run: the rain on the window is live (%s)" % [live])
	t.check(live.has("stalker_breath_close"), "new run: its sleeping breath behind the cellar door")
	var hud: Hud = t.c.hud()
	t.check(not hud.status_panel.is_ammo_shown(), "new run: no ammo on the HUD")
	t.check(not hud.touch_controls.is_lesson_pulsing(), "new run: HOLD BREATH not pulsing")
	t.check_eq(
		t.c.line_text(&"objective"),
		GameText.get_text(GameText.OBJECTIVES, &"obj_start"),
		"new run: obj_start"
	)
	t.check_eq(t.director().tension.get_level(), 0, "new run: no tension")
	t.check(
		not (t.c.screens().get_node(^"Death") as Control).is_visible_in_tree(),
		"new run: the death screen is gone"
	)
