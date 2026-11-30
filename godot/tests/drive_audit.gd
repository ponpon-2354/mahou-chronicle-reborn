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
	# Every legacy area plus every grid area: the main building (honkan.json, slice 3.12) and the
	# outdoor areas and the annex (annex.json, slice 3.13). honkan_ids holds both kinds of grid area.
	var honkan_ids: Array = []
	for path in ["res://data/maps/honkan.json", "res://data/maps/annex.json", "res://data/maps/dorm.json"]:
		for rec in JSON.parse_string(FileAccess.get_file_as_string(path)):
			honkan_ids.append(str(rec.id))
	var all_areas: Array = ["out_front", "tower", "basement", "forest", "cave"] + honkan_ids
	for area in all_areas:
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
		if not unreached.is_empty(): print("AUDIT ", area, " unreached_walkable=", unreached.size(), " ", unreached)
		var transitions_ok := true
		for t in fm.transitions:
			if not reached.has(t): transitions_ok = false
		# Main-building areas must have every walkable cell connected; the legacy outdoor maps keep the
		# original rule (their decorative flower-bed pockets were never walkable-connected).
		var connected: bool = unreached.is_empty() or not honkan_ids.has(area)
		_check("audit %s: all transition cells reachable and walkable cells connected" % area, transitions_ok and connected)
	# Area graph: starting from the lobby, every grid area and the front must be reachable through the doors.
	var graph_seen := {"m1_lobby": true}
	var todo: Array = ["m1_lobby"]
	while not todo.is_empty():
		var here: String = todo.pop_back()
		fm.setup(here)
		for t in fm.transitions:
			var dest: String = str(fm.transitions[t][0])
			if not graph_seen.has(dest) and (dest in honkan_ids or dest == "out_front"):
				graph_seen[dest] = true
				todo.append(dest)
	var missing: Array = []
	for area in honkan_ids:
		if not graph_seen.has(area): missing.append(area)
	_check("audit grid areas: every area is reachable from the lobby (missing: %s)" % str(missing), missing.is_empty() and graph_seen.has("out_front"))
	await _audit_people(main, fm)
	_audit_standing(fm)
	fm.queue_free()
	await get_tree().process_frame
	# Part 2: party drive through the main building and the outdoor routes via Main.
	main._setup_field_map("out_front", Vector2i(20, 20))
	await _settle(main)
	for i in range(14): await _step(main, "up")
	_check("party: front north door (20,6) reaches the lobby", main.field_map.area_id == "m1_lobby" and main.field_map.cell == Vector2i(15, 23))
	await _step(main, "down")
	_check("party: lobby south door returns to the front", main.field_map.area_id == "out_front")
	main._clear()
	main._setup_field_map("out_front", Vector2i(39, 30))
	await _settle(main)
	await _step(main, "right")
	_check("party: front east path (40,30) reaches 東庭", main.field_map.area_id == "out_east")
	main._setup_field_map("out_east", Vector2i(39, 28))
	await _settle(main)
	await _step(main, "right")
	_check("party: 東庭 裏門 (40,28) reaches forest", main.field_map.area_id == "forest")
	_check("party: forest spawn cell is (24,34)", main.field_map.cell == Vector2i(24, 34))
	await _step(main, "down")
	_check("party: forest south exit returns to 東庭 (39,28)", main.field_map.area_id == "out_east" and main.field_map.cell == Vector2i(39, 28))
	main._clear()
	main._setup_field_map("m1_lobby", Vector2i(15, 23))
	await _settle(main)
	for i in range(19): await _step(main, "up")
	_check("party: lobby stairs reach the 2F stair hall", main.field_map.area_id == "m2_hall" and main.field_map.cell == Vector2i(15, 15))
	for i in range(6): await _step(main, "up")
	for i in range(14): await _step(main, "right")
	await _step(main, "up")
	await _step(main, "right")
	_check("party: 2F stair hall east passage reaches the east research corridor", main.field_map.area_id == "m2_east")
	main._clear()
	main._setup_field_map("out_front", Vector2i(33, 19))
	await _settle(main)
	await _step(main, "up")
	_check("party: front tower door (33,18) reaches the tower", main.field_map.area_id == "tower" and main.field_map.cell == Vector2i(6, 11))
	var lp: Vector2 = main.field_map.leader.position
	_check("tower: leader sprite inside map bounds", lp.x >= 0 and lp.y >= 0 and lp.x <= 16 * 16 and lp.y <= 13 * 16 + 16)
	await _step(main, "down")
	_check("tower: south door exits back to the front (33,19)", main.field_map.area_id == "out_front" and main.field_map.cell == Vector2i(33, 19))
	main._clear()
	main._setup_field_map("out_front", Vector2i(39, 10))
	await _settle(main)
	await _step(main, "right")
	_check("party: front east gate (40,10) reaches the cave", main.field_map.area_id == "cave" and main.field_map.cell == Vector2i(1, 14))
	await _step(main, "left")
	_check("party: cave west exit returns to the front (39,10)", main.field_map.area_id == "out_front" and main.field_map.cell == Vector2i(39, 10))
	print("Audit drive done: ", failures, " failure(s)")
	get_tree().quit(failures)

