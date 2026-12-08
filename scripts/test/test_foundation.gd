extends TestCase
## Acceptance test of package `foundation` (tech.md 10.1). Items 1 (the --import and --quit-after runs)
## are command-line checks; every other item is checked here, in the order 16, 2, 3, 17, 14, 12, 6, 11,
## 4, 5, 7, 8, 9, 10, 15, 13 (Main last: it takes over the game flow).


## A stand-in backend: names a fallback and records what it was asked to play.
class FakeBackend:
	extends SfxBackend
	var fallbacks: Dictionary = {}
	var started: Array[Dictionary] = []

	func start_voice(c: SfxClip, at: Vector3, t: Node3D, db: float, p: float, _f: float) -> int:
		started.append({"clip": c, "position": at, "target": t, "volume_db": db, "pitch": p})
		return started.size()

	func get_fallback_groups() -> Dictionary:
		return fallbacks


const MAIN_SCENE: String = "res://scenes/main.tscn"
const GDLINTRC_RELATIVE: String = "../../gdlintrc"
## sound.md section 1, in order: "<bus> <send> <volume_db> <effects, in slot order or ->".
const EXPECTED_BUSES: String = (
	"Master - 0 HardLimiter|World Master 0 LowPassFilter,Compressor|Ambience World 0 -|"
	+ "Rain Ambience 0 LowPassFilter|Emitters Ambience 0 -|ReverbSmall World -5 Reverb|"
	+ "ReverbMedium World -8 Reverb|ReverbLarge World -3 Reverb|Footsteps World 0 -|"
	+ "Objects World 0 -|Gun World 0 -|StalkerFeet World 2 -|StalkerVoice World 0 -|"
	+ "StalkerClose Master 3 -|Body Master 0 -|Tension Master 0 -|UI Master -6 -"
)
const ID_SIZES: String = (
	"ROOMS 11 SURFACES 6 TYPES 11 STALKER_STATES 9 GAME_STATES 6 DEATH_CAUSES 5 DOOR_IDS 8 "
	+ "STORAGE_IDS 10 LIGHT_IDS 7 HIDING_IDS 7 ACTIONS 11 TUTORIALS 11 ITEMS 12 PICKUP_IDS 10"
)
## LookSettings defaults of level_art B2.2: "<property> <value>" pairs.
const LOOK_DEFAULTS: String = "target_rows 360 snap_rows 180 affine_amount 0 color_levels 32 fog_density 0.045"
const ROOM_ORDER: String = (
	"utility_room kitchen living_room foyer hallway bathroom child_bedroom master_bedroom "
	+ "study cellar_stairs cellar"
)
## Section 3 listings, autoloads in the order of section 1: "<autoload> <signal|method|var> names".
const AUTOLOAD_API: Array[String] = [
	"Settings signal changed",
	"Settings method set_value get_value load_settings save_settings",
	"Settings var look_sensitivity brightness master_volume noise_ring vibration",
	"Controls signal action_pressed action_released action_cancelled",
	"Controls method set_move add_look consume_look press release cancel is_held get_held_time release_all",
	"Controls var enabled move",
	"Inventory signal item_added item_removed changed",
	"Inventory method add_item remove_item has_item count can_add reset",
	"NoiseBus signal noise_emitted",
	"NoiseBus method emit_noise set_mask hearing_radius perceived get_recent clear",
	"NoiseBus var mask",
	"Level signal level_ready level_cleared player_room_changed door_state_changed light_state_changed",
	"Level method register unregister register_point clear finish_setup set_tracked get_by_id get_interactables",
	"Level method get_doors get_lights get_hiding_spots get_hazards get_point get_points get_room get_rooms",
	"Level method room_at floor_at is_room_lit get_adjacent_rooms can_stalker_reach get_acoustic notify_door_state",
	"Level method notify_light_state",
	"Level var is_ready player_room floor_split_y",
	"Sfx signal manifest_loaded preload_finished sound_played",
	"Sfx method has_group get_groups get_clips get_noise_loudness is_playable register_clip has_backend",
	"Sfx method get_backend preload_all play play_on play_noise play_loop play_loop_on stop set_volume set_pitch",
	"Sfx method is_playing stop_all",
	"Game signal state_changed title_requested run_requested run_started flag_changed menace_changed",
	"Game signal objective_changed thought_shown tutorial_requested note_opened note_closed cue_fired player_died",
	"Game signal player_escaped player_registered stalker_registered stalker_state_changed",
	"Game method go_to_title start_run begin_play pause resume open_note close_note kill_player escape is_playing",
	"Game method set_flag get_flag set_menace show_objective show_thought request_tutorial cue register_player",
	"Game method register_stalker unregister_player unregister_stalker",
	"Game var state menace run_time_s player stalker death_cause current_objective",
]

var _fixture: Node3D = null


func run() -> void:
	_fixture = Node3D.new()
	_fixture.name = "Fixture"
	add_child(_fixture)
	await _check_headless_canvas()
	_check_autoload_api()
	_check_ids()
	_check_gdlintrc()
	_check_look_settings()
	_check_buses()
	_check_inventory()
	await _check_controls()
	await _check_game_flow()
	_check_menace()
	await _check_noise()
	await _check_sfx()
	await _check_level()
	await _check_probe()
	await _check_emitter_and_fx()
	await _check_main_sizing()


# 16. Headless canvas and frame watchdog.
func _check_headless_canvas() -> void:
	check_eq(get_window().size, Vector2i(1920, 1080), "16 headless window is 1920 x 1080")
	check_eq(get_viewport().get_visible_rect().size, Vector2(1920, 1080), "16 canvas 1920 x 1080")
	var before: int = _frames
	await wait_frames(5)
	check_eq(_frames - before, 5, "16 watchdog counts physics frames")


# 2. Every autoload, function, signal and variable of section 3.
func _check_autoload_api() -> void:
	var order: Array[String] = []
	for line: String in AUTOLOAD_API:
		var words: PackedStringArray = _words(line)
		if not order.has(words[0]):
			order.append(words[0])
		var node: Node = get_tree().root.get_node_or_null(words[0])
		check(node != null, "2 autoload %s exists" % words[0])
		for k: int in range(2, words.size()):
			var found: bool = node != null and node.has_signal(words[k])
			if words[1] == "method":
				found = node != null and node.has_method(words[k])
			elif words[1] == "var":
				found = node != null and words[k] in node
			check(found, "2 %s has %s %s" % [words[0], words[1], words[k]])
	check_eq(Level.Acoustic.size(), 4, "2 Level.Acoustic has four classes")
	check_eq(Sfx.NO_POSITION, Vector3.INF, "2 Sfx.NO_POSITION")
	check_eq(Sfx.MANIFEST_PATH, "res://assets/audio/sfx_manifest.json", "2 Sfx.MANIFEST_PATH")
	check_eq(Sfx.BACKEND_SCENE, "res://scenes/audio/audio_runtime.tscn", "2 Sfx.BACKEND_SCENE")
	var indices: Array[int] = []
	for autoload_name: String in order:
		var node: Node = get_tree().root.get_node_or_null(autoload_name)
		indices.append(node.get_index() if node != null else -1)
	var sorted_indices: Array[int] = indices.duplicate()
	sorted_indices.sort()
	check(indices == sorted_indices and not indices.has(-1), "2 autoload order of section 1")


