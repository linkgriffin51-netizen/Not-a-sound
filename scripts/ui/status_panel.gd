class_name StatusPanel
extends Control
## Battery, carried key items, ammo, the stamina arc, the breath ring and the battery-swap arc
## (brief 9.1, level_art B6.2 / B6.3). Battery and key items keep their distance from the left safe
## edge and the top; ammo, stamina, breath and the swap arc follow their buttons. Rings and the battery
## cell are drawn by code; icons are the look package's PNGs.

@export var color: Color = Color("e8e4d8")
@export var alert_color: Color = Color("a32a22")
## Battery shows for this long after any change of charge or spares (brief 9.1).
@export var battery_show_s: float = 3.0
## Under this charge the last segment turns red and blinks (brief 9.1: 20 %).
@export var battery_low_ratio: float = 0.2
@export var blink_hz: float = 2.0
@export var battery_segments: int = 4
@export var battery_line_px: float = 3.0
@export var key_alpha: float = 0.7
@export var key_pop_scale: float = 1.3
@export var key_pop_s: float = 0.2
## Key icons: 48 px, 12 px apart, in a row from the KeyItems origin (level_art B6.2).
@export var key_icon_px: float = 48.0
@export var key_gap_px: float = 12.0
@export var stamina_radius_px: float = 52.0
@export var stamina_line_px: float = 4.0
@export var stamina_alpha: float = 0.6
@export var breath_radius_px: float = 112.0
@export var breath_line_px: float = 6.0
@export var breath_alpha: float = 0.8
## Seconds of air (brief 7: 7 s); under breath_alert_s left the ring turns red and pulses.
@export var breath_capacity_s: float = 7.0
@export var breath_alert_s: float = 2.0
@export var breath_pulse_hz: float = 4.0
## FLASHLIGHT: while held, a thin arc fills over the battery-swap hold (brief 5.3: 0.5 s).
@export var swap_hold_s: float = 0.5
@export var swap_radius_px: float = 52.0
@export var swap_line_px: float = 3.0
@export var swap_alpha: float = 0.8
## Ammo text fades with the pistol.
@export var fade_s: float = 0.15
## Key item icons by item id, in display order.
@export var key_items: Array[StringName] = [&"key_study", &"key_front_door", &"crowbar"]

## Set by the HUD.
var touch_controls: TouchControls = null

var _battery_left_s: float = 0.0
var _last_battery_ratio: float = -1.0
var _last_spares: int = -1
var _time: float = 0.0
var _key_pop: Dictionary = {}  # item id -> seconds since it appeared
var _ammo_alpha: float = 0.0
var _base_offsets: Dictionary = {}  # Control -> Vector4 (left, top, right, bottom)

@onready var _battery: Control = $Battery
@onready var _spares: Label = $BatterySpares
@onready var _keys: Control = $KeyItems
@onready var _ammo: HBoxContainer = $Ammo
@onready var _ammo_magazine: Label = $Ammo/Magazine
@onready var _ammo_rest: Label = $Ammo/Rest


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for node: Control in [_battery, _spares, _keys, _ammo]:
		_base_offsets[node] = Vector4(
			node.offset_left, node.offset_top, node.offset_right, node.offset_bottom
		)
	Inventory.changed.connect(_on_inventory_changed)
	Game.run_started.connect(_on_run_started)
	_reset_keys()
	_ammo.modulate.a = 0.0
	_ammo.visible = false


func _process(delta: float) -> void:
	_time += delta
	_battery_left_s = maxf(_battery_left_s - delta, 0.0)
	var player: PlayerBase = _player()
	_track_battery(player)
	_update_keys(delta)
	_update_ammo(player, delta)
	var battery_on: bool = is_battery_shown()
	_battery.visible = battery_on
	_spares.visible = battery_on
	_spares.text = "x %d" % Inventory.count(Ids.ITEM_BATTERY)
	queue_redraw()


func _draw() -> void:
	var player: PlayerBase = _player()
	if _battery.visible:
		_draw_battery(player)
	if player == null or touch_controls == null or not touch_controls.is_visible_in_tree():
		return
	_draw_stamina(player)
	_draw_breath(player)
	_draw_swap()


