extends TestCase
## Package ui, acceptance of tech.md 10.8 (items 1-14). hud.tscn and screens.tscn are instanced on
## CanvasLayers 10 and 20, as Main does. Touch is simulated with Input.parse_input_event (accumulated
## input off, so every event is delivered at once); button positions are read from the button nodes,
## except in check 1. A PlayerBase, HidingSpotBase and an Interactable subclass stand in for the
## player, interactables and target. Items 9-14 are in test_ui_screens.gd (gdlint's 1000-line limit).
## Not headless (Xogot): TestCase's sandbox adds the touch HUD over an empty run.

const HUD_SCENE: String = "res://scenes/ui/hud.tscn"
const SCREENS_SCENE: String = "res://scenes/ui/screens.tscn"
const SCREENS_PART: GDScript = preload("res://scripts/test/test_ui_screens.gd")

## Brief 9.2: action -> [centre, diameter] on the 1920 x 1080 reference (typed in for check 1 only).
const LAYOUT: Dictionary = {
	&"interact": [Vector2(1650, 770), 172.0],
	&"fire": [Vector2(1400, 820), 172.0],
	&"reload": [Vector2(1610, 560), 124.0],
	&"crouch": [Vector2(1786, 938), 124.0],
	&"sprint": [Vector2(1560, 938), 124.0],
	&"flashlight": [Vector2(1786, 590), 124.0],
	&"pistol": [Vector2(1786, 420), 124.0],
	&"pause": [Vector2(1786, 110), 124.0],
	&"peek": [Vector2(300, 820), 200.0],
	&"hold_breath": [Vector2(1620, 820), 200.0],
	&"exit_hide": [Vector2(150, 600), 124.0],
}


class TestTarget:
	extends Interactable
	var prompt_id: StringName = &"open"

	func get_prompt(_actor: PlayerBase) -> String:
		return GameText.get_text(GameText.PROMPTS, prompt_id)


## Plays nothing; records every voice Sfx starts: [group, dB over the clip's own level, pitch,
## the clip's pitch_random] - so the UI sounds' level and pitch of sound.md 11 can be checked.
class RecordingBackend:
	extends SfxBackend
	var voices: Array[Array] = []

	func start_voice(
		clip: SfxClip,
		_position: Vector3,
		_target: Node3D,
		volume_db: float,
		pitch: float,
		_fade_in_s: float
	) -> int:
		voices.append([clip.group, volume_db - clip.volume_db, pitch, clip.pitch_random])
		return voices.size()


var hud: Hud = null
var screens: Screens = null
var tc: TouchControls = null
var player: PlayerBase = null
var events: Array[Array] = []  # [kind, action, held_s]
var sounds: Array[StringName] = []
var _had_accumulated: bool = true
var _saved_settings: Dictionary = {}
var _old_backend: SfxBackend = null
var _silent: RecordingBackend = null
var _spot_serial: int = 0


func run() -> bool:
	_setup()
	await _check_02_instantiate()
	await _check_01_layout()
	await _check_03_stick()
	await _check_04_look()
	await _check_05_interact()
	await _check_06_look_steal()
	await _check_07_visibility()
	await _check_08_noise_ring()
	await _check_status_panel()
	var part: RefCounted = SCREENS_PART.new()
	await part.call(&"run_checks", self)
	_teardown()
	return true


## The real audio runtime is swapped for a silent SfxBackend: its director plays its own heartbeats
## while the breath is held, which would make the vignette's "one heartbeat, one pulse" unmeasurable.
## Sfx.sound_played still fires for every play call.
func _setup() -> void:
	_had_accumulated = Input.use_accumulated_input
	Input.use_accumulated_input = false
	for key: StringName in Settings.KEYS:
		_saved_settings[key] = Settings.get_value(key)
	_old_backend = Sfx.get_backend()
	_silent = RecordingBackend.new()
	Sfx.set_backend(_silent)
	Controls.action_pressed.connect(_on_action_pressed)
	Controls.action_released.connect(_on_action_released)
	Controls.action_cancelled.connect(_on_action_cancelled)
	Sfx.sound_played.connect(_on_sound_played)


