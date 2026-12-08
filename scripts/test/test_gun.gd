extends TestCase
## Package gun, acceptance of tech.md 10.6 (items 1-8). The scene: a PlayerBase stand-in (records
## add_recoil) with Head/Camera/Viewmodel/WeaponMount and the real pistol.tscn under it, a StalkerBase
## 10 m ahead, a movable wall, a wood FloorSurface with a carpet patch and a HidingSpotBase. The pistol
## is driven through Controls; noise is read from NoiseBus, sounds from Sfx.sound_played and a recording
## SfxBackend (pitches and levels). Not headless (Xogot): a sandbox with the pistol and 4 spare rounds.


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
		voices.append(
			{
				"group": clip.group,
				"pitch": pitch,
				"volume_db": volume_db,
				"frame": Engine.get_physics_frames()
			}
		)
		return _next


const FRAME: float = 1.0 / 60.0
const GUN_GROUPS: Array[StringName] = [
	&"pistol_shot",
	&"ear_ring",
	&"pistol_dry",
	&"reload_mag_out",
	&"reload_mag_in",
	&"reload_slide",
	&"casing_hard",
	&"casing_soft",
	&"pistol_draw",
]

var _recorder: RecordingBackend = null
var _old_backend: SfxBackend = null
var _noises: Array[Dictionary] = []
var _sounds: Array[Dictionary] = []
var _ammo_events: Array[Vector2i] = []
var _hits: Array[int] = []
var _states: Array[Dictionary] = []

@onready var _player: PlayerBase = $Player as PlayerBase
@onready var _pistol: Pistol = $Player/Head/Camera/Viewmodel/WeaponMount/Pistol as Pistol
@onready var _stalker: StalkerBase = $Stalker as StalkerBase
@onready var _wall: StaticBody3D = $Wall as StaticBody3D
@onready var _spot: HidingSpotBase = $HidingSpot as HidingSpotBase


func _ready() -> void:
	super()
	if not is_headless():
		# Sandbox: the pistol in hand's reach and a spare magazine's worth of rounds.
		Inventory.add_item(Ids.ITEM_PISTOL)
		Inventory.add_item(Ids.ITEM_AMMO, 4)
		_stalker.force_state(Ids.STALKER_PATROL)


func run() -> bool:
	seed(20261208)
	_setup()
	begin_test_run()
	await wait_frames(3)
	await _test_pickup_gate()
	await _test_draw_holster()
	await _test_shot()
	await _test_aim_assist()
	await _test_interval()
	await _test_dry_fire()
	await _test_reload()
	await _test_gates()
	await _test_hiding()
	await _test_end_states()
	_teardown()
	return true


# ------------------------------------------------------------------ setup and helpers
func _setup() -> void:
	_old_backend = Sfx.get_backend()
	_recorder = RecordingBackend.new()
	Sfx.set_backend(_recorder)
	NoiseBus.noise_emitted.connect(_on_noise)
	Sfx.sound_played.connect(_on_sound_played)
	_player.ammo_changed.connect(_on_ammo_changed)
	_stalker.was_hit.connect(_on_was_hit)
	_pistol.state_changed.connect(_on_pistol_state)
	_stalker.force_state(Ids.STALKER_PATROL)


func _teardown() -> void:
	Sfx.set_backend(_old_backend)
	if _recorder.get_parent() != null:
		_recorder.get_parent().remove_child(_recorder)
	_recorder.free()


func _clear_logs() -> void:
	_noises.clear()
	_sounds.clear()
	_recorder.voices.clear()
	_ammo_events.clear()
	_hits.clear()
	_states.clear()


func _on_noise(event: NoiseEvent) -> void:
	_noises.append(
		{
			"tag": event.tag,
			"loudness": event.loudness,
			"house_wide": event.house_wide,
			"position": event.position,
			"source": event.source,
			"frame": Engine.get_physics_frames()
		}
	)


func _on_sound_played(
	group: StringName, _clip: SfxClip, _position: Vector3, _loudness: float
) -> void:
	_sounds.append({"group": group, "frame": Engine.get_physics_frames()})


func _on_ammo_changed(magazine: int, reserve: int) -> void:
	_ammo_events.append(Vector2i(magazine, reserve))


func _on_was_hit(hit_number: int) -> void:
	_hits.append(hit_number)


func _on_pistol_state(state: StringName, _previous: StringName) -> void:
	_states.append({"state": state, "frame": Engine.get_physics_frames()})


func _noises_of(tag: StringName) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for noise: Dictionary in _noises:
		if noise["tag"] == tag:
			found.append(noise)
	return found


func _sounds_of(group: StringName) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for sound: Dictionary in _sounds:
		if sound["group"] == group:
			found.append(sound)
	return found


