extends "res://tests/drive_slice326.gd"
# Slice 465: the arena can be entered on foot from the schoolyard once the year-end
# exam has been announced (review r2 #22); before that, the door stays shut.
#   xvfb-run -a godot --path godot res://tests/drive_slice465.tscn

func _step(dir: String) -> void:
	main.field_map.move_dir(dir)
	for i in range(40):
		await _wait(0.1)
		if not is_instance_valid(main.field_map): return
		if not main.field_map.walking and not main.field_map.pending_transition and not main.field_transitioning: return

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	main.route_test = true
	_party_of_three({"ch01.tournament_done": true, "ch01.bond_done": true})
	await _field("out_yard", Vector2i(45, 1))
	await _step("up")
	_check("before the announcement the arena door stays shut", main.field_map.area_id == "out_yard" and main.field_map.cell == Vector2i(45, 1))
	GameState.data.flags["ch01.year_end_notice_done"] = true
	await _step("up")
	_check("after the announcement the door leads into the arena", main.field_map.area_id == "arena")
	await _step("down")
	_check("the arena has an exit back to the schoolyard", main.field_map.area_id == "out_yard")
	print("Slice 465 drive done: ", failures, " failure(s)")
	get_tree().quit(1 if failures > 0 else 0)
