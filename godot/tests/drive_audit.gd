extends Node

var failures := 0

func _ready() -> void:
	call_deferred("_run")

func _check(label: String, passed: bool) -> void:
	print(("PASS: " if passed else "FAIL: ") + label)
	if not passed:
		failures += 1

func _run() -> void:
	var main = load("res://scenes/Main.tscn").instantiate()
	get_tree().root.add_child(main)
	await get_tree().process_frame
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	for member in GameState.data.party:
		member.joined = true
	GameState.data.day = 2
	for flag in ["ch01.tour_done", "ch01.fire_learned", "ch01.lesson_done", "ch01.practical_briefed", "ch01.exam_announced"]:
		GameState.data.flags[flag] = true
	GameState.data.location = "school"
	# Part 1: BFS audit of every area on a bare field map.
	var MapScript = load("res://scripts/modes/field_map.gd")
	var fm = MapScript.new()
	add_child(fm)
	for area in ["courtyard", "hall", "classroom", "dining", "dorm", "shop", "floor2", "tower", "basement", "forest", "cave"]:
		fm.setup(area)
		await get_tree().process_frame
		var reached := {}
		var queue: Array[Vector2i] = [fm.cell]
		reached[fm.cell] = true
		while not queue.is_empty():
			var c: Vector2i = queue.pop_back()
			for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				var n = c + d
				if n.x < 0 or n.y < 0 or n.x >= fm.map_size.x or n.y >= fm.map_size.y: continue
				if fm.solids.has(n) or reached.has(n): continue
				reached[n] = true
				queue.append(n)
		var unreached: Array[Vector2i] = []
		for y in range(fm.map_size.y):
			for x in range(fm.map_size.x):
				var c = Vector2i(x, y)
				if not fm.solids.has(c) and not reached.has(c): unreached.append(c)
		print("AUDIT ", area, " unreached_walkable=", unreached.size(), " ", unreached)
		var transitions_ok := true
		for t in fm.transitions:
			if not reached.has(t): transitions_ok = false
		_check("audit %s: all transition cells reachable" % area, transitions_ok)
	fm.queue_free()
	await get_tree().process_frame
	# Part 2: party drive through the previously failing routes via Main.
	main._setup_field_map("courtyard", Vector2i(18, 17))
	await _settle(main)
	for i in range(17): await _step(main, "up")
	_check("party: courtyard north door (18,0) reaches hall", main.field_map.area_id == "hall")
	await _step(main, "down")
	_check("party: hall south exit returns to courtyard", main.field_map.area_id == "courtyard")
	for i in range(5): await _step(main, "right")
	for i in range(2): await _step(main, "up")
	_check("party: courtyard north gate (23,0) reaches forest", main.field_map.area_id == "forest")
	_check("party: forest spawn cell is (24,34)", main.field_map.cell == Vector2i(24, 34))
	await _step(main, "down")
	_check("party: forest south exit returns to courtyard", main.field_map.area_id == "courtyard")
	for i in range(5): await _step(main, "left")
	await _step(main, "up")
	_check("party: back in hall for tower route", main.field_map.area_id == "hall")
	for i in range(10): await _step(main, "up")
	await _step(main, "right")
	for i in range(4): await _step(main, "up")
	await _step(main, "left")
	_check("party: hall north stairs reach floor2", main.field_map.area_id == "floor2")
	for i in range(13): await _step(main, "right")
	for i in range(7): await _step(main, "up")
	await _step(main, "right")
	_check("party: floor2 east door reaches tower", main.field_map.area_id == "tower")
	_check("tower: leader cell inside map", main.field_map.cell == Vector2i(1, 10))
	var lp: Vector2 = main.field_map.leader.position
	_check("tower: leader sprite inside map bounds", lp.x >= 0 and lp.y >= 0 and lp.x <= 16 * 16 and lp.y <= 13 * 16 + 16)
	await _step(main, "left")
	_check("tower: west door exits back to floor2", main.field_map.area_id == "floor2")
	main._clear()
	main._setup_field_map("courtyard", Vector2i(33, 5))
	await _settle(main)
	for i in range(2): await _step(main, "right")
	_check("party: courtyard east gate (35,5) reaches the cave", main.field_map.area_id == "cave" and main.field_map.cell == Vector2i(1, 14))
	await _step(main, "left")
	_check("party: cave west exit returns to courtyard (34,5)", main.field_map.area_id == "courtyard" and main.field_map.cell == Vector2i(34, 5))
	print("Audit drive done: ", failures, " failure(s)")
	get_tree().quit(failures)

func _settle(main) -> void:
	for i in range(40):
		if is_instance_valid(main.field_map) and is_instance_valid(main.field_map.leader) and not main.field_transitioning:
			return
		await get_tree().create_timer(0.1).timeout

func _step(main, dir: String) -> void:
	var fm = main.field_map
	if not is_instance_valid(fm): return
	fm.move_dir(dir)
	for i in range(40):
		await get_tree().create_timer(0.1).timeout
		if not is_instance_valid(main.field_map): return
		if not main.field_map.walking and not main.field_map.pending_transition and not main.field_transitioning:
			return
