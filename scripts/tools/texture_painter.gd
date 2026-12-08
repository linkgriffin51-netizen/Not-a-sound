extends RefCounted
## Shared painting helpers and the palette of level_art.md B1.1 for the texture generator
## (scenes/tools/build_textures.tscn). The recipe scripts extend this; coordinates wrap, so tiling
## textures stay seamless. Not used by the game.

# Palette of level_art.md B1.1.
const INK: Color = Color("050608")
const NIGHT: Color = Color("0e131a")
const NIGHT_LIGHT: Color = Color("1a2230")
const SOOT: Color = Color("1e140e")
const ROT: Color = Color("2b1e16")
const BOARD: Color = Color("4a3424")
const PALE_BOARD: Color = Color("7a6248")
const WP_GREEN: Color = Color("5c6447")
const WP_FADED: Color = Color("8a8a63")
const ROSE: Color = Color("8c6a62")
const PLASTER: Color = Color("a39c88")
const STAIN: Color = Color("5a4a32")
const MOULD: Color = Color("2f3a2a")
const TILE_CREAM: Color = Color("b8b29a")
const TILE_GREEN: Color = Color("5f7468")
const CONCRETE: Color = Color("55585a")
const BRICK: Color = Color("4e2f27")
const RUST: Color = Color("7a3b1e")
const ENAMEL: Color = Color("c9c4b0")
const CARPET_RED: Color = Color("5a2a26")
const RUG_OCHRE: Color = Color("7a5a2e")
const DOOR_GREEN: Color = Color("2f4a3a")
const ACCENT_ORANGE: Color = Color("d9822b")
const ACCENT_BRASS: Color = Color("b8963a")
const PAPER: Color = Color("d9cfb4")
const BONE: Color = Color("d8d2c0")
const STALKER_SKIN: Color = Color("121417")
const FURNACE: Color = Color("ff6a1f")
const GROUT: Color = Color("2b2a26")
const CLEAR: Color = Color(1.0, 1.0, 1.0, 0.0)
const WHITE: Color = Color(1.0, 1.0, 1.0, 1.0)
const BAYER: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]


func _img(w: int, h: int, c: Color) -> Image:
	var img: Image = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	img.fill(c)
	return img


func _pget(img: Image, x: int, y: int) -> Color:
	return img.get_pixel(posmod(x, img.get_width()), posmod(y, img.get_height()))


func _pset(img: Image, x: int, y: int, c: Color) -> void:
	img.set_pixel(posmod(x, img.get_width()), posmod(y, img.get_height()), c)


func _mul(img: Image, x: int, y: int, f: float) -> void:
	var c: Color = _pget(img, x, y)
	_pset(img, x, y, Color(c.r * f, c.g * f, c.b * f, c.a))


func _mix(img: Image, x: int, y: int, c: Color, t: float) -> void:
	var old: Color = _pget(img, x, y)
	_pset(img, x, y, Color(old.lerp(c, t), old.a))


func _rect(img: Image, r: Rect2i, c: Color) -> void:
	for y: int in range(r.position.y, r.end.y):
		for x: int in range(r.position.x, r.end.x):
			_pset(img, x, y, c)


func _shade(c: Color, f: float) -> Color:
	return Color(minf(c.r * f, 1.0), minf(c.g * f, 1.0), minf(c.b * f, 1.0), c.a)


func _grey(c: Color, t: float) -> Color:
	var v: float = c.get_luminance()
	return c.lerp(Color(v, v, v, c.a), t)


## (n) per-pixel value noise of +/- amount.
func _noise(img: Image, rng: RandomNumberGenerator, amount: float) -> void:
	for y: int in img.get_height():
		for x: int in img.get_width():
			_mul(img, x, y, 1.0 + rng.randf_range(-amount, amount))


## (b) soft blotches: `count` blurred discs multiplied in (darker by up to `strength`).
func _blotches(img: Image, rng: RandomNumberGenerator, count: int, strength: float) -> void:
	var w: int = img.get_width()
	var h: int = img.get_height()
	for i: int in count:
		var cx: float = rng.randf() * w
		var cy: float = rng.randf() * h
		var r: float = rng.randf_range(0.08, 0.2) * w
		var s: float = strength * rng.randf_range(0.6, 1.0)
		for y: int in range(int(cy - r), int(cy + r) + 1):
			for x: int in range(int(cx - r), int(cx + r) + 1):
				var d: float = Vector2(x - cx, y - cy).length() / r
				if d < 1.0:
					_mul(img, x, y, 1.0 - s * (1.0 - d * d))