# 3. Ids.
func _check_ids() -> void:
	var sizes: PackedStringArray = _words(ID_SIZES)
	var ids_consts: Dictionary = (Ids as Script).get_script_constant_map()
	for i: int in range(0, sizes.size(), 2):
		var list: Array = ids_consts.get(sizes[i], [])
		check_eq(list.size(), int(sizes[i + 1]), "3 Ids.%s size" % sizes[i])
	var rooms: PackedStringArray = _words(ROOM_ORDER)
	for i: int in rooms.size():
		check_eq(Ids.ROOMS[i], rooms[i], "3 ROOMS[%d]" % i)
	check_eq(Ids.room_render_layer(&"utility_room"), 2, "3 room_render_layer(utility_room)")
	check_eq(Ids.room_render_layer(&"cellar"), 12, "3 room_render_layer(cellar)")
	check_eq(Ids.room_render_layer(&"attic"), 1, "3 room_render_layer(unknown)")
	check_eq(Ids.render_bit(14), 8192, "3 render_bit(14)")
	check_eq(Ids.render_bit(1), 1, "3 render_bit(1)")
	check_eq(Ids.LAYER_HAZARDS, 64, "3 LAYER_HAZARDS")
	check_eq(GameText.get_text(GameText.DEATH_LINES, &"heard"), "It heard you.", "3 death line")
	check_eq(GameText.get_text(GameText.PROMPTS, &"carry_full"), "Can't carry more", "3 prompt")
	check_eq(GameText.NOTES.size(), 5, "3 five notes")
	check_eq(GameText.TUTORIALS.size(), 11, "3 eleven tutorial texts")
	check_eq(GameText.PROMPTS.size(), 12, "3 twelve prompts")
	check_eq(Balance.HIDE_KIND_DATA.size(), 3, "3 HIDE_KIND_DATA has three kinds")
	check_eq(float(Balance.HIDE_KIND_DATA[&"under_bed"]["eye_height"]), 0.25, "3 under_bed eye")


# 17. The repo gdlintrc.
func _check_gdlintrc() -> void:
	var path: String = ProjectSettings.globalize_path("res://").path_join(GDLINTRC_RELATIVE)
	var text: String = FileAccess.get_file_as_string(path)
	check(text != "", "17 repo gdlintrc is readable at %s" % path)
	var found: bool = false
	for line: String in text.split("\n"):
		if line.strip_edges() == "max-public-methods: 40":
			found = true
	check(found, "17 gdlintrc contains max-public-methods: 40")


# 14. LookSettings.
func _check_look_settings() -> void:
	check(ResourceLoader.exists(LookSettings.PATH), "14 look.tres exists")
	var look: LookSettings = LookSettings.get_default()
	check(look != null, "14 get_default returns a LookSettings")
	check(LookSettings.get_default() == look, "14 get_default caches")
	_check_look_defaults(look, "14 look.tres")
	var fresh: LookSettings = LookSettings.load_or_default("res://assets/look/does_not_exist.tres")
	check(fresh != null and fresh != look, "14 a missing file gives a fresh instance")
	_check_look_defaults(fresh, "14 missing file")


func _check_look_defaults(look: LookSettings, label: String) -> void:
	if look == null:
		return
	var pairs: PackedStringArray = _words(LOOK_DEFAULTS)
	for i: int in range(0, pairs.size(), 2):
		check_eq(look.get(pairs[i]), float(pairs[i + 1]), "%s %s" % [label, pairs[i]])
	check_eq(look.ambient_energy, 0.10, label + " ambient 0.10")
	check(look.background_color.is_equal_approx(Color("050608")), label + " background #050608")
	check_eq(look.camera_fov, 68.0, label + " fov 68")


# 12. Buses of sound.md section 1 and of the manifest.
func _check_buses() -> void:
	var buses: PackedStringArray = EXPECTED_BUSES.split("|")
	check(AudioServer.bus_count >= buses.size(), "12 the 17 layout buses at 0-16, any others after")
	for i: int in mini(buses.size(), AudioServer.bus_count):
		var row: PackedStringArray = _words(buses[i])
		check_eq(AudioServer.get_bus_name(i), row[0], "12 bus %d" % i)
		check_eq(AudioServer.get_bus_send(i), row[1].replace("-", ""), "12 %s send" % row[0])
		check_eq(AudioServer.get_bus_volume_db(i), float(row[2]), "12 %s volume" % row[0])
		var effects: Array[String] = []
		for k: int in AudioServer.get_bus_effect_count(i):
			effects.append(AudioServer.get_bus_effect(i, k).get_class().trim_prefix("AudioEffect"))
		check_eq(",".join(effects) if effects.size() > 0 else "-", row[3], "12 %s fx" % row[0])
	var groups: Array[StringName] = Sfx.call(&"get_groups")
	check(groups.size() > 0, "12 the manifest has groups (%d)" % groups.size())
	var by_name: PackedStringArray = PackedStringArray(groups)
	by_name.sort()
	check(PackedStringArray(groups) == by_name, "12 get_groups sorted by name")
	var direct: Array[StringName] = Sfx.get_groups()  # the native-name clash of tech.md 3.7
	check(direct.size() == groups.size() and groups.all(direct.has), "12 Sfx.get_groups() direct")
	var missing_buses: Dictionary = {}
	for group: StringName in groups:
		for clip: SfxClip in Sfx.get_clips(group):
			if AudioServer.get_bus_index(clip.bus) < 0:
				missing_buses[clip.bus] = true
	check(missing_buses.is_empty(), "12 manifest buses exist (missing %s)" % [missing_buses.keys()])


# 6. Inventory.
func _check_inventory() -> void:
	Inventory.reset()
	check_eq(Inventory.add_item(&"battery"), 1, "6 first battery")
	check_eq(Inventory.add_item(&"battery", 2), 2, "6 second and third battery")
	check(not Inventory.can_add(&"battery"), "6 can_add refuses a fourth battery")
	check_eq(Inventory.add_item(&"battery"), 0, "6 fourth battery refused")
	check_eq(Inventory.count(&"battery"), 3, "6 three spares")
	check_eq(Inventory.add_item(&"ammo", 10), 10, "6 ammo has no cap")
	check_eq(Inventory.add_item(&"key_study"), 1, "6 unique item added")
	check_eq(Inventory.add_item(&"key_study"), 0, "6 unique item refused twice")
	check(Inventory.remove_item(&"ammo", 4), "6 remove ammo")
	check_eq(Inventory.count(&"ammo"), 6, "6 ammo left")
	check(not Inventory.remove_item(&"ammo", 7), "6 cannot remove more than held")
	Inventory.reset()
	for item: StringName in Ids.ITEMS:
		var expected: int = 1 if item == &"flashlight" else 0
		check_eq(Inventory.count(item), expected, "6 after reset: %s" % item)


