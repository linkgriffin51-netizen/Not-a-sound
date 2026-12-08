extends RefCounted
## Part two of test_playthrough_route.gd: what the route checks at each thing it uses - the title and
## BEGIN, notes, inspect props, doors, storage, pickups, switches, hiding spots - and the sound
## expectations (sound.md Appendix A groups, brief 6.3 loudness). The bot (PlaythroughBot) does the
## playing; these functions only decide what to do next and what must have happened.

const TOL: float = 0.0015  # loudness tolerance

var t: TestCase = null
var bot: PlaythroughBot = null
var main: Main = null


func _init(test: TestCase, playthrough_bot: PlaythroughBot, main_node: Main) -> void:
	t = test
	bot = playthrough_bot
	main = main_node


# ------------------------------------------------------------------ HUD / screens
func hud() -> Hud:
	return main.get_node_or_null(^"HudLayer/HUD") as Hud


func screens() -> Control:
	return main.get_node_or_null(^"ScreenLayer/Screens") as Control


func prompt_text() -> String:
	var h: Hud = hud()
	if h == null or not h.prompt.is_prompt_shown():
		return ""
	return h.prompt.text


func line_text(kind: StringName) -> String:
	var h: Hud = hud()
	if h == null or not h.text_lines.is_line_shown(kind):
		return ""
	return h.text_lines.get_line_text(kind)


# ------------------------------------------------------------------ sound expectations
## A sound of `group` started within [t0, t0 + within_s]. Returns its time or -1.
func expect_sound(t0: float, group: StringName, within_s: float, label: String) -> float:
	for s: Dictionary in bot.sounds_since(t0, group):
		if float(s["t"]) <= t0 + within_s + 0.001:
			return float(s["t"])
	t.check(false, "%s: %s within %.2f s (heard: %s)" % [label, group, within_s, heard(t0)])
	return -1.0


## A noise event tagged `tag` of `loudness` within [t0, t0 + within_s].
func expect_noise(
	t0: float, tag: StringName, loudness: float, within_s: float, label: String
) -> void:
	var got: Array[String] = []
	for n: Dictionary in bot.noises_since(t0, tag):
		if float(n["t"]) > t0 + within_s + 0.001:
			continue
		if absf(float(n["loudness"]) - loudness) <= TOL:
			t.check(true, label)
			return
		got.append("%.3f" % float(n["loudness"]))
	t.check(
		false, "%s: noise %s %.3f within %.2f s (got %s)" % [label, tag, loudness, within_s, got]
	)


## The group plays and its noise event has `loudness` (an EVENT of sound.md).
func expect_event(
	t0: float, group: StringName, loudness: float, within_s: float, label: String
) -> void:
	expect_sound(t0, group, within_s, label)
	expect_noise(t0, group, loudness, within_s, label)


## No noise event at all in [t0, t1].
func expect_quiet(t0: float, t1: float, label: String) -> void:
	var made: Array[String] = []
	for n: Dictionary in bot.noises_since(t0):
		if float(n["t"]) <= t1:
			made.append("%s %.3f" % [n["tag"], n["loudness"]])
	t.check(made.is_empty(), "%s: no noise event (got %s)" % [label, made])


func heard(t0: float) -> Array[String]:
	var out: Array[String] = []
	for s: Dictionary in bot.sounds_since(t0):
		if float(s["t"]) <= t0 + 3.0 and out.size() < 14:
			out.append("%.2f %s" % [float(s["t"]) - t0, s["group"]])
	return out


func expect_prompt(id: StringName, label: String) -> void:
	t.check_eq(prompt_text(), GameText.get_text(GameText.PROMPTS, id), label + ": prompt")


