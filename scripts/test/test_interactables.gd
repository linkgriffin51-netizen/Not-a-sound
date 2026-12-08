extends TestCase
## Package interactables, acceptance of tech.md 10.4 (items 1-14). Actor = a plain PlayerBase; the
## stalker and the lights a door leaks are foundation stand-ins. Noise is checked through
## NoiseBus.noise_emitted, sounds through Sfx.sound_played, pitches through a recording SfxBackend.
## Everything is spawned in code; the scene holds only this script. _test_extras covers the
## verification pass (initially open doors, creak pitch factors, A2 cellar remains, note_03).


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


const DIR: String = "res://scenes/interactables/"
const STEP: float = 1.0 / 60.0
const TIME_TOL: float = 0.1

var _world: Node3D = null
var _player: PlayerBase = null
var _recorder: RecordingBackend = null
var _old_backend: SfxBackend = null
var _noises: Array[NoiseEvent] = []
var _sounds: Array[Dictionary] = []
var _thoughts: Array[StringName] = []
var _cues: Array[StringName] = []
var _light_changes: int = 0
var _notes_opened: Array[String] = []


func run() -> bool:
	_setup()
	begin_test_run()
	await _test_doors()
	await _test_swing()
	await _test_light_strip()
	await _test_locked_door()
	await _test_cellar_door()
	await _test_storage()
	await _test_pickups()
	await _test_note()
	await _test_lights()
	await _test_hiding()
	await _test_piggy_bank()
	await _test_inspect()
	await _test_layers()
	await _test_extras()
	await _test_front_door()
	_teardown()
	return true


# ------------------------------------------------------------------ helpers
func _setup() -> void:
	_world = Node3D.new()
	_world.name = "World"
	add_child(_world)
	_player = PlayerBase.new()
	_player.name = "Player"
	_player.collision_layer = Ids.LAYER_PLAYER
	_player.collision_mask = 0
	var shape: CollisionShape3D = CollisionShape3D.new()
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.8
	shape.shape = capsule
	shape.position.y = 0.9
	_player.add_child(shape)
	_player.position = Vector3(0.0, 0.0, 30.0)
	add_child(_player)
	_old_backend = Sfx.get_backend()
	_recorder = RecordingBackend.new()
	Sfx.set_backend(_recorder)
	NoiseBus.noise_emitted.connect(func(event: NoiseEvent) -> void: _noises.append(event))
	Sfx.sound_played.connect(_on_sound_played)
	Game.thought_shown.connect(func(id: StringName, _t: String) -> void: _thoughts.append(id))
	Game.cue_fired.connect(func(id: StringName) -> void: _cues.append(id))
	Game.note_opened.connect(
		func(_id: StringName, text: String) -> void: _notes_opened.append(text)
	)
	Level.light_state_changed.connect(
		func(_l: LightBase, _s: StringName) -> void: _light_changes += 1
	)


func _teardown() -> void:
	Sfx.set_backend(_old_backend)
	if _recorder.get_parent() != null:
		_recorder.get_parent().remove_child(_recorder)
	_recorder.free()


func _on_sound_played(group: StringName, _clip: SfxClip, _pos: Vector3, loudness: float) -> void:
	_sounds.append({"group": group, "loudness": loudness})


func _clear() -> void:
	_noises.clear()
	_sounds.clear()
	_thoughts.clear()
	_cues.clear()
	_recorder.voices.clear()
	_light_changes = 0


func _spawn(file: String, props: Dictionary = {}, at: Vector3 = Vector3.ZERO) -> Node:
	var node: Node = (load(DIR + file) as PackedScene).instantiate()
	for key: String in props:
		node.set(key, props[key])
	(node as Node3D).position = at
	_world.add_child(node)
	return node


func _clear_world() -> void:
	for child: Node in _world.get_children():
		child.queue_free()
	await wait_frames(2)


## Loudness of the noise events made by `source` (all events when null).
func _louds(source: Node = null) -> Array[float]:
	var result: Array[float] = []
	for event: NoiseEvent in _noises:
		if source == null or event.source == source:
			result.append(snappedf(event.loudness, 0.001))
	return result


func _played(group: StringName) -> int:
	var count: int = 0
	for entry: Dictionary in _sounds:
		if entry["group"] == group:
			count += 1
	return count


func _voice_pitch(group: StringName) -> float:
	for voice: Dictionary in _recorder.voices:
		if voice["group"] == group:
			return float(voice["pitch"])
	return -1.0


## Physics frames until `cond` holds, in seconds (max_s + 1 frame when it never does).
func _wait_until(cond: Callable, max_s: float) -> float:
	var frames: int = 0
	while not bool(cond.call()) and frames <= roundi(max_s * 60.0):
		await get_tree().physics_frame
		frames += 1
	return frames / 60.0


## hold_tick in 1/60 s steps until the hold finishes; returns the held time (begin included).
func _hold_to_end(target: Interactable, max_s: float) -> float:
	var held: float = 0.0
	while target.get_hold_progress() < 1.0 and held < max_s:
		target.hold_tick(_player, STEP)
		held += STEP
	return held


func _hold_for(target: Interactable, seconds: float) -> void:
	for i: int in roundi(seconds * 60.0):
		target.hold_tick(_player, STEP)


func _layer_of(node: Node, path: String) -> int:
	return (node.get_node(path) as CollisionObject3D).collision_layer


