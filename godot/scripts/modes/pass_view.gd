extends Node2D
# Slice 3.59d: the look-out from the pass in the forest. A still 480x270 picture painted in code: evening sky, far
# mountains, the forest below and the academy small in the distance. It goes when the map is rebuilt.

const VIEW := Vector2i(480, 270)

func _init() -> void:
	name = "PassView"
	z_index = 300 # over the field; the dialogue and the curtain are on a CanvasLayer above

func _draw() -> void:
	for y in range(0, 150, 10):
		draw_rect(Rect2(0, y, VIEW.x, 10), Color("5a7fc0").lerp(Color("f6c98a"), y / 140.0))
	for x in range(0, VIEW.x, 4):
		var top := 105.0 + sin(x * 0.021) * 18.0 + sin(x * 0.057) * 7.0
		draw_rect(Rect2(x, top, 4, 160 - top), Color("7d8fb0"))
	draw_rect(Rect2(0, 148, VIEW.x, VIEW.y - 148), Color("3f6f45"))
	var rng := RandomNumberGenerator.new(); rng.seed = 359
	for row in range(14):
		var r := 3.0 + row * 0.8
		var shade := Color("5c8a58").lerp(Color("1f4630"), row / 13.0)
		var x := rng.randf() * r
		while x < VIEW.x:
			draw_circle(Vector2(x, 152 + row * 8 + rng.randf() * 4.0), r, shade)
			x += r * 1.5
	# the academy on its rise: wall, main hall, towers with blue roofs, lit windows
	draw_circle(Vector2(318, 190), 52, Color("6f9a62"))
	var stone := Color("e8dcc0")
	draw_rect(Rect2(278, 136, 80, 18), stone)
	draw_rect(Rect2(298, 120, 40, 34), stone)
	draw_colored_polygon(PackedVector2Array([Vector2(295, 121), Vector2(318, 104), Vector2(341, 121)]), Color("3d5c96"))
	for t in [[272, 122], [356, 122], [290, 108], [340, 108]]:
		draw_rect(Rect2(t[0], t[1], 10, 154 - t[1]), stone.darkened(0.08))
		draw_colored_polygon(PackedVector2Array([Vector2(t[0] - 2, t[1]), Vector2(t[0] + 5, t[1] - 16), Vector2(t[0] + 12, t[1])]), Color("2f4a80"))
	for x in range(283, 355, 9): draw_rect(Rect2(x, 141, 3, 5), Color("ffd870"))
	# the rock of the pass in the foreground
	draw_colored_polygon(PackedVector2Array([Vector2(0, 232), Vector2(90, 224), Vector2(190, 250), Vector2(300, 270), Vector2(0, 270)]), Color("5b4e4d"))
