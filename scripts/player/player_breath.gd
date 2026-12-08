class_name PlayerBreath
extends Node
## Breath meter, gasp and the breathing one-shots (tech.md 5.4; brief 7; sound.md 7.1, 7.3).
## Breathing is single clips retriggered by timers - there is no breathing loop. Only the gasp is a
## noise event.

## Breath meter (brief 7): capacity, refill delay after release, empty to full, gasp and lockout.
@export var capacity_s: float = 7.0
@export var refill_delay_s: float = 0.5
@export var refill_s: float = 4.0
@export var gasp_loudness: float = 0.35
@export var lockout_s: float = 2.0
## breath_fear while hiding and not holding: [interval min, max], pitch, volume (sound.md 7.1).
@export var hide_interval_s: Vector2 = Vector2(2.2, 2.8)
@export var hide_near_interval_s: Vector2 = Vector2(1.6, 2.0)
@export var hide_near_m: float = 4.0
@export var hide_near_pitch: float = 1.15
@export var lockout_interval_s: float = 1.2
@export var lockout_pitch: float = 1.35
## breath_fear while not hiding with the stalker near (same floor, not dormant / stagger / retreat).
@export var open_interval_s: Vector2 = Vector2(2.6, 3.4)
@export var open_near_m: float = 6.0
@export var open_db: float = -8.0
@export var calm_states: Array[StringName] = [&"dormant", &"stagger", &"retreat"]
## One breath at a time: the previous breath_fear voice is stopped with this fade.
@export var breath_stop_fade_s: float = 0.08
## Pressure riser: starts at pressure_ratio, rises to +pressure_max_db by empty; fade on release.
@export var pressure_ratio: float = 0.4
@export var pressure_max_db: float = 10.0
@export var pressure_release_fade_s: float = 0.15
## Exertion (sound.md 7.1): sprint below 70 % stamina, every second sprint step at -8 dB; refilling
## after a sprint, every 0.9 s slowing to 1.6 s, -8 dB fading to silence at 85 % stamina.
@export var sprint_pant_below: float = 0.7
@export var sprint_pant_db: float = -8.0
@export var refill_pant_until: float = 0.85
@export var refill_pant_interval_s: Vector2 = Vector2(0.9, 1.6)
@export var refill_pant_db: float = -8.0
## A chase ends without a kill and the player is not hiding: breath_release at -4 dB.
@export var chase_end_release_db: float = -4.0
## Startle (P2, sound.md 7.3): cooldown, delay after the stalker enters chase.
@export var startle_cooldown_s: float = 10.0
@export var startle_chase_delay_s: float = 0.2
## Sound hooks (sound.md Appendix A).
@export var sfx_breath: StringName = &"breath_fear"
@export var sfx_hold_in: StringName = &"breath_hold_in"
@export var sfx_release: StringName = &"breath_release"
@export var sfx_gasp: StringName = &"breath_gasp"
@export var sfx_pressure: StringName = &"breath_pressure"
@export var sfx_startle: StringName = &"player_startle"
@export var sfx_pant: StringName = &"pant_winded"

var _breath_s: float = 7.0
var _holding: bool = false
var _refill_wait_s: float = 0.0
var _lockout_left_s: float = 0.0
var _breath_handle: int = -1
var _breath_timer_s: float = 0.0
var _breath_mode: StringName = &""  # hide, open, lockout or &""
var _pressure_handle: int = -1
var _sprint_steps: int = 0
var _refill_pant_timer_s: float = -1.0
var _refill_pant_from: float = 0.0
var _startle_cooldown_s: float = 0.0
var _startle_due_s: float = -1.0
var _first_stir_done: bool = false
var _silenced: bool = false
var _spot_connected: HidingSpotBase = null

@onready var player: Player = owner as Player


func _ready() -> void:
	_breath_s = capacity_s
	Controls.action_pressed.connect(_on_action_pressed)
	Controls.action_released.connect(_on_action_released)
	Controls.action_cancelled.connect(_on_action_cancelled)
	player.hiding_entered.connect(_on_hiding_entered)
	player.hiding_exited.connect(_on_hiding_exited)
	player.stepped.connect(_on_stepped)
	player.movement_state_changed.connect(_on_movement_state_changed)
	Game.stalker_state_changed.connect(_on_stalker_state_changed)
	Game.cue_fired.connect(_on_cue_fired)
	Game.player_died.connect(_on_player_died)


func _physics_process(delta: float) -> void:
	_startle_cooldown_s = maxf(_startle_cooldown_s - delta, 0.0)
	_update_meter(delta)
	if _silenced:
		return
	_update_startle(delta)
	_update_breathing(delta)
	_update_refill_pant(delta)


func get_breath_ratio() -> float:
	return clampf(_breath_s / maxf(capacity_s, 0.001), 0.0, 1.0)


func is_holding() -> bool:
	return _holding


func is_locked_out() -> bool:
	return _lockout_left_s > 0.0


