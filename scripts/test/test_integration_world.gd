extends RefCounted
## Part two of the integration test (tech.md 11 step 8 and the cross-package notes), driven by
## test_integration.gd and split out of it for gdlint's 1000-line limit (not a scene; loaded by path).
## Everything here runs against the real scenes inside main.tscn: the HUD from the first frame of a
## run, the pistol, its flags and the HUD buttons at every step, the house as the packages meet in it
## (room ids, under-bed shells, the back door's wall, the front door's parts, every door's leaf), a
## world snapshot that a fresh run must reproduce exactly, and the three debug starts of tech.md 7.

const PISTOL_PATH: NodePath = ^"Head/Camera/Viewmodel/WeaponMount/Pistol"
const BEAM_DUST_PATH: NodePath = ^"Head/Camera/Viewmodel/TorchHand/BeamDust"
## Brief 3.2 door states at start.
const DOOR_START: Dictionary = {
	&"door_utility": &"closed",
	&"door_kitchen_hall": &"closed",
	&"door_child_bedroom": &"closed",
	&"door_bathroom": &"open",
	&"door_master_bedroom": &"open",
	&"door_study": &"locked",
	&"door_cellar": &"locked",
	&"door_front": &"locked",  # front_door.tscn: boarded and bolted is `locked` until the drag
}
## Every pickup of brief 2.3 must be back in the world on a new run.
const PICKUPS: Array[StringName] = [
	&"battery_01",
	&"battery_02",
	&"battery_03",
	&"battery_04",
	&"pistol",
	&"ammo_01",
	&"ammo_02",
	&"key_study",
	&"key_front_door",
	&"crowbar",
]
## level_art A2 / A3, foyer: board centres (x, y) on the inside of the leaf, deadbolt at the east edge.
const BOARD_X: float = 7.95
const BOARD_Y: Array[float] = [0.55, 1.10, 1.65]
const BOARD_REST: Array[Vector2] = [Vector2(6.30, 7.84), Vector2(6.30, 7.98), Vector2(6.30, 8.12)]
const DOOR_PLANE_Z: float = 8.3
const DEADBOLT_Y: float = 1.25
const TOLERANCE_M: float = 0.06

var t: TestCase = null
var main: Main = null


func _init(test: TestCase, main_node: Main) -> void:
	t = test
	main = main_node


func hud() -> Control:
	return main.get_node_or_null(^"HudLayer/HUD") as Control


func touch() -> TouchControls:
	var node: Control = hud()
	return node.get_node_or_null(^"TouchControls") as TouchControls if node != null else null


func status() -> StatusPanel:
	var node: Control = hud()
	return node.get_node_or_null(^"StatusPanel") as StatusPanel if node != null else null


func screens() -> Control:
	return main.get_node_or_null(^"ScreenLayer/Screens") as Control


func house() -> HouseLevel:
	return main.get_level() as HouseLevel


func pistol() -> Node3D:
	var player: PlayerBase = Game.player
	return player.get_node_or_null(PISTOL_PATH) as Node3D if player != null else null


func shown(action: StringName) -> bool:
	var controls: TouchControls = touch()
	if controls == null:
		return false
	var button: TouchButton = controls.get_button(action)
	return button != null and button.is_shown()


# ------------------------------------------------------------------ seams and title mode
## Seam 2: the HUD and the screens are main.tscn's own instances, and Main added nothing of its own.
func check_seam_ui() -> void:
	var hud_layer: Node = main.get_node(^"HudLayer")
	var screen_layer: Node = main.get_node(^"ScreenLayer")
	t.check_eq(hud_layer.get_child_count(), 1, "seam 2: one HUD under HudLayer")
	t.check_eq(screen_layer.get_child_count(), 1, "seam 2: one Screens under ScreenLayer")
	var hud_node: Node = hud()
	var screens_node: Node = screens()
	t.check(
		hud_node != null and hud_node.scene_file_path == Main.HUD_SCENE, "seam 2: HUD is hud.tscn"
	)
	t.check(
		screens_node != null and screens_node.scene_file_path == Main.SCREENS_SCENE,
		"seam 2: Screens is screens.tscn"
	)
	t.check(
		hud_node != null and hud_node.owner == main,
		"seam 2: the HUD is saved in main.tscn (owner Main)"
	)
	var player_scene: PackedScene = load("res://scenes/player/player.tscn") as PackedScene
	var player: Node = player_scene.instantiate()
	var gun: Node3D = player.get_node_or_null(PISTOL_PATH) as Node3D
	t.check(
		gun != null and gun.scene_file_path == "res://scenes/gun/pistol.tscn",
		"seam 1: pistol mounted"
	)
	if gun != null:
		t.check(gun.transform.is_equal_approx(Transform3D.IDENTITY), "seam 1: identity transform")
	player.free()


