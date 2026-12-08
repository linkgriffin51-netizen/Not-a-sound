extends RefCounted
## Part three of test_playthrough_encounters.gd: cases 5 and 6 (the pistol, light); case 7 is in
## test_playthrough_encounters_exit.gd. `t` is the test (its checks carry the case's name, its
## helpers drive the bot).

## Where the bot stands for the pistol case: the study's east side, facing the study door 3.2 m away.
const GUN_STAND: Vector3 = Vector3(13.0, 0, 6.4)
## The study floor in front of the bot, where the miss goes (never near the stalker).
const MISS_AT: Vector3 = Vector3(11.4, 0, 5.3)

const EXIT: GDScript = preload("res://scripts/test/test_playthrough_encounters_exit.gd")

var t: PlaythroughEncountersTest = null
var pistol: Pistol = null


func _init(test: PlaythroughEncountersTest) -> void:
	t = test


# ------------------------------------------------------------------ case 5: armed
## armed start (menace 2, the pistol with 2 rounds, 2 in reserve). At menace 2 it heads for the
## player's room: the study. Draw and holster; then drawn, torch on, facing the door: it shoves in, gives
## chase and a hit staggers it (2.5 s) into the retreat (5.5 m/s); sprinting refuses fire, reload and
## draw; once it cowers, a miss (shot, ear ring, casing, duck) ends the retreat and brings it from across
## the house at chase speed; dry fire; the staged reload while it comes; the second hit; hiding holsters
## at once and refuses the gun; its return to patrol 20 s after the second retreat (brief 5.4, 6.1,
## 6.5, 6.6; sound.md 5, 8.1, 10).
func case_armed() -> void:
	if not await t.start_preset(&"armed"):
		return
	pistol = Game.player.find_child("Pistol", true, false) as Pistol
	t.check(pistol != null, "the player carries the pistol")
	if pistol == null:
		return
	pistol.state_changed.connect(_on_pistol_state)
	await _draw_and_holster()
	await _shots()
	pistol.state_changed.disconnect(_on_pistol_state)


func _on_pistol_state(state: StringName, previous: StringName) -> void:
	t.bot.log_event("pistol %s (was %s), magazine %d" % [state, previous, pistol.get_magazine()])


func _draw_and_holster() -> void:
	t.check_eq(pistol.get_state(), Pistol.STATE_HOLSTERED, "brief 5.4: found holstered")
	t.check_eq(pistol.get_magazine(), 2, "brief 5.4: 2 rounds in the pistol")
	t.check_eq(Inventory.count(Ids.ITEM_AMMO), 2, "armed start: 2 rounds in reserve")
	var t0: float = t.bot.clock_s
	await t.bot.press(Ids.ACT_PISTOL)
	t.c.expect_event(t0, &"pistol_draw", 0.05, 0.05, "sound.md 5: the draw")
	var ready: bool = await t.bot.wait_until(
		func() -> bool: return pistol.get_state() == Pistol.STATE_READY, 1.0
	)
	t.check(ready, "drawn")
	t.check_near(
		t.event_time(t0, "pistol ready") - t.event_time(t0, "pistol drawing"),
		0.4,
		0.034,
		"brief 5.4: the draw takes 0.4 s"
	)
	await t.bot.wait_s(0.4)
	t.check(t.c.hud().status_panel.is_ammo_shown(), "the HUD shows the ammo while drawn")
	t.check_eq(
		(t.c.hud().status_panel.get_node(^"Ammo/Magazine") as Label).text,
		"2",
		"the HUD: 2 in the magazine"
	)
	var t1: float = t.bot.clock_s
	await t.bot.press(Ids.ACT_PISTOL)
	t.c.expect_event(t1, &"pistol_draw", 0.05, 0.05, "sound.md 5: the holster")
	await t.bot.wait_until(func() -> bool: return pistol.get_state() == Pistol.STATE_HOLSTERED, 1.0)
	t.check_near(
		t.event_time(t1, "pistol holstered") - t.event_time(t1, "pistol holstering"),
		0.3,
		0.034,
		"brief 5.4: the holster takes 0.3 s"
	)
	await t.bot.wait_s(0.6)
	t.check(not t.c.hud().status_panel.is_ammo_shown(), "the HUD hides the ammo when holstered")


