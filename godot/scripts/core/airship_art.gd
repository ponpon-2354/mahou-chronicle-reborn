extends RefCounted
# Slice 3.44: the school's airships as code-painted pixel art, seen from the side and a little from above: a wooden
# hull with white rails, masts with flat propellers on top and a small one at the stern (bow to the right).
# frames() returns three pictures with the propellers turned; the hull's lowest row is the picture's last.
# Slice 3.50: large_frames() is the great ship for a thousand people (airship-design-ref.jpg): a wooden sailing hull
# many times a person's height, tall masts with flat propellers, rigging, and propellers hung under the keel.

const OUTLINE := Color("231c26")
const DECK := Color("c98f55")
const DECK_LINE := Color("a8713f")
const RAIL := Color("ece7dc")
const RAIL_SHADE := Color("a9a5b4")
const WOOD := Color("8d5430")
const WOOD_LIGHT := Color("a96a3c")
const WOOD_DARK := Color("643a27")
const GLASS := Color("8fd0f0")
const GOLD := Color("e8b94c")

static var _cache: Dictionary = {}

static func frames(width: int, height: int, masts: int) -> Array:
	var key := "%d_%d_%d" % [width, height, masts]
	if not _cache.has(key):
		var out: Array = []
		for k in range(3): out.append(ImageTexture.create_from_image(_paint(width, height, masts, k)))
		_cache[key] = out
	return _cache[key]

static func _paint(w: int, h: int, masts: int, frame: int) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var deck_y := int(h * 0.45) # the deck's far rail; the propellers live above it
	var deck_h := maxi(8, int(h * 0.14))
	var hull_h := h - deck_y - 1
	var blade := int(w * (0.36 / masts))
	# ---- hull, column by column: a raised stern on the left, a rising pointed bow on the right ----
	for x in range(2, w - 1):
		var t := float(x) / float(w - 1)
		var top := deck_y
		if t < 0.17: top = deck_y - int(h * 0.09)
		elif t > 0.84: top = deck_y - int((t - 0.84) / 0.16 * h * 0.12)
		var bottom := h - 2
		if t < 0.14: bottom -= int(pow((0.14 - t) / 0.14, 2.0) * hull_h * 0.45)
		elif t > 0.68: bottom -= int(pow((t - 0.68) / 0.32, 1.7) * hull_h * 0.72)
		var side := top + deck_h
		for y in range(top, bottom + 1):
			var c := WOOD
			if y < top + 2: c = RAIL
			elif y < side: c = DECK_LINE if (x % 9 == 0 or (y - top) % 4 == 0) else DECK
			elif y < side + 3: c = RAIL if y < side + 2 else RAIL_SHADE
			elif y > bottom - 3: c = RAIL_SHADE
			else:
				var plank := (y - side) % 6
				c = WOOD_DARK if plank == 5 or (x + (y - side) / 6 * 13) % 23 == 0 else WOOD_LIGHT if plank == 0 else WOOD
				if y > bottom - hull_h * 0.2: c = c.darkened(0.18)
			img.set_pixel(x, y, c)
		# posts of the near rail
		if x % 7 == 0: img.fill_rect(Rect2i(x, side - 3, 2, 3), RAIL)
		img.set_pixel(x, side - 4, RAIL_SHADE)
	# deck houses
	for part in [[0.04, 0.1], [0.43, 0.13]]:
		var box := Rect2i(int(w * float(part[0])), deck_y - int(h * 0.13), int(w * float(part[1])), int(h * 0.17))
		_box(img, box, WOOD_LIGHT)
		img.fill_rect(Rect2i(box.position.x - 1, box.position.y - 2, box.size.x + 2, 3), RAIL)
		for x in range(box.position.x + 3, box.end.x - 4, 8): _box(img, Rect2i(x, box.position.y + 4, 5, 5), GLASS)
	# windows along the side
	var row_y := deck_y + deck_h + maxi(5, int(hull_h * 0.16))
	for x in range(int(w * 0.14), int(w * 0.8), 14):
		_box(img, Rect2i(x, row_y, 6, 6), GOLD)
	# the school's emblem near the bow
	var r := maxi(5, h / 14)
	var emblem := Vector2i(int(w * 0.83), deck_y + deck_h + r + 2)
	_disc(img, emblem.x, emblem.y, r, OUTLINE)
	_disc(img, emblem.x, emblem.y, r - 1, RAIL)
	_disc(img, emblem.x, emblem.y, r / 2, Color("3c5fb0"))
	_outline(img)
	# ---- masts and propellers ----
	var hubs: Array = [0.27, 0.72] if masts == 2 else [0.2, 0.5, 0.78]
	for i in range(masts):
		var x := int(w * float(hubs[i]))
		var hub_y := int(h * 0.13) + 2
		_box(img, Rect2i(x - 3, hub_y, 6, deck_y - hub_y + 4), WOOD_DARK)
		_box(img, Rect2i(x - 5, deck_y - 4, 10, 8), WOOD)
		# four flat blades, a third of a quarter turn further in each frame
		for k in range(4):
			var a := TAU * k / 4.0 + TAU / 12.0 * frame + 0.25 + i * 0.4
			var tip := Vector2(x + cos(a) * blade, hub_y + sin(a) * blade * 0.3)
			_blade(img, Vector2(x, hub_y), tip, maxf(2.0, h / 40.0))
		_disc(img, x, hub_y, maxi(3, h / 28), OUTLINE)
		_disc(img, x, hub_y, maxi(2, h / 28 - 1), GOLD)
	# stern propeller
	var s := maxi(6, h / 9)
	var at := Vector2(s * 0.5 + 1, deck_y + hull_h * 0.45)
	for k in range(2):
		var a := PI * k + PI / 3.0 * frame + 0.4
		_blade(img, at, at + Vector2(cos(a) * s * 0.35, sin(a) * s), 2.0)
	_disc(img, int(at.x), int(at.y), 3, OUTLINE)
	return img

