extends Node2D
# Slice 3.59d: the look-out from the pass in the forest. A still 480x270 picture painted in code: evening sky, far
# mountains, the forest below and the academy small in the distance. It goes when the map is rebuilt.
# Opus graphics pass: repainted SFC-style - banded and dithered sky, lit cloud streaks, two mountain ranges with
# lit and shaded slopes, layered forest crowns with mist between the rows, the academy on its rise (coursed stone,
# round towers, blue slate roofs, lit windows) and a shaded rock ledge in front. The sun sets on the left, so faces
# turned left catch warm light and faces turned right fall into shadow.

const VIEW := Vector2i(480, 270)
const SUN := Vector2(146, 128)
const SKY := ["2a3068", "34407e", "435294", "5866a8", "7076b6", "8c80ba", "a888b4", "c490a8", "dc9c98", "eeac86",
		"f6c07c", "f9d290"]
const SKY_BAND := 13
# academy stone (evening-warm): lit, light, base, dark, deep
const ST := ["dcc4a0", "c0ac8c", "a39076", "7c6c5c", "54483e"]
# slate roof: hi, lit, base, dark, deep
const RF := ["8eaee0", "6488c8", "45649e", "2e4678", "1c2a50"]
const LAMP := ["fff2b0", "ffd468", "d88c30"]

func _init() -> void:
	name = "PassView"
	z_index = 300 # over the field; the dialogue and the curtain are on a CanvasLayer above

func _draw() -> void:
	_sky()
	_sun()
	_clouds()
	_far_range()
	_near_range()
	var rng := RandomNumberGenerator.new(); rng.seed = 359
	draw_rect(Rect2(0, 150, VIEW.x, VIEW.y - 150), Color("23402e"))
	_forest(rng, 0, 4)
	_hill(rng)
	_academy()
	_forest(rng, 4, 12)
	_rocks(rng)
	_birds()

# ------------------------------------------------------------------ helpers
func _px(x: float, y: float, c: Color) -> void:
	draw_rect(Rect2(floorf(x), floorf(y), 1, 1), c)

func _span(x0: float, x1: float, y: float, c: Color) -> void:
	var a := floorf(x0)
	var b := floorf(x1)
	if b > a:
		draw_rect(Rect2(a, floorf(y), b - a, 1), c)

func _col(x: float, y0: float, y1: float, c: Color) -> void:
	var a := floorf(y0)
	var b := floorf(y1)
	if b > a:
		draw_rect(Rect2(floorf(x), a, 1, b - a), c)

# ------------------------------------------------------------------ sky
func _sky() -> void:
	for i in SKY.size():
		draw_rect(Rect2(0, i * SKY_BAND, VIEW.x, SKY_BAND + 1), Color(SKY[i]))
	# ordered dither across each band edge: 25% / 50% / 75% of the next colour
	for i in range(SKY.size() - 1):
		var nxt := Color(SKY[i + 1])
		var b := (i + 1) * SKY_BAND
		for x in range(0, VIEW.x, 4):
			_px(x, b - 3, nxt)
		for x in range(b % 2, VIEW.x, 2):
			_px(x, b - 2, nxt)
		var cur := Color(SKY[i])
		for x in range(2, VIEW.x, 4):
			_px(x, b, cur)

func _ellipse(c: Vector2, rx: float, ry: float, col: Color) -> void:
	for dy in range(-int(ry), int(ry) + 1):
		var w := rx * sqrt(maxf(0.0, 1.0 - float(dy * dy) / (ry * ry)))
		_span(c.x - w, c.x + w + 1, c.y + dy, col)

func _sun() -> void:
	# stepped glow rings (SFC style: flat steps, no blur), the disc half sunk behind the ridges
	_ellipse(SUN, 92, 30, Color("f9d496"))
	_ellipse(SUN, 64, 21, Color("fbdca4"))
	_ellipse(SUN, 40, 13, Color("fde6b6"))
	_ellipse(SUN, 22, 8, Color("fef0cc"))
	_ellipse(SUN, 10, 10, Color("fff8e4"))

