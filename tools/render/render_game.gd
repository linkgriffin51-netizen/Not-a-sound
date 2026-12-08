extends SceneTree
## Software-render harness for the whole game (not game content; tools/ has a .gdignore). Runs the real
## res://scenes/main.tscn in a 1920 x 1080 window with the project's own stretch settings (Main sizes
## the 640 x 360 world view, the post material, the HUD and the screens: what the phone composes),
## drives it only through the game's API (Game, Controls, Inventory, Level, PlayerBase, StalkerBase,
## DoorBase, LightBase, the HUD / screens getters) and the debug starts of tech.md 7
## (HouseLevel.apply_debug_start on the level Main loaded), and saves the composed window frame at the
## moments listed in SHOTS below (NN_name.png) plus, for 3D frames, the 640 x 360 world view before the
## post pass (internal/NN_name.png).
## Two harness-only liberties, both render tricks that never change what is drawn: the stalker is
## frozen (process_mode DISABLED) while it is posed or kept out of the way, and the player is placed
## with warp_to / Head.set_pitch instead of being walked there.
## Run it like render_look.gd (README.md), with a 1920 x 1440 xvfb screen and --fixed-fps 60:
##   xvfb-run -a -s "-screen 0 1920x1440x24" godot --path projects/not-a-sound --rendering-driver vulkan
##     --rendering-method mobile --resolution 1920x1080 --audio-driver Dummy --fixed-fps 60
##     -s res://tools/render/render_game.gd -- --out=<folder>
## Autoloads and class_name scripts are only touched at run time (untyped), as in render_player.gd.

const OUT_DEFAULT: String = "/tmp/game_shots"
const MAIN: String = "res://scenes/main.tscn"
const FPS: float = 60.0
## Room views (shots 04-14): name, feet position, look-at point. Feet = a step inside the doorway the
## player comes in by (door / opening centres of level_art A2); look-at = the room's telling side (A4).
const ROOM_VIEWS: Array = [
	["04_utility_room", Vector3(-0.7, 0.0, 1.75), Vector3(-2.4, 0.8, 3.2)],
	["05_kitchen", Vector3(0.6, 0.0, 1.75), Vector3(5.0, 1.0, 0.55)],
	["06_living_room", Vector3(2.5, 0.0, 5.3), Vector3(1.0, 0.6, 8.2)],
	["07_foyer", Vector3(7.95, 0.0, 5.0), Vector3(7.95, 1.1, 8.3)],
	["08_hallway", Vector3(5.7, 0.0, 3.7), Vector3(16.0, 1.2, 3.7)],
	["09_bathroom", Vector3(14.75, 0.0, 5.2), Vector3(14.6, 0.5, 7.4)],
	["10_child_bedroom", Vector3(16.9, 0.0, 3.7), Vector3(19.7, 0.9, 3.9)],
	["11_master_bedroom", Vector3(13.75, 0.0, 2.2), Vector3(14.0, 0.5, -1.4)],
	["12_study", Vector3(10.4, 0.0, 6.35), Vector3(11.65, 0.7, 8.3)],
]
const STAIRS_VIEW: Array = [
	"13_cellar_stairs", Vector3(5.5, -0.15, 0.55), Vector3(9.75, -2.0, 0.55)
]
const CELLAR_VIEW: Array = ["14_cellar", Vector3(9.75, -2.6, 1.9), Vector3(1.0, -1.8, 2.4)]

var _out: String = OUT_DEFAULT
var _main: Node = null
var _done: bool = false
var _skipped: Array[String] = []
var _saved: int = 0


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(_out + "/internal")
	print(
		"render_game: adapter=",
		RenderingServer.get_video_adapter_name(),
		" method=",
		RenderingServer.get_current_rendering_method()
	)
	root.size = Vector2i(1920, 1080)
	_main = (load(MAIN) as PackedScene).instantiate()
	root.add_child(_main)
	current_scene = _main
	_run()