func _teardown() -> void:
	Controls.action_pressed.disconnect(_on_action_pressed)
	Controls.action_released.disconnect(_on_action_released)
	Controls.action_cancelled.disconnect(_on_action_cancelled)
	Sfx.sound_played.disconnect(_on_sound_played)
	Input.use_accumulated_input = _had_accumulated
	for key: StringName in _saved_settings:
		Settings.set_value(key, _saved_settings[key])
	Sfx.set_backend(_old_backend)
	if _silent.get_parent() != null:
		_silent.get_parent().remove_child(_silent)
	_silent.free()


func _on_action_pressed(action: StringName) -> void:
	events.append([&"pressed", action, 0.0])


func _on_action_released(action: StringName, held_s: float) -> void:
	events.append([&"released", action, held_s])


func _on_action_cancelled(action: StringName) -> void:
	events.append([&"cancelled", action, 0.0])


func _on_sound_played(group: StringName, _clip: SfxClip, _position: Vector3, _loud: float) -> void:
	sounds.append(group)


# ---- helpers (also used by test_ui_screens.gd)


func clear_voices() -> void:
	_silent.voices.clear()


## The last voice of `group` started since clear_voices() plays at `db` over its clip's level and at
## `pitch` (within the clip's own random pitch spread), as sound.md 11 says.
func check_voice(group: StringName, db: float, pitch: float, label: String) -> void:
	var found: Array = []
	for v: Array in _silent.voices:
		if v[0] == group:
			found = v
	check(not found.is_empty(), "%s: %s plays" % [label, group])
	if found.is_empty():
		return
	check_near(float(found[1]), db, 0.001, "%s: %s at %+.0f dB" % [label, group, db])
	var spread: float = float(found[3]) + 0.0001
	check(
		absf(float(found[2]) / pitch - 1.0) <= spread,
		"%s: %s at pitch %.2f (got %.3f)" % [label, group, pitch, float(found[2])]
	)


func touch(index: int, point: Vector2, pressed: bool) -> void:
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = pressed
	Input.parse_input_event(event)


## Drags finger `index` from `from` to `to` in `steps` equal events.
func drag(index: int, from: Vector2, to: Vector2, steps: int = 1) -> void:
	var last: Vector2 = from
	for i: int in steps:
		var point: Vector2 = from.lerp(to, float(i + 1) / steps)
		var event: InputEventScreenDrag = InputEventScreenDrag.new()
		event.index = index
		event.position = point
		event.relative = point - last
		Input.parse_input_event(event)
		last = point


func centre_of(action: StringName) -> Vector2:
	return tc.get_button(action).get_centre()


func count_events(kind: StringName, action: StringName) -> int:
	var n: int = 0
	for e: Array in events:
		if e[0] == kind and e[1] == action:
			n += 1
	return n


func last_held(action: StringName) -> float:
	for i: int in range(events.size() - 1, -1, -1):
		if events[i][0] == &"released" and events[i][1] == action:
			return float(events[i][2])
	return -1.0


func make_spot(kind: String) -> HidingSpotBase:
	var spot: HidingSpotBase = HidingSpotBase.new()
	spot.kind = kind
	spot.interactable_type = Ids.TYPE_HIDING_SPOT
	_spot_serial += 1
	spot.instance_id = StringName("test_spot_%s_%d" % [kind, _spot_serial])
	add_child(spot)
	return spot


## Shown state of every button, by action.
func shown_actions() -> Array[StringName]:
	var out: Array[StringName] = []
	for b: TouchButton in tc.get_buttons():
		if b.is_shown():
			out.append(b.action)
	return out


func _instance(path: String, layer_index: int) -> Node:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = layer_index
	add_child(layer)
	var node: Node = (load(path) as PackedScene).instantiate()
	layer.add_child(node)
	return node


# ---- 2. instantiation


