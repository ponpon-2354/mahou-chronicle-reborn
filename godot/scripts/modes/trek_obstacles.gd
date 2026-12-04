extends RefCounted
# Slice 3.59b2: what stands in the way home after the crash until its helping event has happened: the fallen tree on
# the one trail of the entrance area, and the swollen river over the neck of the stream. The events are
# data/events/bond_log.json and bond_river.json; each ends by rebuilding the map, which calls apply() again.

const TILE := 16
const LOG := Rect2i(23, 24, 3, 1)
const RIVER := Rect2i(23, 26, 2, 3)

static func apply(map: Node2D, area: String, flags: Dictionary) -> void:
	if not flags.get("ch01.bond_crashed", false) or flags.get("ch01.bond_done", false): return
	if area == "forest" and not flags.get("ch01.bond_log", false):
		_block(map, LOG)
		_add(map, "FallenTree", _tree(), LOG)
	elif area == "forest_stream":
		if flags.get("ch01.bond_river", false): _add(map, "IceBridge", _ice(), RIVER)
		else:
			_block(map, RIVER)
			_add(map, "Flood", _water(), RIVER)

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
	var aim := Node2D.new()
	aim.position = (Vector2(rect.position) + Vector2(rect.size) / 2.0) * TILE + Vector2(0, 8)
	map.add_child(aim)
	map.stage_points["obstacle"] = aim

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

static func _water() -> Image:
	var image := Image.create(RIVER.size.x * TILE, RIVER.size.y * TILE, false, Image.FORMAT_RGBA8)
	image.fill(Color("2f6f9e"))
	for y in range(3, image.get_height(), 6):
		for x in range((y * 7) % 11, image.get_width() - 6, 13): image.fill_rect(Rect2i(x, y, 6, 1), Color("bfe3f2"))
	return image

static func _ice() -> Image:
	var image := _water()
	var width := image.get_width()
	image.fill_rect(Rect2i(2, 0, width - 4, image.get_height()), Color("5f9fc4"))
	image.fill_rect(Rect2i(3, 0, width - 6, image.get_height()), Color("cdeefa"))
	for y in range(4, image.get_height(), 9):
		for i in range(5): image.fill_rect(Rect2i(7 + (y % 4) * 3 + i, y + 4 - i, 1, 1), Color("ffffff"))
	return image