func _gun_sound_count() -> int:
	var total: int = 0
	for sound: Dictionary in _sounds:
		if GUN_GROUPS.has(sound["group"]):
			total += 1
	return total


func _voice_of(group: StringName) -> Dictionary:
	for voice: Dictionary in _recorder.voices:
		if voice["group"] == group:
			return voice
	return {}


func _state_frame(state: StringName) -> int:
	for entry: Dictionary in _states:
		if entry["state"] == state:
			return int(entry["frame"])
	return -1


func _tap(action: StringName) -> void:
	Controls.press(action)
	Controls.release(action)


## Presses PISTOL and waits until the pistol is ready (or gives up after 1 s).
func _draw() -> void:
	if _pistol.get_state() != Pistol.STATE_HOLSTERED:
		return
	_tap(Ids.ACT_PISTOL)
	for i: int in 60:
		await wait_frames(1)
		if _pistol.get_state() == Pistol.STATE_READY:
			return


## Fires once the 0.6 s cooldown is over; the shot happens in this physics frame.
func _fire() -> void:
	await wait_s(0.65)
	_tap(Ids.ACT_FIRE)
	await wait_frames(1)


## Reloads to a full magazine with spare rounds (2.2 s).
func _reload_full() -> void:
	if Inventory.count(Ids.ITEM_AMMO) < 4:
		Inventory.add_item(Ids.ITEM_AMMO, 8)
	_tap(Ids.ACT_RELOAD)
	await wait_s(2.3)


func _place_stalker(bearing_deg: float, distance_m: float) -> void:
	var bearing: float = deg_to_rad(bearing_deg)
	var origin: Vector3 = _player.global_position
	_stalker.global_position = origin + Vector3(sin(bearing), 0.0, -cos(bearing)) * distance_m


func _set_wall(between: bool) -> void:
	_wall.global_position = Vector3(0.0, 1.5, -5.0) if between else Vector3(0.0, 1.5, 30.0)


# ------------------------------------------------------------------ 1. pickup gate
func _test_pickup_gate() -> void:
	_clear_logs()
	check_eq(_pistol.get_state(), Pistol.STATE_ABSENT, "1: pistol absent before the pickup")
	_tap(Ids.ACT_PISTOL)
	await wait_s(0.6)
	check_eq(
		_pistol.get_state(), Pistol.STATE_ABSENT, "1: pistol action does nothing before pickup"
	)
	check(not _player.get_flag(Ids.PFLAG_PISTOL_DRAWN), "1: not drawn before the pickup")
	check_eq(_gun_sound_count(), 0, "1: no gun sound before the pickup")
	check_eq(_noises.size(), 0, "1: no noise before the pickup")
	check(not _pistol.meshes.visible, "1: meshes hidden before the pickup")
	_tap(Ids.ACT_FIRE)
	await wait_frames(2)
	check_eq(_gun_sound_count(), 0, "1: fire does nothing before the pickup")
	Inventory.add_item(Ids.ITEM_PISTOL)
	check_eq(_pistol.get_state(), Pistol.STATE_HOLSTERED, "1: holstered after the pickup")
	check_eq(_pistol.get_magazine(), 2, "1: magazine 2 after the pickup")
	check_eq(_player.get_magazine(), 2, "1: player mirrors magazine 2")
	check(_ammo_events.has(Vector2i(2, 0)), "1: ammo_changed(2, 0) on the pickup")


