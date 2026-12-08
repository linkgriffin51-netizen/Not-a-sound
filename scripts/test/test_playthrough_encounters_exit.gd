extends RefCounted
## Part four of test_playthrough_encounters.gd: case 7, the way out from the finale start (brief 2.6
## S7, S8, 9.4; sound.md 4.3, 10, 12.1). The bot plays the intended rhythm: hidden in the foyer
## closet while it visits, out when it is far, a board pried in one go, back into the closet before
## it comes (holding its breath while it inspects), three times; then the deadbolt, the drag and the
## step out; the escape screen; back to the title by a touch. `t` is the test.

const SPOT: StringName = &"hide_foyer_closet"
## Where each board lands against the foyer's west wall (level_art A2): boards 1, 2, 3.
const BOARD_REST: Array[Vector3] = [
	Vector3(6.30, 0, 7.84), Vector3(6.30, 0, 7.98), Vector3(6.30, 0, 8.12)
]

## Where the bot stands to work the door: the east side of the working spot, nearest the closet.
const WORK_AT: Vector3 = Vector3(8.63, 0, 7.02)

var t: PlaythroughEncountersTest = null
var door: FrontDoor = null


func _init(test: PlaythroughEncountersTest) -> void:
	t = test


func case_way_out() -> void:
	if not await t.start_preset(&"finale"):
		return
	door = Level.get_by_id(&"door_front") as FrontDoor
	t.check_eq(door.get_boards_left(), 3, "finale start: three boards")
	t.check_eq(Game.menace, 2, "finale start: menace 2")
	t.bot.log_event(
		(
			"TEST: finale start, it is %.1f m of path away (%s), coming to the foyer"
			% [t.stalker_path_m(), t.stalker().get_state()]
		)
	)
	if not await opening():
		return
	var t_last: float = 0.0
	for n: int in range(1, 4):
		if n > 1 and not await sit_out(240.0, t_last):
			return
		var t_free: float = await pry_board(n)
		if not is_finite(t_free):
			return
		t_last = t_free
		if not await t.hide_in(SPOT):
			t.check(false, "the bot could not get back into %s" % SPOT)
			return
		var inside_s: float = t.bot.clock_s - t_free
		t.bot.log_event("TEST: board %d - inside %.2f s after it came free" % [n, inside_s])
		t.check(inside_s <= 3.0, "brief S7: inside within the answer (%.2f s)" % inside_s)
		if n == 1:
			await check_answer(t_free)
	if not await sit_out(300.0, t_last):
		return
	await open_and_go()


## The finale start puts it 5.6 m of path away, walking (menace 2) to the patrol point nearest the
## player's room: foyer_1, half a metre from where the player stands. Standing still there dies in
## about 3 s; walking (0.16) is heard; the foyer closet is seen going in. So: torch off, crouch, and
## creep (0.048) into the dark living room's far corner, out of its way; wait there crouched until it
## is far off on patrol. False if the bot died or it never left.
func opening() -> bool:
	await t.torch(false)
	var corner: Vector3 = Vector3(4.2, 0, 9.2)
	var path: Array[Vector3] = [Vector3(6.6, 0, 6.45), Vector3(5.0, 0, 7.2), corner]
	if not await t.bot.walk_points(path, &"crouch"):
		return false
	await t.bot.face_point(Vector3(6.1, 0, 6.45))
	var s: Stalker = t.stalker()
	var nearest: float = INF
	var t_end: float = t.bot.clock_s + 300.0
	var gone: bool = false
	while t.bot.clock_s < t_end and Game.is_playing():
		nearest = minf(nearest, t.bot.stalker_distance())
		var room: StringName = Level.room_at(s.global_position)
		if (
			s.get_state() == Ids.STALKER_PATROL
			and room != &"foyer"
			and room != &"living_room"
			and t.stalker_path_m() >= 9.0
			and t.bot.clock_s > 8.0
		):
			gone = true
			break
		await t.bot.wait_frames(1)
	t.bot.log_event("TEST: crouched in the living room corner, it came within %.2f m" % nearest)
	t.check(Game.is_playing(), "the opening: alive")
	t.check(gone, "the opening: it goes off on patrol")
	return gone and Game.is_playing()