func _check_02_instantiate() -> void:
	check(Game.player == null, "2: no player registered at start")
	hud = _instance(HUD_SCENE, 10) as Hud
	screens = _instance(SCREENS_SCENE, 20) as Screens
	check(hud != null, "2: hud.tscn instantiates (root is Hud)")
	check(screens != null, "2: screens.tscn instantiates (root is Screens)")
	tc = hud.touch_controls
	await wait_frames(3)
	check(hud.player == null, "2: HUD runs with no player")
	check(not hud.visible, "2: HUD hidden on the title")
	check(screens.title.visible, "2: title panel up in state title")
	begin_test_run()
	await wait_frames(2)
	check(hud.visible, "2: HUD shown in play")
	check(tc.visible, "2: touch controls shown in play")
	player = PlayerBase.new()
	player.name = "TestPlayer"
	add_child(player)
	await wait_frames(2)
	check(hud.player == player, "2: HUD follows the registered PlayerBase")
	# Again, with the player already registered.
	var hud2: Node = (load(HUD_SCENE) as PackedScene).instantiate()
	var screens2: Node = (load(SCREENS_SCENE) as PackedScene).instantiate()
	add_child(hud2)
	add_child(screens2)
	await wait_frames(3)
	check((hud2 as Hud).player == player, "2: second HUD binds the existing PlayerBase")
	check(screens2.get_child_count() == 7, "2: screens tree has 6 panels and the cover")
	hud2.queue_free()
	screens2.queue_free()
	await wait_frames(2)


# ---- 1. layout


func _check_01_layout() -> void:
	check_eq(tc.get_device_insets(), Vector3.ZERO, "1: headless device insets are 0")
	check_eq(tc.extra_left, 0.0, "1: extra_left 0 headless")
	check_eq(tc.extra_right, 0.0, "1: extra_right 0 headless")
	check_eq(tc.extra_top, 0.0, "1: extra_top 0 headless")
	check_eq(hud.get_viewport_rect().size, Vector2(1920, 1080), "1: canvas is the reference")
	for action: StringName in LAYOUT:
		var b: TouchButton = tc.get_button(action)
		check(b != null, "1: button for %s" % action)
		if b == null:
			continue
		var ref: Vector2 = LAYOUT[action][0]
		var d: float = LAYOUT[action][1]
		check(b.get_centre().distance_to(ref) < 0.01, "1: %s centre %s" % [action, b.get_centre()])
		check_eq(b.size_px, d, "1: %s diameter" % action)
		check_near(b.size.x, d, 0.01, "1: %s control size" % action)
		check(b.get_centre().y + d * 0.5 <= 1000.0, "1: %s stays above y 1000" % action)
	var sprint: Vector2 = centre_of(&"sprint")
	var sp: StatusPanel = hud.status_panel
	check(
		sprint.y + sp.stamina_radius_px + sp.stamina_line_px * 0.5 <= 1000.0,
		"1: stamina arc above y 1000"
	)
	check(
		centre_of(&"hold_breath").y + sp.breath_radius_px + sp.breath_line_px * 0.5 <= 1000.0,
		"1: breath ring above y 1000"
	)
	var battery: Control = sp.get_node(^"Battery")
	check_eq(battery.position, Vector2(96, 72), "1: battery at (96, 72)")
	# iPad canvas 1920 x 1440 through a real window resize (stretch aspect expand).
	get_window().size = Vector2i(1920, 1440)
	await wait_frames(3)
	var canvas: Vector2 = hud.get_viewport_rect().size
	check_eq(canvas, Vector2(1920, 1440), "1: window resize gives the iPad canvas")
	_check_anchoring(canvas, "1 (1920x1440)")
	check_eq(battery.position, Vector2(96, 72), "1: battery keeps its top-left distance (iPad)")
	var ammo: Control = sp.get_node(^"Ammo")
	check_near(canvas.x - (ammo.position.x + ammo.size.x), 630.0, 0.5, "1: ammo right edge (iPad)")
	get_window().size = Vector2i(1920, 1080)
	await wait_frames(3)
	check_eq(hud.get_viewport_rect().size, Vector2(1920, 1080), "1: back to the reference canvas")
	_check_anchoring(Vector2(1920, 1080), "1 (back)")
	# Safe-area extras (as a phone would report them): clamp(inset, 72, 170) - 72; max(top, 48) - 48.
	hud.apply_layout_for(Vector2(2340, 1080), Vector3(132.0, 300.0, 60.0))
	check_eq(tc.extra_left, 60.0, "1: extra_left from a 132 px inset")
	check_eq(tc.extra_right, 98.0, "1: extra_right clamps at 170 - 72")
	check_eq(tc.extra_top, 12.0, "1: extra_top from a 60 px inset")
	check(
		centre_of(&"peek").distance_to(Vector2(360, 820)) < 0.01, "1: PEEK shifts by the left extra"
	)
	check(
		centre_of(&"interact").distance_to(Vector2(2340 - 270 - 98, 770)) < 0.01,
		"1: INTERACT keeps its distance from the right safe edge"
	)
	check(centre_of(&"pause").distance_to(Vector2(2340 - 134 - 98, 122)) < 0.01, "1: PAUSE top")
	check_eq(battery.position, Vector2(156, 84), "1: battery follows left / top extras")
	check(tc.is_in_stick_zone(Vector2(820, 900)), "1: stick zone widens with the left extra")
	check(not tc.is_in_stick_zone(Vector2(830, 900)), "1: stick zone ends at 768 + extra")
	hud.apply_layout()
	await wait_frames(1)
	check_eq(tc.extra_left, 0.0, "1: extras back to 0 after re-layout")
	check(not tc.is_in_stick_zone(Vector2(770, 900)), "1: left zone is x 0-768")
	check(not tc.is_in_stick_zone(Vector2(300, 260)), "1: left zone is the bottom 810 px")