func _process(_delta: float) -> bool:
	return _done


# ------------------------------------------------------------------ helpers


func _g(autoload_name: String) -> Node:
	return root.get_node(NodePath("/root/" + autoload_name))


func _frames(n: int) -> void:
	for i: int in n:
		await process_frame


func _secs(s: float) -> void:
	await _frames(maxi(1, roundi(s * FPS)))


func _wait_until(condition: Callable, timeout_s: float) -> bool:
	var left: int = roundi(timeout_s * FPS)
	while left > 0:
		if condition.call():
			return true
		await process_frame
		left -= 1
	return bool(condition.call())


func _save(shot_name: String, world: bool = true) -> void:
	await process_frame
	var path: String = "%s/%s.png" % [_out, shot_name]
	root.get_texture().get_image().save_png(path)
	if world:
		var vp: SubViewport = _main.call(&"get_world_viewport") as SubViewport
		vp.get_texture().get_image().save_png("%s/internal/%s.png" % [_out, shot_name])
	_saved += 1
	var player: Node = _player()
	var info: String = ""
	if player != null and is_instance_valid(player):
		info = (
			" feet=%s torch=%s target=%s"
			% [
				(player as Node3D).global_position.snapped(Vector3.ONE * 0.01),
				player.call(&"get_flag", &"flashlight_on"),
				_target_name(),
			]
		)
	print("render_game: saved ", path, " ", root.size, " state=", _g("Game").get(&"state"), info)


func _skip(shot_name: String, why: String) -> void:
	_skipped.append("%s: %s" % [shot_name, why])
	print("render_game: SKIP ", shot_name, " - ", why)


func _player() -> Node:
	return _g("Game").get(&"player") as Node


func _stalker() -> Node3D:
	return _g("Game").get(&"stalker") as Node3D


func _level() -> Node:
	return _main.call(&"get_level") as Node


func _screens() -> Control:
	return _main.get_node(^"ScreenLayer/Screens") as Control


func _by_id(id: StringName) -> Node:
	return _g("Level").call(&"get_by_id", id) as Node


func _target_name() -> String:
	var player: Node = _player()
	if player == null:
		return "-"
	var target: Node = player.call(&"get_interaction_target") as Node
	return "-" if target == null else String(target.name)


func _tap(action: StringName, held_frames: int = 2) -> void:
	_g("Controls").call(&"press", action)
	await _frames(held_frames)
	_g("Controls").call(&"release", action)
	await process_frame


## Places the player's feet and turns the view toward `look_at` (yaw from A0, pitch on the Head).
func _place(feet: Vector3, look_at: Vector3) -> void:
	var player: Node3D = _player() as Node3D
	var flat: Vector3 = look_at - feet
	var yaw: float = rad_to_deg(atan2(-flat.x, -flat.z))
	player.call(&"warp_to", feet, yaw)
	await _frames(3)
	_aim(look_at)
	await _frames(2)


func _aim(look_at: Vector3) -> void:
	var player: Node3D = _player() as Node3D
	var eye: Vector3 = player.call(&"get_eye_position")
	var d: Vector3 = look_at - eye
	var pitch: float = rad_to_deg(atan2(d.y, Vector2(d.x, d.z).length()))
	player.get_node(^"Head").call(&"set_pitch", pitch)


func _torch(on: bool) -> void:
	var player: Node = _player()
	if bool(player.call(&"get_flag", &"flashlight_on")) == on:
		return
	if on and bool(player.call(&"is_in_dark_zone")):
		return  # the button only blips there (B2.5); the light stays dead
	await _tap(&"flashlight")
	await _secs(0.4)


func _freeze_stalker(frozen: bool) -> void:
	var stalker: Node3D = _stalker()
	if stalker != null:
		stalker.process_mode = (Node.PROCESS_MODE_DISABLED if frozen else Node.PROCESS_MODE_INHERIT)


