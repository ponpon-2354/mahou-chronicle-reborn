extends RefCounted
# The school's airships as code-painted pixel art, seen from the side: balloon airships (slice 3.61a,
# airship-design-ref3.jpg). frames() is the small ship (a white balloon with green bands, one propeller);
# large_frames() is the great ship for a thousand people (blue band and gold winged emblem, decks of windows, a castle
# aft, two propellers). Both return three pictures with the propellers turned.
# Everything is painted with the bow to the left, as in the reference, and mirrored at the end: the ships fly east.

const OUTLINE := Color("231c26")
const CREAM := Color("ede3cf")
const CREAM_LIGHT := Color("fbf6ea")
const CREAM_SHADE := Color("bfb3a6")
const WOOD := Color("a96a3c")
const WOOD_DARK := Color("643a27")
const KEEL := Color("453a46")
const KEEL_DARK := Color("302835")
const GOLD := Color("e8b94c")
const GOLD_DARK := Color("a97c34")
const BLUE := Color("3c5a9c")
const GREEN := Color("4f7a4a")
const GLASS := Color("6fb4ec")
const BLADE := Color("8a7a72")
const BLADE_SHADE := Color("5c5058")

static var _cache: Dictionary = {}

# The small ship. The gondola's keel is the picture's last row. (The third argument is no longer used.)
static func frames(width: int, height: int, _masts: int) -> Array:
	var key := "small_%d_%d" % [width, height]
	if not _cache.has(key):
		var s := Vector2(width, height)
		var prop := [[Vector2(0.935, 0.36) * s, height * 0.24]]
		_cache[key] = _turned(_paint_small(width, height), prop)
	return _cache[key]

# The great ship. Its boarding door stands at the middle, its floor at 0.923 of the height (the port's gangway).
static func large_frames(width: int, height: int) -> Array:
	var key := "large_%d_%d" % [width, height]
	if not _cache.has(key):
		var s := Vector2(width, height)
		var props := [[Vector2(0.945, 0.49) * s, height * 0.14], [Vector2(0.945, 0.78) * s, height * 0.13]]
		_cache[key] = _turned(_paint_large(width, height), props)
	return _cache[key]

# Slice 3.77b: the small ship after the crash, seen the same way (bow to the left). The ground marks are
# painted first and the wreck outlined on its own layer, so the outline does not run round the soot.
# Slice 3.78: drawn at 200x160 (the 80x64 original at 2.5x), the size of the ship the party flew in.
# Slice 3.81: repainted at that same 200x160 with the detail painted in, not scaled up: folds and shading
# in the cloth, a tear with the ribs showing, plank seams and a stove-in hole in the hull, and more
# earth and wreckage around it. The composition is the one from 3.77b.
const CLOTH_SHADOW := Color("a89a86")
const CLOTH_DEEP := Color("87765f")
const WOOD_LIGHT := Color("c07f4e")
const DIRT := Color("6a4a30")
const DIRT_LIGHT := Color("8f6a44")
const DIRT_DARK := Color("46301d")