## Note 3: the title shows the house through the title camera; the player is hidden and still.
func check_title_mode(tag: String) -> void:
	var level: HouseLevel = house()
	t.check(level != null and level.is_title_mode(), tag + "title: the house is in title mode")
	var camera: Camera3D = Level.get_point(&"title_camera") as Camera3D
	t.check(camera != null and camera.current, tag + "title: the title camera is current")
	if camera != null and camera.has_method(&"is_glow_on"):
		t.check(bool(camera.call(&"is_glow_on")), tag + "title: TitleGlow on")
	var player: PlayerBase = Game.player
	t.check(player != null and not player.visible, tag + "title: player hidden")
	t.check(
		player != null and player.process_mode == Node.PROCESS_MODE_DISABLED,
		tag + "title: player not processing"
	)
	t.check(not Controls.enabled, tag + "title: Controls off")


## Note 3: in play the player's camera is current and the title camera's glow is off.
func check_play_mode(tag: String) -> void:
	var level: HouseLevel = house()
	var player: PlayerBase = Game.player
	t.check(level != null and not level.is_title_mode(), tag + "play: not in title mode")
	t.check(player != null and player.visible, tag + "play: player shown")
	t.check(
		player != null and player.get_camera() != null and player.get_camera().current,
		tag + "play: the player's camera is current"
	)
	var camera: Camera3D = Level.get_point(&"title_camera") as Camera3D
	if camera != null and camera.has_method(&"is_glow_on"):
		t.check(not bool(camera.call(&"is_glow_on")), tag + "play: TitleGlow off")
	t.check(Controls.enabled, tag + "play: Controls on")


## Note 2: what the HUD shows on the first frame of a run (no signal fires at spawn).
func check_hud_start(tag: String) -> void:
	var panel: StatusPanel = status()
	var player: PlayerBase = Game.player
	if panel == null or player == null:
		t.check(false, tag + "HUD: status panel and player exist")
		return
	t.check(player.get_flag(Ids.PFLAG_FLASHLIGHT_ON), tag + "HUD: torch on at start")
	t.check(panel.is_battery_shown(), tag + "HUD: battery shown from the first frame")
	t.check_near(player.get_battery_ratio(), 1.0, 0.01, tag + "HUD: battery full")
	var spares: Label = panel.get_node(^"BatterySpares") as Label
	t.check_eq(spares.text, "x 0", tag + "HUD: no spare batteries")
	t.check_eq(_shown_keys(panel), 0, tag + "HUD: no key items")
	t.check(not panel.is_ammo_shown(), tag + "HUD: ammo hidden")
	t.check_eq(player.get_magazine(), 0, tag + "HUD: magazine 0 without a pistol")
	var lines: Node = hud().get_node(^"TextLines")
	t.check(bool(lines.call(&"is_line_shown", &"objective")), tag + "HUD: objective shown")
	t.check_eq(
		String(lines.call(&"get_line_text", &"objective")),
		GameText.get_text(GameText.OBJECTIVES, &"obj_start"),
		tag + "HUD: objective is obj_start"
	)
	for action: StringName in [Ids.ACT_FIRE, Ids.ACT_RELOAD, Ids.ACT_PISTOL]:
		t.check(not shown(action), tag + "HUD: %s hidden" % action)
	for action: StringName in [Ids.ACT_CROUCH, Ids.ACT_SPRINT, Ids.ACT_FLASHLIGHT, Ids.ACT_PAUSE]:
		t.check(shown(action), tag + "HUD: %s shown" % action)


func _shown_keys(panel: StatusPanel) -> int:
	var count: int = 0
	for child: Node in panel.get_node(^"KeyItems").get_children():
		if (child as Control).visible:
			count += 1
	return count


