extends "res://scripts/tools/texture_painter.gd"
## Recipes of level_art.md B6.7: icons (white on transparent, 4 px strokes) and overlays.
## One function per texture, named as the PNG; each takes the RNG seeded from that name.


func ui_icon_hand(_rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(64, 64, CLEAR)
	_stroke(img, _box(Rect2(18, 30, 26, 24)))
	for fx: float in [21.0, 28.0, 35.0, 42.0]:
		_stroke(img, PackedVector2Array([Vector2(fx, 30), Vector2(fx, 12 if fx < 40 else 18)]))
	_stroke(img, PackedVector2Array([Vector2(18, 40), Vector2(8, 30)]))
	return img


func ui_icon_door(_rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(64, 64, CLEAR)
	_stroke(img, _box(Rect2(18, 8, 28, 48)))
	_stroke(img, PackedVector2Array([Vector2(12, 56), Vector2(52, 56)]))
	_disc(img, Vector2(39, 33), 3.0, WHITE)
	return img


func ui_icon_page(_rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(64, 64, CLEAR)
	_stroke(
		img,
		PackedVector2Array(
			[
				Vector2(16, 8),
				Vector2(38, 8),
				Vector2(48, 18),
				Vector2(48, 56),
				Vector2(16, 56),
				Vector2(16, 8)
			]
		)
	)
	_stroke(img, PackedVector2Array([Vector2(38, 8), Vector2(38, 18), Vector2(48, 18)]))
	for y: float in [28.0, 37.0, 46.0]:
		_stroke(img, PackedVector2Array([Vector2(23, y), Vector2(41, y)]))
	return img


func ui_icon_hide(_rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(64, 64, CLEAR)
	_disc(img, Vector2(32, 18), 7.0, WHITE)
	_stroke(
		img,
		PackedVector2Array([Vector2(18, 56), Vector2(22, 34), Vector2(42, 34), Vector2(46, 56)])
	)
	for x: float in [12.0, 24.0, 40.0, 52.0]:
		_stroke(img, PackedVector2Array([Vector2(x, 6), Vector2(x, 58)]))
	return img


func ui_icon_fire(_rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(64, 64, CLEAR)
	var tip: PackedVector2Array = _arc(Vector2(32, 22), Vector2(10, 14), 180.0, 360.0, 12)
	tip.append(Vector2(42, 46))
	tip.append(Vector2(22, 46))
	_fill_poly(img, tip)
	_fill_poly(img, _box(Rect2(20, 49, 24, 7)))
	return img


func ui_icon_reload(_rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(64, 64, CLEAR)
	_stroke(img, _arc(Vector2(32, 32), Vector2(19, 19), -60.0, 230.0, 32))
	var end: Vector2 = Vector2(32, 32) + Vector2.from_angle(deg_to_rad(-60.0)) * 19.0
	_fill_poly(
		img,
		PackedVector2Array([end + Vector2(-9, -6), end + Vector2(9, -2), end + Vector2(-1, 10)])
	)
	return img


func ui_icon_crouch(_rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(64, 64, CLEAR)
	_disc(img, Vector2(36, 16), 6.0, WHITE)
	_stroke(
		img,
		PackedVector2Array([Vector2(33, 24), Vector2(22, 38), Vector2(36, 44), Vector2(34, 56)])
	)
	_stroke(img, PackedVector2Array([Vector2(22, 38), Vector2(18, 56)]))
	_stroke(img, PackedVector2Array([Vector2(30, 28), Vector2(44, 36)]))
	return img


func ui_icon_sprint(_rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(64, 64, CLEAR)
	for x: float in [14.0, 32.0]:
		_stroke(img, PackedVector2Array([Vector2(x, 14), Vector2(x + 16, 32), Vector2(x, 50)]), 5.0)
	return img


func ui_icon_flashlight(_rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(64, 64, CLEAR)
	_stroke(img, _box(Rect2(6, 28, 24, 12)))
	_stroke(
		img,
		PackedVector2Array([Vector2(30, 26), Vector2(38, 22), Vector2(38, 46), Vector2(30, 42)])
	)
	for r: PackedVector2Array in [
		[Vector2(44, 34), Vector2(58, 34)],
		[Vector2(43, 24), Vector2(55, 14)],
		[Vector2(43, 44), Vector2(55, 54)]
	]:
		_stroke(img, r)
	return img


func ui_icon_pistol(_rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(64, 64, CLEAR)
	_stroke(
		img,
		PackedVector2Array(
			[
				Vector2(8, 20),
				Vector2(56, 20),
				Vector2(56, 30),
				Vector2(30, 30),
				Vector2(26, 52),
				Vector2(14, 52),
				Vector2(18, 30),
				Vector2(8, 30),
				Vector2(8, 20)
			]
		)
	)
	_stroke(
		img,
		PackedVector2Array([Vector2(30, 30), Vector2(32, 38), Vector2(38, 38), Vector2(38, 30)]),
		3.0
	)
	return img


func ui_icon_pause(_rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(64, 64, CLEAR)
	_fill_poly(img, _box(Rect2(18, 14, 10, 36)))
	_fill_poly(img, _box(Rect2(36, 14, 10, 36)))
	return img


func ui_icon_peek(_rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(64, 64, CLEAR)
	_stroke(img, _arc(Vector2(32, 44), Vector2(26, 22), 200.0, 340.0, 20))
	_stroke(img, _arc(Vector2(32, 20), Vector2(26, 22), 20.0, 160.0, 20))
	_disc(img, Vector2(32, 32), 7.0, WHITE)
	return img


func ui_icon_breath(_rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(64, 64, CLEAR)
	_stroke(img, PackedVector2Array([Vector2(32, 8), Vector2(32, 26), Vector2(26, 30)]))
	_stroke(img, PackedVector2Array([Vector2(32, 26), Vector2(38, 30)]))
	_stroke(
		img,
		PackedVector2Array(
			[
				Vector2(26, 22),
				Vector2(14, 30),
				Vector2(10, 50),
				Vector2(16, 56),
				Vector2(27, 52),
				Vector2(27, 26)
			]
		)
	)
	_stroke(
		img,
		PackedVector2Array(
			[
				Vector2(38, 22),
				Vector2(50, 30),
				Vector2(54, 50),
				Vector2(48, 56),
				Vector2(37, 52),
				Vector2(37, 26)
			]
		)
	)
	return img


func ui_icon_exit(_rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(64, 64, CLEAR)
	_stroke(
		img,
		PackedVector2Array([Vector2(30, 10), Vector2(12, 10), Vector2(12, 54), Vector2(30, 54)])
	)
	_stroke(img, PackedVector2Array([Vector2(22, 32), Vector2(54, 32)]))
	_stroke(img, PackedVector2Array([Vector2(43, 21), Vector2(54, 32), Vector2(43, 43)]))
	return img


func ui_icon_headphones(_rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(64, 64, CLEAR)
	_stroke(img, _arc(Vector2(32, 36), Vector2(21, 24), 180.0, 360.0, 24))
	_fill_poly(img, _box(Rect2(8, 36, 10, 18)))
	_fill_poly(img, _box(Rect2(46, 36, 10, 18)))
	return img


func _key(img: Image) -> void:
	_stroke(img, _arc(Vector2(18, 22), Vector2(8, 8), 0.0, 360.0, 20))
	_stroke(img, PackedVector2Array([Vector2(24, 28), Vector2(52, 56)]))
	_stroke(img, PackedVector2Array([Vector2(44, 48), Vector2(38, 54)]))
	_stroke(img, PackedVector2Array([Vector2(50, 54), Vector2(45, 59)]))


func ui_icon_key_study(_rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(64, 64, CLEAR)
	_key(img)
	_stroke(
		img, PackedVector2Array([Vector2(12, 15), Vector2(8, 5), Vector2(20, 6), Vector2(15, 15)])
	)
	return img


func ui_icon_key_front_door(_rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(64, 64, CLEAR)
	_key(img)
	_stroke(img, PackedVector2Array([Vector2(13, 15), Vector2(11, 13)]))
	_stroke(img, _box(Rect2(5, 4, 11, 9)), 3.0)
	return img


func ui_icon_crowbar(_rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(64, 64, CLEAR)
	_stroke(img, PackedVector2Array([Vector2(18, 54), Vector2(46, 16)]), 5.0)
	_stroke(img, _arc(Vector2(40, 14), Vector2(7, 7), 0.0, -200.0, 12), 5.0)
	_stroke(img, PackedVector2Array([Vector2(18, 54), Vector2(10, 56)]), 5.0)
	return img


func ui_vignette(_rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(320, 180, CLEAR)
	for y: int in 180:
		for x: int in 320:
			var d: float = (
				Vector2((x + 0.5) / 160.0 - 1.0, (y + 0.5) / 90.0 - 1.0).length() / sqrt(2.0)
			)
			var a: float = clampf((d - 0.35) / 0.65, 0.0, 1.0)
			if a * a * (3.0 - 2.0 * a) > _bayer(x, y) or d >= 0.99:
				img.set_pixel(x, y, Color(0, 0, 0, 1))
	return img


func ui_paper(rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(96, 96, PAPER)
	_noise(img, rng, 0.03)
	for i: int in 96:
		_mul(img, 48, i, 0.88)
		_mul(img, i, 48, 0.88)
	for y: int in range(70, 92):
		for x: int in range(70, 92):
			var d: float = Vector2(x - 80, y - 80).length()
			if d < 10.0:
				_mix(img, x, y, STAIN, 0.4 * (1.0 - d / 10.0) + 0.1)
	for y: int in 96:
		for x: int in 96:
			var edge: int = mini(mini(x, 95 - x), mini(y, 95 - y))
			if edge < 4:
				_mix(img, x, y, STAIN, 0.45 - edge * 0.1)
			if edge < 2 and rng.randf() < 0.35 * (2 - edge):
				_pset(img, x, y, CLEAR)
	return img


func ui_slats_closet(_rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(320, 180, CLEAR)
	for y: int in 180:
		var k: int = posmod(y - 7, 20)
		var bar: bool = y < 7 or k >= 6
		for x: int in 320:
			if bar or x < 24 or x >= 296:
				img.set_pixel(x, y, INK)
	return img


func ui_slats_locker(_rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(320, 180, INK)
	for row: int in [60, 80, 100]:
		_rect(img, Rect2i(60, row - 4, 200, 8), CLEAR)
	return img


func ui_underbed(rng: RandomNumberGenerator) -> Image:
	var img: Image = _img(320, 180, CLEAR)
	_rect(img, Rect2i(0, 0, 320, 99), INK)
	_rect(img, Rect2i(0, 30, 320, 1), NIGHT)
	_rect(img, Rect2i(0, 66, 320, 1), NIGHT)
	var hang: int = 0
	for x: int in 320:
		if x % 3 == 0:
			hang = rng.randi_range(0, 9)
		_rect(img, Rect2i(x, 99, 1, hang), INK)
	return img
