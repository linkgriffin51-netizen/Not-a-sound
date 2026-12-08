class_name PlayerFlashlight
extends SpotLight3D
## The torch (tech.md 5.3; brief 5.3; sound.md 6; level_art B2.5). Battery, swap, low-battery
## stutter, the stalker-near flicker and buzz, the dark zone, forced off while hiding and at death.
## It shines (PFLAG_FLASHLIGHT_ON) only if wanted_on and charge_s > 0 and not swapping and not in the
## dark zone and not hiding and not dead. The light's look is a factor on the LookSettings energy.

signal clicked
signal swap_started
signal swap_finished

## Light (level_art B2.5); colour and energy come from LookSettings.
## Brief 2.3 / level_art A6.1: the run starts with the torch in hand, ON, at 100 %.
@export var start_on: bool = true
@export var cone_deg: float = 24.0
@export var cone_attenuation: float = 0.7
@export var cone_attenuation_no_cookie: float = 1.2
@export var light_range_m: float = 16.0
@export var range_attenuation: float = 1.0
@export var shadow_bias_value: float = 0.05
@export var use_cookie: bool = true
@export var cookie: Texture2D = preload("res://assets/textures/flashlight_cookie.png")
## The light direction trails the camera; each footstep kicks it down (degrees; sprint value).
@export var lag_s: float = 0.07
@export var step_kick_deg: float = 0.4
@export var sprint_kick_deg: float = 1.2
## Battery (brief 5.3).
@export var full_charge_s: float = 150.0
@export var swap_hold_s: float = 0.5
@export var swap_s: float = 2.0
@export var swap_return_factor: float = 1.1
@export var swap_return_s: float = 0.1
## Low battery (< low_ratio): energy x low_energy, colour; dropouts of 0.1-0.3 s every 2-5 s.
@export var low_ratio: float = 0.2
@export var low_energy: float = 0.55
@export var low_color: Color = Color("ffd9a0")
@export var dropout_min_s: float = 0.1
@export var dropout_max_s: float = 0.3
@export var dropout_every_min_s: float = 2.0
@export var dropout_every_max_s: float = 5.0
@export var low_cross_stutter_db: float = 4.0
## The 0.6 s gutter (battery empty, entering the dark zone): hard steps, colour slides to gutter_color.
@export var gutter_steps: Array[float] = [1.0, 0.6, 0.15, 0.4, 0.1, 0.0]
@export var gutter_s: float = 0.6
@export var gutter_color: Color = Color("ff9a4a")
@export var dark_stutter_times_s: Array[float] = [0.0, 0.2, 0.4]
## The button inside the dark zone: a glimmer, then nothing (no stored state changes).
@export var glimmer_s: float = 0.15
@export var glimmer_energy: float = 0.12
@export var relight_on_exit: bool = true
@export var relight_dip_s: float = 0.05
@export var relight_dip_factor: float = 0.3
@export var relight_click_pitch: float = 1.05
## Stalker within near_m (horizontal, same floor): energy jumps between near_min and near_max in
## steps of 0.03-0.12 s, the cone twitches; every 0.35-1.1 s one step is forced down with a buzz.
@export var near_m: float = 7.0
@export var near_min: float = 0.45
@export var near_max: float = 0.95
@export var near_step_min_s: float = 0.03
@export var near_step_max_s: float = 0.12
@export var near_twitch_deg: float = 1.0
@export var buzz_every_min_s: float = 0.35
@export var buzz_every_max_s: float = 1.1
@export var buzz_far_db: float = -8.0
@export var buzz_near_db: float = 0.0
@export var buzz_near_m: float = 2.0
## Sounds (sound.md 6): noise of the click / die / cap EVENTs, click pitches, swap layer times.
@export var click_loudness: float = 0.04
@export var die_loudness: float = 0.04
@export var cap_loudness: float = 0.10
@export var click_off_pitch: float = 0.92
@export var refused_pitch: float = 0.7
@export var swap_out_s: float = 0.55
@export var swap_in_s: float = 1.10
@export var swap_cap_on_s: float = 1.55
@export var swap_out_pitch: float = 0.95
@export var swap_in_pitch: float = 1.08
@export var swap_cap_on_pitch: float = 1.1
## Sound hooks (sound.md Appendix A).
@export var sfx_click: StringName = &"flashlight_click"
@export var sfx_die: StringName = &"flashlight_die"
@export var sfx_stutter: StringName = &"flashlight_stutter"
@export var sfx_buzz: StringName = &"flashlight_buzz"
@export var sfx_cap: StringName = &"flashlight_cap"
@export var sfx_battery: StringName = &"battery_slide"
@export var sfx_refused: StringName = &"ui_tap"