# 11. Controls.
func _check_controls() -> void:
	Game.go_to_title()
	check(not Controls.enabled, "11 disabled outside playing")
	Controls.enabled = true
	Controls.set_move(Vector2(0.1, 0.0))
	check_eq(Controls.move, Vector2.ZERO, "11 dead zone: 0.1 -> ZERO")
	Controls.set_move(Vector2(0.5, 0.0))
	check_eq(Controls.move, Vector2(1.0, 0.0), "11 0.5 -> unit vector")
	Controls.set_move(Vector2(0.3, 0.4))
	check(Controls.move.is_equal_approx(Vector2(0.6, 0.8)), "11 direction kept, length 1")
	Controls.set_move(Vector2.ZERO)
	Controls.consume_look()
	Controls.add_look(Vector2(10.0, -4.0))
	Controls.add_look(Vector2(5.0, 1.0))
	check_eq(Controls.consume_look(), Vector2(15.0, -3.0), "11 look accumulates")
	check_eq(Controls.consume_look(), Vector2.ZERO, "11 consume_look clears")
	var log: Array[String] = []
	var held_times: Array[float] = []
	var on_pressed: Callable = func(action: StringName) -> void: log.append("pressed:" + action)
	var on_released: Callable = func(action: StringName, held_s: float) -> void:
		log.append("released:" + action)
		held_times.append(held_s)
	var on_cancelled: Callable = func(action: StringName) -> void: log.append("cancelled:" + action)
	var links: Array[Array] = [
		[Controls.action_pressed, on_pressed],
		[Controls.action_released, on_released],
		[Controls.action_cancelled, on_cancelled],
	]
	_link(links, true)
	Controls.press(&"interact")
	Controls.press(&"interact")
	check(Controls.is_held(&"interact"), "11 interact held")
	await wait_s(0.5)
	check_near(Controls.get_held_time(&"interact"), 0.5, 0.02, "11 held time counts")
	Controls.release(&"interact")
	Controls.release(&"interact")
	check_eq(log, ["pressed:interact", "released:interact"], "11 press / release")
	var held_ok: bool = held_times.size() == 1 and absf(held_times[0] - 0.5) <= 0.02
	check(held_ok, "11 action_released carries the held time")
	log.clear()
	Controls.press(&"fire")
	Controls.cancel(&"fire")
	Controls.cancel(&"fire")
	check_eq(log, ["pressed:fire", "cancelled:fire"], "11 cancel: no release")
	log.clear()
	Controls.press(&"sprint")
	Controls.enabled = false
	check_eq(log, ["pressed:sprint", "cancelled:sprint"], "11 disabling cancels held actions")
	log.clear()
	Controls.set_move(Vector2(1.0, 0.0))
	Controls.add_look(Vector2(3.0, 3.0))
	Controls.press(&"interact")
	check_eq(Controls.move, Vector2.ZERO, "11 disabled: move stays ZERO")
	check_eq(Controls.consume_look(), Vector2.ZERO, "11 disabled: look discarded")
	check(not Controls.is_held(&"interact"), "11 disabled: press ignored")
	Controls.press(&"pause")
	check(Controls.is_held(&"pause"), "11 disabled: pause still pressed")
	Controls.release(&"pause")
	check_eq(log, ["pressed:pause", "released:pause"], "11 disabled: only pause gets through")
	Controls.press(&"crouch")
	Controls.press(&"peek")
	Controls.enabled = true
	Controls.press(&"crouch")
	Controls.press(&"peek")
	log.clear()
	Controls.release_all()
	check(not Controls.is_held(&"crouch") and not Controls.is_held(&"peek"), "11 release_all")
	check_eq(log.size(), 2, "11 release_all emits one release per held action")
	_link(links, false)
	Controls.enabled = Game.state == Ids.STATE_PLAYING


# 4. Game flow.
func _check_game_flow() -> void:
	var events: Array[String] = []
	var on_title: Callable = func() -> void: events.append("title_requested")
	var on_run: Callable = func() -> void: events.append("run_requested")
	var on_started: Callable = func() -> void: events.append("run_started")
	var on_died: Callable = func(cause: StringName) -> void: events.append("died:" + cause)
	var on_escaped: Callable = func(_t: float) -> void: events.append("escaped")
	var links: Array[Array] = [[Game.title_requested, on_title], [Game.run_requested, on_run]]
	links.append_array([[Game.run_started, on_started], [Game.player_died, on_died]])
	links.append([Game.player_escaped, on_escaped])
	_link(links, true)
	Game.go_to_title()
	check_eq(Game.state, Ids.STATE_TITLE, "4 title")
	Game.start_run()
	check_eq(Game.state, Ids.STATE_TITLE, "4 start_run keeps the state until begin_play")
	Game.begin_play()
	check_eq(Game.state, Ids.STATE_PLAYING, "4 begin_play -> playing")
	check(Controls.enabled, "4 Controls enabled in playing")
	check_eq(Game.current_objective, &"obj_start", "4 obj_start shown")
	check_eq(events, ["title_requested", "run_requested", "run_started"], "4 title / start signals")
	await wait_s(0.5)
	check_near(Game.run_time_s, 0.5, 0.02, "4 clock runs in playing")
	Game.open_note(&"note_02")
	check_eq(Game.state, Ids.STATE_READING, "4 open_note -> reading")
	check(get_tree().paused, "4 reading pauses the tree")
	check(Inventory.has_item(&"note_02"), "4 the note is in the inventory")
	check(not Controls.enabled, "4 Controls disabled while reading")
	var clock: float = Game.run_time_s
	await wait_frames(10)
	check_eq(Game.run_time_s, clock, "4 clock stops while reading")
	Game.close_note()
	check_eq(Game.state, Ids.STATE_PLAYING, "4 close_note -> playing")
	check(not get_tree().paused, "4 close_note unpauses")
	check_eq(Game.current_objective, &"obj_chain", "4 note_02 closed -> obj_chain")
	Game.pause()
	check_eq(Game.state, Ids.STATE_PAUSED, "4 pause")
	check(get_tree().paused, "4 pause pauses the tree")
	Game.resume()
	check_eq(Game.state, Ids.STATE_PLAYING, "4 resume")
	check(not get_tree().paused, "4 resume unpauses")
	Game.set_flag(&"bank_smashed")
	Inventory.add_item(&"key_study")
	await wait_frames(5)
	Game.kill_player(&"heard")
	check_eq(Game.state, Ids.STATE_DEAD, "4 kill_player -> dead")
	check_eq(Game.death_cause, &"heard", "4 death cause")
	check(events.has("died:heard"), "4 player_died emitted")
	check(not get_tree().paused, "4 tree stays unpaused when dead")
	Game.start_run()
	check_eq(Game.get_flag(&"bank_smashed"), false, "4 start_run clears flags")
	check_eq(Game.get_flag(&"boards_left"), 3, "4 start_run sets boards_left 3")
	check(not Inventory.has_item(&"key_study"), "4 start_run removes items")
	check(Inventory.has_item(&"flashlight"), "4 start_run gives the flashlight")
	check_eq(Game.run_time_s, 0.0, "4 start_run resets the clock")
	check_eq(Game.menace, 0, "4 start_run resets menace")
	Game.begin_play()
	Game.escape()
	check_eq(Game.state, Ids.STATE_ESCAPED, "4 escape -> escaped")
	check(events.has("escaped"), "4 player_escaped emitted")
	Game.kill_player(&"heard")
	check_eq(Game.state, Ids.STATE_ESCAPED, "4 no death after the escape")
	_link(links, false)
	begin_test_run()


