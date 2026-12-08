extends RefCounted
## Part three of test_playthrough_route.gd: the player's own body - footsteps by surface and gait
## (counted over measured distances), creaks, stairs, turning and stance sounds, sprint and stamina
## with its breath, the flashlight (clicks, drain against the HUD, the swap, the dark zone) and the
## hiding spots (enter, look round, peek, breath held to the gasp, leave). Numbers: brief 5.1, 5.3,
## 6.3, 7; sounds: sound.md 3.1, 4.7, 6, 7.1.

## Walk loudness per surface (brief 6.3) and the gait factors / strides / speeds (brief 5.1).
const WALK_LOUDNESS: Dictionary = {
	"carpet": 0.08, "concrete": 0.14, "wood": 0.16, "tile": 0.18, "stairs": 0.22, "debris": 0.36
}
const FACTOR: Dictionary = {&"walk": 1.0, &"crouch": 0.3, &"sprint": 2.4}
const STRIDE: Dictionary = {&"walk": 1.0, &"crouch": 0.7, &"sprint": 1.5}
## On the stair ramp: 6 / 4 / 12 footsteps a flight (brief 5.1 note, horizontal distance).
const STAIRS_STRIDE: Dictionary = {&"walk": 0.667, &"crouch": 0.333, &"sprint": 1.0}
const SPEED: Dictionary = {&"walk": 2.2, &"crouch": 1.1, &"sprint": 4.6}
const CREAK_BOARD: Dictionary = {&"crouch": 0.08, &"walk": 0.30, &"sprint": 0.45}
const CREAK_TREAD: Dictionary = {&"crouch": 0.10, &"walk": 0.32, &"sprint": 0.50}
const HIDE_GROUP: Dictionary = {
	"closet": &"closet_door", "locker": &"locker_door", "under_bed": &"under_bed_slide"
}
const HIDE_LOUDNESS: Dictionary = {"closet": 0.15, "locker": 0.30, "under_bed": 0.05}

## Floor rectangles of level_art A1.1, A1.4, A1.5, A4, A5.5 (ground floor), first match wins:
## [surface, x0, x1, z0, z1]. Kitchen debris exists from S2 on; the cellar is checked apart.
const FLOOR_RECTS: Array = [
	["stairs", 5.2, 9.2, 0.0, 1.1],
	["debris", 7.0, 8.2, 7.2, 8.2],
	["debris", 11.6, 12.8, 2.9, 3.86],
	["wood", 5.0, 5.2, 3.25, 4.15],
	["wood", 1.6, 3.4, 4.5, 4.7],
	["tile", -3.2, 5.2, 0.0, 4.5],
	["tile", 13.6, 16.2, 4.7, 7.7],
	["carpet", 16.3, 19.9, 1.7, 5.7],
	["carpet", 0.8, 5.2, 5.5, 8.9],
	["carpet", 12.4, 15.4, 0.3, 2.3],
]

var t: TestCase = null
var bot: PlaythroughBot = null
var c: RefCounted = null  # test_playthrough_checks.gd
## Surfaces whose footsteps were counted (gait runs) and seen (anywhere).
var surfaces_seen: Dictionary = {}


func _init(test: TestCase, playthrough_bot: PlaythroughBot, checks: RefCounted) -> void:
	t = test
	bot = playthrough_bot
	c = checks