# ------------------------------------------------------------------ the gun (note 1)
## Flags, magazine and the FIRE / RELOAD / PISTOL buttons agree with the gun at every step.
func check_gun_agrees(tag: String, step: String) -> void:
	var player: PlayerBase = Game.player
	var gun: Node3D = pistol()
	if player == null or gun == null:
		t.check(false, tag + "gun: player and pistol exist")
		return
	var drawn: bool = bool(gun.call(&"is_drawn"))
	var reloading: bool = bool(gun.call(&"is_reloading"))
	var hiding: bool = player.is_hiding()
	var label: String = tag + "gun %s: " % step
	t.check_eq(player.get_flag(Ids.PFLAG_PISTOL_DRAWN), drawn, label + "drawn flag = gun")
	t.check_eq(player.get_flag(Ids.PFLAG_RELOADING), reloading, label + "reloading flag = gun")
	t.check_eq(player.get_magazine(), int(gun.call(&"get_magazine")), label + "magazine = gun")
	t.check_eq(shown(Ids.ACT_FIRE), drawn and not hiding, label + "FIRE shown only while drawn")
	var reload_ok: bool = (
		drawn and not hiding and player.get_magazine() < 4 and Inventory.count(Ids.ITEM_AMMO) > 0
	)
	t.check_eq(shown(Ids.ACT_RELOAD), reload_ok, label + "RELOAD shown when it can reload")
	t.check_eq(
		shown(Ids.ACT_PISTOL),
		Inventory.has_item(Ids.ITEM_PISTOL) and not hiding,
		label + "PISTOL shown once found"
	)
	t.check_eq(status().is_ammo_shown(), drawn and not hiding, label + "ammo text with the gun")


func tap(action: StringName) -> void:
	Controls.press(action)
	await t.wait_frames(1)
	Controls.release(action)
	await t.wait_frames(2)


## Pick up, draw, fire twice, dry fire, reload, a reload cut short by hiding, holstered by hiding,
## out again and drawn (the death that follows checks the end state). Returns the sounds it heard.
func gun_cycle(tag: String, played: Array[StringName]) -> void:
	var player: PlayerBase = Game.player
	var gun: Node3D = pistol()
	if gun == null:
		t.check(false, tag + "gun: the pistol is mounted in the player")
		return
	t.check_eq(gun.call(&"get_state"), &"absent", tag + "gun: absent before pick-up")
	Inventory.add_item(Ids.ITEM_PISTOL)
	Inventory.add_item(Ids.ITEM_AMMO, 2)
	await t.wait_frames(2)
	t.check_eq(gun.call(&"get_state"), &"holstered", tag + "gun: found, holstered")
	t.check_eq(player.get_magazine(), 2, tag + "gun: found with 2 rounds")
	check_gun_agrees(tag, "picked up")
	await tap(Ids.ACT_PISTOL)
	t.check(
		player.get_flag(Ids.PFLAG_PISTOL_DRAWN), tag + "gun: drawn flag from the start of the draw"
	)
	check_gun_agrees(tag, "drawing")
	await t.wait_s(0.5)
	t.check_eq(gun.call(&"get_state"), &"ready", tag + "gun: ready after the draw")
	played.clear()
	await tap(Ids.ACT_FIRE)
	t.check_eq(player.get_magazine(), 1, tag + "gun: a shot takes a round")
	t.check(played.has(&"pistol_shot"), tag + "gun: the shot is heard")
	check_gun_agrees(tag, "fired")
	await t.wait_s(0.7)
	await tap(Ids.ACT_FIRE)
	await t.wait_s(0.7)
	played.clear()
	await tap(Ids.ACT_FIRE)
	t.check(played.has(&"pistol_dry"), tag + "gun: empty magazine dry-fires")
	t.check(
		touch().get_button(Ids.ACT_FIRE).is_alerting(), tag + "gun: FIRE flashes red on a dry fire"
	)
	check_gun_agrees(tag, "dry fire")
	await tap(Ids.ACT_RELOAD)
	t.check(player.get_flag(Ids.PFLAG_RELOADING), tag + "gun: reloading flag")
	check_gun_agrees(tag, "reloading")
	await t.wait_s(2.4)
	t.check_eq(player.get_magazine(), 2, tag + "gun: reload moves the 2 rounds")
	t.check_eq(Inventory.count(Ids.ITEM_AMMO), 0, tag + "gun: reserve empty")
	check_gun_agrees(tag, "reloaded")
	# A reload cut short by hiding: no rounds move, holstered at once without a sound.
	Inventory.add_item(Ids.ITEM_AMMO, 1)
	await t.wait_frames(2)
	await tap(Ids.ACT_RELOAD)
	t.check(player.get_flag(Ids.PFLAG_RELOADING), tag + "gun: second reload started")
	var spot: HidingSpotBase = Level.get_by_id(&"hide_utility_locker") as HidingSpotBase
	if spot == null:
		t.check(false, tag + "gun: hide_utility_locker exists")
		return
	player.warp_to(spot.get_exit_position(), 0.0)
	await t.wait_frames(2)
	played.clear()
	(spot as Interactable).interact(player, Ids.MODE_QUICK)
	await t.wait_frames(2)
	t.check(player.is_hiding(), tag + "gun: hiding started")
	t.check_eq(gun.call(&"get_state"), &"holstered", tag + "gun: holstered when hiding starts")
	t.check(not played.has(&"pistol_draw"), tag + "gun: forced holster is silent")
	t.check_eq(player.get_magazine(), 2, tag + "gun: cut reload moved nothing")
	t.check_eq(Inventory.count(Ids.ITEM_AMMO), 1, tag + "gun: reserve kept")
	check_gun_agrees(tag, "hiding")
	await t.wait_s(2.0)
	await tap(Ids.ACT_PISTOL)
	t.check_eq(gun.call(&"get_state"), &"holstered", tag + "gun: no draw while hidden")
	player.exit_hiding()
	await t.wait_s(2.0)
	t.check(not player.is_hiding(), tag + "gun: out of the locker")
	check_gun_agrees(tag, "after hiding")
	await tap(Ids.ACT_PISTOL)
	await t.wait_s(0.5)
	check_gun_agrees(tag, "drawn again")