# 5. Menace.
func _check_menace() -> void:
	begin_test_run()
	check_eq(Game.menace, 0, "5 menace 0 at start")
	Game.set_menace(1)
	check_eq(Game.menace, 1, "5 set_menace(1)")
	Inventory.add_item(&"crowbar")
	check_eq(Game.menace, 2, "5 crowbar -> menace 2")
	check_eq(Game.get_flag(&"has_crowbar"), true, "5 has_crowbar flag")
	check_eq(Game.current_objective, &"obj_need_key", "5 crowbar only -> obj_need_key")
	Game.set_flag(&"boards_left", 2)
	check_eq(Game.menace, 3, "5 boards_left 2 -> menace 3")
	Game.set_menace(1)
	check_eq(Game.menace, 3, "5 menace never drops")
	Inventory.add_item(&"key_front_door")
	check_eq(Game.current_objective, &"obj_exit", "5 both items -> obj_exit")
	begin_test_run()
	Inventory.add_item(&"key_front_door")
	check_eq(Game.menace, 2, "5 key_front_door -> menace 2")
	check_eq(Game.current_objective, &"obj_need_crowbar", "5 key only -> obj_need_crowbar")
	begin_test_run()


# 7. Noise formula.
func _check_noise() -> void:
	begin_test_run()
	var room_a: RoomVolume = _add_room(&"study", Vector3(0.0, 1.0, 0.0), Vector3(20.0, 2.0, 20.0))
	var room_b: RoomVolume = _add_room(&"bathroom", Vector3(25, 0, 0), Vector3(20, 6, 20))
	await wait_frames(1)
	var heard: Array[NoiseEvent] = []
	var on_noise: Callable = func(event: NoiseEvent) -> void: heard.append(event)
	NoiseBus.noise_emitted.connect(on_noise)
	var source: Vector3 = Vector3(0.0, 0.5, 0.0)
	var event: NoiseEvent = NoiseBus.emit_noise(source, 0.30, self, &"test_tag")
	check(event != null and heard.size() == 1, "7 a 0.30 noise is emitted")
	if event != null:
		check_eq(event.room_id, &"study", "7 event room")
		check_eq(event.floor_level, 0, "7 event floor")
		check_eq(event.tag, &"test_tag", "7 event tag")
		check(event.source == self, "7 event source")
		check(not event.house_wide, "7 0.30 is not house-wide")
		var same: Vector3 = Vector3(4.5, 0.5, 0.0)
		check_near(NoiseBus.hearing_radius(event, same, 1.0), 9.0, 0.0001, "7 same room radius 9.0")
		check_near(NoiseBus.perceived(event, same, 1.0), 0.5, 0.0001, "7 perceived 0.5 at 4.5 m")
		var other: Vector3 = Vector3(20.0, 0.5, 0.0)
		check_near(NoiseBus.hearing_radius(event, other, 1.0), 7.2, 0.0001, "7 other room 7.2")
		var below: Vector3 = Vector3(20.0, -2.0, 0.0)
		check_near(NoiseBus.hearing_radius(event, below, 1.0), 4.5, 0.0001, "7 other floor 4.5")
		check_near(NoiseBus.hearing_radius(event, same, 1.3), 11.7, 0.0001, "7 hearing multiplier")
		check_eq(NoiseBus.perceived(event, Vector3(15, 0.5, 0), 1.0), 0.0, "7 beyond radius")
	NoiseBus.set_mask(0.5, 1.0)
	var masked: NoiseEvent = NoiseBus.emit_noise(source, 0.30)
	check(masked != null and is_equal_approx(masked.mask, 0.5), "7 the mask is stored on the event")
	if masked != null:
		var masked_r: float = NoiseBus.hearing_radius(masked, Vector3(4.5, 0.5, 0), 1.0)
		check_near(masked_r, 4.5, 0.0001, "7 mask 0.5 halves it")
	var loud: NoiseEvent = NoiseBus.emit_noise(source, 0.85)
	check(loud != null and loud.house_wide and loud.mask == 1.0, "7 0.85 house-wide, unmasked")
	if loud != null:
		check_eq(NoiseBus.perceived(loud, Vector3(50, 0.5, 0), 1.0), 1.0, "7 0.85 heard at 50 m")
	await wait_s(1.1)
	check_eq(NoiseBus.mask, 1.0, "7 mask restored after its duration")
	var count_before: int = heard.size()
	check(NoiseBus.emit_noise(source, 0.0) == null, "7 loudness 0 returns null")
	check_eq(heard.size(), count_before, "7 loudness 0 emits nothing")
	Game.pause()
	check(NoiseBus.emit_noise(source, 0.5) == null, "7 no event while paused")
	Game.resume()
	Game.go_to_title()
	check(NoiseBus.emit_noise(source, 0.5) == null, "7 no event on the title screen")
	check_eq(heard.size(), count_before, "7 no event outside playing")
	begin_test_run()
	NoiseBus.emit_noise(source, 0.2, null, &"one")
	NoiseBus.emit_noise(source, 0.2, null, &"two")
	var recent: Array[NoiseEvent] = NoiseBus.get_recent(5.0)
	check(recent.size() == 2 and recent[0].tag == &"two", "7 get_recent is newest first")
	NoiseBus.noise_emitted.disconnect(on_noise)
	room_a.queue_free()
	room_b.queue_free()
	await wait_frames(1)


