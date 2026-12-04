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

# Slice 3.77a: the crash, timed in seconds from start_crash(): smoke, then the heel and the shaking, then the fall
# behind the near treetops, the blow and the dust. The caller fades the picture out afterwards.
const SMOKE_AT := 0.5
const TILT_AT := 2.0
const FALL_AT := 3.2
const IMPACT_AT := 5.4
const CRASH_SECONDS := 6.8
const PUFF_EVERY := 0.07
var crash_at := -1.0 # the clock when the crash began; below zero in an ordinary flight
var treetops: Texture2D
# Slice 3.79: how far the screen reaches past each side of the 480 picture (a screen wider than 16:9).
var margin := 0.0

# small: the school's small ship (slice 3.59a) instead of the great one.
var ship_at := Vector2(36, 4)

func _init(small := false) -> void:
	name = "FlightScene"
	z_index = 300 # over the field; the dialogue and the curtain are on a CanvasLayer above
	ship = AirshipArt.frames(256, 152, 2) if small else AirshipArt.large_frames(400, 246)
	if small: ship_at = Vector2(110, 52)
	layers = [[_mountains(Color("9dbcd8"), 64, 3), 70, 6.0], [_mountains(Color("6f94ac"), 40, 5), 94, 14.0], [_ground(), GROUND_TOP, 70.0]]
	var img := Image.create(240, 30, false, Image.FORMAT_RGBA8)
	for y in range(30):
		for x in range(240):
			if Vector2((x - 120) / 120.0, (y - 15) / 15.0).length() < 1.0: img.set_pixel(x, y, Color(0.05, 0.12, 0.08, 0.35))
	shadow = ImageTexture.create_from_image(img)

# The ordinary flight goes on from where it is and turns into the crash.
func start_crash() -> void:
	crash_at = clock
	treetops = _treetops()

# Seconds into the crash; below zero before it.
func crash_time() -> float:
	return clock - crash_at if crash_at >= 0.0 else -1.0

func _process(delta: float) -> void:
	clock += delta
	queue_redraw()

# Measured from the screen itself, so it holds whatever the window and wherever the picture was placed.
func _side_margin() -> float:
	var to_local := get_global_transform_with_canvas().affine_inverse()
	var screen := get_viewport_rect().size
	return maxf(0.0, ceilf(maxf(-(to_local * Vector2.ZERO).x, (to_local * screen).x - VIEW.x)))

func _draw() -> void:
	margin = _side_margin()
	var t := crash_time()
	var travel := minf(clock, crash_at + IMPACT_AT) if t >= 0.0 else clock # the land stops going by at the blow
	var fall := clampf((t - FALL_AT) / (IMPACT_AT - FALL_AT), 0.0, 1.0)
	# the blow jolts the picture, drawn a little large so that no edge shows
	var view := Transform2D.IDENTITY
	if t >= IMPACT_AT:
		var jolt := maxf(0.0, 1.0 - (t - IMPACT_AT) / 0.7)
		view = Transform2D(0.0, Vector2(1.04, 1.04), 0.0, Vector2(VIEW) * -0.02 + Vector2(sin(t * 71.0) * 8.0, cos(t * 53.0) * 5.0) * jolt)
	draw_set_transform_matrix(view)
	for y in range(0, VIEW.y, 15):
		draw_rect(Rect2(-margin, y, VIEW.x + margin * 2.0, 15), Color("4a90dc").lerp(Color("cdeefa"), minf(y / 105.0, 1.0)))
	for layer in layers: _slide(layer[0], layer[1], layer[2], travel)
	var ship_pos := _ship_pos(clock)
	draw_texture(shadow, Vector2(120, 232).lerp(Vector2(ship_pos.x + ship[0].get_size().x / 2.0 - 120.0, 232), fall))
	var half: Vector2 = ship[0].get_size() / 2.0
	var turning := clock
	if t >= TILT_AT: turning = crash_at + TILT_AT + (travel - crash_at - TILT_AT) * 0.35 # the engine falters
	draw_set_transform_matrix(view * Transform2D(_tilt(t), ship_pos + half))
	draw_texture(ship[int(turning * 12.0) % ship.size()], -half)
	draw_set_transform_matrix(view)
	if t >= SMOKE_AT: _smoke(t)
	# thin clouds passing in front
	for i in range(3):
		var x := fposmod(i * 230.0 - travel * 190.0 + margin, VIEW.x + 200.0 + margin * 2.0) - 100.0 - margin
		for p in range(4): draw_rect(Rect2(x + p * 16, 30 + i * 85 - (p % 3) * 4 - fall * 130.0, 34, 7 + (p % 2) * 4), Color(1, 1, 1, 0.55))
	if t >= FALL_AT:
		# the near treetops come up to meet the ship, which sinks behind them
		_slide(treetops, lerpf(VIEW.y, VIEW.y - 76.0, smoothstep(0.0, 1.0, fall)), 150.0, travel)
	if t >= IMPACT_AT: _dust(t - IMPACT_AT)

