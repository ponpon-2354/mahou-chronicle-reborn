extends Node

var failures := 0

func _ready() -> void:
	call_deferred("_run")

func _check(label: String, passed: bool) -> void:
	print(("PASS: " if passed else "FAIL: ") + label)
	if not passed:
		failures += 1

func _key(keycode: int, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.pressed = pressed
	Input.parse_input_event(ev)

func _hold(keycode: int, seconds: float) -> void:
	_key(keycode, true)
	await get_tree().create_timer(seconds).timeout
	_key(keycode, false)
	await get_tree().create_timer(0.1).timeout

func _run() -> void:
	var main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(1.0).timeout
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	for member in GameState.data.party:
		member.joined = member.id == "student.0"
	GameState.data.flags["ch01.tour_done"] = true
	GameState.data.day = 2
	main._clear()
	main._setup_field_map("cls_01", Vector2i(7, 11))
	await get_tree().create_timer(1.0).timeout
	var fm = main.field_map
	_check("classroom: leader valid after setup", is_instance_valid(fm.leader))
	# A save standing inside the classroom: the first step starts the lesson (slice 3.16).
	await _hold(KEY_LEFT, 0.3)
	await get_tree().create_timer(0.5).timeout
	_check("classroom: lesson starts without examining anything", main.runner.active and main.runner.current_event == "lesson" and main.dialogue_box != null)
	# Advance dialogue by pressing the ▼ button until the event finishes.
	for i in range(80):
		if GameState.data.flags.get("ch01.lesson_done", false) and not main.runner.active and main.dialogue_box == null:
			break
		var btn = _find_button(main, "▼")
		if btn != null:
			btn.pressed.emit()
		await get_tree().create_timer(0.4).timeout
	_check("classroom: lesson completed, fire learned", GameState.data.flags.get("ch01.fire_learned", false) and GameState.data.flags.get("ch01.lesson_done", false))
	_check("classroom: male companion joined (party of 2)", GameState.data.party[1].joined and not GameState.data.party[2].joined)
	await get_tree().create_timer(1.0).timeout
	fm = main.field_map # the map is rebuilt when the event ends
	# Slice 3.21: the practical briefing starts by itself with the first step after the lesson.
	await _hold(KEY_LEFT, 0.3)
	await get_tree().create_timer(0.5).timeout
	_check("classroom: the briefing starts by itself", main.runner.active and main.runner.current_event == "practical_brief")
	for i in range(120):
		if GameState.data.flags.get("ch01.practical_briefed", false) and not main.runner.active and main.dialogue_box == null:
			break
		var btn = _find_button(main, "▼")
		if btn != null:
			btn.pressed.emit()
		await get_tree().create_timer(0.4).timeout
	_check("classroom: briefing done, party of 3", GameState.data.party[2].joined)
	await get_tree().create_timer(1.0).timeout
	fm = main.field_map
	await _goto(main, Vector2i(7, 11))
	# Walk west along row 11 using real key holds.
	for i in range(5):
		await _hold(KEY_LEFT, 0.3)
	print("after west walk cell=", fm.cell, " walking=", fm.walking, " pending=", fm.pending_transition)
	_check("classroom: key-hold walk west moved leader", fm.cell.x < 7)
	# Go north then west toward Mira's south cell (12,5).
	for i in range(2):
		await _hold(KEY_UP, 0.3)
	for i in range(3):
		await _hold(KEY_LEFT, 0.3)
	print("near mira cell=", fm.cell)
	# From wherever we are, try all four directions; at least one must move.
	var start_cell: Vector2i = fm.cell
	var moved_any := false
	for kc in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
		await _hold(kc, 0.35)
		if fm.cell != start_cell:
			moved_any = true
			break
	_check("classroom: not trapped near Mira (some direction moves)", moved_any)
	# Drive to (7,5): south of Mira's desk (7,4). Back to the open row 11 first, then straight up the aisle.
	await _goto(main, Vector2i(1, 11))
	await _goto(main, Vector2i(7, 11))
	await _goto(main, Vector2i(7, 5))
	_check("classroom: reached (7,5) in front of Mira's desk", fm.cell == Vector2i(7, 5))
	print("after lesson cell=", fm.cell, " area=", fm.area_id, " leader_valid=", is_instance_valid(fm.leader))
	# Leave by the south door (7,12) to the west corridor, with the full party.
	await _goto(main, Vector2i(7, 11))
	_check("classroom: back at the door cell (7,11)", fm.cell == Vector2i(7, 11))
	fm.move_dir("down")
	await get_tree().create_timer(1.0).timeout
	_check("classroom: south door exits to the west corridor with party", main.field_map.area_id == "m1_west")
	# The rest of the route needs the full party and an announced exam.
	GameState.data.party[2].joined = true
	GameState.data.flags["ch01.exam_announced"] = true
	# Continue: lobby south door -> the front -> east gate -> forest.
	await _goto(main, Vector2i(73, 2))
	await _goto(main, Vector2i(73, 6))
	await _goto(main, Vector2i(74, 6))
	await get_tree().create_timer(1.2).timeout
	_check("corridor: east end reaches the lobby", main.field_map.area_id == "m1_lobby")
	await _goto(main, Vector2i(15, 24))
	await get_tree().create_timer(1.2).timeout
	_check("lobby: south door reaches the front (out_front)", main.field_map.area_id == "out_front")
	# the tower block (27-39, 12-18) blocks the straight line, so go round it along row 20
	await _goto(main, Vector2i(25, 20))
	await _goto(main, Vector2i(39, 30))
	print("at gate approach cell=", main.field_map.cell, " exam_announced=", GameState.data.flags.get("ch01.exam_announced", false))
	for i in range(4):
		await _hold(KEY_RIGHT, 0.25)
		if main.field_map.area_id == "out_east": break
	await _goto(main, Vector2i(39, 28))
	for i in range(4):
		await _hold(KEY_RIGHT, 0.25)
		if main.field_map.area_id == "forest":
			break
	_check("front: east gate reaches forest with party (key holds)", main.field_map.area_id == "forest")
	print("Classroom drive done: ", failures, " failure(s)")
	get_tree().quit(failures)

func _goto(main, target: Vector2i) -> void:
	var fm = main.field_map
	var area0: String = fm.area_id
	for i in range(200):
		if fm.cell == target or fm.area_id != area0:
			return
		var d := ""
		if fm.cell.x < target.x: d = "right"
		elif fm.cell.x > target.x: d = "left"
		elif fm.cell.y < target.y: d = "down"
		else: d = "up"
		fm.move_dir(d)
		for j in range(20):
			await get_tree().create_timer(0.1).timeout
			if not fm.walking and not fm.pending_transition:
				break
		if fm.pending_transition or fm.area_id != area0:
			# A door was taken: let the fade finish, then stop walking toward the old target.
			for k in range(60):
				await get_tree().create_timer(0.1).timeout
				if not fm.pending_transition and fm.area_id != area0: break
			return

func _find_button(node: Node, text: String) -> Button:
	if node is Button and node.text == text:
		return node
	for child in node.get_children():
		var found := _find_button(child, text)
		if found != null:
			return found
	return null