func _shots() -> void:
	if not await t.bot.walk_to(GUN_STAND):
		return
	await t.bot.face_point((Level.get_by_id(&"door_study") as DoorBase).get_doorway_position())
	await t.torch(true)
	await t.bot.press(Ids.ACT_PISTOL)
	await t.bot.wait_s(0.5)
	var hit_1: float = await _fire_hit(1, -INF)
	if not is_finite(hit_1):
		return
	await _stagger_and_retreat(hit_1)
	await _sprint_refusals()
	var cower: bool = await t.bot.wait_until(
		func() -> bool: return is_finite(_cower_time(hit_1)), 15.0
	)
	t.check(cower, "it cowers at a retreat point")
	await t.bot.walk_to(GUN_STAND)
	await t.bot.face_point((Level.get_by_id(&"door_study") as DoorBase).get_doorway_position())
	await t.bot.wait_s(1.0)
	await t.bot.look_at_point(MISS_AT)
	var miss_at: float = await _fire_miss()
	if not is_finite(miss_at):
		return
	await _dry_fire()
	await _reload()
	await t.bot.wait_until(func() -> bool: return t.bot.clock_s >= miss_at + 3.0, 3.0)
	var mixer: BusMixer = t.director().mixer
	t.check(
		mixer.get_duck_db(&"Ambience") > -0.2 and mixer.get_duck_db(&"Footsteps") > -0.2,
		"sound.md 12.2 D2: the duck is gone 0.05 + 0.4 + 2.5 s after the shot"
	)
	var hit_2: float = await _fire_hit(2, miss_at)
	if not is_finite(hit_2):
		return
	await _stagger_and_retreat(hit_2)
	await _hide_holsters()
	await _its_return(hit_2, 20.0)
	t.check(Game.is_playing() and Game.player.is_hiding(), "alive and hidden at the end")


## Its fastest half second (m/s, horizontal) in [t0, t1], after the fact: from where it was at each
## sound the bot heard (every record carries its position).
func stalker_speed(t0: float, t1: float) -> float:
	var times: Array[float] = []
	var places: Array[Vector3] = []
	for snd: Dictionary in t.bot.sounds_since(t0):
		var at: float = float(snd["t"])
		var where: Vector3 = snd["stalker"]
		if at > t1 or not where.is_finite():
			continue
		times.append(at)
		places.append(where)
	var best: float = 0.0
	for i: int in times.size():
		for j: int in range(i + 1, times.size()):
			var dt: float = times[j] - times[i]
			if dt >= 0.45 and dt <= 0.8:
				best = maxf(best, t._flat(places[i], places[j]) / dt)
	return best


## Watches it for `seconds`: its fastest half second (m/s, horizontal).
func _measure_speed(seconds: float) -> float:
	var t_end: float = t.bot.clock_s + seconds
	return await measure_until(func() -> bool: return t.bot.clock_s >= t_end - 0.001, seconds + 1.0)


## Watches it until `done` (or `limit_s`): its fastest half second (m/s, horizontal).
func measure_until(done: Callable, limit_s: float) -> float:
	var s: Stalker = t.stalker()
	var trail: Array[Vector3] = []
	var best: float = 0.0
	for i: int in roundi(limit_s * 60.0):
		if done.call():
			break
		trail.append(s.global_position)
		if trail.size() > 30:
			var a: Vector3 = trail[trail.size() - 31]
			var b: Vector3 = trail[trail.size() - 1]
			best = maxf(best, Vector2(b.x - a.x, b.z - a.z).length() / 0.5)
		await t.bot.wait_frames(1)
	return best