func silence() -> void:
	_silenced = true
	_stop_breath()
	_stop_pressure(0.0)
	_refill_pant_timer_s = -1.0
	_startle_due_s = -1.0


func _update_meter(delta: float) -> void:
	var before: float = _breath_s
	if _lockout_left_s > 0.0:
		_lockout_left_s = maxf(_lockout_left_s - delta, 0.0)
	if _holding:
		if not player.is_hiding() or player.is_dead():
			_set_holding(false, true)
		else:
			_breath_s = maxf(_breath_s - delta, 0.0)
			_update_pressure()
			if _breath_s <= 0.0:
				_gasp()
	elif _refill_wait_s > 0.0:
		_refill_wait_s -= delta
	else:
		_breath_s = minf(_breath_s + delta * capacity_s / maxf(refill_s, 0.001), capacity_s)
	if not is_equal_approx(before, _breath_s):
		player.breath_changed.emit(get_breath_ratio())


func _set_holding(value: bool, with_sound: bool) -> void:
	if _holding == value:
		return
	_holding = value
	player.set_flag(Ids.PFLAG_HOLDING_BREATH, value)
	if value:
		_stop_breath()
		if not _silenced:
			Sfx.play(sfx_hold_in)
		return
	_refill_wait_s = refill_delay_s
	_stop_pressure(pressure_release_fade_s)
	if with_sound and _breath_s > 0.0 and not _silenced:
		Sfx.play(sfx_release)
	if player.is_hiding() and player.hiding.is_inside():
		# The exhale is this breath: the next breath_fear comes one interval later.
		_breath_mode = &"hide"
		_breath_timer_s = randf_range(hide_interval_s.x, hide_interval_s.y)


func _gasp() -> void:
	var spot: HidingSpotBase = player.get_hiding_spot()
	_holding = false
	player.set_flag(Ids.PFLAG_HOLDING_BREATH, false)
	_stop_pressure(0.0)
	_refill_wait_s = refill_delay_s
	_lockout_left_s = lockout_s
	_breath_timer_s = lockout_interval_s
	if not _silenced:
		Sfx.play_noise(sfx_gasp, player.get_eye_position(), spot, gasp_loudness)
	player.gasped.emit(spot)


func _update_pressure() -> void:
	if _silenced:
		return
	var ratio: float = get_breath_ratio()
	if _pressure_handle < 0 and ratio <= pressure_ratio and ratio > 0.0:
		_pressure_handle = Sfx.play(sfx_pressure)
		var clip_db: float = _clip_db(sfx_pressure)
		Sfx.set_volume(_pressure_handle, clip_db + pressure_max_db, _breath_s)


func _stop_pressure(fade_s: float) -> void:
	if _pressure_handle > 0:
		Sfx.stop(_pressure_handle, fade_s)
	_pressure_handle = -1


func _clip_db(group: StringName) -> float:
	var clips: Array[SfxClip] = Sfx.get_clips(group)
	return clips[0].volume_db if not clips.is_empty() else 0.0


## Retriggered breath_fear one-shots by situation (sound.md 7.1).
func _update_breathing(delta: float) -> void:
	var mode: StringName = _wanted_breath_mode()
	if mode != _breath_mode:
		_breath_mode = mode
		if mode != &"lockout":
			_breath_timer_s = 0.0  # the first breath of a new situation comes at once
	if mode == &"":
		return
	_breath_timer_s -= delta
	if _breath_timer_s > 0.0:
		return
	var distance: float = _stalker_distance()
	var pitch: float = 1.0
	var db: float = 0.0
	match mode:
		&"lockout":
			_breath_timer_s = lockout_interval_s
			pitch = lockout_pitch
		&"hide":
			var range_s: Vector2 = hide_interval_s
			if distance <= hide_near_m:
				range_s = hide_near_interval_s
				pitch = hide_near_pitch
			_breath_timer_s = randf_range(range_s.x, range_s.y)
		&"open":
			_breath_timer_s = randf_range(open_interval_s.x, open_interval_s.y)
			db = open_db
	_stop_breath()
	_breath_handle = Sfx.play(sfx_breath, Sfx.NO_POSITION, db, pitch)


func _wanted_breath_mode() -> StringName:
	if player.is_dead() or _holding:
		return &""
	if player.is_hiding():
		if _lockout_left_s > 0.0:
			return &"lockout"
		if player.hiding.is_inside():
			return &"hide"
		return &""
	if _stalker_distance() <= open_near_m and _stalker_alert():
		return &"open"
	return &""


func _stop_breath() -> void:
	if _breath_handle > 0:
		Sfx.stop(_breath_handle, breath_stop_fade_s)
	_breath_handle = -1


func _stalker_alert() -> bool:
	var stalker: StalkerBase = Game.stalker
	return (
		stalker != null and is_instance_valid(stalker) and not calm_states.has(stalker.get_state())
	)


