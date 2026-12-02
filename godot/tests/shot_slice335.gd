extends "res://tests/shot_slice324.gd"
# Slice 3.35: the six transfer devices, one close shot each.
#   xvfb-run -a godot --path godot res://tests/shot_slice335.tscn -- --shots=/some/dir
func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	get_tree().root.add_child(main)
	await get_tree().process_frame
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	for member in GameState.data.party:
		member.joined = true
	for area in ["out_front", "out_west", "out_east", "out_yard", "out_dorm", "m1_lobby"]:
		var field = await _field(area, load("res://scripts/modes/field_map.gd").transfer_arrival(area) + Vector2i(-3, 2))
		main.hide_banners()
		await get_tree().create_timer(0.3).timeout
		await _shot("device_" + area)
	print("FAILURES: %d" % failures)
	get_tree().quit(1 if failures else 0)
