extends "res://tests/drive_slice323d.gd"
# Slice 3.40: a pair in the real battle screen. Two of one kind are two enemies (ids, names, targets), the forest
# makes its enemies stronger and other places do not, and the quest board counts both.
#   xvfb-run godot --path godot res://tests/drive_slice340.tscn -- --shots=/some/existing/dir

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	await _load(FREE.merged({"ch01.exam_announced": true}), "school", {}, BEN_BASE)
	var wolf: Dictionary = DataDB.get_record("enemy.forest_wolf")
	for place in [["forest_deep", Vector2i(20, 26), 5, 16], ["cave_b2", Vector2i(7, 21), 0, 0]]:
		var id := "enemy.forest_wolf" if place[0] == "forest_deep" else "enemy.rock_beetle"
		var record: Dictionary = DataDB.get_record(id)
		main._clear()
		main._setup_field_map(place[0], place[1])
		await _wait(0.5)
		main._start_battle([id, id], {})
		await _wait(1.0)
		var foes: Array = main.battle_core.enemies
		_check("%s: two of a kind have their own ids and names (%s, %s)" % [place[0], foes[0].name, foes[1].name],
			foes[0].id != foes[1].id and foes[0].name == "%s A" % record.name and foes[1].name == "%s B" % record.name)
		_check("%s: attack %d and HP %d" % [place[0], foes[1].attack, foes[1].max_hp],
			int(foes[1].attack) == int(record.attack) + int(place[2]) and int(foes[1].max_hp) == int(record.hp) + int(place[3]))
		_check("%s: both are on the stage" % place[0], main.battle_enemy_nodes.size() == 2)
		await _shot("pair_%s" % place[0])
		var quest := {"id": "quest.test340", "name": "テスト", "target_enemy": id, "target_count": 2}
		GameState.data.quests[quest.id] = {"state": QuestLog.ACTIVE, "count": 0}
		for foe in foes: foe.hp = 0
		QuestLog.record_victory(GameState.data, foes, [quest])
		_check("%s: the quest counts both (%d)" % [place[0], QuestLog.count_of(GameState.data, quest.id)], QuestLog.count_of(GameState.data, quest.id) == 2)
		GameState.data.quests.erase(quest.id)
	print("Slice 3.40 drive done: ", failures, " failure(s)")
	get_tree().quit(1 if failures > 0 else 0)