func _check_anchoring(canvas: Vector2, label: String) -> void:
	for action: StringName in LAYOUT:
		var b: TouchButton = tc.get_button(action)
		var ref: Vector2 = LAYOUT[action][0]
		var c: Vector2 = b.get_centre()
		if b.h_anchor == "right":
			check_near(
				canvas.x - c.x, 1920.0 - ref.x, 0.01, "%s: %s right distance" % [label, action]
			)
		else:
			check_near(c.x, ref.x, 0.01, "%s: %s left distance" % [label, action])
		if b.v_anchor == "bottom":
			check_near(
				canvas.y - c.y, 1080.0 - ref.y, 0.01, "%s: %s bottom distance" % [label, action]
			)
		else:
			check_near(c.y, ref.y, 0.01, "%s: %s top distance" % [label, action])
	check_eq(tc.get_button(&"pause").v_anchor, "top", "%s: PAUSE anchored to the top" % label)


# ---- 3. stick


func _check_03_stick() -> void:
	var start: Vector2 = Vector2(300, 700)
	check(tc.is_in_stick_zone(start), "3: (300, 700) is in the left zone")
	touch(0, start, true)
	await wait_frames(1)
	check(tc.get_stick().is_active(), "3: stick appears where the thumb lands")
	check_eq(tc.get_stick().get_base_position(), start, "3: floating base at the landing point")
	drag(0, start, start + Vector2(0, -100), 4)
	await wait_frames(1)
	check_eq(Controls.move, Vector2(0, 1), "3: 100 px up -> move (0, 1)")
	touch(0, start + Vector2(0, -100), false)
	await wait_frames(1)
	check_eq(Controls.move, Vector2.ZERO, "3: release -> ZERO")
	check(not tc.get_stick().is_active(), "3: stick released")
	touch(0, start, true)
	drag(0, start, start + Vector2(0, -10))
	await wait_frames(1)
	check_eq(Controls.move, Vector2.ZERO, "3: 10 px -> ZERO (dead zone)")
	drag(0, start + Vector2(0, -10), start + Vector2(100, -10))
	await wait_frames(1)
	check(Controls.move.distance_to(Vector2(1, 0.1).normalized()) < 0.01, "3: analog direction")
	touch(0, start + Vector2(100, -10), false)
	await wait_frames(1)
	check_eq(Controls.move, Vector2.ZERO, "3: second release -> ZERO")
	check_eq(tc.get_finger_count(), 0, "3: no finger left")


