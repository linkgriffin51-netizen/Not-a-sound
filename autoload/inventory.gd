extends Node
## Items and counts (tech.md 3.8). Autoload `Inventory`.
## Counted items: `battery` (spares, cap 3) and `ammo` (reserve rounds, no cap). Every other item is
## unique (count 0 / 1). Rounds in the magazine belong to the pistol, charge to the flashlight.

signal item_added(item_id: StringName, amount: int)
signal item_removed(item_id: StringName, amount: int)
signal changed

## Cap per counted item; -1 = no cap.
const COUNTED_CAPS: Dictionary = {&"battery": 3, &"ammo": -1}

var _counts: Dictionary = {}  # item id (StringName) -> int


func _ready() -> void:
	reset()


## Returns the amount actually added (0 if refused: a unique item already held, a fourth battery).
func add_item(item_id: StringName, amount: int = 1) -> int:
	if amount <= 0:
		return 0
	var room: int = _room_for(item_id)
	var added: int = amount if room < 0 else mini(amount, room)
	if not COUNTED_CAPS.has(item_id):
		added = mini(added, 1)
	if added <= 0:
		return 0
	_counts[item_id] = count(item_id) + added
	item_added.emit(item_id, added)
	changed.emit()
	return added


func remove_item(item_id: StringName, amount: int = 1) -> bool:
	if amount <= 0 or count(item_id) < amount:
		return false
	var left: int = count(item_id) - amount
	if left == 0:
		_counts.erase(item_id)
	else:
		_counts[item_id] = left
	item_removed.emit(item_id, amount)
	changed.emit()
	return true


func has_item(item_id: StringName) -> bool:
	return count(item_id) > 0


func count(item_id: StringName) -> int:
	return int(_counts.get(item_id, 0))


func can_add(item_id: StringName, amount: int = 1) -> bool:
	if amount <= 0:
		return false
	var room: int = _room_for(item_id)
	if room < 0:
		return true
	if not COUNTED_CAPS.has(item_id):
		return room >= 1
	return room >= amount


## Empties, then adds `flashlight`.
func reset() -> void:
	_counts.clear()
	changed.emit()
	add_item(&"flashlight")


## Free room for the item: -1 = unlimited.
func _room_for(item_id: StringName) -> int:
	if COUNTED_CAPS.has(item_id):
		var cap: int = int(COUNTED_CAPS[item_id])
		return -1 if cap < 0 else maxi(cap - count(item_id), 0)
	return 1 - mini(count(item_id), 1)