## (c) cracks: 1 px random-walk lines.
func _cracks(
	img: Image, rng: RandomNumberGenerator, count: int, c: Color = SOOT, length: int = 24
) -> void:
	for i: int in count:
		_walk(
			img,
			rng,
			Vector2(rng.randf() * img.get_width(), rng.randf() * img.get_height()),
			length,
			c
		)


func _walk(
	img: Image, rng: RandomNumberGenerator, from: Vector2, steps: int, c: Color, dir: float = -1.0
) -> void:
	var p: Vector2 = from
	var a: float = rng.randf() * TAU if dir < 0.0 else dir
	for s: int in steps:
		_pset(img, int(p.x), int(p.y), c)
		a += rng.randf_range(-0.6, 0.6)
		p += Vector2.from_angle(a)


## (q) snap every pixel to the nearest of the given colours and their 25 % darker / lighter shades.
func _quantize(img: Image, base: Array[Color]) -> void:
	var pal: Array[Color] = []
	for c: Color in base:
		for f: float in [1.0, 0.75, 1.25]:
			if pal.size() < 16:
				pal.append(_shade(c, f))
	for y: int in img.get_height():
		for x: int in img.get_width():
			var c: Color = img.get_pixel(x, y)
			var best: Color = pal[0]
			var best_d: float = INF
			for p: Color in pal:
				var d: float = Vector3(c.r - p.r, c.g - p.g, c.b - p.b).length_squared()
				if d < best_d:
					best_d = d
					best = p
			img.set_pixel(x, y, Color(best, c.a))


func _line(
	img: Image,
	a: Vector2,
	b: Vector2,
	c: Color,
	jitter: float = 0.0,
	rng: RandomNumberGenerator = null
) -> void:
	var n: int = maxi(int(a.distance_to(b) * 2.0), 1)
	for i: int in n + 1:
		var p: Vector2 = a.lerp(b, float(i) / n)
		if rng != null and jitter > 0.0:
			p += Vector2(rng.randf_range(-jitter, jitter), rng.randf_range(-jitter, jitter))
		_pset(img, int(p.x), int(p.y), c)


func _disc(img: Image, centre: Vector2, r: float, c: Color, scale: Vector2 = Vector2.ONE) -> void:
	for y: int in range(int(centre.y - r * scale.y) - 1, int(centre.y + r * scale.y) + 2):
		for x: int in range(int(centre.x - r * scale.x) - 1, int(centre.x + r * scale.x) + 2):
			var d: Vector2 = (Vector2(x + 0.5, y + 0.5) - centre) / scale
			if d.length() <= r:
				_pset(img, x, y, c)


## Recessed panel: dark top / left bevel, light bottom / right bevel.
func _bevel(img: Image, r: Rect2i, dark: float, light: float) -> void:
	for x: int in range(r.position.x, r.end.x):
		_mul(img, x, r.position.y, dark)
		_mul(img, x, r.end.y - 1, light)
	for y: int in range(r.position.y, r.end.y):
		_mul(img, r.position.x, y, dark)
		_mul(img, r.end.x - 1, y, light)


func _bayer(x: int, y: int) -> float:
	return (BAYER[(y % 4) * 4 + (x % 4)] + 0.5) / 16.0


## Thick white stroke for icons (4 px by default, round ends).
func _stroke(img: Image, pts: PackedVector2Array, width: float = 4.0, c: Color = WHITE) -> void:
	for i: int in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var lo: Vector2i = Vector2i(a.min(b).floor()) - Vector2i(4, 4)
		var hi: Vector2i = Vector2i(a.max(b).ceil()) + Vector2i(4, 4)
		for y: int in range(maxi(lo.y, 0), mini(hi.y, img.get_height())):
			for x: int in range(maxi(lo.x, 0), mini(hi.x, img.get_width())):
				var p: Vector2 = Vector2(x + 0.5, y + 0.5)
				var q: Vector2 = Geometry2D.get_closest_point_to_segment(p, a, b)
				if p.distance_to(q) <= width * 0.5:
					img.set_pixel(x, y, c)


func _arc(
	centre: Vector2, r: Vector2, from_deg: float, to_deg: float, steps: int = 24
) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in steps + 1:
		var a: float = deg_to_rad(lerpf(from_deg, to_deg, float(i) / steps))
		pts.append(centre + Vector2(cos(a) * r.x, sin(a) * r.y))
	return pts


func _fill_poly(img: Image, poly: PackedVector2Array, c: Color = WHITE) -> void:
	for y: int in img.get_height():
		for x: int in img.get_width():
			if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), poly):
				img.set_pixel(x, y, c)


func _box(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array(
		[
			r.position,
			Vector2(r.end.x, r.position.y),
			r.end,
			Vector2(r.position.x, r.end.y),
			r.position
		]
	)
