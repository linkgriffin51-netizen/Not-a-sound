class_name Pistol
extends Node3D
## The pistol (tech.md 5.5; brief 5.4, 6.6; sound.md 5; level_art B5.1, B5.3): pickup gate, draw and
## holster, the shot with aim assist, recoil, muzzle flash and casing, dry fire, the staged reload, the
## right-hand poses and the fire gates. Works as a child of any node at the camera of a PlayerBase (the
## player's Head/Camera/Viewmodel/WeaponMount): it finds its player through Game.player and never names a
## player class. The magazine lives here and is mirrored with player.set_magazine. Logic and every timed
## sound run in the physics frame (pausable); poses are smoothed in _process.

signal state_changed(state: StringName, previous: StringName)
signal fired(hit: bool)
signal dry_fired
signal reload_started
signal reload_finished(rounds_moved: int)
signal reload_cancelled

const STATE_ABSENT: StringName = &"absent"
const STATE_HOLSTERED: StringName = &"holstered"
const STATE_DRAWING: StringName = &"drawing"
const STATE_READY: StringName = &"ready"
const STATE_HOLSTERING: StringName = &"holstering"
const STATE_RELOADING: StringName = &"reloading"

@export_group("Sound hooks (sound.md 5, Appendix A)")
@export var sfx_shot: StringName = &"pistol_shot"
@export var sfx_ear_ring: StringName = &"ear_ring"
@export var sfx_dry: StringName = &"pistol_dry"
@export var sfx_reload_out: StringName = &"reload_mag_out"
@export var sfx_reload_in: StringName = &"reload_mag_in"
@export var sfx_reload_slide: StringName = &"reload_slide"
@export var sfx_casing_hard: StringName = &"casing_hard"
@export var sfx_casing_soft: StringName = &"casing_soft"
@export var sfx_draw: StringName = &"pistol_draw"

@export_group("Noise loudness (brief 6.3)")
@export var shot_loudness: float = 1.0
@export var draw_loudness: float = 0.05
@export var dry_loudness: float = 0.10
@export var reload_loudness: float = 0.25
@export var casing_loudness: float = 0.06

@export_group("Sound timing and levels (sound.md 5)")
@export var draw_pitch: float = 1.0
@export var holster_pitch: float = 0.88
@export var holster_db: float = -3.0
@export var ear_ring_delay_s: float = 0.05
@export var casing_delay_s: float = 0.5
@export var reload_in_at_s: float = 1.2
@export var reload_slide_at_s: float = 1.95
## Casing pitch by floor surface; surfaces in casing_soft_surfaces play sfx_casing_soft.
@export var casing_pitches: Dictionary = {
	&"wood": 0.90, &"stairs": 0.95, &"concrete": 1.0, &"debris": 1.0, &"tile": 1.10, &"carpet": 1.0
}
@export var casing_soft_surfaces: Array[StringName] = [&"carpet"]

@export_group("Rules (brief 5.4)")
@export var magazine_size: int = 4
@export var rounds_when_found: int = 2
@export var draw_s: float = 0.4
@export var holster_s: float = 0.3
@export var shot_interval_s: float = 0.6
@export var reload_s: float = 2.2
@export var range_m: float = 18.0
@export var aim_cone_deg: float = 4.0
## Line of sight for the hit test: world + doors.
@export_flags_3d_physics var aim_mask: int = 3
@export var recoil_deg: float = 3.0
@export var recoil_recover_s: float = 0.3

@export_group("Rest pose (level_art B5.1, camera space)")
@export var rest_muzzle: Vector3 = Vector3(0.07, -0.10, -0.24)
@export var toe_in_deg: float = 3.0
@export var roll_in_deg: float = 4.0
## Pivot of the pitch poses in the gun's own frame (origin = muzzle, -Z = barrel): the grip.
@export var grip_pivot: Vector3 = Vector3(0.0, -0.045, 0.09)