# 8. Sfx without a backend, then with a stand-in that names a fallback.
func _check_sfx() -> void:
	begin_test_run()
	var real_backend: SfxBackend = Sfx.get_backend()
	Sfx.set_backend(null)
	check(not Sfx.has_backend(), "8 no backend")
	var played: Array[Dictionary] = []
	var on_played: Callable = func(group: StringName, c: SfxClip, at: Vector3, l: float) -> void:
		played.append({"group": group, "clip": c, "position": at, "loudness": l})
	var heard: Array[NoiseEvent] = []
	var on_noise: Callable = func(event: NoiseEvent) -> void: heard.append(event)
	Sfx.sound_played.connect(on_played)
	NoiseBus.noise_emitted.connect(on_noise)
	for i: int in 3:
		Sfx.register_clip(_make_clip(StringName("test_three_%d" % i), &"test_three", false, 0.30))
	check_eq(Sfx.get_clips(&"test_three").size(), 3, "8 registered group of 3")
	var picks: Array[SfxClip] = []
	for i: int in 30:
		check_eq(Sfx.play(&"test_three", Vector3(1.0, 0.0, 0.0)), -1, "8 no backend returns -1")
		picks.append(played[played.size() - 1]["clip"] as SfxClip)
	var repeats: int = 0
	for i: int in range(1, picks.size()):
		if picks[i] == picks[i - 1]:
			repeats += 1
	check_eq(repeats, 0, "8 30 picks never repeat back to back")
	var first_bag: Dictionary = {}
	for i: int in 3:
		first_bag[picks[i]] = true
	check_eq(first_bag.size(), 3, "8 a bag plays every clip once")
	played.clear()
	var handle: int = Sfx.play_noise(&"test_three", Vector3(2.0, 0.0, 0.0), self)
	check_eq(handle, -1, "8 play_noise without a backend returns -1")
	check(played.size() == 1 and played[0]["clip"] != null, "8 play_noise emits sound_played")
	check(_one_noise(heard, 0.30), "8 noise event with the clip's loudness")
	check(heard.size() == 1 and heard[0].tag == &"test_three", "8 noise tag")
	check(heard.size() == 1 and heard[0].source == self, "8 noise source")
	check(played.size() == 1 and is_equal_approx(played[0]["loudness"], 0.30), "8 played loudness")
	heard.clear()
	Sfx.play_noise(&"test_three", Vector3(2.0, 0.0, 0.0), self, 0.7)
	check(heard.size() == 1 and is_equal_approx(heard[0].loudness, 0.7), "8 explicit loudness wins")
	played.clear()
	heard.clear()
	check_eq(Sfx.play(&"no_such_group_xyz"), -1, "8 unknown group returns -1")
	check_eq(Sfx.play_noise(&"no_such_group_xyz", Vector3.ZERO), -1, "8 unknown play_noise -1")
	check(played.is_empty() and heard.is_empty(), "8 unknown group: no sound_played, no noise")
	Sfx.play_noise(&"no_such_group_xyz", Vector3.ZERO, null, 0.4)
	check(_one_noise(heard, 0.4), "8 unknown group noise with explicit loudness")
	Sfx.register_clip(_make_clip(&"test_mixed_cut", &"test_mixed", true, 0.1))
	Sfx.register_clip(_make_clip(&"test_mixed_ok", &"test_mixed", false, 0.1))
	played.clear()
	for i: int in 10:
		Sfx.play(&"test_mixed")
	var only_ok: bool = played.size() == 10
	for row: Dictionary in played:
		var picked: SfxClip = row["clip"] as SfxClip
		only_ok = only_ok and picked != null and picked.id == &"test_mixed_ok"
	check(only_ok, "8 a missing clip is never picked")
	check(Sfx.is_playable(&"test_mixed"), "8 is_playable with one clip left")
	Sfx.register_clip(_make_clip(&"test_cut_1", &"test_cut", true, 0.2))
	Sfx.register_clip(_make_clip(&"test_cut_2", &"test_cut", true, 0.2))
	check(not Sfx.is_playable(&"test_cut"), "8 all clips missing, no fallback: not playable")
	played.clear()
	heard.clear()
	check_eq(Sfx.play_noise(&"test_cut", Vector3(3.0, 0.0, 0.0)), -1, "8 all missing returns -1")
	check(played.size() == 1 and played[0]["clip"] == null, "8 all missing: null clip played")
	check(_one_noise(heard, 0.2), "8 all missing: noise event still emitted")
	var fake: FakeBackend = FakeBackend.new()
	fake.fallbacks = {
		&"test_cut": {"group": &"test_three", "volume_db": -6.0, "pitch": 0.5},
		&"test_only_fallback": {"group": &"test_three", "volume_db": 0.0, "pitch": 1.0},
	}
	Sfx.set_backend(fake)
	check(Sfx.has_backend() and Sfx.get_backend() == fake, "8 stand-in backend attached")
	check(Sfx.is_playable(&"test_cut"), "8 all missing with a fallback: playable")
	check(Sfx.is_playable(&"test_only_fallback"), "8 fallback-only group playable")
	played.clear()
	heard.clear()
	var fallback_handle: int = Sfx.play_noise(&"test_cut", Vector3(3.0, 0.0, 0.0), self)
	check(fallback_handle > 0, "8 the fallback plays through the backend")
	var fallback_clip: SfxClip = played[0]["clip"] as SfxClip if played.size() == 1 else null
	check(fallback_clip != null and fallback_clip.group == &"test_three", "8 fallback clip plays")
	check(played.size() == 1 and played[0]["group"] == &"test_cut", "8 played names the group")
	check(heard.size() == 1 and heard[0].tag == &"test_cut", "8 noise tag = group")
	check(_one_noise(heard, 0.2), "8 the noise loudness is the group's own")
	if fake.started.size() == 1 and fallback_clip != null:
		var row: Dictionary = fake.started[0]
		var want_db: float = fallback_clip.volume_db - 6.0
		check_near(row["volume_db"], want_db, 0.001, "8 fallback volume_db added")
		var pitch: float = float(row["pitch"])
		check(pitch >= 0.449 and pitch <= 0.551, "8 fallback pitch multiplied in")
	else:
		check(false, "8 the backend was asked to start one voice")
	Sfx.register_clip(_make_clip(&"test_2d", &"test_2d", false, 0.0, false))
	fake.started.clear()
	Sfx.play(&"test_2d", Vector3(5.0, 0.0, 0.0), 3.0)
	var started: Array[Dictionary] = fake.started
	check(started.size() == 1 and not Vector3(started[0]["position"]).is_finite(), "8 2D: no pos")
	check(started.size() == 1 and is_equal_approx(started[0]["volume_db"], -7.0), "8 vol + offset")
	fake.started.clear()
	Sfx.play(&"test_three", Vector3(5.0, 0.0, 0.0))
	check(started.size() == 1 and started[0]["position"] == Vector3(5, 0, 0), "8 3D: positional")
	Sfx.set_backend(null)
	fake.free()
	Sfx.set_backend(real_backend)
	Sfx.sound_played.disconnect(on_played)
	NoiseBus.noise_emitted.disconnect(on_noise)
	await wait_frames(1)