## The fastest second of the stalker in [t0, t1] (the bot's once-a-second "where" lines).
func _peak_speed(t0: float, t1: float) -> float:
	var best: float = 0.0
	for e: Dictionary in t.bot.events:
		var what: String = String(e["what"])
		if float(e["t"]) < t0 or float(e["t"]) > t1 or not what.begins_with("where:"):
			continue
		var part: String = what.get_slice(" m/s", 0)
		best = maxf(best, float(part.get_slice(", ", part.get_slice_count(", ") - 1)))
	return best


## A clear line (world and doors) between two points.
func _clear_line(a: Vector3, b: Vector3) -> bool:
	var space: PhysicsDirectSpaceState3D = Game.player.get_world_3d().direct_space_state
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 3)).is_empty()


## When it reached the retreat point after the hit at `hit_at`: the cowering breath starts.
func _cower_time(hit_at: float) -> float:
	var t_r: float = t.event_time(hit_at, "stalker retreat")
	if not is_finite(t_r):
		return INF
	var found: Array[Dictionary] = t.sounds_in(&"stalker_breath_rattle", t_r, t.bot.clock_s)
	return float(found[0]["t"]) if not found.is_empty() else INF


## The miss: shot, ear ring, casing, the duck; it comes from across the house at chase speed.
func _fire_miss() -> float:
	var s: Stalker = t.stalker()
	var from_m: float = t.stalker_path_m()
	var from_room: StringName = Level.room_at(s.global_position)
	var hits: int = s.get_hit_count()
	t.check(
		t.bot.stalker_aim_error_deg() > 10.0,
		"the bot aims well away from it (%.0f deg)" % t.bot.stalker_aim_error_deg()
	)
	var t0: float = t.bot.clock_s
	var feet: Vector3 = Game.player.global_position
	await t.bot.press(Ids.ACT_FIRE)
	var shot: float = t.c.expect_sound(t0, &"pistol_shot", 0.05, "the shot")
	if shot < 0.0:
		return INF
	t.bot.log_event(
		"TEST: the miss, it %.1f m of path away in %s (%s)" % [from_m, from_room, s.get_state()]
	)
	t.check_eq(s.get_hit_count(), hits, "a miss does not hit")
	t.c.expect_noise(t0, &"pistol_shot", 1.0, 0.05, "brief 5.4: the shot is loudness 1.0")
	t.check_eq(pistol.get_magazine(), 0, "the last round")
	# D2: in over 0.05 s, held 0.4 s, out over 2.5 s.
	await t.bot.wait_until(func() -> bool: return t.bot.clock_s >= shot + 0.25, 1.0)
	var mixer: BusMixer = t.director().mixer
	t.check_near(mixer.get_duck_db(&"Ambience"), -12.0, 0.2, "sound.md 12.2 D2a: ambience -12 dB")
	t.check_near(mixer.get_duck_db(&"Footsteps"), -6.0, 0.2, "sound.md 12.2 D2b: own steps -6 dB")
	await t.bot.wait_until(func() -> bool: return t.bot.clock_s >= shot + 0.6, 1.0)
	t.expect_sound_once(
		&"ear_ring", shot + 0.05, 0.034, Vector3.INF, 0.0, "sound.md 5: the ear ring"
	)
	var surface: String = t.body.surface_at(feet, true)
	var casing: StringName = &"casing_soft" if surface == "carpet" else &"casing_hard"
	t.expect_sound_once(
		casing, shot + 0.5, 0.034, feet, 0.4, "sound.md 5: the casing on %s" % surface
	)
	t.c.expect_noise(shot, casing, 0.06, 0.6, "the casing is loudness 0.06")
	var t_heard: float = t.event_time(shot, "stalker investigate")
	t.check(
		t_heard <= shot + 0.1,
		"brief 6.1: the shot ends the retreat at once (%s s)" % t._t(t_heard - shot)
	)
	t.check(from_m >= 12.0, "it was far off: %.1f m of path" % from_m)
	return shot


