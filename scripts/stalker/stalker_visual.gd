class_name StalkerVisual
extends Node3D
## The primitive body of level_art B3.2 (nested pivots carrying primitive meshes, built in
## stalker.tscn; its face looks along -Z) and its stepped poses (level_art B3.3). Limb poses are
## tables below: pivot name -> Euler degrees added to the pivot's rest rotation in the scene, ten keys
## per second with no interpolation. The walk-type loops hold two plants and are driven by the
## footsteps (on_step), not by a clock. The head snaps on its own timer. Holds no stride numbers.

const PIVOTS: Array[StringName] = [
	&"Hips",
	&"Hips/Spine",
	&"Hips/Spine/Chest",
	&"Hips/Spine/Chest/Neck",
	&"Hips/Spine/Chest/ShoulderL",
	&"Hips/Spine/Chest/ShoulderL/ElbowL",
	&"Hips/Spine/Chest/ShoulderL/ElbowL/WristL",
	&"Hips/Spine/Chest/ShoulderR",
	&"Hips/Spine/Chest/ShoulderR/ElbowR",
	&"Hips/Spine/Chest/ShoulderR/ElbowR/WristR",
	&"Hips/HipL",
	&"Hips/HipL/KneeL",
	&"Hips/HipL/KneeL/AnkleL",
	&"Hips/HipR",
	&"Hips/HipR/KneeR",
	&"Hips/HipR/KneeR/AnkleR",
]
const HEAD_PATH: NodePath = ^"Hips/Spine/Chest/Neck/Head"
const SEAM_PATH: NodePath = ^"Hips/Spine/Chest/Neck/Head/Seam"
const KEYS_PER_S: float = 10.0
## Walk-type loops: two plants of four stepped poses each.
const WALK_TYPES: Array[StringName] = [&"walk", &"walk_alert", &"prowl", &"run", &"flee"]
## Fallbacks of level_art B3.3's priority table (used only if an animation is missing).
const FALLBACKS: Dictionary = {
	&"walk_alert": &"walk",
	&"prowl": &"walk",
	&"run": &"walk",
	&"flee": &"walk",
	&"breakout_stand": &"listen",
	&"cower": &"listen",
	&"shove_door": &"attack_grab",
	&"tear_open": &"attack_grab",
	&"sleep_curl": &"inspect_stand",
	&"nest_paw": &"inspect_stand",
}
const SEAM_REST_M: float = 0.004

## Head snap interval (level_art B3.3) and the yaw limit by animation (degrees).
@export var head_snap_s: Vector2 = Vector2(0.4, 1.2)
@export var head_limits: Dictionary = {
	"walk": 40.0, "stand": 40.0, "prowl": 70.0, "inspect_stand": 20.0, "cower": 15.0
}
## inspect_bend: the one smooth thing it does - a slow head tilt (degrees, seconds per sweep).
@export var inspect_tilt_deg: float = 18.0
@export var inspect_tilt_s: float = 2.0
## Seam width by animation (metres; rest 0.004).
@export var seam_widths: Dictionary = {"run": 0.03, "attack_grab": 0.05, "tear_open": 0.05}

var current: StringName = &""

var _stalker: Stalker = null
var _anims: Dictionary = {}
var _pivots: Dictionary = {}  # path -> Node3D
var _rest: Dictionary = {}  # path -> Vector3 (degrees)
var _hips_rest_y: float = 0.95
var _head: Node3D = null
var _head_rest: Vector3 = Vector3.ZERO
var _seam: Node3D = null
var _time_s: float = 0.0
var _key: int = -1
var _base: StringName = &"stand"
var _plant: int = 0
var _since_step_s: float = 0.0
var _step_interval_s: float = 0.5
var _head_left_s: float = 0.0
var _head_yaw: float = 0.0
var _head_roll: float = 0.0
var _head_mode: StringName = &"scan"
var _head_point: Vector3 = Vector3.ZERO


func setup(owner_stalker: Stalker) -> void:
	_stalker = owner_stalker
	_anims = build_anims()
	for path: StringName in PIVOTS:
		var node: Node3D = get_node_or_null(NodePath(String(path))) as Node3D
		if node != null:
			_pivots[path] = node
			_rest[path] = node.rotation_degrees
	var hips: Node3D = _pivots.get(&"Hips") as Node3D
	if hips != null:
		_hips_rest_y = hips.position.y
	_head = get_node_or_null(HEAD_PATH) as Node3D
	if _head != null:
		_head_rest = _head.rotation_degrees
	_seam = get_node_or_null(SEAM_PATH) as Node3D
	play(&"stand")


