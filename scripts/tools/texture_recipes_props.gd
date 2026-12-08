extends "res://scripts/tools/texture_painter.gd"
## Recipes of level_art.md B1.2, second half: props, backdrops, decals, debris, characters, effects.
## One function per texture, named as the PNG; each takes the RNG seeded from that name.


func books(rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(64, 32, SOOT)
	var colours: Array[Color] = [
		CARPET_RED, DOOR_GREEN, BOARD, WP_GREEN, RUG_OCHRE, Color("4a2a3a"), STAIN
	]
	var x: int = 1
	var n: int = 0
	while x < 62 and n < 12:
		var wid: int = rng.randi_range(4, 7)
		if n == 6:
			x += 4
		var c: Color = _shade(
			colours[rng.randi_range(0, colours.size() - 1)], rng.randf_range(0.8, 1.1)
		)
		var top: int = rng.randi_range(2, 9)
		var lean: int = 4 if n == 9 else 0
		for y: int in range(top, 32):
			var shift: int = int(lean * float(32 - y) / 32.0)
			for i: int in wid:
				if x + i + shift < 64:
					var band: bool = y == top + 2 or y == 28
					_pset(img, x + i + shift, y, _shade(c, 1.3 if band else 1.0))
		x += wid + (1 if lean > 0 else 0)
		n += 1
	_noise(img, rng, 0.05)
	return img


func label_tins(rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(32, 32, STAIN)
	var grounds: Array[Color] = [Color("3a3f3a"), Color("6a6458"), Color("8a7a5e"), Color("7a6248")]
	for cell: int in 4:
		var o: Vector2i = Vector2i((cell % 2) * 16, (cell / 2) * 16)
		_rect(img, Rect2i(o.x, o.y, 16, 16), grounds[cell])
		_rect(img, Rect2i(o.x + 2, o.y + 5, 12, 6), _shade(PAPER, 0.7))
		_rect(img, Rect2i(o.x + 4, o.y + 7, 8, 1), _shade(STAIN, 0.8))
		_rect(img, Rect2i(o.x + 4, o.y + 9, 5, 1), _shade(STAIN, 0.8))
		_rect(img, Rect2i(o.x, o.y, 16, 1), _shade(grounds[cell], 1.3))
	_noise(img, rng, 0.06)
	return img


func tool_wall(rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(64, 32, PALE_BOARD)
	_noise(img, rng, 0.05)
	for y: int in range(2, 32, 4):
		for x: int in range(2, 64, 4):
			_pset(img, x, y, SOOT)
	var saw: PackedVector2Array = [
		Vector2(3, 6), Vector2(18, 9), Vector2(18, 13), Vector2(3, 12), Vector2(3, 6)
	]
	for i: int in saw.size() - 1:
		_line(img, saw[i], saw[i + 1], SOOT)
	_line(img, Vector2(3, 6), Vector2(1, 4), SOOT)
	_line(img, Vector2(28, 4), Vector2(28, 24), SOOT)
	_line(img, Vector2(24, 4), Vector2(32, 4), SOOT)
	_line(img, Vector2(24, 6), Vector2(32, 6), SOOT)
	for wx: int in [38, 45]:
		_line(img, Vector2(wx, 6), Vector2(wx, 22), SOOT)
		_line(img, Vector2(wx - 2, 4), Vector2(wx - 2, 7), SOOT)
		_line(img, Vector2(wx + 2, 4), Vector2(wx + 2, 7), SOOT)
	for y: int in range(3, 30):
		for x: int in range(54, 57):
			_mul(img, x, y, 1.22)
	for x: int in range(51, 57):
		for y: int in range(3, 6):
			_mul(img, x, y, 1.22)
	return img


func picture_frames(rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(64, 64, ROT)
	var browned: Color = _shade(STAIN, 1.3)
	for cell: int in 4:
		var o: Vector2i = Vector2i((cell % 2) * 32, (cell / 2) * 32)
		_rect(img, Rect2i(o.x + 3, o.y + 3, 26, 26), browned)
		_bevel(img, Rect2i(o.x, o.y, 32, 32), 1.4, 0.6)
		if cell < 2:
			_disc(img, Vector2(o.x + 16, o.y + 30), 9.0, _shade(STAIN, 0.6), Vector2(1.0, 0.7))
			_disc(img, Vector2(o.x + 16, o.y + 13), 5.0, _shade(BONE, 0.8), Vector2(0.8, 1.0))
		elif cell == 2:
			_rect(img, Rect2i(o.x + 9, o.y + 14, 14, 11), _shade(STAIN, 0.6))
			for i: int in 7:
				_line(
					img,
					Vector2(o.x + 8 + i, o.y + 14 - i),
					Vector2(o.x + 24 - i, o.y + 14 - i),
					_shade(ROT, 1.2)
				)
		else:
			for x: int in range(3, 29):
				var hy: int = 17 + int(3.0 * sin(x * 0.35 + rng.randf()))
				for y: int in range(hy, 29):
					_pset(img, o.x + x, o.y + y, _shade(MOULD, 1.3))
	_noise(img, rng, 0.05)
	return img


func mirror_cracked(rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(32, 32, CONCRETE)
	for y: int in 32:
		for x: int in 32:
			_pset(img, x, y, CONCRETE.lerp(NIGHT, y / 31.0))
	for i: int in 5:
		_walk(
			img,
			rng,
			Vector2(1, 1),
			rng.randi_range(14, 34),
			Color("e0ddd4"),
			rng.randf_range(0.1, 1.45)
		)
	return img


func crayon_drawing(rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(64, 48, PAPER)
	var brown: Color = Color("6a4424")
	var yellow: Color = Color("d8b23a")
	var strokes: Array[Array] = [
		[brown, Vector2(4, 34), Vector2(26, 34)],
		[brown, Vector2(4, 40), Vector2(26, 40)],
		[brown, Vector2(4, 30), Vector2(4, 45)],
		[brown, Vector2(26, 34), Vector2(26, 45)],
		[brown, Vector2(4, 31), Vector2(12, 31)],
		[INK, Vector2(36, 12), Vector2(36, 44)],
		[INK, Vector2(36, 14), Vector2(28, 30)],
		[INK, Vector2(36, 14), Vector2(44, 30)],
		[INK, Vector2(36, 44), Vector2(32, 46)],
		[INK, Vector2(36, 44), Vector2(40, 46)],
		[yellow, Vector2(50, 6), Vector2(56, 6)],
		[yellow, Vector2(50, 6), Vector2(53, 14)],
		[yellow, Vector2(56, 6), Vector2(53, 14)],
		[yellow, Vector2(52, 26), Vector2(58, 26)],
		[yellow, Vector2(52, 26), Vector2(55, 34)],
		[yellow, Vector2(58, 26), Vector2(55, 34)],
	]
	for s: Array in strokes:
		for o: Vector2 in [Vector2.ZERO, Vector2(1, 0)]:
			_line(img, s[1] + o, s[2] + o, s[0], 0.5, rng)
	_disc(img, Vector2(8, 28), 2.5, brown)
	_disc(img, Vector2(36, 7), 4.5, INK, Vector2(0.8, 1.1))
	_disc(img, Vector2(36, 7), 3.2, BONE, Vector2(0.8, 1.1))
	for lamp: Vector2 in [Vector2(53, 9), Vector2(55, 29)]:
		var p: Vector2 = lamp + Vector2(-5, -5)
		for i: int in 10:
			var q: Vector2 = lamp + Vector2(5 if i % 2 == 0 else -5, -5 + i)
			_line(img, p, q, INK, 0.4, rng)
			p = q
	return img


func paper_note(rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(32, 32, PAPER)
	_noise(img, rng, 0.03)
	for i: int in 32:
		_mul(img, 16, i, 0.85)
		_mul(img, i, 16, 0.85)
		_mul(img, 17, i, 1.05)
	for row: int in 5:
		var x: int = 4
		while x < 27:
			var dash: int = rng.randi_range(2, 6)
			_rect(img, Rect2i(x, 5 + row * 5, mini(dash, 28 - x), 1), Color("3a3028"))
			x += dash + rng.randi_range(1, 3)
	for y: int in range(24, 32):
		for x: int in range(24, 32):
			if (x - 24) + (y - 24) > 5:
				_mix(img, x, y, STAIN, 0.5)
	return img


func piggy_bank(rng: RandomNumberGenerator) -> Image:
	var pink: Color = Color("c98a8a")
	var img: Image = _img(32, 32, pink)
	_noise(img, rng, 0.04)
	for i: int in 8:
		_disc(
			img,
			Vector2(rng.randf() * 32, rng.randf() * 32),
			rng.randf_range(0.8, 1.8),
			_shade(pink, 0.8)
		)
	var blue: Color = Color("4a6a9a")
	for p: Vector2 in [Vector2(20, 18), Vector2(24, 18), Vector2(22, 16), Vector2(22, 20)]:
		_disc(img, p, 1.6, blue)
	_disc(img, Vector2(22, 18), 1.0, ACCENT_BRASS)
	_rect(img, Rect2i(7, 9, 2, 2), INK)
	_rect(img, Rect2i(13, 2, 7, 1), INK)
	return img


func furnace_grate(rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(32, 32, SOOT)
	_noise(img, rng, 0.1)
	for s: int in 5:
		var x: int = 4 + s * 6
		_rect(img, Rect2i(x, 6, 3, 20), FURNACE)
		_rect(img, Rect2i(x + 1, 8, 1, 16), Color("ffd27a"))
	return img


func light_switch(rng: RandomNumberGenerator) -> Image:
	var plate: Color = ENAMEL.lerp(Color("c9b070"), 0.35)
	var img: Image = _img(16, 16, plate)
	_noise(img, rng, 0.04)
	_bevel(img, Rect2i(0, 0, 16, 16), 1.15, 0.7)
	for y: int in [2, 13]:
		_pset(img, 7, y, _shade(GROUT, 1.2))
		_pset(img, 8, y, _shade(GROUT, 1.2))
	_rect(img, Rect2i(6, 6, 4, 4), _shade(plate, 0.75))
	_rect(img, Rect2i(7, 6, 2, 2), _shade(plate, 1.15))
	return img


func window_glass(rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(32, 32, CLEAR)
	var base: Color = Color("5a5248")
	for x: int in 32:
		var a: float = rng.randf_range(0.4, 0.7)
		for y: int in 32:
			var c: Color = _shade(base, rng.randf_range(0.85, 1.15))
			c.a = clampf(a + rng.randf_range(-0.05, 0.05), 0.4, 0.7)
			_pset(img, x, y, c)
	return img


func backdrop_yard(rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(64, 48, NIGHT)
	for y: int in 48:
		for x: int in 64:
			_pset(img, x, y, NIGHT.lerp(NIGHT_LIGHT, y / 47.0))
	for i: int in 3:
		var base: Vector2 = Vector2(rng.randf_range(4, 60), 40)
		_line(img, base, base + Vector2(rng.randf_range(-2, 2), -22), INK)
		for b: int in 4:
			_walk(
				img,
				rng,
				base + Vector2(0, -10 - b * 3),
				rng.randi_range(5, 10),
				INK,
				rng.randf_range(3.6, 5.8)
			)
	_rect(img, Rect2i(0, 35, 64, 1), INK)
	for x: int in range(0, 64, 4):
		_rect(img, Rect2i(x, 32 + rng.randi_range(0, 2), 2, 16), INK)
	return img


func backdrop_road(rng: RandomNumberGenerator) -> Image:
	var horizon: Color = Color("2a3648")
	var img: Image = _img(128, 64, NIGHT_LIGHT)
	for y: int in 64:
		for x: int in 128:
			_pset(img, x, y, NIGHT_LIGHT.lerp(horizon, clampf(y / 32.0, 0.0, 1.0)))
	for x: int in 128:
		var top: int = 24 + int(4.0 * sin(x * 0.21) + rng.randf_range(-2, 3))
		for y: int in range(top, 42):
			_pset(img, x, y, INK)
	for y: int in range(42, 64):
		for x: int in 128:
			_pset(img, x, y, _shade(CONCRETE, 0.35 * rng.randf_range(0.9, 1.1)))
	for x: int in range(10, 118):
		_pset(img, x, 52 + int((x - 64) * 0.04), Color("6f86a8"))
	_line(img, Vector2(100, 58), Vector2(103, 44), INK)
	_rect(img, Rect2i(101, 41, 7, 4), INK)
	return img


func rain_streak(rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(16, 64, CLEAR)
	var pale: Color = Color(0.78, 0.82, 0.86, 0.35)
	for i: int in 5:
		var x: int = 1 + i * 3
		var y0: int = rng.randi_range(0, 63)
		for y: int in rng.randi_range(18, 48):
			_pset(img, x, y0 + y, pale)
	return img


func decal_atlas(rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(128, 64, CLEAR)
	for cell: int in 8:
		var o: Vector2i = Vector2i((cell % 4) * 32, (cell / 4) * 32)
		var pale: bool = cell == 7
		var c: Color = (
			_shade(PLASTER, 0.95) if pale else (MOULD if cell == 2 else _shade(STAIN, 0.6))
		)
		for y: int in 32:
			for x: int in 32:
				var v: float = _decal_value(cell, Vector2(x + 0.5, y + 0.5), rng)
				if v > _bayer(x, y):
					_pset(img, o.x + x, o.y + y, _shade(c, 1.0 + rng.randf_range(-0.08, 0.08)))
	return img


## Soft shape value 0..1 of one decal cell (water ring, drips, mould, crack web, scrape, claws, seep, salt).
func _decal_value(cell: int, p: Vector2, rng: RandomNumberGenerator) -> float:
	var d: float = p.distance_to(Vector2(16, 16))
	var v: float = 0.0
	match cell:
		0:
			v = 1.0 - absf(d - 10.0) / 3.0
		1:
			v = (1.0 - absf(fmod(p.x, 7.0) - 3.5) / 1.5) * clampf(1.2 - p.y / 28.0, 0.0, 1.0)
		2:
			v = (1.0 - d / 13.0) * rng.randf_range(0.8, 1.6)
		3:
			var a: float = fposmod(atan2(p.y - 16.0, p.x - 16.0), TAU / 6.0)
			v = (1.0 - absf(a - 0.5) * d * 0.8) * clampf(1.0 - d / 15.0, 0.0, 1.0) * 1.6
		4:
			var r: float = p.distance_to(Vector2(2, 30))
			v = (1.0 - absf(r - 22.0) / 2.5) if p.y < 30.0 else 0.0
		5:
			var t: float = fposmod(p.x - p.y * 0.4 - 4.0, 7.0)
			v = (1.0 - absf(t - 3.5) / 1.2) * clampf(1.0 - absf(p.y - 16.0) / 13.0, 0.0, 1.0) * 1.5
		6:
			v = (1.0 - absf(p.x - 16.0) / 14.0) * clampf(p.y / 20.0, 0.0, 1.0) * 1.3
		_:
			v = (1.0 - d / 12.0) * rng.randf_range(0.6, 1.4)
	return clampf(v, 0.0, 1.0)


func cobweb(_rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(32, 32, CLEAR)
	var pale: Color = Color("b8b8b4")
	var spokes: Array[float] = [0.08, 0.42, 0.8, 1.15, 1.48]
	for a: float in spokes:
		_line(img, Vector2(0, 0), Vector2.from_angle(a) * 30.0, pale)
	for r: float in [7.0, 14.0, 21.0]:
		for i: int in spokes.size() - 1:
			_line(
				img,
				Vector2.from_angle(spokes[i]) * r,
				Vector2.from_angle(spokes[i + 1]) * (r + 1.5),
				pale
			)
	return img


## A debris patch: a dust bed of solid clumps inside a lobed outline (`core` = the fraction of the
## radius that is filled solid; outside it only the clumps), a ragged 2 px fringe, then the pieces.
func _debris(
	rng: RandomNumberGenerator,
	dust: Color,
	piece: Color,
	outline: Color,
	pieces: int,
	core: float = 0.6
) -> Image:
	var img: Image = _img(64, 64, CLEAR)
	var harm: Array[float] = [
		rng.randf_range(0, TAU), rng.randf_range(0, TAU), rng.randf_range(0, TAU)
	]
	var clumps: Array[Vector3] = []
	for i: int in 14:
		var at: Vector2 = Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(4.0, 22.0)
		clumps.append(Vector3(at.x, at.y, rng.randf_range(3.0, 7.0)))
	for y: int in 64:
		for x: int in 64:
			var v: Vector2 = Vector2(x - 31.5, y - 31.5)
			var a: float = v.angle()
			var edge: float = 25.0 + 3.0 * sin(3.0 * a + harm[0]) + 2.0 * sin(5.0 * a + harm[1])
			edge += 1.5 * sin(9.0 * a + harm[2])
			var d: float = v.length()
			var filled: bool = d < edge * core
			for cl: Vector3 in clumps:
				if v.distance_to(Vector2(cl.x, cl.y)) < cl.z:
					filled = true
			if d > edge - 2.0 and rng.randf() < 0.5:
				filled = false
			if filled and d < edge:
				_pset(img, x, y, _shade(dust, rng.randf_range(0.9, 1.05)))
	for i: int in pieces:
		var c: Vector2 = Vector2(rng.randf_range(12, 52), rng.randf_range(12, 52))
		var poly: PackedVector2Array = PackedVector2Array()
		for k: int in 3 + rng.randi_range(0, 1):
			poly.append(
				c + Vector2.from_angle(k * TAU / 3.5 + rng.randf()) * rng.randf_range(1.5, 4.0)
			)
		for y: int in range(int(c.y) - 5, int(c.y) + 6):
			for x: int in range(int(c.x) - 5, int(c.x) + 6):
				var p: Vector2 = Vector2(x + 0.5, y + 0.5)
				if Geometry2D.is_point_in_polygon(p, poly):
					_pset(img, x, y, piece)
				elif Geometry2D.is_point_in_polygon(p, _grow(poly, c)):
					_pset(img, x, y, outline)
	return img


func _grow(poly: PackedVector2Array, c: Vector2) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in poly:
		out.append(c + (p - c) * 1.45)
	return out


func debris_glass(rng: RandomNumberGenerator) -> Image:
	return _debris(rng, _shade(CONCRETE, 0.7), Color("c8d8e4"), SOOT, 22, 0.0)


func debris_plaster(rng: RandomNumberGenerator) -> Image:
	return _debris(rng, _shade(PLASTER, 0.75), PLASTER, _shade(PLASTER, 0.55), 26)


func debris_splinters(rng: RandomNumberGenerator) -> Image:
	var img: Image = _debris(rng, _shade(BOARD, 0.8), PALE_BOARD, ROT, 6)
	for i: int in 26:
		var a: Vector2 = Vector2(rng.randf_range(10, 54), rng.randf_range(10, 54))
		var b: Vector2 = a + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(4, 10)
		_line(img, a + Vector2(1, 1), b + Vector2(1, 1), ROT)
		_line(img, a, b, _shade(PALE_BOARD, rng.randf_range(0.95, 1.25)))
	return img


func pickup_atlas(_rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(32, 32, INK)
	var cells: Array[Color] = [Color("16171a"), ACCENT_BRASS, Color("2e3034"), Color("8a6a48")]
	for cell: int in 4:
		var o: Vector2i = Vector2i((cell % 2) * 16, (cell / 2) * 16)
		_rect(img, Rect2i(o.x, o.y, 16, 16), cells[cell])
		_rect(
			img,
			Rect2i(o.x, o.y + 2, 16, 1),
			_shade(cells[cell], 1.5) if cell != 0 else Color("4a4c50")
		)
	_rect(img, Rect2i(0, 0, 16, 4), ACCENT_ORANGE)
	_rect(img, Rect2i(0, 1, 16, 1), _shade(ACCENT_ORANGE, 1.25))
	return img


func stalker_skin(rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(32, 32, STALKER_SKIN)
	for x: int in 32:
		var wet: float = 1.25 if rng.randf() < 0.2 else 1.0
		for y: int in 32:
			_pset(img, x, y, _shade(STALKER_SKIN, wet * (1.0 + rng.randf_range(-0.06, 0.06))))
	for row: int in range(3, 32, 5):
		for x: int in 16:
			_mul(img, x, row + int(1.5 * sin(x * 0.2)), 1.5)
	return img


func stalker_face(rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(32, 32, BONE)
	for y: int in 32:
		for x: int in 32:
			var d: float = Vector2(x - 15.5, y - 15.5).length() / 22.0
			_pset(
				img,
				x,
				y,
				_shade(BONE, (1.0 - 0.25 * d * d) * (1.0 + rng.randf_range(-0.015, 0.015)))
			)
	for y: int in range(11, 32):
		_mul(img, 16, y, 0.72)
	return img


func viewmodel_atlas(rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(64, 32, INK)
	var cloth: Color = Color("2e2a24")
	var glove: Color = Color("6a6a66")
	var steel: Color = Color("1c2028")
	var torch: Color = Color("c8a030")
	for y: int in 32:
		for x: int in 16:
			_pset(img, x, y, _shade(cloth, 0.9 if (x + y) % 2 == 0 else 1.05))
			_pset(img, x + 16, y, _shade(glove, 0.85 if (x % 2 == 0) != (y % 3 == 0) else 1.0))
			var worn: bool = x == 0 or x == 15 or y == 0 or y == 31
			_pset(img, x + 32, y, _shade(steel, 1.8 if worn else 1.0))
			var band: bool = (y >= 8 and y < 11) or (y >= 21 and y < 24)
			_pset(img, x + 48, y, INK if band else torch)
	_rect(img, Rect2i(16, 0, 16, 4), Color("b89a80"))
	_noise(img, rng, 0.05)
	return img


func muzzle_flash(rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(32, 32, CLEAR)
	var tips: Array[float] = []
	for i: int in 6:
		tips.append(rng.randf_range(9.0, 15.5))
	for y: int in 32:
		for x: int in 32:
			var v: Vector2 = Vector2(x - 15.5, y - 15.5)
			var a: float = fposmod(v.angle(), TAU) / TAU * 6.0
			var k: int = int(a) % 6
			var f: float = a - floorf(a)
			var reach: float = lerpf(tips[k], tips[(k + 1) % 6], f)
			reach = lerpf(reach, 3.5, sin(f * PI))
			var t: float = v.length() / maxf(reach, 0.01)
			if t < 1.0:
				_pset(img, x, y, WHITE.lerp(FURNACE, clampf((t - 0.25) / 0.75, 0.0, 1.0)))
	return img


func flashlight_cookie(rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(64, 64, Color(0.3, 0.3, 0.3))
	for y: int in 64:
		for x: int in 64:
			var r: float = Vector2(x - 31.5, y - 31.5).length() / 32.0
			var v: float = 0.9
			if absf(r - 0.5) < 0.035:
				v = 1.0
			elif r > 0.45:
				v = lerpf(0.9, 0.3, clampf((r - 0.45) / 0.55, 0.0, 1.0))
			img.set_pixel(x, y, Color(v, v, v))
	_blotches(img, rng, 2, 0.12)
	return img