## Track it, and fire when it is in chase with the sights on it (or when it is within 1.5 m).
func _fire_hit(n: int, miss_at: float) -> float:
	var s: Stalker = t.stalker()
	var fire_when: Callable = func() -> bool:
		var state: StringName = s.get_state()
		var close: bool = t.bot.stalker_distance() <= 1.5
		var on: bool = t.bot.stalker_aim_error_deg() <= 2.0 and s.senses.has_los
		return on and (state == Ids.STALKER_CHASE or state == Ids.STALKER_ATTACK or close)
	var t_end: float = t.bot.clock_s + 30.0
	while t.bot.clock_s < t_end and Game.is_playing():
		if not await t.bot.aim_at_stalker(1.0 / 60.0, 0.5):
			continue
		if fire_when.call():
			break
		await t.bot.wait_frames(1)
	if not Game.is_playing():
		t.check(false, "it killed the bot before the shot")
		return INF
	if is_finite(miss_at):
		var speed: float = _peak_speed(miss_at, t.bot.clock_s)
		t.bot.log_event("TEST: it came at up to %.2f m/s" % speed)
		t.check_near(speed, 4.2, 0.3, "brief 6.1/6.5: it runs at the shooter at chase speed")
	var state: StringName = s.get_state()
	var d: float = t.bot.stalker_distance()
	t.bot.log_event("TEST: the bot fires at it: %s, %.1f m away" % [state, d])
	t.check(state == Ids.STALKER_CHASE, "the hit lands in the chase (it is in %s)" % state)
	var t0: float = t.bot.clock_s
	await t.bot.press(Ids.ACT_FIRE)
	t.c.expect_sound(t0, &"pistol_shot", 0.05, "shot %d" % n)
	t.check_eq(s.get_hit_count(), n, "brief 6.6: hit %d" % n)
	return t.event_time(t0, "stalker stagger")


func _stagger_and_retreat(hit_at: float) -> void:
	var s: Stalker = t.stalker()
	var shot: float = t.sounds_in(&"pistol_shot", hit_at - 0.1, hit_at)[-1]["t"]
	t.check(absf(hit_at - shot) <= 0.02, "brief 6.6: the hit staggers it at once")
	t.expect_sound_once(
		&"stalker_stagger", shot, 0.02, s.global_position, 2.2, "sound.md 5: the answer to a hit"
	)
	await t.bot.wait_s(0.6)
	t.check_eq(t.director().tension.get_key(), &"stagger", "sound.md 10: tension key stagger")
	t.check(
		(
			t.director().tension.get_layer_target(1) <= -59.0
			and t.director().tension.get_layer_target(2) <= -59.0
		),
		"sound.md 10: the shot kills the dread dead (both layers out)"
	)
	var t_r: float = INF
	if await t.bot.wait_until(func() -> bool: return s.get_state() == Ids.STALKER_RETREAT, 4.0):
		t_r = t.event_time(hit_at, "stalker retreat")
	t.check_near(t_r - hit_at, 2.5, 0.05, "brief 6.6: 2.5 s of stagger, then retreat")
	t.expect_sound_once(
		&"stalker_retreat", t_r, 0.05, Vector3.INF, 0.0, "sound.md 8.1: the retreat cry"
	)
	var speed: float = await _measure_speed(3.0)
	t.bot.log_event("TEST: it fled at up to %.2f m/s" % speed)
	t.check_near(speed, 5.5, 0.3, "brief 6.1: it flees at 5.5 m/s")


func _dry_fire() -> void:
	var t0: float = t.bot.clock_s
	await t.bot.look_at_point(MISS_AT)
	await t.bot.press(Ids.ACT_FIRE)
	t.c.expect_event(t0, &"pistol_dry", 0.10, 0.1, "brief 5.4: empty - the dry click")
	t.check(t.sounds_in(&"pistol_shot", t0, t.bot.clock_s).is_empty(), "no shot when empty")
	t.check_eq(
		(t.c.hud().status_panel.get_node(^"Ammo/Magazine") as Label).text,
		"0",
		"the HUD: 0 in the magazine"
	)
	await t.bot.wait_s(0.7)