# ---- the great ship (slice 3.50) ----
# Everything is placed by fractions of the picture; windows, planks and rails keep their pixel size, so the ship reads
# as huge.
const ROPE := Color("4a3a30")
const BLADE := Color("c9c6cc")
const MASTS := [[0.12, 0.13, 0.13], [0.33, 0.035, 0.17], [0.65, 0.085, 0.15], [0.8, 0.19, 0.11]] # x, hub y, blade
const UNDER := [0.2, 0.74]

static func large_frames(width: int, height: int) -> Array:
	var key := "large_%d_%d" % [width, height]
	if not _cache.has(key):
		var base := _paint_large(width, height)
		var out: Array = []
		for k in range(3):
			var img := base.duplicate() as Image
			_large_props(img, k)
			out.append(ImageTexture.create_from_image(img))
		_cache[key] = out
	return _cache[key]

# The hull's upper and lower edge in column x.
static func _hull(w: int, h: int, x: int) -> Vector2i:
	var t := clampf((x - w * 0.02) / (w * 0.86), 0.0, 1.0)
	var top := h * 0.434 + sin(t * PI) * h * 0.012
	if t < 0.2: top = h * 0.31
	elif t < 0.23: top = lerpf(h * 0.31, top, (t - 0.2) / 0.03)
	elif t > 0.8: top = lerpf(top, h * 0.36, minf((t - 0.8) / 0.04, 1.0))
	var bottom := h * 0.923
	if t < 0.18: bottom -= pow((0.18 - t) / 0.18, 2.0) * h * 0.22
	elif t > 0.66: bottom -= pow((t - 0.66) / 0.34, 2.2) * h * 0.47
	return Vector2i(int(top), int(bottom))