## Keeps battery and key items at their distance from the left safe edge and the top, ammo from the
## right safe edge (level_art B6 anchoring).
func apply_layout(extra_left: float, extra_right: float, extra_top: float) -> void:
	for node: Control in [_battery, _spares, _keys]:
		var base: Vector4 = _base_offsets[node]
		node.offset_left = base.x + extra_left
		node.offset_right = base.z + extra_left
		node.offset_top = base.y + extra_top
		node.offset_bottom = base.w + extra_top
	var ammo_base: Vector4 = _base_offsets[_ammo]
	_ammo.offset_left = ammo_base.x - extra_right
	_ammo.offset_right = ammo_base.z - extra_right


## Brief 9.1: while the flashlight is on and for battery_show_s after any change.
func is_battery_shown() -> bool:
	var player: PlayerBase = _player()
	if player == null:
		return false
	return player.get_flag(Ids.PFLAG_FLASHLIGHT_ON) or _battery_left_s > 0.0


func is_ammo_shown() -> bool:
	var player: PlayerBase = _player()
	return player != null and player.get_flag(Ids.PFLAG_PISTOL_DRAWN) and not player.is_hiding()


## Stamina arc on screen (below 100 %, SPRINT shown).
func is_stamina_shown() -> bool:
	var player: PlayerBase = _player()
	if player == null or touch_controls == null:
		return false
	if not touch_controls.is_visible_in_tree():
		return false
	var sprint: TouchButton = touch_controls.get_button(Ids.ACT_SPRINT)
	return sprint != null and sprint.is_shown() and player.get_stamina_ratio() < 1.0


## Breath ring on screen (only while hiding).
func is_breath_shown() -> bool:
	var player: PlayerBase = _player()
	return player != null and player.is_hiding()


func _player() -> PlayerBase:
	var player: PlayerBase = Game.player
	if player != null and not is_instance_valid(player):
		return null
	return player


func _blink_on(hz: float) -> bool:
	return fmod(_time * hz, 1.0) < 0.5


func _track_battery(player: PlayerBase) -> void:
	if player == null:
		return
	var ratio: float = player.get_battery_ratio()
	var spares: int = Inventory.count(Ids.ITEM_BATTERY)
	var percent: float = floorf(ratio * 100.0)
	if _last_battery_ratio >= 0.0 and (percent != _last_battery_ratio or spares != _last_spares):
		_battery_left_s = battery_show_s
	_last_battery_ratio = percent
	_last_spares = spares


func _draw_battery(player: PlayerBase) -> void:
	var rect: Rect2 = Rect2(_battery.position, _battery.size)
	var nub_w: float = 6.0
	var cell: Rect2 = Rect2(rect.position, Vector2(rect.size.x - nub_w, rect.size.y))
	draw_rect(cell, color, false, battery_line_px)
	var nub_h: float = rect.size.y * 0.4
	draw_rect(
		Rect2(
			Vector2(cell.end.x, rect.position.y + (rect.size.y - nub_h) * 0.5),
			Vector2(nub_w, nub_h)
		),
		color,
		true
	)
	var ratio: float = player.get_battery_ratio() if player != null else 0.0
	var lit: int = ceili(ratio * battery_segments - 0.0001)
	var inner: Rect2 = cell.grow(-battery_line_px - 2.0)
	var gap: float = 3.0
	var seg_w: float = (inner.size.x - gap * (battery_segments - 1)) / battery_segments
	var low: bool = ratio < battery_low_ratio
	for i: int in battery_segments:
		if i >= lit:
			break
		var seg_color: Color = color
		if low:
			if not _blink_on(blink_hz):
				continue
			seg_color = alert_color
		var x: float = inner.position.x + i * (seg_w + gap)
		draw_rect(Rect2(Vector2(x, inner.position.y), Vector2(seg_w, inner.size.y)), seg_color)