# ------------------------------------------------------------------ 1. doors
func _test_doors() -> void:
	var door: Door = _spawn(
		"door.tscn", {"instance_id": &"t_door", "room_a": &"ra", "room_b": &"rb"}
	)
	await wait_frames(1)
	check_eq(door.get_kind(_player), Interactable.Kind.QUICK_SLOW, "1 door is QUICK_SLOW")
	check_eq(_layer_of(door, "Hinge/Leaf"), Ids.LAYER_DOORS, "1 closed leaf on layer 2")
	_clear()
	door.interact(_player, Ids.MODE_QUICK)
	var t: float = await _wait_until(func() -> bool: return door.get_state() == Ids.DOOR_OPEN, 3.0)
	check_near(t, 0.35, TIME_TOL, "1 quick open time")
	check_eq(_louds(door), [0.45], "1 quick open noise")
	check_eq(_layer_of(door, "Hinge/Leaf"), Ids.LAYER_INTERACTABLES, "1 open leaf on layer 16")
	await wait_frames(2)
	_clear()
	door.interact(_player, Ids.MODE_QUICK)
	t = await _wait_until(func() -> bool: return door.get_state() == Ids.DOOR_CLOSED, 3.0)
	check_near(t, 0.35, TIME_TOL, "1 quick close time")
	check_eq(_louds(door), [0.55], "1 quick close (slam) noise")
	check_eq(_layer_of(door, "Hinge/Leaf"), Ids.LAYER_DOORS, "1 leaf on layer 2 again")
	_clear()
	door.interact(_player, Ids.MODE_SLOW)
	t = await _wait_until(func() -> bool: return door.get_state() == Ids.DOOR_OPEN, 4.0)
	check_near(t, 1.8, TIME_TOL, "1 slow open time")
	check_eq(_louds(door), [0.1], "1 slow open noise")
	await wait_s(0.3)
	_clear()
	door.interact(_player, Ids.MODE_SLOW)
	t = await _wait_until(func() -> bool: return door.get_state() == Ids.DOOR_CLOSED, 4.0)
	check_near(t, 1.8, TIME_TOL, "1 slow close time")
	await wait_s(0.1)
	check_eq(_louds(door), [0.1], "1 slow close noise")
	check(_played(&"door_latch") >= 1, "1 slow close latch layer")
	var stalker: StalkerBase = StalkerBase.new()
	_world.add_child(stalker)
	_clear()
	door.force_open(stalker)
	check_eq(door.get_state(), Ids.DOOR_OPEN, "1 force_open opens at once")
	check_eq(_louds(), [], "1 force_open makes no noise event")
	check(_played(&"door_shove") == 1, "1 force_open plays the shove")
	await _clear_world()


# ------------------------------------------------------------------ 2. swing side, creak pitch, material
func _test_swing() -> void:
	var cases: Array[Dictionary] = []
	for hinge: String in ["left", "right"]:
		for side: String in ["room_a", "room_b"]:
			for from_z: float in [1.5, -1.5]:
				for forced: bool in [false, true]:
					var props: Dictionary = {"hinge_side": hinge, "swing_side": side}
					var at: Vector3 = Vector3(cases.size() * 3.0, 0.0, -20.0)
					var door: Door = _spawn("door.tscn", props, at)
					cases.append({"door": door, "side": side, "z": from_z, "forced": forced})
	await wait_frames(1)
	var shover: StalkerBase = StalkerBase.new()
	_world.add_child(shover)
	for case: Dictionary in cases:
		var door: Door = case["door"]
		var from: Vector3 = door.global_position + Vector3(0.0, 0.0, float(case["z"]))
		if case["forced"]:
			shover.global_position = from
			door.force_open(shover)
		else:
			_player.global_position = from
			door.interact(_player, Ids.MODE_QUICK)
	await wait_s(0.6)
	for case: Dictionary in cases:
		var door: Door = case["door"]
		var leaf_z: float = door.get_leaf_center().z - door.global_position.z
		var want: float = 1.0 if case["side"] == "room_a" else -1.0
		var label: String = (
			"2 %s %s from z %s forced %s"
			% [door.hinge_side, case["side"], case["z"], case["forced"]]
		)
		check(leaf_z * want > 0.3, label + " ends on swing_side (z %.2f)" % leaf_z)
	_player.position = Vector3(0.0, 0.0, 30.0)
	var pitched: Door = _spawn(
		"door.tscn", {"creak_pitch": 0.88, "leaf_material": &"door_panel_study"}
	)
	await wait_frames(1)
	_clear()
	pitched.interact(_player, Ids.MODE_SLOW)
	await wait_s(0.3)
	var pitch: float = _voice_pitch(&"door_creak_slow")
	check(
		absf(pitch / 0.88 - 1.0) <= 0.041, "2 creak_pitch 0.88 reaches the creak (got %s)" % pitch
	)
	var mesh: MeshInstance3D = pitched.get_node("Hinge/Leaf/Mesh")
	var mat: Material = mesh.material_override
	check(
		mat != null and mat.resource_path.ends_with("door_panel_study.tres"),
		"2 leaf_material applied"
	)
	await _clear_world()


# ------------------------------------------------------------------ 3. light strip
func _test_light_strip() -> void:
	var light: LightBase = LightBase.new()
	light.instance_id = &"t_strip_light"
	light.initial_state = "on"
	_world.add_child(light)
	var door: Door = _spawn("door.tscn", {"strip_light_id": &"t_strip_light"})
	var plain: Door = _spawn("door.tscn", {}, Vector3(3.0, 0.0, 0.0))
	await wait_frames(2)
	var strip: Node3D = door.get_node("LightStrip")
	check(strip.visible, "3 strip visible while the light is on")
	check(not (plain.get_node("LightStrip") as Node3D).visible, "3 no strip without strip_light_id")
	light.switch_to(false)
	await wait_frames(2)
	check(not strip.visible, "3 strip hidden while off")
	light.switch_to(true)
	await wait_frames(2)
	check(strip.visible, "3 strip back on")
	light.burst()
	await wait_frames(2)
	check(not strip.visible, "3 strip gone after burst")
	light.switch_to(true)
	await wait_frames(2)
	check(not strip.visible, "3 strip gone for good")
	await _clear_world()


