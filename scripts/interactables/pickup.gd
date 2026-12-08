class_name Pickup
extends Interactable
## An item lying in the house (tech.md 5.6; brief 2.3, 6.3; sound.md 4.6; level_art A5.2). TAP: the
## item goes into Inventory with its sound and noise, then the pickup is freed. Refused (a fourth
## battery): prompt carry_full, the refusal tap (2D, no noise event), and it stays.
## A pickup whose `container_id` names a Storage or a Breakable is "contained": hidden and not a target
## of its own until its container hands it out (Storage.take_next / Breakable smash).
## Scene: Body (StaticBody3D, layer 16) with its Shape; meshes; for pickup_key.tscn KeyStudy and
## KeyFrontDoor (the one matching item_id is shown).

signal collected(item_id: StringName)

@export var item_id: StringName = &"battery"
@export var amount: int = 1
@export var container_id: StringName = &""  # storage or breakable holding it; &"" = lying free

@export_group("Sound")
@export var sfx_pickup: StringName = &"pickup_battery"
@export var sfx_refused: StringName = &"ui_tap"
@export var pickup_loudness: float = -1.0  # -1 = the group's manifest value (brief 6.3)
@export var refused_pitch: float = 0.7

var _contained: bool = false
var _taken: bool = false

@onready var _body: StaticBody3D = $Body


func _ready() -> void:
	if interactable_type == &"":
		interactable_type = Ids.TYPE_PICKUP
	super()
	_show_item_variant()
	set_contained(container_id != &"")


func get_prompt(_actor: PlayerBase) -> String:
	if not Inventory.can_add(item_id, amount):
		return GameText.get_text(GameText.PROMPTS, &"carry_full")
	return GameText.get_text(GameText.PROMPTS, &"take")


func can_interact(_actor: PlayerBase) -> bool:
	return enabled and not _contained and not _taken


func interact(actor: PlayerBase, mode: StringName) -> void:
	if not can_interact(actor):
		return
	super(actor, mode)
	collect(actor)


## Adds the item. True when it was taken (sound + noise, then freed); false when refused (refusal tap,
## no noise event, the pickup stays). Storages call this for their contents.
func collect(_actor: PlayerBase) -> bool:
	if _taken:
		return false
	if not Inventory.can_add(item_id, amount) or Inventory.add_item(item_id, amount) <= 0:
		refuse()
		return false
	_taken = true
	if sfx_pickup != &"":
		Sfx.play_noise(sfx_pickup, global_position, self, pickup_loudness)
	collected.emit(item_id)
	visible = false
	_set_collider(false)
	queue_free()
	return true


## The refusal tap of a full pocket (2D on UI, no noise event).
func refuse() -> void:
	if sfx_refused != &"":
		Sfx.play(sfx_refused, Sfx.NO_POSITION, 0.0, refused_pitch)


## Contained: hidden, collider off, never a target of its own.
func set_contained(value: bool) -> void:
	_contained = value
	visible = not value
	_set_collider(not value)
	availability_changed.emit()


func is_contained() -> bool:
	return _contained


## The container breaks (the bank): the pickup appears where the level put it.
func release_from_container() -> void:
	set_contained(false)


func _set_collider(on: bool) -> void:
	if _body == null:
		return
	_body.collision_layer = Ids.LAYER_INTERACTABLES if on else 0
	_body.collision_mask = 0
	for child: Node in _body.get_children():
		if child is CollisionShape3D:
			(child as CollisionShape3D).set_deferred(&"disabled", not on)


## pickup_key.tscn carries both key models; show the one of this item.
func _show_item_variant() -> void:
	var study: Node3D = get_node_or_null(^"KeyStudy") as Node3D
	var front: Node3D = get_node_or_null(^"KeyFrontDoor") as Node3D
	if study != null:
		study.visible = item_id != Ids.ITEM_KEY_FRONT_DOOR
	if front != null:
		front.visible = item_id == Ids.ITEM_KEY_FRONT_DOOR