# ------------------------------------------------------------------ the house as packages meet
## Notes 4, 5 and 8 on the real house (static checks).
func check_house(tag: String) -> void:
	_check_room_ids(tag)
	_check_under_beds(tag)
	_check_back_door(tag)
	_check_front_door_parts(tag)
	_check_door_leaves(tag)
	_check_prompts(tag)
	var dust: GeometryInstance3D = (
		Game.player.get_node_or_null(BEAM_DUST_PATH) as GeometryInstance3D
	)
	t.check(
		dust != null and dust.layers == Ids.render_bit(Ids.RENDER_DYNAMIC),
		tag + "BeamDust on render layer 1 (particles, tech.md 1 / 3.9)"
	)


## ui meets interactables: the HUD picks INTERACT's icon by prompt text, so every prompt an interactable
## of the house shows must be one of GameText.PROMPTS exactly.
func _check_prompts(tag: String) -> void:
	var known: Array = GameText.PROMPTS.values()
	var odd: Array[String] = []
	var interactables: Array[Interactable] = Level.get_interactables()
	for item: Interactable in interactables:
		var prompt: String = item.get_prompt(Game.player)
		if prompt != "" and not known.has(prompt):
			odd.append("%s: %s" % [item.instance_id, prompt])
	t.check(interactables.size() > 40, tag + "interactables registered (%d)" % interactables.size())
	t.check_eq(odd, [] as Array[String], tag + "every prompt is a GameText.PROMPTS text")


func _check_room_ids(tag: String) -> void:
	var lights: Array[LightBase] = Level.get_lights()
	t.check_eq(lights.size(), Ids.LIGHT_IDS.size(), tag + "every light registered")
	for light: LightBase in lights:
		t.check(light.room_id in Ids.ROOMS, tag + "%s has a room id" % light.instance_id)
		t.check_eq(
			Level.room_at(light.get_bulb_position()),
			light.room_id,
			tag + "%s bulb is in its room" % light.instance_id
		)
	var spots: Array[HidingSpotBase] = Level.get_hiding_spots()
	t.check_eq(spots.size(), 7, tag + "7 hiding spots registered")
	for spot: HidingSpotBase in spots:
		t.check(spot.room_id in Ids.ROOMS, tag + "%s has a room id" % spot.instance_id)
		t.check_eq(
			Level.room_at(spot.get_exit_position()),
			spot.room_id,
			tag + "%s stand point is in its room" % spot.instance_id
		)
		t.check_eq(
			Level.get_hiding_spots(spot.room_id).has(spot),
			true,
			tag + "%s by room" % spot.instance_id
		)


func _check_under_beds(tag: String) -> void:
	for id: StringName in [&"hide_child_bed", &"hide_master_bed"]:
		var spot: Node = Level.get_by_id(id)
		var shell: StaticBody3D = spot.get_node_or_null(^"Shell") as StaticBody3D if spot else null
		t.check(shell != null and not shell.visible, tag + "%s shell hidden" % id)
		t.check(
			shell != null and shell.collision_layer == 0, tag + "%s shell does not collide" % id
		)