# ------------------------------------------------------------------ 4. locked door
func _test_locked_door() -> void:
	Inventory.reset()
	var props: Dictionary = {
		"instance_id": &"t_study", "initial_state": "locked", "required_key": Ids.ITEM_KEY_STUDY
	}
	var door: Door = _spawn("door.tscn", props)
	await wait_frames(1)
	_clear()
	door.interact(_player, Ids.MODE_QUICK)
	check_eq(_louds(door), [0.3], "4 locked rattle noise")
	check(_thoughts.has(&"think_study_locked"), "4 think_study_locked shown")
	check_eq(door.get_state(), Ids.DOOR_LOCKED, "4 still locked")
	check_eq(_layer_of(door, "Hinge/Leaf"), Ids.LAYER_DOORS, "4 locked leaf on layer 2")
	Inventory.add_item(Ids.ITEM_KEY_STUDY)
	await wait_frames(1)
	_clear()
	door.interact(_player, Ids.MODE_QUICK)
	check_eq(_louds(door), [0.15], "4 unlock noise")
	check_eq(_layer_of(door, "Hinge/Leaf"), Ids.LAYER_DOORS, "4 leaf still blocks while unlocking")
	var t: float = await _wait_until(
		func() -> bool: return door.get_state() == Ids.DOOR_CLOSED, 3.0
	)
	check_near(t, 1.0, TIME_TOL, "4 unlock time")
	check_eq(Game.get_flag(Ids.FLAG_STUDY_UNLOCKED), true, "4 flag study_unlocked")
	await _clear_world()


# ------------------------------------------------------------------ 5. cellar door
func _test_cellar_door() -> void:
	var light: LightBase = LightBase.new()
	light.instance_id = &"t_kitchen_light"
	light.initial_state = "on"
	_world.add_child(light)
	var door: CellarDoor = _spawn("cellar_door.tscn", {"dip_light_id": &"t_kitchen_light"})
	await wait_frames(1)
	check_eq(door.get_state(), Ids.DOOR_LOCKED, "5 starts padlocked")
	_clear()
	door.interact(_player, Ids.MODE_QUICK)
	check_eq(_louds(door), [0.3], "5 padlock rattle noise")
	check(_thoughts.has(&"think_cellar_padlock"), "5 think_cellar_padlock shown")
	await wait_s(0.7)
	var padlock: Node3D = door.get_node("Padlock")
	_clear()
	Game.cue(Ids.CUE_S1_STIR)
	await wait_s(0.1)
	check(absf(padlock.rotation_degrees.z) > 1.0, "5 s1_stir swings the padlock")
	check((door.get_node("Dust") as CPUParticles3D).emitting, "5 s1_stir plays the dust")
	check_near(light.get_brightness(), 0.8, 0.001, "5 s1_stir dips the kitchen light")
	check_eq(_sounds.size(), 0, "5 s1_stir: no sound of its own")
	check_eq(_louds(), [], "5 s1_stir: no noise")
	await wait_s(0.6)
	_clear()
	Game.cue(Ids.CUE_S2_BLOW_1)
	check_eq(_played(&"cellar_blow"), 1, "5 s2_blow_1 plays sfx_blow once")
	_clear()
	Game.cue(Ids.CUE_S2_BLOW_2)
	check_eq(_played(&"cellar_blow"), 1, "5 s2_blow_2 plays sfx_blow once")
	check_eq(_played(&"wood_splinter"), 1, "5 s2_blow_2 splinter")
	check((door.get_node("Hinge/Leaf/LeafSplit") as Node3D).visible, "5 split leaf shown")
	_clear()
	Game.cue(Ids.CUE_S2_BURST)
	check_eq(_played(&"cellar_door_burst"), 1, "5 s2_burst plays sfx_burst")
	check_eq(door.get_state(), Ids.DOOR_BROKEN, "5 state broken")
	check(door.is_passable(), "5 broken door is passable")
	check((door.get_node("Splinters") as CPUParticles3D).emitting, "5 splinters played")
	check((door.get_node("Broken") as Node3D).visible, "5 broken pieces shown")
	check_eq(_layer_of(door, "Hinge/Leaf"), 0, "5 broken leaf has no collision")
	await wait_s(0.35)
	check_eq(_played(&"padlock_skitter"), 1, "5 padlock skitter 0.25 s later")
	check_eq(_louds(), [], "5 S2 sounds make no noise event")
	await _clear_world()