# 9. Level: rooms, floors, graph, acoustics, tracked room.
func _check_level() -> void:
	begin_test_run()
	# Registered out of order on purpose: room_at must still try Ids.ROOMS order.
	var kitchen: RoomVolume = _add_room(&"kitchen", Vector3(4.0, 1.3, 0.0), Vector3(4.0, 2.6, 4.0))
	var utility: RoomVolume = _add_room(&"utility_room", Vector3(0, 1.3, 0), Vector3(4, 2.6, 4))
	var cellar: RoomVolume = _add_room(&"cellar", Vector3(4.0, -2.0, 5.0), Vector3(4.0, 1.4, 6.0))
	var door: DoorBase = DoorBase.new()
	door.name = "door_test"
	door.instance_id = &"door_test"
	door.interactable_type = &"door"
	door.room_a = &"utility_room"
	door.room_b = &"kitchen"
	door.initial_state = "locked"
	door.position = Vector3(2.0, 0.0, 0.0)
	_fixture.add_child(door)
	var opening: RoomOpening = RoomOpening.new()
	opening.room_a = &"kitchen"
	opening.room_b = &"cellar"
	_fixture.add_child(opening)
	var light: LightBase = LightBase.new()
	light.instance_id = &"light_test"
	light.room_id = &"kitchen"
	light.initial_state = "on"
	_fixture.add_child(light)
	var marker: Marker3D = Marker3D.new()
	marker.name = "patrol_test_1"
	var marker_b: Marker3D = Marker3D.new()
	marker_b.name = "patrol_test_2"
	for point: Marker3D in [marker_b, marker]:
		_fixture.add_child(point)
		Level.register_point(point)
	await wait_frames(1)
	check_eq(Level.room_at(Vector3(0.0, 1.0, 0.0)), &"utility_room", "9 room_at utility_room")
	check_eq(Level.room_at(Vector3(4.0, 1.0, 0.0)), &"kitchen", "9 room_at kitchen")
	check_eq(Level.room_at(Vector3(4.0, -2.0, 5.0)), &"cellar", "9 room_at cellar")
	check_eq(Level.room_at(Vector3(2, 1, 0)), &"utility_room", "9 shared face -> earlier room")
	check_eq(Level.room_at(Vector3(4.0, 1.0, 2.5)), &"kitchen", "9 just outside -> nearest")
	check_eq(Level.room_at(Vector3(50.0, 1.0, 0.0)), &"", "9 nowhere -> empty")
	check_eq(Level.floor_at(Vector3(0.0, 0.0, 0.0)), 0, "9 floor_at ground")
	check_eq(Level.floor_at(Vector3(0.0, -1.3, 0.0)), 0, "9 floor_at at the split")
	check_eq(Level.floor_at(Vector3(0.0, -2.0, 0.0)), -1, "9 floor_at cellar")
	check(Level.get_room(&"kitchen") == kitchen, "9 get_room")
	check_eq(Level.get_rooms().size(), 3, "9 get_rooms")
	check(Level.get_by_id(&"door_test") == door, "9 get_by_id door")
	check(Level.get_doors().has(door), "9 get_doors")
	check(Level.get_point(&"patrol_test_1") == marker, "9 get_point")
	check_eq(Level.get_points("patrol_test"), [marker, marker_b], "9 get_points sorted by id")
	var adjacent: Array[StringName] = Level.get_adjacent_rooms(&"kitchen")
	var adjacency_ok: bool = adjacent.has(&"utility_room") and adjacent.has(&"cellar")
	check(adjacency_ok and adjacent.size() == 2, "9 adjacency of kitchen")
	check(not Level.can_stalker_reach(&"utility_room", &"cellar"), "9 locked door blocks")
	check(Level.can_stalker_reach(&"kitchen", &"cellar"), "9 an opening always passes")
	var changes: Array[StringName] = []
	var on_door: Callable = func(changed_door: DoorBase, state: StringName) -> void:
		if changed_door == door:
			changes.append(state)
	Level.door_state_changed.connect(on_door)
	door.set_state(&"closed")
	check_eq(changes, [&"closed"], "9 door_state_changed")
	check(Level.can_stalker_reach(&"utility_room", &"cellar"), "9 closed door: reachable")
	var acoustic: Dictionary = Level.Acoustic
	var in_utility: Vector3 = Vector3(0.0, 1.0, 0.0)
	var in_kitchen: Vector3 = Vector3(4.0, 1.0, 0.0)
	var in_cellar: Vector3 = Vector3(4.0, -2.0, 5.0)
	check_eq(Level.get_acoustic(in_utility, in_utility), acoustic.SAME_ROOM, "9 SAME_ROOM")
	check_eq(Level.get_acoustic(in_utility, in_kitchen), acoustic.BLOCKED, "9 closed door: BLOCKED")
	door.force_open(null)
	check_eq(door.get_state(), &"open", "9 force_open opens")
	check_eq(Level.get_acoustic(in_utility, in_kitchen), acoustic.OPEN_PATH, "9 open door")
	check_eq(Level.get_acoustic(in_utility, in_cellar), acoustic.OTHER_FLOOR, "9 OTHER_FLOOR")
	check_eq(Level.get_acoustic(in_kitchen, in_cellar), acoustic.OPEN_PATH, "9 stairwell")
	check_eq(Level.get_acoustic(in_utility, Vector3(60, 1, 0)), acoustic.SAME_ROOM, "9 unknown")
	door.break_open()
	check(door.is_passable() and not door.blocks_sound(), "9 broken door passes")
	check_eq(door.get_other_room(&"kitchen"), &"utility_room", "9 get_other_room")
	check(door.get_doorway_normal().is_equal_approx(Vector3.FORWARD), "9 doorway normal a -> b")
	Level.door_state_changed.disconnect(on_door)
	check(Level.is_room_lit(&"kitchen"), "9 is_room_lit with the light on")
	check_eq(light.get_brightness(), 1.0, "9 light brightness 1")
	light.dip(0.8, 0.15)
	check_eq(light.get_brightness(), 0.8, "9 dip")
	await wait_s(0.2)
	check_eq(light.get_brightness(), 1.0, "9 dip over")
	light.switch_to(false)
	check(not Level.is_room_lit(&"kitchen"), "9 is_room_lit off")
	light.switch_to(true)
	light.start_dying(0.2)
	check(light.is_dying(), "9 light dying")
	await wait_s(0.3)
	check_eq(light.get_state(), &"burst", "9 dying ends in burst")
	light.switch_to(true)
	check_eq(light.get_state(), &"burst", "9 a burst light cannot be switched on")
	var tracked: Node3D = Node3D.new()
	_fixture.add_child(tracked)
	tracked.global_position = in_utility
	var room_changes: Array[StringName] = []
	var on_room: Callable = func(room_id: StringName, _previous: StringName) -> void:
		room_changes.append(room_id)
	Level.player_room_changed.connect(on_room)
	Level.set_tracked(tracked)
	await wait_s(0.35)
	check_eq(Level.player_room, &"utility_room", "9 player_room follows the tracked node")
	tracked.global_position = Vector3(40.0, 1.0, 0.0)
	await wait_s(0.35)
	check_eq(Level.player_room, &"utility_room", "9 player_room kept while in no room")
	tracked.global_position = in_kitchen
	await wait_frames(1)
	check_eq(Level.player_room, &"utility_room", "9 one sample is not enough to change")
	await wait_s(0.35)
	check_eq(Level.player_room, &"kitchen", "9 player_room changes after two samples")
	check_eq(room_changes, [&"utility_room", &"kitchen"], "9 player_room_changed")
	Level.player_room_changed.disconnect(on_room)
	Level.set_tracked(null)
	for node: Node in [kitchen, utility, cellar, door, opening, light, marker, marker_b, tracked]:
		node.queue_free()
	await wait_frames(1)
	check(Level.get_by_id(&"door_test") == null, "9 freed nodes unregister")
	check_eq(Level.get_rooms().size(), 0, "9 rooms unregister")


