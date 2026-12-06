extends Node

func _ready() -> void:
	var main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(1.0).timeout
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	GameState.data.flags["ch01.tour_done"] = true
	main._clear()
	for area in ["d1_f1", "d1_f2", "d1_2m", "d1_2w", "d1_2study", "out_dorm"]:
		main._setup_field_map(area, Vector2i(10, 10))
		await get_tree().create_timer(0.6).timeout
		var out := []
		for e in main.field_map.npc_sprites:
			out.append("%s@%s" % [str(e.kind), str(e.at)])
		print("AREA ", area, ": ", ", ".join(out))
	get_tree().quit()
