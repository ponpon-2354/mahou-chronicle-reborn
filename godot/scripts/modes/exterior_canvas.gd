extends RefCounted
# Slice 3.15: painter for outdoor and dungeon areas. Layers from the back:
#   ground  (one image: terrain, buildings, wall faces)
#   water   (one sprite per body of water, 3 frames)
#   deco    (one image: shadows, flat decals, bridges)
#   objects (y-sorted sprites sharing the map's y-sort with the characters)
# It only draws. Solids, doors and places come from field_map.gd and are never touched here.

const Art = preload("res://scripts/core/exterior_art.gd")
const TILE := 16
const BACK_Y := 100000.0 # flat layers sort far behind every character
const SHADOW := Color(16.0/255.0, 24.0/255.0, 58.0/255.0, 88.0/255.0)

class Animator extends Node:
	const STEP := 0.22
	var entries: Array = [] # [Sprite2D, [Texture2D x3]]
	var clock := 0.0
	var frame := 0
	func _process(delta: float) -> void:
		clock += delta
		if clock < STEP: return
		clock = 0.0
		frame = (frame + 1) % 3
		for e in entries:
			if is_instance_valid(e[0]): e[0].texture = e[1][frame]

var map: Node2D
var cols: int
var rows: int
var ground: Image
var deco: Image
var shade_img: Image
var animator: Animator
var _water_count := 0

func _init(field: Node2D, size: Vector2i) -> void:
	map = field
	cols = size.x
	rows = size.y
	ground = _blank(cols * TILE, rows * TILE)
	deco = _blank(cols * TILE, rows * TILE)
	shade_img = _blank(cols * TILE, rows * TILE)
	animator = Animator.new()
	animator.name = "ExteriorAnimator"
	map.add_child(animator)

static func _blank(w: int, h: int) -> Image:
	return Image.create(w, h, false, Image.FORMAT_RGBA8)

# ---- cell masks (Dictionary Vector2i -> true) ----
static func rects(list: Array) -> Dictionary:
	var mask := {}
	for r: Rect2i in list:
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x): mask[Vector2i(x, y)] = true
	return mask

func everywhere() -> Dictionary:
	return rects([Rect2i(0, 0, cols, rows)])

func inside(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < cols and c.y < rows

# A 64x64 ground / water / wall-top part repeated over the cells.
func fill(name: String, mask: Dictionary, dst: Image = null, origin := Vector2i.ZERO) -> void:
	var img := Art.image(name)
	var target := ground if dst == null else dst
	for c: Vector2i in mask:
		if not inside(c): continue
		var src := Rect2i(posmod(c.x * TILE, img.get_width()), posmod(c.y * TILE, img.get_height()), TILE, TILE)
		target.blend_rect(img, src, c * TILE - origin)

# Terrain edges from a 13-piece 80x48 part, built from 8x8 quarters (same rule as src/terrain.py
# compose()): a quarter whose vertical and horizontal neighbours match but whose diagonal does not is
# an inner corner (right 2x2), anything else comes from the left 3x3. Off-map cells copy the nearest
# map cell, so terrain runs off the edge. Fully surrounded cells use `inner` to hide the 16px repeat.
func terrain(name: String, mask: Dictionary, inner := "", dst: Image = null, origin := Vector2i.ZERO) -> void:
	var sheet := Art.image(name)
	var target := ground if dst == null else dst
	var has := func(x: int, y: int) -> bool: return mask.has(Vector2i(clampi(x, 0, cols - 1), clampi(y, 0, rows - 1)))
	var surrounded := {}
	for c: Vector2i in mask:
		if not inside(c): continue
		var all := true
		for qy in [0, 1]:
			for qx in [0, 1]:
				var dx := -1 if qx == 0 else 1
				var dy := -1 if qy == 0 else 1
				var v: bool = has.call(c.x, c.y + dy)
				var h: bool = has.call(c.x + dx, c.y)
				var d: bool = has.call(c.x + dx, c.y + dy)
				var piece: Vector2i
				if v and h and not d: piece = Vector2i(48 + (0 if dx < 0 else 16), 0 if dy < 0 else 16)
				else: piece = Vector2i(16 if h else (0 if dx < 0 else 32), 16 if v else (0 if dy < 0 else 32))
				if not (v and h and d): all = false
				target.blend_rect(sheet, Rect2i(piece + Vector2i(qx, qy) * 8, Vector2i(8, 8)), c * TILE - origin + Vector2i(qx, qy) * 8)
		if all: surrounded[c] = true
	if inner != "": fill(inner, surrounded, target, origin)

# Animated water with its shore. shore / surface are part names without " コマn".
func water(shore: String, surface: String, mask: Dictionary) -> void:
	if mask.is_empty(): return
	var low := Vector2i(cols, rows)
	var high := Vector2i.ZERO
	for c: Vector2i in mask:
		low = low.min(c)
		high = high.max(c + Vector2i.ONE)
	var textures: Array = []
	for k in [1, 2, 3]:
		var img := _blank((high.x - low.x) * TILE, (high.y - low.y) * TILE)
		terrain("%s コマ%d" % [shore, k], mask, "%s コマ%d" % [surface, k], img, low * TILE)
		textures.append(ImageTexture.create_from_image(img))
	_water_count += 1
	var sprite := _layer(textures[0], Vector2(low * TILE), -BACK_Y + 1.0, "ExteriorWater%d" % _water_count)
	animator.entries.append([sprite, textures])

# ---- flat painting (pixel coordinates) ----
func stamp(img: Image, x: int, y: int, dst: Image = null) -> void:
	(ground if dst == null else dst).blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(x, y))

