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
	main._setup_field_map("classroom", Vector2i(21, 7))
	await get_tree().create_timer(1.0).timeout
	var fm = main.field_map
	_check("classroom: leader valid after setup", is_instance_valid(fm.leader))
	# Walk west along row 7 to (15,7) using real key holds.
	for i in range(6):
		await _hold(KEY_LEFT, 0.3)
	print("after west walk cell=", fm.cell, " walking=", fm.walking, " pending=", fm.pending_transition)
	_check("classroom: key-hold walk west moved leader", fm.cell.x < 21)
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
	# Drive to (13,4): east of Mira. Use move_dir stepping for precision.
	await _goto(main, Vector2i(13, 4))
	_check("classroom: reached (13,4) east of Mira", fm.cell == Vector2i(13, 4))
	# Face west and press Enter to start the lesson.
	fm.move_dir("left")
	await get_tree().create_timer(0.3).timeout
	_key(KEY_ENTER, true)
	await get_tree().create_timer(0.1).timeout
	_key(KEY_ENTER, false)
	await get_tree().create_timer(0.5).timeout
	_check("classroom: lesson dialogue opened", main.dialogue_box != null)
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
	fm = main.field_map
	print("after lesson cell=", fm.cell, " area=", fm.area_id, " leader_valid=", is_instance_valid(fm.leader))
	# Exit east to the hall with the full party: east along row 4 to the wall,
	# south to the door row (7), then east through the door — using key holds.
	await _goto(main, Vector2i(22, 4))
	for i in range(12):
		if fm.cell.y >= 7:
			break
		await _hold(KEY_DOWN, 0.18)
	print("on door row cell=", fm.cell)
	_check("classroom: reached door row (22,7)", fm.cell == Vector2i(22, 7))
	for i in range(6):
		await _hold(KEY_RIGHT, 0.18)
		if main.field_map.area_id == "hall":
			break
	_check("classroom: east door exits to hall with party", main.field_map.area_id == "hall")
	# The rest of the route needs the full party and an announced exam.
	GameState.data.party[2].joined = true
	GameState.data.flags["ch01.exam_announced"] = true
	# Continue: hall south door -> courtyard -> north-east gate -> forest.
	await _goto(main, Vector2i(2, 14))
	await _goto(main, Vector2i(15, 14))
	await _goto(main, Vector2i(15, 16))
	_check("hall: south door reaches courtyard", main.field_map.area_id == "courtyard")
	await _goto(main, Vector2i(23, 2))
	print("at gate approach cell=", main.field_map.cell, " exam_announced=", GameState.data.flags.get("ch01.exam_announced", false))
	for i in range(4):
		await _hold(KEY_UP, 0.25)
		if main.field_map.area_id == "forest":
			break
	_check("courtyard: north gate reaches forest with party (key holds)", main.field_map.area_id == "forest")
	print("Classroom drive done: ", failures, " failure(s)")
	get_tree().quit(failures)

func _goto(main, target: Vector2i) -> void:
	var fm = main.field_map
	for i in range(40):
		if fm.cell == target:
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

func _find_button(node: Node, text: String) -> Button:
	if node is Button and node.text == text:
		return node
	for child in node.get_children():
		var found := _find_button(child, text)
		if found != null:
			return found
	return null