# The ship's top left corner at a moment of the clock.
func _ship_pos(at: float) -> Vector2:
	var t := at - crash_at if crash_at >= 0.0 else -1.0
	var fall := clampf((t - FALL_AT) / (IMPACT_AT - FALL_AT), 0.0, 1.0)
	var bob := roundf(sin(at * 2.2) * 3.0) * (1.0 - fall)
	var pos := ship_at + Vector2(minf(at, 6.0) * 4.0, bob)
	if t < TILT_AT: return pos
	var shake := clampf(t - TILT_AT, 0.0, 1.0) if t < IMPACT_AT else 0.0
	pos += Vector2(sin(t * 47.0) * 2.0, cos(t * 61.0) * 2.0) * shake
	pos += Vector2(50.0 * fall, 14.0 * clampf((t - TILT_AT) / (FALL_AT - TILT_AT), 0.0, 1.0) + 76.0 * fall * fall)
	return pos.round()

# Bow down (the bow is to the right), a lurch first and steeper in the fall.
func _tilt(t: float) -> float:
	if t < TILT_AT: return 0.0
	var angle := 0.14 * smoothstep(TILT_AT, FALL_AT, t) + 0.24 * smoothstep(FALL_AT, IMPACT_AT, t)
	if t < IMPACT_AT: angle += sin(t * 9.0) * 0.035
	return angle

# Puffs left behind by the engine aft: few and pale at first, then thick, dark and large, with fire under them.
func _smoke(t: float) -> void:
	var size: Vector2 = ship[0].get_size()
	var engine := size * Vector2(-0.36, -0.14) # from the ship's middle
	var last := minf(t, IMPACT_AT)
	for i in range(int((last - SMOKE_AT) / PUFF_EVERY) + 1):
		var born := SMOKE_AT + i * PUFF_EVERY
		var age := t - born
		if age > 1.8: continue
		var thick := clampf((born - SMOKE_AT) / (FALL_AT - SMOKE_AT), 0.0, 1.0)
		var from := _ship_pos(crash_at + born) + size / 2.0 + engine.rotated(_tilt(born))
		var at := from + Vector2(-70.0 * age + sin(i * 2.3) * 3.0, -22.0 * age + cos(i * 1.7) * 4.0)
		var color := Color("b8b4b0").lerp(Color("35303a"), thick)
		color.a = lerpf(0.5, 0.9, thick) * (1.0 - age / 1.8)
		draw_circle(at.round(), 2.0 + thick * 5.0 + age * (6.0 + thick * 9.0), color)
	if t >= TILT_AT and t < IMPACT_AT:
		var mouth := _ship_pos(clock) + size / 2.0 + engine.rotated(_tilt(t))
		var flicker := 1.0 + sin(t * 40.0) * 0.3
		draw_circle(mouth.round(), 5.0 * flicker, Color("e8662c"))
		draw_circle(mouth.round(), 2.5 * flicker, Color("ffd45a"))

# Earth and leaves thrown up where the ship went into the wood.
func _dust(age: float) -> void:
	var at := _ship_pos(crash_at + IMPACT_AT) + (ship[0].get_size() as Vector2) * Vector2(0.55, 0.85)
	var grow := 1.0 - pow(1.0 - clampf(age / 1.1, 0.0, 1.0), 3.0)
	for i in range(26):
		var side := (i - 12.5) / 12.5
		var p := at + Vector2(side * (30.0 + 130.0 * grow), -absf(sin(i * 2.9)) * 70.0 * grow * (1.0 - absf(side) * 0.5) + (i % 3) * 8.0)
		var color: Color = [Color("c9ad82"), Color("a88a62"), Color("8a7258")][i % 3]
		color.a = 0.92
		draw_circle(p.round(), 8.0 + grow * (16.0 + (i % 5) * 4.0), color)
	for i in range(30):
		var v := Vector2(cos(i * 2.4) * (60.0 + i * 5.0), -110.0 - (i * 37 % 90))
		var p := at + v * age + Vector2(0, 150.0 * age * age)
		draw_rect(Rect2(p.round(), Vector2(4, 3)), Color("2f7a4a") if i % 3 else Color("643a27"))

func _slide(texture: Texture2D, y: float, speed: float, travel: float) -> void:
	var x := -floorf(fposmod(travel * speed, float(VIEW.x)))
	while x > -margin: x -= VIEW.x
	while x < VIEW.x + margin:
		draw_texture(texture, Vector2(x, y))
		x += VIEW.x

# The crowns of the wood the ship comes down in, near the eye; it joins itself at the screen's width.
static func _treetops() -> Texture2D:
	var img := Image.create(VIEW.x, 96, false, Image.FORMAT_RGBA8)
	img.fill_rect(Rect2i(0, 52, VIEW.x, 44), Color("173f2c"))
	var rng := RandomNumberGenerator.new(); rng.seed = 377
	for row in range(3):
		for i in range(24):
			var at := i * 20 + row * 7 + rng.randi() % 8
			var top := row * 15 + rng.randi() % 14
			for dy in range(52):
				var half := 2 + dy / 4 + (dy % 9) / 2
				_wrap(img, Rect2i(at - half, top + dy, half * 2, 1), Color("2f7a4a").darkened(row * 0.12))
				_wrap(img, Rect2i(at - half, top + dy, 3, 1), Color("4a9a5c").darkened(row * 0.12))
				_wrap(img, Rect2i(at + half - 3, top + dy, 3, 1), Color("1f5636"))
	return ImageTexture.create_from_image(img)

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