static func _paint_large(w: int, h: int) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var deck := int(h * 0.434)
	# bowsprit and its stays, behind the hull
	var tip := Vector2(w - 3, h * 0.24)
	_line(img, Vector2(w * 0.83, h * 0.43), tip, 7, OUTLINE)
	_line(img, Vector2(w * 0.83, h * 0.43), tip, 4, WOOD_LIGHT)
	_line(img, tip, Vector2(w * 0.855, h * 0.55), 1, ROPE)
	# masts, their yards and the rigging (the deck houses and hull cover the lower ends)
	for i in range(MASTS.size()):
		var x := int(w * float(MASTS[i][0]))
		var hub := int(h * float(MASTS[i][1]))
		var arm := int(w * float(MASTS[i][2]) * 0.5)
		for yard in [0.35, 0.68]:
			var y := int(lerpf(hub, deck, yard))
			var half := int(arm * (0.5 + yard * 0.5))
			_line(img, Vector2(x - half, y), Vector2(x + half, y), 3, WOOD_DARK)
			_line(img, Vector2(x - half, y), Vector2(x, y - h * 0.09), 1, ROPE)
			_line(img, Vector2(x + half, y), Vector2(x, y - h * 0.09), 1, ROPE)
			_line(img, Vector2(x - half, y), Vector2(x - half - arm * 0.3, deck), 1, ROPE)
			_line(img, Vector2(x + half, y), Vector2(x + half + arm * 0.3, deck), 1, ROPE)
		img.fill_rect(Rect2i(x - 6, hub, 12, deck - hub + 8), OUTLINE)
		img.fill_rect(Rect2i(x - 5, hub, 10, deck - hub + 8), WOOD)
		img.fill_rect(Rect2i(x - 3, hub, 3, deck - hub + 8), WOOD_LIGHT)
		for y in range(hub + 18, deck, 22): img.fill_rect(Rect2i(x - 6, y, 12, 3), GOLD)
	_line(img, Vector2(w * 0.65, h * 0.085), tip, 1, ROPE)
	_line(img, Vector2(w * 0.8, h * 0.19), tip, 1, ROPE)
	for i in range(MASTS.size() - 1):
		_line(img, Vector2(w * float(MASTS[i][0]), h * float(MASTS[i][1]) + 10), Vector2(w * float(MASTS[i + 1][0]), h * float(MASTS[i + 1][1]) + 10), 1, ROPE)
	# the tall deck house amidships and a cabin on the stern castle
	for house in [[0.42, 0.14, 0.29, deck + 8], [0.455, 0.07, 0.235, int(h * 0.29) + 2], [0.045, 0.11, 0.24, int(h * 0.31) + 4]]:
		var box := Rect2i(int(w * float(house[0])), int(h * float(house[2])), int(w * float(house[1])), 0)
		box.size.y = int(house[3]) - box.position.y
		_box(img, box, WOOD_LIGHT)
		for x in range(box.position.x + 5, box.end.x - 3, 10): img.fill_rect(Rect2i(x, box.position.y + 1, 2, box.size.y - 2), WOOD_DARK)
		for y in range(box.position.y + 8, box.end.y - 10, 16):
			for x in range(box.position.x + 7, box.end.x - 9, 10): _box(img, Rect2i(x, y, 6, 8), GOLD)
		_box(img, Rect2i(box.position.x - 4, box.position.y - 5, box.size.x + 8, 7), RAIL)
	# the hull, column by column
	for x in range(int(w * 0.02), int(w * 0.88) + 1):
		var e := _hull(w, h, x)
		var tall := float(e.y - e.x)
		for y in range(e.x, e.y + 1):
			var c := WOOD
			var down := y - deck
			if posmod(down, 7) == 0: c = WOOD_DARK
			elif posmod(down, 7) == 1: c = WOOD_LIGHT
			elif (x + posmod(down / 7, 5) * 17) % 41 == 0: c = WOOD_DARK
			var f := (y - e.x) / tall
			if y < e.x + 3: c = RAIL
			elif y < e.x + 11: c = DECK_LINE if y > e.x + 8 else DECK
			elif absf(f - 0.31) * tall < 3.5 or absf(f - 0.74) * tall < 3.5: c = WOOD_DARK
			elif absf(f - 0.31) * tall < 5.0 or absf(f - 0.74) * tall < 5.0: c = GOLD
			elif y > e.y - 5: c = GOLD if y < e.y - 3 else WOOD_DARK
			if f > 0.76: c = c.darkened(0.22)
			elif f > 0.52: c = c.darkened(0.08)
			img.set_pixel(x, y, c)
		# the railing standing on the deck edge
		img.fill_rect(Rect2i(x, e.x - 8, 1, 2), RAIL)
		if x % 6 == 0: img.fill_rect(Rect2i(x, e.x - 6, 2, 6), RAIL_SHADE)
	# deck upon deck of windows: hundreds of them
	var door_x := w / 2
	for row in [[0.17, 5, 7, 13], [0.45, 5, 7, 13], [0.6, 4, 4, 16]]:
		for x in range(int(w * 0.05), int(w * 0.84), int(row[3])):
			var e := _hull(w, h, x + 2)
			var y := e.x + int((e.y - e.x) * float(row[0]))
			if absi(x - door_x) < 22 and float(row[0]) > 0.4: continue
			if x > w * 0.76 and float(row[0]) > 0.3: continue
			_box(img, Rect2i(x, y, int(row[1]) + 1, int(row[2]) + 1), GOLD if float(row[0]) < 0.5 else GLASS)
	# the stern gallery
	for k in range(3):
		var y := int(h * (0.36 + k * 0.085))
		img.fill_rect(Rect2i(int(w * 0.022), y + 15, int(w * 0.1), 4), RAIL)
		for x in range(int(w * 0.03), int(w * 0.11), 13): _box(img, Rect2i(x, y, 9, 14), GLASS)
	# the school's emblem near the bow
	var emblem := Vector2i(int(w * 0.81), int(h * 0.485))
	var r := h / 22
	_disc(img, emblem.x, emblem.y, r, OUTLINE)
	_disc(img, emblem.x, emblem.y, r - 2, GOLD)
	_disc(img, emblem.x, emblem.y, r - 4, RAIL)
	_disc(img, emblem.x, emblem.y, r / 2, Color("3c5fb0"))
	# the boarding door, a little taller than a person
	var floor_y := _hull(w, h, door_x).y
	_box(img, Rect2i(door_x - 17, floor_y - 46, 34, 46), GOLD)
	_box(img, Rect2i(door_x - 13, floor_y - 42, 26, 42), Color("3a2620"))
	# shafts of the propellers under the keel
	for u in UNDER:
		var x := int(w * float(u))
		var from := _hull(w, h, x).y - 2
		_box(img, Rect2i(x - 12, from, 24, 7), WOOD_DARK)
		_box(img, Rect2i(x - 4, from + 5, 9, int(h * 0.968) - from - 5), WOOD_LIGHT)
	_outline(img)
	return img