## Plays `anim` (a loop or a one-off that holds its last pose). Walk-type loops wait for steps.
func play(anim: StringName) -> void:
	var name_used: StringName = _resolve(anim)
	if not bool(_anims[name_used].get("once", false)):
		_base = name_used
	if name_used == current:
		return
	current = name_used
	_time_s = 0.0
	_key = -1
	_plant = 0
	_since_step_s = 0.0
	_apply_seam()
	_apply_key(0)


## A one-off (shove_door) that returns to the loop that was playing when it ends.
func play_once(anim: StringName) -> void:
	var base: StringName = _base
	play(anim)
	_base = base


## Head: &"scan" (snaps within the animation's limit), &"fixed" (straight ahead), &"point" (snaps to
## face `point`), &"tilt" (inspect_bend's slow tilt).
func set_head(mode: StringName, point: Vector3 = Vector3.ZERO) -> void:
	_head_mode = mode
	_head_point = point
	_head_left_s = 0.0
	_head_roll = 0.0
	if mode == &"point":
		_head_yaw = _yaw_to(point)
	elif mode == &"fixed":
		_head_yaw = 0.0
	_apply_head()


## One footstep landed (StalkerAudio.step_taken): the walk-type loop moves on by half a cycle.
func on_step(_left: bool) -> void:
	if _since_step_s > 0.05:
		_step_interval_s = clampf(_since_step_s, 0.15, 1.2)
	_since_step_s = 0.0
	if not WALK_TYPES.has(current):
		return
	_plant = (_plant + 1) % 2
	_apply_key(_plant * 4)


## Every mesh of the body (for the triangle budget and render layers).
func get_meshes() -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	for node: Node in find_children("*", "MeshInstance3D", true, false):
		result.append(node as MeshInstance3D)
	return result


func get_triangle_count() -> int:
	var total: int = 0
	for mesh_node: MeshInstance3D in get_meshes():
		if mesh_node.mesh != null:
			total += mesh_node.mesh.get_faces().size() / 3
	return total


func _physics_process(delta: float) -> void:
	if current == &"":
		return
	_time_s += delta
	_since_step_s += delta
	var anim: Dictionary = _anims[current]
	var keys: Array = anim["keys"]
	if WALK_TYPES.has(current):
		var sub: int = mini(3, floori(_since_step_s / maxf(_step_interval_s / 4.0, 0.01)))
		_apply_key(_plant * 4 + sub)
	else:
		var index: int = floori(_time_s * KEYS_PER_S)
		if bool(anim.get("loop", false)):
			index = index % keys.size()
		elif index >= keys.size():
			if bool(anim.get("once", false)) and _base != current:
				play(_base)
				return
			index = keys.size() - 1
		_apply_key(index)
	_head_tick(delta)


func _head_tick(delta: float) -> void:
	if _head == null:
		return
	if _head_mode == &"tilt":
		_head_roll = sin(_time_s * TAU / maxf(inspect_tilt_s, 0.1)) * inspect_tilt_deg
		_apply_head()
		return
	_head_left_s -= delta
	if _head_left_s > 0.0:
		return
	_head_left_s = randf_range(head_snap_s.x, head_snap_s.y)
	if _head_mode == &"scan":
		var limit: float = float(head_limits.get(String(current), 0.0))
		_head_yaw = randf_range(-limit, limit)
	elif _head_mode == &"point":
		_head_yaw = _yaw_to(_head_point)
	_apply_head()


func _apply_head() -> void:
	if _head != null:
		_head.rotation_degrees = _head_rest + Vector3(0.0, _head_yaw, _head_roll)


func _yaw_to(point: Vector3) -> float:
	if _stalker == null:
		return 0.0
	var flat: Vector3 = point - _stalker.global_position
	flat.y = 0.0
	if flat.length_squared() < 0.0001:
		return 0.0
	var facing: Vector3 = _stalker.get_facing()
	var angle: float = rad_to_deg(facing.signed_angle_to(flat.normalized(), Vector3.UP))
	return clampf(angle, -80.0, 80.0)