## Sprinting refuses the trigger, the reload and the draw (brief 5.4).
func _sprint_refusals() -> void:
	for action: StringName in [Ids.ACT_FIRE, Ids.ACT_RELOAD, Ids.ACT_PISTOL]:
		if action == Ids.ACT_PISTOL:
			await t.bot.press(Ids.ACT_PISTOL)
			await t.bot.wait_s(0.6)
		var before: StringName = pistol.get_state()
		var t0: float = t.bot.clock_s
		var pressed: Array[float] = []
		t.bot.abort_when = func() -> bool:
			var p: PlayerBase = Game.player
			if pressed.is_empty() and p.get_movement_state() == Ids.MOVE_SPRINT:
				pressed.append(t.bot.clock_s)
				t.bot.log_event("press %s while sprinting" % action)
				Controls.press(action)
				Controls.release(action)
			return false
		var west: bool = Game.player.global_position.x > 12.0
		await t.bot.walk_to(Vector3(10.6, 0, 6.0) if west else GUN_STAND, &"sprint")
		t.bot.abort_when = Callable()
		t.check(not pressed.is_empty(), "%s pressed while sprinting" % action)
		var made: Array[String] = []
		for group: StringName in [&"pistol_shot", &"pistol_dry", &"reload_mag_out", &"pistol_draw"]:
			if not t.sounds_in(group, t0, t.bot.clock_s).is_empty():
				made.append(String(group))
		t.check(
			made.is_empty(), "brief 5.4: %s refused while sprinting (heard %s)" % [action, made]
		)
		t.check_eq(pistol.get_state(), before, "%s while sprinting changes nothing" % action)
	# Draw again, standing.
	await t.bot.press(Ids.ACT_PISTOL)
	await t.bot.wait_s(0.6)
	t.check_eq(pistol.get_state(), Pistol.STATE_READY, "drawn again, standing still")


## Stage by stage (sound.md 5): out at 0 (the noise), in at 1.2, slide at 1.95, ready at 2.2.
func _reload() -> void:
	var t0: float = t.bot.clock_s
	await t.bot.press(Ids.ACT_RELOAD)
	var out: float = t.c.expect_sound(t0, &"reload_mag_out", 0.05, "reload stage 1")
	if out < 0.0:
		return
	t.c.expect_noise(t0, &"reload_mag_out", 0.25, 0.05, "brief 6.3: the reload is loudness 0.25")
	await t.bot.wait_until(func() -> bool: return pistol.get_state() == Pistol.STATE_READY, 3.0)
	t.expect_sound_once(&"reload_mag_in", out + 1.2, 0.034, Vector3.INF, 0.0, "reload stage 2")
	t.expect_sound_once(&"reload_slide", out + 1.95, 0.034, Vector3.INF, 0.0, "reload stage 3")
	t.check_near(
		t.event_time(out, "pistol ready") - out, 2.2, 0.034, "brief 5.4: the reload takes 2.2 s"
	)
	t.check_eq(pistol.get_magazine(), 2, "the reserve moved into the magazine")
	t.check_eq(Inventory.count(Ids.ITEM_AMMO), 0, "the reserve is empty")
	await t.bot.wait_s(0.2)
	t.check_eq(
		(t.c.hud().status_panel.get_node(^"Ammo/Rest") as Label).text,
		" / 0",
		"the HUD: none in reserve"
	)


## Drawn into a hiding spot: holstered at once without a sound (sound.md 4.7); inside, the gun is
## refused.
func _hide_holsters() -> void:
	t.check(pistol.is_drawn(), "drawn on the way to the spot")
	var t0: float = t.bot.clock_s
	if not await t.hide_in(&"hide_foyer_closet"):
		t.check(false, "the bot could not get into hide_foyer_closet")
		return
	var t_hide: float = t.event_time(t0, "movement hiding")
	t.check_near(
		t.event_time(t0, "pistol holstered") - t_hide, 0.0, 0.02, "holstered as the entry begins"
	)
	t.check(t.sounds_in(&"pistol_draw", t0, t.bot.clock_s).is_empty(), "no holster sound")
	var t1: float = t.bot.clock_s
	await t.bot.press(Ids.ACT_PISTOL)
	await t.bot.press(Ids.ACT_FIRE)
	await t.bot.press(Ids.ACT_RELOAD)
	await t.bot.wait_s(0.6)
	t.check_eq(pistol.get_state(), Pistol.STATE_HOLSTERED, "brief 5.4: no gun while hiding")
	var made: Array[String] = []
	for group: StringName in [&"pistol_shot", &"pistol_dry", &"reload_mag_out", &"pistol_draw"]:
		if not t.sounds_in(group, t1, t.bot.clock_s).is_empty():
			made.append(String(group))
	t.check(made.is_empty(), "nothing from the gun while hiding (heard %s)" % [made])