# ---- 4. look


func _check_04_look() -> void:
	var start: Vector2 = Vector2(1100, 200)
	for b: TouchButton in tc.get_buttons():
		check(not b.hits(start), "4: (1100, 200) is free of %s" % b.action)
	check(not tc.is_in_stick_zone(start), "4: (1100, 200) is not the stick zone")
	Controls.consume_look()
	touch(1, start, true)
	drag(1, start, start + Vector2(50, 0), 5)
	await wait_frames(1)
	check_near(Controls.consume_look().x, 50.0, 0.001, "4: 50 px right -> look x 50")
	touch(1, start + Vector2(50, 0), false)
	await wait_frames(1)
	check_eq(Controls.move, Vector2.ZERO, "4: look touch never moves")
	# A second finger in the left zone while the stick is held turns into a look, not a second stick.
	touch(0, Vector2(300, 700), true)
	touch(1, Vector2(500, 700), true)
	drag(1, Vector2(500, 700), Vector2(530, 700))
	await wait_frames(1)
	check_near(Controls.consume_look().x, 30.0, 0.001, "4: second left-zone finger looks")
	touch(1, Vector2(530, 700), false)
	touch(0, Vector2(300, 700), false)
	await wait_frames(1)


# ---- 5. interact, two fingers


func _check_05_interact() -> void:
	var target: TestTarget = TestTarget.new()
	target.interactable_type = Ids.TYPE_DOOR
	check(not tc.get_button(&"interact").is_shown(), "5: INTERACT hidden without a target")
	player.interaction_target_changed.emit(target)
	await wait_frames(2)
	check(tc.get_button(&"interact").is_shown(), "5: INTERACT shown with a target")
	check(hud.prompt.is_prompt_shown(), "5: prompt shown with a target")
	check_eq(hud.prompt.text, "Open / hold: quietly", "5: prompt text from GameText")
	check_eq(hud.reticle.mode, Reticle.Mode.RING, "5: centre dot becomes a ring")
	check(tc.get_button(&"interact").icon == tc.icon_door, "5: INTERACT icon follows a door target")
	# Icon by target (level_art B6.3): hand for pickups, switches, smash, pry, unlock; page for notes
	# and inspect; figure-behind-bars for hiding spots - the front door shows the hand while pried.
	var icon_cases: Array[Array] = [
		[Ids.TYPE_PICKUP, &"take", tc.icon_hand],
		[Ids.TYPE_LIGHT_SWITCH, &"switch", tc.icon_hand],
		[Ids.TYPE_BREAKABLE, &"smash", tc.icon_hand],
		[Ids.TYPE_FRONT_DOOR, &"pry", tc.icon_hand],
		[Ids.TYPE_FRONT_DOOR, &"unlock", tc.icon_hand],
		[Ids.TYPE_DOOR, &"unlock", tc.icon_hand],
		[Ids.TYPE_DRAWER, &"open", tc.icon_door],
		[Ids.TYPE_CABINET, &"close", tc.icon_door],
		[Ids.TYPE_NOTE, &"read", tc.icon_page],
		[Ids.TYPE_INSPECT, &"look", tc.icon_page],
		[Ids.TYPE_HIDING_SPOT, &"hide", tc.icon_hide],
	]
	for case: Array in icon_cases:
		target.interactable_type = case[0]
		target.prompt_id = case[1]
		await wait_frames(1)
		check(
			tc.get_button(&"interact").icon == case[2],
			"5: INTERACT icon for %s / %s" % [case[0], case[1]]
		)
	target.interactable_type = Ids.TYPE_DOOR
	target.prompt_id = &"open"
	events.clear()
	var at: Vector2 = centre_of(&"interact")
	touch(2, at, true)
	await wait_frames(1)
	check_eq(count_events(&"pressed", &"interact"), 1, "5: touch on INTERACT presses interact")
	check(tc.get_button(&"interact").down, "5: INTERACT drawn pressed")
	await wait_s(0.5)
	touch(2, at, false)
	await wait_frames(1)
	check_eq(count_events(&"released", &"interact"), 1, "5: release emits action_released")
	check_near(last_held(&"interact"), 0.5, 0.05, "5: released with the held time")
	check_eq(count_events(&"cancelled", &"interact"), 0, "5: a held tap is not cancelled")
	# Two fingers: stick + CROUCH together.
	events.clear()
	var stick_at: Vector2 = Vector2(300, 700)
	touch(0, stick_at, true)
	drag(0, stick_at, stick_at + Vector2(0, -100), 2)
	var crouch_at: Vector2 = centre_of(&"crouch")
	touch(1, crouch_at, true)
	await wait_frames(1)
	check_eq(Controls.move, Vector2(0, 1), "5: stick moves while CROUCH is down")
	check(Controls.is_held(&"crouch"), "5: CROUCH held while the stick moves")
	drag(0, stick_at + Vector2(0, -100), stick_at + Vector2(100, 0), 2)
	await wait_frames(1)
	check_eq(Controls.move, Vector2(1, 0), "5: stick still steers with two fingers down")
	touch(1, crouch_at, false)
	await wait_frames(1)
	check_eq(count_events(&"released", &"crouch"), 1, "5: CROUCH released")
	check_eq(Controls.move, Vector2(1, 0), "5: lifting CROUCH leaves the stick alone")
	touch(0, stick_at + Vector2(100, 0), false)
	await wait_frames(1)
	check_eq(Controls.move, Vector2.ZERO, "5: stick released")
	player.interaction_target_changed.emit(null)
	await wait_frames(1)
	check(not hud.prompt.is_prompt_shown(), "5: prompt gone without a target")
	target.free()