## Straight-line distance to the stalker when it is on the player's floor, else INF.
func _stalker_distance() -> float:
	var stalker: StalkerBase = Game.stalker
	if stalker == null or not is_instance_valid(stalker) or not stalker.is_inside_tree():
		return INF
	if Level.floor_at(stalker.global_position) != Level.floor_at(player.global_position):
		return INF
	return stalker.global_position.distance_to(player.global_position)


func _update_refill_pant(delta: float) -> void:
	if _refill_pant_timer_s < 0.0:
		return
	var stamina: float = player.get_stamina_ratio()
	var state: StringName = player.get_movement_state()
	if stamina >= refill_pant_until or state == Ids.MOVE_SPRINT or player.is_hiding():
		_refill_pant_timer_s = -1.0
		return
	if player.get_flag(Ids.PFLAG_WINDED):
		return  # the winded EVENT pants of the movement play now
	_refill_pant_timer_s -= delta
	if _refill_pant_timer_s > 0.0:
		return
	var span: float = maxf(refill_pant_until - _refill_pant_from, 0.001)
	var progress: float = clampf((stamina - _refill_pant_from) / span, 0.0, 1.0)
	_refill_pant_timer_s = lerpf(refill_pant_interval_s.x, refill_pant_interval_s.y, progress)
	var fade: float = maxf(1.0 - progress, 0.01)
	Sfx.play(sfx_pant, Sfx.NO_POSITION, refill_pant_db + linear_to_db(fade))


func _update_startle(delta: float) -> void:
	if _startle_due_s < 0.0:
		return
	_startle_due_s -= delta
	if _startle_due_s <= 0.0:
		_startle_due_s = -1.0
		_startle()


func _startle() -> void:
	if _silenced or _startle_cooldown_s > 0.0 or player.is_hiding() or player.is_dead():
		return
	_startle_cooldown_s = startle_cooldown_s
	Sfx.play(sfx_startle)


func _on_action_pressed(action: StringName) -> void:
	if action != &"hold_breath" or _silenced:
		return
	if not player.is_hiding() or player.is_dead() or _lockout_left_s > 0.0 or _breath_s <= 0.0:
		return
	_set_holding(true, true)


func _on_action_released(action: StringName, _held_s: float) -> void:
	if action == &"hold_breath":
		_set_holding(false, true)


func _on_action_cancelled(action: StringName) -> void:
	if action == &"hold_breath":
		_set_holding(false, true)


func _on_hiding_entered(spot: HidingSpotBase) -> void:
	_refill_pant_timer_s = -1.0
	if _spot_connected != null and is_instance_valid(_spot_connected):
		_spot_connected.torn_open.disconnect(_on_torn_open)
	_spot_connected = spot
	if spot != null and not spot.torn_open.is_connected(_on_torn_open):
		spot.torn_open.connect(_on_torn_open)


func _on_hiding_exited(spot: HidingSpotBase) -> void:
	_set_holding(false, false)
	if spot != null and is_instance_valid(spot) and spot.torn_open.is_connected(_on_torn_open):
		spot.torn_open.disconnect(_on_torn_open)
	_spot_connected = null


## The front is open (sound.md 7.3 T 0.55): the gasp as a LAYER, no noise event.
func _on_torn_open() -> void:
	_set_holding(false, false)
	if not _silenced:
		_stop_breath()
		Sfx.play(sfx_gasp)


func _on_stepped(_surface: StringName, _hazard: StringName, _loudness: float) -> void:
	if _silenced or player.get_movement_state() != Ids.MOVE_SPRINT:
		return
	if player.get_stamina_ratio() >= sprint_pant_below:
		return
	_sprint_steps += 1
	if _sprint_steps % 2 == 0:
		Sfx.play(sfx_pant, Sfx.NO_POSITION, sprint_pant_db)


func _on_movement_state_changed(state: StringName, previous: StringName) -> void:
	if previous == Ids.MOVE_SPRINT and state != Ids.MOVE_SPRINT:
		_sprint_steps = 0
		if player.get_stamina_ratio() < refill_pant_until and state != Ids.MOVE_HIDING:
			_refill_pant_from = player.get_stamina_ratio()
			_refill_pant_timer_s = refill_pant_interval_s.x


func _on_stalker_state_changed(state: StringName, previous: StringName) -> void:
	if _silenced or player.is_dead():
		return
	if state == Ids.STALKER_CHASE and previous != Ids.STALKER_CHASE:
		_startle_due_s = startle_chase_delay_s
	elif previous == Ids.STALKER_CHASE and state != Ids.STALKER_ATTACK:
		if not player.is_hiding() and Game.is_playing():
			Sfx.play(sfx_release, Sfx.NO_POSITION, chase_end_release_db)


func _on_cue_fired(cue_id: StringName) -> void:
	if cue_id == Ids.CUE_S1_STIR and not _first_stir_done:
		_first_stir_done = true
		_startle()
	elif cue_id == Ids.CUE_S2_BURST:
		_startle()


func _on_player_died(_cause: StringName) -> void:
	_set_holding(false, false)
	_startle_due_s = -1.0
	_refill_pant_timer_s = -1.0