@export_group("Poses (level_art B5.1)")
@export var draw_drop_m: float = 0.12
@export var draw_pitch_deg: float = 40.0
@export var fire_slide_m: float = 0.012
@export var fire_slide_s: float = 0.06
@export var fire_kick_deg: float = 6.0
@export var fire_kick_back_m: float = 0.015
@export var fire_settle_s: float = 0.3
@export var dry_dip_deg: float = 1.0
@export var dry_dip_s: float = 0.1
@export var hammer_drop_m: float = 0.003
## Reload: the gun drops and tips down out of the bottom of the frame by reload_out_s, starts back up at
## reload_back_from_s (in frame again at about 1.9 s), the slide snaps at reload_snap_s, settled at reload_s.
@export var reload_drop_m: float = 0.12
@export var reload_pitch_deg: float = 40.0
@export var reload_out_s: float = 0.3
@export var reload_back_from_s: float = 1.6
@export var reload_snap_s: float = 2.0
@export var reload_return_s: float = 0.3
@export var sprint_drop_m: float = 0.03
@export var sprint_tilt_deg: float = 15.0
@export var sprint_blend_s: float = 0.2

@export_group("Sway, bob, drift (level_art B5.2, both hands)")
@export var trail_lag_s: float = 0.05
@export var trail_max_m: float = 0.01
@export var trail_m_per_deg: float = 0.002
@export var bob_walk_m: float = 0.006
@export var bob_sprint_m: float = 0.012
@export var bob_return_s: float = 0.3
@export var drift_m: float = 0.002
@export var drift_hz: float = 0.25

@export_group("Impacts (level_art B5.3, P1)")
@export var impact_house_amount: int = 4
@export var impact_house_color: Color = Color("a39c88")
@export var impact_stalker_amount: int = 6
@export var impact_stalker_color: Color = Color("050608")
@export var decal_offset_m: float = 0.002

var _state: StringName = STATE_ABSENT
var _state_time_s: float = 0.0
var _magazine: int = 0
var _cooldown_s: float = 0.0
var _ended: bool = false
var _player: PlayerBase = null
var _pending_fire: bool = false
var _pending_reload: bool = false
var _pending_toggle: bool = false
var _casing_left_s: float = -1.0
var _ear_left_s: float = -1.0
var _ear_handle: int = -1
var _reload_in_done: bool = false
var _reload_slide_done: bool = false
var _reload_snap_done: bool = false
var _slide_locked: bool = false
var _hammer_down: bool = false
var _since_shot_s: float = 10.0
var _since_dry_s: float = 10.0
var _reload_drop: float = 0.0
var _sprint_t: float = 0.0
var _rest: Transform3D = Transform3D.IDENTITY
var _slide_rest: Vector3 = Vector3.ZERO
var _hammer_rest: Vector3 = Vector3.ZERO
var _trail_basis: Quaternion = Quaternion.IDENTITY
var _trail_ready: bool = false
var _trail_offset: Vector3 = Vector3.ZERO
var _bob_amount: float = 0.0
var _bob_time_s: float = 10.0
var _drift_time_s: float = 0.0
var _next_decal: int = 0

@onready var meshes: Node3D = $Meshes as Node3D
@onready var slide: Node3D = $Meshes/Slide as Node3D
@onready var hammer: Node3D = $Meshes/Hammer as Node3D
@onready var muzzle: Marker3D = $Muzzle as Marker3D
@onready var muzzle_flash: MuzzleFlash = $MuzzleFlash as MuzzleFlash
@onready var casing: FxBurst = $Casing as FxBurst
@onready var impact: FxBurst = $Impact as FxBurst
@onready var impact_decals: Node3D = $ImpactDecals as Node3D


func _ready() -> void:
	_rest = rest_transform()
	_slide_rest = slide.position
	_hammer_rest = hammer.position
	muzzle.transform = _rest
	muzzle_flash.sprite.transform = _rest
	_apply_viewmodel_layers()
	_clear_decals()
	Controls.action_pressed.connect(_on_action_pressed)
	Inventory.item_added.connect(_on_item_added)
	Inventory.changed.connect(_on_inventory_changed)
	Game.player_died.connect(_on_player_died)
	Game.player_escaped.connect(_on_player_escaped)
	Game.run_started.connect(_on_run_started)
	if Inventory.has_item(Ids.ITEM_PISTOL):
		_found()
	_update_visibility()
	meshes.transform = _rest