var charge_s: float = 150.0
var wanted_on: bool = false
var swapping: bool = false
var relight: bool = false

var _base_energy: float = 3.0
var _base_color: Color = Color("fff1d0")
var _press_active: bool = false
var _hold_handled: bool = false
var _press_started_swap: bool = false
var _swap_elapsed_s: float = 0.0
var _swap_events_done: int = 0
var _swap_wanted_on: bool = false
var _return_left_s: float = 0.0
var _gutter_elapsed_s: float = -1.0
var _gutter_from_dark: bool = false
var _gutter_stutters_done: int = 0
var _glimmer_left_s: float = 0.0
var _glimmer_stutter_left_s: float = -1.0
var _relight_dip_left_s: float = 0.0
var _dropout_left_s: float = 0.0
var _dropout_wait_s: float = 3.0
var _near_active: bool = false
var _near_factor: float = 1.0
var _near_step_left_s: float = 0.0
var _buzz_wait_s: float = 0.0
var _twitch_deg: float = 0.0
var _last_percent: int = 100
var _was_low: bool = false
var _dark_thought_shown: bool = false
var _silenced: bool = false
var _dead: bool = false
var _death_elapsed_s: float = -1.0
var _smoothed: Quaternion = Quaternion.IDENTITY
var _smoothed_ready: bool = false
var _kick_deg: float = 0.0
var _visual_factor: float = 0.0

@onready var player: Player = owner as Player
@onready var rest_transform: Transform3D = transform


func _ready() -> void:
	var look: LookSettings = LookSettings.get_default()
	_base_energy = look.flashlight_energy
	_base_color = look.flashlight_color
	charge_s = full_charge_s
	wanted_on = start_on
	spot_angle = cone_deg
	spot_range = light_range_m
	spot_attenuation = range_attenuation
	shadow_enabled = true
	shadow_bias = shadow_bias_value
	light_cull_mask = 0xFFFFFFFF
	light_projector = cookie if use_cookie else null
	spot_angle_attenuation = cone_attenuation if use_cookie else cone_attenuation_no_cookie
	light_color = _base_color
	light_energy = _base_energy
	_apply_visual(0.0, _base_color)
	Controls.action_pressed.connect(_on_action_pressed)
	Controls.action_released.connect(_on_action_released)
	Controls.action_cancelled.connect(_on_action_cancelled)
	Inventory.changed.connect(_on_inventory_changed)
	player.dark_zone_changed.connect(_on_dark_zone_changed)
	player.stepped.connect(_on_stepped)
	Game.player_died.connect(_on_player_died)


func _physics_process(delta: float) -> void:
	_update_hold()
	_update_swap(delta)
	_update_death(delta)
	var shining: bool = is_shining()
	player.set_flag(Ids.PFLAG_FLASHLIGHT_ON, shining)
	if shining:
		_drain(delta)
	_update_timers(delta, is_shining())
	_update_look(is_shining())


func _process(delta: float) -> void:
	_update_direction(delta)


## The formula of tech.md 5.3.
func is_shining() -> bool:
	return (
		wanted_on
		and charge_s > 0.0
		and not swapping
		and not player.is_in_dark_zone()
		and not player.is_hiding()
		and not _dead
	)


## True while the light is visibly on (shining, guttering or glimmering): the lens, the hand fill.
func is_lit() -> bool:
	return visible and light_energy > 0.0


func get_charge_ratio() -> float:
	return clampf(charge_s / maxf(full_charge_s, 0.001), 0.0, 1.0)


## Tests and debug: sets the remaining charge in seconds.
func set_charge_s(value: float) -> void:
	charge_s = clampf(value, 0.0, full_charge_s)
	_last_percent = -1
	_was_low = get_charge_ratio() < low_ratio
	_emit_battery()


## The current energy factor relative to the LookSettings energy (tests read it).
func get_energy_factor() -> float:
	return _visual_factor


func is_near_flicker_active() -> bool:
	return _near_active