## It cowers at the retreat point for `stay_s` (20 s after the second hit), then back to patrol with one click.
func _its_return(hit_at: float, stay_s: float) -> void:
	var s: Stalker = t.stalker()
	var t_back: float = INF
	if await t.bot.wait_until(func() -> bool: return s.get_state() == Ids.STALKER_PATROL, 60.0):
		t_back = t.event_time(hit_at, "stalker patrol")
	t.check(is_finite(t_back), "it comes back on patrol")
	if not is_finite(t_back):
		return
	var t_r: float = t.event_time(hit_at, "stalker retreat")
	var t_cower: float = INF
	for snd: Dictionary in t.sounds_in(&"stalker_breath_rattle", t_r, t_back):
		t_cower = float(snd["t"])
		break
	t.bot.log_event(
		(
			"TEST: it fled %.2f s, cowered from %.2f, back on patrol at %.2f"
			% [t_cower - t_r, t_cower, t_back]
		)
	)
	t.check_near(t_back - t_cower, stay_s, 0.1, "brief 6.6: it stays away %.0f s" % stay_s)
	t.expect_sound_once(
		&"stalker_click", t_back, 0.05, Vector3.INF, 0.0, "sound.md 8.1: it returns"
	)


# ------------------------------------------------------------------ case 6: light
## after_breakout (menace 1). The lure (brief 6.4): the master bedroom light switched on while it
## patrols - it walks there at quiet investigate speed, the bulb flickers once it is within 4 m and
## bursts 1.5 s later, a short search (8 s, no inspections), patrol. Dark and still: the bot crouches
## in the dark at the hallway's east end, about 2 m off its way, torch off - it is not sensed (1.5 m
## rule). The beam: with it walking away, the torch on its body - it notices in 0.3 s whichever way
## it faces; the chase and the kill, cause saw_light.
func case_light() -> void:
	if not await t.start_preset(&"after_breakout"):
		return
	await t.torch(false)
	if not await t.open_door(&"door_child_bedroom", &"child_bedroom"):
		return
	var far: Callable = func() -> bool:
		var room: StringName = Level.room_at(t.stalker().global_position)
		return (
			room != &"hallway"
			and room != &"master_bedroom"
			and t.stalker().get_state() == Ids.STALKER_PATROL
			and t.stalker_path_m() >= 12.0
		)
	if not await t.lie_low(&"hide_child_closet", far, 300.0, 8.0, 10.0):
		t.check(false, "it goes far off (child's room)")
		return
	var t_on: float = await _lure()
	if not is_finite(t_on):
		return
	var crouch_at: Vector3 = Vector3(15.9, 0, 4.25)
	if not await t.bot.walk_points(
		[Vector3(14.4, 0, 3.2), Vector3(15.1, 0, 4.2), crouch_at] as Array[Vector3]
	):
		return
	await t.bot.face_point(Vector3(10.0, 0, 3.6))
	await t.bot.set_crouched(true)
	await _dark_and_still(t_on)
	if Game.is_playing():
		await _beam()