# 10. SurfaceProbe, hazards, find_for, the dark zone.
func _check_probe() -> void:
	begin_test_run()
	var origin: Vector3 = Vector3(100.0, 0.0, 0.0)
	var floor_body: FloorSurface = FloorSurface.new()
	floor_body.surface_id = "tile"
	_add_box_shape(floor_body, Vector3(6.0, 0.2, 6.0))
	_fixture.add_child(floor_body)
	floor_body.global_position = origin + Vector3(0.0, -0.1, 0.0)
	var rug: FloorSurface = FloorSurface.new()
	rug.surface_id = "carpet"
	_add_box_shape(rug, Vector3(1.0, 0.02, 1.0))
	_fixture.add_child(rug)
	rug.global_position = origin + Vector3(0.0, 0.01, 2.0)
	var at_debris: Vector3 = origin + Vector3(1.5, 0.5, 0)
	var debris: HazardZone = _add_zone("debris_patch", at_debris, false, &"s2_burst")
	var visual: Node3D = Node3D.new()
	visual.name = "Visual"
	debris.add_child(visual)
	debris.visual_path = ^"Visual"
	debris.set_active(true)
	debris.set_active(false)
	var creaky: HazardZone = _add_zone("creaky_board", origin + Vector3(-1.5, 0.5, 0.0), true, &"")
	var dark: HazardZone = _add_zone("dark_zone", origin + Vector3(0.0, 0.5, -2.0), true, &"")
	await wait_frames(2)
	var space: PhysicsDirectSpaceState3D = _fixture.get_world_3d().direct_space_state
	var hit: SurfaceProbe.Hit = SurfaceProbe.probe(space, origin)
	check(hit.on_floor, "10 probe finds the floor")
	check_eq(hit.surface_id, &"tile", "10 probe returns tile on a tile FloorSurface")
	check_near(hit.floor_y, 0.0, 0.001, "10 probe floor_y")
	check_eq(_surface(space, origin + Vector3(0, 0, 2)), &"carpet", "10 a rug wins")
	check_eq(_surface(space, origin + Vector3(1.5, 0, 0)), &"tile", "10 inactive debris ignored")
	check(not visual.visible, "10 visual hidden while inactive")
	Game.cue(&"s2_burst")
	check(debris.active and visual.visible, "10 activate_on_cue and visual_path")
	await wait_frames(1)
	check_eq(_surface(space, origin + Vector3(1.5, 0, 0)), &"debris", "10 active debris -> debris")
	var creaky_hit: SurfaceProbe.Hit = SurfaceProbe.probe(space, origin + Vector3(-1.5, 0.0, 0.0))
	check(creaky_hit.hazard == creaky, "10 probe reports the creaky board")
	check_eq(creaky_hit.hazard_type, &"creaky_board", "10 probe hazard type")
	var on_board: Vector3 = origin + Vector3(-1.5, 0.0, 0.0)
	check(SurfaceProbe.creaky_at(space, on_board) == creaky, "10 creaky_at inside")
	check(SurfaceProbe.creaky_at(space, origin) == null, "10 creaky_at outside -> null")
	creaky.set_active(false)
	check(SurfaceProbe.creaky_at(space, on_board) == null, "10 creaky_at inactive -> null")
	check(not SurfaceProbe.probe(space, origin + Vector3(0, 0, 30)).on_floor, "10 no floor")
	check(creaky.contains_point(origin + Vector3(-1.5, 0.2, 0.0)), "10 HazardZone.contains_point")
	check(Level.get_hazards(&"creaky_board").has(creaky), "10 hazards register with Level")
	# find_for: Interactable > StaticBody3D > CollisionShape3D.
	var item: Interactable = Interactable.new()
	item.instance_id = &"find_test"
	var body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = _add_box_shape(body, Vector3(0.2, 0.2, 0.2))
	item.add_child(body)
	_fixture.add_child(item)
	check(Interactable.find_for(shape) == item, "10 find_for resolves a nested collider")
	check(Interactable.find_for(floor_body) == null, "10 find_for of a non-interactable -> null")
	check(Level.get_by_id(&"find_test") == item, "10 an Interactable registers by instance_id")
	await _check_hold_and_player(item, dark, origin)
	for node: Node in [floor_body, rug, debris, creaky, dark, item]:
		node.queue_free()
	await wait_frames(1)


func _check_hold_and_player(item: Interactable, _dark: HazardZone, origin: Vector3) -> void:
	var player: PlayerBase = PlayerBase.new()
	var capsule: CollisionShape3D = CollisionShape3D.new()
	capsule.shape = CapsuleShape3D.new()
	player.add_child(capsule)
	player.collision_layer = Ids.LAYER_PLAYER
	_fixture.add_child(player)
	player.global_position = origin + Vector3(0.0, 0.0, 10.0)
	check(Game.player == player, "10 PlayerBase registers with Game")
	var finished: Array[int] = [0]
	var on_progress: Callable = func(ratio: float) -> void:
		if ratio >= 1.0:
			finished[0] += 1
	item.hold_progressed.connect(on_progress)
	item.hold_begin(player)
	item.hold_tick(player, 0.5)
	check_near(item.get_hold_progress(), 0.5, 0.001, "10 hold_tick advances by delta / duration")
	item.hold_end(player)
	check_eq(item.get_hold_progress(), 0.0, "10 hold_end resets progress")
	item.keep_hold_progress = true
	item.hold_begin(player)
	item.hold_tick(player, 0.25)
	item.hold_end(player)
	item.hold_begin(player)
	check_near(item.get_hold_progress(), 0.25, 0.001, "10 keep_hold_progress keeps it")
	item.hold_tick(player, 1.0)
	check_eq(finished[0], 1, "10 the hold finishes once at 1.0")
	item.hold_progressed.disconnect(on_progress)
	var spot: HidingSpotBase = HidingSpotBase.new()
	spot.kind = "under_bed"
	_fixture.add_child(spot)
	spot.global_position = origin + Vector3(3.0, 0.0, 10.0)
	var view_at: Vector3 = spot.get_view_transform().origin
	check(view_at.is_equal_approx(origin + Vector3(3, 0.25, 10.5)), "10 default view anchor")
	check(spot.get_exit_position().is_equal_approx(origin + Vector3(3, 0, 9.5)), "10 default exit")
	player.enter_hiding(spot)
	check(player.is_hiding() and spot.get_occupant() == player, "10 enter_hiding is instant")
	check_eq(player.get_movement_state(), &"hiding", "10 movement state hiding")
	player.exit_hiding()
	check(not player.is_hiding() and not spot.is_occupied(), "10 exit_hiding")
	var torn: Array[int] = [0]
	spot.torn_open.connect(func() -> void: torn[0] += 1)
	spot.tear_open()
	await wait_s(Balance.TEAR_RIP_S + 0.05)
	check_eq(torn[0], 1, "10 torn_open after TEAR_RIP_S")
	var dark_changes: Array[bool] = []
	player.dark_zone_changed.connect(func(inside: bool) -> void: dark_changes.append(inside))
	player.global_position = origin + Vector3(0.0, 0.0, -2.0)
	await wait_frames(3)
	check(player.is_in_dark_zone(), "10 dark_zone body_entered -> set_in_dark_zone(true)")
	player.global_position = origin + Vector3(0.0, 0.0, 10.0)
	await wait_frames(3)
	check(not player.is_in_dark_zone(), "10 dark_zone body_exited -> set_in_dark_zone(false)")
	check_eq(dark_changes, [true, false], "10 dark_zone_changed")
	player.queue_free()
	spot.queue_free()
	await wait_frames(1)
	check(Game.player == null, "10 PlayerBase unregisters")