func _cloud(x: float, y: float, w: float, top: Color, body: Color, lit: Color, rim: Color) -> void:
	# a long evening streak, two pixels per step: dark top, body, sunlit underside, bright rim
	var rows := [[0.32, 0.52, top], [0.16, 0.84, top], [0.06, 0.95, body], [0.0, 1.0, body], [0.04, 0.97, lit],
			[0.18, 0.82, rim], [0.36, 0.60, rim]]
	for i in rows.size():
		var rw: Array = rows[i]
		var yy := y - 4 + i * 2
		_span(x + w * rw[0], x + w * rw[1], yy, rw[2])
		_span(x + w * rw[0] + 2, x + w * rw[1] - 1, yy + 1, rw[2])

func _clouds() -> void:
	# high clouds stay violet, low ones catch the sun underneath
	_cloud(30, 22, 120, Color("3c4688"), Color("56589a"), Color("8a74a8"), Color("b888a8"))
	_cloud(300, 30, 150, Color("424c8e"), Color("5e5ea0"), Color("9078ac"), Color("c08ca8"))
	_cloud(190, 52, 90, Color("6a6aa8"), Color("8a78b0"), Color("c490a8"), Color("e8a898"))
	_cloud(-20, 70, 110, Color("8070b0"), Color("a080b0"), Color("dc9c9c"), Color("f6bc8c"))
	_cloud(340, 78, 130, Color("8a76b0"), Color("a684b0"), Color("e2a296"), Color("f8c488"))
	_cloud(110, 94, 70, Color("b088ac"), Color("c8909c"), Color("f2b488"), Color("fcd498"))
	_cloud(250, 104, 96, Color("c090a4"), Color("d89c96"), Color("f6c084"), Color("fde0a8"))

# ------------------------------------------------------------------ mountains
func _far_h(x: float) -> float:
	return 104.0 + sin(x * 0.021) * 18.0 + sin(x * 0.057) * 7.0 + sin(x * 0.17) * 1.6

func _near_h(x: float) -> float:
	return 128.0 + sin(x * 0.031 + 1.7) * 11.0 + sin(x * 0.083 + 0.4) * 5.0 + sin(x * 0.29) * 0.8

func _far_range() -> void:
	var haze := Color("9a92c0")
	for x in VIEW.x:
		var top := _far_h(x)
		var lit := _far_h(x + 3) < _far_h(x - 3) # rising to the right means the face turns to the sun
		var near_sun := absf(x - SUN.x) < 70
		_col(x, top, 160, haze)
		if lit:
			_col(x, top, top + 1, Color("f0c0b0") if near_sun else Color("dcaab4"))
			_col(x, top + 1, top + 7, Color("b4a0c4"))
			for y in range(int(top) + 7, int(top) + 11):
				if (x + y) % 2 == 0: _px(x, y, Color("b4a0c4"))
		else:
			_col(x, top, top + 1, Color("8c86b6"))
			_col(x, top + 1, top + 10, Color("8480b0"))
			for y in range(int(top) + 10, int(top) + 14):
				if (x + y) % 2 == 0: _px(x, y, Color("8480b0"))
		# snow catching the last light on the high peaks
		if top < 92:
			_col(x, top + 1, top + (92 - top) * 0.6 + 1, Color("f4dcd8") if lit else Color("b0a8cc"))
	# a haze band where the far range meets the forest
	for y in range(140, 152):
		for x in range((y % 2) * 2, VIEW.x, 4):
			_px(x, y, Color("b8a8c8"))