## enter_hiding: forced off, wanted_on = false (stays off on exit). The click is the LAYER of
## sound.md 4.7 when it was shining.
func force_off_for_hiding() -> void:
	var was_shining: bool = is_shining()
	wanted_on = false
	_cancel_swap()
	_gutter_elapsed_s = -1.0
	if was_shining and not _silenced:
		Sfx.play(sfx_click, Sfx.NO_POSITION, 0.0, click_off_pitch)
		clicked.emit()


func silence() -> void:
	_silenced = true
	_cancel_swap()
	_gutter_elapsed_s = -1.0
	_glimmer_left_s = 0.0
	_glimmer_stutter_left_s = -1.0


func _update_hold() -> void:
	if not _press_active or _hold_handled:
		return
	if Controls.get_held_time(&"flashlight") < swap_hold_s - 0.0001:
		return
	_hold_handled = true
	if _can_swap():
		_press_started_swap = true
		_start_swap()
	elif not _silenced:
		# "Nothing to swap": the refusal tap; the light toggles on release (sound.md 6).
		Sfx.play(sfx_refused, Sfx.NO_POSITION, 0.0, refused_pitch)


func _can_swap() -> bool:
	return (
		Inventory.count(Ids.ITEM_BATTERY) > 0
		and not swapping
		and not player.is_hiding()
		and not _dead
	)


func _toggle() -> void:
	if _silenced or _dead or player.is_hiding() or swapping:
		return
	var eye: Vector3 = player.get_eye_position()
	if player.is_in_dark_zone():
		Sfx.play_noise(sfx_click, eye, player, click_loudness)
		clicked.emit()
		_glimmer_left_s = glimmer_s
		_glimmer_stutter_left_s = glimmer_s
		return
	if charge_s <= 0.0:
		Sfx.play_noise(sfx_click, eye, player, click_loudness)
		clicked.emit()
		return
	wanted_on = not wanted_on
	var pitch: float = 1.0 if wanted_on else click_off_pitch
	Sfx.play_noise(sfx_click, eye, player, click_loudness, 0.0, pitch)
	clicked.emit()


func _start_swap() -> void:
	swapping = true
	_swap_elapsed_s = 0.0
	_swap_events_done = 0
	_swap_wanted_on = wanted_on
	_gutter_elapsed_s = -1.0
	Sfx.play_noise(sfx_cap, player.get_eye_position(), player, cap_loudness)
	swap_started.emit()


func _cancel_swap() -> void:
	if not swapping:
		return
	swapping = false
	swap_finished.emit()


func _update_swap(delta: float) -> void:
	if not swapping:
		return
	_swap_elapsed_s += delta
	var events: Array[float] = [swap_out_s, swap_in_s, swap_cap_on_s]
	while _swap_events_done < events.size() and _swap_elapsed_s >= events[_swap_events_done]:
		_play_swap_layer(_swap_events_done)
		_swap_events_done += 1
	if _swap_elapsed_s < swap_s:
		return
	swapping = false
	Inventory.remove_item(Ids.ITEM_BATTERY)
	charge_s = full_charge_s
	_was_low = false
	_last_percent = -1
	_emit_battery()
	# The light returns only where it can shine (a swap inside the dark zone stays dark).
	if is_shining() and not _silenced:
		Sfx.play(sfx_click)
		_return_left_s = swap_return_s
	swap_finished.emit()


func _play_swap_layer(index: int) -> void:
	if _silenced:
		return
	match index:
		0:
			Sfx.play(sfx_battery, Sfx.NO_POSITION, 0.0, swap_out_pitch)
		1:
			Sfx.play(sfx_battery, Sfx.NO_POSITION, 0.0, swap_in_pitch)
		2:
			Sfx.play(sfx_cap, Sfx.NO_POSITION, 0.0, swap_cap_on_pitch)


func _drain(delta: float) -> void:
	var before: float = charge_s
	charge_s = maxf(charge_s - delta, 0.0)
	var low_now: bool = get_charge_ratio() < low_ratio
	if low_now and not _was_low:
		_was_low = true
		if not _silenced:
			Sfx.play(sfx_stutter, Sfx.NO_POSITION, low_cross_stutter_db)
		if Inventory.count(Ids.ITEM_BATTERY) > 0:
			Game.request_tutorial(Ids.TUT_BATTERY_SWAP)
	_emit_battery()
	if before > 0.0 and charge_s <= 0.0:
		wanted_on = false
		_start_gutter(false)
		if not _silenced:
			Sfx.play_noise(sfx_die, player.get_eye_position(), player, die_loudness)


