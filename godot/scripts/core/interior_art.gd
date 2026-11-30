class_name InteriorArt
extends RefCounted
# Slice 3.9: named parts cut from the interior atlases (tileset + furniture).
# Parts are looked up by the Japanese name used in the atlas JSON, e.g. "生徒机" or "木床 明".

const TILESET := "res://assets/interior39/interior_tileset.png"
const FURNITURE := "res://assets/interior39/furniture.png"
static var _parts: Dictionary = {}
static var _sheets: Dictionary = {}

static func _load_sheet(json_path: String, sheet_path: String) -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string(json_path))
	if typeof(data) != TYPE_DICTIONARY:
		push_error("InteriorArt: cannot read %s" % json_path)
		return
	var tex: Texture2D = load(sheet_path)
	for key in data:
		var p: Dictionary = data[key]
		_parts[str(key)] = {"tex": tex, "rect": Rect2(float(p.x), float(p.y), float(p.w), float(p.h)), "section": str(p.section)}

static func _ensure() -> void:
	if _parts.is_empty():
		_load_sheet("res://assets/interior39/interior_tileset.json", TILESET)
		_load_sheet("res://assets/interior39/furniture.json", FURNITURE)

# Returns {"tex": Texture2D, "rect": Rect2, "section": String}; empty dict if the name is unknown.
static func part(name: String) -> Dictionary:
	_ensure()
	return _parts.get(name, {})

static func has_part(name: String) -> bool:
	_ensure()
	return _parts.has(name)

static func all_names() -> Array:
	_ensure()
	return _parts.keys()

static var _trims: Dictionary = {}
static var _images: Dictionary = {}

# The part cut to its opaque bounding box (same shape as part()). Furniture is placed by this box: the sheet
# cells have transparent padding, so fitting by cell size cut the art short (slice 3.18).
static func trimmed(name: String) -> Dictionary:
	if _trims.has(name): return _trims[name]
	var p := part(name)
	if p.is_empty(): return {}
	var tex: Texture2D = p.tex
	if not _images.has(tex):
		var sheet := tex.get_image()
		if sheet.is_compressed(): sheet.decompress()
		_images[tex] = sheet
	var rect: Rect2 = p.rect
	var used: Rect2i = (_images[tex] as Image).get_region(Rect2i(rect)).get_used_rect()
	_trims[name] = {"tex": tex, "rect": Rect2(rect.position + Vector2(used.position), Vector2(used.size)), "section": p.section}
	return _trims[name]