## Moves the frozen stalker out of sight (retreat_point_2, master bedroom).
func _park_stalker() -> void:
	var stalker: Node3D = _stalker()
	if stalker == null:
		return
	_freeze_stalker(true)
	var point: Node3D = _g("Level").call(&"get_point", &"retreat_point_2") as Node3D
	if point != null:
		stalker.global_position = point.global_position


## Puts the stalker in `state` for `run_frames` live frames (so the body takes that state's pose), then
## freezes it at `at`, facing `face`.
func _pose_stalker(
	state: StringName, data: Dictionary, at: Vector3, face: Vector3, run_frames: int
) -> void:
	var stalker: Node3D = _stalker()
	_freeze_stalker(false)
	stalker.global_position = at
	_set_stalker_yaw(face)
	stalker.call(&"force_state", state, data)
	await _frames(run_frames)
	_freeze_stalker(true)
	stalker.global_position = at
	_set_stalker_yaw(face)
	await _frames(2)


func _set_stalker_yaw(face: Vector3) -> void:
	var stalker: Node3D = _stalker()
	var flat: Vector3 = face - stalker.global_position
	stalker.rotation.y = atan2(-flat.x, -flat.z)


func _playing() -> bool:
	return _g("Game").get(&"state") == &"playing" and bool(_g("Level").get(&"is_ready"))


## Game.start_run() (what TRY AGAIN / PLAY AGAIN call), then waits for Main's reload and begin_play.
func _new_run() -> bool:
	_g("Game").call(&"start_run")
	await _frames(3)
	var ok: bool = await _wait_until(_playing, 30.0)
	await _secs(1.5)  # the run-start sash drop
	return ok


func _debug_start(preset: StringName) -> void:
	_level().call(&"apply_debug_start", preset)
	await _frames(4)
	print("render_game: debug start ", preset, " menace=", _g("Game").get(&"menace"))


# ------------------------------------------------------------------ the run


func _run() -> void:
	await process_frame  # the root and the autoloads enter the tree after _initialize
	await _title()
	if await _begin():
		await _start_rooms()
		await _interactions()
		await _hiding()
	else:
		_skip("02-22", "BEGIN never reached playing")
	if await _new_run():
		await _debug_start(&"armed")
		_park_stalker()
		await _armed_views()
		await _stalker_views()
	else:
		_skip("13-14, 23-30", "the second run never started")
	if await _new_run():
		await _debug_start(&"finale")
		_park_stalker()
		await _finale()
	else:
		_skip("31-32, 34", "the finale run never started")
	if await _new_run():
		await _debug_start(&"after_breakout")
		await _death()
	else:
		_skip("26, 33", "the death run never started")
	if await _new_run():
		await _debug_start(&"finale")
		_park_stalker()
		await _hud_and_screens()
	else:
		_skip("35-38", "the last run never started")
	print("render_game: done, saved %d frames" % _saved)
	for line: String in _skipped:
		print("render_game: skipped ", line)
	_done = true


func _title() -> void:
	var ok: bool = await _wait_until(
		func() -> bool:
			return (
				_g("Game").get(&"state") == &"title"
				and bool(_g("Level").get(&"is_ready"))
				and float(_screens().call(&"get_cover_alpha")) < 0.01
			),
		40.0
	)
	if not ok:
		_skip("01_title", "the title never faded in")
		return
	await _secs(1.0)
	await _save("01_title")


func _begin() -> bool:
	var begin: Button = _screens().get_node(^"Title").call(&"get_begin_button") as Button
	if begin == null:
		return false
	begin.pressed.emit()
	if not await _wait_until(_playing, 30.0):
		return false
	await _secs(2.0)  # the sash drop and the first tutorial
	await _torch(false)
	await _secs(0.3)
	await _save("02_start_torch_off")
	await _torch(true)
	await _secs(0.3)
	await _save("03_start_torch_on")
	return true