func _draw_stamina(player: PlayerBase) -> void:
	if not is_stamina_shown():
		return
	var centre: Vector2 = touch_controls.get_button(Ids.ACT_SPRINT).get_centre()
	var winded: bool = player.get_flag(Ids.PFLAG_WINDED)
	if winded and not _blink_on(blink_hz):
		return
	var c: Color = Color(alert_color if winded else color, stamina_alpha)
	var ratio: float = clampf(player.get_stamina_ratio(), 0.0, 1.0)
	if ratio <= 0.0:
		return
	var start: float = -PI * 0.5
	draw_arc(centre, stamina_radius_px, start, start + TAU * ratio, 48, c, stamina_line_px, true)


func _draw_breath(player: PlayerBase) -> void:
	if not is_breath_shown():
		return
	var button: TouchButton = touch_controls.get_button(Ids.ACT_HOLD_BREATH)
	if button == null:
		return
	var ratio: float = clampf(player.get_breath_ratio(), 0.0, 1.0)
	var alert: bool = ratio * breath_capacity_s < breath_alert_s
	var alpha: float = breath_alpha
	if alert:
		alpha *= 0.55 + 0.45 * cos(TAU * breath_pulse_hz * _time)
	var c: Color = Color(alert_color if alert else color, alpha)
	if ratio <= 0.0:
		return
	var start: float = -PI * 0.5
	draw_arc(
		button.get_centre(),
		breath_radius_px,
		start,
		start + TAU * ratio,
		96,
		c,
		breath_line_px,
		true
	)


func _draw_swap() -> void:
	var button: TouchButton = touch_controls.get_button(Ids.ACT_FLASHLIGHT)
	if button == null or not button.is_shown() or not Controls.is_held(Ids.ACT_FLASHLIGHT):
		return
	var ratio: float = Controls.get_held_time(Ids.ACT_FLASHLIGHT) / maxf(swap_hold_s, 0.001)
	if ratio <= 0.0 or ratio >= 1.0:
		return
	var start: float = -PI * 0.5
	draw_arc(
		button.get_centre(),
		swap_radius_px,
		start,
		start + TAU * ratio,
		48,
		Color(color, swap_alpha),
		swap_line_px,
		true
	)


func _update_keys(delta: float) -> void:
	var slot: int = 0
	for i: int in mini(key_items.size(), _keys.get_child_count()):
		var icon: Control = _keys.get_child(i) as Control
		var item: StringName = key_items[i]
		var owned: bool = Inventory.has_item(item)
		if owned and not icon.visible:
			icon.visible = true
			_key_pop[item] = 0.0
		elif not owned:
			icon.visible = false
			_key_pop.erase(item)
		if not owned:
			continue
		var t: float = float(_key_pop.get(item, key_pop_s)) + delta
		_key_pop[item] = t
		var k: float = clampf(t / maxf(key_pop_s, 0.001), 0.0, 1.0)
		var s: float = lerpf(key_pop_scale, 1.0, k)
		icon.position = Vector2(slot * (key_icon_px + key_gap_px), 0.0)
		icon.size = Vector2(key_icon_px, key_icon_px)
		slot += 1
		icon.pivot_offset = icon.size * 0.5
		icon.scale = Vector2(s, s)
		icon.modulate = Color(1.0, 1.0, 1.0, key_alpha)


func _update_ammo(player: PlayerBase, delta: float) -> void:
	var shown: bool = is_ammo_shown()
	_ammo_alpha = move_toward(_ammo_alpha, 1.0 if shown else 0.0, delta / maxf(fade_s, 0.001))
	_ammo.modulate.a = _ammo_alpha
	_ammo.visible = _ammo_alpha > 0.0
	if player == null:
		return
	var magazine: int = player.get_magazine()
	_ammo_magazine.text = str(magazine)
	_ammo_rest.text = " / %d" % Inventory.count(Ids.ITEM_AMMO)
	_ammo_magazine.add_theme_color_override(&"font_color", alert_color if magazine == 0 else color)


func _reset_keys() -> void:
	_key_pop.clear()
	for child: Node in _keys.get_children():
		(child as Control).visible = false


func _on_inventory_changed() -> void:
	var spares: int = Inventory.count(Ids.ITEM_BATTERY)
	if _last_spares >= 0 and spares != _last_spares and _player() != null:
		_battery_left_s = battery_show_s


func _on_run_started() -> void:
	_battery_left_s = 0.0
	_last_battery_ratio = -1.0
	_last_spares = -1
	_reset_keys()