static func wreck_small() -> Image:
	var ground := Image.create(200, 160, false, Image.FORMAT_RGBA8)
	# scorched earth, ragged at the rim, and the soft shadow the wreck lies in
	for y in range(160):
		for x in range(200):
			var d := Vector2((x / 2.5 - 41) / 39.0, (y / 2.5 - 46) / 17.0).length() + float((x * 7 + y * 13) % 11) / 60.0
			if d < 0.72: ground.set_pixel(x, y, Color(0.10, 0.07, 0.05, 0.62))
			elif d < 1.0 and (x + y) % 2 == 0: ground.set_pixel(x, y, Color(0.10, 0.07, 0.05, 0.50))
			var sh := Vector2((x - 95) / 88.0, (y - 128) / 20.0).length()
			if sh < 1.0 and ground.get_pixel(x, y).a == 0.0: ground.set_pixel(x, y, Color(0.08, 0.06, 0.04, 0.30 * (1.0 - sh)))
	var img := Image.create(200, 160, false, Image.FORMAT_RGBA8)
	# the tail fin, still standing: gold rim, green panel, its tip bent and its foot in shadow
	_poly(img, [Vector2(145, 85), Vector2(165, 20), Vector2(193, 28), Vector2(175, 95)], GOLD)
	_poly(img, [Vector2(155, 80), Vector2(170, 33), Vector2(183, 35), Vector2(170, 85)], GREEN)
	_poly(img, [Vector2(165, 20), Vector2(180, 24), Vector2(172, 34), Vector2(164, 30)], GOLD_DARK) # the bent tip
	_poly(img, [Vector2(152, 74), Vector2(173, 76), Vector2(175, 95), Vector2(156, 90)], Color("3c6339")) # fin foot shadow
	_line(img, Vector2(162, 52), Vector2(178, 55), 2, Color("3c6339"))
	_line(img, Vector2(160, 66), Vector2(175, 68), 2, Color("3c6339"))
	# the hull, heeled over with the bow dug into the ground
	_poly(img, [Vector2(25, 90), Vector2(163, 68), Vector2(165, 100), Vector2(138, 128), Vector2(73, 143), Vector2(35, 128)], WOOD)
	# plank seams along the hull, with the butt joints staggered, and two planks in a darker tone
	for seam in [[Vector2(31, 102), Vector2(162, 80)], [Vector2(35, 114), Vector2(160, 92)], [Vector2(42, 126), Vector2(148, 106)]]:
		_line(img, seam[0], seam[1], 2, WOOD_DARK)
	for joint in [Vector2(70, 97), Vector2(115, 89), Vector2(55, 110), Vector2(130, 99), Vector2(85, 118)]:
		_line(img, joint, joint + Vector2(1, 10), 2, WOOD_DARK)
	_poly(img, [Vector2(42, 126), Vector2(148, 106), Vector2(140, 120), Vector2(60, 136)], Color("9a5f33")) # the lowest strake, darker
	_line(img, Vector2(28, 93), Vector2(112, 76), 3, GOLD) # the gold stripe, bent where the hole is
	_line(img, Vector2(128, 72), Vector2(160, 70), 3, GOLD)
	# windows: the left one whole with a shine, the middle one broken in, the right one small and whole
	_box(img, Rect2i(58, 122, 13, 13), GLASS)
	_line(img, Vector2(60, 132), Vector2(67, 124), 2, CREAM_LIGHT)
	_box(img, Rect2i(79, 119, 13, 13), KEEL_DARK)
	_line(img, Vector2(80, 120), Vector2(86, 127), 1, GLASS)
	_line(img, Vector2(86, 127), Vector2(91, 122), 1, GLASS)
	_line(img, Vector2(86, 127), Vector2(84, 132), 1, GLASS)
	_box(img, Rect2i(99, 114, 11, 11), GLASS)
	# the stove-in hole: splintered planks around a dark mouth, one plank end hanging loose
	_poly(img, [Vector2(113, 108), Vector2(122, 96), Vector2(126, 106), Vector2(133, 100), Vector2(138, 112), Vector2(128, 120), Vector2(131, 126), Vector2(116, 124), Vector2(110, 116)], KEEL_DARK)
	for sp in [[Vector2(113, 108), Vector2(106, 102)], [Vector2(122, 97), Vector2(120, 90)], [Vector2(136, 104), Vector2(144, 100)], [Vector2(128, 122), Vector2(134, 130)], [Vector2(116, 123), Vector2(110, 130)]]:
		_line(img, sp[0], sp[1], 2, WOOD_LIGHT)
	_poly(img, [Vector2(124, 118), Vector2(136, 124), Vector2(133, 130), Vector2(121, 124)], WOOD_LIGHT) # the hanging plank end
	_line(img, Vector2(123, 122), Vector2(134, 127), 1, WOOD_DARK)
	# the balloon, gone slack and hanging over the deck and the near side
	var cloth := [Vector2(10, 78), Vector2(25, 53), Vector2(50, 43), Vector2(70, 53), Vector2(93, 35), Vector2(123, 43), Vector2(148, 60),
		Vector2(153, 83), Vector2(135, 78), Vector2(125, 105), Vector2(108, 90), Vector2(88, 100), Vector2(68, 93), Vector2(53, 118), Vector2(43, 95), Vector2(20, 108)]
	_poly(img, cloth, CREAM)
	# the underside falls into shade: a soft band following the hem, kept inside the cloth
	for hem in [[Vector2(147, 78), Vector2(133, 74)], [Vector2(133, 74), Vector2(124, 99)], [Vector2(124, 99), Vector2(108, 85)],
			[Vector2(108, 85), Vector2(88, 95)], [Vector2(88, 95), Vector2(68, 88)], [Vector2(68, 88), Vector2(55, 111)],
			[Vector2(55, 111), Vector2(45, 91)], [Vector2(45, 91), Vector2(23, 102)], [Vector2(23, 102), Vector2(13, 76)]]:
		_line(img, hem[0], hem[1], 5, CLOTH_SHADOW)
	_poly(img, [Vector2(62, 48), Vector2(70, 53), Vector2(64, 62), Vector2(56, 54)], CLOTH_SHADOW) # the dip between the first lobes
	_poly(img, [Vector2(28, 55), Vector2(50, 48), Vector2(63, 58), Vector2(35, 68)], CREAM_LIGHT)
	_poly(img, [Vector2(90, 43), Vector2(115, 45), Vector2(108, 55), Vector2(83, 55)], CREAM_LIGHT)
	_poly(img, [Vector2(120, 48), Vector2(140, 58), Vector2(133, 66), Vector2(118, 56)], CREAM_LIGHT)
	# fold lines running with the sag, deeper in the dips
	for fold in [[Vector2(70, 55), Vector2(58, 85)], [Vector2(100, 53), Vector2(108, 85)], [Vector2(20, 80), Vector2(28, 98)], [Vector2(138, 63), Vector2(133, 75)],
			[Vector2(45, 50), Vector2(40, 78)], [Vector2(82, 44), Vector2(84, 66)], [Vector2(118, 50), Vector2(112, 72)], [Vector2(30, 62), Vector2(24, 88)]]:
		_line(img, fold[0], fold[1], 2, CREAM_SHADE)
	for dip in [[Vector2(63, 58), Vector2(56, 82)], [Vector2(95, 50), Vector2(98, 70)]]:
		_line(img, dip[0], dip[1], 2, CLOTH_DEEP)
	# the green bands, bent with the folds, their lower runs in shade
	for band in [[Vector2(33, 53), Vector2(40, 75), Vector2(33, 100)], [Vector2(125, 48), Vector2(118, 73), Vector2(123, 98)]]:
		for i in range(2):
			_line(img, band[i], band[i + 1], 9, GOLD)
			_line(img, band[i], band[i + 1], 5, GREEN)
		_line(img, band[1], band[2], 5, Color("3c6339"))
	_emblem(img, 78, 73, 18, GOLD_DARK)
	# a stitched patch on the near lobe
	_poly(img, [Vector2(24, 84), Vector2(38, 80), Vector2(40, 92), Vector2(26, 96)], Color("e2d4ba"))
	for st in [Vector2(26, 83), Vector2(32, 82), Vector2(38, 81), Vector2(39, 87), Vector2(38, 93), Vector2(32, 94), Vector2(26, 94), Vector2(25, 88)]:
		_dot(img, int(st.x), int(st.y), CLOTH_DEEP)
	# the tear: the cloth ripped open, the ribs showing inside, one flap folded back and the edge frayed
	_poly(img, [Vector2(96, 62), Vector2(110, 68), Vector2(104, 74), Vector2(112, 84), Vector2(94, 80), Vector2(90, 70)], KEEL_DARK)
	for rib in [88, 94, 100]:
		_line(img, Vector2(rib, 66 + (rib - 88) / 3), Vector2(rib + 3, 82), 2, WOOD_DARK)
	_poly(img, [Vector2(96, 62), Vector2(88, 56), Vector2(84, 64), Vector2(92, 70)], CREAM) # the flap, folded back
	_line(img, Vector2(90, 62), Vector2(96, 68), 2, CLOTH_SHADOW)
	for fr in [[Vector2(110, 68), Vector2(115, 66)], [Vector2(112, 80), Vector2(117, 82)], [Vector2(94, 80), Vector2(90, 85)], [Vector2(92, 68), Vector2(87, 65)]]:
		_line(img, fr[0], fr[1], 1, CREAM)
	_poly(img, [Vector2(10, 78), Vector2(0, 70), Vector2(13, 63), Vector2(23, 73)], GOLD) # the nose cap
	_line(img, Vector2(4, 69), Vector2(14, 65), 2, Color("f7d98a"))
	# earth thrown up where the bow went in: layered, speckled, spilling over the keel line
	_poly(img, [Vector2(10, 138), Vector2(28, 116), Vector2(50, 124), Vector2(68, 134), Vector2(88, 138), Vector2(76, 150), Vector2(24, 150)], DIRT_DARK)
	_poly(img, [Vector2(16, 136), Vector2(32, 122), Vector2(52, 128), Vector2(68, 136), Vector2(80, 140), Vector2(66, 147), Vector2(28, 147)], DIRT)
	for p in [Vector2i(25, 128), Vector2i(43, 138), Vector2i(60, 140), Vector2i(33, 140), Vector2i(52, 131), Vector2i(70, 143)]:
		img.fill_rect(Rect2i(p, Vector2i(7, 4)), DIRT_LIGHT)
	for i in range(46):
		var sx := 14 + (i * 37) % 70
		var sy := 124 + (i * 23) % 24
		_dot(img, sx, sy, DIRT_LIGHT if i % 3 else Color("2e2013"))
	# the engine with the stumps of its propeller, and the snapped blade lying apart
	_box(img, Rect2i(155, 83, 23, 25), CREAM_SHADE)
	_line(img, Vector2(156, 95), Vector2(177, 95), 1, CLOTH_DEEP)
	for rivet in [Vector2i(158, 86), Vector2i(174, 86), Vector2i(158, 104), Vector2i(174, 104)]: _dot(img, rivet.x, rivet.y, CLOTH_DEEP)
	_poly(img, [Vector2(178, 90), Vector2(185, 68), Vector2(193, 73), Vector2(188, 78), Vector2(183, 93)], BLADE)
	_poly(img, [Vector2(180, 98), Vector2(195, 108), Vector2(190, 113), Vector2(190, 108), Vector2(178, 103)], BLADE_SHADE)
	_disc(img, 178, 95, 8, GOLD_DARK)
	_disc(img, 178, 95, 6, GOLD)
	_dot(img, 176, 93, Color("f7d98a"))
	_poly(img, [Vector2(143, 140), Vector2(153, 133), Vector2(183, 143), Vector2(188, 150), Vector2(173, 150)], BLADE)
	_poly(img, [Vector2(153, 133), Vector2(183, 143), Vector2(185, 146), Vector2(158, 139)], BLADE_SHADE)
	# scattered planks with their grain, cloth scraps, a bent rib piece and brass
	for plank in [[Vector2(98, 150), Vector2(120, 143)], [Vector2(5, 118), Vector2(17, 129)], [Vector2(175, 123), Vector2(193, 128)], [Vector2(8, 33), Vector2(24, 27)]]:
		_line(img, plank[0], plank[1], 5, WOOD)
		_line(img, plank[0] + Vector2(1, 1), plank[1] + Vector2(-1, -1), 1, WOOD_DARK)
	_poly(img, [Vector2(120, 133), Vector2(136, 127), Vector2(134, 139)], CREAM)
	_line(img, Vector2(124, 132), Vector2(133, 130), 1, CREAM_SHADE)
	_poly(img, [Vector2(53, 20), Vector2(69, 25), Vector2(58, 34)], CREAM_SHADE)
	_line(img, Vector2(56, 23), Vector2(63, 28), 1, CLOTH_DEEP)
	for seg in [[Vector2(150, 152), Vector2(160, 146)], [Vector2(160, 146), Vector2(172, 145)]]:
		_line(img, seg[0], seg[1], 3, WOOD_DARK) # a piece of a rib, bent on the ground
	for p in [Vector2i(85, 153), Vector2i(163, 118), Vector2i(133, 25)]:
		img.fill_rect(Rect2i(p, Vector2i(5, 5)), GOLD)
		_dot(img, p.x + 1, p.y + 1, Color("f7d98a"))
	_outline(img)
	ground.blend_rect(img, Rect2i(0, 0, 200, 160), Vector2i.ZERO)
	return ground