## Switches the master bedroom light on with it on patrol; returns the time of the switch.
func _lure() -> float:
	var sw: LightSwitch = Level.get_by_id(&"light_master_bedroom") as LightSwitch
	if not await t.bot.walk_points(t.hallway_points(16.1, 14.4)):
		return INF
	if not await t.bot.approach(sw, &"master_bedroom"):
		return INF
	var state: StringName = t.stalker().get_state()
	var from_m: float = t.stalker_path_m()
	var t0: float = t.bot.clock_s
	await t.bot.interact(sw)
	await t.bot.wait_s(0.3)
	t.c.expect_event(t0, &"light_switch", 0.05, 0.1, "brief 6.3: the switch click")
	t.check(sw.is_on(), "the master bedroom light is on")
	t.bot.log_event("TEST: the lure: it was %s, %.1f m of path away" % [state, from_m])
	t.check(state == Ids.STALKER_PATROL, "it was on patrol at the switch (%s)" % state)
	var t_lure: float = t.event_time(t0, "stalker investigate")
	t.check(t_lure - t0 <= 0.1, "brief 6.4: the switched-on light lures it at once")
	return t0


## Crouched in the dark, torch off, still: it passes on its way to the lure and back without
## sensing the bot; the bulb dies near it; the short search; patrol.
func _dark_and_still(t_on: float) -> void:
	var bulb: Vector3 = (Level.get_by_id(&"light_master_bedroom") as LightBase).get_bulb_position()
	var nearest: float = INF
	var t_end: float = t.bot.clock_s + 60.0
	while t.bot.clock_s < t_end and Game.is_playing():
		nearest = minf(nearest, t.bot.stalker_distance())
		if t.bot.clock_s > t.event_time(t_on, "stalker search") + 1.0:
			break
		await t.bot.wait_frames(1)
	t.bot.log_event("TEST: crouched in the dark, it came within %.2f m" % nearest)
	t.check(Game.is_playing(), "dark and still: alive")
	t.check(
		t.bot.events_since(t_on, "stalker chase").is_empty(),
		"brief 6.4: crouched in the dark it does not sense the bot (nearest %.2f m)" % nearest
	)
	t.check(nearest > 1.5, "it stayed beyond the 1.5 m of a crouched player (%.2f m)" % nearest)
	t.check(nearest <= 4.0, "it came close past the bot (%.2f m)" % nearest)
	t.check(Game.player.get_movement_state() == Ids.MOVE_CROUCH_IDLE, "the bot stayed crouched")
	# While it searches the master bedroom: creep (crouched, 0.048) into the child's closet, out of
	# its way afterwards.
	var closet: HidingSpotBase = Level.get_by_id(&"hide_child_closet") as HidingSpotBase
	if await t.bot.approach(closet, &"child_bedroom", closet.get_exit_position(), &"crouch"):
		await t.bot.interact(closet)
		await t.bot.wait_until(func() -> bool: return closet.get_occupant() == Game.player, 3.0)
	var back: bool = await t.bot.wait_until(
		func() -> bool: return is_finite(t.event_time(t_on + 0.5, "stalker patrol")), 30.0
	)
	t.check(back, "back on patrol after the lure search")
	var t_patrol: float = t.event_time(t_on + 0.5, "stalker patrol")
	var speed: float = _peak_speed(t_on + 0.5, t.event_time(t_on, "stalker search"))
	t.check_near(speed, 2.6, 0.3, "brief 6.4/6.5: lured at quiet investigate speed")
	# The bulb dies near it: flickers within 4 m, bursts 1.5 s later.
	var flickers: Array[Dictionary] = []
	for snd: Dictionary in t.sounds_in(&"bulb_flicker", t_on, t.bot.clock_s):
		if t._flat(snd["pos"], bulb) < 0.6:
			flickers.append(snd)
	var bursts: Array[Dictionary] = []
	for snd: Dictionary in t.sounds_in(&"bulb_burst", t_on, t.bot.clock_s):
		if t._flat(snd["pos"], bulb) < 0.6:
			bursts.append(snd)
	t.check_eq(bursts.size(), 1, "the lure bulb bursts once")
	t.check(not flickers.is_empty(), "the lure bulb flickers first")
	if bursts.size() == 1 and not flickers.is_empty():
		var first: Dictionary = flickers[0]
		var d: float = t._flat(first["stalker"], bulb)
		t.bot.log_event(
			(
				"TEST: the bulb flickers with it %.2f m away, bursts %.2f s later"
				% [d, float(bursts[0]["t"]) - float(first["t"])]
			)
		)
		t.check(d <= 4.1, "brief 6.4: it dies with it within 4 m (%.2f m)" % d)
		t.check_near(
			float(bursts[0]["t"]) - float(first["t"]), 1.5, 0.1, "brief 6.4: burst 1.5 s later"
		)
	t.check_eq(
		(Level.get_by_id(&"light_master_bedroom") as LightBase).get_state(),
		Ids.LIGHT_BURST,
		"burst for the rest of the run"
	)
	var t_search: float = t.event_time(t_on, "stalker search")
	t.check(is_finite(t_search), "a short search on arrival")
	t.check_near(t_patrol - t_search, 8.0, 0.2, "brief 6.4: the lure search lasts 8 s")
	t.check(
		t.bot.events_since(t_search, "stalker sub-step inspect").is_empty(),
		"brief 6.4: no inspections in the lure search"
	)