func _physics_process(delta: float) -> void:
	_bind_player()
	if _state == STATE_ABSENT or _player == null:
		_clear_pending_actions()
		return
	_state_time_s += delta
	_cooldown_s = maxf(_cooldown_s - delta, 0.0)
	_check_forced_holster()
	_advance_state()
	_advance_delayed_sounds(delta)
	_handle_pending_actions()
	_update_visibility()


func _process(delta: float) -> void:
	_since_shot_s += delta
	_since_dry_s += delta
	_bob_time_s += delta
	_drift_time_s += delta
	_update_visibility()
	if _state == STATE_ABSENT or _state == STATE_HOLSTERED:
		return
	_update_pose(delta)


## The rest pose of the Meshes node: muzzle at rest_muzzle, toed in and rolled inward.
func rest_transform() -> Transform3D:
	var yaw: Basis = Basis(Vector3.UP, deg_to_rad(toe_in_deg))
	var roll: Basis = Basis(Vector3.BACK, deg_to_rad(roll_in_deg))
	return Transform3D(yaw * roll, rest_muzzle)


func get_state() -> StringName:
	return _state


func get_magazine() -> int:
	return _magazine


## True from the start of the draw to the end of the holster (PFLAG_PISTOL_DRAWN).
func is_drawn() -> bool:
	return (
		_state == STATE_DRAWING
		or _state == STATE_READY
		or _state == STATE_RELOADING
		or _state == STATE_HOLSTERING
	)


func is_reloading() -> bool:
	return _state == STATE_RELOADING


## Every fire gate of brief 5.4: ready, 0.6 s since the last shot, playing, not hiding, sprinting or
## reloading.
func can_fire() -> bool:
	if _state != STATE_READY or _cooldown_s > 0.0 or not _usable():
		return false
	if _player.get_flag(Ids.PFLAG_RELOADING):
		return false
	return _player.get_movement_state() != Ids.MOVE_SPRINT


func can_reload() -> bool:
	if _state != STATE_READY or not _usable():
		return false
	if _player.get_movement_state() == Ids.MOVE_SPRINT:
		return false
	return _magazine < magazine_size and Inventory.count(Ids.ITEM_AMMO) > 0


# ------------------------------------------------------------------ state flow
func _found() -> void:
	_magazine = rounds_when_found
	_slide_locked = false
	_hammer_down = false
	_set_state(STATE_HOLSTERED)
	_report_magazine()


func _set_state(new_state: StringName) -> void:
	if new_state == _state:
		return
	var previous: StringName = _state
	_state = new_state
	_state_time_s = 0.0
	if _player != null:
		_player.set_flag(Ids.PFLAG_PISTOL_DRAWN, is_drawn())
		_player.set_flag(Ids.PFLAG_RELOADING, new_state == STATE_RELOADING)
	state_changed.emit(new_state, previous)


func _advance_state() -> void:
	match _state:
		STATE_DRAWING:
			if _state_time_s >= draw_s - 0.0001:
				_set_state(STATE_READY)
		STATE_HOLSTERING:
			if _state_time_s >= holster_s - 0.0001:
				_set_state(STATE_HOLSTERED)
		STATE_RELOADING:
			_advance_reload()


func _usable() -> bool:
	if _ended or _player == null or not Game.is_playing():
		return false
	return not _player.is_hiding() and _player.get_movement_state() != Ids.MOVE_HIDING


## Hiding holsters at once without a sound (sound.md 4.7); starting to sprint cancels a reload.
func _check_forced_holster() -> void:
	var hiding: bool = _player.is_hiding() or _player.get_movement_state() == Ids.MOVE_HIDING
	if hiding and _state != STATE_HOLSTERED:
		_holster_now()
	elif _state == STATE_RELOADING and _player.get_movement_state() == Ids.MOVE_SPRINT:
		_cancel_reload(STATE_READY)


