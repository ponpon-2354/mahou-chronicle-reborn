extends Node2D
# Slice 3.59d: the look-out from the pass in the forest. A still 480x270 picture painted in code: evening sky, far
# mountains, the forest below and the academy small in the distance. It goes when the map is rebuilt.
# Opus graphics pass: repainted SFC-style - banded and dithered sky, lit cloud streaks, two mountain ranges with
# lit and shaded slopes, layered forest crowns with mist between the rows, the academy small and far off on its rise
# (laid out as on the site plan: a school, not a castle), the port cliff with its airships, and a shaded rock ledge
# in front. The sun sets on the left, so faces
# turned left catch warm light and faces turned right fall into shadow.

const AirshipArt = preload("res://scripts/core/airship_art.gd")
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
	_sky_ship()
	_far_range()
	_near_range()
	var rng := RandomNumberGenerator.new(); rng.seed = 359
	draw_rect(Rect2(0, 150, VIEW.x, VIEW.y - 150), Color("23402e"))
	_forest(rng, 0, 4)
	_hill(rng)
	_academy()
	_port()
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
# The campus as on the site plan (design.md ch.1), seen from the south and from above: the front court with the
# chapel (west) and the star-gazing tower (east), the main hall, the annexe to the west and the greenhouse to the
# east, the field behind the hall and the six dorms with the bathhouse at the back. The port is a separate cliff
# in the forest to the east, with the great ship and a small one moored.
const CX := 314          # the campus axis: gate, hall door, field and dorm square
const BACK := 112        # far edge of the cleared rise
const FRONT := 153       # near edge (the hedge and the gate)

func _hill_top(x: float) -> float:
	if x < 216 or x > 414: return 999.0
	if x < 244: return 192.0 - 39.0 * smoothstep(216.0, 244.0, x)
	if x > 388: return 192.0 - 39.0 * smoothstep(414.0, 388.0, x)
	if x < 266: return lerpf(FRONT, BACK, (x - 244.0) / 22.0)
	if x > 364: return lerpf(FRONT, BACK, (388.0 - x) / 24.0)
	return BACK