## The back door has no collider of its own: a ray from the room through it must hit the wall.
func _check_back_door(tag: String) -> void:
	var prop: Node3D = Level.get_by_id(&"back_door_utility") as Node3D
	if prop == null:
		t.check(false, tag + "back_door_utility exists")
		return
	var forward: Vector3 = -prop.global_basis.z  # into the room
	var space: PhysicsDirectSpaceState3D = prop.get_world_3d().direct_space_state
	var from: Vector3 = prop.global_position + Vector3.UP * 1.0 + forward * 0.5
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		from, from - forward * 1.0, Ids.LAYER_WORLD
	)
	var hit: Dictionary = space.intersect_ray(query)
	t.check(not hit.is_empty(), tag + "a wall closes the doorway behind back_door_utility")
	var down: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		from, from - forward * 1.0 + Vector3.DOWN * 0.9, Ids.LAYER_WORLD
	)
	t.check(
		not space.intersect_ray(down).is_empty(), tag + "the wall reaches down to the floor there"
	)


func _check_front_door_parts(tag: String) -> void:
	var door: Node3D = Level.get_by_id(&"door_front") as Node3D
	if door == null:
		t.check(false, tag + "door_front exists")
		return
	for i: int in 3:
		var board: Node3D = door.get_node(NodePath("Boards/Board%d" % (i + 1))) as Node3D
		var at: Vector3 = board.global_position
		t.check(
			absf(at.x - BOARD_X) < TOLERANCE_M and absf(at.y - BOARD_Y[i]) < TOLERANCE_M,
			tag + "board %d at x 7.95, y %.2f (got %s)" % [i + 1, BOARD_Y[i], at]
		)
		t.check(
			at.z < DOOR_PLANE_Z and at.z > DOOR_PLANE_Z - 0.2, tag + "board %d inside" % (i + 1)
		)
	var bolt: Node3D = door.get_node(^"Hinge/Leaf/Deadbolt") as Node3D
	t.check(
		bolt.global_position.x > 8.2 and absf(bolt.global_position.y - DEADBOLT_Y) < TOLERANCE_M,
		tag + "deadbolt on the east edge at y 1.25 (got %s)" % bolt.global_position
	)
	var trigger: Area3D = door.get_node(^"ExitTrigger") as Area3D
	var centre: Vector3 = trigger.global_position
	t.check(
		absf(centre.x - BOARD_X) < TOLERANCE_M and absf(centre.z - DOOR_PLANE_Z) < 0.15,
		tag + "exit trigger in the doorway (got %s)" % centre
	)
	var porch: Node3D = house().get_node_or_null(^"Porch") as Node3D
	t.check(porch != null and not porch.visible, tag + "porch hidden at start")


## Board rest poses after the finale (level_art A2): standing by the foyer's west wall.
func check_board_rests(tag: String) -> void:
	var door: Node3D = Level.get_by_id(&"door_front") as Node3D
	for i: int in 3:
		var board: Node3D = door.get_node(NodePath("Boards/Board%d" % (i + 1))) as Node3D
		var at: Vector2 = Vector2(board.global_position.x, board.global_position.z)
		t.check(
			at.distance_to(BOARD_REST[i]) < 0.1,
			tag + "board %d rests at %s (got %s)" % [i + 1, BOARD_REST[i], at]
		)


## Note 4, static half: a ray across every closed doorway on the doors layer finds that door through
## Interactable.find_for; open leaves are off that layer.
func _check_door_leaves(tag: String) -> void:
	var doors: Array[DoorBase] = Level.get_doors()
	t.check_eq(doors.size(), DOOR_START.size(), tag + "8 doors registered")
	for door: DoorBase in doors:
		var blocked: Interactable = door_in_way(door)
		var closed: bool = (
			door.get_state() == Ids.DOOR_CLOSED or door.get_state() == Ids.DOOR_LOCKED
		)
		if closed:
			t.check(
				blocked == door, tag + "%s: the door ray finds the closed leaf" % door.instance_id
			)
		else:
			t.check(blocked == null, tag + "%s: an open leaf is not in the way" % door.instance_id)


## What a stalker door ray (mask 2) meets crossing the doorway at chest height.
func door_in_way(door: DoorBase) -> Interactable:
	var normal: Vector3 = door.get_doorway_normal()
	var middle: Vector3 = door.get_doorway_position() + Vector3.UP * 1.0
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		middle - normal * 0.6, middle + normal * 0.6, Ids.LAYER_DOORS
	)
	var hit: Dictionary = door.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return null
	return Interactable.find_for(hit["collider"] as Node)