## The torch on its back from behind: noticed in 0.3 s (the beam rule), then the chase and the kill.
## The bot waits in the child's closet until it walks off west down the hallway, then steps into the
## child's doorway, aims at its back and switches the torch on.
func _beam() -> void:
	var s: Stalker = t.stalker()
	var at: Vector3 = Vector3(17.2, 0, 3.7)
	var away: Callable = func() -> bool:
		var where: Vector3 = s.global_position
		var d: float = t._flat(where, at)
		var to_bot: Vector3 = at - where
		to_bot.y = 0.0
		var turned: bool = rad_to_deg(s.get_facing().angle_to(to_bot.normalized())) > 75.0
		return (
			Level.room_at(where) == &"hallway"
			and turned
			and d >= 3.0
			and d <= 8.0
			and _clear_line(at + Vector3.UP * 1.6, t.bot.stalker_chest())
		)
	var ok: bool = await t.lie_low(&"hide_child_closet", away, 300.0, 5.0, 5.5)
	t.check(ok, "it walks off down the hallway")
	if not ok:
		return
	await t.bot.walk_to(at)
	await t.bot.aim_at_stalker(1.0, 1.0)
	var ready: Callable = func() -> bool:
		var dd: float = t.bot.stalker_distance()
		return dd <= 9.5 and not t.facing_me() and s.senses.has_los
	t.check(ready.call(), "its back to the bot, in line, within 10 m")
	var d: float = t.bot.stalker_distance()
	t.bot.log_event("TEST: the beam on its back, %.1f m away" % d)
	var t0: float = t.bot.clock_s
	await t.torch(true)
	var t_light: float = t.event_time(t0, "player flag flashlight_on on")
	var noticed: bool = await t.bot.wait_until(
		func() -> bool: return s.get_state() == Ids.STALKER_CHASE, 2.0
	)
	t.check(noticed, "brief 6.4: the beam on its body is noticed")
	if not noticed:
		return
	var t_c: float = t.event_time(t0, "stalker chase")
	# 0.3 s from the first 10 Hz sense tick that sees the beam (tech.md 5.7): 0.3-0.4 s after.
	t.check_near(
		t_c - t_light, 0.35, 0.07, "brief 6.4: the beam is noticed in 0.3 s (+ the 10 Hz tick)"
	)
	t.check(not t.facing_me() or t_c - t_light >= 0.25, "it was facing away")
	await t.bot.wait_until(func() -> bool: return not Game.is_playing(), 10.0)
	var t_d: float = t.event_time(t_c, "PLAYER DIED")
	t.check(is_finite(t_d), "the chase ends in the kill")
	if not is_finite(t_d):
		return
	t.check_eq(Game.death_cause, Ids.DEATH_SAW_LIGHT, "brief 5.5: the cause is saw_light (beam)")
	await t.death.check_death(t_d, Ids.DEATH_SAW_LIGHT)


func case_way_out() -> void:
	await EXIT.new(t).case_way_out()
