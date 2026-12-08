extends TestCase
## Playthrough, second half: the encounters (see PlaythroughBot for how the bot plays). Each case is a
## fresh run of the real game (main.tscn, the real house, the real unscripted stalker), begun from the
## title or from a debug start of tech.md 7 and from then on played only through the player's controls.
## Each case writes its own logs (sounds.tsv, events.tsv) to <log-dir>/case_<n>_<name>/.
##
##  1 waking    - from the title to the bank; the breakout S2 cue by cue; the first search (S3) in the
##                child's closet
##  2 heard     - a sprint over the hallway glass brings it; hidden unseen; the S3 lesson; it leaves
##  3 seen      - it senses the bot going into a closet: it tears the spot open (saw_hiding)
##  4 caught    - seen in the open: the chase through a slammed door, the kill, the death screen, the
##                silence, RETRY by a touch and a clean new run
##  5 armed     - the pistol: draw, sprint refusals, a miss that brings it, a hit in the chase, stagger,
##                retreat, dry fire, the reload, holstered by hiding, its return
##  6 light     - dark and still, the bulb it kills, the light lure, the beam on its body
##  7 way out   - from the finale start: three boards, the answer, hiding, the deadbolt, the drag, the
##                escape screen, back to the title by a touch
##  8 whole     - BEGIN to the escape in one run with the stalker loose
## Cases 5-8 are in test_playthrough_encounters_late.gd (gdlint's file limit).
##
## Run: godot --headless --fixed-fps 60 --path P res://scenes/test/test_playthrough_encounters.tscn
##      [-- --log-dir=<dir>] [--case=<n>]

const CHECKS: GDScript = preload("res://scripts/test/test_playthrough_checks.gd")
const BODY: GDScript = preload("res://scripts/test/test_playthrough_body.gd")
const LATE: GDScript = preload("res://scripts/test/test_playthrough_encounters_late.gd")
const MAIN_SCENE: String = "res://scenes/main.tscn"
const SEED: int = 20261208
const CASES: Array[String] = [
	"", "waking", "heard", "seen", "caught", "armed", "light", "way_out", "whole_game"
]
## Groups the player's own body and hands make (a world sound is anything else).
const PLAYER_GROUP_PREFIXES: Array[String] = [
	"footstep_",
	"creak_",
	"cloth_rustle",
	"foot_scuff",
	"breath_",
	"pant_",
	"player_startle",
	"flashlight_",
	"battery_",
	"pickup_",
	"note_pickup",
	"closet_door",
	"locker_door",
	"under_bed_slide",
	"peek_creak",
	"ui_",
	"pistol_",
	"reload_",
	"casing_",
	"ear_ring",
]
## Ambience beds and placed emitters (sound.md 9.1, 9.2).
const EMITTER_GROUPS: Array[String] = [
	"amb_rain_window",
	"amb_fridge_hum",
	"amb_wind_chimney",
	"amb_furnace_hiss",
	"fridge_shudder",
	"tap_drip",
	"metal_tick",
	"pipes_knock",
	"shutter_knock",
	"cellar_drip",
	"wind_boards",
]

var bot: PlaythroughBot = null
var main: Main = null
var c: RefCounted = null  # test_playthrough_checks.gd
var body: RefCounted = null  # test_playthrough_body.gd
var late: RefCounted = null  # test_playthrough_encounters_late.gd
## The tutorial of S3 is shown once per app launch (tech.md 3.4): the case that saw it.
var hold_breath_tutorial_case: int = 0
var case_number: int = 0
var _tag: String = ""
var _log_root: String = ""


func run() -> bool:
	_log_root = _arg("--log-dir=")
	var only: int = int(_arg("--case=")) if _arg("--case=") != "" else 0
	main = (load(MAIN_SCENE) as PackedScene).instantiate() as Main
	add_child(main)
	late = LATE.new(self)
	await _wait_title()
	check_eq(Game.state, Ids.STATE_TITLE, "boot: main.tscn shows the title")
	for n: int in range(1, CASES.size()):
		if only == 0 or only == n:
			await _run_case(n)
	_tag = ""
	main.queue_free()
	await wait_frames(2)
	return true


# ------------------------------------------------------------------ checks carry the case's name
func check(condition: bool, label: String) -> void:
	super.check(condition, _tag + label)


func check_eq(actual: Variant, expected: Variant, label: String) -> void:
	super.check_eq(actual, expected, _tag + label)


func check_near(actual: float, expected: float, tolerance: float, label: String) -> void:
	super.check_near(actual, expected, tolerance, _tag + label)


# ------------------------------------------------------------------ one case = one fresh run
func _run_case(n: int) -> void:
	case_number = n
	_tag = "case %d %s: " % [n, CASES[n]]
	seed(SEED + n)
	bot = PlaythroughBot.new()
	add_child(bot)
	var dir: String = ""
	if _log_root != "":
		dir = _log_root.path_join("case_%d_%s" % [n, CASES[n]])
	bot.start(dir)
	bot.log_event("TEST: case %d %s" % [n, CASES[n]])
	c = CHECKS.new(self, bot, main)
	body = BODY.new(self, bot, c)
	match n:
		1:
			await _case_waking()
		2:
			await _case_heard()
		3:
			await _case_seen()
		4:
			await _case_caught()
		5:
			await late.case_armed()
		6:
			await late.case_light()
		7:
			await late.case_way_out()
		8:
			await late.case_whole_game()
	for finding: String in bot.findings:
		check(false, "the bot could not play: " + finding)
	bot.abort_when = Callable()
	bot.log_event("TEST: case %d over (game state %s)" % [n, Game.state])
	Controls.set_move(Vector2.ZERO)
	Controls.release_all()
	bot.stop()
	bot.queue_free()
	await wait_frames(2)
	# Between cases (test setup, not play): back to the title so the next case starts clean.
	if Game.state != Ids.STATE_TITLE:
		Game.go_to_title()
		await _wait_title()


func _wait_title() -> void:
	for i: int in 60 * 30:
		if Game.state == Ids.STATE_TITLE and Level.is_ready:
			break
		await wait_frames(1)
	await wait_frames(10)


## A debug start of tech.md 7, applied to a run Main loaded (as a direct run of house.tscn does).
func start_preset(preset: StringName) -> bool:
	Game.start_run()
	var ok: bool = await bot.wait_until(
		func() -> bool: return Game.state == Ids.STATE_PLAYING, 30.0
	)
	check(ok, "debug start %s: the run starts" % preset)
	if not ok:
		return false
	(main.get_level() as HouseLevel).apply_debug_start(preset)
	bot.log_event("TEST: debug start %s applied" % preset)
	await bot.wait_frames(1)
	return true