func _start_rooms() -> void:
	for row: Array in ROOM_VIEWS:
		await _place(row[1], row[2])
		await _torch(true)
		await _secs(0.6)
		await _save(row[0])
	# 15: the hallway under its own bulb (on at start), torch off. 16: the living room (bulb off at
	# start), torch off: what "dark" is (B2.4 T1).
	await _place(Vector3(5.7, 0.0, 3.7), Vector3(16.0, 1.2, 3.7))
	await _torch(false)
	await _secs(0.5)
	await _save("15_hallway_light_on_torch_off")
	await _place(Vector3(2.5, 0.0, 5.3), Vector3(1.0, 0.6, 8.2))
	await _secs(0.5)
	await _save("16_dark_room_torch_off")
	await _torch(true)


func _interactions() -> void:
	# 17: door_child_bedroom (closed at start) from the hallway, 1.1 m away.
	await _place(Vector3(15.2, 0.0, 3.7), Vector3(16.3, 1.0, 3.7))
	await _secs(0.5)
	await _save("17_closed_door_prompt")
	# 18: drawer_kitchen_2 (battery_01) opened with a tap, then the battery in view.
	await _place(Vector3(1.1, 0.0, 1.35), Vector3(1.1, 0.72, 0.6))
	await _secs(0.3)
	print("render_game: drawer target ", _target_name())
	await _tap(&"interact")
	await _secs(0.8)
	_aim(Vector3(1.1, 0.6, 0.85))
	await _secs(0.4)
	await _save("18_drawer_open_pickup")
	# 19: note_02 on the kitchen table, read with a tap.
	await _place(Vector3(2.5, 0.0, 1.45), Vector3(2.5, 0.76, 2.4))
	await _secs(0.3)
	print("render_game: note target ", _target_name())
	await _tap(&"interact")
	await _secs(0.6)
	if _g("Game").get(&"state") == &"reading":
		await _save("19_note_open")
		_g("Game").call(&"close_note")
		await _secs(0.5)
	else:
		_skip("19_note_open", "the tap did not open note_02 (target %s)" % _target_name())


## Enters a hiding spot the way the player does: stand at its stand point, face it, tap INTERACT.
func _enter_spot(spot_id: StringName, feet: Vector3, look_at: Vector3) -> bool:
	await _place(feet, look_at)
	await _secs(0.3)
	var spot: Node = _by_id(spot_id)
	if _target_name() != String(spot_id):
		print(
			(
				"render_game: %s not targeted (%s); entering through enter_hiding"
				% [spot_id, _target_name()]
			)
		)
		_player().call(&"enter_hiding", spot)
	else:
		await _tap(&"interact")
	return await _wait_until(
		func() -> bool: return bool(_player().get_node(^"Hiding").call(&"is_inside")), 4.0
	)


func _leave_spot() -> void:
	await _tap(&"exit_hide")
	await _wait_until(func() -> bool: return not bool(_player().call(&"is_hiding")), 4.0)
	await _secs(0.3)


func _hiding() -> void:
	if await _enter_spot(&"hide_hall_closet", Vector3(10.7, 0.0, 3.4), Vector3(10.7, 1.2, 2.8)):
		await _secs(0.8)
		await _save("20_closet_slats")
		_g("Controls").call(&"press", &"hold_breath")
		await _secs(1.1)
		await _save("22_hold_breath_a")
		await _frames(13)
		await _save("22_hold_breath_b")
		_g("Controls").call(&"release", &"hold_breath")
		await _secs(0.5)
		await _leave_spot()
	else:
		_skip("20, 22", "could not get into hide_hall_closet")
	if await _enter_spot(&"hide_child_bed", Vector3(18.5, 0.0, 2.8), Vector3(18.95, 0.15, 2.8)):
		await _secs(0.8)
		await _save("21_under_bed")
		await _leave_spot()
	else:
		_skip("21_under_bed", "could not get under hide_child_bed")