# ------------------------------------------------------------------ 2. draw and holster
func _test_draw_holster() -> void:
	_clear_logs()
	check(not _pistol.meshes.visible, "2: meshes hidden while holstered")
	_player.set_movement_state(Ids.MOVE_SPRINT)
	_tap(Ids.ACT_PISTOL)
	await wait_s(0.5)
	check_eq(_pistol.get_state(), Pistol.STATE_HOLSTERED, "2: no draw while sprinting")
	check_eq(_noises.size(), 0, "2: no draw noise while sprinting")
	_player.set_movement_state(Ids.MOVE_IDLE)
	await wait_frames(1)
	var start: int = Engine.get_physics_frames()
	_tap(Ids.ACT_PISTOL)
	await wait_frames(1)
	var draws: Array[Dictionary] = _noises_of(&"pistol_draw")
	check_eq(draws.size(), 1, "2: one draw noise")
	if draws.size() == 1:
		check_near(float(draws[0]["loudness"]), 0.05, 0.0001, "2: draw noise 0.05")
		check_eq(int(draws[0]["frame"]), start, "2: draw noise at the press")
	check_near(float(_voice_of(&"pistol_draw").get("pitch", 0.0)), 1.0, 0.05, "2: draw pitch 1.0")
	check_eq(_pistol.get_state(), Pistol.STATE_DRAWING, "2: drawing")
	check(_pistol.meshes.visible, "2: meshes visible while drawing")
	_tap(Ids.ACT_FIRE)
	await wait_frames(1)
	check_eq(_noises_of(&"pistol_shot").size(), 0, "2: no shot while drawing")
	await wait_s(0.45)
	var draw_frames: int = _state_frame(Pistol.STATE_READY) - _state_frame(Pistol.STATE_DRAWING)
	check_near(draw_frames * FRAME, 0.4, 0.5 * FRAME, "2: draw takes 0.4 s")
	check_eq(_pistol.get_state(), Pistol.STATE_READY, "2: ready after the draw")
	check(_player.get_flag(Ids.PFLAG_PISTOL_DRAWN), "2: PFLAG_PISTOL_DRAWN set")
	check(_pistol.meshes.visible, "2: meshes visible while drawn")
	var parts: Array[Node] = _pistol.meshes.find_children("*", "GeometryInstance3D", true, false)
	parts.append_array(
		_pistol.muzzle_flash.sprite.find_children("*", "GeometryInstance3D", true, false)
	)
	check(parts.size() >= 15, "2: pistol, hand and sleeve meshes exist (%d)" % parts.size())
	var wrong: int = 0
	for node: Node in parts:
		var geometry: GeometryInstance3D = node as GeometryInstance3D
		if geometry.layers != Ids.render_bit(14):
			wrong += 1
		if geometry.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			wrong += 1
	check_eq(wrong, 0, "2: every viewmodel mesh on render layer 14 only, no shadow")
	await _check_rest_pose()
	# Holster.
	_clear_logs()
	_tap(Ids.ACT_PISTOL)
	await wait_frames(1)
	var holsters: Array[Dictionary] = _noises_of(&"pistol_draw")
	check_eq(holsters.size(), 1, "2: one holster noise")
	if holsters.size() == 1:
		check_near(float(holsters[0]["loudness"]), 0.05, 0.0001, "2: holster noise 0.05")
	var voice: Dictionary = _voice_of(&"pistol_draw")
	check_near(float(voice.get("pitch", 0.0)), 0.88, 0.88 * 0.045, "2: holster pitch 0.88")
	check_near(float(voice.get("volume_db", 0.0)), -23.0, 0.01, "2: holster at clip -20 dB - 3 dB")
	check_eq(_pistol.get_state(), Pistol.STATE_HOLSTERING, "2: holstering")
	await wait_s(0.4)
	var holster_frames: int = (
		_state_frame(Pistol.STATE_HOLSTERED) - _state_frame(Pistol.STATE_HOLSTERING)
	)
	check_near(holster_frames * FRAME, 0.3, 0.5 * FRAME, "2: holster takes 0.3 s")
	check(not _player.get_flag(Ids.PFLAG_PISTOL_DRAWN), "2: PFLAG_PISTOL_DRAWN cleared")
	check(not _pistol.meshes.visible, "2: meshes hidden after the holster")
	_tap(Ids.ACT_FIRE)
	await wait_frames(2)
	check_eq(_noises_of(&"pistol_shot").size(), 0, "2: no shot while holstered")


## level_art B5.1: muzzle at (0.07, -0.10, -0.24) in camera space; no part beyond 0.30 m.
func _check_rest_pose() -> void:
	await wait_s(0.4)
	var camera: Camera3D = _player.get_camera()
	var local_muzzle: Vector3 = (
		camera.global_transform.affine_inverse() * (_pistol.meshes.global_transform.origin)
	)
	check(
		local_muzzle.distance_to(Vector3(0.07, -0.10, -0.24)) < 0.006,
		"2: rest muzzle %s" % local_muzzle
	)
	var forward: Vector3 = -(camera.global_basis.inverse() * _pistol.meshes.global_basis).z
	check(forward.x < 0.0 and forward.z < -0.99, "2: barrel forward, toed in toward the centre")
	var farthest: float = 0.0
	for node: Node in _pistol.meshes.find_children("*", "MeshInstance3D", true, false):
		var part: MeshInstance3D = node as MeshInstance3D
		for vertex: Vector3 in part.mesh.get_faces():
			var point: Vector3 = part.global_transform * vertex
			farthest = maxf(farthest, point.distance_to(camera.global_position))
	check(farthest <= 0.305, "2: no part beyond 0.30 m of the camera (%.3f)" % farthest)