# ------------------------------------------------------------------ footsteps
## Stands still at `a` for 1.2 s, then goes to `b` in `gait`; the footsteps on the way are all
## footstep_<surface> at the brief's loudness, as many as the distance gives, at the gait's cadence.
func gait_run(a: Vector3, b: Vector3, gait: StringName, surface: String) -> void:
	var label: String = "footsteps %s on %s" % [gait, surface]
	if not await bot.walk_to(a):
		return
	await bot.set_crouched(gait == &"crouch")
	await bot.look_at_point(b + Vector3.UP * 1.3)
	await bot.wait_s(1.2)
	var p: PlayerBase = Game.player
	var start: Vector3 = p.global_position
	var t0: float = bot.clock_s
	await bot.walk_to(b, gait, 0.15)
	var distance: float = (
		Vector2(p.global_position.x - start.x, p.global_position.z - start.z).length()
	)
	var steps: Array[Dictionary] = []
	for n: Dictionary in bot.noises_since(t0):
		if String(n["tag"]).begins_with("footstep_") and n["state"] != &"":
			steps.append(n)
	var tags: Dictionary = {}
	var loud: Dictionary = {}
	for n: Dictionary in steps:
		tags[String(n["tag"])] = true
		loud["%.3f" % float(n["loudness"])] = true
	t.check_eq(tags.keys(), ["footstep_" + surface], label + ": the group")
	var want: float = float(WALK_LOUDNESS[surface]) * float(FACTOR[gait])
	t.check_eq(loud.keys(), ["%.3f" % want], label + ": loudness")
	var stride: float = float((STAIRS_STRIDE if surface == "stairs" else STRIDE)[gait])
	# Standing start: the first step at half a stride. Entering a creaky zone lands a step at once
	# and starts the stride again (sound.md 3.1), so each zone adds up to one step.
	var creaks: int = (
		bot.noises_since(t0, &"creak_board").size() + bot.noises_since(t0, &"creak_tread").size()
	)
	var low: float = distance / stride + 0.5 - 1.01
	var high: float = distance / stride + 0.5 + creaks + 1.01
	t.check(
		steps.size() >= low and steps.size() <= high,
		(
			"%s: %d steps over %.2f m (stride %.3f m, %d creaky zones: %.1f to %.1f)"
			% [label, steps.size(), distance, stride, creaks, low, high]
		)
	)
	var gaps: Array[float] = []
	for i: int in range(1, steps.size()):
		gaps.append(float(steps[i]["t"]) - float(steps[i - 1]["t"]))
	if surface == "stairs":
		pass  # the speed on the ramp is not the flat speed: the count above is the stairs rule
	elif gaps.size() >= 2:
		gaps.sort()
		var median: float = gaps[gaps.size() / 2]
		var cadence: float = stride / float(SPEED[gait])
		t.check(
			absf(median - cadence) <= 0.05,
			"%s: one step every %.2f s (want %.2f)" % [label, median, cadence]
		)
	else:
		t.check(false, "%s: too few steps to time (%d)" % [label, steps.size()])
	surfaces_seen[surface] = true
	await bot.set_crouched(false)


## Walks over a creaky zone (the hazard's centre) in `gait`: one creak at the gait's loudness,
## added to a footstep that lands as the feet enter it.
func cross_creak(id: StringName, from: Vector3, to: Vector3, gait: StringName = &"walk") -> void:
	var zone: HazardZone = Level.get_by_id(id) as HazardZone
	if not await bot.walk_to(from):
		return
	var t0: float = bot.clock_s
	await bot.walk_to(to, gait, 0.2)
	var tread: bool = zone.zone_type == "creaky_tread"
	var group: StringName = &"creak_tread" if tread else &"creak_board"
	var want: float = float((CREAK_TREAD if tread else CREAK_BOARD)[gait])
	var creaks: Array[Dictionary] = bot.noises_since(t0, group)
	t.check_eq(creaks.size(), 1, "%s: one creak per crossing (%s)" % [id, gait])
	if creaks.size() > 0:
		t.check_near(
			float(creaks[0]["loudness"]), want, 0.002, "%s: creak loudness (%s)" % [id, gait]
		)
		var with_step: bool = bot.noises_since(float(creaks[0]["t"])).any(
			func(n: Dictionary) -> bool:
				return (
					absf(float(n["t"]) - float(creaks[0]["t"])) < 0.02
					and String(n["tag"]).begins_with("footstep_")
				)
		)
		t.check(with_step, "%s: the creak comes with a footstep" % id)
	await bot.set_crouched(false)


