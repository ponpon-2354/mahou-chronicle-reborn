extends "res://tests/drive_slice347.gd"
# Slice 3.48: post-tournament bond scene, result dialogue, and the year-end exam announcement.

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	Engine.time_scale = 3.0
	for route in [
		["champion", {"ch01.tm_round6_done": true}, "bond.result_won"],
		["ben-loss", {"ch01.tm_round2_done": true}, "bond.result_ben"],
		["early-loss", {}, "bond.result_early"]
	]:
		await _route(route[0], route[1], route[2])
	print("Slice 3.48 drive done: ", failures, " failure(s)")
	get_tree().quit(1 if failures > 0 else 0)

func _route(label: String, result_flags: Dictionary, result_key: String) -> void:
	var flags := _term2({"ch01.tournament_done": true}).merged(result_flags)
	_party_of_three(flags)
	await _field("arena")
	await main._on_event_finished("tournament_round6")
	var goal: Dictionary = main.field_command.objective()
	_check("%s: tournament end returns to the courtyard alone and sets the bond goal" % label,
		main.field_map.area_id == "out_front" and main.field_map.party_sprites.size() == 1
		and not GameState.data.is_present(1) and not GameState.data.is_present(2)
		and goal.text == "校庭で3人の絆を深めよう" and goal.area == "out_yard")

	var heard: Array = []
	var watch := func(_speaker: String, text: String): heard.append([main.runner.current_event, text])
	main.runner.say.connect(watch)
	await main._on_field_transition("out_yard", Vector2i(12, 13))
	_check("%s: entering the yard automatically starts the bond event" % label,
		main.field_map.area_id == "out_yard" and main.runner.active and main.runner.current_event == "bond_three")
	_check("%s: companions join only for the bond scene" % label,
		GameState.data.is_present(1) and GameState.data.is_present(2)
		and main.field_map.party_sprites.size() == 3)
	if main.runner.active: await _play("bond_" + label)
	main.runner.say.disconnect(watch)

	var bond_lines: Array = heard.filter(func(line): return line[0] == "bond_three")
	var result_text: String = DataDB.text(result_key)
	goal = main.field_command.objective()
	_check("%s: result-specific bond dialogue (%d lines)" % [label, bond_lines.size()],
		bond_lines.size() >= 12 and bond_lines.size() <= 20
		and bond_lines.any(func(line): return line[1] == result_text))
	_check("%s: bond flag and year-end exam objective" % label,
		GameState.data.flags.get("ch01.bond_done", false)
		and goal.text == "学年末試験に臨もう"
		and not GameState.data.is_present(1) and not GameState.data.is_present(2)
		and not main.runner.active and main.runner.current_event == "bond_exam_notice")
	_check("%s: hall announcement plays without starting the exam" % label,
		main.field_map.area_id == "hall_main"
		and heard.any(func(line): return line[1] == DataDB.text("bond.notice_date"))
		and main.battle_core == null and main.runner.current_event != "exam")