# props: [hub, radius]. Four blades seen almost edge on, a third of a quarter turn further in each frame.
static func _turned(base: Image, props: Array) -> Array:
	var out: Array = []
	for frame in range(3):
		var img := base.duplicate() as Image
		for prop in props:
			var hub: Vector2 = prop[0]
			var r: float = prop[1]
			for k in range(4):
				var a := TAU * k / 4.0 + TAU / 12.0 * frame + 0.3
				var end := hub + Vector2(cos(a) * r * 0.42, sin(a) * r)
				var side := (end - hub).orthogonal().normalized() * maxf(2.0, r / 7.0)
				_poly(img, [hub, hub.lerp(end, 0.75) + side, end + side * 0.4, end - side * 0.4, hub.lerp(end, 0.75) - side], BLADE if cos(a) > 0.0 else BLADE_SHADE)
			var boss := maxi(2, int(r / 7.0))
			_disc(img, int(hub.x), int(hub.y), boss + 1, OUTLINE)
			_disc(img, int(hub.x), int(hub.y), boss, GOLD)
		img.flip_x()
		out.append(ImageTexture.create_from_image(img))
	return out

# The balloon from x0 (the pointed nose) to x1, around the line cy, `half` high above and below it.
static func _half_at(t: float, half: float) -> float:
	if t < 0.3: return half * pow(sin(t / 0.3 * PI / 2.0), 0.75)
	if t > 0.7: return half * (1.0 - 0.5 * pow((t - 0.7) / 0.3, 2.0))
	return half