## Every footstep and creak the player made in the whole run: the group matches the floor under the
## feet (level_art A1.1, A1.4, A1.5, A4, A5.5) and the loudness is the brief's for the gait.
func check_all_footsteps(kitchen_debris_from_s: float) -> void:
	var wrong: Array[String] = []
	var count: int = 0
	for n: Dictionary in bot.noises:
		var tag: String = String(n["tag"])
		if n["state"] == &"" or not tag.begins_with("footstep_"):
			continue
		count += 1
		var at: Vector3 = n["pos"]
		var surface: String = tag.trim_prefix("footstep_")
		surfaces_seen[surface] = true
		var allowed: Dictionary = {}
		for o: Vector2 in [
			Vector2.ZERO, Vector2(0.15, 0), Vector2(-0.15, 0), Vector2(0, 0.15), Vector2(0, -0.15)
		]:
			allowed[surface_at(at + Vector3(o.x, 0.0, o.y), float(n["t"]) >= kitchen_debris_from_s)] = true
		if not allowed.has(surface):
			wrong.append(
				(
					"%.2f %s at (%.2f, %.2f, %.2f) wants %s"
					% [n["t"], tag, at.x, at.y, at.z, allowed.keys()]
				)
			)
		var gait: StringName = gait_of(n["state"])
		if surface == "debris" and absf(float(n["loudness"]) - 0.02) < 0.002:
			continue  # a turn scuff on debris (sound.md 3.1)
		var want: float = float(WALK_LOUDNESS.get(surface, 0.0)) * float(FACTOR[gait])
		var got: float = float(n["loudness"])
		if (
			absf(got - want) > 0.002
			and absf(got - float(WALK_LOUDNESS.get(surface, 0.0)) * 2.4) > 0.002
		):
			wrong.append(
				"%.2f %s %s loudness %.3f, want %.3f" % [n["t"], tag, n["state"], got, want]
			)
	t.check(count > 50, "the run made footsteps (%d)" % count)
	t.check(wrong.is_empty(), "every footstep fits its floor and gait: %s" % [wrong.slice(0, 8)])
	for surface: String in WALK_LOUDNESS.keys():
		t.check(surfaces_seen.has(surface), "footsteps heard on %s" % surface)


func gait_of(state: StringName) -> StringName:
	if state == Ids.MOVE_SPRINT:
		return &"sprint"
	if state == Ids.MOVE_CROUCH_WALK or state == Ids.MOVE_CROUCH_IDLE:
		return &"crouch"
	return &"walk"


## The floor surface at `p` from the specs' tables (not from the game's own probe).
func surface_at(p: Vector3, kitchen_debris: bool) -> String:
	var cellar: bool = p.y < -2.45 and not _in(p.x, p.z, 5.2, 9.2, 0.0, 1.1)
	var found: String = "wood"
	if cellar:
		found = "carpet" if _in(p.x, p.z, 0.4, 2.3, 4.9, 6.2) else "concrete"
	elif kitchen_debris and _in(p.x, p.z, 3.5, 5.0, 0.05, 1.05):
		found = "debris"
	else:
		for rect: Array in FLOOR_RECTS:
			if _in(p.x, p.z, rect[1], rect[2], rect[3], rect[4]):
				found = rect[0]
				break
	return found


func _in(x: float, z: float, x0: float, x1: float, z0: float, z1: float) -> bool:
	return x >= x0 and x <= x1 and z >= z0 and z <= z1


## Turning on the spot: standing, a turn of 90 degrees in 0.3 s scuffs (EVENT 0.02); crouched, the
## same turn rustles cloth with no noise event (sound.md 3.1, brief 6.3).
func turn_sounds() -> void:
	await bot.wait_s(1.4)
	var t0: float = bot.clock_s
	await bot.look_by(90.0, 0.0, 0.3)
	await bot.wait_s(0.3)
	c.expect_event(t0, &"foot_scuff", 0.02, 0.6, "a standing turn scuffs")
	await bot.wait_s(1.4)
	var t1: float = bot.clock_s
	await bot.press(Ids.ACT_CROUCH)
	c.expect_event(t1, &"cloth_rustle", 0.02, 0.1, "crouching rustles (stance change)")
	await bot.wait_s(1.5)
	var t2: float = bot.clock_s
	await bot.look_by(-90.0, 0.0, 0.3)
	await bot.wait_s(0.3)
	c.expect_sound(t2, &"cloth_rustle", 0.6, "a crouched turn rustles")
	c.expect_quiet(t2, t2 + 0.6, "a crouched turn")
	var t3: float = bot.clock_s
	await bot.press(Ids.ACT_CROUCH)
	c.expect_event(t3, &"cloth_rustle", 0.02, 0.1, "standing up rustles")
	await bot.wait_s(0.4)


