extends RefCounted
# Slice 3.59b2: what stands in the way home after the crash until its helping event has happened: the fallen tree on
# the one trail of the entrance area, and the swollen river over the neck of the stream. The events are
# data/events/bond_log.json and bond_river.json; each ends by rebuilding the map, which calls apply() again.
# Slice 3.77: the flood is no longer its own flat picture. It is composed with the very rule the rest of the
# stream is drawn with (ExteriorCanvas.terrain over the 土の岸 shore sheet and the 池 surface), across the
# whole water band, so the swollen neck reads as the same water as the ponds on both sides of it. The ice
# bridge is that same band picture, frozen over the neck only.

const Art = preload("res://scripts/core/exterior_art.gd")
const AirshipArt = preload("res://scripts/core/airship_art.gd")

const TILE := 16
const WRECK := Rect2i(9, 2, 11, 8) # slices 3.77b/3.78: the crashed small ship at full size, north-west of where the three landed
const LOG := Rect2i(23, 24, 3, 1)
const RIVER := Rect2i(23, 26, 2, 3)
const BAND := Rect2i(22, 26, 4, 3) # the neck plus the pond columns facing it (their inner shores go away)
const WATER := Rect2i(19, 26, 10, 3) # both ponds and the neck, as one mask for the shore rule

static func apply(map: Node2D, area: String, flags: Dictionary) -> void:
	if not flags.get("ch01.bond_crashed", false) or flags.get("ch01.bond_done", false): return
	if area == "trek_heart":
		_block(map, WRECK)
		_add_wreck(map)
	elif area == "trek_forest" and not flags.get("ch01.bond_log", false):
		_block(map, LOG)
		_add(map, "FallenTree", _tree(), LOG)
	elif area == "forest_stream":
		if flags.get("ch01.bond_river", false): _add_band(map, true)
		else:
			_block(map, RIVER)
			_add_band(map, false)

static func _block(map: Node2D, rect: Rect2i) -> void:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x): map.solids[Vector2i(x, y)] = true

# The picture covers `rect`. The tree is y-sorted by its foot; water and ice lie flat, under whoever walks on them.
# "obstacle" is the name the event's spell effect aims at.
static func _add(map: Node2D, node_name: String, image: Image, rect: Rect2i) -> void:
	var sprite := Sprite2D.new()
	sprite.name = node_name
	sprite.texture = ImageTexture.create_from_image(image)
	sprite.centered = false
	var foot := rect.end.y * TILE if node_name == "FallenTree" else rect.position.y * TILE
	sprite.position = Vector2(rect.position.x * TILE, foot)
	sprite.offset = Vector2(0, rect.position.y * TILE - foot)
	map.add_child(sprite)
	_aim(map, rect)

static func _aim(map: Node2D, rect: Rect2i) -> void:
	var aim := Node2D.new()
	aim.position = (Vector2(rect.position) + Vector2(rect.size) / 2.0) * TILE + Vector2(0, 8)
	map.add_child(aim)
	map.stage_points["obstacle"] = aim

# Y-sorted by its foot. No _aim: no event casts anything at it.
static func _add_wreck(map: Node2D) -> void:
	var sprite := Sprite2D.new()
	sprite.name = "Wreck"
	sprite.texture = ImageTexture.create_from_image(AirshipArt.wreck_small())
	sprite.centered = false
	sprite.position = Vector2(WRECK.position.x, WRECK.end.y) * TILE
	sprite.offset = Vector2(0, -sprite.texture.get_height())
	map.add_child(sprite)

static func _tree() -> Image:
	var image := Image.create(LOG.size.x * TILE, TILE, false, Image.FORMAT_RGBA8)
	image.fill_rect(Rect2i(0, 2, 48, 13), Color("2e1d10"))
	image.fill_rect(Rect2i(1, 3, 46, 11), Color("6b4626"))
	image.fill_rect(Rect2i(1, 4, 46, 2), Color("8a6038"))
	for x in range(5, 40, 9): image.fill_rect(Rect2i(x, 8 + x % 3, 6, 1), Color("432b17"))
	image.fill_rect(Rect2i(40, 3, 7, 11), Color("c79a62")) # the broken end
	image.fill_rect(Rect2i(42, 6, 3, 5), Color("8a6038"))
	image.fill_rect(Rect2i(11, 0, 3, 3), Color("2e1d10")) # stumps of branches
	image.fill_rect(Rect2i(27, 0, 3, 3), Color("2e1d10"))
	return image

