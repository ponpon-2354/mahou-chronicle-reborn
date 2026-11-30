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

func _draw() -> void:
	var font := get_theme_default_font()
	var list: Array = Campus.boxes(page)
	var mine := box_of(list, here)
	var goal := box_of(list, target)
	for i in range(list.size()):
		var rect: Rect2 = list[i][1]
		var ground: bool = list[i][2].size() == 1 and str(list[i][2][0]).begins_with("out_")
		draw_rect(rect, Color(0.13, 0.3, 0.17) if ground else Color(0.2, 0.22, 0.42))
		draw_rect(rect, Color(1, 0.85, 0.25) if i == goal else Color(1, 0.45, 0.4) if i == mine else Color(0.55, 0.58, 0.72), false, 1.0)
	for i in range(list.size()):
		var rect: Rect2 = list[i][1]
		var label: String = list[i][0]
		var size := 8 if rect.size.x < 60 and font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x > rect.size.x - 2 else 10
		var at := Vector2(rect.position.x, rect.position.y + rect.size.y / 2.0 + 4.0)
		# grounds that hold buildings keep their label clear of them
		if label == "寮エリア" and rect.size.y > 40: at.y = rect.position.y + 30
		elif label == "前庭" and rect.size.y > 30: at.y = rect.end.y - 2
		elif rect.size.y >= 40 and label in ["西庭", "東庭"]: at.y = rect.position.y + (36 if rect.size.y > 60 else 14)
		if label == "学院の森" and rect.size.x < 40:
			for k in range(2): draw_string(font, Vector2(rect.position.x, rect.position.y + 18 + k * 12), ["学院", "の森"][k], HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 10)
		else: draw_string(font, at, label, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, size)
	if goal >= 0:
		var r: Rect2 = list[goal][1]
		var foot := Vector2(r.end.x - 9, r.position.y + minf(12.0, r.size.y - 2))
		draw_line(foot, foot - Vector2(0, 12), Color.WHITE, 1.0)
		draw_colored_polygon(PackedVector2Array([foot - Vector2(0, 12), foot + Vector2(8, -9), foot - Vector2(0, 6)]), Color(1, 0.85, 0.2))
	if mine >= 0 and fmod(clock, 0.8) < 0.55:
		var r: Rect2 = list[mine][1]
		draw_circle(Vector2(r.position.x + 5, r.position.y + minf(7.0, r.size.y / 2.0)), 4.0, Color.WHITE)
		draw_circle(Vector2(r.position.x + 5, r.position.y + minf(7.0, r.size.y / 2.0)), 3.0, Color(0.95, 0.2, 0.2))