# ------------------------------------------------------------------ sprint, stamina, breath
## Sprints round `loop` until winded: stamina 5 s with the HUD arc, pant layers below 70 %, then the
## four winded pants (EVENT 0.20, one a second), no sprint for 4 s, the refill after 1 s over 8 s.
func sprint_until_winded(loop: Array[Vector3]) -> void:
	var p: PlayerBase = Game.player
	var status: StatusPanel = c.hud().status_panel
	t.check_near(p.get_stamina_ratio(), 1.0, 0.001, "sprint: stamina full before")
	var points: Array[Vector3] = []
	for i: int in 3:
		points.append_array(loop)
	var t0: float = bot.clock_s
	var winded_at: Array[float] = []
	var arc: Array[bool] = []
	var on_flag: Callable = func(flag: StringName, value: bool) -> void:
		if flag == Ids.PFLAG_WINDED and value:
			winded_at.append(bot.clock_s)
			arc.append(status.is_stamina_shown())
	p.flag_changed.connect(on_flag)
	await bot.walk_points(points, &"sprint", 0.3, 20.0)
	p.flag_changed.disconnect(on_flag)
	t.check(
		bot.events_since(t0, "tutorial tut_sprint").size() <= 1, "sprint: tut_sprint at most once"
	)
	t.check_eq(winded_at.size(), 1, "sprint: winded once")
	if winded_at.is_empty():
		return
	var sprint_from: float = t0
	for e: Dictionary in bot.events:
		if float(e["t"]) >= t0 and String(e["what"]).begins_with("movement sprint"):
			sprint_from = float(e["t"])
			break
	t.check_near(winded_at[0] - sprint_from, 5.0, 0.15, "sprint: 5 s of stamina")
	t.check(arc[0], "sprint: the stamina arc is on the HUD")
	var pants: Array[Dictionary] = bot.noises_since(winded_at[0] - 0.05, &"pant_winded")
	t.check_eq(pants.size(), 4, "winded: four pants")
	for i: int in pants.size():
		t.check_near(float(pants[i]["loudness"]), 0.20, 0.002, "winded: pant %d at 0.20" % (i + 1))
		if i > 0:
			t.check_near(
				float(pants[i]["t"]) - float(pants[i - 1]["t"]),
				1.0,
				0.05,
				"winded: a pant a second"
			)
	var layers: int = 0
	for s: Dictionary in bot.sounds_since(t0, &"pant_winded"):
		if float(s["t"]) < winded_at[0] - 0.05:
			layers += 1
	t.check(layers >= 1, "sprint: pant layers while stamina runs low (%d)" % layers)
	t.check(
		bot.noises_since(t0, &"pant_winded").size() == 4, "sprint: the layers make no noise event"
	)


## While winded SPRINT does nothing; then stamina refills from 1 s after the sprint over 8 s.
func winded_then_refill(dest: Vector3) -> void:
	var p: PlayerBase = Game.player
	var winded: bool = p.get_flag(Ids.PFLAG_WINDED)
	if winded:
		Controls.set_move(Vector2(0, 1))
		await bot.wait_frames(2)
		await bot.press(Ids.ACT_SPRINT)
		await bot.wait_frames(3)
		t.check(p.get_movement_state() != Ids.MOVE_SPRINT, "winded: no sprint")
		Controls.set_move(Vector2.ZERO)
	await bot.wait_until(func() -> bool: return not p.get_flag(Ids.PFLAG_WINDED), 5.0)
	var r0: float = p.get_stamina_ratio()
	await bot.walk_to(dest)
	await bot.wait_s(2.0)
	var r1: float = p.get_stamina_ratio()
	if winded:
		t.check(r1 > r0 + 0.2, "stamina refills (%.2f -> %.2f)" % [r0, r1])
	await bot.wait_until(func() -> bool: return p.get_stamina_ratio() >= 1.0, 9.0)
	t.check_near(p.get_stamina_ratio(), 1.0, 0.001, "stamina full again")


# ------------------------------------------------------------------ flashlight
## FLASHLIGHT tapped: off with a click (EVENT 0.04), on again with a click.
func torch_toggle() -> void:
	var p: PlayerBase = Game.player
	for i: int in 2:
		var was: bool = p.get_flag(Ids.PFLAG_FLASHLIGHT_ON)
		var t0: float = bot.clock_s
		await bot.press(Ids.ACT_FLASHLIGHT)
		await bot.wait_s(0.2)
		c.expect_event(t0, &"flashlight_click", 0.04, 0.1, "torch %s" % ("off" if was else "on"))
		t.check_eq(
			p.get_flag(Ids.PFLAG_FLASHLIGHT_ON), not was, "torch %s" % ("off" if was else "on")
		)


