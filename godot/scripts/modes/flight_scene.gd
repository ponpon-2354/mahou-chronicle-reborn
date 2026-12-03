extends Node2D
# Slice 3.50: between the port and "1ヶ月後", the great airship crosses a field-map landscape seen from the air:
# far mountains, then grassland, woods and a river running past below. A 480x270 picture painted in code; every
# layer is one screen wide, repeats, and slides west at its own speed while the ship holds its place.

const AirshipArt = preload("res://scripts/core/airship_art.gd")
const VIEW := Vector2i(480, 270)
const GROUND_TOP := 108

var layers: Array = [] # [texture, y, pixels a second]
var ship: Array = []
var shadow: Texture2D
var clock := 0.0

# small: the school's small ship (slice 3.59a) instead of the great one.
var ship_at := Vector2(36, 4)

func _init(small := false) -> void:
	name = "FlightScene"
	z_index = 300 # over the field; the dialogue and the curtain are on a CanvasLayer above
	ship = AirshipArt.frames(128, 76, 2) if small else AirshipArt.large_frames(400, 246)
	if small: ship_at = Vector2(150, 90)
	layers = [[_mountains(Color("9dbcd8"), 64, 3), 70, 6.0], [_mountains(Color("6f94ac"), 40, 5), 94, 14.0], [_ground(), GROUND_TOP, 70.0]]
	var img := Image.create(240, 30, false, Image.FORMAT_RGBA8)
	for y in range(30):
		for x in range(240):
			if Vector2((x - 120) / 120.0, (y - 15) / 15.0).length() < 1.0: img.set_pixel(x, y, Color(0.05, 0.12, 0.08, 0.35))
	shadow = ImageTexture.create_from_image(img)

func _process(delta: float) -> void:
	clock += delta
	queue_redraw()

func _draw() -> void:
	for y in range(0, VIEW.y, 15):
		draw_rect(Rect2(0, y, VIEW.x, 15), Color("4a90dc").lerp(Color("cdeefa"), minf(y / 105.0, 1.0)))
	for layer in layers: _slide(layer[0], layer[1], layer[2])
	var bob := roundf(sin(clock * 2.2) * 3.0)
	draw_texture(shadow, Vector2(120, 232))
	draw_texture(ship[int(clock * 12.0) % ship.size()], ship_at + Vector2(minf(clock, 6.0) * 4.0, bob))
	# thin clouds passing in front
	for i in range(3):
		var x := fposmod(i * 230.0 - clock * 190.0, VIEW.x + 200.0) - 100.0
		for p in range(4): draw_rect(Rect2(x + p * 16, 30 + i * 85 - (p % 3) * 4, 34, 7 + (p % 2) * 4), Color(1, 1, 1, 0.55))

func _slide(texture: Texture2D, y: float, speed: float) -> void:
	var x := -floorf(fposmod(clock * speed, float(VIEW.x)))
	draw_texture(texture, Vector2(x, y))
	draw_texture(texture, Vector2(x + VIEW.x, y))

# A ridge line that joins itself at the screen's width (whole numbers of waves).
static func _mountains(color: Color, tall: int, waves: int) -> Texture2D:
	var img := Image.create(VIEW.x, tall + 20, false, Image.FORMAT_RGBA8)
	for x in range(VIEW.x):
		var a := TAU * x / VIEW.x
		var peak := absf(sin(a * waves * 0.5)) * 0.6 + absf(sin(a * (waves + 2))) * 0.3 + absf(sin(a * 23)) * 0.08
		var top := int(tall * (1.0 - peak))
		img.fill_rect(Rect2i(x, top, 1, img.get_height() - top), color)
		if top < tall * 0.3: img.fill_rect(Rect2i(x, top, 1, int(tall * 0.3) - top + 2), Color("eef6fb"))
	return ImageTexture.create_from_image(img)

# Grassland in the manner of an RPG's field map: patches of grass, a winding river, a road, and clumps of woods.
static func _ground() -> Texture2D:
	var img := Image.create(VIEW.x, VIEW.y - GROUND_TOP, false, Image.FORMAT_RGBA8)
	img.fill(Color("69b04a"))
	var rng := RandomNumberGenerator.new(); rng.seed = 350
	for i in range(150):
		_wrap(img, Rect2i(rng.randi() % VIEW.x, rng.randi() % img.get_height(), 10 + rng.randi() % 30, 3 + rng.randi() % 5), Color("79bf52") if i % 2 == 0 else Color("579a42"))
	for x in range(VIEW.x):
		var a := TAU * x / VIEW.x
		var river := int(64 + sin(a * 2) * 20 + sin(a * 5) * 6)
		img.fill_rect(Rect2i(x, river - 2, 1, 16), Color("d8c98a"))
		img.fill_rect(Rect2i(x, river, 1, 12), Color("3f86c8"))
		if x % 14 < 6: img.fill_rect(Rect2i(x, river + 3 + x % 3, 1, 1), Color("a8d8f0"))
		img.fill_rect(Rect2i(x, int(126 + sin(a * 3 + 1.0) * 14), 1, 4), Color("c8a86a"))
	# woods: rows from far to near, so a nearer tree covers a farther one
	for y in range(4, img.get_height(), 5):
		var r := 3 + y / 40
		for x in range(0, VIEW.x, r * 2):
			var a := TAU * x / VIEW.x
			if sin(a * 3 + y * 0.045) + sin(a * 7 - y * 0.09) < 0.55: continue
			var at := x + rng.randi() % 3
			for dy in range(-r, r + 1):
				var half := (dy + r) / 2 + 1
				_wrap(img, Rect2i(at - half, y + dy, half * 2, 1), Color("2f7a4a") if dy < 0 else Color("1f5636"))
				_wrap(img, Rect2i(at - half, y + dy, 2, 1), Color("4a9a5c"))
	# haze toward the horizon
	for y in range(30):
		for x in range(VIEW.x): img.set_pixel(x, y, img.get_pixel(x, y).lerp(Color("b4dce0"), 1.0 - y / 30.0))
	return ImageTexture.create_from_image(img)

# fill_rect that carries what leaves one side in at the other.
static func _wrap(img: Image, r: Rect2i, c: Color) -> void:
	for dx in [-VIEW.x, 0, VIEW.x]: img.fill_rect(Rect2i(r.position + Vector2i(dx, 0), r.size), c)