func _apply_key(index: int) -> void:
	if index == _key:
		return
	_key = index
	var keys: Array = _anims[current]["keys"]
	if keys.is_empty():
		return
	var pose: Dictionary = keys[clampi(index, 0, keys.size() - 1)]
	for path: StringName in _pivots.keys():
		var node: Node3D = _pivots[path]
		var offset: Vector3 = pose.get(path, Vector3.ZERO)
		node.rotation_degrees = (_rest[path] as Vector3) + offset
	var hips: Node3D = _pivots.get(&"Hips") as Node3D
	if hips != null:
		hips.position.y = _hips_rest_y + float(pose.get(&"hips_y", 0.0))


func _apply_seam() -> void:
	if _seam == null:
		return
	var width: float = float(seam_widths.get(String(current), SEAM_REST_M))
	_seam.scale.x = width / SEAM_REST_M


func _resolve(anim: StringName) -> StringName:
	if _anims.has(anim):
		return anim
	var fallback: StringName = FALLBACKS.get(anim, &"stand")
	return fallback if _anims.has(fallback) else &"stand"


## The animation tables. Keys are stepped poses (10 per second); pivots are named by their path under
## Visual; &"hips_y" lowers or raises the hips (metres). Positive X swings a limb forward and leans
## the trunk back; negative X bends the trunk forward (its face is -Z). A shoulder's angle adds to the
## trunk's (the Chest rests at -12 in the scene): an arm hangs straight down at shoulder = 12 - spine
## and points straight ahead at about 90 more than that.
static func build_anims() -> Dictionary:
	var anims: Dictionary = {}
	anims[&"stand"] = {"loop": true, "keys": [_pose(-6.0, {})]}
	anims[&"walk"] = {"loop": true, "keys": _gait(-12.0, 24.0, 40.0, 0.0, _arms(28.0, 6.0))}
	anims[&"walk_alert"] = {"loop": true, "keys": _gait(-15.0, 30.0, 45.0, 0.0, _arms(32.0, 20.0))}
	var prowl_arms: Dictionary = _arms(45.0, 10.0)
	prowl_arms[&"Hips/Spine/Chest/ShoulderR"] = Vector3(45.0, 0.0, 55.0)
	anims[&"prowl"] = {"loop": true, "keys": _gait(-30.0, 20.0, 55.0, -0.12, prowl_arms)}
	anims[&"run"] = {"loop": true, "keys": _gait(-35.0, 45.0, 75.0, -0.05, _arms(130.0, 0.0))}
	var flee_arms: Dictionary = _arms(30.0, 10.0)
	flee_arms[&"Hips/Spine/Chest/ShoulderL"] = Vector3(75.0, 0.0, 0.0)
	anims[&"flee"] = {"loop": true, "keys": _gait(-50.0, 45.0, 75.0, -0.3, flee_arms)}
	anims[&"listen"] = {"loop": false, "keys": _listen_keys()}
	anims[&"breakout_stand"] = {"loop": false, "keys": _breakout_keys()}
	anims[&"inspect_bend"] = {"loop": false, "keys": _bend_keys()}
	anims[&"inspect_stand"] = {"loop": true, "keys": _bedside_keys()}
	anims[&"shove_door"] = {"loop": false, "once": true, "keys": _shove_keys()}
	anims[&"attack_grab"] = {"loop": false, "keys": _grab_keys()}
	anims[&"tear_open"] = {"loop": false, "keys": _tear_keys()}
	anims[&"stagger"] = {"loop": false, "keys": _stagger_keys()}
	anims[&"cower"] = {"loop": true, "keys": _cower_keys()}
	anims[&"nest_paw"] = {"loop": true, "keys": _paw_keys()}
	anims[&"sleep_curl"] = {"loop": true, "keys": _sleep_keys()}
	return anims


static func _pose(spine: float, extra: Dictionary, hips_y: float = 0.0) -> Dictionary:
	var pose: Dictionary = _arms(22.0, 6.0)
	pose[&"Hips/Spine"] = Vector3(spine, 0.0, 0.0)
	pose[&"hips_y"] = hips_y
	for key: Variant in extra.keys():
		pose[key] = extra[key]
	return pose


