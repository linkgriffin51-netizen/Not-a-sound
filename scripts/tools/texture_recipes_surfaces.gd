extends "res://scripts/tools/texture_painter.gd"
## Recipes of level_art.md B1.2, first half: floors, walls, ceilings, doors, metal, fabric.
## One function per texture, named as the PNG; each takes the RNG seeded from that name.


func floor_wood(rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(64, 64, BOARD)
	for b: int in 4:
		var base: Color = _shade(BOARD, 1.0 + rng.randf_range(-0.1, 0.1))
		var joint: int = (b * 23 + rng.randi_range(0, 12)) % 64
		for x: int in range(b * 16, b * 16 + 16):
			var streak: float = 1.0 + rng.randf_range(-0.06, 0.06)
			for y: int in 64:
				_pset(img, x, y, _shade(base, streak * (1.0 + rng.randf_range(-0.03, 0.03))))
			_pset(img, x, joint, SOOT)
		for y: int in 64:
			_pset(img, b * 16, y, SOOT)
		for nx: int in [b * 16 + 4, b * 16 + 12]:
			_pset(img, nx, joint - 2, SOOT)
			_pset(img, nx, joint + 2, SOOT)
	_blotches(img, rng, 4, 0.2)
	_quantize(img, [BOARD, SOOT, ROT, PALE_BOARD])
	return img


func floor_wood_creaky(rng: RandomNumberGenerator) -> Image:
	var base: Color = _grey(PALE_BOARD, 0.2)
	var img: Image = _img(64, 64, base)
	var edges: Array[int] = [0, 21, 42, 64]
	for b: int in 3:
		var tone: float = 1.0 + rng.randf_range(-0.08, 0.08)
		for x: int in range(edges[b], edges[b + 1]):
			var t: float = absf(float(x - edges[b]) / (edges[b + 1] - edges[b]) * 2.0 - 1.0)
			var cup: float = lerpf(0.82, 1.12, t * t) * tone * (1.0 + rng.randf_range(-0.05, 0.05))
			for y: int in 64:
				_pset(img, x, y, _shade(base, cup * (1.0 + rng.randf_range(-0.03, 0.03))))
		for y: int in 64:
			_pset(img, edges[b], y, INK)
			_pset(img, edges[b] + 1, y, INK)
	_line(img, Vector2(26, 4), Vector2(38, 60), SOOT, 0.6, rng)
	_line(img, Vector2(27, 4), Vector2(39, 60), _shade(base, 1.2))
	_blotches(img, rng, 3, 0.2)
	_quantize(img, [base, INK, SOOT, PALE_BOARD])
	return img


func floor_tile(rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(64, 64, TILE_CREAM)
	var missing: Vector2i = Vector2i(rng.randi_range(0, 3), rng.randi_range(0, 3))
	for ty: int in 4:
		for tx: int in 4:
			var c: Color = TILE_CREAM if (tx + ty) % 2 == 0 else TILE_GREEN
			if Vector2i(tx, ty) == missing:
				c = CONCRETE
			_rect(img, Rect2i(tx * 16, ty * 16, 16, 16), c)
	for i: int in 3:
		var t: Vector2i = Vector2i(rng.randi_range(0, 3), rng.randi_range(0, 3))
		_walk(img, rng, Vector2(t.x * 16 + 8, t.y * 16 + 8), 9, SOOT)
	for y: int in 64:
		for x: int in 64:
			var gx: int = x % 16
			var gy: int = y % 16
			if gx == 0 or gy == 0:
				_pset(img, x, y, GROUT)
			elif gx == 1 or gy == 1 or gx == 15 or gy == 15:
				_mul(img, x, y, 0.85)
	_noise(img, rng, 0.08)
	_quantize(img, [TILE_CREAM, TILE_GREEN, GROUT, CONCRETE, SOOT])
	return img


func floor_carpet(rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(64, 64, Color("b4b4b4"))
	_noise(img, rng, 0.18)
	_blotches(img, rng, 4, 0.35)
	var c: Vector2 = Vector2(rng.randf_range(16, 48), rng.randf_range(16, 48))
	for y: int in 64:
		for x: int in 64:
			if ((Vector2(x, y) - c) / Vector2(12, 7)).length() < 1.0:
				_mul(img, x, y, 1.18)
	return img


func rug_pattern(rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(64, 64, CARPET_RED)
	for y: int in 64:
		for x: int in 64:
			var d: float = absf((x % 16) - 7.5) + absf((y % 16) - 7.5)
			if d >= 6.5 or d < 1.5:
				_pset(img, x, y, RUG_OCHRE)
	_noise(img, rng, 0.1)
	var c: Vector2 = Vector2(rng.randf_range(10, 54), rng.randf_range(10, 54))
	for y: int in 64:
		for x: int in 64:
			if ((Vector2(x, y) - c) / Vector2(10, 6)).length() < 1.0 + rng.randf_range(-0.15, 0.15):
				_pset(img, x, y, _grey(_shade(_pget(img, x, y), 1.15), 0.5))
	return img


func floor_concrete(rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(64, 64, CONCRETE)
	_noise(img, rng, 0.08)
	_blotches(img, rng, 5, 0.3)
	_cracks(img, rng, 2, SOOT, 30)
	for i: int in 24:
		_pset(img, rng.randi_range(0, 63), rng.randi_range(0, 63), _shade(ENAMEL, 0.9))
	return img


func stairs_wood(rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(64, 32, BOARD)
	for y: int in 32:
		var streak: float = 1.0 + rng.randf_range(-0.07, 0.07)
		for x: int in 64:
			var worn: float = ((Vector2(x, y) - Vector2(32, 17)) / Vector2(18, 8)).length()
			var f: float = (
				streak * (1.0 + rng.randf_range(-0.03, 0.03)) * (1.25 if worn < 1.0 else 1.0)
			)
			_pset(img, x, y, _shade(BOARD, f))
	for x: int in 64:
		_pset(img, x, 0, SOOT)
		_pset(img, x, 1, ROT)
	return img


func wall_plaster(rng: RandomNumberGenerator) -> Image:
	var base: Color = _shade(PLASTER, 0.88)
	var img: Image = _img(64, 64, base)
	_cracks(img, rng, 3, SOOT, 26)
	for i: int in 6:
		var x: int = rng.randi_range(0, 63)
		var length: int = rng.randi_range(8, 30)
		for y: int in length:
			_mix(img, x, y, STAIN, 0.6 * (1.0 - float(y) / length))
			if i % 2 == 0:
				_mix(img, x + 1, y, STAIN, 0.4 * (1.0 - float(y) / length))
	_noise(img, rng, 0.07)
	_quantize(img, [base, STAIN, SOOT, PLASTER])
	return img


func wall_wallpaper_a(rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(64, 64, WP_FADED)
	for y: int in 64:
		for x: int in 64:
			if (x / 8) % 2 == 0:
				_pset(img, x, y, WP_GREEN)
			elif x % 16 in [11, 12] and y % 16 in [7, 8]:
				_pset(img, x, y, WP_GREEN)
	for i: int in 5:
		var x: int = rng.randi_range(0, 63)
		var y0: int = rng.randi_range(0, 63)
		for y: int in rng.randi_range(10, 40):
			_mix(img, x, y0 + y, STAIN, 0.45)
	for y: int in 64:
		_pset(img, 40, y, _shade(_pget(img, 40, y), 1.1))
		_mul(img, 41, y, 0.6)
	_noise(img, rng, 0.06)
	return img


func wall_wallpaper_b(rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(64, 64, PLASTER)
	var leaf: Color = _shade(WP_GREEN, 0.9)
	for gy: int in 4:
		for gx: int in 4:
			var o: Vector2i = Vector2i(gx * 16 + (8 if gy % 2 == 1 else 0) + 5, gy * 16 + 5)
			for p: Vector2i in [
				Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2)
			]:
				_pset(img, o.x + p.x, o.y + p.y, ROSE)
			for p: Vector2i in [
				Vector2i(1, 3), Vector2i(1, 4), Vector2i(1, 5), Vector2i(0, 4), Vector2i(2, 3)
			]:
				_pset(img, o.x + p.x, o.y + p.y, leaf)
	for i: int in 4:
		var c: Vector2 = Vector2(rng.randf() * 64, rng.randf() * 64)
		var r: float = rng.randf_range(5, 11)
		for y: int in range(int(c.y - r), int(c.y + r)):
			for x: int in range(int(c.x - r), int(c.x + r)):
				var d: float = Vector2(x, y).distance_to(c) / r
				if d < 1.0:
					_mix(img, x, y, STAIN, 0.4 * (1.0 - d))
	_noise(img, rng, 0.06)
	return img


func wall_tile(rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(64, 64, ENAMEL)
	var grout: Color = Color("7a7870")
	for i: int in 4:
		_rect(
			img,
			Rect2i(rng.randi_range(0, 7) * 8, rng.randi_range(0, 7) * 8, 8, 8),
			_shade(CONCRETE, 0.8)
		)
	for y: int in 64:
		for x: int in 64:
			if x % 8 == 0 or y % 8 == 0:
				_pset(img, x, y, grout)
			var chance: float = clampf((y - 40.0) / 24.0, 0.0, 1.0) * 0.55 + 0.02
			if rng.randf() < chance:
				_mix(img, x, y, MOULD, rng.randf_range(0.5, 0.9))
	_noise(img, rng, 0.05)
	return img


func wall_brick(rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(64, 64, GROUT)
	for row: int in 8:
		var offset: int = 8 if row % 2 == 1 else 0
		for col: int in 4:
			var c: Color = _shade(BRICK, 1.0 + rng.randf_range(-0.15, 0.15))
			for y: int in range(row * 8 + 1, row * 8 + 8):
				for x: int in range(col * 16 + offset + 1, col * 16 + offset + 16):
					_pset(img, x, y, _shade(c, 1.0 + rng.randf_range(-0.06, 0.06)))
	for y: int in range(43, 64):
		for x: int in 64:
			_mul(img, x, y, lerpf(1.0, 0.7, (y - 43) / 21.0))
	for i: int in 30:
		_pset(img, rng.randi_range(0, 63), rng.randi_range(36, 63), _shade(ENAMEL, 1.05))
	return img


func wall_wood_panel(rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(64, 64, ROT)
	for x: int in 64:
		var grain: float = 1.0 + rng.randf_range(-0.08, 0.08)
		for y: int in 64:
			_pset(img, x, y, _shade(ROT, grain * (1.0 + rng.randf_range(-0.04, 0.04))))
	for x: int in 64:
		for y: int in 6:
			_pset(img, x, y, _shade(ROT, 1.12))
		_pset(img, x, 5, _shade(ROT, 0.6))
		_pset(img, x, 6, _shade(ROT, 1.5))
	for y: int in range(7, 64):
		for p: int in 4:
			_pset(img, p * 16, y, _shade(ROT, 1.6))
			_pset(img, p * 16 + 15, y, _shade(ROT, 0.55))
	return img


func ceiling_plaster(rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(64, 64, _shade(PLASTER, 0.75))
	_noise(img, rng, 0.06)
	for i: int in 2:
		var c: Vector2 = Vector2(rng.randf() * 64, rng.randf() * 64)
		var r: float = rng.randf_range(7, 13)
		for y: int in range(int(c.y - r - 2), int(c.y + r + 2)):
			for x: int in range(int(c.x - r - 2), int(c.x + r + 2)):
				var d: float = Vector2(x, y).distance_to(c)
				if absf(d - r) < 1.0:
					_mix(img, x, y, STAIN, 0.8)
				elif d < r:
					_mix(img, x, y, STAIN, 0.25)
	_cracks(img, rng, 2, SOOT, 22)
	return img


func ceiling_lath(rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(32, 32, SOOT)
	for strip: int in 4:
		var c: Color = _shade(ROT, 1.0 + rng.randf_range(-0.12, 0.12))
		_rect(img, Rect2i(0, strip * 8 + 2, 32, 4), c)
	_noise(img, rng, 0.1)
	return img


func ceiling_joists(rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(64, 64, ROT)
	for x: int in 64:
		for y: int in 64:
			var f: float = 1.0 + rng.randf_range(-0.05, 0.05)
			if x % 8 == 0:
				f = 0.6
			if y % 32 < 12:
				f *= 0.6
			_pset(img, x, y, _shade(ROT, f))
	for i: int in 18:
		_pset(
			img,
			rng.randi_range(0, 63),
			11 + 32 * rng.randi_range(0, 1) + rng.randi_range(0, 3),
			Color("8a8a84")
		)
	return img


func trim_wood(rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(32, 32, ROT)
	for y: int in 32:
		var grain: float = 1.0 + rng.randf_range(-0.1, 0.1)
		for x: int in 32:
			_pset(img, x, y, _shade(ROT, grain * (1.0 + rng.randf_range(-0.04, 0.04))))
	for i: int in 5:
		_pset(img, rng.randi_range(0, 31), rng.randi_range(0, 31), PALE_BOARD)
	return img


func door_panel(rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(32, 64, WP_FADED)
	_noise(img, rng, 0.05)
	for r: Rect2i in [
		Rect2i(4, 5, 10, 24), Rect2i(18, 5, 10, 24), Rect2i(4, 34, 10, 25), Rect2i(18, 34, 10, 25)
	]:
		_bevel(img, r, 0.6, 1.25)
	for y: int in 64:
		for x: int in 32:
			var edge: int = mini(mini(x, 31 - x), mini(y, 63 - y))
			if edge < 2 and rng.randf() < 0.45:
				_pset(img, x, y, BOARD)
			var grime: float = Vector2(x - 26, (y - 32) * 0.6).length()
			if grime < 6.0:
				_mul(img, x, y, lerpf(0.72, 1.0, grime / 6.0))
	return img


func door_cellar(rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(64, 64, BOARD)
	var frame: Image = _img(32, 64, BOARD)
	var edges: Array[int] = [0, 6, 13, 19, 26, 32]
	for p: int in 5:
		var tone: float = 1.0 + rng.randf_range(-0.1, 0.1)
		for x: int in range(edges[p], edges[p + 1]):
			for y: int in 64:
				_pset(frame, x, y, _shade(BOARD, tone * (1.0 + rng.randf_range(-0.05, 0.05))))
		for y: int in 64:
			_pset(frame, edges[p], y, SOOT)
	var brace: Color = _shade(BOARD, 1.15)
	_rect(frame, Rect2i(1, 8, 30, 4), brace)
	_rect(frame, Rect2i(1, 52, 30, 4), brace)
	for i: int in 4:
		_line(frame, Vector2(2, 50 - i), Vector2(29, 13 - i), brace)
	for y: int in [9, 53]:
		_rect(frame, Rect2i(0, y, 18, 2), GROUT)
		for x: int in [3, 9, 15]:
			_pset(frame, x, y, _shade(RUST, 1.2))
	img.blit_rect(frame, Rect2i(0, 0, 32, 64), Vector2i(0, 0))
	var p: Vector2 = Vector2(16, 0)
	for y: int in 64:
		p.x = clampf(p.x + rng.randf_range(-1.5, 1.5), 12, 20)
		_pset(frame, int(p.x) - 1, y, SOOT)
		_pset(frame, int(p.x), y, PALE_BOARD)
		_pset(frame, int(p.x) + 1, y, _shade(PALE_BOARD, 1.2))
		_pset(frame, int(p.x) + 2, y, SOOT)
	img.blit_rect(frame, Rect2i(0, 0, 32, 64), Vector2i(32, 0))
	return img


func door_front(rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(32, 64, DOOR_GREEN)
	_noise(img, rng, 0.06)
	for row: int in 3:
		for col: int in 2:
			_bevel(img, Rect2i(4 + col * 14, 4 + row * 20, 10, 16), 0.6, 1.3)
	for i: int in 7:
		var c: Vector2 = Vector2(rng.randf() * 32, rng.randf() * 64)
		_disc(
			img,
			c,
			rng.randf_range(1.0, 3.0),
			_shade(BOARD, rng.randf_range(0.9, 1.1)),
			Vector2(1.0, 1.6)
		)
	_rect(img, Rect2i(11, 30, 10, 3), ACCENT_BRASS)
	_rect(img, Rect2i(12, 31, 8, 1), INK)
	return img


func wood_board(rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(64, 16, PALE_BOARD)
	for y: int in 16:
		var streak: float = 1.0 + rng.randf_range(-0.08, 0.08)
		for x: int in 64:
			_pset(img, x, y, _shade(PALE_BOARD, streak * (1.0 + rng.randf_range(-0.04, 0.04))))
	for i: int in 6:
		var x0: int = rng.randi_range(6, 56)
		_line(img, Vector2(x0, 0), Vector2(x0 + 3, 15), _shade(PALE_BOARD, 0.85))
	for x: int in [2, 61]:
		for y: int in [4, 11]:
			_rect(img, Rect2i(x, y, 2, 2), SOOT)
	_line(img, Vector2(63, 8), Vector2(52, 7), SOOT)
	return img


func closet_slats(rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(32, 64, ROT)
	for y: int in range(3, 61):
		for x: int in range(3, 29):
			var k: int = (y - 3) % 4
			var f: float = [1.35, 1.15, 0.95, 0.0][k]
			_pset(img, x, y, SOOT if k == 3 else _shade(ROT, f))
	_noise(img, rng, 0.06)
	return img


func metal_locker(rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(32, 64, TILE_GREEN)
	_noise(img, rng, 0.05)
	for sy: int in [6, 9, 12]:
		_rect(img, Rect2i(8, sy, 16, 1), INK)
	for y: int in 64:
		for x: int in 32:
			var chance: float = clampf((y - 34.0) / 30.0, 0.0, 1.0) * 0.8
			if y >= 4 and y <= 14 and x >= 6 and x <= 25:
				chance = maxf(chance, 0.18)
			if _pget(img, x, y) != INK and rng.randf() < chance:
				_pset(img, x, y, _shade(RUST, rng.randf_range(0.8, 1.15)))
	return img


func metal_rust(rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(32, 32, RUST)
	for y: int in 32:
		for x: int in 32:
			var v: float = (
				sin(x * 0.45 + rng.randf() * 0.8) * cos(y * 0.39) + rng.randf_range(-0.5, 0.5)
			)
			if v > 0.35:
				_pset(img, x, y, GROUT)
	_noise(img, rng, 0.08)
	for y: int in [8, 24]:
		for x: int in [8, 24]:
			_pset(img, x, y, _shade(RUST, 0.5))
			_pset(img, x - 1, y - 1, _shade(RUST, 1.4))
	return img


func appliance_white(rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(32, 32, ENAMEL)
	_noise(img, rng, 0.04)
	for i: int in 4:
		var x: int = rng.randi_range(0, 31)
		var y0: int = rng.randi_range(0, 20)
		for y: int in rng.randi_range(6, 16):
			_mix(img, x, y0 + y, RUST, 0.6 * (1.0 - y / 16.0))
	for i: int in 5:
		_rect(
			img,
			Rect2i(rng.randi_range(0, 30), rng.randi_range(0, 30), rng.randi_range(1, 2), 1),
			SOOT
		)
	return img


func kitchen_cabinet(rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(32, 32, WP_FADED)
	_noise(img, rng, 0.05)
	_rect(img, Rect2i(0, 8, 32, 1), SOOT)
	_bevel(img, Rect2i(1, 1, 30, 7), 1.25, 0.65)
	_rect(img, Rect2i(12, 3, 8, 2), ACCENT_BRASS)
	_bevel(img, Rect2i(5, 12, 22, 17), 0.6, 1.25)
	return img


func fabric_bed(rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(32, 32, PLASTER)
	for y: int in 32:
		for x: int in 32:
			if x % 4 == 1:
				_pset(img, x, y, Color("6e7a86"))
	_noise(img, rng, 0.05)
	for i: int in 3:
		var c: Vector2 = Vector2(rng.randf() * 32, rng.randf() * 32)
		var r: float = rng.randf_range(3, 7)
		for y: int in range(int(c.y - r), int(c.y + r)):
			for x: int in range(int(c.x - r), int(c.x + r)):
				if Vector2(x, y).distance_to(c) < r:
					_mix(img, x, y, STAIN, 0.45)
	return img


func fabric_blanket(rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(32, 32, Color(0.75, 0.75, 0.75))
	for y: int in 32:
		for x: int in 32:
			var dark: bool = (x / 8 + y / 8) % 2 == 1
			var f: float = (0.62 if dark else 1.0) * (0.92 if (x + y) % 2 == 0 else 1.0)
			_pset(img, x, y, Color(0.75 * f, 0.75 * f, 0.75 * f))
	_noise(img, rng, 0.08)
	return img


func fabric_sofa(rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(32, 32, MOULD)
	_noise(img, rng, 0.12)
	for y: int in [8, 24]:
		for x: int in [8, 24]:
			_pset(img, x, y, _shade(MOULD, 0.45))
			_pset(img, x - 1, y - 1, _shade(MOULD, 1.4))
	var p: Vector2 = Vector2(rng.randf_range(10, 22), rng.randf_range(10, 22))
	for i: int in 7:
		_pset(img, int(p.x), int(p.y), SOOT)
		_pset(img, int(p.x) + 1, int(p.y), _shade(PLASTER, 0.8))
		p += Vector2(rng.randf_range(0.2, 1.0), rng.randf_range(0.5, 1.0))
	return img


func fabric_curtain(rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(32, 32, STAIN)
	for x: int in 32:
		var fold: float = 0.8 + 0.25 * sin(x * 0.9)
		var bottom: int = rng.randi_range(22, 31)
		for y: int in 32:
			var c: Color = _shade(STAIN, fold * (1.0 + rng.randf_range(-0.05, 0.05)))
			_pset(img, x, y, c if y <= bottom else CLEAR)
	for i: int in 3:
		_disc(
			img,
			Vector2(rng.randf_range(4, 28), rng.randf_range(4, 20)),
			rng.randf_range(1.0, 2.2),
			CLEAR
		)
	return img
