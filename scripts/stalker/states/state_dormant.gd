extends StalkerState
## Dormant (S1, menace 0): it lies at nest_point behind the padlocked door. A noise of 0.30 or more
## (cooldown 10 s), and once, forced, 0.6 s after note_01 is closed, makes it stir. The smash of the
## bank (flag bank_smashed) starts the breakout.

const BANK_ID: StringName = &"piggy_bank"

var _last_stir_s: float = -INF
var _forced_done: bool = false


func enter(_data: Dictionary) -> void:
	stand(&"sleep_curl")
	stalker.audio.set_vocal_mode(&"")
	var nest: Node3D = Level.get_point(&"nest_point")
	if nest != null and stalker.global_position.distance_to(nest.global_position) > 0.5:
		# It starts here; the level places it, this only keeps the contract when it does not.
		stalker.global_position = nest.global_position
	if not Game.note_closed.is_connected(_on_note_closed):
		Game.note_closed.connect(_on_note_closed)
	if not Game.flag_changed.is_connected(_on_flag_changed):
		Game.flag_changed.connect(_on_flag_changed)


func exit() -> void:
	if Game.note_closed.is_connected(_on_note_closed):
		Game.note_closed.disconnect(_on_note_closed)
	if Game.flag_changed.is_connected(_on_flag_changed):
		Game.flag_changed.disconnect(_on_flag_changed)
	stalker.audio.stop_breath(0.3)


func tick(_delta: float) -> void:
	stalker.audio.start_dormant_breath()
	if bool(Game.get_flag(Ids.FLAG_BANK_SMASHED)):
		brain.change_state(Ids.STALKER_BREAKOUT, {})


func on_raw_noise(event: NoiseEvent) -> void:
	if event.loudness < stalker.stir_loudness:
		return
	# The smash of the bank starts the breakout (its noise comes just before the flag): no stir, the
	# 2.5 s after it are the deliberate silence of S2.
	if _is_bank(event.source):
		return
	if now() - _last_stir_s < stalker.stir_cooldown_s:
		return
	_stir()


## Dormant cannot be hurt and does not notice anything.
func on_noticed(_cause: StringName) -> void:
	pass


func on_saw_hide(_spot: HidingSpotBase) -> void:
	pass


func on_hit() -> void:
	pass


func _stir() -> void:
	_last_stir_s = now()
	stalker.audio.play_stir()
	Game.cue(Ids.CUE_S1_STIR)


func _is_bank(source: Node) -> bool:
	if source == null or not is_instance_valid(source):
		return false
	if source is Interactable and (source as Interactable).instance_id == BANK_ID:
		return true
	return source == Level.get_by_id(BANK_ID)


func _forced_stir() -> void:
	if is_active():
		_stir()


func _on_note_closed(note_id: StringName) -> void:
	if note_id != Ids.ITEM_NOTE_01 or _forced_done or not is_active():
		return
	_forced_done = true
	brain.after(stalker.note_stir_delay_s, _forced_stir, self)


func _on_flag_changed(flag: StringName, value: Variant) -> void:
	if flag == Ids.FLAG_BANK_SMASHED and bool(value) and is_active():
		brain.change_state(Ids.STALKER_BREAKOUT, {})