func _near_range() -> void:
	for x in VIEW.x:
		var top := _near_h(x)
		var lit := _near_h(x + 3) < _near_h(x - 3) # slope over a wide step so the fine wobble cannot flicker
		_col(x, top, 160, Color("5e5e92"))
		if lit:
			_col(x, top, top + 1, Color("c89aa8"))
			_col(x, top + 1, top + 5, Color("7a72a2"))
			for y in range(int(top) + 5, int(top) + 9):
				if (x + y) % 2 == 0: _px(x, y, Color("7a72a2"))
		else:
			_col(x, top, top + 1, Color("4e4e80"))
			_col(x, top + 1, top + 8, Color("4a4a7a"))
			for y in range(int(top) + 8, int(top) + 13):
				if (x + y) % 2 == 0 or y < top + 10 and x % 2 == 0: _px(x, y, Color("4a4a7a"))
		# rock strata: short dark dashes that follow the slope
		var k := int(x * 7.3 + top * 3.1) % 23
		if k < 3:
			_px(x, top + 6 + k * 4, Color("4a4a7a"))
			_px(x, top + 7 + k * 4, Color("44446e"))

# ------------------------------------------------------------------ forest
func _crown(cx: float, cy: float, r: float, dark: Color, mid: Color, lit: Color, rim: Color) -> void:
	var ri := int(ceilf(r))
	for dy in range(-ri, ri + 1):
		if absf(dy) > r: continue
		var w := sqrt(r * r - dy * dy)
		_span(cx - w, cx + w + 1, cy + dy, dark)
	var r2 := r - 1.3
	for dy in range(-ri, ri + 1):
		var d := dy + 1.0
		if absf(d) > r2: continue
		var w := sqrt(r2 * r2 - d * d)
		_span(cx - 0.8 - w, cx - 0.8 + w + 1, cy + dy, mid)
	var r3 := r * 0.5
	var c3 := Vector2(cx - r * 0.35, cy - r * 0.35)
	for dy in range(-int(r3), int(r3) + 1):
		var w := sqrt(maxf(0.0, r3 * r3 - dy * dy))
		_span(c3.x - w, c3.x + w + 1, c3.y + dy, lit)
	_span(cx - r * 0.55, cx - r * 0.05, cy - r + 0.5, rim)
	if r >= 5:
		_px(cx + r * 0.3, cy + r * 0.2, dark)
		_px(cx - r * 0.1, cy + r * 0.45, dark)

func _fir(cx: float, base: float, h: float, dark: Color, mid: Color, rim: Color) -> void:
	for dy in range(int(h)):
		var tier := float(dy % 4) / 4.0
		var w := (dy * 0.38 + 0.6) * (0.75 + tier * 0.35)
		var y := base - h + dy
		_span(cx - w, cx + w + 1, y, dark)
		_span(cx - w, cx + 0.5, y, mid)
		if dy % 4 == 3: _px(cx - w, y, rim)
	_px(cx, base - h - 1, dark)

func _forest(rng: RandomNumberGenerator, from: int, to: int) -> void:
	var far := [Color("2e4a52"), Color("40626a"), Color("587c78"), Color("9c9a8c")]
	var near := [Color("12301e"), Color("21482a"), Color("356634"), Color("8a9050")]
	for row in range(from, to):
		var f := row / 11.0
		var dark: Color = far[0].lerp(near[0], f)
		var mid: Color = far[1].lerp(near[1], f)
		var lit: Color = far[2].lerp(near[2], f)
		var rim: Color = far[3].lerp(near[3], f)
		var r := 2.6 + row * 0.85
		var y := 152.0 + row * 7.5
		var x := -rng.randf() * r
		while x < VIEW.x + r:
			var cy := y + rng.randf() * 3.0
			if rng.randf() < (0.1 if row < 3 else 0.24):
				_fir(x, cy + r * 0.7, r * 2.8, dark, mid, rim)
			else:
				_crown(x, cy, r * (0.85 + rng.randf() * 0.3), dark, mid, lit, rim)
			x += r * (1.25 + rng.randf() * 0.4)
		# mist pooled between the far rows
		if row < 4:
			var my := y + r + 2
			for mx in range((row % 2) * 2, VIEW.x, 3):
				_px(mx, my, Color(1.0, 0.86, 0.78, 0.35))
			for mx in range(row % 3, VIEW.x, 5):
				_px(mx, my + 1, Color(1.0, 0.86, 0.78, 0.22))

# ------------------------------------------------------------------ the academy's rise
func _hill_top(x: float) -> float:
	if x < 218 or x > 432: return 999.0
	if x < 262: return 196.0 - 48.0 * smoothstep(218.0, 262.0, x)
	if x > 378: return 196.0 - 48.0 * smoothstep(432.0, 378.0, x)
	return 148.0