func part(name: String, x: int, y: int, dst: Image = null) -> void:
	stamp(Art.image(name), x, y, dst)

# Flat decal: trimmed art, bottom centre at (cx, bottom).
func decal(name: String, cx: int, bottom: int, dst: Image = null) -> void:
	var img := Art.trimmed(name)
	stamp(img, cx - img.get_width() / 2, bottom - img.get_height(), deco if dst == null else dst)

# A part repeated sideways between x0 and x1; keep_h > 0 uses only the bottom (or top) keep_h rows.
func run(name: String, x0: int, x1: int, y: int, keep_h := 0, from_top := false, dst: Image = null) -> void:
	var img := Art.image(name)
	var h := img.get_height() if keep_h <= 0 else mini(keep_h, img.get_height())
	var src_y := 0 if from_top else img.get_height() - h
	var x := x0
	while x < x1:
		(ground if dst == null else dst).blend_rect(img, Rect2i(0, src_y, mini(img.get_width(), x1 - x), h), Vector2i(x, y))
		x += img.get_width()

func rect(x: int, y: int, w: int, h: int, color: Color, dst: Image = null) -> void:
	var target := ground if dst == null else dst
	var patch := _blank(maxi(w, 1), maxi(h, 1))
	patch.fill(color)
	target.blend_rect(patch, Rect2i(0, 0, w, h), Vector2i(x, y))

# Soft ellipse under an object. Overlaps do not darken twice.
func shadow(cx: int, cy: int, w: int, h: int) -> void:
	for y in range(cy - h / 2, cy + h / 2 + 1):
		var t := (float(y - cy) + 0.5) / (float(h) / 2.0)
		if absf(t) >= 1.0: continue
		var half := int(sqrt(1.0 - t * t) * w / 2.0)
		shade_img.fill_rect(Rect2i(cx - half, y, half * 2, 1), SHADOW)

# Hedges: left end 16 + repeated middle 16 + right end 16 (vertical: top / middle / bottom).
func hedge(x: int, y: int, w: int, name := "生垣 横", dst: Image = null) -> void:
	var img := Art.image(name)
	var target := deco if dst == null else dst
	for i in range(16, w - 16, 16):
		target.blend_rect(img, Rect2i(16, 0, mini(16, w - 16 - i), 32), Vector2i(x + i, y))
	target.blend_rect(img, Rect2i(0, 0, 16, 32), Vector2i(x, y))
	target.blend_rect(img, Rect2i(32, 0, 16, 32), Vector2i(x + w - 16, y))

func vhedge(x: int, y: int, h: int, name := "生垣 縦", dst: Image = null) -> void:
	var img := Art.image(name)
	var target := deco if dst == null else dst
	for i in range(16, h - 16, 16):
		target.blend_rect(img, Rect2i(0, 16, 16, mini(16, h - 16 - i)), Vector2i(x, y + i))
	target.blend_rect(img, Rect2i(0, 0, 16, 16), Vector2i(x, y))
	target.blend_rect(img, Rect2i(0, 32, 16, 16), Vector2i(x, y + h - 16))

# ---- y-sorted objects ----
func _sprite(tex: Texture2D, cx: int, bottom: int, sort_y: int) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.position = Vector2(cx - tex.get_width() / 2, sort_y)
	s.offset = Vector2(0, bottom - tex.get_height() - sort_y)
	s.add_to_group("exterior_object")
	map.add_child(s)
	return s

static var _textures: Dictionary = {}

# Standing object: trimmed art, bottom centre at (cx, bottom). Characters further north pass behind it.
func put(name: String, cx: int, bottom: int, shade_w := 0, sort_y := -1) -> Sprite2D:
	if not _textures.has(name): _textures[name] = ImageTexture.create_from_image(Art.trimmed(name))
	if shade_w > 0: shadow(cx + 3, bottom - 3, shade_w, maxi(5, shade_w / 3))
	return _sprite(_textures[name], cx, bottom, bottom if sort_y < 0 else sort_y)

# Animated standing object from "<base> コマ1..3".
func put_anim(base: String, cx: int, bottom: int, shade_w := 0, first := 0) -> Sprite2D:
	var textures: Array = Art.frames(base).map(func(i: Image): return ImageTexture.create_from_image(i))
	if first > 0: textures = textures.slice(first) + textures.slice(0, first)
	if shade_w > 0: shadow(cx + 3, bottom - 3, shade_w, maxi(5, shade_w / 3))
	var s := _sprite(textures[0], cx, bottom, bottom)
	s.set_meta("part", base)
	animator.entries.append([s, textures])
	return s

# ---- finishing ----
func _layer(tex: Texture2D, at: Vector2, sort_y: float, node_name: String) -> Sprite2D:
	var s := Sprite2D.new()
	s.name = node_name
	s.texture = tex
	s.centered = false
	s.position = Vector2(at.x, sort_y)
	s.offset = Vector2(0, at.y - sort_y)
	map.add_child(s)
	return s

func finish() -> void:
	# Shadows lie on the ground, under the flat decals.
	var top := _blank(cols * TILE, rows * TILE)
	stamp(shade_img, 0, 0, top)
	stamp(deco, 0, 0, top)
	_layer(ImageTexture.create_from_image(ground), Vector2.ZERO, -BACK_Y, "ExteriorGround")
	_layer(ImageTexture.create_from_image(top), Vector2.ZERO, -BACK_Y + 2.0, "ExteriorDeco")
