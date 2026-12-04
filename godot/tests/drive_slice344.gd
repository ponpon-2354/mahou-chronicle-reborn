extends "res://tests/drive_slice326.gd"
# Slice 3.44: the 飛空艇港 and the way home: walk to the port -> board the airship -> flight over the land -> "1ヶ月後" -> the second term.
#   xvfb-run -a godot --path godot res://tests/drive_slice344.tscn [-- --shots=/some/existing/dir]

const Campus = preload("res://scripts/core/campus.gd")
const CampusMap = preload("res://scripts/ui/campus_map.gd")

var said: Array[String] = []

func _goal() -> String:
	return Campus.objective(GameState.data.flags, int(GameState.data.day), GameState.data.quests, GameState.data.party).text

# Talks to the gate and returns what was said in the one window.
func _talk() -> Array:
	said.clear()
	var line: Array = []
	main.field_map.interact()
	await _wait(0.5)
	if main.dialogue_box != null:
		line.append(main.dialogue_full_text)
		for i in range(2):
			if main.dialogue_box != null: main._dialogue_tap()
			await _wait(0.2)
	return line

func _walk(direction: String, steps: int) -> void:
	for i in range(steps):
		main.field_map.move_dir(direction)
		await _wait(0.35)

# The moored small ships, by node name.
func _small_ships() -> Array:
	return [1, 2, 3, 4, 5, 6].filter(func(i): return main.field_map.get_node_or_null("AirshipSmall%d" % i) != null)

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	Engine.time_scale = 3.0
	main.runner.say.connect(func(_s, t): said.append(t))
	var term := FREE.merged({"ch01.exam_announced": true, "ch01.exam.passed": true, "ch01.forest_resolved": true, "ch01.report_done": true, "ch01.term_rested": true})

	# before the end of the term: on foot from the 寮エリア, the gate gives only an ordinary line
	_party_of_three(term)
	await _field("out_dorm", Vector2i(62, 28))
	await _walk("right", 2)
	await _wait(0.8)
	_check("walk: the east road of the 寮エリア leads to the port (%s %s)" % [main.field_map.area_id, main.field_map.cell], main.field_map.area_id == "out_port" and main.field_map.cell == Vector2i(1, 15))
	await _walk("left", 1)
	await _wait(0.8)
	_check("walk: and back (%s %s)" % [main.field_map.area_id, main.field_map.cell], main.field_map.area_id == "out_dorm" and main.field_map.cell == Vector2i(63, 28))
	await _walk("right", 1)
	await _wait(0.8)
	await _walk("right", 28) # along the apron to the guard house, then around it on the south row
	await _walk("down", 3)
	await _walk("right", 23)
	await _walk("up", 7)
	_check("walk: up the gangway to the gate (%s)" % main.field_map.cell, main.field_map.cell == Vector2i(52, 11))
	var line: Array = await _talk()
	_check("before term1_done: only a line %s" % [line], line.size() == 1 and line[0].contains(DataDB.text("port.closed")) and not main.runner.active and not GameState.data.flags.has("ch01.second_term"))

	# the end of the term: the goal and the map point at the port
	_party_of_three(term.merged({"ch01.term1_done": true}))
	await _field("out_port", Vector2i(2, 15))
	_check("term done: goal is the airship (%s)" % _goal(), _goal() == "飛空艇乗り場へ行こう")
	await _shot("port_west")
	await _field("out_port", Vector2i(52, 16))
	await _shot("port_ships")
	main.field_command.show_map(0)
	await _wait(0.2)
	var view = main.dialogue_box.find_child("CampusMap", true, false)
	var list: Array = Campus.boxes(0)
	var at := CampusMap.box_of(list, view.target)
	_check("map: 飛空艇港 is on the campus page, with the dot and the flag", view.here == "out_port" and view.target == "out_port" and at >= 0 and list[at][0] == "飛空艇港")
	view.set_process(false); view.clock = 0.0; view.queue_redraw()
	await _wait(0.1)
	await _shot("map")
	main.field_command.close()
	await _wait(0.2)

	# Slice 3.61: six small berths and two large ones, all reachable on foot; only the academy's ships are moored.
	await _field("out_port", Vector2i(2, 18))
	await _walk("right", 41)
	await _walk("down", 7)
	_check("berths: along the apron to the 4th pier (%s)" % main.field_map.cell, main.field_map.cell == Vector2i(43, 25))
	for x in [56, 69]:
		await _field("out_port", Vector2i(x, 18))
		await _walk("down", 7)
		_check("berths: the pier at x %d (%s)" % [x, main.field_map.cell], main.field_map.cell == Vector2i(x, 25))
	await _shot("port_east_piers")
	await _field("out_port", Vector2i(150, 13))
	await _walk("up", 3)
	_check("berths: the empty large berth ends over the sky (%s)" % main.field_map.cell, main.field_map.cell == Vector2i(150, 11))
	await _shot("port_east_gate")
	_check("berths: one large ship and three small ones %s" % [_small_ships()], main.field_map.get_node_or_null("AirshipLarge") != null and _small_ships() == [1, 2, 3])
	_party_of_three(term.merged({"ch01.term1_done": true, "ch01.bond_crashed": true}))
	await _field("out_port", Vector2i(2, 15))
	_check("berths: after the crash, two small ones %s" % [_small_ships()], _small_ships() == [1, 2])
	_party_of_three(term.merged({"ch01.term1_done": true}))

	# boarding, through to the room
	await _field("out_port", Vector2i(52, 12))
	main.field_map.move_dir("up")
	await _wait(0.5)
	var day := int(GameState.data.day)
	said.clear()
	await _shot("port_gate")
	main.field_map.interact()
	await _wait(0.5)
	_check("gate: the departure starts", main.runner.active and main.runner.current_event == "departure")
	var caption := ""
	var caption_dark := false
	var flew := false
	var talk_shot := false
	var flying_shot := false
	var scene_time := 0.0
	var scene_clock := 0.0
	var scene_before_dark := false
	var flight_shot := false
	for i in range(1200):
		await _wait(0.05)
		var label = main.fade_curtain.get_node_or_null("Caption") if is_instance_valid(main.fade_curtain) else null
		if label != null and caption == "":
			caption = label.text
			caption_dark = main.fade_curtain.modulate.a > 0.99 and int(GameState.data.day) == day
			await _shot("month_later")
		var scene = main.field_map.get_node_or_null("FlightScene")
		if scene != null:
			if caption == "": scene_before_dark = true
			scene_clock = scene.clock
			if main.dialogue_box == null and not is_instance_valid(main.fade_curtain): scene_time = scene.clock
			if not flight_shot and scene.clock > 2.0:
				flight_shot = true
				await _shot("flight")
		var ship = main.field_map.get_node_or_null("AirshipLarge")
		if not flew and ship != null and ship.modulate.a < 0.9:
			flew = true
		if main.dialogue_box != null:
			main.dialogue_visible_chars = main.dialogue_full_text.length(); main.dialogue_body.text = main.dialogue_full_text
			await _wait(0.7)
			if not talk_shot:
				talk_shot = true
				await _shot("farewell")
			if main.dialogue_full_text.contains(DataDB.text("departure.fly")): await _shot("departed")
			if main.dialogue_full_text.contains(DataDB.text("departure.back")): await _shot("second_term_room")
			main._dialogue_tap()
		elif not flying_shot and ship != null and ship.position.x > 30: # moored at x 8: just under way
			flying_shot = true
			await _shot("flying")
		elif not main.runner.active:
			break
	var wanted: Array = ["mi01", "m1", "m2", "mi02", "aboard", "fly", "back"].map(func(k): return DataDB.text("departure." + k))
	# Slice 3.52: then the headmaster's words in the hall.
	for i in range(1, 7): wanted.append(DataDB.text("term2_open.al0%d" % i))
	# Slice 3.53: then Mira's note to all first years.
	for i in range(1, 5): wanted.append(DataDB.text("term2_open.mira0%d" % i))
	_check("departure: the lines in order (%d)" % said.size(), said.size() == wanted.size() and said[0] == wanted[0] and said[3] == wanted[3] and said[-1] == wanted[-1])
	_check("departure: the ship flies away", flew)
	_check("departure: the flight over the land, a few seconds (%.1f, %.1f in all)" % [scene_time, scene_clock], scene_before_dark and scene_time > 3.0)
	_check("departure: '%s' on the dark screen, before the days pass" % caption, caption == "―― 1ヶ月後 ――" and caption_dark)
	await _wait(0.6)
	_check("after: second term, 30 days later (%d -> %d)" % [day, GameState.data.day], GameState.data.flags.get("ch01.second_term", false) and int(GameState.data.day) == day + 30)
	_check("after: in the hall, after the assembly (%s %s)" % [main.field_map.area_id, main.field_map.cell], main.field_map.area_id == "hall_main" and main.field_map.cell == Vector2i(15, 10))
	_check("after: the goal (%s) and its banner" % _goal(), _goal() == "大会に向けて、呪文を2つ受講しよう" and is_instance_valid(main.objective_banner) and main.objective_banner.get_child(0).text.contains(_goal()))
	_check("after: the flight picture is gone", main.field_map.get_node_or_null("FlightScene") == null)
	_check("after: the staged crowd is cleared", not main.field_map.stage_points.has("headmaster") and main.field_map.get_node_or_null("Stage_headmaster") == null)
	_check("after: the curtain is gone and the controls are back", not is_instance_valid(main.fade_curtain) and not main.runner.active and main.field_controls[0].visible)
	var saved = SaveManager.core.load_game("save_auto")
	_check("after: the autosave has the second term, the day and the hall", saved != null and saved.flags.get("ch01.second_term", false) and int(saved.day) == day + 30 and saved.area == "hall_main")

	# back at the port in the second term: nothing starts again
	await _field("out_port", Vector2i(52, 12))
	main.field_map.move_dir("up")
	await _wait(0.5)
	line = await _talk()
	_check("second term: the ship is moored, no second departure %s" % [line], line.size() == 1 and line[0].contains(DataDB.text("port.moored")) and not main.runner.active)

	print("Slice 3.44 drive done: ", failures, " failure(s)")
	get_tree().quit(1 if failures > 0 else 0)