static func _balloon(img: Image, x0: int, x1: int, cy: float, half: float, ribs: int) -> void:
	for x in range(x0, x1 + 1):
		var h := _half_at(float(x - x0) / (x1 - x0), half)
		var top := int(cy - h)
		var bottom := int(cy + h)
		for y in range(top, bottom + 1):
			var f := (y - cy) / maxf(h, 1.0) # -1 at the top, 1 at the bottom
			var c := CREAM_LIGHT if f < -0.45 else CREAM if f < 0.25 else CREAM_SHADE
			if f > 0.7: c = CREAM_SHADE.darkened(0.15)
			if (x - x0) % ribs == ribs / 2: c = GOLD if f < 0.25 else GOLD_DARK
			elif absf(f - 0.05) * h < 0.6: c = CREAM_SHADE
			if y == top or y == bottom or x == x1: c = OUTLINE
			_dot(img, x, y, c)

# A band round the balloon between x0 and x1 (the balloon's own span is a..b), edged in gold.
static func _band(img: Image, x0: int, x1: int, a: int, b: int, cy: float, half: float, color: Color, edge: int) -> void:
	for x in range(x0, x1 + 1):
		var h := _half_at(float(x - a) / (b - a), half)
		for y in range(int(cy - h) + 1, int(cy + h)):
			var c := color if y < cy + h * 0.3 else color.darkened(0.2)
			if x - x0 < edge or x1 - x < edge: c = GOLD
			_dot(img, x, y, c)