func _hill(_rng: RandomNumberGenerator) -> void:
	for x in range(216, 415):
		var top := _hill_top(x)
		if top > 230: continue
		var slope := _hill_top(x + 3) - _hill_top(x - 3)
		var lit := slope < -0.2
		var shade := slope > 0.2
		# the slope below the near edge
		var base := Color("4e7a44")
		if lit: base = Color("62904c")
		elif shade: base = Color("3a5e38")
		var s0 := maxf(top, FRONT)
		_col(x, s0, 230, base)
		_col(x, s0 + 22, 230, base.darkened(0.25))
		for y in range(int(s0) + 18, int(s0) + 22):
			if (x + y) % 2 == 0: _px(x, y, base.darkened(0.25))
		if (x * 13) % 7 == 0:
			_px(x, s0 + 6 + (x % 11), base.darkened(0.3))
			_px(x, s0 + 5 + (x % 11), base.lightened(0.12))
		# the cleared top seen from above: hazier toward the back
		for y in range(int(top), FRONT):
			var f := clampf((y - BACK) / float(FRONT - BACK), 0.0, 1.0)
			var g := Color("7e9c6c").lerp(Color("5c8a48"), f)
			if (x + y) % 2 == 0 and int(y) % 3 == 0: g = g.darkened(0.08)
			_px(x, y, g)
		# the bank under the near edge: sunlit lip, then shadow
		if x >= 244 and x <= 388:
			_px(x, FRONT, Color("b8b46c"))
			_px(x, FRONT + 1, Color("3a5a34"))
	# tree line round the clearing, so the rise reads as a clearing in the forest
	for x in range(218, 414, 4):
		var t := _hill_top(x)
		if t < FRONT - 1 or x < 244 or x > 388:
			var d := Color("2e4a3a").lerp(Color("1e3c26"), clampf((t - BACK) / 60.0, 0, 1))
			_crown(x + (x % 3), t + 1.5, 2.6 + (x % 5) * 0.2, d, d.lightened(0.15), d.lightened(0.32), Color("a8a070"))
	# rock outcrops and small trees on the slopes
	for o in [[234, 182, 5], [254, 168, 3], [384, 170, 4]]:
		_outcrop(o[0], o[1], o[2])
	for t in [[240, 176, 3.5], [260, 162, 3], [376, 164, 3], [396, 178, 4], [228, 190, 4.5], [250, 172, 3.5],
			[268, 170, 3], [282, 162, 2.5], [346, 160, 2.5], [358, 168, 3], [370, 176, 3.5], [386, 186, 4],
			[244, 186, 4], [276, 182, 3.5], [352, 180, 3.5], [234, 198, 5], [404, 194, 5]]:
		_crown(t[0], t[1], t[2], Color("1c3c26"), Color("2e5a30"), Color("4e8040"), Color("a8a860"))
	# copses on the lawns of the west and east gardens and round the edges of the clearing
	for t in [[256, 146, 2.2], [260, 150, 2.4], [252, 151, 2.2], [262, 128, 2], [268, 124, 2], [366, 146, 2.2],
			[372, 150, 2.4], [378, 151, 2.2], [370, 126, 2], [364, 121, 2], [276, 116, 1.8], [354, 116, 1.8],
			[284, 145, 1.8], [342, 128, 1.8], [286, 130, 1.8]]:
		_crown(t[0], t[1], t[2], Color("244630"), Color("36643a"), Color("5a8a48"), Color("b0b070"))
	# the road from the gate down into the forest
	var pts := [Vector2(CX, FRONT), Vector2(CX, 158), Vector2(CX - 14, 166), Vector2(CX + 14, 176),
			Vector2(CX - 18, 188), Vector2(CX, 200)]
	for i in range(pts.size() - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var n := int(a.distance_to(b))
		for s in n + 1:
			var p := a.lerp(b, float(s) / n)
			var wdt := 1.0 + (p.y - FRONT) * 0.04
			_span(p.x - wdt, p.x + wdt + 1, p.y, Color("c8b08a"))
			_px(p.x + wdt, p.y, Color("8a7a5e"))
			_px(p.x - wdt - 1, p.y, Color("e0cca0"))

func _outcrop(cx: float, cy: float, r: float) -> void:
	for dy in range(-int(r * 0.6), int(r * 0.5) + 1):
		var w := r * sqrt(maxf(0.0, 1.0 - pow(dy / (r * 0.65), 2)))
		_span(cx - w, cx + w + 1, cy + dy, Color("6a6058"))
		_span(cx - w, cx - w * 0.2, cy + dy, Color("9a8a78"))
		_span(cx + w * 0.4, cx + w + 1, cy + dy, Color("4a423e"))
	_span(cx - r * 0.6, cx + r * 0.2, cy - r * 0.6, Color("c8b49a"))
	_span(cx - r, cx + r + 1, cy + r * 0.5 + 1, Color("2e4a2e"))

# ------------------------------------------------------------------ campus buildings (small, far off)
func _win(x: int, y: int, lit: bool) -> void:
	_px(x, y, Color(LAMP[0]) if lit else Color("3c3858"))
	_px(x, y + 1, Color(LAMP[2]) if lit else Color("2a2640"))

func _house(x: int, base: int, w: int, wall_h: int, roof_h: int, end_w: int, roof: Array) -> void:
	# a gabled block in three-quarter view: lit gable end on the left, the long front wall, a pitched roof face.
	# roof = [hi, lit, base, dark, deep]
	var top := base - wall_h
	# gable end (faces the sun)
	draw_rect(Rect2(x - end_w, top, end_w, wall_h), Color(ST[0]))
	_col(x - 1, top, base, Color(ST[1]))
	for dy in roof_h:
		var y := top - roof_h + dy
		var hw := end_w * 0.5 * (dy + 1) / roof_h
		_span(x - end_w * 0.5 - hw, x - end_w * 0.5 + hw, y, Color(ST[0]))
	# front wall with faint courses
	draw_rect(Rect2(x, top, w, wall_h), Color(ST[2]))
	for yy in range(top + 2, base, 3):
		_span(x, x + w, yy, Color(ST[2]).lerp(Color(ST[3]), 0.35))
	_col(x + w - 1, top, base, Color(ST[3]))
	_span(x, x + w, top, Color(ST[4]))        # eave shadow
	# roof face: the ridge runs back over the middle of the gable end
	for dy in roof_h:
		var y := top - 1 - dy
		var sh := end_w * 0.5 * (dy + 1) / roof_h
		var l := x - sh
		var r := x + w + 1 - sh
		_span(l, r, y, Color(roof[2]))
		if dy % 2 == 1:
			for tx in range(int(l) + 1 + (dy / 2) % 2 * 2, int(r) - 1, 4):
				_px(tx, y, Color(roof[3]))
		_px(l, y, Color(roof[1]))
		_px(r - 1, y, Color(roof[3]))
	_span(x - end_w * 0.5, x + w + 1 - end_w * 0.5, top - roof_h, Color(roof[0]))   # ridge catches the light
	_span(x - 1, x + w + 1, top, Color(roof[4]))                                    # eave line

func _windows(x0: int, x1: int, y: int, step: int, seed_k: int) -> void:
	for wx in range(x0, x1, step):
		_win(wx, y, (wx * 7 + seed_k) % 5 != 0)

func _smoke(x: float, y: float, n: int) -> void:
	for i in n:
		var c := Color(0.86, 0.82, 0.86, 0.55 - i * 0.07)
		_px(x + sin(i * 0.9) * 1.5 - i * 0.5, y - i * 2, c)
		_px(x + sin(i * 0.9) * 1.5 - i * 0.5 + 1, y - i * 2 - 1, c)

func _academy() -> void:
	var paving := Color("cdbb94")
	var paving_d := Color("a8987a")
	# --- the dorm quarter at the back: bathhouse, the square with its fountain, three dorms either side
	_house(CX - 7, 118, 14, 4, 3, 3, RF)
	_windows(CX - 5, CX + 6, 115, 3, 1)
	_smoke(CX + 3, 110, 5)
	_smoke(CX - 3, 111, 4)
	_ellipse(Vector2(CX, 122), 6, 1.5, paving)
	_px(CX, 121, Color("8ec0e8")); _px(CX, 122, Color("4a78b8")); _px(CX - 1, 122, Color("6ea0d8"))
	for d in [[CX - 23, 119], [CX + 14, 119], [CX - 27, 122], [CX + 18, 122], [CX - 31, 125], [CX + 22, 125]]:
		_house(d[0], d[1], 9, 4, 3, 2, RF)
		_windows(d[0] + 1, d[0] + 8, d[1] - 3, 2, d[0])
	# the avenue from the dorm square down to the field, with its row of trees
	_col(CX, 124, 128, paving); _col(CX + 1, 124, 128, paving_d)
	for ty in [124, 127]:
		_crown(CX - 3, ty, 1.6, Color("1e3c26"), Color("2e5a30"), Color("4e8040"), Color("a8a860"))
		_crown(CX + 4, ty, 1.6, Color("1e3c26"), Color("2e5a30"), Color("4e8040"), Color("a8a860"))
	# --- the field behind the hall: a pale oval with the duelling circle in the middle
	_ellipse(Vector2(CX, 131), 26, 3, Color("b8b47c"))
	_ellipse(Vector2(CX, 131), 24, 2, Color("c8c08a"))
	_span(CX - 5, CX + 6, 130, Color("e8e0b0")); _span(CX - 5, CX + 6, 132, Color("e8e0b0"))
	_px(CX - 6, 131, Color("e8e0b0")); _px(CX + 6, 131, Color("e8e0b0"))
	for sx in [CX - 22, CX - 18, CX + 18, CX + 22]:   # target posts of the ranges
		_col(sx, 128, 131, Color("8a6a4a")); _px(sx, 127, Color("e06048"))
	# --- the greenhouse in the east garden: glass that holds the evening light
	var gx := CX + 34
	draw_rect(Rect2(gx, 134, 16, 4), Color("8cc0c8"))
	for i in 16:
		_px(gx + i, 133 - (2 if i > 2 and i < 13 else 1), Color("a8d8d8"))
		_col(gx + i, 133 - (1 if i > 2 and i < 13 else 0), 134, Color("9ccccc"))
	for i in range(0, 16, 3):
		_col(gx + i, 133, 138, Color("e8e4d8"))
	_span(gx + 1, gx + 6, 135, Color("fce8b8"))
	_span(gx, gx + 16, 138, Color(ST[4]))
	# --- the annexe in the west garden: dining hall below, shop above; the kitchen chimney smokes
	_house(CX - 50, 141, 22, 8, 4, 4, RF)
	_windows(CX - 49, CX - 29, 135, 3, 3)
	_windows(CX - 49, CX - 29, 138, 3, 9)
	_col(CX - 34, 128, 133, Color(ST[3])); _px(CX - 34, 127, Color(ST[4]))
	_smoke(CX - 34, 125, 6)
	# a workshop shed behind it
	_house(CX - 58, 134, 7, 3, 2, 2, RF)
	# --- the main hall: a long two-storey school with a gabled porch at the door and a bell turret on the ridge
	var hx := CX - 28
	_house(hx, 148, 56, 10, 5, 4, RF)
	_windows(hx + 2, hx + 54, 140, 4, 2)
	_windows(hx + 2, hx + 54, 144, 4, 5)
	# entrance porch (stands forward, so it is the lit stone) with a small pediment and the lamplit door
	draw_rect(Rect2(CX - 6, 141, 13, 7), Color(ST[1]))
	_col(CX - 6, 141, 148, Color(ST[0])); _col(CX + 6, 141, 148, Color(ST[3]))
	for dy in 4:
		var hw := 1.5 * (dy + 1)
		_span(CX + 0.5 - hw, CX + 0.5 + hw + 1, 137 + dy, Color(RF[2]))
		_px(CX + 0.5 - hw, 137 + dy, Color(RF[1]))
	_span(CX - 7, CX + 8, 141, Color(RF[4]))
	_col(CX - 4, 142, 148, Color(ST[0])); _col(CX + 4, 142, 148, Color(ST[0]))   # porch columns
	_span(CX - 1, CX + 2, 143, Color("3a2c34"))                                   # the arched door, lamplit inside
	draw_rect(Rect2(CX - 2, 144, 5, 4), Color("3a2c34"))
	_span(CX - 1, CX + 2, 145, Color(LAMP[2])); _span(CX - 2, CX + 3, 146, Color(LAMP[1]))
	_span(CX - 2, CX + 3, 147, Color(LAMP[0]))
	_span(CX - 7, CX + 8, 148, Color(ST[0]))       # the steps
	# bell turret on the ridge
	draw_rect(Rect2(CX - 2, 129, 5, 4), Color(ST[1]))
	_col(CX - 2, 129, 133, Color(ST[0])); _col(CX + 2, 129, 133, Color(ST[3]))
	_px(CX, 130, Color(LAMP[1])); _px(CX, 131, Color(LAMP[2]))
	_span(CX - 3, CX + 4, 128, Color(RF[2])); _span(CX - 2, CX + 3, 127, Color(RF[1])); _px(CX, 126, Color(RF[0]))
	_col(CX, 123, 126, Color("e8c060"))
	# --- the front court: paving between the hall and the gate, lawns either side
	for y in range(149, FRONT):
		_span(CX - 30, CX + 31, y, paving)
		for px in range(CX - 30 + (y % 2) * 2, CX + 31, 4):
			_px(px, y, paving_d)
	# the chapel on the west of the court
	_house(CX - 40, 152, 11, 6, 5, 3, RF)
	_px(CX - 35, 147, Color(LAMP[1])); _px(CX - 35, 148, Color(LAMP[2])); _px(CX - 36, 148, Color(LAMP[1]))
	_col(CX - 42, 139, 142, Color(ST[0])); _px(CX - 42, 138, Color("e8c060"))
	# the star-gazing tower on the east of the court: one slender shaft with an observatory dome
	var tx := CX + 31
	for i in 5:
		var k := 0 if i == 0 else (1 if i < 3 else (2 if i == 3 else 3))
		_col(tx + i, 111, 152, Color(ST[k]))
	for y in range(114, 152, 3):
		_span(tx + 1, tx + 5, y, Color(ST[2]).lerp(Color(ST[3]), 0.4))
	for y in [118, 127, 136]:
		_px(tx + 2, y, Color(LAMP[1])); _px(tx + 2, y + 1, Color(LAMP[2]))
	_span(tx - 1, tx + 6, 111, Color(ST[0]))      # gallery
	_span(tx - 1, tx + 6, 112, Color(ST[4]))
	_ellipse(Vector2(tx + 2.5, 109), 3.5, 2, Color("5e9a8e"))   # copper-green dome
	_span(tx, tx + 2, 108, Color("9cd0bc")); _px(tx + 3, 108, Color("3c6e68"))
	_px(tx + 3, 109, Color("fff2b0"))                           # the open slit, lamplit
	_col(tx + 2, 104, 107, Color("e8c060"))
	_px(tx + 4, 106, Color("c8a050"))                           # telescope peeking out
	# hedges along the near edge, broken at the gate; gate posts with lamps
	for x in range(CX - 66, CX + 71):
		if absi(x - CX) <= 5: continue
		var ht := _hill_top(x)
		if ht > FRONT: continue
		_px(x, FRONT - 2, Color("4e7c40")); _px(x, FRONT - 1, Color("2e5a30"))
		if x % 3 == 0: _px(x, FRONT - 3, Color("6e9a50"))
	for gp in [CX - 5, CX + 5]:
		_col(gp, FRONT - 4, FRONT + 1, Color(ST[1]))
		_px(gp, FRONT - 5, Color(LAMP[0])); _px(gp, FRONT - 4, Color(LAMP[2]))

# ------------------------------------------------------------------ the port on its cliff
func _cliff_top(x: float) -> float:
	if x < 390 or x > 436: return 999.0
	if x < 397: return 104.0 + (397 - x) * (4.0 + float(int(x) % 3))
	if x > 428: return 104.0 + (x - 428) * (3.0 + float(int(x) % 2) * 2.0)
	return 104.0

func _port() -> void:
	var x0 := 397
	var x1 := 428
	var top := 104
	# the crag: vertical facets (lit toward the sun, shadow on the far side), ledges with grass, dark clefts
	var lit := Color("c8a890"); var mid := Color("8e7670"); var dk := Color("5e4c58"); var deep := Color("3e3242")
	for x in range(390, 437):
		var t := _cliff_top(x)
		if t > 200: continue
		var f := (x - 390) / 46.0
		var facet := int(x * 0.37 + sin(x * 0.9) * 1.3) % 3
		var c := mid
		if f < 0.3: c = lit if facet != 2 else mid
		elif f < 0.62: c = mid if facet != 0 else lit.lerp(mid, 0.5)
		else: c = dk if facet != 1 else mid.lerp(dk, 0.5)
		_col(x, t, 200, c)
		_px(x, t, Color("f0c8a0") if f < 0.6 else mid)
		# ledges every dozen rows: shadow under a lit lip, a few tufts of grass
		for ly in [118, 131, 146, 160]:
			var ly2: int = ly + int(sin(x * 0.4) * 1.5)
			if ly2 > t + 2 and sin(x * 0.23 + ly * 0.7) > 0.1:
				_px(x, ly2, c.lightened(0.18))
				_px(x, ly2 + 1, deep if f > 0.5 else dk)
				if (x * 7 + ly) % 5 == 0: _px(x, ly2 - 1, Color("5e8a44"))
		# clefts
		if (x * 13) % 17 == 0:
			_col(x, t + 3 + (x % 5), t + 14 + (x % 9), deep)
		# grit
		for y in range(int(t) + 3, 200, 5):
			if (x * 3 + y * 7) % 13 == 0: _px(x, y, c.darkened(0.2))
		# the foot goes dark into the forest
		_col(x, 166, 200, c.darkened(0.3))
	# grass lip and the paved quay on top
	_span(x0, x1 + 1, top - 1, Color("6a9048"))
	_span(x0 + 1, x1, top, Color("c8b896"))
	_span(x0 + 1, x1, top + 1, Color("8a7a64"))
	# harbour house and lamp posts
	_house(x0 + 10, top, 8, 4, 3, 2, RF)
	_win(x0 + 12, top - 3, true); _win(x0 + 15, top - 3, true)
	for lp in [x0 + 2, x1 - 1]:
		_col(lp, top - 3, top, Color("4a3a38")); _px(lp, top - 4, Color(LAMP[0]))
	# mooring mast with its beacon
	_col(x0 + 5, top - 15, top, Color("6a5040"))
	_px(x0 + 5, top - 16, Color(LAMP[0])); _px(x0 + 4, top - 15, Color(LAMP[1])); _px(x0 + 6, top - 15, Color(LAMP[1]))
	# wooden pier out over the drop, with a strut under it
	_span(x1, x1 + 9, top, Color("a96a3c"))
	_span(x1, x1 + 9, top + 1, Color("643a27"))
	draw_line(Vector2(x1 + 7, top + 2), Vector2(x1 + 1, top + 8), Color("643a27"), 1.0)
	# the small ship moored above the quay by a line to the mast
	var small := _mini("small", 24, 14)
	draw_texture(small, Vector2(x0 - 6, top - 31))
	draw_line(Vector2(x0 + 5, top - 14), Vector2(x0 + 4, top - 18), Color("3a3040"), 1.0)
	# the great ship alongside the pier: its door floor (0.923 of its height) level with the planks
	draw_texture(_mini("large", 50, 31), Vector2(x1 + 1, top - roundf(31 * 0.923)))

# The ships are painted at full size by AirshipArt and shrunk here (box filter, hard alpha), so the far ones keep
# the real design (white balloon, blue band and gold wings on the great ship, green bands on the small one).
static var _minis: Dictionary = {}
func _mini(kind: String, w: int, h: int) -> Texture2D:
	var key := "%s_%d_%d" % [kind, w, h]
	if not _minis.has(key):
		var src: Texture2D = AirshipArt.large_frames(220, 135)[0] if kind == "large" else AirshipArt.frames(110, 65, 1)[0]
		var img := src.get_image()
		img.convert(Image.FORMAT_RGBA8)
		img.premultiply_alpha()
		img.resize(w, h, Image.INTERPOLATE_TRILINEAR)
		for y in h:
			for x in w:
				var c := img.get_pixel(x, y)
				if c.a < 0.45: img.set_pixel(x, y, Color(0, 0, 0, 0))
				else: img.set_pixel(x, y, Color(c.r / c.a, c.g / c.a, c.b / c.a, 1.0))
		_minis[key] = ImageTexture.create_from_image(img)
	return _minis[key]

func _sky_ship() -> void:
	# a small ship far off in the evening sky, heading east
	draw_texture(_mini("small", 17, 10), Vector2(226, 70))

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