# ------------------------------------------------------------------ 3. the shot
func _test_shot() -> void:
	_place_stalker(30.0, 10.0)
	_set_wall(true)
	_player.global_position = Vector3.ZERO
	await _draw()
	await wait_frames(3)
	_clear_logs()
	_player.recoils.clear()
	var frame: int = Engine.get_physics_frames()
	_tap(Ids.ACT_FIRE)
	await wait_frames(1)
	var shots: Array[Dictionary] = _noises_of(&"pistol_shot")
	check_eq(shots.size(), 1, "3: one shot noise")
	if shots.size() == 1:
		check_near(float(shots[0]["loudness"]), 1.0, 0.0001, "3: shot noise 1.0")
		check(bool(shots[0]["house_wide"]), "3: the shot is house-wide")
		check_eq(int(shots[0]["frame"]), frame, "3: shot noise at the press")
		check(shots[0]["source"] == _player, "3: the shot's source is the player")
	check_eq(_pistol.get_magazine(), 1, "3: magazine 1 after the shot")
	check_eq(_player.get_magazine(), 1, "3: player mirrors magazine 1")
	check(_ammo_events.has(Vector2i(1, 0)), "3: ammo_changed(1, 0)")
	check_eq(_player.recoils.size(), 1, "3: add_recoil called once")
	if _player.recoils.size() == 1:
		check_eq(_player.recoils[0], Vector2(3.0, 0.3), "3: add_recoil(3, 0.3)")
	var light: OmniLight3D = _pistol.muzzle_flash.light
	check(light.visible, "3: flash light on")
	check_eq(light.light_cull_mask & 0xFFFFF, 0xFFFFF, "3: flash light reaches all layers")
	check_near(light.omni_range, 8.0, 0.001, "3: flash range 8 m")
	check(not light.shadow_enabled, "3: flash light casts no shadow")
	check(_pistol.muzzle_flash.sprite.visible, "3: flash sprite shown")
	check(_pistol.casing.emitting, "3: casing effect played")
	var dot: Node3D = _pistol.get_last_decal()
	check(dot.visible, "3: a miss marks the wall")
	check(
		absf(dot.global_position.z - (-4.9)) < 0.01,
		"3: soot dot on the wall face (%s)" % dot.global_position
	)
	var sprite: Node3D = _pistol.muzzle_flash.sprite
	check(
		sprite.global_position.distance_to(_pistol.muzzle.global_position) < 0.001,
		"3: flash quads at the muzzle, following the kick"
	)
	check(
		_pistol.muzzle.global_position.distance_to(_pistol.meshes.global_position) < 0.001,
		"3: the Muzzle marker rides on the gun"
	)
	var off_frame: int = -1
	for i: int in 12:
		await wait_frames(1)
		if not light.visible and off_frame < 0:
			off_frame = Engine.get_physics_frames()
	check(off_frame > 0, "3: flash light off again")
	check((off_frame - frame) * FRAME <= 0.15, "3: flash off within 0.15 s")
	check((off_frame - frame) * FRAME >= 0.07, "3: flash on for about 0.08 s")
	check(not _pistol.muzzle_flash.sprite.visible, "3: flash sprite gone")
	var rings: Array[Dictionary] = _sounds_of(&"ear_ring")
	check_eq(rings.size(), 1, "3: ear ring played once")
	check_eq(_noises_of(&"ear_ring").size(), 0, "3: the ear ring is a layer, no noise event")
	if rings.size() == 1:
		check_near(
			(int(rings[0]["frame"]) - frame) * FRAME, 0.05, 0.5 * FRAME, "3: ear ring at 0.05 s"
		)
	await wait_s(0.5)
	var casings: Array[Dictionary] = _noises_of(&"casing_hard")
	check_eq(casings.size(), 1, "3: hard casing on wood")
	check_eq(_noises_of(&"casing_soft").size(), 0, "3: no soft casing on wood")
	if casings.size() == 1:
		check_near(float(casings[0]["loudness"]), 0.06, 0.0001, "3: casing noise 0.06")
		check_near(
			(int(casings[0]["frame"]) - frame) * FRAME, 0.5, 0.5 * FRAME, "3: casing 0.5 s later"
		)
		var at: Vector3 = casings[0]["position"] as Vector3
		check(at.distance_to(_player.get_feet_position()) < 0.01, "3: casing at the feet")
	check_near(
		float(_voice_of(&"casing_hard").get("pitch", 0.0)),
		0.90,
		0.90 * 0.065,
		"3: wood casing pitch 0.90"
	)
	# Carpet patch.
	_player.global_position = Vector3(5.0, 0.0, 0.0)
	_clear_logs()
	await _fire()
	var second: Array[Dictionary] = _noises_of(&"pistol_shot")
	check_eq(second.size(), 1, "3: second shot")
	frame = int(second[0]["frame"]) if second.size() == 1 else -1000
	check_eq(_pistol.get_magazine(), 0, "3: magazine 0 after the second shot")
	check(_pistol.slide.position.z > 0.06, "3: slide locked back on the empty magazine")
	await wait_s(0.55)
	var soft: Array[Dictionary] = _noises_of(&"casing_soft")
	check_eq(soft.size(), 1, "3: soft casing on carpet")
	check_eq(_noises_of(&"casing_hard").size(), 0, "3: no hard casing on carpet")
	if soft.size() == 1:
		check_near(float(soft[0]["loudness"]), 0.06, 0.0001, "3: carpet casing noise 0.06")
		check_near(
			(int(soft[0]["frame"]) - frame) * FRAME,
			0.5,
			0.5 * FRAME,
			"3: carpet casing 0.5 s later"
		)
	_player.global_position = Vector3.ZERO
	_set_wall(false)