# ------------------------------------------------------------------ a fresh world (note 7)
## What must be identical at the start of every run.
func snapshot() -> Dictionary:
	var doors: Dictionary = {}
	for door: DoorBase in Level.get_doors():
		doors[door.instance_id] = door.get_state()
	var lights: Dictionary = {}
	for light: LightBase in Level.get_lights():
		lights[light.instance_id] = light.get_state()
	var pickups: Array[StringName] = []
	for id: StringName in PICKUPS:
		if Level.get_by_id(id) != null:
			pickups.append(id)
	var buses: Array[float] = []
	for bus: int in AudioServer.bus_count:
		buses.append(snappedf(AudioServer.get_bus_volume_db(bus), 0.01))
	var emitters: Array[String] = []
	for node: Node in t.get_tree().get_nodes_in_group(&"sfx_emitters"):
		var emitter: SfxEmitter3D = node as SfxEmitter3D
		if emitter != null and emitter.is_running():
			emitters.append(String(emitter.name))
	emitters.sort()
	return {
		"doors": doors,
		"lights": lights,
		"pickups": pickups,
		"buses": buses,
		"emitters": emitters,
		"connections": connection_counts(),
		"stalker": Game.stalker.get_state() if Game.stalker != null else &"",
		"menace": Game.menace,
		"objective": Game.current_objective,
	}


## Connections on the autoloads' signals: a freed level that stayed connected would grow these.
func connection_counts() -> Dictionary:
	var counts: Dictionary = {}
	for owner_node: Object in [Game, Level, Inventory, Controls, NoiseBus, Sfx, Settings]:
		for info: Dictionary in owner_node.get_signal_list():
			var name: String = info["name"]
			var key: String = "%s.%s" % [(owner_node as Node).name, name]
			counts[key] = owner_node.get_signal_connection_list(name).size()
	return counts


func check_same_world(tag: String, expected: Dictionary) -> void:
	var now: Dictionary = snapshot()
	for key: String in expected:
		if key == "connections":
			continue
		t.check_eq(now[key], expected[key], tag + "fresh world: %s as at the first start" % key)
	var grown: Array[String] = []
	var before: Dictionary = expected["connections"]
	var after: Dictionary = now["connections"]
	for key: String in after:
		if int(after[key]) != int(before.get(key, 0)):
			grown.append("%s %d -> %d" % [key, int(before.get(key, 0)), int(after[key])])
	t.check_eq(
		grown, [] as Array[String], tag + "fresh world: autoload signal connections unchanged"
	)
	for id: StringName in DOOR_START:
		var door: DoorBase = Level.get_by_id(id) as DoorBase
		t.check(
			door != null and door.get_state() == DOOR_START[id],
			tag + "%s starts %s" % [id, DOOR_START[id]]
		)
	var front: Node = Level.get_by_id(&"door_front")
	t.check_eq(front.call(&"get_boards_left"), 3, tag + "front door boarded again")
	t.check(not bool(front.call(&"is_deadbolt_open")), tag + "front door bolted again")
	t.check_eq(Game.get_flag(Ids.FLAG_BOARDS_LEFT, 3), 3, tag + "flag boards_left 3")
	for flag: StringName in [
		Ids.FLAG_BANK_SMASHED,
		Ids.FLAG_STALKER_RELEASED,
		Ids.FLAG_STUDY_UNLOCKED,
		Ids.FLAG_HAS_PISTOL
	]:
		t.check_eq(bool(Game.get_flag(flag)), false, tag + "flag %s cleared" % flag)
	t.check(Inventory.has_item(Ids.ITEM_FLASHLIGHT), tag + "inventory: the flashlight")
	for item: StringName in [
		Ids.ITEM_BATTERY,
		Ids.ITEM_PISTOL,
		Ids.ITEM_AMMO,
		Ids.ITEM_KEY_STUDY,
		Ids.ITEM_KEY_FRONT_DOOR,
		Ids.ITEM_CROWBAR
	]:
		t.check_eq(Inventory.count(item), 0, tag + "inventory: no %s" % item)
	var nest: Node3D = Level.get_point(&"nest_point")
	t.check(
		nest != null and Game.stalker.global_position.distance_to(nest.global_position) < 0.6,
		tag + "stalker back at nest_point"
	)
	t.check_eq(pistol().call(&"get_state"), &"absent", tag + "pistol absent again")
	_check_no_orphan_voices(tag)