static func _arms(shoulder: float, elbow: float) -> Dictionary:
	return {
		&"Hips/Spine/Chest/ShoulderL": Vector3(shoulder, 0.0, -4.0),
		&"Hips/Spine/Chest/ShoulderR": Vector3(shoulder, 0.0, 4.0),
		&"Hips/Spine/Chest/ShoulderL/ElbowL": Vector3(elbow, 0.0, 0.0),
		&"Hips/Spine/Chest/ShoulderR/ElbowR": Vector3(elbow, 0.0, 0.0),
	}


## Two plants (left at key 0, right at key 4), four stepped poses each. Arms do not swing; only the
## fingers flex (the wrists).
static func _gait(
	spine: float, swing: float, knee: float, hips_y: float, arms: Dictionary
) -> Array:
	var thigh: Array[float] = [1.0, 0.55, 0.0, -0.55]
	var lift: Array[float] = [0.15, 0.6, 1.0, 0.4]
	var keys: Array = []
	for plant: int in 2:
		var lead: String = "L" if plant == 0 else "R"
		var trail: String = "R" if plant == 0 else "L"
		for i: int in 4:
			var pose: Dictionary = arms.duplicate()
			pose[&"Hips/Spine"] = Vector3(spine, 0.0, 0.0)
			pose[&"hips_y"] = hips_y - (0.02 if i == 0 else 0.0)
			pose[StringName("Hips/Hip" + lead)] = Vector3(swing * thigh[i], 0.0, 0.0)
			pose[StringName("Hips/Hip%s/Knee%s" % [lead, lead])] = Vector3(-knee * 0.15, 0.0, 0.0)
			pose[StringName("Hips/Hip" + trail)] = Vector3(-swing * thigh[i], 0.0, 0.0)
			pose[StringName("Hips/Hip%s/Knee%s" % [trail, trail])] = Vector3(
				-knee * lift[i], 0.0, 0.0
			)
			var flex: float = 12.0 if i % 2 == 0 else 0.0
			pose[&"Hips/Spine/Chest/ShoulderL/ElbowL/WristL"] = Vector3(flex, 0.0, 0.0)
			pose[&"Hips/Spine/Chest/ShoulderR/ElbowR/WristR"] = Vector3(flex, 0.0, 0.0)
			keys.append(pose)
	return keys


static func _repeat(keys: Array, pose: Dictionary, count: int) -> void:
	for i: int in count:
		keys.append(pose)


## Freezes mid-step, rises to its full height, fingers spread; the last pose is held.
static func _listen_keys() -> Array:
	var keys: Array = []
	_repeat(keys, _pose(-6.0, {}), 2)
	var spread: Dictionary = {
		&"Hips/Spine/Chest": Vector3(10.0, 0.0, 0.0),
		&"Hips/Spine/Chest/ShoulderL/ElbowL/WristL": Vector3(0.0, 0.0, -18.0),
		&"Hips/Spine/Chest/ShoulderR/ElbowR/WristR": Vector3(0.0, 0.0, 18.0),
	}
	_repeat(keys, _pose(4.0, spread, 0.04), 18)
	return keys


static func _breakout_keys() -> Array:
	var keys: Array = []
	_repeat(keys, _pose(-28.0, {}, -0.1), 4)
	_repeat(keys, _pose(-12.0, {}, -0.04), 3)
	_repeat(keys, _pose(4.0, {&"Hips/Spine/Chest": Vector3(10.0, 0.0, 0.0)}, 0.03), 3)
	return keys


## Bends until its face is at the slats, one palm flat on the door (right arm forward).
static func _bend_keys() -> Array:
	var keys: Array = []
	var palm: Dictionary = {
		&"Hips/Spine/Chest/ShoulderR": Vector3(75.0, 0.0, 0.0),
		&"Hips/Spine/Chest/ShoulderR/ElbowR": Vector3(25.0, 0.0, 0.0),
	}
	for i: int in 6:
		var amount: float = float(i + 1) / 6.0
		var bend: Dictionary = palm.duplicate()
		bend[&"Hips/Spine/Chest"] = Vector3(-12.0 * amount, 0.0, 0.0)
		keys.append(_pose(-6.0 - 22.0 * amount, bend))
	return keys