# ------------------------------------------------------------------ 4. aim assist
func _test_aim_assist() -> void:
	await _reload_full()
	check_eq(_pistol.get_magazine(), 4, "4: full magazine after the reload")
	_clear_logs()
	_place_stalker(3.0, 10.0)
	await _fire()
	check_eq(_hits.size(), 1, "4: 3 degrees off centre -> hit")
	check_eq(_pistol.impact.amount, 6, "4: six specks on the stalker")
	_clear_logs()
	_place_stalker(6.0, 10.0)
	await _fire()
	check_eq(_hits.size(), 0, "4: 6 degrees off centre -> no hit")
	_clear_logs()
	_place_stalker(0.0, 10.0)
	_set_wall(true)
	await wait_frames(2)
	await _fire()
	check_eq(_hits.size(), 0, "4: wall in between -> no hit")
	check_eq(_noises_of(&"pistol_shot").size(), 1, "4: the shot behind the wall still sounds")
	_set_wall(false)
	await wait_frames(2)
	_clear_logs()
	_place_stalker(0.0, 19.0)
	await _fire()
	check_eq(_hits.size(), 0, "4: 19 m away -> no hit")
	check_eq(_pistol.get_magazine(), 0, "4: four rounds fired")
	await _reload_full()
	_clear_logs()
	_place_stalker(0.0, 17.0)
	await _fire()
	check_eq(_hits.size(), 1, "4: control: straight ahead at 17 m -> hit")
	# Only the top aim point is in the cone, 3.4 degrees low: aimed before the 3 degree recoil kick.
	_clear_logs()
	_place_stalker(0.0, 10.0)
	_stalker.global_position.y = -0.9
	await _fire()
	check_eq(_hits.size(), 1, "4: the aim is taken before the recoil kick")
	_stalker.global_position.y = 0.0


# ------------------------------------------------------------------ 5. minimum interval
func _test_interval() -> void:
	await wait_s(0.7)
	_clear_logs()
	var before: int = _pistol.get_magazine()
	var first: int = Engine.get_physics_frames()
	_tap(Ids.ACT_FIRE)
	await wait_s(0.2)
	_tap(Ids.ACT_FIRE)
	await wait_frames(2)
	check_eq(_noises_of(&"pistol_shot").size(), 1, "5: two presses 0.2 s apart fire once")
	check_eq(_pistol.get_magazine(), before - 1, "5: one round used")
	await wait_s(0.36)
	_tap(Ids.ACT_FIRE)
	await wait_frames(1)
	var shots: Array[Dictionary] = _noises_of(&"pistol_shot")
	check_eq(shots.size(), 2, "5: fires again once 0.6 s have passed")
	if shots.size() == 2:
		check(
			(int(shots[1]["frame"]) - first) * FRAME >= 0.6 - 0.001, "5: second shot >= 0.6 s later"
		)


# ------------------------------------------------------------------ 6. dry fire
func _test_dry_fire() -> void:
	_place_stalker(0.0, 10.0)
	while _pistol.get_magazine() > 0:
		await _fire()
	await wait_s(0.7)
	_clear_logs()
	_tap(Ids.ACT_FIRE)
	await wait_frames(1)
	var dries: Array[Dictionary] = _noises_of(&"pistol_dry")
	check_eq(dries.size(), 1, "6: dry click on an empty magazine")
	if dries.size() == 1:
		check_near(float(dries[0]["loudness"]), 0.10, 0.0001, "6: dry click noise 0.10")
	check_eq(_noises_of(&"pistol_shot").size(), 0, "6: no shot on an empty magazine")
	check_eq(_hits.size(), 0, "6: no hit on an empty magazine")
	check(not _pistol.muzzle_flash.light.visible, "6: no flash on a dry click")
	check_eq(_pistol.get_magazine(), 0, "6: magazine stays 0")
	await wait_s(0.7)
	_tap(Ids.ACT_FIRE)
	await wait_frames(1)
	check_eq(_noises_of(&"pistol_dry").size(), 2, "6: every press on empty clicks")