func torch_toggle_off() -> void:
	if Game.player.get_flag(Ids.PFLAG_FLASHLIGHT_ON):
		await bot.press(Ids.ACT_FLASHLIGHT)
		await bot.wait_s(0.1)


func torch_on() -> void:
	if not Game.player.get_flag(Ids.PFLAG_FLASHLIGHT_ON):
		await bot.press(Ids.ACT_FLASHLIGHT)
		await bot.wait_s(0.1)


## The charge drains only while lit, 1/150 per second (brief 5.3); the HUD shows the battery while the
## torch is on and the spare count. Measured between two marks of the bot's lit time.
func check_drain(mark: Dictionary, label: String) -> void:
	var p: PlayerBase = Game.player
	var lit: float = bot.torch_lit_s - float(mark["lit"])
	var drop: float = float(mark["ratio"]) - p.get_battery_ratio()
	t.check_near(drop, lit / 150.0, 0.012, "%s: drained %.3f over %.1f s lit" % [label, drop, lit])
	var status: StatusPanel = c.hud().status_panel
	if p.get_flag(Ids.PFLAG_FLASHLIGHT_ON):
		t.check(
			status.is_battery_shown(), label + ": the HUD shows the battery while the torch is on"
		)
	var spares: Label = status.get_node(^"BatterySpares") as Label
	t.check_eq(
		spares.text, "x %d" % Inventory.count(Ids.ITEM_BATTERY), label + ": the HUD spare count"
	)


func drain_mark() -> Dictionary:
	return {"lit": bot.torch_lit_s, "ratio": Game.player.get_battery_ratio()}


## Hold FLASHLIGHT 0.5 s with a spare: the 2 s swap (cap EVENT 0.10, two slides, cap, the click),
## one spare used, the charge full (brief 5.3, sound.md 6).
func swap_battery() -> void:
	var p: PlayerBase = Game.player
	var spares: int = Inventory.count(Ids.ITEM_BATTERY)
	var was_on: bool = p.get_flag(Ids.PFLAG_FLASHLIGHT_ON)
	var t0: float = bot.clock_s
	await bot.press(Ids.ACT_FLASHLIGHT, 0.7)
	t.check(not p.get_flag(Ids.PFLAG_FLASHLIGHT_ON), "swap: the light is off while swapping")
	await bot.wait_s(2.2)
	c.expect_event(t0 + 0.45, &"flashlight_cap", 0.10, 0.15, "swap: cap off")
	t.check(
		bot.sounds_since(t0 + 0.9, &"battery_slide").size() >= 2, "swap: old cell out, new cell in"
	)
	t.check(bot.sounds_since(t0 + 1.9, &"flashlight_cap").size() >= 1, "swap: cap on")
	t.check_eq(Inventory.count(Ids.ITEM_BATTERY), spares - 1, "swap: one spare used")
	t.check(p.get_battery_ratio() > 0.99, "swap: full charge")
	t.check_eq(p.get_flag(Ids.PFLAG_FLASHLIGHT_ON), was_on, "swap: the light comes back as it was")
	if was_on:
		c.expect_sound(t0 + 2.3, &"flashlight_click", 0.4, "swap: the light returns with a click")
	t.check_eq(
		bot.noises_since(t0 + 0.7, &"flashlight_click").size(),
		0,
		"swap: the return click is no noise event"
	)