# ------------------------------------------------------------------ 6. drawer and cabinet
func _test_storage() -> void:
	Inventory.reset()
	var size: Vector3 = Vector3(0.4, 0.12, 0.02)
	var drawer: Storage = _spawn("drawer.tscn", {"instance_id": &"t_drawer", "front_size": size})
	var bat_props: Dictionary = {"instance_id": &"t_bat_d", "container_id": &"t_drawer"}
	var battery: Pickup = _spawn("pickup_battery.tscn", bat_props, Vector3(0.0, -0.03, 0.15))
	await wait_frames(2)
	var front_mesh: MeshInstance3D = drawer.get_node("Slide/Front/Mesh")
	var front_shape: CollisionShape3D = drawer.get_node("Slide/Front/Shape")
	check_eq((front_mesh.mesh as BoxMesh).size, size, "6 front_size sizes the mesh")
	check_eq((front_shape.shape as BoxShape3D).size, size, "6 front_size sizes the collider")
	check(not battery.can_interact(_player), "6 contained pickup not targetable")
	check(not battery.visible, "6 contained pickup hidden")
	check_eq(
		battery.get_parent(), drawer.get_node("Slide/Contents"), "6 pickup under Slide/Contents"
	)
	check(
		battery.global_position.distance_to(Vector3(0, -0.03, 0.15)) < 0.001,
		"6 pickup kept its pose"
	)
	check(Level.get_by_id(&"t_bat_d") == battery, "6 contained pickup still registered")
	_clear()
	drawer.interact(_player, Ids.MODE_QUICK)
	var t: float = await _wait_until(drawer.is_open, 2.0)
	check_near(t, 0.25, TIME_TOL, "6 drawer quick open time")
	check_eq(_louds(drawer), [0.3], "6 drawer quick open noise")
	check_eq(drawer.get_kind(_player), Interactable.Kind.TAP, "6 open with an item: TAP")
	check_eq(drawer.get_prompt(_player), GameText.PROMPTS[&"take"], "6 prompt take")
	Inventory.add_item(Ids.ITEM_BATTERY, 3)
	check_eq(drawer.get_prompt(_player), GameText.PROMPTS[&"carry_full"], "6 prompt carry_full")
	_clear()
	drawer.interact(_player, Ids.MODE_QUICK)
	await wait_frames(1)
	check(is_instance_valid(battery), "6 refused battery stays")
	check_eq(_louds(), [], "6 refusal makes no noise event")
	check_eq(_played(&"ui_tap"), 1, "6 refusal tap")
	Inventory.remove_item(Ids.ITEM_BATTERY, 1)
	_clear()
	drawer.interact(_player, Ids.MODE_QUICK)
	await wait_frames(1)
	check(not is_instance_valid(battery), "6 tap takes the item")
	check_eq(Inventory.count(Ids.ITEM_BATTERY), 3, "6 battery counted")
	check_eq(_louds(), [0.03], "6 taken item's noise")
	check_eq(drawer.get_prompt(_player), GameText.PROMPTS[&"close"], "6 empty: prompt close")
	check_eq(drawer.get_kind(_player), Interactable.Kind.QUICK_SLOW, "6 empty: QUICK_SLOW")
	_clear()
	drawer.interact(_player, Ids.MODE_SLOW)
	t = await _wait_until(func() -> bool: return not drawer.is_open(), 3.0)
	check_near(t, 1.2, TIME_TOL, "6 drawer slow close time")
	check_eq(_louds(drawer), [0.06], "6 drawer slow close noise")
	check_eq(_played(&"drawer_shut"), 1, "6 drawer stop layer")
	_clear()
	drawer.interact(_player, Ids.MODE_SLOW)
	t = await _wait_until(drawer.is_open, 3.0)
	check_near(t, 1.2, TIME_TOL, "6 drawer slow open time")
	check_eq(_louds(drawer), [0.06], "6 drawer slow open noise")
	_clear()
	drawer.interact(_player, Ids.MODE_QUICK)
	t = await _wait_until(func() -> bool: return not drawer.is_open(), 2.0)
	check_near(t, 0.25, TIME_TOL, "6 drawer quick close time")
	check_eq(_louds(drawer), [0.3], "6 drawer quick close noise")
	var csize: Vector3 = Vector3(0.6, 0.5, 0.02)
	var cabinet: Storage = _spawn("cabinet.tscn", {"front_size": csize}, Vector3(3.0, 1.3, 0.0))
	await wait_frames(1)
	check_eq(cabinet.interactable_type, Ids.TYPE_CABINET, "6 cabinet type")
	var cab_mesh: MeshInstance3D = cabinet.get_node("Hinge/Front/Mesh")
	check_eq((cab_mesh.mesh as BoxMesh).size, csize, "6 cabinet front_size")
	_clear()
	cabinet.interact(_player, Ids.MODE_QUICK)
	t = await _wait_until(cabinet.is_open, 2.0)
	check_near(t, 0.25, TIME_TOL, "6 cabinet quick open time")
	check_eq(_louds(cabinet), [0.3], "6 cabinet quick open noise")
	_clear()
	cabinet.interact(_player, Ids.MODE_SLOW)
	t = await _wait_until(func() -> bool: return not cabinet.is_open(), 3.0)
	check_near(t, 1.2, TIME_TOL, "6 cabinet slow close time")
	check_eq(_louds(cabinet), [0.06], "6 cabinet slow close noise")
	await _clear_world()


# ------------------------------------------------------------------ 7. pickups
func _test_pickups() -> void:
	Inventory.reset()
	var rows: Array[Array] = [
		["pickup_battery.tscn", Ids.ITEM_BATTERY, 0.03, 1],
		["pickup_ammo.tscn", Ids.ITEM_AMMO, 0.03, 2],
		["pickup_pistol.tscn", Ids.ITEM_PISTOL, 0.03, 1],
		["pickup_key.tscn", Ids.ITEM_KEY_STUDY, 0.06, 1],
		["pickup_key.tscn", Ids.ITEM_KEY_FRONT_DOOR, 0.06, 1],
		["pickup_crowbar.tscn", Ids.ITEM_CROWBAR, 0.25, 1],
	]
	for row: Array in rows:
		var item: StringName = row[1]
		var pickup: Pickup = _spawn(row[0], {"item_id": item})
		await wait_frames(1)
		var before: int = Inventory.count(item)
		_clear()
		pickup.interact(_player, Ids.MODE_QUICK)
		await wait_frames(1)
		check_eq(_louds(), [row[2]], "7 %s noise" % item)
		check_eq(Inventory.count(item), before + int(row[3]), "7 %s counted" % item)
		check(not is_instance_valid(pickup), "7 %s pickup gone" % item)
	Inventory.add_item(Ids.ITEM_BATTERY, 3)
	var fourth: Pickup = _spawn("pickup_battery.tscn")
	await wait_frames(1)
	_clear()
	check_eq(fourth.get_prompt(_player), GameText.PROMPTS[&"carry_full"], "7 fourth battery prompt")
	fourth.interact(_player, Ids.MODE_QUICK)
	await wait_frames(1)
	check(is_instance_valid(fourth) and fourth.visible, "7 fourth battery stays in the world")
	check_eq(Inventory.count(Ids.ITEM_BATTERY), 3, "7 still 3 batteries")
	check_eq(_louds(), [], "7 refused pickup makes no noise event")
	await _clear_world()