# ------------------------------------------------------------------ 7. reload
func _test_reload() -> void:
	Inventory.remove_item(Ids.ITEM_AMMO, Inventory.count(Ids.ITEM_AMMO))
	Inventory.add_item(Ids.ITEM_AMMO, 2)
	await wait_s(0.7)
	_clear_logs()
	var frame: int = Engine.get_physics_frames()
	_tap(Ids.ACT_RELOAD)
	await wait_frames(1)
	check_eq(_pistol.get_state(), Pistol.STATE_RELOADING, "7: reloading")
	check(_player.get_flag(Ids.PFLAG_RELOADING), "7: PFLAG_RELOADING set")
	var outs: Array[Dictionary] = _noises_of(&"reload_mag_out")
	check_eq(outs.size(), 1, "7: magazine-out noise")
	if outs.size() == 1:
		check_near(float(outs[0]["loudness"]), 0.25, 0.0001, "7: reload noise 0.25")
		check_eq(int(outs[0]["frame"]), frame, "7: reload noise at the press")
	await wait_s(0.4)
	check(_all_below_frame(), "7: the gun is out of the bottom of the frame by 0.3 s")
	await wait_s(0.6)
	check(_all_below_frame(), "7: the gun stays out of frame mid-reload")
	await wait_s(1.0)
	check_eq(_pistol.get_magazine(), 0, "7: rounds not moved before 2.2 s")
	await wait_s(0.3)
	var ready_frames: int = _state_frame(Pistol.STATE_READY) - _state_frame(Pistol.STATE_RELOADING)
	check_near(ready_frames * FRAME, 2.2, 0.5 * FRAME, "7: reload takes 2.2 s")
	check_eq(_pistol.get_magazine(), 2, "7: magazine +2")
	check_eq(Inventory.count(Ids.ITEM_AMMO), 0, "7: reserve 0")
	check(not _player.get_flag(Ids.PFLAG_RELOADING), "7: PFLAG_RELOADING cleared")
	check(_ammo_events.has(Vector2i(2, 0)), "7: ammo_changed(2, 0)")
	check_eq(_noises.size(), 1, "7: the reload's one noise event")
	var ins: Array[Dictionary] = _sounds_of(&"reload_mag_in")
	var slides: Array[Dictionary] = _sounds_of(&"reload_slide")
	check_eq(ins.size(), 1, "7: magazine-in layer")
	check_eq(slides.size(), 1, "7: slide layer")
	if ins.size() == 1:
		check_near(
			(int(ins[0]["frame"]) - frame) * FRAME, 1.2, 0.5 * FRAME, "7: magazine in at 1.2 s"
		)
	if slides.size() == 1:
		check_near(
			(int(slides[0]["frame"]) - frame) * FRAME, 1.95, 0.5 * FRAME, "7: slide at 1.95 s"
		)
	check(_pistol.slide.position.z < 0.06, "7: slide forward after the reload")
	_clear_logs()
	_tap(Ids.ACT_RELOAD)
	await wait_s(0.3)
	check_eq(_pistol.get_state(), Pistol.STATE_READY, "7: no reload with 0 reserve")
	check_eq(_noises.size(), 0, "7: no reload noise with 0 reserve")
	check_eq(_gun_sound_count(), 0, "7: no reload sound with 0 reserve")
	await _test_reload_partial()


## Reload moves only what fits (magazine 4), and does nothing with a full magazine.
func _test_reload_partial() -> void:
	Inventory.add_item(Ids.ITEM_AMMO, 8)
	await _fire()
	check_eq(_pistol.get_magazine(), 1, "7: one round left before the partial reload")
	await wait_s(0.7)
	_tap(Ids.ACT_RELOAD)
	await wait_s(2.3)
	check_eq(_pistol.get_magazine(), 4, "7: reload fills the magazine to 4")
	check_eq(Inventory.count(Ids.ITEM_AMMO), 5, "7: three rounds taken from a reserve of 8")
	_clear_logs()
	_tap(Ids.ACT_RELOAD)
	await wait_frames(3)
	check_eq(_pistol.get_state(), Pistol.STATE_READY, "7: no reload with a full magazine")
	check_eq(_noises.size(), 0, "7: no reload noise with a full magazine")
	await _test_casing_surfaces()