## Step 8 "emitters running again, rain bus reset", as absolute values: the 16 emitters of sound.md 9.2
## run, every loop emitter within range of the listener has a voice that is really playing (not one a
## full pool refused), and the Rain bus is back at sound.md 1's 0 dB and 1800 Hz (sound.md 9.5 reset).
func check_run_audio(tag: String) -> void:
	var emitters: Array[Node] = t.get_tree().get_nodes_in_group(&"sfx_emitters")
	t.check_eq(emitters.size(), 16, tag + "16 room emitters (sound.md 9.2)")
	var idle: Array[String] = []
	var silent: Array[String] = []
	var sounding: int = 0
	for node: Node in emitters:
		var emitter: SfxEmitter3D = node as SfxEmitter3D
		if not emitter.is_running():
			idle.append(String(emitter.name))
			continue
		if emitter.mode != "loop" or not bool(emitter.call(&"_listener_in_range")):
			continue
		if Sfx.is_playing(int(emitter.get(&"_handle"))):
			sounding += 1
		else:
			silent.append(String(emitter.name))
	t.check_eq(idle, [] as Array[String], tag + "every emitter running")
	t.check_eq(silent, [] as Array[String], tag + "every loop emitter in range has a playing voice")
	t.check(sounding > 0, tag + "loop emitters near the player sound (%d)" % sounding)
	var rain: int = AudioServer.get_bus_index(&"Rain")
	t.check(rain >= 0, tag + "Rain bus exists")
	if rain < 0:
		return
	t.check_near(AudioServer.get_bus_volume_db(rain), 0.0, 0.01, tag + "Rain bus reset to 0 dB")
	var filter: AudioEffectLowPassFilter = null
	for i: int in AudioServer.get_bus_effect_count(rain):
		if filter == null:
			filter = AudioServer.get_bus_effect(rain, i) as AudioEffectLowPassFilter
	t.check(
		filter != null and absf(filter.cutoff_hz - 1800.0) < 1.0,
		tag + "Rain low-pass reset to 1800 Hz (got %s)" % (filter.cutoff_hz if filter else -1.0)
	)


## Live voices that are not fading out, as "group@bus", sorted.
func live_voices() -> Array[String]:
	var result: Array[String] = []
	var runtime: AudioRuntime = Sfx.get_backend() as AudioRuntime
	if runtime == null:
		return result
	for handle: int in runtime.get_voice_handles():
		var voice: SfxVoice = runtime.get_voice(handle)
		if voice != null and not voice.stopping:
			result.append("%s@%s" % [voice.clip.group, voice.bus])
	result.sort()
	return result


## Ground rule 8 / tech.md 4.6 on what is already sounding, not only on what starts: after the death
## cut nothing at all is live; after the escape fade only the escape layers (sound.md 9.5) are.
func check_live_voices(tag: String, escaped: bool) -> void:
	var runtime: AudioRuntime = Sfx.get_backend() as AudioRuntime
	t.check(runtime != null, tag + "the audio runtime is the backend")
	if runtime == null:
		return
	var wrong: Array[String] = []
	for voice: String in live_voices():
		var group: StringName = StringName(voice.get_slice("@", 0))
		if not escaped or not runtime.escape_layers.has(group):
			wrong.append(voice)
	t.check_eq(wrong, [] as Array[String], tag + "nothing else is still sounding")
	if escaped:
		t.check(live_voices().size() > 0, tag + "the escape rain plays on (%s)" % [live_voices()])


## Nothing of a freed level still sounds: every live voice that follows a node follows a live one.
func _check_no_orphan_voices(tag: String) -> void:
	var runtime: AudioRuntime = Sfx.get_backend() as AudioRuntime
	if runtime == null:
		return
	var orphans: Array[String] = []
	for handle: int in runtime.get_voice_handles():
		var voice: SfxVoice = runtime.get_voice(handle)
		if voice.stopping:
			continue
		if voice.target != null and not is_instance_valid(voice.target):
			orphans.append(String(voice.clip.group))
		elif voice.target != null and not main.get_level().is_ancestor_of(voice.target):
			orphans.append(String(voice.clip.group))
	t.check_eq(orphans, [] as Array[String], tag + "no voice follows a node of the old level")