# ------------------------------------------------------------------ 8. note
func _test_note() -> void:
	var note: Note = _spawn("note.tscn", {"instance_id": Ids.ITEM_NOTE_01})
	await wait_frames(1)
	_clear()
	_notes_opened.clear()
	note.interact(_player, Ids.MODE_QUICK)
	check_eq(_louds(), [0.03], "8 note noise")
	check_eq(Game.state, Ids.STATE_READING, "8 state reading")
	check_eq(
		_notes_opened, [GameText.NOTES[Ids.ITEM_NOTE_01]], "8 note_opened with the brief's text"
	)
	Game.close_note()
	await wait_frames(2)
	check(not is_instance_valid(note), "8 note gone after close_note")
	check_eq(Game.state, Ids.STATE_PLAYING, "8 playing again")
	await _clear_world()


# ------------------------------------------------------------------ 9. light switch and bulb
func _test_lights() -> void:
	var bulb: CeilingBulb = _spawn(
		"ceiling_bulb.tscn", {"room_id": Ids.ROOM_KITCHEN}, Vector3(0, 2.4, 0)
	)
	bulb.name = "Bulb"
	var props: Dictionary = {
		"instance_id": &"t_light", "room_id": Ids.ROOM_KITCHEN, "bulb_path": NodePath("../Bulb")
	}
	var light: LightSwitch = _spawn("light_switch.tscn", props, Vector3(1.0, 1.3, 0.0))
	await wait_frames(1)
	check(not Level.is_room_lit(Ids.ROOM_KITCHEN), "9 starts off")
	_clear()
	light.interact(_player, Ids.MODE_QUICK)
	await wait_frames(1)
	check_eq(light.get_state(), Ids.LIGHT_ON, "9 switch -> on")
	check(Level.is_room_lit(Ids.ROOM_KITCHEN), "9 room lit")
	check_eq(_louds(light), [0.05], "9 switch click noise")
	check_eq(_light_changes, 1, "9 light_state_changed on switch")
	var omni: OmniLight3D = bulb.get_node("Light")
	check(omni.visible and omni.light_energy > 1.0, "9 bulb shines")
	var room_bit: int = Ids.render_bit(Ids.room_render_layer(Ids.ROOM_KITCHEN))
	check_eq(omni.light_cull_mask, room_bit | 1, "9 cull mask = room layer + layer 1")
	var layers_ok: bool = true
	for mesh: Node in bulb.get_node("Fixture").find_children("*", "MeshInstance3D", true, false):
		layers_ok = layers_ok and (mesh as MeshInstance3D).layers == room_bit
	check(layers_ok, "9 fixture meshes on the room's layer")
	check_near(light.get_brightness(), 1.0, 0.001, "9 steady brightness 1.0")
	light.dip(0.8, 0.15)
	await wait_frames(2)
	check_near(light.get_brightness(), 0.8, 0.001, "9 dip -> 0.8")
	await wait_s(0.2)
	check_near(light.get_brightness(), 1.0, 0.001, "9 dip over -> 1.0")
	var specks: CPUParticles3D = bulb.get_node("Specks")
	_clear()
	light.start_dying(1.5)
	var t: float = await _wait_until(
		func() -> bool: return light.get_state() == Ids.LIGHT_BURST, 3.0
	)
	check_near(t, 1.5, TIME_TOL, "9 start_dying(1.5) bursts after 1.5 s")
	check(specks.emitting and bulb.is_burst(), "9 speck effect played on burst")
	check_eq(_light_changes, 1, "9 light_state_changed on burst")
	check(
		_played(&"bulb_burst") == 1 and _played(&"bulb_flicker") >= 2,
		"9 dying ticks and burst sound"
	)
	check(not Level.is_room_lit(Ids.ROOM_KITCHEN), "9 burst room not lit")
	_clear()
	light.interact(_player, Ids.MODE_QUICK)
	await wait_frames(1)
	check_eq(light.get_state(), Ids.LIGHT_BURST, "9 burst light cannot be switched on")
	check_eq(_louds(light), [0.05], "9 burst light's switch still clicks")
	light.switch_to(true)
	check_eq(light.get_state(), Ids.LIGHT_BURST, "9 switch_to cannot revive a burst light")
	var tube: CeilingBulb = _spawn("ceiling_bulb.tscn", {"flutter": true, "fixture": "bare_tube"})
	tube.name = "Tube"
	var tprops: Dictionary = {"instance_id": &"t_tube", "bulb_path": NodePath("../Tube")}
	var tube_switch: LightSwitch = _spawn("light_switch.tscn", tprops, Vector3(2.0, 1.3, 0.0))
	await wait_frames(1)
	tube_switch.switch_to(true)
	var always_on: bool = true
	var max_b: float = 0.0
	var min_b: float = 1.0
	for i: int in 480:
		await get_tree().physics_frame
		always_on = always_on and tube_switch.get_state() == Ids.LIGHT_ON
		max_b = maxf(max_b, tube_switch.get_brightness())
		min_b = minf(min_b, tube_switch.get_brightness())
	check(always_on, "9 flutter never changes the reported state")
	check(
		max_b <= 1.0 and min_b < 1.0,
		"9 flutter moves brightness within 0-1 (%s..%s)" % [min_b, max_b]
	)
	await _clear_world()


