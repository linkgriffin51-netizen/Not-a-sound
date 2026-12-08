extends TestCase
## Package player, acceptance of tech.md 10.3 (items 1-14). The scene has a 12 x 12 m wood
## FloorSurface, a tile strip, one creaky_board zone 0.6 m deep, a wall, a low ceiling, a hiding spot
## of each kind (HidingSpotBase) and a StalkerBase stand-in; the player is driven through Controls.
## Interaction targets are Interactable subclasses made here. Noise from NoiseBus, sounds from
## Sfx.sound_played and a recording SfxBackend. Not headless (Xogot): a sandbox to walk, hide, use the torch.


class RecordingBackend:
	extends SfxBackend
	var voices: Array[Dictionary] = []
	var _next: int = 0

	func start_voice(
		clip: SfxClip,
		_position: Vector3,
		_target: Node3D,
		volume_db: float,
		pitch: float,
		_fade_in_s: float
	) -> int:
		_next += 1
		voices.append({"group": clip.group, "pitch": pitch, "volume_db": volume_db})
		return _next


class TestTarget:
	extends Interactable
	var kind_value: Interactable.Kind = Interactable.Kind.TAP
	var hold_s: float = 0.8
	var modes: Array[StringName] = []
	var begins: int = 0
	var ends: int = 0
	var finishes: int = 0
	var finish_frame: int = -1

	func get_kind(_actor: PlayerBase) -> Interactable.Kind:
		return kind_value

	func get_hold_duration(_actor: PlayerBase) -> float:
		return hold_s

	func interact(actor: PlayerBase, mode: StringName) -> void:
		modes.append(mode)
		super(actor, mode)

	func hold_begin(actor: PlayerBase) -> void:
		begins += 1
		super(actor)

	func hold_end(actor: PlayerBase) -> void:
		ends += 1
		super(actor)

	func hold_finished(_actor: PlayerBase) -> void:
		finishes += 1
		finish_frame = Engine.get_physics_frames()


const PLAYER_SCENE: String = "res://scenes/player/player.tscn"
const FRAME: float = 1.0 / 60.0
const CREAK_LANE_X: float = -5.0
const TILE_LANE_X: float = 5.0

var _player: Player = null
var _look: LookSettings = null
var _recorder: RecordingBackend = null
var _old_backend: SfxBackend = null
var _noises: Array[Dictionary] = []
var _sounds: Array[Dictionary] = []
var _player_groups: Dictionary = {}
var _gasps: int = 0
var _saved_sensitivity: float = 1.0
var _saved_brightness: float = 1.0

@onready var _stalker: StalkerBase = $Stalker as StalkerBase
@onready var _spots: Dictionary = {
	&"closet": $HideCloset as HidingSpotBase,
	&"locker": $HideLocker as HidingSpotBase,
	&"under_bed": $HideUnderBed as HidingSpotBase,
}


func run() -> bool:
	seed(20261208)
	_setup()
	begin_test_run()
	await wait_frames(3)
	await _test_walk()
	await _test_crouch()
	await _test_sprint()
	await _test_surfaces_and_creaks()
	await _test_stop_step_and_turn()
	await _test_look()
	await _test_flashlight()
	await _test_dark_zone()
	await _test_stalker_near()
	await _test_interaction()
	await _test_hiding()
	await _test_breath()
	await _test_glow_and_layers()
	await _test_shake_and_bob()
	await _test_tear_open()
	await _test_death()
	await _test_escape()
	_teardown()
	return true


# ------------------------------------------------------------------ setup and helpers
func _setup() -> void:
	_look = LookSettings.get_default()
	_player = $Player as Player
	_saved_sensitivity = Settings.look_sensitivity
	_saved_brightness = Settings.brightness
	Settings.look_sensitivity = 1.0
	Settings.brightness = 1.0
	_old_backend = Sfx.get_backend()
	_recorder = RecordingBackend.new()
	Sfx.set_backend(_recorder)
	NoiseBus.noise_emitted.connect(_on_noise)
	Sfx.sound_played.connect(_on_sound_played)
	_stalker.global_position = Vector3(0.0, -50.0, 0.0)
	_collect_player_groups(_player)


func _teardown() -> void:
	Controls.set_move(Vector2.ZERO)
	Settings.look_sensitivity = _saved_sensitivity
	Settings.brightness = _saved_brightness
	Sfx.set_backend(_old_backend)
	if _recorder.get_parent() != null:
		_recorder.get_parent().remove_child(_recorder)
	_recorder.free()


## Every group the player's sound hooks can play (sfx_* values, sfxp_* + each surface).
func _collect_player_groups(root: Node) -> void:
	var nodes: Array[Node] = [root]
	nodes.append_array(root.find_children("*", "", true, false))
	for node: Node in nodes:
		for prop: Dictionary in node.get_property_list():
			var prop_name: String = prop["name"]
			if prop_name.begins_with("sfx_"):
				_player_groups[StringName(node.get(prop_name))] = true
			elif prop_name.begins_with("sfxp_"):
				for surface: StringName in Ids.SURFACES:
					_player_groups[StringName(String(node.get(prop_name)) + String(surface))] = true


func _on_noise(event: NoiseEvent) -> void:
	(
		_noises
		. append(
			{
				"tag": event.tag,
				"loudness": event.loudness,
				"frame": Engine.get_physics_frames(),
				"source": event.source,
			}
		)
	)


func _on_sound_played(group: StringName, _clip: SfxClip, _pos: Vector3, _loudness: float) -> void:
	_sounds.append({"group": group, "frame": Engine.get_physics_frames()})


func _frame() -> int:
	return Engine.get_physics_frames()