# ------------------------------------------------------------------ title and BEGIN
## The title, its cover, then BEGIN by a real touch; the run starts with its tutorials and sounds.
func begin() -> bool:
	var sc: Control = screens()
	await bot.wait_until(func() -> bool: return float(sc.call(&"get_cover_alpha")) < 0.01, 6.0)
	var button: Button = sc.get_node(^"Title").call(&"get_begin_button") as Button
	t.check(button != null and button.is_visible_in_tree(), "title: BEGIN is shown")
	if button == null:
		return false
	var t0: float = bot.clock_s
	await bot.touch_screen(button.get_global_rect().get_center())
	var started: bool = await bot.wait_until(
		func() -> bool: return Game.state == Ids.STATE_PLAYING, 20.0
	)
	t.check(started, "BEGIN by a real touch starts the run")
	if not started:
		return false
	var t_run: float = bot.clock_s
	expect_sound(t0, &"ui_tap", 0.2, "BEGIN knocks (ui_tap)")
	t.check_eq(Game.player.get_movement_state(), Ids.MOVE_IDLE, "run: the player stands")
	t.check(Game.player.get_flag(Ids.PFLAG_FLASHLIGHT_ON), "run: the torch starts on (brief 2.3)")
	await bot.wait_s(0.5)
	t.check_eq(Level.player_room, &"utility_room", "run: the player starts in utility_room")
	t.check_eq(
		line_text(&"objective"),
		GameText.get_text(GameText.OBJECTIVES, &"obj_start"),
		"run: obj_start shown"
	)
	t.check_eq(
		line_text(&"tutorial"),
		GameText.get_text(GameText.TUTORIALS, &"tut_move"),
		"run: tut_move shown first"
	)
	expect_sound(t_run - 0.1, &"door_slam", 1.0, "run start: the sash drops")
	expect_sound(t_run - 0.1, &"window_rattle", 1.5, "run start: the sash rattles")
	expect_quiet(t_run, t_run + 0.45, "run start: the sash")
	await bot.wait_s(4.0)
	t.check_eq(
		line_text(&"tutorial"),
		GameText.get_text(GameText.TUTORIALS, &"tut_look"),
		"run: tut_look shown next"
	)
	t.check(
		bot.events_since(t_run, "tutorial tut_flashlight").size() == 1, "run: tut_flashlight 4 s in"
	)
	for group: StringName in [&"amb_rain_window", &"metal_tick"]:
		t.check(
			bot.sounds_since(t_run - 0.5, group).size() > 0,
			"run: the utility room emitter %s plays" % group
		)
	return true


# ------------------------------------------------------------------ things in the house
## Reads a note: Read prompt, the pickup sound and its noise, the reading state, then a real tap on
## the screen closes it (ui_note_close).
func read_note(note: Interactable, room: StringName) -> void:
	var id: StringName = note.instance_id
	if not await bot.approach(note, room):
		return
	expect_prompt(&"read", String(id))
	var t0: float = bot.clock_s
	await bot.interact(note)
	t.check_eq(Game.state, Ids.STATE_READING, "%s: reading" % id)
	expect_event(t0, &"note_pickup", 0.03, 0.2, "%s: picked up" % id)
	t.check(Inventory.has_item(id), "%s: in the inventory" % id)
	var screen: Control = screens().get_node(^"Note") as Control
	t.check(
		screen.visible and screen.call(&"get_note_id") == id, "%s: the note screen shows it" % id
	)
	await bot.wait_s(1.5)
	var t1: float = bot.clock_s
	await bot.touch_screen(Vector2(960, 540))
	await bot.wait_s(0.2)
	t.check_eq(Game.state, Ids.STATE_PLAYING, "%s: a tap closes it" % id)
	expect_sound(t1, &"ui_note_close", 0.3, "%s: closed" % id)
	t.check(
		not is_instance_valid(note) or not note.visible, "%s: the note is gone from the world" % id
	)


## An inspect prop: Look prompt, its thought line, its sound and noise.
func inspect(id: StringName, thought: StringName, group: StringName, loudness: float) -> void:
	var item: Interactable = Level.get_by_id(id) as Interactable
	if not await bot.approach(item, item.room_id):
		return
	expect_prompt(&"look", String(id))
	var t0: float = bot.clock_s
	await bot.interact(item)
	await bot.wait_s(0.3)
	expect_event(t0, group, loudness, 0.3, "%s: tried" % id)
	t.check_eq(
		line_text(&"thought"),
		GameText.get_text(GameText.THOUGHTS, thought),
		"%s: %s" % [id, thought]
	)
	await bot.wait_s(0.5)


## A locked door tried by hand: its rattle as an EVENT of `loudness` and its thought line.
func try_locked(id: StringName, room: StringName, group: StringName, thought: StringName) -> void:
	var door: Interactable = Level.get_by_id(id) as Interactable
	if not await bot.approach(door, room):
		return
	var t0: float = bot.clock_s
	await bot.interact(door)
	await bot.wait_s(0.3)
	expect_event(t0, group, 0.30, 0.3, "%s: tried by hand" % id)
	t.check_eq(
		line_text(&"thought"),
		GameText.get_text(GameText.THOUGHTS, thought),
		"%s: %s" % [id, thought]
	)
	await bot.wait_s(0.4)