func _armed_views() -> void:
	# 27: the study with light_study switched on, pistol drawn.
	var light: Node = _by_id(&"light_study")
	if light != null:
		light.call(&"switch_to", true)
	await _place(Vector3(10.4, 0.0, 5.6), Vector3(12.4, 0.8, 8.0))
	await _torch(true)
	await _tap(&"pistol")
	await _secs(0.8)
	print("render_game: magazine ", _player().call(&"get_magazine"))
	await _save("27_pistol_lit_room")
	await _tap(&"pistol")
	await _secs(0.6)
	if light != null:
		light.call(&"switch_to", false)
	# 13 / 14 / 29 / 30: stairs and cellar (after the breakout, as a player can first reach them).
	await _place(Vector3(5.0, 0.0, 0.55), STAIRS_VIEW[2])
	await _torch(true)
	await _place(STAIRS_VIEW[1], STAIRS_VIEW[2])
	await _secs(0.8)
	await _save(STAIRS_VIEW[0])
	await _place(CELLAR_VIEW[1], CELLAR_VIEW[2])
	await _secs(0.8)
	await _save(CELLAR_VIEW[0])
	await _place(Vector3(9.75, -2.6, 0.55), Vector3(5.0, -1.8, 3.2))
	await _secs(0.8)
	await _save("29_cellar_from_stair_foot")
	await _place(Vector3(3.6, -2.6, 5.5), Vector3(1.3, -2.4, 5.5))
	await _secs(0.8)
	await _save("30_nest")
	# 28: in the north aisle, pistol drawn, the stalker 3.5 m ahead in the dark; one shot.
	await _place(Vector3(8.0, -2.6, 2.2), Vector3(4.5, -1.2, 2.3))
	await _tap(&"pistol")
	await _secs(0.8)
	var at: Vector3 = Vector3(4.5, -2.6, 2.3)
	await _pose_stalker(&"patrol", {"target": at}, at, Vector3(8.0, -2.6, 2.2), 20)
	_aim(at + Vector3(0.0, 1.4, 0.0))
	await _secs(0.3)
	await _save("28_before_shot_dark")
	_g("Controls").call(&"press", &"fire")
	for i: int in 4:
		await _save("28_muzzle_flash_f%d" % (i + 1))
	_g("Controls").call(&"release", &"fire")
	await _secs(0.5)
	await _tap(&"pistol")
	_park_stalker()


func _stalker_views() -> void:
	var player_feet: Vector3 = Vector3(5.7, 0.0, 3.7)
	await _place(player_feet, Vector3(11.7, 1.3, 3.7))
	await _torch(true)
	await _secs(0.4)
	# 23: 6 m down the hallway, walking toward the player.
	var at: Vector3 = Vector3(11.7, 0.0, 3.7)
	await _pose_stalker(&"patrol", {"target": player_feet}, at, player_feet, 30)
	await _secs(0.2)
	await _save("23_stalker_6m_hallway")
	# 24: 2 m away, chase pose.
	at = Vector3(7.7, 0.0, 3.7)
	await _pose_stalker(&"chase", {}, Vector3(9.5, 0.0, 3.7), player_feet, 12)
	_stalker().global_position = at
	_set_stalker_yaw(player_feet)
	_aim(at + Vector3(0.0, 1.5, 0.0))
	await _secs(0.2)
	await _save("24_stalker_2m_chase")
	_park_stalker()
	# 25: from inside hide_foyer_closet, the stalker in the open door_study doorway.
	var door: Node = _by_id(&"door_study")
	if door != null:
		door.call(&"set_state", &"open")
	if await _enter_spot(&"hide_foyer_closet", Vector3(9.25, 0.0, 5.85), Vector3(9.25, 1.2, 5.3)):
		await _secs(0.8)
		at = Vector3(9.8, 0.0, 6.35)
		var closet: Vector3 = Vector3(9.25, 0.0, 5.85)
		await _pose_stalker(&"search", {"target": closet}, at, closet, 30)
		await _secs(0.2)
		await _save("25_stalker_doorway_from_closet")
		_park_stalker()
		await _leave_spot()
	else:
		_skip("25", "could not get into hide_foyer_closet")


