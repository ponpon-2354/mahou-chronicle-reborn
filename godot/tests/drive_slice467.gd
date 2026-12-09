extends "res://tests/drive_slice326.gd"
# Slice 467 (review r2 #19): delivery quests are abolished; a gather type takes
# their place, fed by enemy drops at victory.
#   xvfb-run -a godot --path godot res://tests/drive_slice467.tscn

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	main.route_test = true
	_party_of_three({"ch01.exam_announced": true})
	await _field("forest", Vector2i(24, 34))
	_start_fight("enemy.forest_wolf")
	_check("the wolf carries its drop into the battle", str(main.battle_core.enemies[0].get("drop_item", "")) == "item.wolf_fang")
	for enemy in main.battle_core.enemies:
		enemy.hp = 0
		enemy["drop_chance"] = 1.0 # the roll itself is chance; the wiring is what is checked here
	var lines: Array[String] = main._record_drops()
	_check("a beaten wolf drops a fang and says so", int(GameState.data.inventory.get("item.wolf_fang", 0)) == 1 and lines.size() == 1 and lines[0].contains("森狼の牙"))
	print("Slice 467 drive done: ", failures, " failure(s)")
	get_tree().quit(1 if failures > 0 else 0)