# ---- 6. look steal


func _check_06_look_steal() -> void:
	events.clear()
	Controls.consume_look()
	var at: Vector2 = centre_of(&"crouch")
	touch(3, at, true)
	drag(3, at, at + Vector2(-100, 0), 5)
	await wait_frames(1)
	var look: Vector2 = Controls.consume_look()
	check_near(look.x, -60.0, 0.001, "6: CROUCH drag 100 px -> look 60 px")
	check_near(look.y, 0.0, 0.001, "6: no vertical look")
	touch(3, at + Vector2(-100, 0), false)
	await wait_frames(1)
	check_eq(count_events(&"released", &"crouch"), 1, "6: CROUCH released normally")
	check_eq(count_events(&"cancelled", &"crouch"), 0, "6: CROUCH not cancelled")
	# INTERACT flick: lands, drags 100 px, lifts after 0.2 s -> cancelled.
	var target: TestTarget = TestTarget.new()
	player.interaction_target_changed.emit(target)
	await wait_frames(2)
	events.clear()
	var ip: Vector2 = centre_of(&"interact")
	touch(4, ip, true)
	drag(4, ip, ip + Vector2(-100, 0), 5)
	await wait_s(0.2 - 1.0 / 60.0)
	touch(4, ip + Vector2(-100, 0), false)
	await wait_frames(1)
	check_eq(count_events(&"pressed", &"interact"), 1, "6: flick pressed interact at once")
	check_eq(count_events(&"cancelled", &"interact"), 1, "6: flick within 0.3 s cancels")
	check_eq(count_events(&"released", &"interact"), 0, "6: flick emits no action_released")
	# The same touch held 0.4 s keeps its action.
	events.clear()
	Controls.consume_look()
	touch(4, ip, true)
	drag(4, ip, ip + Vector2(-100, 0), 5)
	await wait_s(0.4)
	touch(4, ip + Vector2(-100, 0), false)
	await wait_frames(1)
	check_eq(count_events(&"released", &"interact"), 1, "6: held 0.4 s -> action_released")
	check_eq(count_events(&"cancelled", &"interact"), 0, "6: held 0.4 s -> not cancelled")
	check_near(Controls.consume_look().x, -60.0, 0.001, "6: held touch still looked 60 px")
	# A plain tap that never moves never turns the view.
	touch(4, ip, true)
	touch(4, ip, false)
	await wait_frames(1)
	check_eq(Controls.consume_look(), Vector2.ZERO, "6: a tap never moves the view")
	player.interaction_target_changed.emit(null)
	await wait_frames(1)
	target.free()