func _holster_now() -> void:
	if _state == STATE_RELOADING:
		_cancel_reload(STATE_HOLSTERED)
	_set_state(STATE_HOLSTERED)
	muzzle_flash.cut()


func _clear_pending_actions() -> void:
	_pending_fire = false
	_pending_reload = false
	_pending_toggle = false


func _handle_pending_actions() -> void:
	if _pending_toggle:
		_toggle()
	if _pending_reload:
		_start_reload()
	if _pending_fire:
		_fire()
	_clear_pending_actions()


func _toggle() -> void:
	if not _usable():
		return
	if _state == STATE_HOLSTERED:
		# tech.md 5.5: drawn only "when allowed" - not while sprinting (brief 5.4).
		if _player.get_movement_state() == Ids.MOVE_SPRINT:
			return
		_set_state(STATE_DRAWING)
		Sfx.play_noise(sfx_draw, muzzle.global_position, _player, draw_loudness, 0.0, draw_pitch)
	elif _state == STATE_READY:
		_set_state(STATE_HOLSTERING)
		Sfx.play_noise(
			sfx_draw, muzzle.global_position, _player, draw_loudness, holster_db, holster_pitch
		)


# ------------------------------------------------------------------ the shot
func _fire() -> void:
	if not can_fire():
		return
	_cooldown_s = shot_interval_s
	if _magazine <= 0:
		_dry_fire()
		return
	_magazine -= 1
	_report_magazine()
	var camera: Camera3D = _player.get_camera()
	Sfx.play_noise(sfx_shot, muzzle.global_position, _player, shot_loudness)
	# The hit test aims along the camera as it was when FIRE went down, before the recoil kick.
	var hit: bool = _hit_test(camera)
	_ear_left_s = ear_ring_delay_s
	_casing_left_s = casing_delay_s
	muzzle_flash.flash(muzzle.transform)
	_player.add_recoil(recoil_deg, recoil_recover_s)
	casing.play()
	_since_shot_s = 0.0
	_hammer_down = false
	if _magazine == 0:
		_slide_locked = true
	fired.emit(hit)


func _dry_fire() -> void:
	Sfx.play_noise(sfx_dry, muzzle.global_position, _player, dry_loudness)
	_since_dry_s = 0.0
	_hammer_down = true
	dry_fired.emit()


## Aim assist (tech.md 5.5): the first aim point within range, within the cone of the camera forward
## and in clear line of sight takes the hit; apply_hit once. A miss marks the house where it struck.
func _hit_test(camera: Camera3D) -> bool:
	var origin: Vector3 = _player.get_eye_position()
	var forward: Vector3 = _player.get_look_direction()
	if camera != null:
		origin = camera.global_position
		forward = -camera.global_basis.z.normalized()
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var stalker: StalkerBase = Game.stalker
	if stalker != null and is_instance_valid(stalker):
		for point: Vector3 in stalker.get_aim_points():
			if _point_in_aim(space, origin, forward, point):
				stalker.apply_hit(origin)
				impact.amount = impact_stalker_amount
				impact.color = impact_stalker_color
				impact.play_at(point)
				return true
	_mark_house(space, origin, forward)
	return false


func _point_in_aim(
	space: PhysicsDirectSpaceState3D, origin: Vector3, forward: Vector3, point: Vector3
) -> bool:
	var to_point: Vector3 = point - origin
	var distance: float = to_point.length()
	if distance > range_m or distance < 0.001:
		return false
	if rad_to_deg(forward.angle_to(to_point)) > aim_cone_deg:
		return false
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		origin, point, aim_mask
	)
	return space.intersect_ray(query).is_empty()


