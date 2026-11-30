extends Control
# The campus map drawn in the field menu (slice 3.18): boxes for areas, a red dot where the player is and a
# gold flag on the area of the current objective.
const Campus = preload("res://scripts/core/campus.gd")

var page := 0
var here := ""
var target := ""
var clock := 0.0

func _ready() -> void:
	custom_minimum_size = Vector2(414, 154)

func _process(delta: float) -> void:
	clock += delta
	queue_redraw()

# The box of a page that shows an area (the smallest one wins: a building lies inside its grounds).
static func box_of(list: Array, area: String) -> int:
	var best := -1
	for i in range(list.size()):
		if list[i][2].has(area) and (best < 0 or list[i][1].get_area() < list[best][1].get_area()): best = i
	return best

static func _is_ground(box: Array) -> bool:
	return box[2].size() == 1 and str(box[2][0]).begins_with("out_")

# Where a box's name is written: {size, width of the text, mid: its centre x, base: its baseline}.
static func label_of(box: Array, font: Font) -> Dictionary:
	var rect: Rect2 = box[1]
	var width := font.get_string_size(box[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
	var size := 8 if rect.size.x < 60 and width > rect.size.x - 2 else 10
	if size == 8: width = font.get_string_size(box[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	var base: float = rect.position.y + (float(box[3]) if box.size() > 3 else rect.size.y / 2.0 + 4.0)
	return {"size": size, "width": width, "mid": rect.position.x + rect.size.x / 2.0, "base": base}

# The red dot stands just left of the name, so on a ground it never lands on one of the buildings drawn in it
# (slice 3.20: it used to sit in the top left corner, which is 第5寮, 別館, 礼拝堂 or 温室). A box too narrow
# for that (the dorm rooms) carries it on its top left corner.
static func dot_at(box: Array, font: Font) -> Vector2:
	var rect: Rect2 = box[1]
	var label := label_of(box, font)
	if rect.size.x - float(label.width) < 22.0: return rect.position + Vector2(2, 1)
	return Vector2(float(label.mid) - float(label.width) / 2.0 - 6.0, float(label.base) - 4.0)

# The foot of the flag's pole: just right of the name, or on the top right corner of a narrow box.
static func flag_at(box: Array, font: Font) -> Vector2:
	var rect: Rect2 = box[1]
	var label := label_of(box, font)
	if rect.size.x - float(label.width) < 22.0: return Vector2(rect.end.x - 3, rect.position.y + 7)
	return Vector2(float(label.mid) + float(label.width) / 2.0 + 3.0, float(label.base) + 1.0)

func _draw() -> void:
	var font := get_theme_default_font()
	var list: Array = Campus.boxes(page)
	var mine := box_of(list, here)
	var goal := box_of(list, target)
	if Campus.FLOOR_LINE.has(page):
		var y: float = Campus.FLOOR_LINE[page]
		draw_dashed_line(Vector2(0, y), Vector2(414, y), Color(0.55, 0.58, 0.72), 1.0, 4.0)
		draw_string(font, Vector2(2, y - 2), "2F", HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
		draw_string(font, Vector2(2, y + 11), "1F", HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
	for way: Array in Campus.paths(page):
		var points := PackedVector2Array()
		for k in range(2, way.size(), 2): points.append(Vector2(way[k], way[k + 1]))
		draw_polyline(points, Color(0.82, 0.74, 0.55), 2.0)
	for i in range(list.size()):
		var rect: Rect2 = list[i][1]
		draw_rect(rect, Color(0.13, 0.3, 0.17) if _is_ground(list[i]) else Color(0.2, 0.22, 0.42))
		draw_rect(rect, Color(1, 0.85, 0.25) if i == goal else Color(1, 0.45, 0.4) if i == mine else Color(0.55, 0.58, 0.72), false, 1.0)
	for i in range(list.size()):
		var rect: Rect2 = list[i][1]
		var label := label_of(list[i], font)
		if list[i][0] == "学院の森" and rect.size.x < 40:
			for k in range(2): draw_string(font, Vector2(rect.position.x, rect.position.y + 16 + k * 12), ["学院", "の森"][k], HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 10)
		else: draw_string(font, Vector2(rect.position.x, float(label.base)), list[i][0], HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, int(label.size))
	if goal >= 0:
		var foot := flag_at(list[goal], font)
		draw_line(foot, foot - Vector2(0, 12), Color.WHITE, 1.0)
		draw_colored_polygon(PackedVector2Array([foot - Vector2(0, 12), foot + Vector2(8, -9), foot - Vector2(0, 6)]), Color(1, 0.85, 0.2))
	if mine >= 0 and fmod(clock, 0.8) < 0.55:
		var at := dot_at(list[mine], font)
		draw_circle(at, 4.0, Color.WHITE)
		draw_circle(at, 3.0, Color(0.95, 0.2, 0.2))