# The school's crest: an upright sword between two spread wings, `r` from the middle to the sword's point.
static func _emblem(img: Image, cx: int, cy: int, r: int, c := GOLD) -> void:
	var at := Vector2(cx, cy)
	for side in [-1.0, 1.0]:
		# one wing: up and out to its tip, then three feather points stepping back down to the root
		var wing := PackedVector2Array()
		for p in [Vector2(0.14, -0.1), Vector2(0.55, -0.3), Vector2(1.0, -0.85), Vector2(0.92, -0.25), Vector2(0.68, -0.14), Vector2(0.82, 0.12), Vector2(0.52, 0.12), Vector2(0.6, 0.42), Vector2(0.14, 0.4)]:
			wing.append(at + p * Vector2(side * r, r))
		for y in range(cy - r, cy + r + 1):
			for x in range(cx - r, cx + r + 1):
				if Geometry2D.is_point_in_polygon(Vector2(x, y), wing): _dot(img, x, y, c)
	_line(img, at + Vector2(0, -r), at + Vector2(0, r), maxi(1, r / 7), c)
	_line(img, at + Vector2(-r * 0.22, -r * 0.55), at + Vector2(r * 0.22, -r * 0.55), maxi(1, r / 8), c)

# Windows of fixed pixel size, evenly along a row.
static func _windows(img: Image, x0: int, x1: int, y: int, size: Vector2i, step: int) -> void:
	for x in range(x0, x1 - size.x + 1, step):
		_box(img, Rect2i(x, y, size.x, size.y), GLASS)