func _mark_house(space: PhysicsDirectSpaceState3D, origin: Vector3, forward: Vector3) -> void:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		origin, origin + forward * range_m, aim_mask
	)
	var result: Dictionary = space.intersect_ray(query)
	if result.is_empty():
		return
	var point: Vector3 = result["position"] as Vector3
	var normal: Vector3 = result["normal"] as Vector3
	impact.amount = impact_house_amount
	impact.color = impact_house_color
	impact.play_at(point + normal * 0.02)
	var up: Vector3 = Vector3.UP if absf(normal.dot(Vector3.UP)) < 0.95 else Vector3.FORWARD
	var dot: Node3D = get_last_decal(true)
	dot.global_transform = Transform3D(
		Basis.looking_at(-normal, up), point + normal * decal_offset_m
	)
	dot.visible = true


## The soot dot placed by the last miss (or, with `advance`, the next one to use: the oldest).
func get_last_decal(advance: bool = false) -> Node3D:
	var count: int = impact_decals.get_child_count()
	if advance:
		_next_decal = (_next_decal + 1) % count
	return impact_decals.get_child(_next_decal) as Node3D


func _clear_decals() -> void:
	for child: Node in impact_decals.get_children():
		var dot: Node3D = child as Node3D
		dot.top_level = true
		dot.visible = false


func _advance_delayed_sounds(delta: float) -> void:
	if _ear_left_s >= 0.0:
		_ear_left_s -= delta
		if _ear_left_s <= 0.0001:
			_ear_left_s = -1.0
			# Restarts if it is already ringing (manifest trigger).
			if _ear_handle > 0:
				Sfx.stop(_ear_handle)
			_ear_handle = Sfx.play(sfx_ear_ring)
	if _casing_left_s >= 0.0:
		_casing_left_s -= delta
		if _casing_left_s <= 0.0001:
			_casing_left_s = -1.0
			_land_casing()


## The casing lands on the floor under the player: hard or soft group, pitch by surface (sound.md 5).
func _land_casing() -> void:
	var feet: Vector3 = _player.get_feet_position()
	var hit: SurfaceProbe.Hit = SurfaceProbe.probe(get_world_3d().direct_space_state, feet)
	var surface: StringName = hit.surface_id
	var group: StringName = sfx_casing_hard
	var pitch: float = float(casing_pitches.get(surface, 1.0))
	if casing_soft_surfaces.has(surface):
		group = sfx_casing_soft
		pitch = 1.0
	Sfx.play_noise(group, feet, _player, casing_loudness, 0.0, pitch)


# ------------------------------------------------------------------ reload
func _start_reload() -> void:
	if not can_reload():
		return
	_reload_in_done = false
	_reload_slide_done = false
	_reload_snap_done = false
	_set_state(STATE_RELOADING)
	Sfx.play_noise(sfx_reload_out, muzzle.global_position, _player, reload_loudness)
	reload_started.emit()


func _advance_reload() -> void:
	if not _reload_in_done and _state_time_s >= reload_in_at_s - 0.0001:
		_reload_in_done = true
		Sfx.play(sfx_reload_in)
	if not _reload_slide_done and _state_time_s >= reload_slide_at_s - 0.0001:
		_reload_slide_done = true
		Sfx.play(sfx_reload_slide)
	if not _reload_snap_done and _state_time_s >= reload_snap_s - 0.0001:
		_reload_snap_done = true
		_slide_locked = false
		_hammer_down = false
	if _state_time_s >= reload_s - 0.0001:
		var moved: int = mini(magazine_size - _magazine, Inventory.count(Ids.ITEM_AMMO))
		if moved > 0 and Inventory.remove_item(Ids.ITEM_AMMO, moved):
			_magazine += moved
		else:
			moved = 0
		_set_state(STATE_READY)
		_report_magazine()
		reload_finished.emit(moved)


## No rounds are moved and the later layers never play.
func _cancel_reload(next_state: StringName) -> void:
	if _state != STATE_RELOADING:
		return
	_set_state(next_state)
	reload_cancelled.emit()


func _report_magazine() -> void:
	if _player != null:
		_player.set_magazine(_magazine)


