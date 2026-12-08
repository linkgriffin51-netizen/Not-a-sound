class_name MuzzleFlash
extends Node3D
## The muzzle flash (tech.md 5.5; level_art B5.3): an OmniLight3D 0.3 m in front of the camera, on for
## 0.08 s, and three additive quads at the muzzle with a random roll, visible 0.05 s. Timed in physics
## frames, so it pauses with the tree.

signal flashed

## Light (level_art B5.3 / brief 5.4): lights 8 m around the player for 0.08 s.
@export var light_color: Color = Color("ffd9a0")
@export var light_energy: float = 6.0
@export var light_range_m: float = 8.0
@export var light_on_s: float = 0.08
## Sprite: visible 0.05 s with a random roll each shot.
@export var sprite_on_s: float = 0.05

var _light_left_s: float = 0.0
var _sprite_left_s: float = 0.0
var _roll: Transform3D = Transform3D.IDENTITY
var _fresh: bool = false  # flashed this physics frame: the first tick does not count

@onready var light: OmniLight3D = $Light as OmniLight3D
@onready var sprite: Node3D = $Sprite as Node3D


func _ready() -> void:
	light.light_color = light_color
	light.light_energy = light_energy
	light.omni_range = light_range_m
	light.shadow_enabled = false
	light.light_cull_mask = 0xFFFFFFFF
	light.visible = false
	sprite.visible = false


func _physics_process(delta: float) -> void:
	if _fresh:
		_fresh = false
		return
	if _light_left_s > 0.0:
		_light_left_s -= delta
		if _light_left_s <= 0.0001:
			_light_left_s = 0.0
			light.visible = false
	if _sprite_left_s > 0.0:
		_sprite_left_s -= delta
		if _sprite_left_s <= 0.0001:
			_sprite_left_s = 0.0
			sprite.visible = false


## One flash: light on for light_on_s, the quads for sprite_on_s at a new random roll about the barrel.
## `at` is the muzzle in this node's parent space (origin = muzzle, -Z = barrel).
func flash(at: Transform3D) -> void:
	_light_left_s = light_on_s
	_sprite_left_s = sprite_on_s
	_fresh = true
	light.visible = true
	_roll = Transform3D(Basis(Vector3.BACK, randf_range(0.0, TAU)), Vector3.ZERO)
	follow(at)
	sprite.visible = true
	flashed.emit()


## Keeps the quads on the muzzle while the gun kicks (`at` as in flash()).
func follow(at: Transform3D) -> void:
	sprite.transform = at * _roll


## Switches both parts off at once (end states, holster).
func cut() -> void:
	_light_left_s = 0.0
	_sprite_left_s = 0.0
	light.visible = false
	sprite.visible = false


func is_light_on() -> bool:
	return light.visible