# A storey: cream wall, a blue roof with a gold eave, a row of windows (or more where it is tall).
static func _storey(img: Image, r: Rect2i) -> void:
	_box(img, r, CREAM)
	_box(img, Rect2i(r.position.x - 3, r.position.y - 2, r.size.x + 6, 5), BLUE)
	img.fill_rect(Rect2i(r.position.x - 3, r.position.y + 2, r.size.x + 6, 1), GOLD)
	for y in range(r.position.y + 5, r.end.y - 7, 12): _windows(img, r.position.x + 4, r.end.x - 3, y, Vector2i(5, 7), 8)

static func _paint_large(w: int, h: int) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var s := Vector2(w, h)
	var at := func(u: float, v: float) -> Vector2: return Vector2(u, v) * s
	var rect := func(u0: float, v0: float, u1: float, v1: float) -> Rect2i:
		return Rect2i(int(u0 * w), int(v0 * h), int((u1 - u0) * w), int((v1 - v0) * h))
	# tail fin with the crest
	_poly(img, [at.call(0.79, 0.4), at.call(0.875, 0.08), at.call(0.985, 0.08), at.call(0.96, 0.4)], GOLD)
	_poly(img, [at.call(0.815, 0.38), at.call(0.883, 0.105), at.call(0.965, 0.105), at.call(0.942, 0.38)], BLUE)
	_emblem(img, int(w * 0.9), int(h * 0.215), h / 16)
	# the balloon, its gold nose and the blue band
	var a := int(w * 0.035)
	var b := int(w * 0.85)
	var cy := h * 0.50
	var half := h * 0.19
	_balloon(img, a, b, cy, half, maxi(20, w / 12))
	_poly(img, [at.call(0.004, 0.5), at.call(0.1, 0.405), at.call(0.075, 0.5), at.call(0.1, 0.595)], GOLD)
	_band(img, int(w * 0.31), int(w * 0.48), a, b, cy, half, BLUE, maxi(3, w / 130))
	_emblem(img, int(w * 0.395), int(h * 0.515), int(h * 0.115))
	# the two engines aft and the beams that carry them
	for v in [0.49, 0.78]:
		_box(img, rect.call(0.80, v - 0.065, 0.905, v + 0.065), CREAM_SHADE)
		img.fill_rect(rect.call(0.805, v - 0.05, 0.9, v - 0.02), CREAM_LIGHT)
		for u in [0.815, 0.85, 0.885]: _box(img, rect.call(u, v - 0.072, u + 0.014, v + 0.072), GOLD)
		_box(img, rect.call(0.905, v - 0.025, 0.945, v + 0.025), GOLD_DARK)
	# the castle aft, storey on storey, and its spire
	_line(img, at.call(0.70, 0.17), at.call(0.70, 0.035), 3, GOLD)
	_disc(img, int(w * 0.70), int(h * 0.075), maxi(2, h / 90), GOLD)
	for tier in [[0.675, 0.14, 0.725, 0.2], [0.645, 0.2, 0.755, 0.27], [0.615, 0.27, 0.79, 0.35], [0.585, 0.35, 0.82, 0.45], [0.555, 0.45, 0.835, 0.56]]:
		_storey(img, rect.call(tier[0], tier[1], tier[2], tier[3]))
	# the hull under the balloon: a pale upper deck, a wooden band, the dark lower decks
	var keel := int(h * 0.923)
	var shape := [at.call(0.025, 0.655), at.call(0.855, 0.655), at.call(0.85, 0.76), at.call(0.77, 0.865), Vector2(w * 0.68, keel), Vector2(w * 0.28, keel), at.call(0.19, 0.865), at.call(0.11, 0.78)]
	_poly(img, shape, KEEL)
	_poly(img, [at.call(0.025, 0.655), at.call(0.855, 0.655), at.call(0.853, 0.755), at.call(0.095, 0.755)], WOOD)
	for v in [0.66, 0.748]:
		_line(img, at.call(0.035 if v < 0.7 else 0.095, v), at.call(0.85, v), 4, GOLD)
	for v in [0.84, 0.885]:
		_line(img, at.call(0.2, v), at.call(0.74, v), 2, KEEL_DARK)
	_windows(img, int(w * 0.12), int(w * 0.79), int(h * 0.685), Vector2i(6, 8), 10)
	# deck houses standing on the hull, in front of the balloon's belly
	for house in [[0.2, 0.6, 0.31], [0.31, 0.62, 0.5], [0.52, 0.575, 0.7]]:
		_storey(img, rect.call(house[0], house[1], house[2], 0.66))
		for u in [house[0] + 0.01, house[2] - 0.025]:
			_poly(img, [at.call(u - 0.004, house[1] - 0.008), at.call(u + 0.008, house[1] - 0.045), at.call(u + 0.02, house[1] - 0.008)], BLUE)
	# rails along the upper deck
	for x in range(int(w * 0.04), int(w * 0.84), 6): img.fill_rect(Rect2i(x, int(h * 0.655) - 5, 1, 5), GOLD_DARK)
	img.fill_rect(rect.call(0.04, 0.655, 0.84, 0.658).grow_individual(0, 6, 0, -1), GOLD)
	# galleries slung on the hull's side, and the pods under it
	for g in [[0.19, 0.775, 0.4, 0.855], [0.58, 0.775, 0.76, 0.855]]:
		var box: Rect2i = rect.call(g[0], g[1], g[2], g[3])
		_box(img, box, CREAM)
		img.fill_rect(Rect2i(box.position.x, box.position.y, box.size.x, 3), GOLD)
		img.fill_rect(Rect2i(box.position.x, box.end.y - 4, box.size.x, 3), GOLD)
		_windows(img, box.position.x + 5, box.end.x - 4, box.position.y + (box.size.y - 9) / 2, Vector2i(6, 9), 10)
	_windows(img, int(w * 0.23), int(w * 0.42), int(h * 0.878), Vector2i(4, 5), 14)
	_windows(img, int(w * 0.58), int(w * 0.7), int(h * 0.878), Vector2i(4, 5), 14)
	# the boarding door, a little taller than a person. Sized as a share of the picture: drawn at the port
	# (1,500 wide) it is 34x47, but the flight scene paints the same ship at 220 wide, where fixed pixels
	# swelled the door to a third of the hull.
	var door_x := w / 2
	var dw := maxi(5, int(w * 0.0227))
	var dh := maxi(6, int(h * 0.0512))
	var frame := maxi(1, int(w * 0.0027))
	_box(img, Rect2i(door_x - dw / 2, keel - dh + 1, dw, dh), GOLD)
	_box(img, Rect2i(door_x - dw / 2 + frame, keel - dh + 1 + frame, dw - frame * 2, dh - frame), Color("3a2620"))
	_outline(img)
	return img