# ---- 7. visibility


func _check_07_visibility() -> void:
	await wait_frames(1)
	var base: Array[StringName] = [&"pause", &"crouch", &"sprint", &"flashlight"]
	check_eq(shown_actions(), base, "7: play layout without pistol or target")
	events.clear()
	touch(5, centre_of(&"fire"), true)
	touch(5, centre_of(&"fire"), false)
	await wait_frames(1)
	check_eq(count_events(&"pressed", &"fire"), 0, "7: hidden FIRE takes no touch")
	Inventory.add_item(Ids.ITEM_PISTOL)
	await wait_frames(1)
	check(tc.get_button(&"pistol").is_shown(), "7: PISTOL after the pickup")
	check(not tc.get_button(&"fire").is_shown(), "7: FIRE hidden while holstered")
	player.set_flag(Ids.PFLAG_PISTOL_DRAWN, true)
	player.set_magazine(4)
	await wait_frames(1)
	check(tc.get_button(&"fire").is_shown(), "7: FIRE shown while drawn")
	check(not tc.get_button(&"reload").is_shown(), "7: RELOAD hidden with a full magazine")
	check_eq(hud.reticle.mode, Reticle.Mode.CROSS, "7: reticle is a cross while drawn")
	check(hud.status_panel.is_ammo_shown(), "7: ammo shown while drawn")
	player.set_magazine(2)
	await wait_frames(1)
	check(not tc.get_button(&"reload").is_shown(), "7: RELOAD hidden with reserve 0")
	Inventory.add_item(Ids.ITEM_AMMO, 2)
	await wait_frames(1)
	check(tc.get_button(&"reload").is_shown(), "7: RELOAD shown: drawn, not full, reserve > 0")
	player.set_flag(Ids.PFLAG_PISTOL_DRAWN, false)
	await wait_frames(1)
	check(not tc.get_button(&"reload").is_shown(), "7: RELOAD hidden when holstered")
	check(not tc.get_button(&"fire").is_shown(), "7: FIRE hidden when holstered")
	await wait_s(0.3)
	check(not tc.get_button(&"fire").visible, "7: hidden FIRE has faded out")
	# Hiding layout.
	var spot: HidingSpotBase = make_spot("closet")
	player.enter_hiding(spot)
	await wait_frames(1)
	var hiding: Array[StringName] = [&"pause", &"peek", &"hold_breath", &"exit_hide"]
	check_eq(shown_actions(), hiding, "7: hiding layout replaces the play layout")
	events.clear()
	Controls.consume_look()
	touch(5, centre_of(&"crouch"), true)
	drag(5, centre_of(&"crouch"), centre_of(&"crouch") + Vector2(-20, 0))
	touch(5, centre_of(&"crouch") + Vector2(-20, 0), false)
	touch(6, centre_of(&"exit_hide"), true)
	touch(6, centre_of(&"exit_hide"), false)
	touch(7, Vector2(400, 700), true)
	drag(7, Vector2(400, 700), Vector2(400, 600))
	await wait_frames(1)
	check_eq(count_events(&"pressed", &"crouch"), 0, "7: hidden CROUCH takes no touch while hiding")
	check_eq(count_events(&"pressed", &"exit_hide"), 1, "7: EXIT takes a touch while hiding")
	check_eq(Controls.move, Vector2.ZERO, "7: no stick while hiding (PEEK replaces it)")
	check_near(Controls.consume_look().y, -100.0, 0.001, "7: left side looks while hiding")
	touch(7, Vector2(400, 600), false)
	player.exit_hiding()
	await wait_frames(1)
	check_eq(shown_actions(), [&"pause", &"crouch", &"sprint", &"flashlight", &"pistol"], "7: back")
	spot.queue_free()
	await wait_frames(1)