func _hill(rng: RandomNumberGenerator) -> void:
	for x in range(218, 433):
		var top := _hill_top(x)
		if top > 230: continue
		var slope := _hill_top(x + 3) - _hill_top(x - 3)
		var lit := slope < -0.2
		var shade := slope > 0.2
		var base := Color("4e7a44")
		if lit: base = Color("6c9450")
		elif shade: base = Color("355a36")
		_col(x, top, 230, base)
		_col(x, top, top + 1, Color("b8b46c") if lit or not shade else Color("2a4a2e"))
		if not shade: _col(x, top + 1, top + 3, Color("88a858") if lit else Color("5e8a4a"))
		# darker toward the foot, with a dithered step
		_col(x, top + 24, 230, base.darkened(0.25))
		for y in range(int(top) + 20, int(top) + 24):
			if (x + y) % 2 == 0: _px(x, y, base.darkened(0.25))
		# grass tufts
		if (x * 13) % 7 == 0:
			_px(x, top + 6 + (x % 11), base.darkened(0.3))
			_px(x, top + 5 + (x % 11), base.lightened(0.15))
	# rock outcrops on the slopes
	for o in [[236, 180, 7], [404, 172, 6], [252, 166, 4], [392, 186, 8]]:
		_outcrop(o[0], o[1], o[2])
	# the winding path from the gate down to the forest
	var pts := [Vector2(318, 152), Vector2(318, 158), Vector2(300, 166), Vector2(334, 176), Vector2(296, 188),
			Vector2(318, 200)]
	for i in range(pts.size() - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var n := int(a.distance_to(b))
		for s in n + 1:
			var p := a.lerp(b, float(s) / n)
			var wdt := 1.5 + (p.y - 152) * 0.05
			_span(p.x - wdt, p.x + wdt + 1, p.y, Color("c8b08a"))
			_px(p.x + wdt, p.y, Color("8a7a5e"))
			_px(p.x - wdt - 1, p.y, Color("e0cca0"))
	# small trees dotting the rise
	for t in [[244, 178, 4], [258, 170, 3.5], [270, 160, 3], [384, 166, 3.5], [398, 178, 4], [414, 190, 4.5],
			[232, 192, 5]]:
		_crown(t[0], t[1], t[2], Color("1c3c26"), Color("2e5a30"), Color("4e8040"), Color("a8a860"))

func _outcrop(cx: float, cy: float, r: float) -> void:
	for dy in range(-int(r * 0.6), int(r * 0.5) + 1):
		var w := r * sqrt(maxf(0.0, 1.0 - pow(dy / (r * 0.65), 2)))
		_span(cx - w, cx + w + 1, cy + dy, Color("6a6058"))
		_span(cx - w, cx - w * 0.2, cy + dy, Color("9a8a78"))
		_span(cx + w * 0.4, cx + w + 1, cy + dy, Color("4a423e"))
	_span(cx - r * 0.6, cx + r * 0.2, cy - r * 0.6, Color("c8b49a"))
	_span(cx - r, cx + r + 1, cy + r * 0.5 + 1, Color("2e4a2e"))

# ------------------------------------------------------------------ the academy
func _wall(x: int, y: int, w: int, h: int, face: int) -> void:
	# a block of coursed stone: face 0 lit / 1 front / 2 shaded; mortar every 3 rows, staggered joints
	var base := Color(ST[face + 1])
	var mortar := Color(ST[mini(face + 2, 4)])
	draw_rect(Rect2(x, y, w, h), base)
	for row in range(0, h, 3):
		_span(x, x + w, y + row + 2, mortar.lerp(base, 0.35))
		var off := 0 if (row / 3) % 2 == 0 else 3
		for jx in range(x + off, x + w, 6):
			_px(jx, y + row, mortar.lerp(base, 0.2))
			_px(jx, y + row + 1, mortar.lerp(base, 0.2))
	_col(x, y, y + h, Color(ST[face]))            # lit corner
	_col(x + w - 1, y, y + h, Color(ST[mini(face + 2, 4)]))
	_span(x, x + w, y, Color(ST[4]))              # eave shadow
	_span(x, x + w, y + 1, mortar)

func _tower(x: int, top: int, bottom: int, w: int, roof_h: int, flag: Color) -> void:
	# a round tower: column shading across the drum, coursed stone, a conical slate roof with its pennant
	for i in w:
		var f := (i + 0.5) / w
		var k := 0 if f < 0.18 else (1 if f < 0.5 else (2 if f < 0.78 else 3))
		_col(x + i, top, bottom, Color(ST[k]))
		for y in range(top + 2, bottom, 3):
			var jog := 0 if ((y - top) / 3) % 2 == 0 else 2
			if (i + jog) % 4 == 0 or y % 3 == 1:
				_px(x + i, y, Color(ST[mini(k + 1, 4)]).lerp(Color(ST[k]), 0.4))
	_span(x, x + w, top, Color(ST[4]))
	_span(x, x + w, top + 1, Color(ST[3]))
	# slit windows, one per storey, lit or dark
	var cx := x + w / 2
	var lit_one := true
	for y in range(top + 6, bottom - 4, 9):
		_col(cx, y, y + 3, Color(LAMP[1]) if lit_one else Color("2c2840"))
		_px(cx, y + 3, Color(ST[4]))
		lit_one = not lit_one
	# conical roof
	var tip := Vector2(x + w / 2.0, top - roof_h)
	for dy in roof_h + 1:
		var hw := (w / 2.0 + 1.0) * dy / roof_h
		var y := tip.y + dy
		var l := tip.x - hw
		var r := tip.x + hw
		_span(l, r + 1, y, Color(RF[2]))
		_span(l, l + hw * 0.6, y, Color(RF[1]))
		_span(r - hw * 0.55, r + 1, y, Color(RF[3]))
		if dy % 3 == 2 and dy < roof_h:
			for tx in range(int(l) + (dy / 3) % 2, int(r) + 1, 2):
				_px(tx, y, Color(RF[3]) if tx > tip.x else Color(RF[2]))
		_px(l, y, Color(RF[0]))
	_span(tip.x - w / 2.0 - 1, tip.x + w / 2.0 + 2, top, Color(RF[4]))
	_col(tip.x, tip.y - 5, tip.y, Color("e8c060"))
	_span(tip.x + 1, tip.x + 4, tip.y - 5, flag)
	_span(tip.x + 1, tip.x + 3, tip.y - 4, flag.darkened(0.25))

func _hip_roof(x0: int, x1: int, y_eave: int, h: int) -> void:
	# a hipped slate roof: lit end on the left, tiled front, shaded end on the right, ridge highlight on top
	for dy in h + 1:
		var y := y_eave - h + dy
		var inset := (h - dy) * 1.2
		var l := x0 + inset
		var r := x1 - inset
		_span(l, r, y, Color(RF[2]))
		_span(l, l + inset * 0.9 + 1, y, Color(RF[1]))
		_span(r - inset * 0.9 - 1, r, y, Color(RF[3]))
		if dy % 2 == 1:
			for tx in range(int(l + inset) + (dy / 2) % 2 * 2, int(r - inset), 4):
				_px(tx, y, Color(RF[3]))
	_span(x0 + h * 1.2, x1 - h * 1.2, y_eave - h, Color(RF[0]))
	_span(x0 - 1, x1 + 1, y_eave + 1, Color(RF[4]))

func _window(x: int, y: int, lit: bool) -> void:
	var glass := Color(LAMP[1]) if lit else Color("2c2840")
	_px(x, y, Color(LAMP[0]) if lit else Color("3c3858"))
	_px(x + 1, y, glass)
	_span(x, x + 2, y + 1, glass)
	_span(x, x + 2, y + 2, Color(LAMP[2]) if lit else Color("24203a"))
	_span(x - 1, x + 3, y - 1, Color(ST[3]).lerp(Color(ST[2]), 0.4))
	_span(x, x + 2, y + 3, Color(ST[0]))

func _academy() -> void:
	# back hall: a long wing behind the keep
	_hip_roof(280, 357, 125, 8)
	_wall(282, 126, 74, 24, 1)
	for wx in range(286, 352, 6):
		_window(wx, 131, (wx / 6) % 3 != 0)
	# inner round towers flanking the keep
	_tower(288, 100, 148, 11, 20, Color("c04040"))
	_tower(337, 100, 148, 11, 20, Color("4060c0"))
	# the keep: tall hall with a steep roof, a rose window and banners
	_wall(301, 108, 34, 42, 1)
	_wall(301, 108, 4, 42, 0)
	_wall(331, 108, 4, 42, 2)
	for dy in 23:
		var y := 84 + dy
		var hw := dy * 0.82
		_span(318 - hw, 318 + hw + 1, y, Color(RF[2]))
		_span(318 - hw, 318 - hw * 0.15, y, Color(RF[1]))
		_span(318 + hw * 0.45, 318 + hw + 1, y, Color(RF[3]))
		if dy % 3 == 2:
			for tx in range(int(318 - hw) + 1 + (dy / 3) % 2, int(318 + hw), 3):
				_px(tx, y, Color(RF[3]) if tx > 318 else Color(RF[2]))
		_px(318 - hw, y, Color(RF[0]))
	_span(299, 338, 107, Color(RF[4]))
	_col(318, 76, 85, Color("e8c060"))
	_span(319, 324, 77, Color("e8c060"))
	_span(319, 323, 78, Color("c89a40"))
	# dormer on the keep roof
	_span(315, 322, 97, Color(ST[1]))
	_span(315, 322, 98, Color(ST[1]))
	_span(316, 321, 99, Color(ST[1]))
	_span(317, 320, 98, Color(LAMP[1]))
	_span(317, 320, 99, Color(LAMP[2]))
	_span(314, 323, 96, Color(RF[0]))
	# rose window
	for dy in range(-3, 4):
		var w := sqrt(9.0 - dy * dy)
		_span(318 - w, 318 + w + 1, 117 + dy, Color(ST[4]))
	_ellipse(Vector2(318, 117), 2, 2, Color(LAMP[1]))
	_px(318, 117, Color(LAMP[0]))
	_px(318, 115, Color(ST[4])); _px(318, 119, Color(ST[4])); _px(316, 117, Color(ST[4])); _px(320, 117, Color(ST[4]))
	# banners: blue with a gold mark
	for bx in [306, 327]:
		draw_rect(Rect2(bx, 122, 4, 10), Color("34509a"))
		_col(bx + 3, 122, 132, Color("243a72"))
		_px(bx, 132, Color("34509a")); _px(bx + 3, 132, Color("243a72"))
		_px(bx + 1, 126, Color("e8c060")); _px(bx + 2, 126, Color("e8c060")); _px(bx + 1, 127, Color("c89a40"))
		_span(bx - 1, bx + 5, 121, Color("c89a40"))
	for wy in [126, 138]:
		for wx in [312, 323]:
			_window(wx, wy, true)
	# outer towers at the ends of the curtain wall
	_tower(266, 118, 152, 12, 16, Color("4060c0"))
	_tower(359, 118, 152, 12, 16, Color("c04040"))
	# curtain wall with crenellations and the gate
	_wall(278, 140, 81, 12, 1)
	for mx in range(278, 359, 4):
		draw_rect(Rect2(mx, 137, 2, 3), Color(ST[1]))
		_px(mx, 137, Color(ST[0]))
		_px(mx + 1, 139, Color(ST[3]))
	for wx in range(282, 356, 8):
		if absf(wx - 318) > 8: _window(wx, 143, wx % 3 != 0)
	# gate: dark arch with lamplight spilling from inside
	for dy in 11:
		var y := 141 + dy
		var hw := 5.0 if dy >= 3 else 5.0 - (3 - dy) * 1.2
		_span(318 - hw, 318 + hw + 1, y, Color("2a2030"))
	for dy in range(6, 11):
		_span(316, 321, 141 + dy, Color(LAMP[2]).lerp(Color(LAMP[1]), (dy - 6) / 5.0))
	_span(312, 325, 140, Color(ST[0]))
	_px(312, 141, Color(ST[0])); _px(324, 141, Color(ST[0]))
	# lamps either side of the gate
	_px(310, 145, Color(LAMP[0])); _px(326, 145, Color(LAMP[0]))
	_px(310, 146, Color(LAMP[2])); _px(326, 146, Color(LAMP[2]))
	# the shadow line where the stone meets the grass
	_span(264, 373, 152, Color("2e4a2e"))
	_span(266, 371, 153, Color("3e6038"))

# ------------------------------------------------------------------ foreground
func _rock_top(x: float) -> float:
	var pts := [Vector2(-1, 228), Vector2(28, 220), Vector2(60, 218), Vector2(96, 224), Vector2(122, 230),
			Vector2(150, 236), Vector2(190, 248), Vector2(236, 258), Vector2(272, 266), Vector2(300, 271)]
	for i in range(pts.size() - 1):
		if x <= pts[i + 1].x:
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			return lerpf(a.y, b.y, (x - a.x) / (b.x - a.x))
	return 999.0

func _rocks(rng: RandomNumberGenerator) -> void:
	for x in range(0, 300):
		var top := _rock_top(x) + sin(x * 0.7) * 0.8
		var rising := _rock_top(x + 3) < _rock_top(x)
		_col(x, top, 270, Color("54474a"))
		_col(x, top, top + 1, Color("2c2426"))
		_col(x, top + 1, top + 2, Color("d0a888") if rising or x < 70 else Color("a08070"))
		_col(x, top + 2, top + 6, Color("8a7468") if rising or x < 70 else Color("6e5c58"))
		for y in range(int(top) + 6, int(top) + 10):
			if (x + y) % 2 == 0: _px(x, y, Color("6e5c58"))
		_col(x, top + 22, 270, Color("3e3436"))
		for y in range(int(top) + 18, int(top) + 22):
			if (x + y) % 2 == 0: _px(x, y, Color("3e3436"))
	# grit: scattered lit and dark specks on the stone
	for i in 260:
		var gx := rng.randi_range(0, 296)
		var gy := rng.randi_range(int(_rock_top(gx)) + 4, 269)
		_px(gx, gy, Color("7a6660") if rng.randf() < 0.5 else Color("362c2e"))
	# facet cracks: a dark line with a lit lip on its left
	for c in [[34, 222, 26, 252], [78, 222, 92, 250], [118, 230, 108, 262], [160, 240, 176, 268], [52, 236, 62, 268],
			[210, 254, 204, 270]]:
		var a := Vector2(c[0], c[1] + 3)
		var b := Vector2(c[2], c[3])
		draw_line(a, b, Color("2c2426"), 1.0)
		draw_line(a + Vector2(-1, 0), b + Vector2(-1, 0), Color("9a8070"), 1.0)
	# grass tufts along the top of the ledge
	for x in range(4, 280, 9 + 0):
		if rng.randf() < 0.55:
			var t := _rock_top(x)
			_px(x, t - 1, Color("4a7038")); _px(x + 1, t - 2, Color("6a9048")); _px(x + 2, t - 1, Color("4a7038"))
			_px(x + 1, t - 1, Color("88a858"))
	# a smaller boulder in the right corner to close the frame
	for x in range(440, 480):
		var top := 270.0 - (x - 440) * 0.55 - sin((x - 440) * 0.12) * 4.0
		_col(x, top, 270, Color("4a3e40"))
		_col(x, top, top + 1, Color("2c2426"))
		_col(x, top + 1, top + 3, Color("8a7468"))

func _birds() -> void:
	for b in [[200, 60], [208, 64], [215, 58], [400, 50]]:
		var x: int = b[0]
		var y: int = b[1]
		_px(x - 1, y - 1, Color("2a2440")); _px(x, y, Color("2a2440")); _px(x + 1, y - 1, Color("2a2440"))