func _start_gutter(from_dark: bool) -> void:
	_gutter_elapsed_s = 0.0
	_gutter_from_dark = from_dark
	_gutter_stutters_done = 0


func _emit_battery() -> void:
	var percent: int = floori(get_charge_ratio() * 100.0)
	if percent == _last_percent:
		return
	_last_percent = percent
	player.battery_changed.emit(get_charge_ratio(), Inventory.count(Ids.ITEM_BATTERY))


func _update_timers(delta: float, shining: bool) -> void:
	_return_left_s = maxf(_return_left_s - delta, 0.0)
	_relight_dip_left_s = maxf(_relight_dip_left_s - delta, 0.0)
	_update_gutter(delta)
	_update_glimmer(delta)
	_update_dropouts(delta, shining)
	_update_near(delta, shining)


func _update_gutter(delta: float) -> void:
	if _gutter_elapsed_s < 0.0:
		return
	_gutter_elapsed_s += delta
	if _gutter_from_dark:
		while (
			_gutter_stutters_done < dark_stutter_times_s.size()
			and _gutter_elapsed_s >= dark_stutter_times_s[_gutter_stutters_done]
		):
			_gutter_stutters_done += 1
			if not _silenced:
				Sfx.play(sfx_stutter)
	if _gutter_elapsed_s < gutter_s:
		return
	_gutter_elapsed_s = -1.0
	if _gutter_from_dark and not _silenced:
		Sfx.play_noise(sfx_die, player.get_eye_position(), player, die_loudness)
		if not _dark_thought_shown:
			_dark_thought_shown = true
			Game.show_thought(&"think_dark_zone")


func _update_glimmer(delta: float) -> void:
	if _glimmer_stutter_left_s >= 0.0:
		_glimmer_stutter_left_s -= delta
		if _glimmer_stutter_left_s < 0.0 and not _silenced:
			Sfx.play(sfx_stutter)
	_glimmer_left_s = maxf(_glimmer_left_s - delta, 0.0)


func _update_dropouts(delta: float, shining: bool) -> void:
	if not shining or get_charge_ratio() >= low_ratio:
		_dropout_left_s = 0.0
		return
	if _dropout_left_s > 0.0:
		_dropout_left_s -= delta
		return
	_dropout_wait_s -= delta
	if _dropout_wait_s > 0.0:
		return
	_dropout_wait_s = randf_range(dropout_every_min_s, dropout_every_max_s)
	_dropout_left_s = randf_range(dropout_min_s, dropout_max_s)
	if not _silenced:
		Sfx.play(sfx_stutter)


func _update_near(delta: float, shining: bool) -> void:
	var distance: float = _stalker_distance()
	var near: bool = shining and distance <= near_m
	if near and not _near_active:
		_buzz_wait_s = 0.0
		_near_step_left_s = 0.0
	_near_active = near
	if not near:
		_near_factor = 1.0
		_twitch_deg = 0.0
		return
	_near_step_left_s -= delta
	if _near_step_left_s <= 0.0:
		_near_step_left_s = randf_range(near_step_min_s, near_step_max_s)
		_near_factor = randf_range(near_min, near_max)
		_twitch_deg = randf_range(-near_twitch_deg, near_twitch_deg)
	_buzz_wait_s -= delta
	if _buzz_wait_s > 0.0:
		return
	_buzz_wait_s = randf_range(buzz_every_min_s, buzz_every_max_s)
	_near_factor = near_min
	_near_step_left_s = randf_range(near_step_min_s, near_step_max_s)
	if not _silenced:
		var t: float = clampf(
			(distance - buzz_near_m) / maxf(near_m - buzz_near_m, 0.001), 0.0, 1.0
		)
		Sfx.play(sfx_buzz, Sfx.NO_POSITION, lerpf(buzz_near_db, buzz_far_db, t))


## Horizontal distance to the stalker when it is on the player's floor, else INF.
func _stalker_distance() -> float:
	var stalker: StalkerBase = Game.stalker
	if stalker == null or not is_instance_valid(stalker) or not stalker.is_inside_tree():
		return INF
	var here: Vector3 = player.global_position
	var there: Vector3 = stalker.global_position
	if Level.floor_at(here) != Level.floor_at(there):
		return INF
	return Vector2(here.x - there.x, here.z - there.z).length()


