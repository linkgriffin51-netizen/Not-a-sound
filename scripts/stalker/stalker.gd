class_name Stalker
extends StalkerBase
## The one persistent stalker (tech.md 5.7, section 6; brief 2.6 and 6). Wiring and every number of
## brief 6.4-6.7 as exports. Rows of brief 6.5 are indexed by menace level (index 0 unused; a menace
## of 0 reads the menace-1 column, so a forced state before the breakout still has numbers).
## Where it walks comes from point ids only (StalkerBase.horseshoe_points / s6_waypoints, 3.1).

# Brief 6.5, by menace level [unused, 1, 2, 3].
@export var patrol_speed: PackedFloat32Array = PackedFloat32Array([0.0, 1.5, 1.8, 2.1])
@export var patrol_pause_min_s: PackedFloat32Array = PackedFloat32Array([0.0, 4.0, 3.0, 2.0])
@export var patrol_pause_max_s: PackedFloat32Array = PackedFloat32Array([0.0, 7.0, 5.0, 3.0])
@export var investigate_speed_quiet: PackedFloat32Array = PackedFloat32Array([0.0, 2.6, 2.8, 3.0])
@export var investigate_speed_alert: PackedFloat32Array = PackedFloat32Array([0.0, 3.4, 3.6, 3.8])
@export var chase_speed: PackedFloat32Array = PackedFloat32Array([0.0, 4.2, 4.2, 4.4])
@export var hearing_multiplier: PackedFloat32Array = PackedFloat32Array([1.0, 1.0, 1.15, 1.3])
@export var search_duration_s: PackedFloat32Array = PackedFloat32Array([0.0, 20.0, 30.0, 40.0])
@export var inspect_count: PackedFloat32Array = PackedFloat32Array([0.0, 1.0, 2.0, 3.0])
@export var inspect_time_s: PackedFloat32Array = PackedFloat32Array([0.0, 3.0, 4.0, 5.0])
## "Staying close": seconds without being within stay_close_range_m (0 = not used at that menace).
@export var stay_close_after_s: PackedFloat32Array = PackedFloat32Array([0.0, 45.0, 30.0, 0.0])
@export var stay_close_range_m: float = 12.0
## Menace 1-2 patrol: a random ground-floor point at least this far away by path.
@export var patrol_min_path_m: float = 6.0

# Brief 6.5, fixed at every level; 6.6 gunshots.
@export var body_radius_m: float = 0.35
@export var door_shove_s: float = 1.0
@export var door_shove_land_s: float = 0.5
@export var chase_give_up_s: float = 3.0
@export var chase_retarget_hz: float = 4.0
@export var retreat_speed: float = 5.5
@export var stagger_s: float = 2.5
## Retreat stay by hit number (1st, 2nd, 3rd, 4th and later).
@export var retreat_stay_s: PackedFloat32Array = PackedFloat32Array([25.0, 20.0, 15.0, 10.0])

# Brief 6.2 hearing.
@export var clear_perceived: float = 0.5
@export var clear_loudness: float = 0.5
@export var listen_s: float = 2.0
@export var second_noise_window_s: float = 6.0
@export var noise_accuracy_m: float = 2.0

# Brief 6.4 sight and light.
@export var sense_fov_deg: float = 120.0
@export var sight_flashlight_m: float = 14.0
@export var sight_lit_room_m: float = 9.0
@export var sight_dark_standing_m: float = 3.0
@export var sight_dark_crouched_m: float = 1.5
@export var notice_near_m: float = 5.0
@export var notice_near_s: float = 0.5
@export var notice_far_s: float = 1.0
## Notice times are multiplied by this in investigate / search ("halved").
@export var notice_alert_factor: float = 0.5
@export var beam_range_m: float = 10.0
@export var beam_angle_deg: float = 12.0
@export var beam_notice_s: float = 0.3
@export var bulb_kill_radius_m: float = 4.0
@export var bulb_dying_s: float = 1.5
@export var lure_search_s: float = 8.0

# Brief 6.7 hidden players.
@export var saw_go_in_window_s: float = 1.5
@export var saw_go_in_stand_m: float = 3.0
@export var saw_go_in_height_m: float = 1.0
@export var found_meter_s: float = 1.0
@export var peek_kill_range_m: float = 6.0
@export var peek_kill_facing_deg: float = 60.0
@export var peek_kill_s: float = 0.7
@export var search_move_min_s: float = 3.0
@export var search_move_max_s: float = 5.0

