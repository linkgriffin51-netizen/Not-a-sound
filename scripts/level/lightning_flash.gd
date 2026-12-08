class_name LightningFlash
extends Node
## P1 lightning (level_art A3): on cue `thunder_incoming` the shared `flat_night` material (every
## night-gap quad) and `backdrop_yard` switch to `flash_color` for 0.10 s, back for 0.06 s, then
## `after_color` for 0.08 s, then back to normal. These are shared material files, so the tint is
## restored afterwards and on _exit_tree (tech.md 7, 8). No light is cast into the rooms.

const TINT: StringName = &"tint"

@export var materials: Array[ShaderMaterial] = [
	preload("res://assets/materials/flat_night.tres"),
	preload("res://assets/materials/backdrop_yard.tres"),
]
@export var flash_color: Color = Color("bfd4ff")
@export var after_color: Color = Color("8fa6d6")
@export var flash_s: float = 0.10
@export var gap_s: float = 0.06
@export var after_s: float = 0.08

var _saved: Array[Color] = []
var _serial: int = 0
var _flashing: bool = false


func _ready() -> void:
	Game.cue_fired.connect(_on_cue_fired)


func _exit_tree() -> void:
	_restore()


func is_flashing() -> bool:
	return _flashing


## One flash sequence; a new call restarts it.
func flash() -> void:
	_serial += 1
	var serial: int = _serial
	if not _flashing:
		_saved.clear()
		for material: ShaderMaterial in materials:
			_saved.append(_get_tint(material))
		_flashing = true
	_set_all(flash_color)
	await get_tree().create_timer(flash_s, false).timeout
	if serial != _serial or not _flashing:
		return
	_restore_colors()
	await get_tree().create_timer(gap_s, false).timeout
	if serial != _serial or not _flashing:
		return
	_set_all(after_color)
	await get_tree().create_timer(after_s, false).timeout
	if serial != _serial or not _flashing:
		return
	_restore()


func _restore() -> void:
	if not _flashing:
		return
	_restore_colors()
	_flashing = false


func _restore_colors() -> void:
	for i: int in mini(materials.size(), _saved.size()):
		if materials[i] != null:
			materials[i].set_shader_parameter(TINT, _saved[i])


func _set_all(color: Color) -> void:
	for material: ShaderMaterial in materials:
		if material != null:
			material.set_shader_parameter(TINT, color)


func _get_tint(material: ShaderMaterial) -> Color:
	if material == null:
		return Color.WHITE
	var value: Variant = material.get_shader_parameter(TINT)
	return value if value is Color else Color.WHITE


func _on_cue_fired(cue_id: StringName) -> void:
	if cue_id == Ids.CUE_THUNDER_INCOMING:
		flash()
