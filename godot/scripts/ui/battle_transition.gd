extends CanvasLayer
# Into and out of battle (slice 3.21), in the manner of the 16-bit games: two flashes, then black blocks close in
# along a spiral; leaving a battle is a plain fade through black. Lives on its own layer above everything, so it
# survives the screen being rebuilt underneath. Takes the taps while it covers the screen.
const COLUMNS := 15
const ROWS := 9
const BLOCK := Vector2(32, 30)
const FLASH_SECONDS := 0.3
const SPIRAL_SECONDS := 0.45
const OPEN_SECONDS := 0.25
const FADE_SECONDS := 0.25

var screen: Control
var blocks := 0.0: # share of the spiral that is covered
	set(value):
		blocks = value
		screen.queue_redraw()
var flash := 0.0:
	set(value):
		flash = value
		screen.queue_redraw()
var black := 0.0:
	set(value):
		black = value
		screen.queue_redraw()
var tween: Tween
var _order: Array[Vector2i] = []

func _init() -> void:
	layer = 20
	screen = Control.new()
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.draw.connect(_on_draw)
	add_child(screen)
	screen.hide()
	# the spiral: outer ring first, clockwise, down to the middle
	var rect := Rect2i(0, 0, COLUMNS, ROWS)
	while rect.size.x > 0 and rect.size.y > 0:
		for x in range(rect.position.x, rect.end.x): _add(Vector2i(x, rect.position.y))
		for y in range(rect.position.y, rect.end.y): _add(Vector2i(rect.end.x - 1, y))
		for x in range(rect.end.x - 1, rect.position.x - 1, -1): _add(Vector2i(x, rect.end.y - 1))
		for y in range(rect.end.y - 1, rect.position.y - 1, -1): _add(Vector2i(rect.position.x, y))
		rect = rect.grow(-1)

func _add(c: Vector2i) -> void:
	if not _order.has(c): _order.append(c)

func _start() -> Tween:
	if tween != null: tween.kill()
	screen.show()
	tween = create_tween()
	return tween

# Into battle: ends with the screen black.
func swirl_out() -> Signal:
	blocks = 0.0; black = 0.0
	var t := _start()
	for i in range(2):
		t.tween_property(self, "flash", 0.85, FLASH_SECONDS / 4.0)
		t.tween_property(self, "flash", 0.0, FLASH_SECONDS / 4.0)
	t.tween_property(self, "blocks", 1.0, SPIRAL_SECONDS)
	t.tween_property(self, "black", 1.0, 0.05)
	return t.finished

func fade_out() -> Signal:
	blocks = 0.0; flash = 0.0
	var t := _start()
	t.tween_property(self, "black", 1.0, FADE_SECONDS)
	return t.finished

# Shows whatever is underneath now.
func fade_in() -> Signal:
	blocks = 0.0; flash = 0.0; black = 1.0
	var t := _start()
	t.tween_property(self, "black", 0.0, OPEN_SECONDS)
	t.tween_callback(screen.hide)
	return t.finished

func cancel() -> void:
	if tween != null: tween.kill()
	screen.hide()

func _on_draw() -> void:
	for i in range(int(blocks * _order.size())):
		screen.draw_rect(Rect2(Vector2(_order[i]) * BLOCK, BLOCK), Color.BLACK)
	if black > 0.0: screen.draw_rect(Rect2(Vector2.ZERO, screen.size), Color(0, 0, 0, black))
	if flash > 0.0: screen.draw_rect(Rect2(Vector2.ZERO, screen.size), Color(1, 1, 1, flash))