# ------------------------------------------------------------------ 10. hiding spots
func _test_hiding() -> void:
	var kinds: Array[Array] = [
		["hiding_closet.tscn", "closet", 0.15],
		["hiding_locker.tscn", "locker", 0.3],
		["hiding_under_bed.tscn", "under_bed", 0.05]
	]
	for row: Array in kinds:
		var label: String = "10 " + str(row[1])
		var props: Dictionary = {
			"size": Vector3(1.0, 1.8, 0.7),
			"view_anchor_offset": Vector3(0.1, 1.2, 0.3),
			"exit_offset": Vector3(0.0, 0.0, -0.6),
			"inspect_offset": Vector3(0.2, 0.0, -0.55),
		}
		var spot: HidingSpot = _spawn(row[0], props, Vector3(5.0, 0.0, 5.0))
		await wait_frames(1)
		check_eq(spot.kind, row[1], label + " kind")
		var origin: Vector3 = spot.global_position
		check(
			spot.get_view_transform().origin.is_equal_approx(origin + Vector3(0.1, 1.2, 0.3)),
			label + " view anchor"
		)
		check(
			spot.get_exit_position().is_equal_approx(origin + Vector3(0, 0, -0.6)),
			label + " exit point"
		)
		check(
			spot.get_inspect_position().is_equal_approx(origin + Vector3(0.2, 0, -0.55)),
			label + " inspect point"
		)
		var shape: BoxShape3D = (spot.get_node("Shell/Shape") as CollisionShape3D).shape
		check(
			is_equal_approx(shape.size.x, 1.0) and is_equal_approx(shape.size.z, 0.7),
			label + " size sets the body"
		)
		_clear()
		spot.interact(_player, Ids.MODE_QUICK)
		check(_player.is_hiding() and _player.get_hiding_spot() == spot, label + " interact enters")
		check_eq(_louds(spot), [row[2]], label + " enter noise")
		check(not spot.can_interact(_player), label + " occupied: not interactable")
		check(
			_front_layers_are(spot, Ids.RENDER_HIDDEN), label + " Front on layer 15 while occupied"
		)
		_clear()
		spot.begin_peek()
		check_eq(_louds(spot), [0.04], label + " peek noise")
		spot.end_peek()
		check_eq(_louds(spot), [0.04], label + " peek end is a layer")
		_clear()
		_player.exit_hiding()
		check_eq(_louds(spot), [row[2]], label + " exit noise")
		check(_front_layers_are(spot, Ids.RENDER_DYNAMIC), label + " Front back on layer 1")
		check(spot.can_interact(_player), label + " free again")
		spot.interact(_player, Ids.MODE_QUICK)
		var started: Array[int] = []
		var ripped: Array[float] = []
		spot.tear_started.connect(func() -> void: started.append(1))
		spot.torn_open.connect(func() -> void: ripped.append(1.0))
		spot.tear_open()
		check_eq(started.size(), 1, label + " tear_started at once")
		var t: float = await _wait_until(func() -> bool: return not ripped.is_empty(), 2.0)
		check_near(t, 0.55, TIME_TOL, label + " torn_open 0.55 s later")
		check(_front_layers_are(spot, Ids.RENDER_DYNAMIC), label + " torn front back on layer 1")
		_player.exit_hiding()
		await _clear_world()
	var hidden: HidingSpot = _spawn("hiding_closet.tscn", {"shell_visible": false})
	var bed: HidingSpot = _spawn("hiding_under_bed.tscn", {}, Vector3(3, 0, 0))
	await wait_frames(1)
	for spot: HidingSpot in [hidden, bed]:
		var shell: StaticBody3D = spot.get_node("Shell")
		check(
			not shell.visible and shell.collision_layer == 0,
			"10 shell_visible false: no body, no layer 1"
		)
	await _clear_world()


func _front_layers_are(spot: Node, layer: int) -> bool:
	var front: Node = spot.get_node_or_null("Front")
	if front == null:
		return true
	for mesh: Node in front.find_children("*", "MeshInstance3D", true, false):
		if (mesh as MeshInstance3D).layers != Ids.render_bit(layer):
			return false
	return true


# ------------------------------------------------------------------ 11. piggy bank
func _test_piggy_bank() -> void:
	Inventory.reset()
	var bank: Breakable = _spawn("piggy_bank.tscn", {}, Vector3(0.0, 1.27, 0.0))
	var key_at: Vector3 = Vector3(-0.45, 0.02, -0.1)
	var key_props: Dictionary = {"item_id": Ids.ITEM_KEY_STUDY, "container_id": &"piggy_bank"}
	var key: Pickup = _spawn("pickup_key.tscn", key_props, key_at)
	await wait_frames(2)
	check(not key.can_interact(_player) and not key.visible, "11 key hidden until the bank breaks")
	check_eq(bank.get_kind(_player), Interactable.Kind.HOLD, "11 bank is HOLD")
	_clear()
	bank.hold_begin(_player)
	var held: float = _hold_to_end(bank, 3.0)
	check_near(held, 0.8, TIME_TOL, "11 smash after 0.8 s")
	check_eq(_louds(bank), [1.0], "11 smash noise 1.0")
	check_eq(Game.get_flag(Ids.FLAG_BANK_SMASHED), true, "11 flag bank_smashed")
	check((bank.get_node("Shards") as CPUParticles3D).emitting, "11 shard effect played")
	check(key.can_interact(_player) and key.visible, "11 key_study available")
	check(key.global_position.is_equal_approx(key_at), "11 key where the level put it")
	await wait_s(0.5)
	check_eq(_played(&"key_drop"), 1, "11 key drop 0.45 s later")
	await _clear_world()


# ------------------------------------------------------------------ 13. inspect props
func _test_inspect() -> void:
	var window: InspectProp = _spawn("inspect_window.tscn")
	var back: InspectProp = _spawn("inspect_back_door.tscn", {}, Vector3(3, 0, 0))
	await wait_frames(1)
	_clear()
	window.interact(_player, Ids.MODE_QUICK)
	check(_thoughts.has(&"think_window"), "13 think_window")
	check_eq(_louds(window), [0.2], "13 window rattle 0.20")
	_clear()
	back.interact(_player, Ids.MODE_QUICK)
	check(_thoughts.has(&"think_back_door"), "13 think_back_door")
	check_eq(_louds(back), [0.3], "13 back door rattle 0.30")
	await _clear_world()


