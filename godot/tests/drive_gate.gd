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

func _run() -> void:
	var main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(1.0).timeout
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	for member in GameState.data.party:
		member.joined = true
	GameState.data.flags["ch01.fire_learned"] = true
	GameState.data.flags["ch01.tour_done"] = true
	GameState.data.flags["ch01.exam_announced"] = true
	# the front morning talk (day 2) is a trigger; this test is about the gates, so it is already seen
	GameState.data.flags["ch01.m1_met_yard"] = true
	GameState.data.day = 2
	main._clear()
	main._setup_field_map("m1_lobby", Vector2i(15, 14))
	await get_tree().create_timer(1.0).timeout
	# --- Test A: hold UP through the whole transition into the front (out_front).
	# Arrival spawn (20,8) is two cells below the lobby door (20,6). With the
	# fade-in movement lock, the held key must only start moving after the
	# transition completes, then step onto the door and transition properly.
	main._on_field_transition("out_front", Vector2i(20, 8))
	_key(KEY_UP, true)
	await get_tree().create_timer(1.4).timeout
	_key(KEY_UP, false)
	await get_tree().create_timer(1.6).timeout
	print("A: area=", main.field_map.area_id, " cell=", main.field_map.cell)
	_check("A: door stepped on after fade-in transitions back to the lobby", main.field_map.area_id == "m1_lobby")
	# --- Setup for B/C: the front just west of the forest gate (40,20), exam not announced.
	GameState.data.flags["ch01.exam_announced"] = false
	main._clear()
	main._setup_field_map("out_front", Vector2i(39, 20))
	await get_tree().create_timer(1.0).timeout
	var fm = main.field_map
	# --- Test C: a same-frame tap (press+release) still moves one cell.
	_key(KEY_LEFT, true)
	_key(KEY_LEFT, false)
	await get_tree().create_timer(0.6).timeout
	print("C: cell=", fm.cell)
	_check("C: same-frame tap moves one cell west via queue", fm.cell == Vector2i(38, 20))
	fm.move_dir("right")
	await get_tree().create_timer(0.4).timeout
	_check("C: returned to gate approach (39,20)", fm.cell == Vector2i(39, 20))
	# --- Test B: forest guard rolls the leader back off the gate cell.
	fm.move_dir("right")
	await get_tree().create_timer(0.3).timeout
	print("B: after guard cell=", fm.cell, " area=", fm.area_id)
	_check("B: guard rejection rolls back to (39,20)", fm.cell == Vector2i(39, 20) and fm.area_id == "out_front")
	# The guard message locks movement until it is closed.
	fm.move_dir("down")
	await get_tree().create_timer(0.3).timeout
	_check("B: movement is locked while the guard message is open", fm.cell == Vector2i(39, 20))
	main.dialogue_box.free()
	main.dialogue_box = null
	GameState.data.flags["ch01.exam_announced"] = true
	fm.move_dir("right")
	await get_tree().create_timer(1.6).timeout
	print("B: after allowed cell=", main.field_map.cell, " area=", main.field_map.area_id)
	_check("B: gate works once the exam is announced", main.field_map.area_id == "forest")
	print("Gate drive done: ", failures, " failure(s)")
	get_tree().quit(failures)
