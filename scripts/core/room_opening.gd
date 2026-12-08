class_name RoomOpening
extends Node3D
## A doorless connection between two rooms (archways, the foyer-hallway gap, the stair foot). An edge
## of Level's room graph that always lets sound and the stalker through (tech.md 3.5, 3.9).

@export var room_a: StringName = &""
@export var room_b: StringName = &""


func _ready() -> void:
	Level.register(self)


func _exit_tree() -> void:
	Level.unregister(self)