## Noises since `frame` whose tag starts with `prefix`.
func _noises_since(frame: int, prefix: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for item: Dictionary in _noises:
		if int(item["frame"]) >= frame and String(item["tag"]).begins_with(prefix):
			result.append(item)
	return result


func _sounds_since(frame: int, group: StringName) -> int:
	var count: int = 0
	for item: Dictionary in _sounds:
		if int(item["frame"]) >= frame and item["group"] == group:
			count += 1
	return count


func _player_sounds_since(frame: int) -> int:
	var count: int = 0
	for item: Dictionary in _sounds:
		if int(item["frame"]) >= frame and _player_groups.has(item["group"]):
			count += 1
	return count


func _all_loudness(items: Array[Dictionary], expected: float, tolerance: float) -> bool:
	if items.is_empty():
		return false
	for item: Dictionary in items:
		if absf(float(item["loudness"]) - expected) > tolerance:
			return false
	return true


func _cancel_all() -> void:
	for action: StringName in Ids.ACTIONS:
		Controls.cancel(action)


## Stops, puts the player at `pos` facing `yaw_deg`, level pitch, and lets it settle.
func _place(pos: Vector3, yaw_deg: float, settle_frames: int = 4) -> void:
	Controls.set_move(Vector2.ZERO)
	_cancel_all()
	_player.warp_to(pos, yaw_deg)
	_player.head.set_pitch(0.0)
	await wait_frames(settle_frames)


func _tap(action: StringName, frames: int = 2) -> void:
	Controls.press(action)
	await wait_frames(frames)
	Controls.release(action)
	await wait_frames(1)


func _horizontal_speed(body: CharacterBody3D) -> float:
	return Vector2(body.velocity.x, body.velocity.z).length()


func _set_crouched(crouched: bool) -> void:
	if _player.movement.is_crouched() != crouched:
		await _tap(&"crouch")
	await wait_s(0.35)


# ------------------------------------------------------------------ 1 walk
func _test_walk() -> void:
	await _place(Vector3(0.0, 0.0, 5.0), 0.0, 70)
	var start: Vector3 = _player.global_position
	var frame: int = _frame()
	Controls.set_move(Vector2(0.0, 1.0))
	await wait_s(2.0)
	var travelled: float = (
		Vector2(_player.global_position.x - start.x, _player.global_position.z - start.z).length()
	)
	var steps: Array[Dictionary] = _noises_since(frame, "footstep_")
	Controls.set_move(Vector2.ZERO)
	check_near(travelled, 4.4, 0.3, "1: 2.0 s walk distance")
	check_near(float(steps.size()), 4.0, 1.0, "1: walk footstep count")
	check(_all_loudness(steps, 0.16, 0.005), "1: walk footsteps are 0.16")
	for item: Dictionary in steps:
		check_eq(item["tag"], &"footstep_wood", "1: footstep tag is the wood group")
	await wait_s(0.5)


# ------------------------------------------------------------------ 2 crouch
func _test_crouch() -> void:
	await _place(Vector3(0.0, 0.0, 5.0), 0.0, 70)
	var frame: int = _frame()
	await _tap(&"crouch", 1)
	var cloth: Array[Dictionary] = _noises_since(frame, "cloth_rustle")
	check(_all_loudness(cloth, 0.02, 0.001), "2: stance change is an EVENT of 0.02")
	await wait_s(0.3)
	check_near(_player.eye_height, 0.95, 0.001, "2: crouched eye height after 0.3 s")
	check_near(_player.head.position.y, 0.95, 0.002, "2: head at the crouched eye height")
	check_eq(_player.get_movement_state(), Ids.MOVE_CROUCH_IDLE, "2: crouch_idle")
	frame = _frame()
	Controls.set_move(Vector2(0.0, 1.0))
	await wait_s(1.0)
	check_near(_horizontal_speed(_player), 1.1, 0.01, "2: crouch_walk speed")
	check_eq(_player.get_movement_state(), Ids.MOVE_CROUCH_WALK, "2: crouch_walk state")
	await wait_s(1.0)
	Controls.set_move(Vector2.ZERO)
	var steps: Array[Dictionary] = _noises_since(frame, "footstep_")
	check(_all_loudness(steps, 0.048, 0.001), "2: crouched footsteps are 0.048")
	# Under a 1.3 m ceiling the player cannot stand up.
	await _place(Vector3(-5.0, 0.0, 3.4), 180.0, 10)
	await _set_crouched(true)
	Controls.set_move(Vector2(0.0, 1.0))
	await wait_s(1.6)
	Controls.set_move(Vector2.ZERO)
	await wait_frames(4)
	check(_player.global_position.z > 4.6, "2: crouched under the 1.3 m ceiling")
	await _tap(&"crouch")
	await wait_s(0.4)
	check(_player.movement.is_crouched(), "2: cannot stand under a 1.3 m ceiling")
	check_near(_player.eye_height, 0.95, 0.001, "2: still crouched eye height under the ceiling")
	await _tap(&"sprint")
	check(_player.movement.is_crouched(), "2: sprint cannot stand up under the ceiling either")
	Controls.set_move(Vector2(0.0, -1.0))
	await wait_s(1.6)
	Controls.set_move(Vector2.ZERO)
	await _set_crouched(false)
	check_near(_player.eye_height, 1.6, 0.001, "2: standing again in the open")


# ------------------------------------------------------------------ 3 sprint
func _test_sprint() -> void:
	await _place(Vector3(-3.7, 0.0, 1.0), 0.0, 10)
	_player.movement.set_stamina_ratio(1.0)
	Controls.set_move(Vector2(0.0, 1.0))
	await wait_s(0.3)
	var frame: int = _frame()
	await _tap(&"sprint", 1)
	var turn_px: float = rad_to_deg(4.6 / 3.7) / 60.0 / 0.18
	var winded_frame: int = -1
	var speed_checked: bool = false
	var sprint_steps: Array[Dictionary] = []
	for i: int in 420:
		Controls.add_look(Vector2(turn_px, 0.0))
		await wait_frames(1)
		if i == 60:
			check_near(_horizontal_speed(_player), 4.6, 0.02, "3: sprint speed")
			check_eq(_player.get_movement_state(), Ids.MOVE_SPRINT, "3: sprint state")
			speed_checked = true
		if winded_frame < 0 and _player.get_flag(Ids.PFLAG_WINDED):
			winded_frame = _frame()
			sprint_steps = _noises_since(frame, "footstep_")
			break
	check(speed_checked, "3: sprint lasted at least 1 s")
	check(winded_frame > 0, "3: stamina ran out")
	check_near((winded_frame - frame) * FRAME, 5.0, 0.2, "3: stamina empty after 5.0 s")
	check(_all_loudness(sprint_steps, 0.384, 0.005), "3: sprint footsteps are 0.384")
	var refused: bool = true
	for i: int in 270:
		Controls.add_look(Vector2(turn_px, 0.0))
		if i == 30 or i == 200:
			await _tap(&"sprint", 1)
		else:
			await wait_frames(1)
		if _player.get_movement_state() == Ids.MOVE_SPRINT and _frame() - winded_frame < 238:
			refused = false
	check(refused, "3: no sprint for 4 s after running dry")
	check(not _player.get_flag(Ids.PFLAG_WINDED), "3: winded over after 4 s")
	# The test resumes on physics_frame, before the nodes' _physics_process of that frame: the flag
	# (and the first pant) came from the previous frame.
	var pants: Array[Dictionary] = _noises_since(winded_frame - 1, "pant_winded")
	check_eq(pants.size(), 4, "3: exactly 4 panting noises")
	check(_all_loudness(pants, 0.20, 0.001), "3: panting noises are 0.20")
	Controls.set_move(Vector2.ZERO)
	await wait_s(0.5)


# ------------------------------------------------------------------ 4 tile and creaky zone
func _test_surfaces_and_creaks() -> void:
	await _place(Vector3(TILE_LANE_X, 0.02, 5.0), 0.0, 70)
	var frame: int = _frame()
	Controls.set_move(Vector2(0.0, 1.0))
	await wait_s(2.0)
	Controls.set_move(Vector2.ZERO)
	var steps: Array[Dictionary] = _noises_since(frame, "footstep_")
	check(not steps.is_empty(), "4: tile steps")
	for item: Dictionary in steps:
		check_eq(item["tag"], &"footstep_tile", "4: tile strip gives the tile group")
	check(_all_loudness(steps, 0.18, 0.005), "4: tile footsteps are 0.18")
	var walking: Dictionary = await _creak_passes(20, false)
	check_eq(walking["creaks"], 20, "4: 20 walking passes give exactly 20 creaks")
	check(walking["loud_ok"], "4: walking creaks are 0.30")
	check(walking["same_frame"], "4: every creak lands in the same frame as a footstep")
	await _set_crouched(true)
	var crouched: Dictionary = await _creak_passes(3, true)
	check_eq(crouched["creaks"], 3, "4: crouched passes creak once each")
	check(crouched["loud_ok"], "4: crouched creaks are 0.08")
	await _set_crouched(false)
	# Standing still inside: silent. Leaving and coming back creaks again.
	await _place(Vector3(CREAK_LANE_X, 0.0, 0.0), 0.0, 4)
	frame = _frame()
	await wait_s(1.5)
	check_eq(_noises_since(frame, "creak_").size(), 0, "4: standing still on the board is silent")
	Controls.set_move(Vector2(0.0, 1.0))
	await wait_s(0.8)
	Controls.set_move(Vector2.ZERO)
	await wait_s(0.6)
	check_eq(_noises_since(frame, "creak_").size(), 0, "4: stepping off the board does not creak")
	Controls.set_move(Vector2(0.0, -1.0))
	await wait_s(0.8)
	Controls.set_move(Vector2.ZERO)
	await wait_s(0.3)
	check_eq(_noises_since(frame, "creak_").size(), 1, "4: re-entering the board creaks again")


## sound.md 3.1: the trailing foot lands (stop step) only with half a stride or more; turn scuffs.
func _test_stop_step_and_turn() -> void:
	for extra_s: float in [0.3, 0.1]:
		await _place(Vector3(0.0, 0.0, 5.0), 0.0, 70)
		var frame: int = _frame()
		Controls.set_move(Vector2(0.0, 1.0))
		while _noises_since(frame, "footstep_").is_empty():
			await wait_frames(1)
		await wait_s(extra_s)
		Controls.set_move(Vector2.ZERO)
		await wait_s(0.6)
		var want: int = 2 if extra_s > 0.2 else 1
		check_eq(
			_noises_since(frame, "footstep_").size(), want, "4: stop step after %.1f s" % extra_s
		)
	var frame: int = _frame()
	Controls.add_look(Vector2(400.0, 0.0))  # 72 degrees in one frame, standing
	await wait_frames(2)
	var scuffs: Array[Dictionary] = _noises_since(frame, "foot_scuff")
	check(scuffs.size() == 1 and _all_loudness(scuffs, 0.02, 0.001), "4: standing turn scuff 0.02")
	await _set_crouched(true)
	await wait_s(1.3)
	frame = _frame()
	Controls.add_look(Vector2(400.0, 0.0))
	await wait_frames(2)
	check_eq(_noises_since(frame, "").size(), 0, "4: a crouched turn makes no noise event")
	check_eq(_sounds_since(frame, &"cloth_rustle"), 1, "4: a crouched turn rustles (LAYER)")
	await _set_crouched(false)


func _creak_passes(count: int, crouched: bool) -> Dictionary:
	var expected: float = 0.08 if crouched else 0.30
	var frame: int = _frame()
	for i: int in count:
		var start_z: float = 1.2 + randf() * 1.2
		await _place(Vector3(CREAK_LANE_X, 0.0, start_z), 0.0, 2 + randi() % 20)
		Controls.set_move(Vector2(0.0, 1.0))
		var guard: int = 0
		while _player.global_position.z > -1.0 and guard < 400:
			await wait_frames(1)
			guard += 1
		Controls.set_move(Vector2.ZERO)
		await wait_s(0.6)
	var creaks: Array[Dictionary] = _noises_since(frame, "creak_board")
	var steps: Array[Dictionary] = _noises_since(frame, "footstep_")
	var same_frame: bool = not creaks.is_empty()
	for creak: Dictionary in creaks:
		var found: bool = false
		for step: Dictionary in steps:
			if step["frame"] == creak["frame"]:
				found = true
		same_frame = same_frame and found
	return {
		"creaks": creaks.size(),
		"loud_ok": _all_loudness(creaks, expected, 0.001),
		"same_frame": same_frame,
	}


# ------------------------------------------------------------------ 5 look
func _test_look() -> void:
	await _place(Vector3(0.0, 0.0, 3.0), 0.0, 4)
	var yaw_before: float = _player.get_yaw_deg()
	Controls.add_look(Vector2(100.0, 0.0))
	await wait_frames(2)
	check_near(
		absf(wrapf(_player.get_yaw_deg() - yaw_before, -180.0, 180.0)),
		18.0,
		0.01,
		"5: 100 px of drag turns 18 degrees"
	)
	Controls.add_look(Vector2(0.0, -10000.0))
	await wait_frames(2)
	check_near(_player.head.pitch_deg, 75.0, 0.001, "5: pitch clamps at +75")
	Controls.add_look(Vector2(0.0, 10000.0))
	await wait_frames(2)
	check_near(_player.head.pitch_deg, -75.0, 0.001, "5: pitch clamps at -75")
	_player.head.set_pitch(0.0)


# ------------------------------------------------------------------ 6 flashlight
func _test_flashlight() -> void:
	var light: PlayerFlashlight = _player.flashlight
	await _place(Vector3(0.0, 0.0, 3.0), 0.0, 4)
	check(_player.get_flag(Ids.PFLAG_FLASHLIGHT_ON), "6: torch starts on (brief 2.3)")
	var frame: int = _frame()
	await _tap(&"flashlight")
	await wait_frames(1)
	var clicks: Array[Dictionary] = _noises_since(frame, "flashlight_click")
	check_eq(clicks.size(), 1, "6: a tap emits one click noise")
	check(_all_loudness(clicks, 0.04, 0.001), "6: the click is 0.04")
	check(not _player.get_flag(Ids.PFLAG_FLASHLIGHT_ON), "6: a tap switches it off")
	await _tap(&"flashlight")
	await wait_frames(1)
	check(_player.get_flag(Ids.PFLAG_FLASHLIGHT_ON), "6: a tap switches it on")
	var dust: Node3D = _player.get_node(^"Head/Camera/Viewmodel/TorchHand/BeamDust") as Node3D
	check(dust.visible, "6: beam dust shown while the torch shines")
	check_near(light.spot_range, 16.0, 0.001, "6: spot_range 16")
	check_near(light.spot_angle, 24.0, 0.001, "6: spot_angle 24")
	check(light.light_color.is_equal_approx(_look.flashlight_color), "6: colour from LookSettings")
	check_near(light.light_energy, _look.flashlight_energy, 0.001, "6: energy from LookSettings")
	var shadowed: Array[Node] = []
	for node: Node in find_children("*", "Light3D", true, false):
		if (node as Light3D).shadow_enabled:
			shadowed.append(node)
	check(shadowed.size() == 1 and shadowed[0] == light, "6: the torch is the only shadow caster")
	await _tap(&"flashlight")
	await wait_frames(1)
	check(not _player.get_flag(Ids.PFLAG_FLASHLIGHT_ON), "6: a second tap switches it off")
	check(not dust.visible, "6: no lingering beam dust with the torch off")
	await _tap(&"flashlight")
	light.set_charge_s(5.0)
	frame = _frame()
	await wait_s(4.9)
	check(_player.get_flag(Ids.PFLAG_FLASHLIGHT_ON), "6: still on at 4.9 s of 5 s charge")
	await wait_s(0.2)
	check(not _player.get_flag(Ids.PFLAG_FLASHLIGHT_ON), "6: dies after 5 s")
	var dies: Array[Dictionary] = _noises_since(frame, "flashlight_die")
	check(dies.size() == 1 and _all_loudness(dies, 0.04, 0.001), "6: dying is one EVENT of 0.04")
	Inventory.add_item(Ids.ITEM_BATTERY, 2)
	var spares: int = Inventory.count(Ids.ITEM_BATTERY)
	frame = _frame()
	Controls.press(&"flashlight")
	await wait_s(0.5)
	await wait_frames(1)
	Controls.release(&"flashlight")
	var caps: Array[Dictionary] = _noises_since(frame, "flashlight_cap")
	check(caps.size() == 1 and _all_loudness(caps, 0.10, 0.001), "6: the swap is one EVENT of 0.10")
	await wait_s(1.9)
	check(light.swapping, "6: still swapping before 2.0 s")
	await wait_s(0.15)
	check(not light.swapping, "6: swap done 2.0 s after the hold")
	check_near(_player.get_battery_ratio(), 1.0, 0.001, "6: charge ratio 1.0 after the swap")
	check_eq(Inventory.count(Ids.ITEM_BATTERY), spares - 1, "6: one battery fewer")


# ------------------------------------------------------------------ 7 dark zone
func _test_dark_zone() -> void:
	var light: PlayerFlashlight = _player.flashlight
	if not light.wanted_on:
		await _tap(&"flashlight")
	await wait_frames(2)
	check(_player.get_flag(Ids.PFLAG_FLASHLIGHT_ON), "7: torch on before the dark zone")
	var frame: int = _frame()
	_player.set_in_dark_zone(true)
	await wait_s(0.3)
	await _tap(&"flashlight")
	await wait_s(0.4)
	check(not _player.get_flag(Ids.PFLAG_FLASHLIGHT_ON), "7: dark zone turns it off within 0.7 s")
	check(not light.is_lit(), "7: dark after the gutter")
	var clicks: Array[Dictionary] = _noises_since(frame, "flashlight_click")
	check(_all_loudness(clicks, 0.04, 0.001), "7: the button inside clicks (0.04)")
	check_eq(_noises_since(frame, "flashlight_die").size(), 1, "7: the gutter ends with the die")
	_player.set_in_dark_zone(false)
	await wait_frames(2)
	check(
		_player.get_flag(Ids.PFLAG_FLASHLIGHT_ON), "7: relights on leaving (button pressed inside)"
	)
	await _tap(&"flashlight")
	await wait_frames(1)
	_player.set_in_dark_zone(true)
	await wait_s(0.2)
	await _tap(&"flashlight")
	await wait_s(0.5)
	_player.set_in_dark_zone(false)
	await wait_s(0.2)
	check(not _player.get_flag(Ids.PFLAG_FLASHLIGHT_ON), "7: entered off, stays off on leaving")
	_player.set_in_dark_zone(true)
	await wait_s(0.7)
	_player.set_in_dark_zone(false)
	await wait_s(0.2)
	check(not _player.get_flag(Ids.PFLAG_FLASHLIGHT_ON), "7: entered off, no press, stays off")
	await _tap(&"flashlight")
	await wait_frames(2)
	_player.set_in_dark_zone(true)
	await wait_s(0.8)
	check(not light.is_lit(), "7: entered on: dark after the gutter")
	_player.set_in_dark_zone(false)
	await wait_frames(2)
	check(_player.get_flag(Ids.PFLAG_FLASHLIGHT_ON), "7: entered on, no press, relights on leaving")
	# A hold with a spare inside the dark zone swaps (tech.md 5.3); the light stays dark inside.
	_player.set_in_dark_zone(true)
	await wait_s(0.8)
	Inventory.add_item(Ids.ITEM_BATTERY, 1)
	var spares: int = Inventory.count(Ids.ITEM_BATTERY)
	light.set_charge_s(10.0)
	frame = _frame()
	Controls.press(&"flashlight")
	await wait_s(0.55)
	Controls.release(&"flashlight")
	await wait_s(2.0)
	check_eq(_noises_since(frame, "flashlight_cap").size(), 1, "7: a hold inside swaps (cap EVENT)")
	check_eq(_sounds_since(frame, &"ui_tap"), 0, "7: no refusal tap with a spare inside")
	check_eq(Inventory.count(Ids.ITEM_BATTERY), spares - 1, "7: the swap inside takes a battery")
	check(not light.swapping and not light.is_lit(), "7: swap done, still dark inside")
	_player.set_in_dark_zone(false)
	await wait_frames(2)
	check(_player.get_flag(Ids.PFLAG_FLASHLIGHT_ON), "7: relights on leaving after the swap")


# ------------------------------------------------------------------ 8 stalker near
func _test_stalker_near() -> void:
	var light: PlayerFlashlight = _player.flashlight
	await _place(Vector3(0.0, 0.0, 3.0), 0.0, 4)
	if not light.wanted_on:
		await _tap(&"flashlight")
	await wait_frames(2)
	_stalker.global_position = _player.global_position + Vector3(5.0, 0.0, 0.0)
	var frame: int = _frame()
	var low: float = 10.0
	var high: float = -1.0
	var values: Dictionary = {}
	for i: int in 180:
		await wait_frames(1)
		var factor: float = light.light_energy / _look.flashlight_energy
		low = minf(low, factor)
		high = maxf(high, factor)
		values[snappedf(factor, 0.001)] = true
	check(low >= 0.45 - 0.001 and high <= 0.95 + 0.001, "8: energy between 45 % and 95 %")
	check(values.size() >= 5, "8: the energy moves")
	check(_sounds_since(frame, &"flashlight_buzz") >= 3, "8: at least 3 buzzes in 3 s at 5 m")
	check_eq(_noises_since(frame, "flashlight_buzz").size(), 0, "8: the buzz is not a noise")
	_stalker.global_position = _player.global_position + Vector3(5.0, -2.6, 0.0)
	await wait_frames(2)
	frame = _frame()
	await wait_s(3.0)
	check_eq(_sounds_since(frame, &"flashlight_buzz"), 0, "8: no buzz from the other floor")
	check_near(light.light_energy, _look.flashlight_energy, 0.001, "8: steady from the other floor")
	_stalker.global_position = _player.global_position + Vector3(9.0, 0.0, 0.0)
	await wait_frames(2)
	frame = _frame()
	await wait_s(3.0)
	check_eq(_sounds_since(frame, &"flashlight_buzz"), 0, "8: no buzz at 9 m")
	_stalker.global_position = Vector3(0.0, -50.0, 0.0)
	await _tap(&"flashlight")


# ------------------------------------------------------------------ 9 interaction
func _make_target(id: StringName, kind: Interactable.Kind, pos: Vector3) -> TestTarget:
	var target: TestTarget = TestTarget.new()
	target.name = String(id)
	target.instance_id = id
	target.kind_value = kind
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = Ids.LAYER_INTERACTABLES
	body.collision_mask = 0
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(0.3, 0.3, 0.3)
	shape.shape = box
	body.add_child(shape)
	target.add_child(body)
	add_child(target)
	target.global_position = pos
	return target


func _aim_at(target: Interactable, yaw_deg: float) -> void:
	await _place(Vector3(-2.0, 0.0, -5.0), yaw_deg, 8)
	check(_player.get_interaction_target() == target, "9: target %s acquired" % target.name)


func _test_interaction() -> void:
	var origin: Vector3 = Vector3(-2.0, 1.6, -5.0)
	var tap: TestTarget = _make_target(&"t_tap", Interactable.Kind.TAP, origin + _dir(-90.0) * 1.5)
	var quick: TestTarget = _make_target(
		&"t_quick", Interactable.Kind.QUICK_SLOW, origin + _dir(-55.0) * 1.5
	)
	var hold: TestTarget = _make_target(
		&"t_hold", Interactable.Kind.HOLD, origin + _dir(-125.0) * 1.5
	)
	var walled: TestTarget = _make_target(
		&"t_walled", Interactable.Kind.TAP, origin + _dir(90.0) * 1.2
	)
	var far: TestTarget = _make_target(&"t_far", Interactable.Kind.TAP, origin + _dir(0.0) * 2.5)
	await wait_frames(2)
	# TAP: nothing on the press; acts on release, never on a cancel.
	await _aim_at(tap, -90.0)
	Controls.press(&"interact")
	await wait_frames(3)
	check_eq(tap.modes.size(), 0, "9: nothing happens on the press")
	Controls.release(&"interact")
	await wait_frames(1)
	check(tap.modes == [Ids.MODE_QUICK], "9: TAP fires quick on release")
	Controls.press(&"interact")
	await wait_s(0.1)
	Controls.cancel(&"interact")
	await wait_frames(2)
	check_eq(tap.modes.size(), 1, "9: TAP does nothing on action_cancelled")
	# QUICK_SLOW: quick on a release at 0.1 s, slow at 0.3 s of hold.
	await _aim_at(quick, -55.0)
	Controls.press(&"interact")
	await wait_s(0.1)
	Controls.release(&"interact")
	await wait_frames(1)
	check(quick.modes == [Ids.MODE_QUICK], "9: QUICK_SLOW release at 0.1 s is quick")
	Controls.press(&"interact")
	await wait_s(0.25)
	check_eq(quick.modes.size(), 1, "9: QUICK_SLOW not yet slow at 0.25 s")
	await wait_s(0.07)
	check(quick.modes == [Ids.MODE_QUICK, Ids.MODE_SLOW], "9: QUICK_SLOW slow at 0.3 s of hold")
	Controls.release(&"interact")
	await wait_frames(1)
	check_eq(quick.modes.size(), 2, "9: release after slow adds nothing")
	await _test_hold(hold)
	# Behind the wall, and 2.5 m away: never acquired.
	await _place(Vector3(-2.0, 0.0, -5.0), 90.0, 10)
	check(_player.get_interaction_target() != walled, "9: a target behind the wall is not acquired")
	await _place(Vector3(-2.0, 0.0, -5.0), 0.0, 10)
	check(_player.get_interaction_target() != far, "9: a target 2.5 m away is not acquired")
	for target: TestTarget in [tap, quick, hold, walled, far]:
		target.queue_free()
	await wait_frames(2)


func _test_hold(hold: TestTarget) -> void:
	await _aim_at(hold, -125.0)
	var press_frame: int = _frame()
	Controls.press(&"interact")
	await wait_s(0.25)
	check_eq(hold.begins, 0, "9: HOLD not begun at 0.25 s")
	check(not _player.get_flag(Ids.PFLAG_BUSY), "9: not busy before 0.3 s")
	await wait_s(0.07)
	check_eq(hold.begins, 1, "9: HOLD begins at 0.3 s")
	check(_player.get_flag(Ids.PFLAG_BUSY), "9: HOLD sets busy")
	var before: Vector3 = _player.global_position
	Controls.set_move(Vector2(0.0, 1.0))
	await wait_s(0.3)
	check(_player.global_position.distance_to(before) < 0.001, "9: busy blocks movement")
	Controls.set_move(Vector2.ZERO)
	await wait_s(0.25)
	check_eq(hold.finishes, 1, "9: HOLD of 0.8 s finished")
	check_near(
		(hold.finish_frame - press_frame) * FRAME, 0.8, 0.04, "9: finishes 0.8 s after the press"
	)
	Controls.release(&"interact")
	await wait_frames(2)
	check(not _player.get_flag(Ids.PFLAG_BUSY), "9: busy cleared")
	await _aim_at(hold, -125.0)
	Controls.press(&"interact")
	await wait_s(0.5)
	Controls.release(&"interact")
	await wait_frames(2)
	check_eq(hold.ends, 1, "9: releasing at 0.5 s ends the hold")
	check_eq(hold.finishes, 1, "9: a hold released at 0.5 s does not finish")
	check_near(hold.get_hold_progress(), 0.0, 0.001, "9: a cancelled hold is reset")
	check(not _player.get_flag(Ids.PFLAG_BUSY), "9: not busy after the early release")
	Controls.press(&"interact")
	await wait_s(0.2)
	Controls.cancel(&"interact")
	await wait_s(0.3)
	check_eq(hold.begins, 2, "9: a cancel at 0.2 s does not begin a hold")
	check_eq(hold.modes.size(), 0, "9: a HOLD target is never tapped")


func _dir(yaw_deg: float) -> Vector3:
	var yaw: float = deg_to_rad(yaw_deg)
	return Vector3(-sin(yaw), 0.0, -cos(yaw))


# ------------------------------------------------------------------ 10 hiding
func _enter(spot: HidingSpotBase) -> void:
	var stand: Vector3 = spot.get_exit_position()
	await _place(stand, 180.0, 4)
	_player.enter_hiding(spot)
	var data: Dictionary = Balance.HIDE_KIND_DATA[StringName(spot.kind)]
	await wait_s(float(data["enter_s"]) + 0.05)


func _test_hiding() -> void:
	for kind: StringName in [&"closet", &"locker", &"under_bed"]:
		var spot: HidingSpotBase = _spots[kind]
		var data: Dictionary = Balance.HIDE_KIND_DATA[kind]
		var entered: Array[HidingSpotBase] = []
		var on_entered: Callable = func(s: HidingSpotBase) -> void: entered.append(s)
		_player.hiding_entered.connect(on_entered)
		await _place(spot.get_exit_position(), 180.0, 4)
		_player.enter_hiding(spot)
		await wait_frames(1)
		check_eq(
			_player.get_movement_state(), Ids.MOVE_HIDING, "10: %s state hiding at once" % kind
		)
		check(
			_player.collision_layer == 0 and _player.collision_mask == 0, "10: %s body off" % kind
		)
		await wait_s(float(data["enter_s"]) - 0.1)
		check(entered.is_empty(), "10: %s entry not finished early" % kind)
		await wait_s(0.15)
		check(entered.size() == 1 and spot.get_occupant() == _player, "10: %s entered" % kind)
		_player.hiding_entered.disconnect(on_entered)
		var expected_glow: float = _look.glow_energy * Settings.brightness * 0.5
		check_near(_player.glow.light_energy, expected_glow, 0.0001, "10: %s glow halved" % kind)
		var center: float = _player.get_view_center_yaw_deg()
		Controls.add_look(Vector2(-100000.0, 0.0))
		await wait_frames(2)
		var offset: float = wrapf(_player.get_yaw_deg() - center, -180.0, 180.0)
		check_near(offset, float(data["yaw_deg"]), 0.01, "10: %s look clamped to its yaw" % kind)
		await _tap(&"exit_hide")
		await wait_s(float(data["exit_s"]) + 0.05)
		check(not _player.is_hiding(), "10: %s exit finished" % kind)
		var standing: StringName = Ids.MOVE_CROUCH_IDLE if kind == &"under_bed" else Ids.MOVE_IDLE
		check_eq(_player.get_movement_state(), standing, "10: %s state after exit" % kind)
		check(
			_player.collision_layer == 4 and _player.collision_mask == 11,
			"10: %s collision restored" % kind
		)
		check_near(
			_player.glow.light_energy,
			_look.glow_energy * Settings.brightness,
			0.0001,
			"10: glow back"
		)
		await _set_crouched(false)


# ------------------------------------------------------------------ 11 breath
func _test_breath() -> void:
	var spot: HidingSpotBase = _spots[&"locker"]
	_gasps = 0
	_player.gasped.connect(_on_gasped)
	await _enter(spot)
	var frame: int = _frame()
	Controls.press(&"hold_breath")
	await wait_s(6.9)
	check_eq(_gasps, 0, "11: no gasp before 7.0 s")
	check(_player.get_flag(Ids.PFLAG_HOLDING_BREATH), "11: holding breath")
	await wait_s(0.15)
	check_eq(_gasps, 1, "11: gasp at 7.0 s")
	var gasp_noises: Array[Dictionary] = _noises_since(frame, "breath_gasp")
	check(
		gasp_noises.size() == 1 and _all_loudness(gasp_noises, 0.35, 0.001), "11: gasp noise 0.35"
	)
	check(
		gasp_noises.size() == 1 and gasp_noises[0]["source"] == spot, "11: gasp source is the spot"
	)
	Controls.release(&"hold_breath")
	var gasp_frame: int = int(gasp_noises[0]["frame"]) if gasp_noises.size() == 1 else _frame()
	await wait_s(0.5)
	await _tap(&"hold_breath")
	check(
		not _player.get_flag(Ids.PFLAG_HOLDING_BREATH), "11: breath cannot be held in the lockout"
	)
	# Refill: 0.5 s delay, then empty to full in 4.0 s -> full at gasp + 4.5 s.
	await wait_frames(gasp_frame + roundi(4.4 * 60.0) - _frame())
	check(_player.get_breath_ratio() < 1.0, "11: not full before gasp + 4.5 s")
	await wait_s(0.15)
	check_near(_player.get_breath_ratio(), 1.0, 0.001, "11: full 4.5 s after the gasp")
	Controls.press(&"hold_breath")
	await wait_frames(1)
	check(_player.get_flag(Ids.PFLAG_HOLDING_BREATH), "11: holdable again after the 2.0 s lockout")
	Controls.release(&"hold_breath")
	await wait_s(0.6)
	frame = _frame()
	await wait_s(8.0)
	check(_sounds_since(frame, &"breath_fear") >= 3, "11: at least 3 breaths in 8 s of hiding")
	frame = _frame()
	Controls.press(&"hold_breath")
	await wait_s(3.0)
	check_eq(_sounds_since(frame, &"breath_fear"), 0, "11: no breath while holding")
	Controls.release(&"hold_breath")
	await wait_frames(2)
	check(gasp_frame > 0, "11: gasp frame recorded")
	_player.gasped.disconnect(_on_gasped)
	await _tap(&"exit_hide")
	await wait_s(0.7)
	check(not _player.is_hiding(), "11: left the locker")


func _on_gasped(_spot: HidingSpotBase) -> void:
	_gasps += 1


# ------------------------------------------------------------------ 12 glow and layers
func _test_glow_and_layers() -> void:
	var glow: OmniLight3D = _player.get_node(^"Head/Camera/Glow") as OmniLight3D
	check_near(
		glow.light_energy, _look.glow_energy * Settings.brightness, 0.0001, "12: glow energy"
	)
	Settings.set_value(&"brightness", 2.0)
	check_near(glow.light_energy, _look.glow_energy * 2.0, 0.0001, "12: brightness 2.0 doubles it")
	Settings.set_value(&"brightness", 1.0)
	check_near(glow.light_energy, _look.glow_energy, 0.0001, "12: brightness 1.0 restores it")
	var viewmodel: Node = _player.get_node(^"Head/Camera/Viewmodel")
	var meshes: Array[Node] = viewmodel.find_children("*", "MeshInstance3D", true, false)
	check(meshes.size() >= 7, "12: the torch hand has its meshes")
	for node: Node in meshes:
		var mesh: MeshInstance3D = node as MeshInstance3D
		if not mesh.top_level:  # the pistol's soot dots (seam 1) are world decals, not viewmodel
			check_eq(mesh.layers, Ids.render_bit(14), "12: %s on layer 14 only" % mesh.name)
		check_eq(mesh.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "12: no shadow")
	var fill: OmniLight3D = (
		_player.get_node(^"Head/Camera/Viewmodel/TorchHand/HandFill") as OmniLight3D
	)
	check_eq(fill.light_cull_mask, Ids.render_bit(14), "12: HandFill lights layer 14 only")
	var camera: Camera3D = _player.get_camera()
	check_eq(camera.cull_mask & Ids.render_bit(15), 0, "12: the camera does not draw layer 15")
	check(camera.cull_mask & Ids.render_bit(1) != 0, "12: the camera draws layer 1")
	check(viewmodel.get_node_or_null(^"WeaponMount") != null, "12: empty WeaponMount exists")
	# Rest pose (level_art B5.2, B2.5): lens at (-0.10, -0.11, -0.22), toed in so the beam crosses the
	# screen centre line at 4 m.
	var hand: Transform3D = (viewmodel.get_node(^"TorchHand") as Node3D).transform
	check(
		hand.origin.distance_to(Vector3(-0.10, -0.11, -0.22)) < 0.01, "12: lens at its rest point"
	)
	var aim: Vector3 = -hand.basis.z
	var x_at_4m: float = hand.origin.x + aim.x * (-4.0 - hand.origin.z) / aim.z
	check(absf(x_at_4m) < 0.03, "12: torch toed in to the centre at 4 m (x %.3f)" % x_at_4m)


# ------------------------------------------------------------------ 13 shake and bob
func _test_shake_and_bob() -> void:
	await _place(Vector3(0.0, 0.0, 5.0), 0.0, 70)
	_player.add_shake(0.4, 0.15)
	await wait_frames(1)
	var roll: float = absf(rad_to_deg(_player.head.rotation.z))
	check(roll > 0.3 and roll <= 0.4 + 0.0001, "13: add_shake rolls the head")
	await wait_s(0.15)
	check_near(_player.head.rotation.z, 0.0, 0.00001, "13: back at 0 after 0.15 s")
	for cue: StringName in [Ids.CUE_S2_BLOW_1, Ids.CUE_S2_BLOW_2, Ids.CUE_S2_BURST]:
		Game.cue(cue)
		await wait_frames(1)
		check(absf(_player.head.rotation.z) > 0.0, "13: cue %s shakes the view" % cue)
		await wait_s(0.2)
		check_near(_player.head.rotation.z, 0.0, 0.00001, "13: cue %s shake over" % cue)
	var camera: Camera3D = _player.get_camera()
	var lowest: float = 0.0
	Controls.set_move(Vector2(0.0, 1.0))
	for i: int in 90:
		await wait_frames(1)
		var dip: float = camera.global_position.y - (_player.global_position.y + _player.eye_height)
		lowest = minf(lowest, dip)
	Controls.set_move(Vector2.ZERO)
	check_near(lowest, -0.02, 0.002, "13: the camera dips 0.02 m on a walking step")
	await wait_s(0.5)


# ------------------------------------------------------------------ 10 (end) tear open
func _test_tear_open() -> void:
	var spot: HidingSpotBase = _spots[&"closet"]
	await _enter(spot)
	check(_player.is_hiding(), "10: in the closet for the tear test")
	spot.tear_open()
	await wait_frames(1)
	await _tap(&"exit_hide")
	await wait_s(1.0)
	check(_player.is_hiding(), "10: no exit after tear_started")
	check_eq(spot.get_occupant(), _player, "10: still the occupant after tear_started")
	Controls.press(&"peek")
	await wait_s(0.4)
	check(not _player.get_flag(Ids.PFLAG_PEEKING), "10: no peek after tear_started")
	check_near(spot.get_peek_amount(), 0.0, 0.001, "10: peek amount stays 0")
	Controls.release(&"peek")
	await wait_frames(2)


# ------------------------------------------------------------------ 14 end states
func _fresh_player() -> Player:
	_cancel_all()
	Controls.set_move(Vector2.ZERO)
	_player.queue_free()
	await wait_frames(2)
	var scene: PackedScene = load(PLAYER_SCENE) as PackedScene
	var fresh: Player = scene.instantiate() as Player
	add_child(fresh)
	_player = fresh
	begin_test_run()
	await _place(Vector3(0.0, 0.0, 4.0), 0.0, 70)
	return fresh


func _test_death() -> void:
	await _fresh_player()
	await _tap(&"flashlight")
	Controls.set_move(Vector2(0.0, 1.0))
	await wait_s(0.5)
	check(_player_sounds_since(0) > 0, "14: the fresh player makes sounds")
	_stalker.global_position = _player.global_position + Vector3(2.0, 0.0, 2.0)
	Game.kill_player(Ids.DEATH_HEARD)
	await wait_frames(1)
	check_eq(_player.get_movement_state(), Ids.MOVE_DEAD, "14: movement state dead")
	await wait_s(0.3)
	var camera: Camera3D = _player.get_camera()
	var to_head: Vector3 = (_stalker.get_head_position() - camera.global_position).normalized()
	var angle: float = rad_to_deg((-camera.global_basis.z).angle_to(to_head))
	check(angle < 2.0, "14: the camera faces the stalker's head within 0.3 s (%.2f deg)" % angle)
	var before: Vector3 = _player.global_position
	Controls.press(&"crouch")
	Controls.set_move(Vector2(0.0, 1.0))
	await wait_s(0.4)
	check_eq(_player.get_movement_state(), Ids.MOVE_DEAD, "14: no response to Controls")
	check(_player.global_position.distance_to(before) < 0.01, "14: no movement when dead")
	await wait_s(Balance.DEATH_CUT_S - 0.7 + 0.02)
	var frame: int = _frame()
	for i: int in 120:
		Controls.set_move(Vector2(0.0, 1.0) if i % 20 < 10 else Vector2(1.0, 0.0))
		Controls.add_look(Vector2(30.0, 0.0))
		await wait_frames(1)
	Controls.set_move(Vector2.ZERO)
	check_eq(_player_sounds_since(frame), 0, "14: no player sound from DEATH_CUT_S on")
	_stalker.global_position = Vector3(0.0, -50.0, 0.0)


func _test_escape() -> void:
	await _fresh_player()
	await _tap(&"flashlight")
	var frame: int = _frame()
	Controls.set_move(Vector2(0.0, 1.0))
	await wait_s(0.6)
	check(_player_sounds_since(frame) > 0, "14: the second fresh player makes sounds")
	Game.escape()
	frame = _frame()
	for i: int in 120:
		Controls.set_move(Vector2(0.0, 1.0) if i % 20 < 10 else Vector2(-1.0, 0.0))
		await wait_frames(1)
	Controls.set_move(Vector2.ZERO)
	check_eq(_player_sounds_since(frame), 0, "14: no player sound after escape")
	check(_player.is_silenced(), "14: the player is silenced after escape")