# ------------------------------------------------------------------ 14. layers
func _test_layers() -> void:
	var files: PackedStringArray = DirAccess.get_files_at(DIR)
	var count: int = 0
	for file: String in files:
		if not file.ends_with(".tscn"):
			continue
		var node: Node = _spawn(file, {}, Vector3(count * 4.0, 0.0, 40.0))
		count += 1
		await wait_frames(1)
		_check_scene_layers(node, file)
	check_eq(count, 19, "14 all 19 interactable scenes walked")
	await _clear_world()


func _check_scene_layers(root: Node, file: String) -> void:
	for node: Node in root.find_children("*", "", true, false):
		var path: String = file + ":" + str(root.get_path_to(node))
		if node is CollisionObject3D:
			var layer: int = (node as CollisionObject3D).collision_layer
			var allowed: Array[int] = [Ids.LAYER_INTERACTABLES]
			if node.name == "Shell":
				allowed = [Ids.LAYER_WORLD]
				if not bool(root.get("shell_visible")):
					allowed = [0]
			elif node.name == "Leaf":
				allowed = [Ids.LAYER_DOORS, Ids.LAYER_INTERACTABLES]
			elif node is Area3D:
				allowed = [0]
			check(allowed.has(layer), "14 %s collision layer %d" % [path, layer])
		elif node is GeometryInstance3D and not node is CPUParticles3D:
			var want: int = Ids.render_bit(Ids.RENDER_DYNAMIC)
			check_eq((node as GeometryInstance3D).layers, want, "14 %s render layer" % path)


# ------------------------------------------------------------------ 12. front door
func _test_front_door() -> void:
	Game.start_run()
	Game.begin_play()
	var door: FrontDoor = _spawn("front_door.tscn", {"instance_id": &"door_front"})
	await wait_frames(1)
	_clear()
	check_eq(door.get_kind(_player), Interactable.Kind.TAP, "12 boards, no crowbar: TAP")
	door.interact(_player, Ids.MODE_QUICK)
	check_eq(_louds(), [0.3], "12 tried by hand 0.30")
	check(_thoughts.has(&"think_boards"), "12 think_boards")
	check_eq(Game.current_objective, &"obj_front_door", "12 obj_front_door shown")
	Inventory.add_item(Ids.ITEM_CROWBAR)
	check_eq(door.get_kind(_player), Interactable.Kind.HOLD, "12 with the crowbar: HOLD")
	for number: int in [3, 2, 1]:
		var label: String = "12 board %d" % number
		_clear()
		door.hold_begin(_player)
		check_eq(_louds(), [0.3], label + " first hold emits 0.30")
		_hold_for(door, 1.0)
		door.hold_end(_player)
		check_near(door.get_hold_progress(), 1.0 / 3.0, 0.02, label + " progress kept")
		await wait_s(0.2)
		door.hold_begin(_player)
		check_eq(_louds(), [0.3], label + " resuming emits nothing")
		var held: float = 1.0 + _hold_to_end(door, 5.0)
		check_near(held, 3.0, TIME_TOL, label + " 3.0 s of hold in all")
		check_eq(_louds(), [0.3, 0.9], label + " comes free 0.90")
		var dust: CPUParticles3D = door.get_node("BoardDustA")
		check(
			dust.emitting and (door.get_node("BoardDustB") as CPUParticles3D).emitting,
			label + " dust"
		)
		check_eq(Game.get_flag(Ids.FLAG_BOARDS_LEFT), number - 1, label + " boards_left")
		if number == 3:
			check_eq(Game.menace, 3, "12 menace 3 after the first board")
		await wait_s(0.5)
		var rest: Vector3 = door.board_rest_points[number - 1]
		check(door.get_board(number).position.is_equal_approx(rest), label + " at its rest point")
		check_eq(_played(&"board_drop"), 1, label + " drop sound")
	_clear()
	check_eq(door.get_kind(_player), Interactable.Kind.TAP, "12 no key: TAP")
	door.interact(_player, Ids.MODE_QUICK)
	check_eq(_louds(), [0.3], "12 deadbolt tried by hand 0.30")
	check(_thoughts.has(&"think_deadbolt"), "12 think_deadbolt")
	Inventory.add_item(Ids.ITEM_KEY_FRONT_DOOR)
	_clear()
	door.hold_begin(_player)
	_hold_for(door, 0.5)
	door.hold_end(_player)
	check_near(door.get_hold_progress(), 0.0, 0.001, "12 deadbolt released restarts from zero")
	door.hold_begin(_player)
	var bolt_s: float = _hold_to_end(door, 4.0)
	check_near(bolt_s, 1.5, TIME_TOL, "12 deadbolt 1.5 s")
	check_eq(_louds(), [0.2, 0.2], "12 deadbolt 0.20 at every hold start")
	check_eq(Game.get_flag(Ids.FLAG_DEADBOLT_UNLOCKED), true, "12 deadbolt_unlocked")
	_clear()
	door.hold_begin(_player)
	_hold_for(door, 0.5)
	door.hold_end(_player)
	check_near(door.get_hold_progress(), 0.0, 0.001, "12 drag released restarts from zero")
	await wait_s(0.4)
	door.hold_begin(_player)
	var drag_s: float = _hold_to_end(door, 4.0)
	check_near(drag_s, 2.0, TIME_TOL, "12 drag 2.0 s")
	check_eq(_louds(), [0.5, 0.5], "12 drag 0.50 at every hold start")
	check_eq(_cues.count(Ids.CUE_FRONT_DOOR_STARTED), 1, "12 front_door_started fired once")
	check_eq(door.get_state(), Ids.DOOR_OPEN, "12 state open")
	check(_cues.has(Ids.CUE_FRONT_DOOR_OPENED), "12 front_door_opened")
	var all_door: bool = true
	for event: NoiseEvent in _noises:
		all_door = all_door and event.source == door
	check(all_door, "12 every noise event has the door as source")
	_player.global_position = door.global_position + Vector3(0.0, 0.0, 3.0)
	await wait_frames(3)
	check_eq(Game.state, Ids.STATE_PLAYING, "12 not escaped before the trigger")
	_player.global_position = door.to_global(door.exit_trigger_offset) - Vector3(0.0, 0.9, 0.0)
	await _wait_until(func() -> bool: return Game.state == Ids.STATE_ESCAPED, 0.5)
	check_eq(Game.state, Ids.STATE_ESCAPED, "12 player body in the exit trigger -> escaped")
	await _clear_world()