func _finale() -> void:
	# 31: the finale debug start puts the player 1.5 m from door_front, facing it.
	_aim(Vector3(7.95, 1.1, 8.3))
	await _torch(true)
	await _secs(0.8)
	await _save("31_front_door_crowbar_prompt")
	var door: Node = _by_id(&"door_front")
	for attempt: int in 8:
		if door.call(&"get_state") == &"open":
			break
		_aim(Vector3(7.95, 1.1, 8.3))
		await process_frame
		_g("Controls").call(&"press", &"interact")
		await _secs(float(door.call(&"get_hold_duration", _player())) + 0.4)
		_g("Controls").call(&"release", &"interact")
		await _secs(0.6)
		print(
			"render_game: front door boards=",
			door.call(&"get_boards_left"),
			" bolt=",
			door.call(&"is_deadbolt_open"),
			" state=",
			door.call(&"get_state")
		)
	if door.call(&"get_state") != &"open":
		_skip("32, 34", "door_front never opened")
		return
	_aim(Vector3(7.95, 1.0, 9.5))
	await _secs(1.0)
	await _save("32_front_door_open_porch")
	_g("Controls").call(&"set_move", Vector2(0.0, 1.0))
	await _wait_until(func() -> bool: return _g("Game").get(&"state") == &"escaped", 8.0)
	_g("Controls").call(&"set_move", Vector2.ZERO)
	if _g("Game").get(&"state") != &"escaped":
		_skip("34_escape_screen", "walking through the door did not escape")
		return
	await _secs(7.0)
	await _save("34_escape_screen", false)


func _death() -> void:
	var feet: Vector3 = Vector3(8.0, 0.0, 3.7)
	await _place(feet, Vector3(12.0, 1.4, 3.7))
	await _torch(true)
	await _secs(0.3)
	var stalker: Node3D = _stalker()
	_freeze_stalker(false)
	stalker.global_position = Vector3(9.0, 0.0, 3.7)
	_set_stalker_yaw(feet)
	stalker.call(&"force_state", &"attack", {"cause": &"saw_close"})
	for t: float in [0.2, 0.3, 0.4, 0.5, 0.6]:
		await _frames(6 if t > 0.2 else 12)
		await _save("26_attack_%.1fs" % t)
	if not await _wait_until(func() -> bool: return _g("Game").get(&"state") == &"dead", 3.0):
		_skip("33_death_screen", "the attack did not kill")
		return
	await _secs(5.0)
	await _save("33_death_screen", false)


func _hud_and_screens() -> void:
	# 37: the study lit, pistol drawn (2 / 2 so RELOAD shows), looking at door_study within reach,
	# stamina below 100 % after a short sprint, every key item carried.
	var light: Node = _by_id(&"light_study")
	if light != null:
		light.call(&"switch_to", true)
	await _place(Vector3(11.0, 0.0, 7.4), Vector3(11.0, 1.0, 5.0))
	_g("Controls").call(&"set_move", Vector2(0.0, 1.0))
	await _tap(&"sprint")
	await _secs(1.0)
	_g("Controls").call(&"set_move", Vector2.ZERO)
	await _place(Vector3(10.95, 0.0, 6.35), Vector3(9.8, 1.0, 6.35))
	await _torch(true)
	await _tap(&"pistol")
	await _secs(0.8)
	await _save("37_play_hud")
	root.size = Vector2i(1920, 1440)
	await _secs(0.5)
	await _save("38_play_hud_1920x1440")
	root.size = Vector2i(1920, 1080)
	await _secs(0.5)
	_g("Game").call(&"pause")
	await _secs(0.6)
	await _save("35_pause", false)
	var pause: Node = _screens().get_node(^"Pause")
	pause.emit_signal(&"options_requested")
	await _secs(0.5)
	await _save("36_options", false)
