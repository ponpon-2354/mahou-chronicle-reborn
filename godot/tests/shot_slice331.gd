extends "res://tests/shot_slice324.gd"
# Slice 3.31 screenshots: the 24x36 art where it overlaps most (line-ups, class, dorm corridor, 1-cell gaps, doors).
#   xvfb-run -a godot --path godot res://tests/shot_slice331.tscn -- --shots=/some/dir

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	get_tree().root.add_child(main)
	await get_tree().process_frame
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	for member in GameState.data.party:
		member.joined = true
	await _scene("front_day1", "out_front", Vector2i(20, 20))
	await _stage("ceremony", "hall_main", Vector2i(15, 9), "ceremony")
	await _stage("assembly", "hall_main", Vector2i(15, 12), "assembly")
	# The 1-cell aisle between two benches, walked sideways.
	var field = await _scene("bench_aisle", "hall_main", Vector2i(8, 11))
	await _walk(field, ["left", "left", "left", "left"])
	await _shot("bench_aisle_left")
	await _walk(field, ["right", "right"])
	await _shot("bench_aisle_right")
	GameState.data.day = 2
	await _scene("class_before_lesson", "cls_01", Vector2i(9, 8))
	await _stage("class_lesson", "cls_01", Vector2i(9, 11), "lesson")
	GameState.data.flags["ch01.tour_done"] = true
	field = await _scene("dorm_corridor", "d1_2m", Vector2i(29, 4))
	await _walk(field, ["left", "left", "left"])
	await _shot("dorm_corridor_left")
	await _walk(field, ["right", "right", "right"])
	await _shot("dorm_corridor_right")
	# Standing right below a room door, then along the north wall past it.
	await _walk(field, ["up", "up"])
	await _shot("dorm_door")
	await _walk(field, ["left", "left", "left"])
	await _shot("dorm_wall")
	await _scene("dorm_room", "d1_203", Vector2i(5, 5))
	print("FAILURES: %d" % failures)
	get_tree().quit(1 if failures else 0)

func _scene(label: String, area: String, at: Vector2i) -> Node:
	var field = await _field(area, at)
	main.hide_banners()
	await _shot(label)
	return field

func _stage(label: String, area: String, at: Vector2i, id: String) -> void:
	var field = await _field(area, at)
	field.apply_stage(JSON.parse_string(FileAccess.get_file_as_string("res://data/stages/%s.json" % id)))
	main.hide_banners()
	await get_tree().create_timer(0.6).timeout
	await _shot(label)

func _walk(field: Node, directions: Array) -> void:
	for direction in directions:
		var before: Vector2i = field.cell
		field.move_dir(direction)
		await get_tree().create_timer(0.25).timeout
		_check("walked %s from %s" % [direction, before], field.cell != before)
