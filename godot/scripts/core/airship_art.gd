extends RefCounted
# Slice 3.44: the school's airships as code-painted pixel art, seen from the side and a little from above: a wooden
# hull with white rails, masts with flat propellers on top and a small one at the stern (bow to the right).
# frames() returns three pictures with the propellers turned; the hull's lowest row is the picture's last.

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
	# windows along the side, then (large ships) a lower row of dark ports
	var row_y := deck_y + deck_h + maxi(5, int(hull_h * 0.16))
	for x in range(int(w * 0.14), int(w * 0.8), 14):
		_box(img, Rect2i(x, row_y, 6, 6), GOLD)
	if h > 100:
		for x in range(int(w * 0.18), int(w * 0.72), 20):
			_disc(img, x, row_y + 22, 4, OUTLINE)
			_disc(img, x, row_y + 22, 2, GLASS)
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