# Flat four-bladed propellers on the masts and under the keel, a third of a quarter turn on in each frame.
static func _large_props(img: Image, frame: int) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var props: Array = []
	for m in MASTS: props.append([Vector2(w * float(m[0]), maxf(h * float(m[1]), 12.0)), w * float(m[2]), 0.18])
	for u in UNDER: props.append([Vector2(w * float(u), h * 0.962), w * 0.075, 0.2])
	for i in range(props.size()):
		var hub: Vector2 = props[i][0]
		var blade: float = props[i][1]
		for k in range(4):
			var a := TAU * k / 4.0 + TAU / 12.0 * frame + 0.25 + i * 0.4
			var end := hub + Vector2(cos(a) * blade, sin(a) * minf(blade * float(props[i][2]), h * 0.03))
			var side := Vector2(0, maxf(2.0, blade / 18.0))
			_line(img, hub, hub.lerp(end, 0.25), 3, OUTLINE)
			var shape := PackedVector2Array([hub.lerp(end, 0.2), end - side, end + side])
			_triangle(img, shape, BLADE if sin(a) > 0.0 else RAIL_SHADE)
			for n in range(3): _line(img, shape[n], shape[(n + 1) % 3], 1, OUTLINE)
		_disc(img, int(hub.x), int(hub.y), 7, OUTLINE)
		_disc(img, int(hub.x), int(hub.y), 5, GOLD)

static func _line(img: Image, from: Vector2, to: Vector2, thick: int, c: Color) -> void:
	var steps := int(maxf(absf(to.x - from.x), absf(to.y - from.y))) + 1
	for i in range(steps + 1):
		var p := from.lerp(to, float(i) / steps)
		for dx in range(thick):
			for dy in range(thick): _dot(img, int(p.x) - thick / 2 + dx, int(p.y) - thick / 2 + dy, c)

static func _triangle(img: Image, points: PackedVector2Array, c: Color) -> void:
	var box := Rect2(points[0], Vector2.ZERO).expand(points[1]).expand(points[2])
	for y in range(int(box.position.y), int(box.end.y) + 1):
		for x in range(int(box.position.x), int(box.end.x) + 1):
			if Geometry2D.is_point_in_polygon(Vector2(x, y), points): _dot(img, x, y, c)

static func _dot(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height(): img.set_pixel(x, y, c)

static func _box(img: Image, r: Rect2i, fill: Color) -> void:
	img.fill_rect(r, OUTLINE)
	img.fill_rect(r.grow(-1), fill)

static func _disc(img: Image, cx: int, cy: int, r: int, c: Color) -> void:
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			if x * x + y * y <= r * r + r / 2: _dot(img, cx + x, cy + y, c)

# A blade widening toward its tip: dark rim first, pale face over it.
static func _blade(img: Image, from: Vector2, to: Vector2, thick: float) -> void:
	var steps := int(from.distance_to(to)) + 1
	for pass_no in range(2):
		for i in range(steps + 1):
			var t := float(i) / steps
			var p := from.lerp(to, t)
			var r := int(round(lerpf(1.0, thick, t))) - pass_no
			_disc(img, int(p.x), int(p.y), maxi(r, 0) + (1 if pass_no == 0 else 0), OUTLINE if pass_no == 0 else RAIL)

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