## At the bedside, toes toward the bed, fingertips twitching at knee height.
static func _bedside_keys() -> Array:
	var keys: Array = []
	for i: int in 15:
		var twitch: float = 10.0 if i % 3 == 0 else 0.0
		var pose: Dictionary = _pose(
			-8.0,
			{
				&"Hips/Spine/Chest/ShoulderL/ElbowL/WristL": Vector3(twitch, 0.0, 0.0),
				&"Hips/Spine/Chest/ShoulderR/ElbowR/WristR": Vector3(0.0, 0.0, twitch),
			}
		)
		keys.append(pose)
	return keys


## Wind-up 0.3, the forearm hits at 0.5 (the door flies open there), recover.
static func _shove_keys() -> Array:
	var keys: Array = []
	var wind: Dictionary = {
		&"Hips/Spine/Chest/ShoulderR": Vector3(-30.0, 0.0, 20.0),
		&"Hips/Spine/Chest/ShoulderR/ElbowR": Vector3(70.0, 0.0, 0.0),
	}
	var hit: Dictionary = {
		&"Hips/Spine/Chest/ShoulderR": Vector3(85.0, 0.0, 0.0),
		&"Hips/Spine/Chest/ShoulderR/ElbowR": Vector3(5.0, 0.0, 0.0),
	}
	_repeat(keys, _pose(-10.0, wind), 3)
	_repeat(keys, _pose(-20.0, wind), 2)
	_repeat(keys, _pose(-30.0, hit), 2)
	_repeat(keys, _pose(-18.0, {}), 3)
	return keys


## Hands shoot forward to frame the camera; at 0.5 s the face is at the lens.
static func _grab_keys() -> Array:
	var keys: Array = []
	_repeat(keys, _pose(-15.0, _arms(80.0, 20.0)), 2)
	_repeat(keys, _pose(-22.0, _arms(115.0, 5.0)), 3)
	_repeat(keys, _pose(-30.0, _arms(135.0, 0.0)), 1)
	return keys


static func _tear_keys() -> Array:
	var keys: Array = []
	_repeat(keys, _pose(-15.0, _arms(40.0, 30.0)), 4)
	_repeat(keys, _pose(-25.0, _arms(90.0, 0.0)), 2)
	_repeat(keys, _pose(-40.0, _arms(95.0, 0.0), -0.1), 2)
	_repeat(keys, _pose(-50.0, _arms(100.0, 0.0), -0.2), 2)
	return keys


## Reels back, spine arched 40 degrees, both hands clawing at its face; ends in a crouch.
static func _stagger_keys() -> Array:
	var keys: Array = []
	for i: int in 25:
		var arch: float = 28.0 if i < 18 else 0.0
		var claw: Dictionary = _arms(130.0, 100.0 if i % 2 == 0 else 80.0)
		claw[&"Hips/Spine/Chest"] = Vector3(12.0 if i < 18 else -10.0, 0.0, 0.0)
		var low: float = 0.0 if i < 18 else -0.3
		keys.append(_pose(arch if i < 18 else -35.0, claw, low))
	return keys


static func _cower_keys() -> Array:
	var keys: Array = []
	for i: int in 20:
		var rock: float = -38.0 if (i / 5) % 2 == 0 else -46.0
		keys.append(_pose(rock, _arms(160.0, 95.0), -0.45))
	return keys


static func _paw_keys() -> Array:
	var keys: Array = []
	for i: int in 15:
		var reach: float = 60.0 if (i / 3) % 2 == 0 else 35.0
		keys.append(_pose(-50.0, _arms(reach, 10.0), -0.4))
	return keys


## Curled on its side in the nest, ribs rising and falling.
static func _sleep_keys() -> Array:
	var keys: Array = []
	for i: int in 40:
		var breath: float = 4.0 if (i / 20) == 0 else 0.0
		var curl: Dictionary = {
			&"Hips": Vector3(0.0, 0.0, 90.0),
			&"Hips/Spine/Chest": Vector3(breath, 0.0, 0.0),
			&"Hips/HipL": Vector3(80.0, 0.0, 0.0),
			&"Hips/HipR": Vector3(75.0, 0.0, 0.0),
			&"Hips/HipL/KneeL": Vector3(-120.0, 0.0, 0.0),
			&"Hips/HipR/KneeR": Vector3(-115.0, 0.0, 0.0),
		}
		keys.append(_pose(-40.0, curl, -0.78))
	return keys
