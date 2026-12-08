class_name HidingOverlay
extends TextureRect
## The view from inside a hiding spot (tech.md 5.8, level_art B6.6): a full-screen mask of the spot's
## kind, shown from hiding_entered to hiding_exited, cropped (never letterboxed) on other screen
## shapes. It opens with the spot's peek amount, is ripped off when the spot's tear_started fires (gone
## by Balance.TEAR_RIP_S) and is removed at player_died.

## Kind ("closet", "locker", "under_bed") -> mask texture.
@export var overlays: Dictionary = {
	&"closet": preload("res://assets/ui/overlays/ui_slats_closet.png"),
	&"locker": preload("res://assets/ui/overlays/ui_slats_locker.png"),
	&"under_bed": preload("res://assets/ui/overlays/ui_underbed.png"),
}
## Kind -> clear opening at full peek, as a share of the screen width (closet 28 %, locker 22 %).
@export var peek_open_ratio: Dictionary = {&"closet": 0.28, &"locker": 0.22}
## Under the bed the mask covers the top 55 % and lifts until only the top 15 % is covered.
@export var bed_cover_ratio: float = 0.55
@export var bed_peek_cover_ratio: float = 0.15
## The latch side, where the peek opening appears; the overlay slides toward the other (hinge) side.
@export_enum("right", "left") var latch_side: String = "right"
## Kind -> seconds from tear_started until the rip starts (closet 0.4, locker 0.4, under_bed 0.65).
@export var rip_delay_s: Dictionary = {&"closet": 0.4, &"locker": 0.4, &"under_bed": 0.65}
@export var rip_s: float = 0.15
## P2 (level_art V4): the clear gaps darken by this while it inspects the player's closet / locker.
@export var inspect_darken: float = 0.4

var _spot: HidingSpotBase = null
var _kind: StringName = &""
var _tearing: bool = false
var _tear_t: float = 0.0
var _offset: Vector2 = Vector2.ZERO

@onready var _gap_shade: ColorRect = $GapShade


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gap_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Game.player_died.connect(_on_player_died)
	Game.run_requested.connect(hide_overlay)
	hide_overlay()


func _process(delta: float) -> void:
	if not visible:
		return
	if _spot != null and not is_instance_valid(_spot):
		hide_overlay()
		return
	var view: Vector2 = get_parent_area_size()
	if _tearing:
		_tear_t += delta
		var start: float = float(rip_delay_s.get(_kind, 0.4))
		var k: float = clampf((_tear_t - start) / maxf(rip_s, 0.001), 0.0, 1.0)
		_offset = _rip_offset(view, k)
		if k >= 1.0:
			visible = false
	else:
		_offset = get_peek_offset(view, _spot.get_peek_amount() if _spot != null else 0.0)
	position = _offset
	size = view
	_gap_shade.visible = _is_inspected()
	_gap_shade.color = Color(0.0, 0.0, 0.0, inspect_darken)


## Shows the mask of `spot`'s kind and follows the spot's peek amount and tear-open.
func show_for(spot: HidingSpotBase) -> void:
	if spot == null:
		hide_overlay()
		return
	if _spot != null and is_instance_valid(_spot) and _spot.tear_started.is_connected(_on_tear):
		_spot.tear_started.disconnect(_on_tear)
	_spot = spot
	_kind = StringName(spot.kind)
	texture = overlays.get(_kind, null) as Texture2D
	_tearing = false
	_tear_t = 0.0
	_offset = Vector2.ZERO
	position = Vector2.ZERO
	size = get_parent_area_size()
	if not spot.tear_started.is_connected(_on_tear):
		spot.tear_started.connect(_on_tear)
	visible = true


func hide_overlay() -> void:
	if _spot != null and is_instance_valid(_spot) and _spot.tear_started.is_connected(_on_tear):
		_spot.tear_started.disconnect(_on_tear)
	_spot = null
	_tearing = false
	visible = false
	position = Vector2.ZERO


func get_kind() -> StringName:
	return _kind


func is_tearing() -> bool:
	return _tearing


## The mask's displacement for a peek amount 0 - 1 on a view of `view` size.
func get_peek_offset(view: Vector2, amount: float) -> Vector2:
	var a: float = clampf(amount, 0.0, 1.0)
	if _kind == &"under_bed":
		return Vector2(0.0, -a * (bed_cover_ratio - bed_peek_cover_ratio) * view.y)
	var opening: float = float(peek_open_ratio.get(_kind, 0.0)) * view.x * a
	return Vector2(-opening if latch_side == "right" else opening, 0.0)


## The current displacement of the mask.
func get_mask_offset() -> Vector2:
	return _offset


func _rip_offset(view: Vector2, k: float) -> Vector2:
	var from: Vector2 = get_peek_offset(view, _spot.get_peek_amount() if _spot != null else 0.0)
	var to: Vector2 = Vector2(0.0, -view.y)
	if _kind != &"under_bed":
		to = Vector2(-view.x if latch_side == "right" else view.x, 0.0)
	return from.lerp(to, k)


func _is_inspected() -> bool:
	if _kind == &"under_bed" or _spot == null or _tearing:
		return false
	var stalker: StalkerBase = Game.stalker
	if stalker == null or not is_instance_valid(stalker):
		return false
	return stalker.get_inspected_spot() == _spot


func _on_tear() -> void:
	if _tearing:
		return
	_tearing = true
	_tear_t = 0.0


func _on_player_died(_cause: StringName) -> void:
	hide_overlay()