# ------------------------------------------------------------------ debug starts (note 6)
## Applies a tech.md 7 debug start to the run Main loaded (as a direct run does after begin_play).
func check_debug_start(preset: StringName, cues: Array[StringName]) -> void:
	var tag: String = "debug_start %s: " % preset
	var level: HouseLevel = house()
	cues.clear()
	level.apply_debug_start(preset)
	await t.wait_s(1.0)
	var player: PlayerBase = Game.player
	var stalker: StalkerBase = Game.stalker
	t.check(not cues.has(Ids.CUE_S2_STARTED), tag + "no second breakout (no s2_started)")
	t.check(not cues.has(&"s6_started"), tag + "no S6 order")
	t.check(bool(Game.get_flag(Ids.FLAG_BANK_SMASHED)), tag + "bank_smashed")
	t.check(bool(Game.get_flag(Ids.FLAG_STALKER_RELEASED)), tag + "stalker_released")
	var cellar: DoorBase = Level.get_by_id(&"door_cellar") as DoorBase
	t.check_eq(cellar.get_state(), Ids.DOOR_BROKEN, tag + "cellar door broken")
	for id: StringName in [&"light_kitchen", &"light_hallway"]:
		t.check_eq(
			(Level.get_by_id(id) as LightBase).get_state(), Ids.LIGHT_BURST, tag + id + " burst"
		)
	t.check(
		(Level.get_by_id(&"debris_kitchen") as HazardZone).active, tag + "debris_kitchen active"
	)
	t.check(Inventory.has_item(Ids.ITEM_KEY_STUDY), tag + "key_study carried")
	t.check(Level.get_by_id(&"key_study") == null, tag + "key_study pickup gone")
	t.check(
		stalker.get_state() in [Ids.STALKER_PATROL, Ids.STALKER_INVESTIGATE],
		tag + "stalker loose on patrol (got %s)" % stalker.get_state()
	)
	var emitters_held: Array[String] = []
	for node: Node in t.get_tree().get_nodes_in_group(&"sfx_emitters"):
		var emitter: SfxEmitter3D = node as SfxEmitter3D
		if emitter != null and emitter.autostart and not emitter.is_running():
			emitters_held.append(String(emitter.name))
	t.check_eq(emitters_held, [] as Array[String], tag + "room emitters running (not held by S2)")
	match preset:
		&"after_breakout":
			t.check_eq(Game.menace, 1, tag + "menace 1")
			_check_near_point(tag, player, &"bank_point")
		&"armed":
			t.check_eq(Game.menace, 2, tag + "menace 2")
			_check_armed(tag)
			_check_near_point(tag, player, &"patrol_study_1")
		&"finale":
			t.check_eq(Game.menace, 2, tag + "menace 2 until a board comes free")
			_check_armed(tag)
			t.check(Inventory.has_item(Ids.ITEM_CROWBAR), tag + "crowbar carried")
			t.check(bool(Game.get_flag(Ids.FLAG_NEST_RETURN_DONE)), tag + "nest_return_done")
			var door: DoorBase = Level.get_by_id(&"door_front") as DoorBase
			var to_door: float = player.get_feet_position().distance_to(door.get_doorway_position())
			t.check_near(to_door, 1.5, 0.15, tag + "player 1.5 m from door_front")
			var facing: Vector3 = player.get_look_direction()
			var want: Vector3 = (
				(door.get_doorway_position() - player.get_feet_position()).normalized()
			)
			t.check(
				Vector2(facing.x, facing.z).normalized().dot(Vector2(want.x, want.z)) > 0.95,
				tag + "facing it"
			)
			t.check_eq(
				Level.room_at(stalker.global_position),
				Level.room_at(Level.get_point(stalker.horseshoe_points[0]).global_position),
				tag + "stalker at the first horseshoe point"
			)


func _check_armed(tag: String) -> void:
	var study: DoorBase = Level.get_by_id(&"door_study") as DoorBase
	t.check_eq(study.get_state(), Ids.DOOR_CLOSED, tag + "door_study unlocked (closed)")
	t.check(bool(Game.get_flag(Ids.FLAG_STUDY_UNLOCKED)), tag + "study_unlocked")
	t.check(Inventory.has_item(Ids.ITEM_PISTOL), tag + "pistol carried")
	t.check_eq(Inventory.count(Ids.ITEM_AMMO), 2, tag + "2 ammo carried")
	t.check(Inventory.has_item(Ids.ITEM_KEY_FRONT_DOOR), tag + "key_front_door carried")
	t.check_eq(Game.player.get_magazine(), 2, tag + "magazine 2 on the HUD")
	t.check(shown(Ids.ACT_PISTOL), tag + "PISTOL button shown")
	for id: StringName in [&"pistol", &"ammo_01", &"key_front_door"]:
		t.check(Level.get_by_id(id) == null, tag + "%s pickup gone" % id)


func _check_near_point(tag: String, player: PlayerBase, point_id: StringName) -> void:
	var point: Node3D = Level.get_point(point_id)
	var at: Vector3 = player.get_feet_position()
	t.check(
		(
			point != null
			and (
				Vector2(at.x - point.global_position.x, at.z - point.global_position.z).length()
				< 0.3
			)
		),
		tag + "player at %s" % point_id
	)