## A door used the slow way and the fast way, opened and closed each way (brief 5.2, sound.md 4.1);
## it is left open. `room` = the side the bot works from.
func door_both_ways(id: StringName, room: StringName) -> void:
	var door: DoorBase = Level.get_by_id(id) as DoorBase
	var steps: Array[String] = ["slow", "quick", "quick", "slow"]
	if door.get_state() == Ids.DOOR_CLOSED:
		steps.append("slow")
	for mode: String in steps:
		if not await bot.approach(door, room):
			return
		var opening: bool = door.get_state() == Ids.DOOR_CLOSED
		expect_prompt(&"open" if opening else &"close", "%s (%s)" % [id, door.get_state()])
		var label: String = "%s: %s %s" % [id, mode, "open" if opening else "close"]
		var t0: float = bot.clock_s
		var seconds: float = 0.6 if mode == "slow" else 0.0
		await bot.interact(door, seconds)
		var duration: float = 0.3 + 1.8 if mode == "slow" else 0.35
		await bot.wait_until(func() -> bool: return bot.clock_s >= t0 + duration + 0.1, 3.0)
		if mode == "slow" and opening:
			expect_sound(t0, &"door_latch", 0.7, label)
			expect_event(t0, &"door_creak_slow", 0.10, 0.8, label)
		elif mode == "slow":
			var creak_s: float = expect_sound(t0, &"door_creak_slow", 0.7, label)
			expect_noise(t0, &"door_creak_slow", 0.10, 0.7, label)
			expect_sound(
				creak_s + 1.65, &"door_latch", 0.1, label + " (the latch catches at 1.70 s)"
			)
		elif opening:
			expect_sound(t0, &"door_latch", 0.15, label)
			expect_event(t0, &"door_creak_fast", 0.45, 0.15, label)
		else:
			var swing_s: float = expect_sound(t0, &"door_creak_fast", 0.15, label)
			expect_event(swing_s + 0.27, &"door_slam", 0.55, 0.06, label + " (the slam at 0.30 s)")
		var want: StringName = Ids.DOOR_OPEN if opening else Ids.DOOR_CLOSED
		t.check_eq(door.get_state(), want, label + ": done in %.2f s" % duration)
		await bot.wait_s(0.3)


## A drawer or cabinet: opened (quick or slow), everything taken out, closed (quick or slow).
func use_storage(id: StringName, open_quick: bool, close_quick: bool) -> void:
	var box: Storage = Level.get_by_id(id) as Storage
	var cabinet: bool = box.interactable_type == Ids.TYPE_CABINET
	if not await bot.approach(box, box.room_id):
		return
	expect_prompt(&"open", String(id))
	var t0: float = bot.clock_s
	await bot.interact(box, 0.0 if open_quick else 0.6)
	var label: String = "%s: %s open" % [id, "quick" if open_quick else "slow"]
	await bot.wait_until(func() -> bool: return box.is_open() and not box.is_moving(), 2.5)
	await bot.wait_s(0.1)
	t.check(box.is_open(), label + ": open")
	if open_quick:
		expect_event(t0, &"cabinet_snap" if cabinet else &"drawer_yank", 0.30, 0.1, label)
	else:
		var slide_s: float = expect_sound(
			t0, &"cabinet_open" if cabinet else &"drawer_slide", 0.45, label
		)
		expect_noise(t0, &"cabinet_open" if cabinet else &"drawer_slide", 0.06, 0.45, label)
		if not cabinet:
			expect_sound(
				slide_s + 1.12, &"drawer_shut", 0.06, label + " (meets its stop at 1.15 s)"
			)
	await bot.wait_s(0.2)
	while box.has_contents():
		var item: Pickup = box.get_contents()[0]
		await take_from(box, item)
		if box.has_contents() and box.get_contents()[0] == item:
			break  # refused: the caller deals with it
	if not box.has_contents():
		await close_storage(id, close_quick)


