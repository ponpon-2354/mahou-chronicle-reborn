extends "res://tests/drive_slice347.gd"
# Slice 3.59a (replaces the 3.48 courtyard bond scene): the call to the meeting room, a night in the dorm,
# the port, the small ship's trouble and the landing in the forest. Run with [-- --shots=/absolute/path].

var heard: Array = []

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): tournament_shot_dir = arg.trim_prefix("--shots=")
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	Engine.time_scale = 3.0
	main.runner.say.connect(func(speaker, text): heard.append([speaker, text]))
	_party_of_three(_term2({"ch01.tournament_done": true, "ch01.tour_done": true, "ch01.lesson_done": true,
		"ch01.practical_briefed": true, "ch01.cave_done": true, "ch01.free_started": true}))
	GameState.data.inventory["item.return_feather"] = 1

	await _field("arena")
	await main._on_event_finished("tournament_round6")
	_check("after the tournament: alone, goal is the meeting room (%s)" % _goal(),
		main.field_map.party_sprites.size() == 1 and _goal() == "教員会議室へ行こう")
	await _enter("out_port", Vector2i(20, 17))
	_check("the port does nothing before the call", not main.runner.active)

	await _enter("meeting", Vector2i(11, 8))
	_check("entering the meeting room starts the call", main.runner.current_event == "bond_call")
	await _play_through("call")
	_check("call: Mira explains the errand", _heard("bond.call") and _heard("bond.errand") and _heard("bond.chosen") and _heard("bond.tomorrow"))
	_check("call: flags and dorm goal (%s)" % _goal(), _flag("ch01.bond_called") and not _flag("ch01.bond_ready")
		and not _flag("ch01.bond_done") and _goal() == "寮で休んで、出発の朝を迎えよう")
	await _enter("out_port", Vector2i(20, 17))
	_check("the port does nothing before sleeping", not main.runner.active)

	await _field("d1_203", Vector2i(2, 3))
	main._on_field_interaction("dorm", "dorm")
	await _play_through("sleep")
	_check("sleep: ready, goal is the port (%s)" % _goal(), _flag("ch01.bond_ready") and _goal() == "飛空艇港へ行こう")

	await _enter("out_port", Vector2i(20, 17))
	_check("the port starts the departure", main.runner.current_event == "bond_flight")
	await _play_through("flight")
	_check("flight: lines of Six, Ben and Chloe", _heard("bond.six_depart") and _heard("bond.six_trouble")
		and _heard("bond.landed_ben") and _heard("bond.six_stop") and _heard("bond.landed_chloe"))
	_check("crash site: forest_heart (15,9), got %s %s" % [main.field_map.area_id, main.field_map.cell],
		main.field_map.area_id == "forest_heart" and main.field_map.cell == Vector2i(15, 9))
	_check("crash site: three in the party", main.field_map.party_sprites.size() == 3
		and GameState.data.is_present(1) and GameState.data.is_present(2))
	_check("crash: flags and forest goal (%s)" % _goal(), _flag("ch01.bond_crashed") and not _flag("ch01.bond_done")
		and _goal() == "森を抜けて学院を目指そう")
	await _shot("crash_site")

	await _field("forest_heart", Vector2i(18, 10))
	_check("rebuilt map: still three, Six lies there", main.field_map.party_sprites.size() == 3
		and main.field_map.npc_sprites.any(func(entry): return entry.kind == "npc.madou6"))
	heard.clear()
	main._on_field_interaction("npc", "npc.madou6")
	await _wait(0.5)
	_check("talking to Six", main.dialogue_box != null and main.dialogue_full_text.contains(DataDB.text("bond.six_stop")))
	await _field("forest_heart", Vector2i(15, 9))
	main.dialogue_box = null
	main.field_command._use_return_feather()
	await _wait(0.4)
	_check("the return feather does not skip the walk home", main.field_map.area_id == "forest_heart"
		and int(GameState.data.inventory["item.return_feather"]) == 1)
	await _field("forest", Vector2i(24, 34))
	await main._on_field_transition("out_east", Vector2i(39, 28))
	_check("the way out of the forest is closed for now", main.field_map.area_id == "forest")

	print("Slice 3.59a drive done: ", failures, " failure(s)")
	get_tree().quit(1 if failures > 0 else 0)

func _enter(area: String, spawn: Vector2i) -> void:
	main.dialogue_box = null
	await main._on_field_transition(area, spawn)
	await _wait(0.4)

func _play_through(label: String) -> void:
	var shot_keys := ["bond.errand", "bond.six_depart", "bond.six_trouble", "bond.landed_chloe"]
	for i in range(1500):
		await _wait(0.05)
		if main.dialogue_box != null:
			var next: Button = _button(main.dialogue_box, "▼")
			if next == null:
				_button(main.dialogue_box, "寝る（翌日へ）").pressed.emit()
				continue
			main.dialogue_visible_chars = main.dialogue_full_text.length(); main.dialogue_body.text = main.dialogue_full_text
			await _wait(0.7) # the camera settles
			for key in shot_keys:
				if main.dialogue_full_text.contains(DataDB.text(key).left(8)): await _shot(key.trim_prefix("bond."))
			main._dialogue_tap()
		elif not main.runner.active:
			return
	_check("%s: event finishes" % label, false)

func _flag(id: String) -> bool:
	return GameState.data.flags.get(id, false)

func _heard(key: String) -> bool:
	return heard.any(func(line): return line[1] == DataDB.text(key))