# ------------------------------------------------------------------ hiding
## A hiding spot used from end to end: the Hide prompt, the entry (kind's time, sound and noise; the
## torch forced off), looking round inside the kind's limits, a peek (EVENT 0.04), breath held to the
## gasp (EVENT 0.35 at 7 s), and the way out (sound, noise, back at the stand point, torch still off).
func hide_cycle(id: StringName) -> void:
	var spot: HidingSpotBase = Level.get_by_id(id) as HidingSpotBase
	var p: PlayerBase = Game.player
	var kind: String = spot.kind
	var data: Dictionary = Balance.HIDE_KIND_DATA[StringName(kind)]
	await torch_on()
	if not await bot.approach(spot, spot.room_id, spot.get_exit_position()):
		return
	c.expect_prompt(&"hide", String(id))
	var group: StringName = HIDE_GROUP[kind]
	var loud: float = HIDE_LOUDNESS[kind]
	var t0: float = bot.clock_s
	await bot.interact(spot)
	c.expect_event(t0, group, loud, 0.1, "%s: entering" % id)
	await bot.wait_until(
		func() -> bool: return bot.events_since(t0, "hiding: inside").size() > 0, 3.0
	)
	var inside_s: float = _first_event_time(t0, "hiding: inside") - t0
	t.check_near(
		inside_s, float(data["enter_s"]), 0.1, "%s: in after %.1f s" % [id, float(data["enter_s"])]
	)
	t.check(not p.get_flag(Ids.PFLAG_FLASHLIGHT_ON), "%s: the torch is off inside" % id)
	t.check_eq(p.get_movement_state(), Ids.MOVE_HIDING, "%s: hiding" % id)
	# Look round: the view stops at the kind's yaw limit either way.
	var centre: float = bot.view_yaw_deg()
	var limit: float = float(data["yaw_deg"])
	await bot.look_by(limit + 30.0, 0.0, 0.5)
	var left: float = wrapf(bot.view_yaw_deg() - centre, -180.0, 180.0)
	await bot.look_by(-2.0 * limit - 60.0, 0.0, 0.8)
	var right: float = wrapf(bot.view_yaw_deg() - centre, -180.0, 180.0)
	t.check(
		left <= limit + 0.5 and left >= limit - 3.0,
		"%s: looks left to %.0f (limit %.0f)" % [id, left, limit]
	)
	t.check(
		right >= -limit - 0.5 and right <= -limit + 3.0, "%s: looks right to %.0f" % [id, right]
	)
	await bot.look_by(limit + 30.0, 0.0, 0.4)
	# Peek.
	var t1: float = bot.clock_s
	var peek_group: StringName = StringName(spot.get(&"sfx_peek"))
	Controls.press(Ids.ACT_PEEK)
	await bot.wait_s(0.6)
	t.check(p.get_flag(Ids.PFLAG_PEEKING), "%s: peeking" % id)
	Controls.release(Ids.ACT_PEEK)
	await bot.wait_s(0.5)
	c.expect_event(t1, peek_group, 0.04, 0.1, "%s: peek" % id)
	t.check(
		bot.sounds_since(t1 + 0.55, peek_group).size() >= 1, "%s: the peek closes with a sound" % id
	)
	# Hold breath until the gasp.
	var t2: float = bot.clock_s
	Controls.press(Ids.ACT_HOLD_BREATH)
	await bot.wait_until(func() -> bool: return bot.events_since(t2, "gasp in").size() > 0, 8.5)
	Controls.release(Ids.ACT_HOLD_BREATH)
	c.expect_sound(t2, &"breath_hold_in", 0.1, "%s: breath held" % id)
	c.expect_sound(t2 + 4.0, &"breath_pressure", 0.4, "%s: the pressure rises at 40 %%" % id)
	var gasp_s: float = _first_event_time(t2, "gasp in") - t2
	t.check_near(gasp_s, 7.0, 0.1, "%s: 7 s of air" % id)
	c.expect_event(t2 + 6.9, &"breath_gasp", 0.35, 0.3, "%s: the gasp" % id)
	await bot.wait_s(2.4)
	# Leave.
	var t3: float = bot.clock_s
	await bot.press(Ids.ACT_EXIT_HIDE)
	c.expect_event(t3, group, loud, 0.1, "%s: leaving" % id)
	await bot.wait_until(
		func() -> bool: return bot.events_since(t3, "hiding: out of").size() > 0, 3.0
	)
	var out_s: float = _first_event_time(t3, "hiding: out of") - t3
	t.check_near(
		out_s, float(data["exit_s"]), 0.1, "%s: out after %.1f s" % [id, float(data["exit_s"])]
	)
	var stand: Vector3 = spot.get_exit_position()
	t.check(
		Vector2(p.global_position.x - stand.x, p.global_position.z - stand.z).length() < 0.15,
		"%s: back at the stand point" % id
	)
	t.check(not p.get_flag(Ids.PFLAG_FLASHLIGHT_ON), "%s: the torch stays off after leaving" % id)
	await bot.set_crouched(false)
	await torch_on()


func _first_event_time(t0: float, prefix: String) -> float:
	for e: Dictionary in bot.events:
		if float(e["t"]) >= t0 and String(e["what"]).begins_with(prefix):
			return float(e["t"])
	return INF
