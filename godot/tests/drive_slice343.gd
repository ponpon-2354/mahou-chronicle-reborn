extends "res://tests/drive_slice326.gd"
# Slice 3.43: the end of the first term: report -> rest in the dorm -> the assembly in the hall -> to the airship.
#   xvfb-run -a godot --path godot res://tests/drive_slice343.tscn [-- --shots=/some/existing/dir]

const Campus = preload("res://scripts/core/campus.gd")

var said: Array[String] = []

func _goal() -> String:
	return Campus.objective(GameState.data.flags, int(GameState.data.day), GameState.data.quests, GameState.data.party).text

func _banner(text: String) -> bool:
	var banner = main.objective_banner
	return is_instance_valid(banner) and banner.visible and banner.get_child(0).text.contains(text)

func _sleep_once() -> void:
	await _field("d1_203")
	said.clear()
	main._on_field_interaction("dorm", "dorm")
	await _wait(0.5)
	main._dialogue_tap()
	await _wait(0.3)
	_button(main.dialogue_box, "寝る（翌日へ）").pressed.emit()
	await _wait(0.5)
	await _play("sleep")
	await _wait(0.6)

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	Engine.time_scale = 3.0
	main.runner.say.connect(func(_s, t): said.append(t))

	# before the report, the new scenes do not touch anything
	var passed := FREE.merged({"ch01.exam_announced": true, "ch01.exam.passed": true, "ch01.forest_resolved": true})
	_party_of_three(passed)
	await _sleep_once()
	_check("before the report: sleeping marks no rest, the goal is still the report %s" % [said], not GameState.data.flags.has("ch01.term_rested") and _goal().contains("試験の結果を報告"))
	_check("before the report: the morning line has no day number", said.any(func(t): return t.contains("朝になった")) and not said.any(func(t): return t.contains("日目")))

	# the report, through to the card and back to walking
	await _field("m1_west")
	await main._on_field_transition("cls_01", Vector2i(7, 11))
	await _wait(0.6)
	_check("report: starts", main.runner.active and main.runner.current_event == "report")
	await _play("report")
	await _wait(0.6)
	_check("report: done, goal is rest (%s)" % _goal(), GameState.data.flags.get("ch01.report_done", false) and _goal() == "寮で休もう")
	_button(main, "学院を歩く").pressed.emit()
	await _wait(0.5)
	_check("report: the banner says to rest in the dorm", _banner("寮で休もう"))
	await _shot("goal_rest")

	# the hall before resting: no assembly yet
	await _field("m1_west")
	await main._on_field_transition("hall_main", Vector2i(29, 20))
	await _wait(0.5)
	_check("hall before resting: nothing starts", not main.runner.active)

	# a save loaded here keeps the goal; then sleep
	var day := int(GameState.data.day)
	await _sleep_once()
	_check("sleep: the next day, goal is the assembly (%s)" % _goal(), int(GameState.data.day) == day + 1 and _goal() == "ホールの集会に参加しよう")
	_check("sleep: the morning line names the assembly, no day number %s" % [said], said.any(func(t): return t.contains("朝になった") and t.contains("ホールの集会に参加しよう")) and not said.any(func(t): return t.contains("日目")))
	_check("sleep: the banner says to go to the assembly", _banner("ホールの集会に参加しよう"))
	var saved = SaveManager.core.load_game("save_auto")
	_check("sleep: the autosave has the rest", saved != null and saved.flags.get("ch01.term_rested", false))

	# into the hall: the assembly starts by itself
	await _field("m1_west")
	said.clear()
	await main._on_field_transition("hall_main", Vector2i(29, 20))
	await _wait(0.5)
	var started: bool = main.runner.active and main.runner.current_event == "term_end"
	_check("hall: the assembly starts by itself", started)
	if started:
		for i in range(60):
			if main.dialogue_box != null: break
			await _wait(0.2)
		var points: Dictionary = main.field_map.stage_points
		_check("hall: the headmaster and the freshmen are there, the party of three", ["headmaster", "roy", "neri", "s1", "s7"].all(func(id): return points.has(id) and points[id].visible)
			and main.field_map.followers.size() == 2 and main.field_map.followers.all(func(s): return s.visible))
		await _shot("term_end")
		# Slice 3.69d: the crowd leaves while the curtain is fully black.
		var cleared: Array = []
		var watch := func(): cleared.append(is_instance_valid(main.fade_curtain) and main.fade_curtain.modulate.a > 0.99 and main.runner.active)
		main.runner.stage_clear_requested.connect(watch)
		await _play("term_end")
		await _wait(0.6)
		main.runner.stage_clear_requested.disconnect(watch)
		_check("hall: the crowd is cleared once, under the black curtain %s" % [cleared], cleared == [true])
		_check("hall: after it, no crowd, no curtain, controls back", not main.field_map.stage_points.has("headmaster") and not is_instance_valid(main.fade_curtain) and main.field_controls[0].visible)
		var wanted: Array = [1, 2, 3, 4].map(func(i): return DataDB.text("term_end.al%02d" % i))
		_check("hall: the headmaster's four lines in order %s" % [said], said == wanted)
		_check("hall: flag, goal is the airship (%s)" % _goal(), GameState.data.flags.get("ch01.term1_done", false) and _goal() == "飛空艇乗り場へ行こう" and not main.runner.active)
		_check("hall: the banner says to go to the airship", _banner("飛空艇乗り場へ行こう"))
		saved = SaveManager.core.load_game("save_auto")
		_check("hall: the autosave has the term done", saved != null and saved.flags.get("ch01.term1_done", false))
		await main._on_field_transition("m1_west", Vector2i(1, 6))
		await main._on_field_transition("hall_main", Vector2i(29, 20))
		await _wait(0.5)
		_check("hall: it does not come again", not main.runner.active)

	# a save made after the report, before this slice: rest first, as above
	_party_of_three(passed.merged({"ch01.report_done": true}))
	await _field("hall_main", Vector2i(29, 20))
	main._check_triggers()
	_check("older save after the report: goal is rest, no assembly yet", _goal() == "寮で休もう" and not main.runner.active)

	print("Slice 3.43 drive done: ", failures, " failure(s)")
	get_tree().quit(1 if failures > 0 else 0)