static func _paint_small(w: int, h: int) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var s := Vector2(w, h)
	var at := func(u: float, v: float) -> Vector2: return Vector2(u, v) * s
	# tail fins above and below
	for fin in [[0.34, 0.03, 0.06], [0.42, 0.74, 0.71]]:
		var root: float = fin[0]
		_poly(img, [at.call(0.73, root), at.call(0.82, fin[1]), at.call(0.95, fin[1]), at.call(0.89, root)], GOLD)
		_poly(img, [at.call(0.77, root), at.call(0.83, fin[2]), at.call(0.92, fin[2]), at.call(0.87, root)], GREEN)
	# the balloon with two pairs of green bands and the crest between them
	var a := int(w * 0.045)
	var b := int(w * 0.82)
	var cy := h * 0.36
	var half := h * 0.29
	_balloon(img, a, b, cy, half, w * 2) # too small for ribs
	for u in [0.2, 0.29, 0.57, 0.66]: _band(img, int(w * u), int(w * u) + maxi(3, w / 28), a, b, cy, half, GREEN, 1)
	_emblem(img, int(w * 0.45), int(cy), int(h * 0.17), GOLD_DARK)
	_poly(img, [at.call(0.0, 0.36), at.call(0.1, 0.27), at.call(0.08, 0.36), at.call(0.1, 0.45)], GOLD)
	# the engine
	_box(img, Rect2i(int(w * 0.8), int(cy) - 6, int(w * 0.09), 13), CREAM_SHADE)
	_box(img, Rect2i(int(w * 0.83), int(cy) - 7, 3, 15), GOLD)
	_box(img, Rect2i(int(w * 0.885), int(cy) - 2, int(w * 0.05), 5), GOLD_DARK)
	# the little hull on two struts
	for u in [0.28, 0.62]: _line(img, at.call(u, 0.6), at.call(u, 0.72), 2, WOOD_DARK)
	_poly(img, [at.call(0.16, 0.7), at.call(0.75, 0.7), at.call(0.68, 0.86), at.call(0.58, 0.92), at.call(0.32, 0.92), at.call(0.24, 0.85)], WOOD)
	img.fill_rect(Rect2i(int(w * 0.17), int(h * 0.7), int(w * 0.57), 2), GOLD)
	_windows(img, int(w * 0.26), int(w * 0.44), int(h * 0.76), Vector2i(4, 5), 6)
	_box(img, Rect2i(int(w * 0.47), int(h * 0.64), int(w * 0.2), int(h * 0.19)), CREAM)
	_windows(img, int(w * 0.485), int(w * 0.665), int(h * 0.67), Vector2i(5, 7), 6)
	_box(img, Rect2i(int(w * 0.36), int(h * 0.9), int(w * 0.2), h - int(h * 0.9)), KEEL)
	_outline(img)
	return img