# ------------------------------------------------------------------ poses
func _update_visibility() -> void:
	var shown_state: bool = Game.state == Ids.STATE_PLAYING or Game.state == Ids.STATE_PAUSED
	var hiding: bool = _player != null and _player.is_hiding()
	meshes.visible = is_drawn() and shown_state and not hiding and not _ended


func _update_pose(delta: float) -> void:
	var sprinting: bool = _player != null and _player.get_movement_state() == Ids.MOVE_SPRINT
	_sprint_t = move_toward(
		_sprint_t, 1.0 if sprinting else 0.0, delta / maxf(sprint_blend_s, 0.001)
	)
	if _state == STATE_RELOADING:
		_reload_drop = _reload_drop_at(_state_time_s)
	else:
		_reload_drop = move_toward(_reload_drop, 0.0, delta / maxf(reload_return_s, 0.001))
	_update_trail(delta)
	var draw_e: float = smoothstep(0.0, 1.0, _draw_amount())
	var kick: float = 0.0
	if _since_shot_s < fire_settle_s:
		kick = pow(1.0 - _since_shot_s / fire_settle_s, 2.0)
	var dip: float = 0.0
	if _since_dry_s < dry_dip_s:
		dip = sin(PI * _since_dry_s / dry_dip_s)
	var pitch_deg: float = (
		fire_kick_deg * kick
		- dry_dip_deg * dip
		- draw_pitch_deg * (1.0 - draw_e)
		- reload_pitch_deg * _reload_drop
	)
	var offset: Vector3 = _trail_offset
	offset.y += _bob_offset() + _drift_offset() - draw_drop_m * (1.0 - draw_e)
	offset.y -= reload_drop_m * _reload_drop + sprint_drop_m * _sprint_t
	offset.z += fire_kick_back_m * kick
	var pitch: Transform3D = (
		Transform3D(Basis.IDENTITY, grip_pivot)
		* Transform3D(Basis(Vector3.RIGHT, deg_to_rad(pitch_deg)), Vector3.ZERO)
		* Transform3D(Basis.IDENTITY, -grip_pivot)
	)
	var tilt: Basis = Basis(Vector3.UP, deg_to_rad(-sprint_tilt_deg * _sprint_t))
	meshes.transform = Transform3D(tilt * _rest.basis, _rest.origin + offset) * pitch
	# The Muzzle marker rides on the gun (the Meshes origin is the muzzle).
	muzzle.transform = meshes.transform
	if muzzle_flash.sprite.visible:
		muzzle_flash.follow(muzzle.transform)
	var slide_back: bool = _slide_locked or _since_shot_s < fire_slide_s
	slide.position = _slide_rest + Vector3.BACK * (fire_slide_m if slide_back else 0.0)
	hammer.position = _hammer_rest + Vector3.DOWN * (hammer_drop_m if _hammer_down else 0.0)


func _draw_amount() -> float:
	match _state:
		STATE_DRAWING:
			return clampf(_state_time_s / maxf(draw_s, 0.001), 0.0, 1.0)
		STATE_HOLSTERING:
			return clampf(1.0 - _state_time_s / maxf(holster_s, 0.001), 0.0, 1.0)
		STATE_READY, STATE_RELOADING:
			return 1.0
	return 0.0


## 0 at rest, 1 out of the bottom of the frame: out by 0.3 s, back in by 1.9 s, settled by 2.2 s.
func _reload_drop_at(t: float) -> float:
	if t < reload_out_s:
		return smoothstep(0.0, 1.0, t / maxf(reload_out_s, 0.001))
	if t < reload_back_from_s:
		return 1.0
	var back: float = clampf(
		(t - reload_back_from_s) / maxf(reload_s - reload_back_from_s, 0.001), 0.0, 1.0
	)
	# Ease out: in frame again by about 1.9 s, settled at reload_s.
	return pow(1.0 - back, 3.0)