# Slice 3.17: with every person placed (each story stage, ambient scenes included) no area loses access to
# a door, place or cell, everyone can be talked to, and nobody stands next to a door or an arrival cell.
func _audit_people(main, fm) -> void:
	fm.setup("m1_lobby")
	var arrivals := {}
	for area in fm._table:
		for t in fm._table[area].transitions:
			var link: Array = fm._table[area].transitions[t]
			if not arrivals.has(str(link[0])): arrivals[str(link[0])] = []
			arrivals[str(link[0])].append(link[1])
	var stage_flags := ["ch01.tour_done", "ch01.lesson_done", "ch01.cave_done", "ch01.exam_announced", "ch01.exam.passed"]
	var Story = load("res://scripts/core/story.gd")
	var ids: Array = Story.residents().map(func(r): return str(r.id))
	var saved_flags: Dictionary = GameState.data.flags
	for count in range(1, stage_flags.size() + 1):
		var flags := {}
		for i in range(count): flags[stage_flags[i]] = true
		GameState.data.flags = flags
		var st: String = Story.stage(flags)
		var bad: Array = []
		var placed := {}
		for area in fm._table:
			if area == "arena": continue
			fm.npc_provider = Callable()
			fm.setup(area)
			var open_before := _reach(fm)
			var people: Array = []
			fm.npc_provider = func(a):
				var entries: Array = Story.plan(a, flags, 2, {}, "", []).entries
				for e in entries: people.append([str(e[0]), e[1]])
				return entries
			fm.setup(area)
			await get_tree().process_frame
			var reached := _reach(fm)
			var taken := {}
			for p in people:
				var id: String = p[0]
				var at: Vector2i = p[1]
				placed[id] = true
				if taken.has(at) or not open_before.has(at): bad.append([area, id, "cell taken or not open"])
				taken[at] = true
				var talk := false
				for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
					if reached.has(at + d): talk = true
				if not talk: bad.append([area, id, "cannot be talked to"])
				if not ids.has(id): continue
				for door in fm.transitions.keys() + arrivals.get(area, []):
					if maxi(absi(at.x - door.x), absi(at.y - door.y)) < 2: bad.append([area, id, "next to door/arrival %s" % door])
			for c in open_before:
				if not taken.has(c) and not reached.has(c): bad.append([area, "cut off", c])
		for id in ids:
			if not placed.has(id): bad.append([id, "never placed"])
		_check("audit people %s: %d residents placed, nothing blocked %s" % [st, ids.size(), str(bad.slice(0, 12))], bad.is_empty())
	fm.npc_provider = Callable()
	GameState.data.flags = saved_flags

# Slice 3.18: everyone a map can place (fixed, scripted, students, residents, scenes; every stage, day 1 and 2,
# every chapter flag state) stands on a cell that is open in the real collision, the legacy areas included.
func _audit_standing(fm) -> void:
	var Story = load("res://scripts/core/story.gd")
	var saved: Dictionary = GameState.data.flags
	var saved_day: int = GameState.data.day
	var states: Array = [{}]
	for f in ["ch01.tour_done", "ch01.lesson_done", "ch01.practical_briefed", "ch01.cave_done", "ch01.exam_announced", "ch01.exam.passed"]:
		var next: Dictionary = states.back().duplicate(); next[f] = true; states.append(next)
	var checked := 0
	var bad: Array = []
	for area in fm._table:
		fm.npc_provider = Callable()
		fm.with_people = false
		fm.setup(area)
		var bare: Dictionary = fm.solids.duplicate()
		fm.with_people = true
		for day in [1, 2]:
			for flags in states:
				GameState.data.flags = flags; GameState.data.day = day
				fm.npc_provider = func(a): return Story.plan(a, flags, day, {}, "", []).entries
				for e in fm._npcs_for(fm._table[area]):
					checked += 1
					var at: Vector2i = e[1]
					if bare.has(at) or at.x < 0 or at.y < 0 or at.x >= fm.map_size.x or at.y >= fm.map_size.y:
						if not bad.has([area, e[0], at]): bad.append([area, e[0], at])
	fm.npc_provider = Callable()
	GameState.data.flags = saved; GameState.data.day = saved_day
	_check("audit standing: %d placements stand on walkable cells %s" % [checked, bad], bad.is_empty() and checked > 1000)

func _reach(fm) -> Dictionary:
	var reached := {fm.cell: true}
	var queue: Array[Vector2i] = [fm.cell]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_back()
		if fm.transitions.has(c): continue # stepping on a door leaves the area
		for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var n: Vector2i = c + d
			if n.x < 0 or n.y < 0 or n.x >= fm.map_size.x or n.y >= fm.map_size.y or fm.solids.has(n) or reached.has(n): continue
			reached[n] = true
			queue.append(n)
	return reached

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