static func _has(c: Vector2i) -> bool:
	return WATER.has_point(c)

# One frame of the band, drawn by ExteriorCanvas.terrain's rule: 8x8 quarters picked from the shore sheet by
# which neighbours are water, and a cell ringed by water on every side is filled from the surface sheet,
# tiled by absolute cell position so the pattern runs on into the ponds without a seam.
static func _band_frame(frame: int) -> Image:
	var image := Image.create(BAND.size.x * TILE, BAND.size.y * TILE, false, Image.FORMAT_RGBA8)
	var shore := Art.image("水辺 土の岸 コマ%d" % frame)
	var surface := Art.image("水面 池 コマ%d" % frame)
	for y in range(BAND.position.y, BAND.end.y):
		for x in range(BAND.position.x, BAND.end.x):
			var c := Vector2i(x, y)
			var at := (c - BAND.position) * TILE
			var surrounded := true
			for qy in [0, 1]:
				for qx in [0, 1]:
					var dx := -1 if qx == 0 else 1
					var dy := -1 if qy == 0 else 1
					var v: bool = _has(c + Vector2i(0, dy))
					var h: bool = _has(c + Vector2i(dx, 0))
					var d: bool = _has(c + Vector2i(dx, dy))
					var piece: Vector2i
					if v and h and not d: piece = Vector2i(48 + (0 if dx < 0 else 16), 0 if dy < 0 else 16)
					else: piece = Vector2i(16 if h else (0 if dx < 0 else 32), 16 if v else (0 if dy < 0 else 32))
					if not (v and h and d): surrounded = false
					image.blend_rect(shore, Rect2i(piece + Vector2i(qx, qy) * 8, Vector2i(8, 8)), at + Vector2i(qx, qy) * 8)
			if surrounded:
				var src := Rect2i(posmod(c.x * TILE, surface.get_width()), posmod(c.y * TILE, surface.get_height()), TILE, TILE)
				image.blend_rect(surface, src, at)
	# The lotus flower sits on the west pond's east shore in the ground art; the band covers its cell, so
	# it is stamped back at the same anchor the area builder used (bottom centre of the trimmed part).
	var flower := Art.trimmed("蓮の花")
	image.blend_rect(flower, Rect2i(Vector2i.ZERO, flower.get_size()), Vector2i(356 - BAND.position.x * TILE - flower.get_width() / 2, 460 - BAND.position.y * TILE - flower.get_height()))
	return image

# The band with the neck frozen over: the same water underneath, a pale skin and white cracks on top.
static func _band_ice() -> Image:
	var image := _band_frame(1)
	var neck := Rect2i((RIVER.position.x - BAND.position.x) * TILE, 0, RIVER.size.x * TILE, BAND.size.y * TILE)
	var skin := Image.create(neck.size.x, neck.size.y, false, Image.FORMAT_RGBA8)
	skin.fill(Color(0.80, 0.91, 0.97, 0.80))
	image.blend_rect(skin, Rect2i(Vector2i.ZERO, neck.size), neck.position)
	for i in range(7):
		var x := neck.position.x + 3 + (i * 11) % (neck.size.x - 8)
		var y := 3 + (i * 17) % (neck.size.y - 12)
		for j in range(5): image.set_pixel(x + j, y + j, Color("ffffff"))
		for j in range(4): image.set_pixel(x + 6 - j, y + 2 + j, Color("eaf7ff"))
	return image

static func _add_band(map: Node2D, frozen: bool) -> void:
	var sprite := Sprite2D.new()
	sprite.name = "IceBridge" if frozen else "Flood"
	sprite.centered = false
	sprite.position = Vector2(BAND.position.x * TILE, BAND.position.y * TILE)
	map.add_child(sprite)
	if frozen:
		sprite.texture = ImageTexture.create_from_image(_band_ice())
	else:
		var textures: Array = []
		for k in [1, 2, 3]: textures.append(ImageTexture.create_from_image(_band_frame(k)))
		sprite.texture = textures[0]
		var timer := Timer.new()
		timer.wait_time = 0.6
		timer.autostart = true
		var frame := [0]
		timer.timeout.connect(func() -> void:
			frame[0] = (frame[0] + 1) % textures.size()
			if is_instance_valid(sprite): sprite.texture = textures[frame[0]])
		map.add_child(timer)
	_aim(map, RIVER)