## sound.md 5: casing_hard pitch by surface (tile 1.10, concrete 1.00, stairs 0.95).
func _test_casing_surfaces() -> void:
	var patch: FloorSurface = $CarpetPatch as FloorSurface
	_player.global_position = Vector3(5.0, 0.0, 0.0)
	for row: Array in [["tile", 1.10], ["concrete", 1.0], ["stairs", 0.95]]:
		patch.surface_id = String(row[0])
		_clear_logs()
		await _fire()
		await wait_s(0.55)
		check_eq(_noises_of(&"casing_hard").size(), 1, "3: hard casing on %s" % row[0])
		check_near(
			float(_voice_of(&"casing_hard").get("pitch", 0.0)),
			float(row[1]),
			float(row[1]) * 0.065,
			"3: casing pitch on %s" % row[0]
		)
	patch.surface_id = "carpet"
	_player.global_position = Vector3.ZERO
	check_eq(_pistol.get_magazine(), 1, "3: one round left for the gate checks")


## True when every vertex of the gun, hand and sleeve is below the bottom edge of the camera's view.
func _all_below_frame() -> bool:
	var camera: Camera3D = _player.get_camera()
	var limit: float = tan(deg_to_rad(camera.fov * 0.5))
	var inverse: Transform3D = camera.global_transform.affine_inverse()
	for node: Node in _pistol.meshes.find_children("*", "MeshInstance3D", true, false):
		var part: MeshInstance3D = node as MeshInstance3D
		for vertex: Vector3 in part.mesh.get_faces():
			var local: Vector3 = inverse * (part.global_transform * vertex)
			if local.z < 0.0 and -local.y < -local.z * limit:
				return false
	return true


# ------------------------------------------------------------------ 8. fire gates
func _test_gates() -> void:
	Inventory.add_item(Ids.ITEM_AMMO, 8)
	await wait_s(0.7)
	check(_pistol.get_magazine() > 0, "8: rounds in the magazine for the gate checks")
	# Sprint.
	_clear_logs()
	_player.set_movement_state(Ids.MOVE_SPRINT)
	_tap(Ids.ACT_FIRE)
	await wait_frames(2)
	_tap(Ids.ACT_RELOAD)
	await wait_frames(2)
	check_eq(_noises.size(), 0, "8: no shot and no reload while sprinting")
	check_eq(_pistol.get_state(), Pistol.STATE_READY, "8: still ready while sprinting")
	_player.set_movement_state(Ids.MOVE_IDLE)
	# PFLAG_RELOADING set by someone else.
	_player.set_flag(Ids.PFLAG_RELOADING, true)
	_tap(Ids.ACT_FIRE)
	await wait_frames(2)
	check_eq(_noises_of(&"pistol_shot").size(), 0, "8: no shot while PFLAG_RELOADING")
	_player.set_flag(Ids.PFLAG_RELOADING, false)
	# While reloading; then sprint cancels the reload (no rounds moved, no later layers).
	var magazine: int = _pistol.get_magazine()
	var reserve: int = Inventory.count(Ids.ITEM_AMMO)
	_tap(Ids.ACT_RELOAD)
	await wait_s(0.5)
	_tap(Ids.ACT_FIRE)
	await wait_frames(2)
	check_eq(_noises_of(&"pistol_shot").size(), 0, "8: no shot while reloading")
	_player.set_movement_state(Ids.MOVE_SPRINT)
	await wait_frames(2)
	check_eq(_pistol.get_state(), Pistol.STATE_READY, "8: sprint cancels the reload")
	check(not _player.get_flag(Ids.PFLAG_RELOADING), "8: PFLAG_RELOADING cleared by the cancel")
	await wait_s(2.0)
	check_eq(_pistol.get_magazine(), magazine, "8: no rounds moved by a cancelled reload")
	check_eq(Inventory.count(Ids.ITEM_AMMO), reserve, "8: reserve kept by a cancelled reload")
	check_eq(_sounds_of(&"reload_mag_in").size(), 0, "8: no magazine-in after the cancel")
	check_eq(_sounds_of(&"reload_slide").size(), 0, "8: no slide after the cancel")
	_player.set_movement_state(Ids.MOVE_IDLE)
	# Reading (the tree is paused).
	_clear_logs()
	Game.open_note(Ids.ITEM_NOTE_01)
	check_eq(Game.state, Ids.STATE_READING, "8: reading")
	await wait_frames(2)
	check(not _pistol.can_fire(), "8: cannot fire while reading")
	_tap(Ids.ACT_FIRE)
	await wait_frames(3)
	Game.close_note()
	await wait_frames(3)
	check_eq(_noises_of(&"pistol_shot").size(), 0, "8: no shot while reading")
	check_eq(_gun_sound_count(), 0, "8: no gun sound while reading")
	# Control: the gates open again.
	await wait_s(0.1)
	_tap(Ids.ACT_FIRE)
	await wait_frames(1)
	check_eq(_noises_of(&"pistol_shot").size(), 1, "8: control: fires once the gates are open")