## Closes an open drawer or cabinet, quick or slow.
func close_storage(id: StringName, close_quick: bool) -> void:
	var box: Storage = Level.get_by_id(id) as Storage
	var cabinet: bool = box.interactable_type == Ids.TYPE_CABINET
	await bot.aim(box)
	expect_prompt(&"close", String(id))
	var t0: float = bot.clock_s
	await bot.interact(box, 0.0 if close_quick else 0.6)
	var label: String = "%s: %s close" % [id, "quick" if close_quick else "slow"]
	if close_quick:
		expect_event(t0, &"cabinet_snap" if cabinet else &"drawer_shut", 0.30, 0.1, label)
	else:
		expect_event(t0, &"cabinet_open" if cabinet else &"drawer_slide", 0.06, 0.45, label)
	await bot.wait_until(func() -> bool: return not box.is_open() and not box.is_moving(), 2.5)
	t.check(not box.is_open(), label + ": closed")
	await bot.wait_s(0.2)


## Takes `item` out of an open storage: the Take prompt, the item's sound and noise, the inventory.
func take_from(box: Interactable, item: Pickup) -> bool:
	if not await bot.aim(box):
		return false
	var item_id: StringName = item.item_id
	var name: String = String(item.instance_id)
	var amount: int = item.amount
	if not Inventory.can_add(item_id, amount):
		expect_prompt(
			&"carry_full",
			"%s (%s, carrying %d)" % [box.instance_id, item_id, Inventory.count(item_id)]
		)
		var t1: float = bot.clock_s
		await bot.interact(box)
		expect_sound(t1, &"ui_tap", 0.1, "%s: refused" % name)
		expect_quiet(t1, t1 + 0.3, "%s: refused" % name)
		t.check(is_instance_valid(item), "%s: stays in the drawer" % name)
		return false
	expect_prompt(&"take", "%s in %s" % [name, box.instance_id])
	var before: int = Inventory.count(item_id)
	var t0: float = bot.clock_s
	var group: StringName = item.sfx_pickup
	await bot.interact(box)
	expect_event(t0, group, pickup_loudness(item_id), 0.1, "%s: taken" % name)
	t.check_eq(Inventory.count(item_id), before + amount, "%s: inventory %s" % [name, item_id])
	await bot.wait_s(0.3)
	return true


## A pickup lying free (key_study, crowbar, ammo_02).
func take(id: StringName, spot: Vector3 = Vector3.INF) -> void:
	var item: Pickup = Level.get_by_id(id) as Pickup
	if item == null:
		t.check(false, "%s exists" % id)
		return
	if not await bot.approach(item, item.room_id, spot):
		return
	expect_prompt(&"take", String(id))
	var before: int = Inventory.count(item.item_id)
	var item_id: StringName = item.item_id
	var amount: int = item.amount
	var group: StringName = item.sfx_pickup
	var t0: float = bot.clock_s
	await bot.interact(item)
	expect_event(t0, group, pickup_loudness(item_id), 0.1, "%s: taken" % id)
	t.check_eq(Inventory.count(item_id), before + amount, "%s: in the inventory" % id)
	await bot.wait_s(0.3)


func pickup_loudness(item_id: StringName) -> float:
	match item_id:
		Ids.ITEM_KEY_STUDY, Ids.ITEM_KEY_FRONT_DOOR:
			return 0.06
		Ids.ITEM_CROWBAR:
			return 0.25
	return 0.03


## A light switch flipped on and off again: the click (EVENT 0.05; pitch by state), the bulb and the
## room's lit state follow (brief 6.4, sound.md 4.5).
func flip_light(id: StringName) -> void:
	var sw: LightSwitch = Level.get_by_id(id) as LightSwitch
	if not await bot.approach(sw, sw.room_id):
		return
	var bulb: CeilingBulb = sw.get_bulb()
	for i: int in 2:
		expect_prompt(&"switch", String(id))
		var was_on: bool = sw.is_on()
		var t0: float = bot.clock_s
		await bot.interact(sw)
		await bot.wait_s(0.4)
		var label: String = "%s: switched %s" % [id, "off" if was_on else "on"]
		expect_event(t0, &"light_switch", 0.05, 0.1, label)
		t.check_eq(sw.is_on(), not was_on, label)
		t.check_eq(Level.is_room_lit(sw.room_id), not was_on, label + ": the room is lit / dark")
		if bulb != null:
			t.check_eq(bulb.is_lit(), not was_on, label + ": the bulb")
			t.check_eq(
				bulb.get_light().visible and bulb.get_light().light_energy > 0.0,
				not was_on,
				label + ": its light"
			)
		if id == &"light_bathroom" and not was_on:
			var flickers: int = bot.sounds_since(t0, &"bulb_flicker").size()
			t.check(flickers >= 2, "light_bathroom: the tube stutters into life (%d)" % flickers)
		await bot.aim(sw)