# 15. SfxEmitter3D and FxBurst.
func _check_emitter_and_fx() -> void:
	begin_test_run()
	var loop_clip: SfxClip = _make_clip(&"test_loop_1", &"test_loop", false, 0.0)
	loop_clip.loop = true
	Sfx.register_clip(loop_clip)
	Sfx.register_clip(_make_clip(&"test_tick_1", &"test_tick", false, 0.0))
	var counts: Dictionary = {&"test_loop": 0, &"test_tick": 0}
	var on_played: Callable = func(group: StringName, _c: SfxClip, _p: Vector3, _l: float) -> void:
		if counts.has(group):
			counts[group] = int(counts[group]) + 1
	Sfx.sound_played.connect(on_played)
	var emitter: SfxEmitter3D = SfxEmitter3D.new()
	emitter.sfx_group = &"test_loop"
	emitter.autostart = false
	emitter.stop_on_cue = &"s2_started"
	emitter.resume_on_cue = &"s2_emerged"
	_fixture.add_child(emitter)
	check(emitter.is_in_group(&"sfx_emitters"), "15 emitter is in group sfx_emitters")
	check(not emitter.is_running(), "15 autostart false: not running")
	emitter.start()
	check(emitter.is_running(), "15 start")
	check_eq(int(counts[&"test_loop"]), 1, "15 the loop is asked for once")
	emitter.stop()
	check(not emitter.is_running(), "15 stop")
	emitter.start()
	Game.cue(&"s2_started")
	check(not emitter.is_running(), "15 stops on its stop_on_cue")
	Game.cue(&"s2_emerged")
	check(emitter.is_running(), "15 resumes on its resume_on_cue")
	var ticker: SfxEmitter3D = SfxEmitter3D.new()
	ticker.sfx_group = &"test_tick"
	ticker.mode = "interval"
	ticker.interval_min_s = 0.1
	ticker.interval_max_s = 0.2
	_fixture.add_child(ticker)
	check(ticker.is_running(), "15 autostart")
	await wait_s(1.0)
	check(int(counts[&"test_tick"]) >= 4, "15 interval plays (%d in 1 s)" % counts[&"test_tick"])
	Game.escape()
	check(not emitter.is_running() and not ticker.is_running(), "15 stop on player_escaped")
	counts[&"test_loop"] = 0
	counts[&"test_tick"] = 0
	await wait_s(1.0)
	check(counts[&"test_loop"] == 0 and counts[&"test_tick"] == 0, "15 silent after escape")
	Sfx.sound_played.disconnect(on_played)
	emitter.queue_free()
	ticker.queue_free()
	var burst: FxBurst = FxBurst.new()
	burst.one_shot = true
	burst.amount = 4
	_fixture.add_child(burst)
	check(not burst.emitting, "15 a one-shot FxBurst starts idle")
	check_eq(burst.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "15 no shadow")
	check_eq(burst.layers, 1, "15 FxBurst on render layer 1")
	var point: Vector3 = Vector3(1.0, 2.0, 3.0)
	burst.play_at(point)
	check(burst.global_position.is_equal_approx(point), "15 play_at moves the node")
	check(burst.emitting, "15 play_at sets emitting")
	burst.queue_free()
	begin_test_run()
	await wait_frames(1)


# 13. Main sizing and shader globals (last: Main runs the title flow).
func _check_main_sizing() -> void:
	check(ResourceLoader.exists(MAIN_SCENE), "13 main.tscn exists")
	if not ResourceLoader.exists(MAIN_SCENE):
		return
	var main: Main = (load(MAIN_SCENE) as PackedScene).instantiate() as Main
	add_child(main)
	await wait_frames(2)
	var cases: Array[Array] = [
		[Vector2i(1920, 1080), 3, Vector2i(640, 360)],
		[Vector2i(2532, 1170), 3, Vector2i(844, 390)],
		[Vector2i(2360, 1640), 5, Vector2i(472, 328)],
	]
	for row: Array in cases:
		get_window().size = row[0]
		await wait_frames(1)
		main.apply_look()
		check_eq(main.get_pixel_scale(), row[1], "13 pixel scale at %s" % row[0])
		check_eq(main.get_world_viewport().size, row[2], "13 WorldViewport size at %s" % row[0])
		var view: SubViewportContainer = main.get_node(^"WorldView") as SubViewportContainer
		var to_device: float = float(row[0].x) / get_viewport().get_visible_rect().size.x
		var device_width: float = view.size.x * view.scale.x * to_device
		var want_width: float = main.get_world_viewport().size.x * row[1]
		check_near(device_width, want_width, 0.01, "13 whole device pixels at %s" % row[0])
	get_window().size = Vector2i(1920, 1080)
	await wait_frames(1)
	main.apply_look()
	var look: LookSettings = LookSettings.get_default()
	var globals: Dictionary = main._last_globals
	check_eq(globals.get(&"psx_snap_rows"), look.snap_rows, "13 psx_snap_rows")
	check_eq(globals.get(&"psx_affine_amount"), look.affine_amount, "13 psx_affine_amount")
	var readback: Variant = RenderingServer.global_shader_parameter_get(&"psx_snap_rows")
	if readback != null:
		check_eq(readback, look.snap_rows, "13 RenderingServer psx_snap_rows")
	var project_global: Dictionary = ProjectSettings.get_setting("shader_globals/psx_snap_rows", {})
	check_eq(project_global.get("value"), 180.0, "13 project global psx_snap_rows")
	var viewport: SubViewport = main.get_world_viewport()
	check(not viewport.own_world_3d, "13 WorldViewport shares the World3D")
	check(viewport.audio_listener_enable_3d, "13 WorldViewport has the 3D listener")
	check_eq(viewport.positional_shadow_atlas_size, 1024, "13 WorldViewport shadow atlas 1024")
	check_eq(viewport.render_target_update_mode, SubViewport.UPDATE_ALWAYS, "13 always updates")
	check(main.get_node(^"WorldView").is_in_group(&"world_view"), "13 WorldView group")
	var nearest: int = CanvasItem.TEXTURE_FILTER_NEAREST
	check_eq(main.get_node(^"WorldView").texture_filter, nearest, "13 nearest filter")
	await wait_s(0.5)
	check_eq(Game.state, Ids.STATE_TITLE, "13 Main boots to the title")
	main.queue_free()
	await wait_frames(1)


func _words(text: String) -> PackedStringArray:
	return text.split(" ", false)


func _link(links: Array[Array], on: bool) -> void:
	for pair: Array in links:
		var sig: Signal = pair[0]
		if on:
			sig.connect(pair[1])
		else:
			sig.disconnect(pair[1])


func _one_noise(heard: Array[NoiseEvent], loudness: float) -> bool:
	return heard.size() == 1 and is_equal_approx(heard[0].loudness, loudness)


func _surface(space: PhysicsDirectSpaceState3D, point: Vector3) -> StringName:
	return SurfaceProbe.probe(space, point).surface_id


func _make_clip(
	id: StringName, group: StringName, missing: bool, loudness: float, spatial: bool = true
) -> SfxClip:
	var clip: SfxClip = SfxClip.new()
	clip.id = id
	clip.group = group
	clip.category = &"test"
	clip.file = "res://assets/audio/sfx/test/%s.wav" % id
	clip.bus = &"Objects"
	clip.spatial_3d = spatial
	clip.volume_db = -10.0
	clip.pitch_random = 0.1
	clip.max_distance = 10.0
	clip.noise_loudness = loudness
	clip.missing = missing
	return clip


func _add_room(room_id: StringName, center: Vector3, size: Vector3) -> RoomVolume:
	var volume: RoomVolume = RoomVolume.new()
	volume.room_id = room_id
	volume.name = "Room_" + room_id
	var shape: CollisionShape3D = _add_box_shape(volume, size)
	shape.position = center
	_fixture.add_child(volume)
	return volume


func _add_zone(zone_type: String, center: Vector3, active: bool, cue: StringName) -> HazardZone:
	var zone: HazardZone = HazardZone.new()
	zone.zone_type = zone_type
	zone.active = active
	zone.activate_on_cue = cue
	zone.instance_id = StringName("%s_test" % zone_type)
	_add_box_shape(zone, Vector3(1.0, 1.0, 1.0))
	_fixture.add_child(zone)
	zone.global_position = center
	return zone


func _add_box_shape(parent: Node, size: Vector3) -> CollisionShape3D:
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	parent.add_child(shape)
	return shape
