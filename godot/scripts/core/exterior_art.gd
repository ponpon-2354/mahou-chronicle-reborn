extends RefCounted
# Slice 3.15: named parts cut from the exterior atlases (field + cave), looked up by the Japanese
# name in the atlas JSON like InteriorArt. A few names exist in the interior atlases too (樽, 木箱, 梯子),
# so the two lookups stay separate. Parts are returned as CPU Images because the outdoor ground is
# composed into one texture per layer. Use through preload (headless --script runs have no class cache).

const SHEETS := ["res://assets/exterior/field_tileset", "res://assets/exterior/cave_tileset"]
static var _parts: Dictionary = {}
static var _images: Dictionary = {}
static var _trimmed: Dictionary = {}

static func _ensure() -> void:
	if not _parts.is_empty(): return
	for base in SHEETS:
		var data = JSON.parse_string(FileAccess.get_file_as_string(base + ".json"))
		if typeof(data) != TYPE_DICTIONARY:
			push_error("ExteriorArt: cannot read %s.json" % base)
			continue
		var sheet: Image = (load(base + ".png") as Texture2D).get_image()
		if sheet.is_compressed(): sheet.decompress()
		sheet.convert(Image.FORMAT_RGBA8)
		for key in data:
			var p: Dictionary = data[key]
			_parts[str(key)] = {"sheet": sheet, "rect": Rect2i(int(p.x), int(p.y), int(p.w), int(p.h))}

static func has_part(name: String) -> bool:
	_ensure()
	return _parts.has(name)

# The whole part rectangle. An unknown name is an error and gives a blank 16x16.
static func image(name: String) -> Image:
	_ensure()
	if not _images.has(name):
		if not _parts.has(name):
			push_error("ExteriorArt: unknown part '%s'" % name)
			return Image.create(16, 16, false, Image.FORMAT_RGBA8)
		_images[name] = (_parts[name].sheet as Image).get_region(_parts[name].rect)
	return _images[name]

# The part cut to its opaque bounding box (objects are placed by this box, like the mock-ups).
static func trimmed(name: String) -> Image:
	if not _trimmed.has(name):
		var img := image(name)
		_trimmed[name] = img.get_region(img.get_used_rect())
	return _trimmed[name]

# The three frames of an animated part "<base> コマ1..3", all cut to their common opaque box.
static func frames(base: String) -> Array:
	var images: Array = []
	var box := Rect2i()
	for k in [1, 2, 3]:
		var img := image("%s コマ%d" % [base, k])
		images.append(img)
		box = img.get_used_rect() if k == 1 else box.merge(img.get_used_rect())
	return images.map(func(i: Image): return i.get_region(box))
