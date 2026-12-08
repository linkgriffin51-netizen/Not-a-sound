class_name Breakable
extends Interactable
## piggy_bank (tech.md 5.6; brief 2.1, S2; sound.md 4.6, 8.3; level_art A4). HOLD 0.8 s "smash".
## Hold begin: the arm goes back (cloth_rustle +4 dB, LAYER). Released early: silent. Finished: the
## smash (EVENT 1.00, house-wide), the pig swaps to its static shards, the Shards burst plays, every
## Pickup whose container_id is this instance_id appears where the level put it with the key drop
## 0.45 s later at it, and Game flag bank_smashed.
## Scene: Bank (intact meshes), ShardPieces (static shards, hidden; Floor* ones lie at the wall foot),
## Shards (FxBurst bank_shards), Body (StaticBody3D, layer 16).

@export var hold_s: float = 0.8
@export var floor_drop_m: float = 1.27  # shelf height: the floor shards lie this far below the bank
@export var drop_delay_s: float = 0.45

@export_group("Sound")
@export var sfx_windup: StringName = &"cloth_rustle"
@export var sfx_smash: StringName = &"bank_smash"
@export var sfx_drop: StringName = &"key_drop"
@export var windup_db: float = 4.0
@export var smash_loudness: float = -1.0  # -1 = the manifest value (1.00, brief 6.3)

var _broken: bool = false

@onready var _bank: Node3D = $Bank
@onready var _pieces: Node3D = $ShardPieces
@onready var _floor_pieces: Node3D = $ShardPieces/Floor
@onready var _shards: FxBurst = $Shards
@onready var _body: StaticBody3D = $Body


func _ready() -> void:
	if interactable_type == &"":
		interactable_type = Ids.TYPE_BREAKABLE
	super()
	_floor_pieces.position.y = -floor_drop_m
	_pieces.visible = false


func get_kind(_actor: PlayerBase) -> Kind:
	return Kind.HOLD


func get_prompt(_actor: PlayerBase) -> String:
	return GameText.get_text(GameText.PROMPTS, &"smash")


func can_interact(_actor: PlayerBase) -> bool:
	return enabled and not _broken


func get_hold_duration(_actor: PlayerBase) -> float:
	return hold_s


func hold_begin(actor: PlayerBase) -> void:
	if not can_interact(actor):
		return
	super(actor)
	if sfx_windup != &"":
		Sfx.play(sfx_windup, global_position, windup_db, 1.0)


func hold_finished(_actor: PlayerBase) -> void:
	if _broken:
		return
	_broken = true
	if sfx_smash != &"":
		Sfx.play_noise(sfx_smash, global_position, self, smash_loudness)
	_bank.visible = false
	_pieces.visible = true
	_body.collision_layer = 0
	_shards.play()
	for pickup: Pickup in _contained_pickups():
		pickup.release_from_container()
		_later(drop_delay_s, _on_drop.bind(pickup))
	Game.set_flag(Ids.FLAG_BANK_SMASHED, true)
	availability_changed.emit()


func is_broken() -> bool:
	return _broken


func _contained_pickups() -> Array[Pickup]:
	var found: Array[Pickup] = []
	if instance_id == &"":
		return found
	for item: Interactable in Level.get_interactables(Ids.TYPE_PICKUP):
		var pickup: Pickup = item as Pickup
		if pickup != null and pickup.container_id == instance_id:
			found.append(pickup)
	return found


func _on_drop(pickup: Pickup) -> void:
	if sfx_drop == &"" or not is_instance_valid(pickup):
		return
	if Game.state != Ids.STATE_DEAD and Game.state != Ids.STATE_ESCAPED:
		Sfx.play(sfx_drop, pickup.global_position)


func _later(delay_s: float, callback: Callable) -> void:
	if delay_s <= 0.0 or not is_inside_tree():
		callback.call()
		return
	get_tree().create_timer(delay_s, false, true).timeout.connect(callback)