## Hidden in the closet: holds its breath while it inspects the closet; comes out once it is back on
## patrol after its search (the visit the board at `since` brought), out of the foyer and at least
## 8 m of path away. False if the bot died or it never left.
func sit_out(limit_s: float, since: float) -> bool:
	var s: Stalker = t.stalker()
	var spot: HidingSpotBase = Level.get_by_id(SPOT) as HidingSpotBase
	var holding: bool = false
	var t_end: float = t.bot.clock_s + limit_s
	var gone: bool = false
	while t.bot.clock_s < t_end and Game.is_playing():
		var inspected: bool = s.get_inspected_spot() == spot
		if inspected != holding:
			holding = inspected
			if holding:
				Controls.press(Ids.ACT_HOLD_BREATH)
			else:
				Controls.release(Ids.ACT_HOLD_BREATH)
			t.bot.log_event(
				"%s hold_breath (it inspects the closet)" % ["press" if holding else "release"]
			)
		var room: StringName = Level.room_at(s.global_position)
		if (
			not inspected
			and is_finite(t.event_time(since, "stalker search"))
			and s.get_state() == Ids.STALKER_PATROL
			and room != &"foyer"
			and t.stalker_path_m() >= 8.0
		):
			gone = true
			break
		await t.bot.wait_frames(1)
	if holding:
		Controls.release(Ids.ACT_HOLD_BREATH)
	t.check(Game.is_playing(), "alive in the closet")
	t.check(gone, "it leaves the foyer")
	if not gone or not Game.is_playing():
		return false
	t.bot.log_event(
		"TEST: it is %.1f m of path away on patrol: the bot comes out" % t.stalker_path_m()
	)
	await t.leave_spot()
	return true


## Pries board `n` in one 3.0 s hold; returns the time it came free (INF if it did not).
func pry_board(n: int) -> float:
	if not await t.bot.approach(door, &"foyer", WORK_AT):
		return INF
	t.c.expect_prompt(&"pry", "board %d" % n)
	var t0: float = await hold_until(func() -> bool: return door.get_boards_left() == 3 - n, 4.0)
	var label: String = "board %d" % n
	# A hold is recognised once the tap window (Balance.TAP_MAX_S, 0.3 s) has passed; its progress
	# counts from the press.
	var pry: Dictionary = t.expect_sound_once(
		&"board_pry_start",
		t0 + 0.3,
		0.034,
		door.get_board(4 - n).global_position,
		0.5,
		"brief S7: %s pry begins as the hold is recognised" % label
	)
	t.c.expect_noise(t0, &"board_pry_start", 0.30, 0.4, "brief S7: %s pry noise 0.30" % label)
	var t_p: float = float(pry["t"]) if not pry.is_empty() else t0 + 0.3
	t.expect_sound_once(
		&"board_pry_strain", t_p + 0.15, 0.034, Vector3.INF, 0.0, "sound.md 4.3: %s strain" % label
	)
	var free: Dictionary = t.expect_sound_once(
		&"board_break_free",
		t0 + 3.0,
		0.05,
		Vector3.INF,
		0.0,
		"brief S7: %s comes free after a 3.0 s hold" % label
	)
	if free.is_empty():
		return INF
	var t_free: float = float(free["t"])
	t.c.expect_noise(t_free, &"board_break_free", 0.90, 0.05, "%s: loudness 0.90" % label)
	t.check_eq(door.get_boards_left(), 3 - n, "%s gone" % label)
	t.check_eq(int(Game.get_flag(Ids.FLAG_BOARDS_LEFT, 3)), 3 - n, "%s: the flag" % label)
	if n == 1:
		t.check_eq(Game.menace, 3, "brief S7: menace 3 from the first board")
	await t.bot.wait_until(func() -> bool: return t.bot.clock_s >= t_free + 0.5, 1.0)
	t.expect_sound_once(
		&"board_drop",
		t_free + 0.4,
		0.05,
		BOARD_REST[n - 1] + Vector3.UP * 0.64,
		0.5,
		"sound.md 4.3: %s lands against the west wall" % label
	)
	return t_free


## Holds INTERACT on the door (aimed first) until `done` (or `limit_s`), then lets go at once.
## Returns the time of the press.
func hold_until(done: Callable, limit_s: float) -> float:
	await t.bot.aim(door, 0.6)
	t.bot.log_event("press interact (held) on door_front: %s" % door.get_prompt(Game.player))
	var t_press: float = t.bot.clock_s
	Controls.press(Ids.ACT_INTERACT)
	await t.bot.wait_until(done, limit_s)
	Controls.release(Ids.ACT_INTERACT)
	t.bot.log_event("release interact")
	await t.bot.wait_frames(1)
	return t_press


## S7, the answer to the first board: it stops dead where it is facing the door for 3.0 s (one long
## inhale, silent feet), then investigates the door at the alert speed of menace 3 (3.8 m/s).
func check_answer(t_free: float) -> void:
	var s: Stalker = t.stalker()
	var t_listen: float = t.event_time(t_free - 0.02, "stalker sub-step listen")
	t.check(t_listen - t_free <= 0.1, "brief S7: it stops at once (%s)" % t._t(t_listen - t_free))
	await t.bot.wait_until(func() -> bool: return s.get_state() == Ids.STALKER_INVESTIGATE, 5.0)
	var speed: float = await t.late._measure_speed(1.5)
	t.bot.log_event("TEST: after the answer it came at up to %.2f m/s" % speed)
	t.check_near(speed, 3.8, 0.25, "brief 6.5: alert speed at menace 3")
	var arrived: bool = await t.bot.wait_until(
		func() -> bool: return is_finite(t.event_time(t_free, "stalker search")), 30.0
	)
	var t_inv: float = t.event_time(t_free, "stalker investigate")
	t.check_near(t_inv - t_listen, 3.0, 0.1, "brief S7: the answer holds 3.0 s")
	t.check(
		not t.sounds_in(&"stalker_inhale", t_listen, t_inv).is_empty(),
		"brief S7: one long inhale in the answer"
	)
	var steps: int = 0
	for snd: Dictionary in t.bot.sounds_since(t_listen + 0.1):
		if float(snd["t"]) < t_inv - 0.05 and String(snd["group"]).begins_with("stalker_step_"):
			steps += 1
	t.check_eq(steps, 0, "sound.md 10 silence 12: its feet are silent through the answer")
	t.check(arrived, "it comes to the foyer and searches")
	t.check_eq(Level.room_at(s.global_position), &"foyer", "it searches the foyer")