# A filled polygon with a dark rim.
static func _poly(img: Image, points: Array, c: Color) -> void:
	var shape := PackedVector2Array(points)
	var box := Rect2(shape[0], Vector2.ZERO)
	for p in shape: box = box.expand(p)
	for y in range(int(box.position.y), int(box.end.y) + 1):
		for x in range(int(box.position.x), int(box.end.x) + 1):
			if Geometry2D.is_point_in_polygon(Vector2(x, y), shape): _dot(img, x, y, c)
	for i in range(shape.size()): _line(img, shape[i], shape[(i + 1) % shape.size()], 1, OUTLINE)

static func _line(img: Image, from: Vector2, to: Vector2, thick: int, c: Color) -> void:
	var steps := int(maxf(absf(to.x - from.x), absf(to.y - from.y))) + 1
	for i in range(steps + 1):
		var p := from.lerp(to, float(i) / steps)
		for dx in range(thick):
			for dy in range(thick): _dot(img, int(p.x) - thick / 2 + dx, int(p.y) - thick / 2 + dy, c)

static func _dot(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height(): img.set_pixel(x, y, c)

static func _box(img: Image, r: Rect2i, fill: Color) -> void:
	img.fill_rect(r, OUTLINE)
	img.fill_rect(r.grow(-1), fill)

static func _disc(img: Image, cx: int, cy: int, r: int, c: Color) -> void:
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			if x * x + y * y <= r * r + r / 2: _dot(img, cx + x, cy + y, c)

static func _outline(img: Image) -> void:
	var src := img.duplicate() as Image
	for y in range(img.get_height()):
		for x in range(img.get_width()):
			if src.get_pixel(x, y).a > 0.0: continue
			for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var n: Vector2i = Vector2i(x, y) + d
				if n.x >= 0 and n.y >= 0 and n.x < img.get_width() and n.y < img.get_height() and src.get_pixel(n.x, n.y).a > 0.0:
					img.set_pixel(x, y, OUTLINE)
					break