func _arg(prefix: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with(prefix):
			return arg.trim_prefix(prefix)
	return ""


# ------------------------------------------------------------------ reading the record
## Time of the first event starting with `prefix` at or after `t0` (INF if none).
func event_time(t0: float, prefix: String) -> float:
	for e: Dictionary in bot.events:
		if float(e["t"]) >= t0 - 0.0001 and String(e["what"]).begins_with(prefix):
			return float(e["t"])
	return INF


## The event happened once in [t0, t1] (returns its time, INF if not).
func expect_event_at(prefix: String, t_expected: float, tolerance: float, label: String) -> float:
	var found: float = INF
	var count: int = 0
	for e: Dictionary in bot.events:
		var at: float = float(e["t"])
		if absf(at - t_expected) <= tolerance and String(e["what"]).begins_with(prefix):
			count += 1
			if not is_finite(found):
				found = at
	check(
		count == 1,
		(
			"%s: '%s' once at %.2f +/- %.2f s (seen %d, first at %s)"
			% [
				label,
				prefix,
				t_expected,
				tolerance,
				count,
				_t(event_time(t_expected - 30.0, prefix))
			]
		)
	)
	return found


## Sounds of `group` in [t0, t1].
func sounds_in(group: StringName, t0: float, t1: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s: Dictionary in bot.sounds_since(t0, group):
		if float(s["t"]) <= t1 + 0.0001:
			out.append(s)
	return out


## Exactly one sound of `group` at `t_expected` (+/- tolerance), within `near_m` of `place` when
## `place` is finite. Returns it (empty when not found).
func expect_sound_once(
	group: StringName,
	t_expected: float,
	tolerance: float,
	place: Vector3,
	near_m: float,
	label: String,
	window: Vector2 = Vector2(-INF, INF)
) -> Dictionary:
	var lo: float = maxf(t_expected - tolerance, window.x)
	var hi: float = minf(t_expected + tolerance, window.y)
	var all: Array[Dictionary] = sounds_in(
		group, window.x if is_finite(window.x) else lo, window.y if is_finite(window.y) else hi
	)
	var hits: Array[Dictionary] = []
	for s: Dictionary in all:
		if float(s["t"]) >= lo - 0.0001 and float(s["t"]) <= hi + 0.0001:
			hits.append(s)
	var times: Array[String] = []
	for s: Dictionary in all:
		times.append(_t(float(s["t"])))
	check(
		hits.size() == 1 and all.size() == 1,
		(
			"%s: %s once at %.2f +/- %.2f s (heard at %s)"
			% [label, group, t_expected, tolerance, ", ".join(times)]
		)
	)
	if hits.is_empty():
		return {}
	var s0: Dictionary = hits[0]
	if place.is_finite():
		var at: Vector3 = s0["pos"]
		check(
			at.is_finite() and at.distance_to(place) <= near_m,
			"%s: %s from %s (heard at %s)" % [label, group, _v(place), _v(at)]
		)
	return s0


## Every stalker footstep in [t0, t1] is the group of the floor under it (level_art's rectangles via
## test_playthrough_body.gd) and sounds at its feet. Returns the steps per surface.
func check_stalker_steps(t0: float, t1: float, label: String, debris: bool = true) -> Dictionary:
	var per: Dictionary = {}
	var wrong: Array[String] = []
	var off: Array[String] = []
	for s: Dictionary in bot.sounds_since(t0):
		if float(s["t"]) > t1 or not String(s["group"]).begins_with("stalker_step_"):
			continue
		var surface: String = String(s["group"]).trim_prefix("stalker_step_")
		per[surface] = int(per.get(surface, 0)) + 1
		var at: Vector3 = s["pos"]
		var feet: Vector3 = s["stalker"]
		if not at.is_finite() or not feet.is_finite() or _flat(at, feet) > 0.35:
			off.append("%s at %s, it was at %s" % [_t(float(s["t"])), _v(at), _v(feet)])
		if not at.is_finite():
			continue
		var ok: bool = false
		for d: Vector3 in [
			Vector3.ZERO,
			Vector3(0.25, 0, 0),
			Vector3(-0.25, 0, 0),
			Vector3(0, 0, 0.25),
			Vector3(0, 0, -0.25)
		]:
			if body.surface_at(at + d, debris) == surface:
				ok = true
		if not ok:
			wrong.append("%s %s at %s" % [_t(float(s["t"])), surface, _v(at)])
	check(wrong.is_empty(), "%s: its footsteps match the floor (wrong: %s)" % [label, wrong])
	check(off.is_empty(), "%s: its footsteps sound at its feet (off: %s)" % [label, off])
	bot.log_event("TEST: %s - its footsteps by surface %s" % [label, per])
	return per


## World sounds (anything not from the player's body or hands) in [t0, t1], except `allowed`.
func world_sounds(t0: float, t1: float, allowed: Array[String] = []) -> Array[String]:
	var out: Array[String] = []
	for s: Dictionary in bot.sounds_since(t0):
		if float(s["t"]) > t1:
			continue
		var group: String = String(s["group"])
		if allowed.has(group) or _is_player_group(group):
			continue
		out.append("%s %s" % [_t(float(s["t"])), group])
	return out


func _is_player_group(group: String) -> bool:
	for prefix: String in PLAYER_GROUP_PREFIXES:
		if group.begins_with(prefix):
			return true
	return false


func runtime() -> AudioRuntime:
	return Sfx.get_backend() as AudioRuntime


func director() -> AudioDirector:
	var r: AudioRuntime = runtime()
	return r.get_director() if r != null else null


## Groups of every voice that is sounding right now.
func live_groups() -> Array[String]:
	var out: Array[String] = []
	var r: AudioRuntime = runtime()
	if r == null:
		return out
	for handle: int in r.get_voice_handles():
		var voice: SfxVoice = r.get_voice(handle)
		if voice != null and not voice.stopping and voice.clip != null:
			out.append(String(voice.clip.group))
	return out


func stalker() -> Stalker:
	return Game.stalker as Stalker


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _v(v: Vector3) -> String:
	return "(%.2f, %.2f, %.2f)" % [v.x, v.y, v.z] if v.is_finite() else "(none)"


func _t(at: float) -> String:
	return "%.2f" % at if is_finite(at) else "never"


# ------------------------------------------------------------------ the bot's errands
## Opens a door the way a player does (slow by default: a hold; quick: a tap), from `room`'s side.
func open_door(id: StringName, room: StringName, quick: bool = false) -> bool:
	var door: DoorBase = Level.get_by_id(id) as DoorBase
	if door.get_state() == Ids.DOOR_OPEN or door.get_state() == Ids.DOOR_BROKEN:
		return true
	if not await bot.approach(door, room):
		return false
	await bot.interact(door, 0.0 if quick else 0.5)
	var ok: bool = await bot.wait_until(
		func() -> bool: return door.get_state() == Ids.DOOR_OPEN, 2.5
	)
	await bot.wait_s(0.2)
	check(ok, "%s opened" % id)
	return ok


## Closes an open door from where the bot stands (it must be able to target it from `room`).
func close_door(id: StringName, room: StringName, quick: bool = false) -> bool:
	var door: DoorBase = Level.get_by_id(id) as DoorBase
	if door.get_state() == Ids.DOOR_CLOSED:
		return true
	if not await bot.approach(door, room):
		return false
	await bot.interact(door, 0.0 if quick else 0.5)
	var ok: bool = await bot.wait_until(
		func() -> bool: return door.get_state() == Ids.DOOR_CLOSED, 2.5
	)
	check(ok, "%s closed" % id)
	return ok


## Gets into a hiding spot from its stand point (a tap). Returns true once inside.
func hide_in(id: StringName, approach_first: bool = true) -> bool:
	var spot: HidingSpotBase = Level.get_by_id(id) as HidingSpotBase
	if approach_first:
		if not await bot.approach(spot, spot.room_id, spot.get_exit_position()):
			return false
	else:
		await bot.aim(spot, 0.6)
	await bot.interact(spot)
	return await bot.wait_until(func() -> bool: return spot.get_occupant() == Game.player, 3.0)


## Leaves the hiding spot (EXIT) and waits until the player stands outside.
func leave_spot() -> void:
	await bot.press(Ids.ACT_EXIT_HIDE)
	await bot.wait_until(func() -> bool: return not Game.player.is_hiding(), 3.0)
	await bot.wait_s(0.2)


## Path length (m) from the player to the stalker over the navigation map (INF without one).
func stalker_path_m() -> float:
	if Game.player == null or stalker() == null:
		return INF
	var path: PackedVector3Array = bot.path_between(
		Game.player.global_position, stalker().global_position
	)
	return bot.path_length(path) if path.size() > 1 else INF


## Waits at `spot_id` the way a careful player does: in the spot whenever the stalker comes within
## `near_m` of path or into the spot's room, out again once it is `far_m` away, until `done` is true
## with the bot outside the spot (or `limit_s` passes). Returns whether `done` came true.
func lie_low(
	spot_id: StringName, done: Callable, limit_s: float, near_m: float = 9.0, far_m: float = 13.0
) -> bool:
	var spot: HidingSpotBase = Level.get_by_id(spot_id) as HidingSpotBase
	var p: PlayerBase = Game.player
	if _flat(p.global_position, spot.get_exit_position()) > 0.3:
		if not await bot.approach(spot, spot.room_id, spot.get_exit_position()):
			return false
	var t_end: float = bot.clock_s + limit_s
	while bot.clock_s < t_end and Game.is_playing():
		var hidden: bool = p.is_hiding()
		if not hidden and bool(done.call()):
			return true
		var path_m: float = stalker_path_m()
		var room: StringName = Level.room_at(stalker().global_position)
		if not hidden and (path_m < near_m or room == spot.room_id):
			bot.log_event("TEST: it comes near (%.1f m of path): the bot hides" % path_m)
			await hide_in(spot_id, false)
		elif hidden and path_m >= far_m and room != spot.room_id:
			bot.log_event("TEST: it has gone (%.1f m of path): the bot comes out" % path_m)
			await leave_spot()
		await bot.wait_s(0.25)
	return not p.is_hiding() and bool(done.call())


## The hallway walked quietly: round the creaky boards and the glass (level_art A5.5), torch off.
## `west` = toward the kitchen; the points run between x `from_x` and `to_x`.
func hallway_points(from_x: float, to_x: float) -> Array[Vector3]:
	var all: Array[Vector3] = [
		Vector3(5.6, 0, 3.7),
		Vector3(6.0, 0, 4.2),
		Vector3(7.0, 0, 4.2),
		Vector3(9.0, 0, 3.2),
		Vector3(10.0, 0, 3.2),
		Vector3(11.2, 0, 4.2),
		Vector3(13.0, 0, 4.2),
		Vector3(13.4, 0, 3.2),
		Vector3(14.4, 0, 3.2),
		Vector3(15.1, 0, 4.2),
		Vector3(16.1, 0, 4.2),
	]
	var out: Array[Vector3] = []
	var lo: float = minf(from_x, to_x)
	var hi: float = maxf(from_x, to_x)
	for point: Vector3 in all:
		if point.x >= lo - 0.01 and point.x <= hi + 0.01:
			out.append(point)
	if from_x > to_x:
		out.reverse()
	return out


func torch(on: bool) -> void:
	if Game.player.get_flag(Ids.PFLAG_FLASHLIGHT_ON) != on:
		await bot.press(Ids.ACT_FLASHLIGHT)
		await bot.wait_s(0.2)


# ------------------------------------------------------------------ case 1: waking it
## From the title: the house to the bank with the stalker dormant (S1 stirs answer loud steps), the
## bank smashed with the door shut and the bot hidden in the child's closet within seconds, quietly;
## then S2 cue by cue (brief 2.6, sound.md 8.3, tech.md 5.7 breakout) and the first search, which is
## the S3 lesson in the bot's closet.
func _case_waking() -> void:
	if not await c.begin():
		return
	var t_run: float = bot.clock_s
	await torch(true)
	if not await open_door(&"door_utility", &"utility_room"):
		return
	if not await open_door(&"door_kitchen_hall", &"kitchen"):
		return
	if not await open_door(&"door_child_bedroom", &"hallway"):
		return
	_check_stirs(t_run, bot.clock_s)
	if not await bot.walk_to(Vector3(17.6, 0, 4.0)):
		return
	await close_door(&"door_child_bedroom", &"child_bedroom")
	var bank: Interactable = Level.get_by_id(&"piggy_bank") as Interactable
	if not await bot.approach(bank, &"child_bedroom"):
		return
	c.expect_prompt(&"smash", "piggy_bank")
	check_eq(stalker().get_state(), Ids.STALKER_DORMANT, "the thing is dormant before the bank")
	var t_press: float = bot.clock_s
	await bot.interact(bank, 1.0)
	var t0: float = event_time(t_press, "cue s2_started")
	check(is_finite(t0), "the bank breaks: cue s2_started")
	if not is_finite(t0):
		return
	check_near(t0 - t_press, 0.8, 0.05, "the bank breaks 0.8 s after the press (brief 5.2)")
	await c.take(&"key_study")
	if not await hide_in(&"hide_child_closet"):
		check(false, "the bot could not get into hide_child_closet")
		return
	var inside_s: float = bot.clock_s - t0
	bot.log_event("TEST: inside hide_child_closet %.2f s after the smash" % inside_s)
	check(inside_s < 7.0, "hidden before it emerges (%.2f s after the smash)" % inside_s)
	await _s2_and_first_search(t0)


func _check_stirs(t_from: float, t_to: float) -> void:
	# S1: every player noise >= 0.30 while dormant stirs it, once per 10 s (sound.md 8.2).
	var last_stir: float = -INF
	var expected: int = 0
	for n: Dictionary in bot.noises_since(t_from):
		var at: float = float(n["t"])
		if at > t_to or float(n["loudness"]) < 0.30 - 0.0001:
			continue
		if at - last_stir >= 10.0:
			expected += 1
			last_stir = at
	var stirs: int = sounds_in(&"stalker_stir", t_from, t_to + 0.1).size()
	bot.log_event("TEST: before the bank, %d loud noises gave %d stirs" % [expected, stirs])
	check_eq(stirs, expected, "S1: each loud noise before the bank stirs it (cooldown 10 s)")
	for s: Dictionary in sounds_in(&"stalker_stir", t_from, t_to):
		expect_sound_once(
			&"padlock_rattle",
			float(s["t"]) + 0.35,
			0.06,
			(Level.get_by_id(&"door_cellar") as Interactable).get_focus_position(),
			0.3,
			"S1: the hasp 0.35 s after a stir",
			Vector2(float(s["t"]), float(s["t"]) + 1.0)
		)


## S2 on the clock of the smash, then the first search (S3) with the bot in the child's closet.
func _s2_and_first_search(t0: float) -> void:
	var s: Stalker = stalker()
	var cellar: Interactable = Level.get_by_id(&"door_cellar") as Interactable
	var cellar_face: Vector3 = (cellar as DoorBase).get_doorway_position()
	var kitchen_bulb: Vector3 = (Level.get_by_id(&"light_kitchen") as LightBase).get_bulb_position()
	var hall_bulb: Vector3 = (Level.get_by_id(&"light_hallway") as LightBase).get_bulb_position()
	var bank_at: Vector3 = (Level.get_by_id(&"piggy_bank") as Node3D).global_position
	var spot: HidingSpotBase = Level.get_by_id(&"hide_child_closet") as HidingSpotBase
	var lesson_started: Callable = func() -> bool:
		return is_finite(event_time(t0, "cue s3_lesson_started"))
	await bot.wait_until(func() -> bool: return bot.clock_s >= t0 + 8.0, 10.0)
	# The cue sheet (sound.md 8.3).
	for row: Array in [
		["cue s2_blow_1", 2.5],
		["cue s2_blow_2", 4.0],
		["cue s2_burst", 5.5],
		["objective obj_hide", 6.0],
		["cue s2_light_burst", 6.5],
		["cue s2_emerged", 7.0],
		["menace 1", 7.0],
		["flag stalker_released = true", 7.0],
		["stalker investigate (was breakout)", 7.0]
	]:
		expect_event_at(String(row[0]), t0 + float(row[1]), 0.1, "S2")
	expect_sound_once(&"bank_smash", t0, 0.05, bank_at, 0.6, "S2 0.0 the bank")
	c.expect_noise(t0 - 0.05, &"bank_smash", 1.0, 0.1, "S2 0.0 the bank is heard everywhere")
	expect_sound_once(&"key_drop", t0 + 0.45, 0.1, Vector3.INF, 0.0, "S2 0.45 the key drops")
	var window: Vector2 = Vector2(t0, t0 + 12.0)
	expect_sound_once(
		&"cellar_blow", t0 + 2.5, 0.08, cellar_face, 1.5, "S2 2.5 blow 1", Vector2(t0, t0 + 3.2)
	)
	var blows: Array[Dictionary] = sounds_in(&"cellar_blow", t0, t0 + 12.0)
	check_eq(blows.size(), 2, "S2: two blows (2.5 and 4.0)")
	if blows.size() == 2:
		check_near(float(blows[1]["t"]) - t0, 4.0, 0.08, "S2 4.0 blow 2")
	var door_window: Vector2 = Vector2(t0, t0 + 7.0)
	expect_sound_once(
		&"wood_splinter", t0 + 4.0, 0.08, cellar_face, 1.5, "S2 4.0 the wood splits", door_window
	)
	expect_sound_once(
		&"cellar_door_burst",
		t0 + 5.5,
		0.08,
		cellar_face,
		1.5,
		"S2 5.5 the door bursts",
		door_window
	)
	# sound.md 7.3: the startle on s2_burst, never while hiding.
	if event_time(t0, "hiding: inside") <= t0 + 5.5:
		check(
			sounds_in(&"player_startle", t0, t0 + 7.0).is_empty(),
			"S2 5.5: no startle while hiding (sound.md 7.3)"
		)
	else:
		expect_sound_once(
			&"player_startle", t0 + 5.5, 0.1, Vector3.INF, 0.0, "S2 5.5 the startle", door_window
		)
	expect_sound_once(
		&"padlock_skitter", t0 + 5.75, 0.1, Vector3.INF, 0.0, "S2 5.75 the padlock skitters", window
	)
	_check_dying_bulb(kitchen_bulb, t0, t0 + 8.0, 5.5, 0.15, "S2 5.5-6.5 the kitchen bulb")
	expect_sound_once(
		&"bulb_burst",
		t0 + 6.5,
		0.1,
		kitchen_bulb,
		0.6,
		"S2 6.5 the kitchen bulb bursts",
		Vector2(t0, t0 + 8.0)
	)
	var inhale: Dictionary = expect_sound_once(
		&"stalker_inhale",
		t0 + 7.0,
		0.1,
		s.global_position,
		6.0,
		"S2 7.0 its first sound",
		Vector2(t0, t0 + 7.5)
	)
	if not inhale.is_empty():
		var feet: Vector3 = inhale["stalker"]
		check(
			_flat(feet, cellar_face) <= 1.6,
			"S2 7.0: it stands in the cellar doorway (%s)" % _v(feet)
		)
	check(
		(
			sounds_in(&"", t0 + 0.0, t0 + 7.0)
			. filter(func(x: Dictionary) -> bool: return String(x["group"]).begins_with("stalker_"))
			. is_empty()
		),
		"S2: no sound of its own before 7.0 (breath, steps)"
	)
	var silence: Array[String] = world_sounds(t0 + 0.35, t0 + 2.45, ["key_drop"] as Array[String])
	check(silence.is_empty(), "S2 0.0-2.5: deliberate silence (heard: %s)" % [silence])
	var emitters: Array[String] = []
	for group: String in EMITTER_GROUPS:
		if not sounds_in(StringName(group), t0 + 0.35, t0 + 7.0).is_empty():
			emitters.append(group)
	check(emitters.is_empty(), "S2 0.3-7.0: every emitter held (played: %s)" % [emitters])
	var duck: float = director().mixer.get_duck_db(&"Ambience") if director() != null else 0.0
	bot.log_event("TEST: ambience duck at t0+8 = %.1f dB" % duck)
	# 7.0 on: it walks to the bank (no noise >= 0.30 was made), the hallway bulb, the door.
	var noisy: Array[String] = []
	for n: Dictionary in bot.noises_since(t0 + 0.01):
		if float(n["t"]) <= t0 + 7.0 and float(n["loudness"]) >= 0.30:
			noisy.append("%s %.2f" % [n["tag"], n["loudness"]])
	check(noisy.is_empty(), "the bot made no noise >= 0.30 after the smash (%s)" % [noisy])
	await bot.wait_until(lesson_started, 25.0)
	var t_door: float = event_time(t0, "door door_child_bedroom open")
	bot.log_event("TEST: the child's door opened %.2f s after the smash" % (t_door - t0))
	check(t_door - t0 >= 12.0, "S2: it reaches door_child_bedroom no sooner than 12 s")
	expect_sound_once(
		&"door_shove",
		t_door - 0.5,
		1.0,
		(Level.get_by_id(&"door_child_bedroom") as Interactable).get_focus_position(),
		1.5,
		"S2 >= 12: it shoves the closed door",
		Vector2(t0, t_door + 0.1)
	)
	# Brief S2 "~10-11": it passes under the bulb, which flickers and bursts; brief 6.4 starts the
	# dying 4 m before it is under it, so the flicker comes about 1.5 s before the burst.
	var hall_t: float = _check_dying_bulb(
		hall_bulb, t0 + 7.0, t_door, 9.0, 1.0, "S2 ~10-11 the hallway bulb", t0
	)
	check(
		hall_t + 1.5 - t0 >= 9.5 and hall_t + 1.5 - t0 <= 11.5,
		"S2 ~10-11: the hallway bulb bursts (%.2f s)" % (hall_t + 1.5 - t0)
	)
	bot.log_event("TEST: the hallway bulb began to die %.2f s after the smash" % (hall_t - t0))
	var steps: Dictionary = check_stalker_steps(t0 + 7.0, t_door, "S2 7.0 on")
	for surface: String in ["debris", "tile", "wood"]:
		check(int(steps.get(surface, 0)) > 0, "S2 7.0 on: its steps on %s" % surface)
	check(
		not sounds_in(&"stalker_breath_rattle", t0 + 6.9, t0 + 8.0).is_empty(),
		"S2 7.0: the rattling breath starts (investigate)"
	)
	var emit_back: Array[String] = []
	for group: String in EMITTER_GROUPS:
		if not sounds_in(StringName(group), t0 + 7.0, t0 + 14.0).is_empty():
			emit_back.append(group)
	check(not emit_back.is_empty(), "S2 7.0-11: emitters start again (%s)" % [emit_back])
	expect_event_at("tension investigate", t0 + 7.0, 0.2, "S2 7.0: the tension layer comes in")
	await first_search_lesson(t0, spot, &"child_bedroom")


## A bulb dying near the stalker (brief 6.4, sound.md 4.5): flickers from its bulb from about
## `at_s` after `zero` (+/- tolerance), then one burst 1.5 s (S2's kitchen bulb: 1.0 s) after the first
## flicker. Returns the time of the first flicker.
func _check_dying_bulb(
	bulb: Vector3,
	t_from: float,
	t_to: float,
	at_s: float,
	tolerance: float,
	label: String,
	zero: float = INF
) -> float:
	var t_zero: float = zero if is_finite(zero) else t_from
	var flickers: Array[Dictionary] = []
	var bursts: Array[Dictionary] = []
	for s: Dictionary in sounds_in(&"bulb_flicker", t_from, t_to):
		if _flat(s["pos"], bulb) < 0.6:
			flickers.append(s)
	for s: Dictionary in sounds_in(&"bulb_burst", t_from, t_to):
		if _flat(s["pos"], bulb) < 0.6:
			bursts.append(s)
	check(not flickers.is_empty(), "%s: it flickers" % label)
	check_eq(bursts.size(), 1, "%s: it bursts once" % label)
	if flickers.is_empty() or bursts.size() != 1:
		return INF
	var first: float = float(flickers[0]["t"])
	check_near(first - t_zero, at_s, tolerance, "%s: starts dying" % label)
	var dying_s: float = 1.0 if label.begins_with("S2 5.5") else 1.5
	check_near(
		float(bursts[0]["t"]) - first, dying_s, 0.1, "%s: bursts %.1f s later" % [label, dying_s]
	)
	return first


## The S3 lesson in the bot's spot (brief 2.6 S3; tech.md 5.7; sound.md 8.1 inspect, 10, 7.2):
## cue and tutorial only once it is in the room within 6 m, HOLD BREATH pulses, the bot holds its
## breath at the cue and lets go at the end; its spot is inspected first, for the menace's time, with
## the close breath and the palm; the tension goes out; it leaves; the player lives.
func first_search_lesson(t_from: float, spot: HidingSpotBase, room: StringName) -> void:
	var s: Stalker = stalker()
	var p: PlayerBase = Game.player
	var ok: bool = await bot.wait_until(
		func() -> bool: return is_finite(event_time(t_from, "cue s3_lesson_started")), 60.0
	)
	check(ok, "S3: the lesson starts (cue s3_lesson_started)")
	if not ok:
		return
	var t_l: float = event_time(t_from, "cue s3_lesson_started")
	Controls.press(Ids.ACT_HOLD_BREATH)
	bot.log_event("press hold_breath (held) at the prompt")
	var t_search: float = event_time(t_from, "stalker search")
	check(t_search <= t_l + 0.02, "S3: the lesson comes with or after the search")
	check_eq(Level.room_at(s.global_position), room, "S3: it is in the player's room at the cue")
	var d: float = s.global_position.distance_to(spot.global_position)
	check(d <= 6.0 + 0.1, "S3: within 6 m of the spot at the cue (%.2f m)" % d)
	var tut: float = event_time(t_from, "tutorial tut_hold_breath")
	if hold_breath_tutorial_case == 0:
		check(absf(tut - t_l) < 0.05, "S3: tut_hold_breath with the cue")
		hold_breath_tutorial_case = case_number
	else:
		check(
			not is_finite(tut),
			(
				"S3: tut_hold_breath not again in this launch (shown in case %d)"
				% hold_breath_tutorial_case
			)
		)
	var touch: TouchControls = c.hud().touch_controls
	await bot.wait_frames(2)
	check(touch.is_lesson_pulsing(), "S3: HOLD BREATH pulses")
	var b: TouchButton = touch.get_button(Ids.ACT_HOLD_BREATH)
	check(b != null and b.visible and b.pulsing, "S3: the HOLD BREATH button is shown pulsing")
	# Its first inspection is the player's spot.
	var inspecting: bool = await bot.wait_until(
		func() -> bool: return s.get_inspected_spot() != null, 10.0
	)
	check(inspecting, "S3: it inspects")
	if not inspecting:
		Controls.release(Ids.ACT_HOLD_BREATH)
		return
	var t_i: float = event_time(t_search, "stalker sub-step inspect")
	check(s.get_inspected_spot() == spot, "S3: the player's spot is inspected first")
	check_eq(
		bot.events_since(t_search, "stalker sub-step inspect").size(),
		1,
		"S3: no other spot before the player's"
	)
	check(
		_flat(s.global_position, spot.get_inspect_position()) <= 1.0,
		"S3: it stands within 1 m of the spot"
	)
	await bot.wait_s(0.3)
	check_eq(
		director().tension.get_key() if director() != null else &"",
		&"inspect_own",
		"S3: the tension layer for its own spot"
	)
	check(
		director().tension.get_layer_target(1) <= -59.0,
		"sound.md 10: no tension at the player's spot"
	)
	var beat: Dictionary = director().heartbeat.get_beat()
	check(
		not beat.is_empty() and float(beat["bpm"]) >= 120.0,
		"sound.md 7.2: the heartbeat near 140 bpm with it at the spot (%s)" % [beat]
	)
	check(
		not beat.is_empty() and float(beat["volume_db"]) >= 3.0,
		"sound.md 7.2: the heartbeat louder while the breath is held (%s)" % [beat]
	)
	var ended: bool = await bot.wait_until(
		func() -> bool: return is_finite(event_time(t_l, "cue s3_lesson_ended")), 8.0
	)
	var t_e: float = event_time(t_l, "cue s3_lesson_ended")
	Controls.release(Ids.ACT_HOLD_BREATH)
	bot.log_event("release hold_breath")
	check(ended, "S3: the lesson ends (cue s3_lesson_ended)")
	check_near(t_e - t_i, 3.0, 0.15, "S3: it inspects for 3 s at menace 1")
	var held_s: float = t_e - t_l
	bot.log_event("TEST: the breath was held %.2f s (of 7.0)" % held_s)
	check(held_s < 7.0, "S3: the breath lasts (held %.2f s)" % held_s)
	check(bot.events_since(t_l, "gasp in").is_empty(), "S3: no gasp")
	check(
		not sounds_in(&"stalker_breath_close", t_i, t_i + 1.0).is_empty(),
		"sound.md 8.1: its close breath at the spot"
	)
	if StringName(spot.kind) == Ids.HIDE_CLOSET:
		expect_sound_once(
			&"closet_door",
			t_i + 0.6,
			0.1,
			spot.global_position,
			1.3,
			"sound.md 8.1: its palm on the closet door at 0.6 s",
			Vector2(t_i, t_i + 2.0)
		)
	await bot.wait_frames(2)
	check(not touch.is_lesson_pulsing(), "S3: the pulse stops when the inspection ends")
	check(Game.state == Ids.STATE_PLAYING, "S3: the player is alive after the inspection")
	# It leaves: the search runs out, first_search_ended, obj_study, tension out.
	var gone: bool = await bot.wait_until(
		func() -> bool: return is_finite(event_time(t_l, "cue first_search_ended")), 45.0
	)
	check(gone, "the first search ends (cue first_search_ended)")
	var t_f: float = event_time(t_l, "cue first_search_ended")
	check_near(t_f - t_search, 20.0, 0.6, "brief 6.5: the first search lasts 20 s")
	check(is_finite(event_time(t_f, "objective obj_study")), "obj_study after the first search")
	expect_event_at("stalker patrol (was search)", t_f, 0.05, "it goes back to patrol")
	expect_event_at("tension patrol", t_f, 0.1, "sound.md 10: the tension falls when it gives up")
	await bot.wait_until(
		func() -> bool:
			return Level.room_at(s.global_position) != room and bot.stalker_distance() > 8.0,
		40.0
	)
	await bot.wait_s(1.0)
	check(Game.state == Ids.STATE_PLAYING, "the player is alive when it has left")
	check(p.is_hiding(), "the player is still in the spot")
	await leave_spot()


# ------------------------------------------------------------------ case 2: heard, then hidden
## after_breakout: the bot crosses to the hallway, waits until it is out of sight, sprints over the
## glass (house-wide), hides in the hall closet unseen; it comes at alert speed (feet, breath, tension,
## heartbeat), searches the hallway: the S3 lesson; it leaves.
func _case_heard() -> void:
	if not await start_preset(&"after_breakout"):
		return
	await torch(false)
	if not await open_door(&"door_child_bedroom", &"child_bedroom"):
		return
	var spot: HidingSpotBase = Level.get_by_id(&"hide_hall_closet") as HidingSpotBase
	# Lie low in the child's room until it is far off, then cross quietly to the hall closet and lie
	# low there until it is far again and out of the hallway and foyer.
	var far: Callable = func() -> bool:
		var room: StringName = Level.room_at(stalker().global_position)
		return (
			room != &"hallway"
			and room != &"foyer"
			and stalker().get_state() == Ids.STALKER_PATROL
			and stalker_path_m() >= 12.0
		)
	check(await lie_low(&"hide_child_closet", far, 240.0), "it goes far off (child's room)")
	if not await bot.walk_points(hallway_points(16.1, 11.2)):
		return
	check(await lie_low(&"hide_hall_closet", far, 240.0), "it goes far off (hall closet)")
	if not await bot.walk_points([Vector3(11.2, 0, 4.2), Vector3(13.3, 0, 4.2)] as Array[Vector3]):
		return
	await bot.face_point(Vector3(10.0, 0, 3.4))
	check(bool(far.call()), "it is out of sight for the noise")
	var t0: float = bot.clock_s
	bot.log_event("TEST: the noise - a sprint over the hallway glass")
	await bot.walk_points(
		[Vector3(13.0, 0, 3.4), Vector3(11.2, 0, 3.4)] as Array[Vector3], &"sprint", 0.3
	)
	c.expect_noise(t0, &"footstep_debris", 0.864, 3.0, "the glass sprinted over (house-wide)")
	var t_heard: float = event_time(t0, "stalker investigate")
	check(is_finite(t_heard), "it investigates the house-wide noise")
	if not await hide_in(&"hide_hall_closet"):
		check(false, "the bot could not get into hide_hall_closet")
		return
	var t_in: float = bot.clock_s
	bot.log_event("TEST: inside hide_hall_closet %.2f s after the noise" % (t_in - t0))
	check(
		(
			bot.events_since(t0, "stalker chase").is_empty()
			and stalker().get_state() != Ids.STALKER_ATTACK
		),
		"it did not see the bot go in"
	)
	# It comes: brisk feet from where it really is, the rattle, the tension, the heartbeat rising.
	var t_arrive: Callable = func() -> bool: return is_finite(event_time(t0, "stalker search"))
	var hearts: Array[float] = []
	for i: int in 30:
		if t_arrive.call():
			break
		var beat: Dictionary = director().heartbeat.get_beat()
		if not beat.is_empty():
			hearts.append(float(beat["bpm"]))
		await bot.wait_s(0.5)
	var t_search: float = event_time(t0, "stalker search")
	check(is_finite(t_search), "it arrives and searches")
	bot.log_event("TEST: heartbeat while it came: %s" % [hearts])
	check(
		hearts.size() >= 2 and hearts[hearts.size() - 1] > hearts[0],
		"sound.md 7.2: the heartbeat quickens as it comes (%s)" % [hearts]
	)
	var investigate_speed: float = _mean_speed(t_heard + 1.0, t_search - 0.5)
	bot.log_event("TEST: it came at %.2f m/s" % investigate_speed)
	check_near(investigate_speed, 3.4, 0.35, "brief 6.5: alert investigate speed at menace 1")
	check_stalker_steps(t_heard, t_search, "investigate")
	check(
		not sounds_in(&"stalker_breath_rattle", t_heard, t_heard + 1.0).is_empty(),
		"sound.md 8.1: the rattle loop while it investigates"
	)
	expect_event_at(
		"tension investigate", t_heard, 0.1, "sound.md 10: level 1 when it investigates"
	)
	await first_search_lesson(t0, spot, &"hallway")


## Mean horizontal speed of the stalker from the bot's once-a-second "where" lines in [t0, t1].
func _mean_speed(t0: float, t1: float) -> float:
	var total: float = 0.0
	var count: int = 0
	for e: Dictionary in bot.events:
		var at: float = float(e["t"])
		var what: String = String(e["what"])
		if at < t0 or at > t1 or not what.begins_with("where:"):
			continue
		var part: String = what.get_slice(" m/s", 0)
		total += float(part.get_slice(", ", part.get_slice_count(", ") - 1))
		count += 1
	return total / count if count > 0 else 0.0


# ------------------------------------------------------------------ case 3: seen going in
## after_breakout: the bot waits at the hall closet with the torch on; the moment it is sensed it gets
## in. Brief 6.7: it saw the bot go in - it walks straight to the spot and tears it open after 1.0 s
## (sound.md 7.3 inside a spot), death `saw_hiding`.
func _case_seen() -> void:
	if not await start_preset(&"after_breakout"):
		return
	await torch(false)
	if not await open_door(&"door_child_bedroom", &"child_bedroom"):
		return
	var spot: HidingSpotBase = Level.get_by_id(&"hide_hall_closet") as HidingSpotBase
	var far: Callable = func() -> bool:
		var room: StringName = Level.room_at(stalker().global_position)
		return room != &"hallway" and stalker_path_m() >= 12.0
	check(await lie_low(&"hide_child_closet", far, 240.0), "it goes far off (child's room)")
	if not await bot.walk_points(hallway_points(16.1, 11.2)):
		return
	if not await bot.approach(spot, &"hallway", spot.get_exit_position()):
		return
	# Torch off until it is in view down the hallway, then on: it senses the light at up to 14 m.
	var senses: StalkerSenses = stalker().senses
	var in_view: Callable = func() -> bool:
		var d: float = bot.stalker_distance()
		return senses.can_see_player_line(Game.player) and d <= 12.0 and d >= 4.0
	var seen: bool = await bot.wait_until(in_view, 240.0)
	check(seen, "it comes into view down the hallway")
	if not seen:
		return
	await torch(true)
	var sensed: bool = await bot.wait_until(
		func() -> bool: return Game.run_time_s - senses.last_sensed_time_s < 0.05, 3.0
	)
	check(sensed, "it senses the torch")
	if not sensed:
		return
	bot.log_event(
		(
			"TEST: it senses the bot %.1f m away (%s); the bot gets in"
			% [bot.stalker_distance(), stalker().get_state()]
		)
	)
	await bot.interact(spot)
	var t_in: float = INF
	if await bot.wait_until(func() -> bool: return spot.get_occupant() == Game.player, 3.0):
		t_in = bot.clock_s
	var torn: bool = await bot.wait_until(
		func() -> bool: return is_finite(event_time(t_in, "stalker attack")), 4.0
	)
	check(torn, "brief 6.7: it saw the bot go in -> attack on the spot")
	var t_a: float = event_time(t_in - 0.2, "stalker attack")
	check(t_a - t_in <= 0.05, "it acts on the entry at once")
	await bot.wait_until(func() -> bool: return Game.state == Ids.STATE_DEAD, 15.0)
	var t_d: float = event_time(t_a, "PLAYER DIED")
	check_eq(Game.death_cause, Ids.DEATH_SAW_HIDING, "the cause is saw_hiding")
	# The tear (sound.md 7.3 inside a hiding spot; T = tear_started).
	var tear_t: float = t_d - 1.0
	bot.log_event("TEST: tear at %.2f, death at %.2f" % [tear_t, t_d])
	check(
		_flat(stalker().global_position, spot.get_exit_position()) <= 0.8,
		"it tore it open from the stand point"
	)
	expect_sound_once(
		&"stalker_snarl",
		tear_t,
		0.05,
		Vector3.INF,
		0.0,
		"7.3 T 0.00 its snarl",
		Vector2(tear_t - 0.1, t_d)
	)
	expect_sound_once(
		&"wood_splinter",
		tear_t + 0.40,
		0.05,
		spot.global_position,
		1.2,
		"7.3 T 0.40 the closet torn",
		Vector2(tear_t, t_d)
	)
	expect_sound_once(
		&"breath_gasp",
		tear_t + 0.55,
		0.05,
		Vector3.INF,
		0.0,
		"7.3 T 0.55 the gasp",
		Vector2(tear_t, t_d)
	)
	check(
		bot.noises_since(tear_t, &"breath_gasp").is_empty(),
		"7.3: the gasp of the tear is no noise event"
	)
	expect_sound_once(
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
func _case_caught() -> void:
	if not await start_preset(&"after_breakout"):
		return
	await torch(true)
	if not await open_door(&"door_child_bedroom", &"child_bedroom"):
		return
	var door: DoorBase = Level.get_by_id(&"door_child_bedroom") as DoorBase
	if not await bot.walk_to(Vector3(17.2, 0, 3.7)):
		return
	await bot.aim(door)
	var chased: bool = await bot.wait_until(
		func() -> bool: return stalker().get_state() == Ids.STALKER_CHASE, 180.0
	)
	check(chased, "it sees the light and gives chase")
	if not chased:
		return
	var t_c: float = bot.clock_s
	var d0: float = bot.stalker_distance()
	bot.log_event("TEST: chase starts %.1f m away; the bot slams the door" % d0)
	expect_sound_once(
		&"stalker_shriek",
		t_c,
		0.05,
		Vector3.INF,
		0.0,
		"8.1 chase: the shriek",
		Vector2(t_c - 0.1, t_c + 0.1)
	)
	expect_sound_once(
		&"sting_spotted",
		t_c,
		0.1,
		Vector3.INF,
		0.0,
		"10 T1: the sting",
		Vector2(t_c - 0.1, t_c + 0.2)
	)
	await bot.interact(door)
	var slammed: bool = await bot.wait_until(
		func() -> bool: return door.get_state() == Ids.DOOR_CLOSED, 1.5
	)
	check(slammed, "the bot slams the door in its face")
	if slammed:
		c.expect_event(t_c, &"door_slam", 0.55, 1.5, "the slam (EVENT 0.55)")
	await bot.walk_to(Vector3(18.6, 0, 4.4))
	await bot.face_point(door.get_doorway_position())
	await bot.wait_until(func() -> bool: return Game.state == Ids.STATE_DEAD, 20.0)
	var t_d: float = event_time(t_c, "PLAYER DIED")
	check(is_finite(t_d), "it kills the player")
	if not is_finite(t_d):
		return
	var t_open: float = event_time(t_c, "door door_child_bedroom open")
	if slammed:
		check(is_finite(t_open) and t_open < t_d, "brief 6.1: it bursts through the closed door")
		expect_sound_once(
			&"door_shove",
			t_open,
			1.0,
			door.get_focus_position(),
			1.5,
			"8.1 chase: the shove",
			Vector2(t_c + 0.4, t_d)
		)
		expect_sound_once(
			&"wood_splinter",
			t_open,
			1.0,
			door.get_focus_position(),
			1.5,
			"8.1 chase: splinters",
			Vector2(t_c + 0.4, t_d)
		)
	var run_speed: float = _mean_speed(t_c + 0.5, minf(t_open, t_d) - 0.6)
	bot.log_event("TEST: it ran at %.2f m/s" % run_speed)
	check_near(run_speed, 4.2, 0.4, "brief 6.5: chase speed at menace 1")
	check(
		not sounds_in(&"stalker_snarl", t_c + 1.0, t_d).is_empty(),
		"8.1 chase: it snarls as it runs"
	)
	check(
		sounds_in(&"stalker_breath_rattle", t_c + 0.3, t_d).is_empty(), "8.1 chase: no breath loop"
	)
	expect_event_at("tension chase", t_c, 0.1, "sound.md 10: level 2 in the chase")
	var t_a: float = event_time(t_c, "stalker attack")
	check_near(t_d - t_a, 0.6, 0.05, "brief 5.5: the grab takes 0.6 s")
	expect_sound_once(
		&"stalker_attack",
		t_a,
		0.05,
		Vector3.INF,
		0.0,
		"8.1: its attack at the grab",
		Vector2(t_a - 0.1, t_d)
	)
	check(
		_flat(stalker().global_position, Game.player.global_position) <= 1.3,
		"it grabbed from within 1.2 m"
	)
	check_eq(Game.death_cause, Ids.DEATH_SAW_LIGHT, "the cause is saw_light (torch on)")
	await check_death(t_d, Ids.DEATH_SAW_LIGHT)
	await retry_by_touch()


## Brief 5.5 / sound.md 7.3 / tech.md 3.4: the open-death sounds, the cut at 0.9 s, 2.0 s of total
## silence, the line by cause, the time survived, the buttons at 4.4 s; no world sound after the cut.
func check_death(t_d: float, cause: StringName) -> void:
	var run_s: float = Game.run_time_s
	await bot.wait_until(func() -> bool: return bot.clock_s >= t_d + 4.6, 6.0)
	expect_sound_once(
		&"stalker_shriek",
		t_d,
		0.05,
		stalker().get_head_position(),
		1.0,
		"7.3 death 0.00 its shriek",
		Vector2(t_d - 0.01, t_d + 1.0)
	)
	expect_sound_once(
		&"flashlight_die",
		t_d + 0.3,
		0.05,
		Vector3.INF,
		0.0,
		"7.3 death 0.30 the torch dies",
		Vector2(t_d, t_d + 1.0)
	)
	expect_sound_once(
		&"death_crack",
		t_d + 0.55,
		0.05,
		Vector3.INF,
		0.0,
		"7.3 death 0.55 the crack",
		Vector2(t_d, t_d + 1.0)
	)
	var after_cut: Array[String] = []
	for s: Dictionary in bot.sounds_since(t_d + Balance.DEATH_CUT_S + 0.02):
		if float(s["t"]) > t_d + 4.5:
			continue
		if s["group"] == &"death_drone":
			continue
		after_cut.append(
			"%.2f %s%s" % [float(s["t"]) - t_d, s["group"], " (refused)" if s["blocked"] else ""]
		)
	check(
		after_cut.is_empty(),
		"ground rule 8: nothing is played after the cut (asked for: %s)" % [after_cut]
	)
	var drone: Array[Dictionary] = sounds_in(&"death_drone", t_d, t_d + 4.5)
	check(
		drone.size() == 1 and absf(float(drone[0]["t"]) - t_d - 2.9) <= 0.05,
		"7.3: the death drone at 2.9 s"
	)
	var live: Array[String] = live_groups()
	check(
		live.size() == 1 and live[0] == "death_drone",
		"after the cut only the death drone sounds (%s)" % [live]
	)
	var death: DeathScreen = c.screens().get_node(^"Death") as DeathScreen
	check(death.is_visible_in_tree(), "the death screen shows")
	check_eq(
		death.get_line_text(),
		GameText.get_text(GameText.DEATH_LINES, cause),
		"the death line for %s" % cause
	)
	check_eq(
		death.get_time_text(),
		(
			"%s %s"
			% [GameText.get_text(GameText.SCREEN, &"time_survived"), DeathScreen.format_time(run_s)]
		),
		"the time survived"
	)
	check(death.are_buttons_shown(), "the buttons at 4.4 s")
	bot.log_event('TEST: death screen "%s" / "%s"' % [death.get_line_text(), death.get_time_text()])


## RETRY by a real touch on the button: a clean new run (brief 5.5 "full restart").
func retry_by_touch() -> void:
	var death: DeathScreen = c.screens().get_node(^"Death") as DeathScreen
	var button: Button = death.get_try_again_button()
	var t0: float = bot.clock_s
	await bot.touch_screen(button.get_global_rect().get_center())
	var ok: bool = await bot.wait_until(
		func() -> bool: return Game.state == Ids.STATE_PLAYING, 30.0
	)
	check(ok, "TRY AGAIN by a touch starts a new run")
	if not ok:
		return
	c.expect_sound(t0, &"ui_tap", 0.2, "TRY AGAIN knocks (ui_tap)")
	var t_run: float = bot.clock_s
	await bot.wait_s(5.0)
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
		check_eq(Inventory.count(item), 0, "new run: no %s" % item)
	for flag: StringName in [
		Ids.FLAG_BANK_SMASHED,
		Ids.FLAG_STALKER_RELEASED,
		Ids.FLAG_STUDY_UNLOCKED,
		Ids.FLAG_HAS_PISTOL
	]:
		check(not bool(Game.get_flag(flag)), "new run: %s cleared" % flag)
	check_eq(int(Game.get_flag(Ids.FLAG_BOARDS_LEFT, 3)), 3, "new run: three boards")
	check_eq(Game.menace, 0, "new run: menace 0")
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
		check_eq((Level.get_by_id(id) as DoorBase).get_state(), doors[id], "new run: %s" % id)
	for light: LightBase in Level.get_lights():
		var on: bool = (
			light.instance_id == &"light_kitchen" or light.instance_id == &"light_hallway"
		)
		check_eq(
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
		check(Level.get_by_id(id) != null, "new run: %s is back" % id)
	var s: Stalker = stalker()
	check_eq(s.get_state(), Ids.STALKER_DORMANT, "new run: the stalker sleeps again")
	check(
		_flat(s.global_position, Level.get_point(&"nest_point").global_position) < 0.5,
		"new run: at its nest"
	)
	check_eq(Level.player_room, &"utility_room", "new run: the player in utility_room")
	check(p.get_flag(Ids.PFLAG_FLASHLIGHT_ON), "new run: the torch on")
	check_near(p.get_battery_ratio(), 1.0, 0.02, "new run: the battery full")
	check(not p.is_hiding() and p.get_movement_state() == Ids.MOVE_IDLE, "new run: standing")
	for group: StringName in [&"amb_rain_window", &"metal_tick"]:
		check(
			not sounds_in(group, t_run - 0.5, bot.clock_s).is_empty(),
			"new run: the emitter %s sounds" % group
		)
	var live: Array[String] = live_groups()
	check(live.has("amb_rain_window"), "new run: the rain on the window is live (%s)" % [live])
	check(live.has("stalker_breath_close"), "new run: its sleeping breath behind the cellar door")
	var hud: Hud = c.hud()
	check(not hud.status_panel.is_ammo_shown(), "new run: no ammo on the HUD")
	check(not hud.touch_controls.is_lesson_pulsing(), "new run: HOLD BREATH not pulsing")
	check_eq(
		c.line_text(&"objective"),
		GameText.get_text(GameText.OBJECTIVES, &"obj_start"),
		"new run: obj_start"
	)
	check_eq(director().tension.get_level(), 0, "new run: no tension")
	check(
		not (c.screens().get_node(^"Death") as Control).is_visible_in_tree(),
		"new run: the death screen is gone"
	)