# ---- 8. noise ring


func _check_08_noise_ring() -> void:
	Settings.set_value(&"noise_ring", true)
	await wait_s(0.5)
	check_eq(hud.reticle.get_pulse_count(), 0, "8: no pulse before a noise")
	NoiseBus.emit_noise(Vector3.ZERO, 0.3, null, &"test")
	check_eq(hud.reticle.get_pulse_count(), 1, "8: a NoiseBus event spawns a pulse")
	check_near(hud.reticle.get_pulse_max_px(0.3), 129.0, 0.001, "8: ring grows to 30 + 330 x 0.3")
	await wait_s(0.45)
	check_eq(hud.reticle.get_pulse_count(), 0, "8: the pulse is gone after 0.4 s")
	Settings.set_value(&"noise_ring", false)
	NoiseBus.emit_noise(Vector3.ZERO, 0.5, null, &"test")
	check_eq(hud.reticle.get_pulse_count(), 0, "8: no pulse with noise_ring off")
	Settings.set_value(&"noise_ring", true)


# ---- status panel (brief 9.1 rows checked alongside items 7 and 10)


func _check_status_panel() -> void:
	var sp: StatusPanel = hud.status_panel
	await wait_s(3.2)
	check(not sp.is_battery_shown(), "status: battery hidden with the light off and no change")
	player.set_flag(Ids.PFLAG_FLASHLIGHT_ON, true)
	await wait_frames(1)
	check(sp.is_battery_shown(), "status: battery shown while the flashlight is on")
	check(sp.get_node(^"Battery").visible, "status: battery icon drawn")
	player.set_flag(Ids.PFLAG_FLASHLIGHT_ON, false)
	await wait_frames(1)
	check(not sp.is_battery_shown(), "status: battery hidden when the light goes off")
	Inventory.add_item(Ids.ITEM_BATTERY)
	await wait_frames(1)
	check(sp.is_battery_shown(), "status: battery shown after a change of spares")
	check_eq((sp.get_node(^"BatterySpares") as Label).text, "x 1", "status: spare count")
	await wait_s(3.1)
	check(not sp.is_battery_shown(), "status: battery hidden 3 s after the change")
	var key: Control = sp.get_node(^"KeyItems/KeyStudy")
	check(not key.visible, "status: key icon hidden before the pickup")
	Inventory.add_item(Ids.ITEM_KEY_STUDY)
	await wait_frames(1)
	check(key.visible, "status: key_study icon once owned")
	check(key.scale.x > 1.1, "status: key icon pops in")
	await wait_s(0.3)
	check_near(key.scale.x, 1.0, 0.0001, "status: key icon settles")
	Inventory.add_item(Ids.ITEM_CROWBAR)
	await wait_frames(1)
	var crowbar: Control = sp.get_node(^"KeyItems/Crowbar")
	check_eq(crowbar.position, Vector2(60, 0), "status: icons in a row, 12 px apart")
	check_eq(crowbar.size, Vector2(48, 48), "status: 48 px key icons")
	check(not sp.is_stamina_shown(), "status: no stamina arc at 100 %")
	check(not sp.is_breath_shown(), "status: no breath ring outside hiding")
	var spot: HidingSpotBase = make_spot("locker")
	player.enter_hiding(spot)
	await wait_frames(1)
	check(sp.is_breath_shown(), "status: breath ring while hiding")
	player.exit_hiding()
	spot.queue_free()
	await wait_frames(1)