# ------------------------------------------------------------------ extras (verification pass)
func _yaw_of(node: Node3D) -> float:
	var x: Vector3 = node.global_basis.x
	return rad_to_deg(atan2(-x.z, x.x))


func _test_extras() -> void:
	var open_door: Door = _spawn("door.tscn", {"initial_state": "open"})
	await wait_frames(3)
	var leaf_dz: float = open_door.get_leaf_center().z - open_door.global_position.z
	check(absf(leaf_dz) > 0.3, "x initially open door renders open (leaf z %.2f)" % leaf_dz)
	check_eq(_layer_of(open_door, "Hinge/Leaf"), Ids.LAYER_INTERACTABLES, "x open from start: 16")
	var door: Door = _spawn("door.tscn", {"creak_pitch": 0.88}, Vector3(3.0, 0.0, 0.0))
	await wait_frames(1)
	_clear()
	door.interact(_player, Ids.MODE_QUICK)
	await wait_frames(1)
	var pitch: float = _voice_pitch(&"door_creak_fast")
	check(absf(pitch / 0.88 - 1.0) <= 0.051, "x quick creak takes creak_pitch (%s)" % pitch)
	await wait_s(0.5)
	_clear()
	door.interact(_player, Ids.MODE_SLOW)
	await wait_s(0.3)
	pitch = _voice_pitch(&"door_creak_slow")
	check(absf(pitch / (0.88 * 0.94) - 1.0) <= 0.041, "x slow close creak x0.94 (%s)" % pitch)
	await wait_s(1.8)
	var stalker: StalkerBase = StalkerBase.new()
	_world.add_child(stalker)
	stalker.global_position = door.global_position + Vector3(0.0, 0.0, 1.5)
	_clear()
	door.force_open(stalker)
	pitch = _voice_pitch(&"door_creak_fast")
	check(absf(pitch / (0.88 * 0.8) - 1.0) <= 0.051, "x shove creak x0.8 (%s)" % pitch)
	var drawer: Storage = _spawn("drawer.tscn", {"instance_id": &"t_drawer_x"}, Vector3(6, 0, 0))
	var bat_props: Dictionary = {"instance_id": &"t_bat_x", "container_id": &"t_drawer_x"}
	var battery: Pickup = _spawn("pickup_battery.tscn", bat_props, Vector3(6.0, -0.03, 0.15))
	await wait_frames(2)
	check(not battery.visible, "x contents hidden while closed")
	drawer.interact(_player, Ids.MODE_QUICK)
	await _wait_until(drawer.is_open, 2.0)
	check(battery.visible, "x contents shown while open")
	var slide: Node3D = drawer.get_node("Slide")
	check_near(slide.position.z, -0.35, 0.01, "x drawer slides 0.35 m along -Z")
	await _clear_world()
	await _test_extras_placed()


func _test_extras_placed() -> void:
	var cellar: CellarDoor = _spawn("cellar_door.tscn", {}, Vector3(5.1, 0.0, 0.55))
	cellar.rotation_degrees.y = -90.0
	await wait_frames(1)
	var piece_a: Node3D = cellar.get_node("Broken/PieceA")
	var piece_b: Node3D = cellar.get_node("Broken/PieceB")
	check(not (cellar.get_node("Broken") as Node3D).visible, "x A2 remains hidden at the start")
	check_near(_yaw_of(piece_a), 25.0, 0.5, "x A2 piece A yaw 25")
	check_near(_yaw_of(piece_b), -40.0, 0.5, "x A2 piece B yaw -40")
	var at_a: Vector3 = piece_a.global_position
	var at_b: Vector3 = piece_b.global_position
	check(Vector2(at_a.x, at_a.z).distance_to(Vector2(4.45, 0.55)) < 0.01, "x A2 piece A centre")
	check(Vector2(at_b.x, at_b.z).distance_to(Vector2(4.05, 0.55)) < 0.01, "x A2 piece B centre")
	var lock_at: Vector3 = cellar.get_fallen_padlock_position()
	check(Vector2(lock_at.x, lock_at.z).distance_to(Vector2(2.6, 0.66)) < 0.01, "x padlock rest")
	var note: Note = _spawn("note.tscn", {"instance_id": &"note_03"}, Vector3(0.0, 1.7, -5.0))
	await wait_frames(1)
	var paper: MeshInstance3D = note.get_node("Visual/Paper")
	check_eq((paper.mesh as PlaneMesh).size, Vector2(0.30, 0.22), "x note_03 quad 0.30 x 0.22")
	var basis: Basis = (note.get_node("Visual") as Node3D).global_basis
	check(basis.y.dot(Vector3.FORWARD) > 0.99, "x note_03 faces -Z")
	check(basis.z.dot(Vector3.DOWN) > 0.99, "x note_03 image upright (+V down)")
	check(basis.x.dot(Vector3.LEFT) > 0.99, "x note_03 image not mirrored (+U to the right)")
	await _clear_world()