## The deadbolt (1.5 s), the drag (2.0 s), the step out; the escape screen; the title by a touch.
func open_and_go() -> void:
	if not await t.bot.approach(door, &"foyer", WORK_AT):
		return
	t.c.expect_prompt(&"unlock", "the deadbolt")
	var t0: float = await hold_until(func() -> bool: return door.is_deadbolt_open(), 2.5)
	t.c.expect_event(t0, &"deadbolt_turn", 0.20, 0.4, "brief S7: the deadbolt")
	t.check(door.is_deadbolt_open(), "the deadbolt turned in 1.5 s")
	t.check_near(
		t.event_time(t0, "flag deadbolt_unlocked") - t0, 1.5, 0.05, "the deadbolt takes 1.5 s"
	)
	await t.bot.wait_s(0.1)
	t.c.expect_prompt(&"drag_open", "the drag")
	var t1: float = await hold_until(func() -> bool: return door.get_state() == Ids.DOOR_OPEN, 3.0)
	t.c.expect_event(t1, &"front_door_drag", 0.50, 0.4, "brief S7: the drag")
	var t_start: float = t.event_time(t1, "cue front_door_started")
	var t_open: float = t.event_time(t1, "cue front_door_opened")
	t.check_near(t_start - t1, 0.3, 0.034, "cue front_door_started as the drag hold begins")
	t.check_near(t_open - t1, 2.0, 0.05, "brief S7: the drag takes 2.0 s")
	t.check_eq(door.get_state(), Ids.DOOR_OPEN, "the front door is open")
	await t.bot.walk_to(Vector3(7.95, 0, 8.6), &"walk", 0.2, 5.0)
	var t_e: float = t.event_time(t_open, "game state escaped")
	t.check(is_finite(t_e), "brief S8: crossing the threshold ends the level")
	if not is_finite(t_e):
		return
	await check_escape(t_e)


func check_escape(t_e: float) -> void:
	var run_s: float = Game.run_time_s
	var screen: EscapeScreen = t.c.screens().get_node(^"Escape") as EscapeScreen
	await t.bot.wait_until(func() -> bool: return t.bot.clock_s >= t_e + 3.5, 5.0)
	t.check(screen.visible, "brief 9.4: the escape screen")
	t.check_eq(screen.get_heading_text(), "YOU GOT OUT.", "brief 9.4: the heading")
	t.check_eq(
		screen.get_run_time_text(), DeathScreen.format_time(run_s), "brief 9.4: the run time"
	)
	t.check(screen.get_door_line_alpha() <= 0.0, "no door line before 4 s")
	t.check(not screen.are_buttons_shown(), "no buttons before 6 s")
	await t.bot.wait_until(func() -> bool: return t.bot.clock_s >= t_e + 6.3, 5.0)
	t.expect_sound_once(
		&"escape_door_creak", t_e + 4.0, 0.1, Vector3.INF, 0.0, "sound.md 10: the door creak at 4 s"
	)
	t.check_eq(screen.get_door_line_text(), "You left the door open.", "brief 9.4: the door line")
	t.check(screen.get_door_line_alpha() > 0.0, "the door line fades in after 4 s")
	t.check(screen.are_buttons_shown(), "brief 9.4: buttons after 6 s")
	var after: Array[String] = t.world_sounds(t_e + 0.6, t.bot.clock_s, ["escape_door_creak"])
	t.check(
		after.is_empty(), "sound.md 10 silence 10: nothing but rain after the escape %s" % [after]
	)
	var live: Array[String] = t.live_groups()
	for group: String in live:
		t.check(
			group.begins_with("amb_") or group == "escape_door_creak",
			"sound.md 12.1: after the escape only rain plays (%s)" % group
		)
	var t_touch: float = t.bot.clock_s
	await t.bot.touch_screen(screen.get_title_button().get_global_rect().get_center())
	var back: bool = await t.bot.wait_until(
		func() -> bool: return Game.state == Ids.STATE_TITLE, 10.0
	)
	t.check(back, "TITLE by a touch goes back to the title")
	t.c.expect_sound(t_touch, &"ui_tap", 0.2, "TITLE knocks (ui_tap)")