# Brief 2.6 scripted sequences.
@export var stir_loudness: float = 0.30
@export var stir_cooldown_s: float = 10.0
@export var note_stir_delay_s: float = 0.6
## S2 timeline (seconds after the bank smash).
@export var s2_walk_s: float = 2.3
@export var s2_blow_1_s: float = 2.5
@export var s2_blow_2_s: float = 4.0
@export var s2_burst_s: float = 5.5
@export var s2_objective_s: float = 6.0
@export var s2_light_burst_s: float = 6.5
@export var s2_emerge_s: float = 7.0
@export var s2_light_dying_s: float = 1.0
@export var s2_memory_loudness: float = 0.30
@export var s2_first_speed: float = 2.6
@export var s3_found_meter_s: float = 2.0
@export var s3_gasp_lockout_s: float = 2.0
@export var s3_gasp_listen_s: float = 2.0
@export var s3_near_m: float = 6.0
@export var s4_breathing_room_s: float = 25.0
@export var s4_keep_away_m: float = 10.0
@export var answer_s: float = 3.0
@export var s6_speed: float = 2.6
@export var s6_min_delay_s: float = 6.0
@export var s6_pause_s: float = 3.0
@export var s6_search_s: float = 12.0

var halted: bool = false

@onready var brain: StalkerBrain = $Brain as StalkerBrain
@onready var senses: StalkerSenses = $Senses as StalkerSenses
@onready var locomotion: StalkerLocomotion = $Locomotion as StalkerLocomotion
@onready var audio: StalkerAudio = $Audio as StalkerAudio
@onready var visual: StalkerVisual = $Visual as StalkerVisual
@onready var nav_agent: NavigationAgent3D = $NavAgent as NavigationAgent3D
@onready var door_ray: RayCast3D = $DoorRay as RayCast3D
@onready var head: Marker3D = $Head as Marker3D


func _ready() -> void:
	super()
	locomotion.setup(self)
	audio.setup(self)
	visual.setup(self)
	senses.setup(self)
	brain.setup(self)
	audio.step_taken.connect(visual.on_step)
	locomotion.door_shoved.connect(_on_door_shoved)
	Game.player_died.connect(_on_player_died)
	Game.player_escaped.connect(_on_player_escaped)
	brain.start()


## Menace level used for the 6.5 rows: Game.menace clamped to 1..3.
func menace_index() -> int:
	return clampi(Game.menace, 1, 3)


## The value of a brief 6.5 row at the current menace level.
func by_menace(row: PackedFloat32Array) -> float:
	var index: int = menace_index()
	if index >= row.size():
		return 0.0 if row.is_empty() else row[row.size() - 1]
	return row[index]


func get_hit_count() -> int:
	return _hits


## Routed through the Brain so that every state change runs its state's enter / exit.
func set_state(new_state: StringName) -> void:
	if brain == null:
		super.set_state(new_state)
		return
	brain.change_state(new_state, {})


## Tests / debug start: data keys target (Vector3), spot (HidingSpotBase), duration (float).
func force_state(new_state: StringName, data: Dictionary = {}) -> void:
	_forced_data = data.duplicate()
	if brain == null:
		super.set_state(new_state)
		return
	brain.change_state(new_state, data)


## Called by the Brain only: stores the state and emits state_changed (StalkerBase.set_state).
func apply_state(new_state: StringName) -> void:
	super.set_state(new_state)


func set_sub_step(sub_step: StringName) -> void:
	if sub_step == _sub_step:
		return
	_sub_step = sub_step
	sub_step_changed.emit(sub_step)


func set_inspected_spot(spot: HidingSpotBase) -> void:
	_inspected_spot = spot


func get_head_position() -> Vector3:
	if head != null:
		return head.global_position
	return super.get_head_position()


## Brief 6.6: counts and emits like the base; a hit that lands staggers it.
func apply_hit(from_position: Vector3) -> bool:
	if halted:
		return false
	var landed: bool = super.apply_hit(from_position)
	if landed and brain != null:
		brain.on_hit()
	return landed


## Ground rule 8: the brain stops, it stops moving, every loop stops and nothing more is played.
func halt() -> void:
	if halted:
		return
	halted = true
	brain.halt()
	locomotion.halt()
	senses.halt()
	audio.halt()


func _on_door_shoved(_door: DoorBase) -> void:
	visual.play_once(&"shove_door")


func _on_player_died(_cause: StringName) -> void:
	if halted:
		return
	audio.play_death_sequence()
	var timer: SceneTreeTimer = get_tree().create_timer(Balance.DEATH_CUT_S, false, true)
	timer.timeout.connect(halt)


func _on_player_escaped(_run_time_s: float) -> void:
	halt()