func _update_trail(delta: float) -> void:
	var camera: Node3D = get_parent() as Node3D
	if camera == null:
		return
	var current: Quaternion = camera.global_basis.get_rotation_quaternion()
	if not _trail_ready:
		_trail_basis = current
		_trail_ready = true
	var weight: float = 1.0 - exp(-delta / maxf(trail_lag_s, 0.001))
	_trail_basis = _trail_basis.slerp(current, weight).normalized()
	var lagging_forward: Vector3 = (
		camera.global_basis.inverse() * (Basis(_trail_basis) * Vector3.FORWARD)
	)
	var offset: Vector3 = Vector3(lagging_forward.x, lagging_forward.y, 0.0)
	var degrees: float = rad_to_deg(asin(clampf(offset.length(), 0.0, 1.0)))
	_trail_offset = (
		offset.normalized() * minf(degrees * trail_m_per_deg, trail_max_m)
		if degrees > 0.0
		else Vector3.ZERO
	)


func _bob_offset() -> float:
	if _bob_time_s >= bob_return_s:
		return 0.0
	return -_bob_amount * (1.0 - _bob_time_s / bob_return_s)


func _drift_offset() -> float:
	return sin(_drift_time_s * TAU * drift_hz) * drift_m


func _apply_viewmodel_layers() -> void:
	var bit: int = Ids.render_bit(Ids.RENDER_VIEWMODEL)
	var parts: Array[Node] = meshes.find_children("*", "GeometryInstance3D", true, false)
	parts.append_array(muzzle_flash.sprite.find_children("*", "GeometryInstance3D", true, false))
	for node: Node in parts:
		var geometry: GeometryInstance3D = node as GeometryInstance3D
		geometry.layers = bit
		geometry.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ------------------------------------------------------------------ wiring
func _bind_player() -> void:
	var current: PlayerBase = Game.player
	if current != null and not is_instance_valid(current):
		current = null
	if current == _player:
		return
	if _player != null and is_instance_valid(_player):
		if _player.stepped.is_connected(_on_stepped):
			_player.stepped.disconnect(_on_stepped)
	_player = current
	if _player != null:
		_player.stepped.connect(_on_stepped)
		if _state != STATE_ABSENT:
			_player.set_flag(Ids.PFLAG_PISTOL_DRAWN, is_drawn())
			_report_magazine()


func _on_action_pressed(action: StringName) -> void:
	if _state == STATE_ABSENT:
		return
	match action:
		Ids.ACT_FIRE:
			_pending_fire = true
		Ids.ACT_RELOAD:
			_pending_reload = true
		Ids.ACT_PISTOL:
			_pending_toggle = true


func _on_item_added(item_id: StringName, _amount: int) -> void:
	if item_id == Ids.ITEM_PISTOL and _state == STATE_ABSENT:
		_bind_player()
		_found()


## A new run empties the inventory: the pistol is lost again. Reserve changes update the HUD.
func _on_inventory_changed() -> void:
	if _state == STATE_ABSENT:
		return
	if not Inventory.has_item(Ids.ITEM_PISTOL):
		_reset_to_absent()
		return
	_report_magazine()


func _reset_to_absent() -> void:
	_cancel_reload(STATE_HOLSTERED)
	_set_state(STATE_ABSENT)
	_magazine = 0
	_report_magazine()
	_casing_left_s = -1.0
	_ear_left_s = -1.0
	_slide_locked = false
	_hammer_down = false
	muzzle_flash.cut()


## Ground rule 8: nothing fires or sounds after the end states; pending casing and ring are dropped.
func _end() -> void:
	_ended = true
	_casing_left_s = -1.0
	_ear_left_s = -1.0
	_clear_pending_actions()
	_cancel_reload(STATE_READY)
	muzzle_flash.cut()


func _on_player_died(_cause: StringName) -> void:
	_end()


func _on_player_escaped(_run_time_s: float) -> void:
	_end()


func _on_run_started() -> void:
	_ended = false
	_clear_decals()


func _on_stepped(_surface: StringName, _hazard: StringName, _loudness: float) -> void:
	var sprinting: bool = _player != null and _player.get_movement_state() == Ids.MOVE_SPRINT
	_bob_amount = bob_sprint_m if sprinting else bob_walk_m
	_bob_time_s = 0.0