func _update_look(shining: bool) -> void:
	var factor: float = 0.0
	var color: Color = _base_color
	if shining:
		factor = 1.0
		if get_charge_ratio() < low_ratio:
			factor *= low_energy
			color = low_color
		if _dropout_left_s > 0.0:
			factor = 0.0
		factor *= _near_factor
		if _return_left_s > 0.0:
			factor = swap_return_factor
		if _relight_dip_left_s > 0.0:
			factor *= relight_dip_factor
	elif _gutter_elapsed_s >= 0.0:
		var index: int = clampi(
			floori(_gutter_elapsed_s / maxf(gutter_s, 0.001) * gutter_steps.size()),
			0,
			gutter_steps.size() - 1
		)
		factor = gutter_steps[index]
		color = _base_color.lerp(gutter_color, clampf(_gutter_elapsed_s / gutter_s, 0.0, 1.0))
	elif _glimmer_left_s > 0.0:
		factor = glimmer_energy
		color = gutter_color
	spot_angle = cone_deg + (_twitch_deg if _near_active else 0.0)
	_apply_visual(factor, color)


func _apply_visual(factor: float, color: Color) -> void:
	_visual_factor = factor
	light_energy = _base_energy * factor
	light_color = color
	visible = factor > 0.0


func _update_direction(delta: float) -> void:
	var parent_node: Node3D = get_parent() as Node3D
	if parent_node == null:
		return
	var target: Quaternion = (
		(parent_node.global_basis * rest_transform.basis).get_rotation_quaternion()
	)
	if not _smoothed_ready:
		_smoothed = target
		_smoothed_ready = true
	if _kick_deg != 0.0:
		# A footstep kicks the beam down; the lag brings it back.
		_smoothed = _smoothed * Quaternion(Vector3.RIGHT, deg_to_rad(-_kick_deg))
		_kick_deg = 0.0
	var weight: float = 1.0 - exp(-delta / maxf(lag_s, 0.001))
	_smoothed = _smoothed.slerp(target, weight).normalized()
	global_basis = Basis(_smoothed)


func _update_death(delta: float) -> void:
	if _death_elapsed_s < 0.0:
		return
	_death_elapsed_s += delta
	if _death_elapsed_s < Balance.DEATH_WRENCH_S:
		return
	_death_elapsed_s = -1.0
	var was_shining: bool = is_shining()
	_dead = true
	wanted_on = false
	_cancel_swap()
	if was_shining and not _silenced:
		Sfx.play(sfx_die)


func _on_action_pressed(action: StringName) -> void:
	if action != &"flashlight":
		return
	_press_active = true
	_hold_handled = false
	_press_started_swap = false


func _on_action_released(action: StringName, _held_s: float) -> void:
	if action != &"flashlight" or not _press_active:
		return
	_press_active = false
	if _press_started_swap:
		return
	# Released before 0.5 s, or a hold of 0.5 s or more with no spare: the button never does nothing.
	_toggle()


func _on_action_cancelled(action: StringName) -> void:
	if action == &"flashlight":
		_press_active = false


func _on_inventory_changed() -> void:
	_last_percent = -1
	_emit_battery()
	if get_charge_ratio() < low_ratio and Inventory.count(Ids.ITEM_BATTERY) > 0:
		Game.request_tutorial(Ids.TUT_BATTERY_SWAP)


func _on_dark_zone_changed(inside: bool) -> void:
	if inside:
		var shining_before: bool = (
			wanted_on and charge_s > 0.0 and not swapping and not player.is_hiding() and not _dead
		)
		relight = shining_before
		if shining_before:
			_start_gutter(true)
		return
	_gutter_elapsed_s = -1.0
	if relight and relight_on_exit and charge_s > 0.0 and wanted_on:
		_relight_dip_left_s = relight_dip_s
		if not _silenced:
			Sfx.play(sfx_click, Sfx.NO_POSITION, 0.0, relight_click_pitch)
	else:
		wanted_on = false
	relight = false


func _on_stepped(_surface: StringName, _hazard: StringName, _loudness: float) -> void:
	var sprinting: bool = player.get_movement_state() == Ids.MOVE_SPRINT
	_kick_deg += sprint_kick_deg if sprinting else step_kick_deg


func _on_player_died(_cause: StringName) -> void:
	_death_elapsed_s = 0.0