# ------------------------------------------------------------------ 8. hiding
func _test_hiding() -> void:
	await wait_s(0.7)
	_clear_logs()
	_player.enter_hiding(_spot)
	await wait_frames(1)
	check_eq(_pistol.get_state(), Pistol.STATE_HOLSTERED, "8: entering hiding holsters it")
	check(not _player.get_flag(Ids.PFLAG_PISTOL_DRAWN), "8: not drawn while hiding")
	check(not _pistol.meshes.visible, "8: meshes hidden while hiding")
	check_eq(_gun_sound_count(), 0, "8: the forced holster makes no sound")
	check_eq(_noises.size(), 0, "8: the forced holster makes no noise")
	_tap(Ids.ACT_FIRE)
	await wait_frames(2)
	_tap(Ids.ACT_PISTOL)
	await wait_s(0.5)
	check_eq(_pistol.get_state(), Pistol.STATE_HOLSTERED, "8: cannot draw while hiding")
	check_eq(_gun_sound_count(), 0, "8: nothing fires or sounds while hiding")
	_player.exit_hiding()
	await wait_frames(2)
	# Hiding during a reload cancels it.
	await _draw()
	if Inventory.count(Ids.ITEM_AMMO) == 0:
		Inventory.add_item(Ids.ITEM_AMMO, 4)
	var magazine: int = _pistol.get_magazine()
	var reserve: int = Inventory.count(Ids.ITEM_AMMO)
	_tap(Ids.ACT_RELOAD)
	await wait_s(0.5)
	check_eq(_pistol.get_state(), Pistol.STATE_RELOADING, "8: reloading before hiding")
	_clear_logs()
	_player.enter_hiding(_spot)
	await wait_frames(1)
	check_eq(_pistol.get_state(), Pistol.STATE_HOLSTERED, "8: hiding during a reload holsters it")
	check(not _player.get_flag(Ids.PFLAG_RELOADING), "8: hiding clears PFLAG_RELOADING")
	await wait_s(2.0)
	check_eq(_pistol.get_magazine(), magazine, "8: hiding moves no rounds")
	check_eq(Inventory.count(Ids.ITEM_AMMO), reserve, "8: hiding keeps the reserve")
	check_eq(_gun_sound_count(), 0, "8: no reload layer after hiding")
	_player.exit_hiding()
	await wait_frames(2)


# ------------------------------------------------------------------ 8. end states
func _test_end_states() -> void:
	# Death: a casing still in the air when the player dies never lands; nothing fires after.
	await _draw()
	if _pistol.get_magazine() == 0:
		await _reload_full()
	await wait_s(0.7)
	_clear_logs()
	_tap(Ids.ACT_FIRE)
	await wait_frames(1)
	check_eq(_noises_of(&"pistol_shot").size(), 1, "8: shot before the death")
	await wait_s(0.2)
	_clear_logs()
	Game.kill_player(Ids.DEATH_HEARD)
	await wait_frames(1)
	_tap(Ids.ACT_FIRE)
	_tap(Ids.ACT_RELOAD)
	_tap(Ids.ACT_PISTOL)
	check(not _pistol.can_fire(), "8: cannot fire after player_died")
	await wait_s(1.5)
	check_eq(_gun_sound_count(), 0, "8: nothing sounds after player_died (no casing)")
	check_eq(_noises.size(), 0, "8: no noise after player_died")
	check(not _pistol.meshes.visible, "8: viewmodel hidden after death")
	# A new run loses the pistol until it is found again.
	begin_test_run()
	await wait_frames(2)
	check_eq(_pistol.get_state(), Pistol.STATE_ABSENT, "8: a new run starts without the pistol")
	Inventory.add_item(Ids.ITEM_PISTOL)
	check_eq(_pistol.get_magazine(), 2, "8: found again with 2 rounds")
	await _draw()
	check_eq(_pistol.get_state(), Pistol.STATE_READY, "8: drawn again in the new run")
	# Escape one frame after a shot: no ear ring, no casing.
	_clear_logs()
	_tap(Ids.ACT_FIRE)
	await wait_frames(1)
	check_eq(_noises_of(&"pistol_shot").size(), 1, "8: shot before the escape")
	_clear_logs()
	Game.escape()
	await wait_frames(1)
	_tap(Ids.ACT_FIRE)
	check(not _pistol.can_fire(), "8: cannot fire after player_escaped")
	await wait_s(1.0)
	check_eq(_gun_sound_count(), 0, "8: nothing sounds after player_escaped (no ring, no casing)")
	check_eq(_noises.size(), 0, "8: no noise after player_escaped")
	check(not _pistol.muzzle_flash.light.visible, "8: flash cut at the escape")
