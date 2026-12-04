extends Node

const CaveLayout = preload("res://scripts/modes/cave_layout.gd")
const ForestLayout = preload("res://scripts/modes/forest_layout.gd")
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
	for flag in ["ch01.tour_done", "ch01.fire_learned", "ch01.lesson_done", "ch01.practical_briefed", "ch01.lesson2_done", "ch01.exam_announced"]:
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
	var all_areas: Array = ["out_front", "tower", "basement"] + ForestLayout.AREAS + ForestLayout.TREK_AREAS + CaveLayout.AREAS + honkan_ids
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
		var connected: bool = unreached.is_empty() or not (honkan_ids.has(area) or CaveLayout.is_cave(area) or ForestLayout.is_forest(area))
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
	_audit_forest(fm)
	_audit_cave(main, fm)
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
	_check("party: front east gate (40,10) reaches the cave", main.field_map.area_id == "cave" and main.field_map.cell == Vector2i(1, 26))
	await _step(main, "left")
	_check("party: cave west exit returns to the front (39,10)", main.field_map.area_id == "out_front" and main.field_map.cell == Vector2i(39, 10))
	await _cave_round_trip(main)
	await _old_cave_saves(main)
	print("Audit drive done: ", failures, " failure(s)")
	get_tree().quit(failures)

# Slice 3.40: the three forest areas. About the size of the cave's floor, linked in a row both ways (the way back from
# the golem is the way in), the golem's cell open in the last one. Prints the shortest way, which sim_slice340 uses.
func _audit_forest(fm) -> void:
	var walkable := 0
	var steps := 0
	var ok := true
	var at := Vector2i(24, 34)
	for i in range(ForestLayout.AREAS.size()):
		var area: String = ForestLayout.AREAS[i]
		fm.with_people = false
		fm.setup(area, at)
		for y in range(fm.map_size.y):
			for x in range(fm.map_size.x):
				if not fm.solids.has(Vector2i(x, y)): walkable += 1
		var goal: Vector2i = fm.GOLEM_CELL + Vector2i.DOWN
		for t in fm.transitions:
			var link: Array = fm.transitions[t]
			if i + 1 < ForestLayout.AREAS.size() and str(link[0]) == ForestLayout.AREAS[i + 1]:
				goal = t; at = link[1]
		var distance := {fm.cell: 0}
		var queue: Array[Vector2i] = [fm.cell]
		while not queue.is_empty():
			var c: Vector2i = queue.pop_front()
			for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				var n: Vector2i = c + d
				if n.x < 0 or n.y < 0 or n.x >= fm.map_size.x or n.y >= fm.map_size.y or fm.solids.has(n) or distance.has(n): continue
				distance[n] = distance[c] + 1
				queue.append(n)
		ok = ok and distance.has(goal)
		steps += int(distance.get(goal, 0))
		print("  forest %s: shortest way %d steps" % [area, int(distance.get(goal, 0))])
		if i > 0: ok = ok and fm.transitions.values().any(func(l): return str(l[0]) == ForestLayout.AREAS[i - 1])
	fm.with_people = true
	_check("forest: %d walkable cells (about 900), %d steps from the 裏門 to the golem, linked both ways" % [walkable, steps], ok and walkable >= 800 and walkable <= 1000)

# Slice 3.19: the three cave floors. Size, the stairs, and that every story step lies on the only way through.
func _audit_cave(main, fm) -> void:
	var total := 0
	var walkable := 0
	for area in CaveLayout.AREAS:
		fm.setup(area)
		total += fm.map_size.x * fm.map_size.y
		var rocks_ok := true
		var floor_cells: Dictionary = CaveLayout.cells(CaveLayout.FLOORS[area].floor)
		for o in fm._table[area].objects:
			if not floor_cells.has(o[1]): rocks_ok = false
		for y in range(fm.map_size.y):
			for x in range(fm.map_size.x):
				if not fm.solids.has(Vector2i(x, y)): walkable += 1
		var stairs_ok := rocks_ok
		for t in fm.transitions:
			var link: Array = fm.transitions[t]
			if not CaveLayout.is_cave(str(link[0])): continue
			# one cell in a north wall, under its stair art; the arrival is open, has wall above (a held "up"
			# goes nowhere) and is within two cells of the stair that leads back
			var back: Array = fm._table[str(link[0])].transitions.keys().filter(func(k): return str(fm._table[str(link[0])].transitions[k][0]) == area)
			if back.size() != 1 or maxi(absi(back[0].x - link[1].x), absi(back[0].y - link[1].y)) > 2: stairs_ok = false
			if not CaveLayout.FLOORS[area].stairs.has(t) or not fm.solids.has(t + Vector2i.UP) or not fm.solids.has(t + Vector2i.LEFT) or not fm.solids.has(t + Vector2i.RIGHT): stairs_ok = false
		for t in fm.transitions.keys():
			var link: Array = fm.transitions[t]
			if not CaveLayout.is_cave(str(link[0])): continue
			fm.setup(str(link[0]), link[1])
			if fm.cell != link[1] or not fm.solids.has(fm.cell + Vector2i.UP) or fm.transitions.has(fm.cell): stairs_ok = false
			fm.setup(area)
		_check("cave %s: stairs pair up, arrivals are safe, rocks stand on the floor" % area, stairs_ok)
	_check("cave size: %d cells (old 504, x%.2f), %d walkable (old 133, x%.2f)" % [total, total / 504.0, walkable, walkable / 133.0],
		absf(total / 504.0 - 7.0) < 0.35 and absf(walkable / 133.0 - 7.0) < 0.35)
	# every trigger is a cut: without its cells the way from the floor's start to its goal is gone
	var goals := {"cave": Vector2i(41, 2), "cave_b2": Vector2i(36, 4), "cave_b3": Vector2i(24, 5)}
	var order: Array = []
	for t in JSON.parse_string(FileAccess.get_file_as_string("res://data/triggers/ch01.json")):
		var area := str(t.area)
		if not CaveLayout.is_cave(area): continue
		order.append([str(t.event), area])
		fm.setup(area)
		var open: Dictionary = _reach(fm)
		var rect := Rect2i(int(t.rect[0]), int(t.rect[1]), int(t.rect[2]), int(t.rect[3]))
		var hit := 0
		for c in CaveLayout.cells([rect]):
			if open.has(c): hit += 1
			fm.solids[c] = true
		var without: Dictionary = _reach(fm)
		_check("cave trigger %s on %s cannot be walked around" % [t.event, area], hit > 0 and open.has(goals[area]) and not without.has(goals[area]))
	_check("cave triggers go down the floors in story order", order == [["cave_enter", "cave"], ["cave_calm", "cave_b2"], ["cave_panic", "cave_b3"], ["cave_done", "cave_b3"]])
	fm.setup("cave_b3")
	_check("cave: Mira's deepest hall is open in front of her", _reach(fm).has(Vector2i(24, 5)))

# Walks the shortest way to `goal` with real steps (other links are avoided); stops when the area changes.
func _walk_cave(main, goal: Vector2i) -> void:
	var area: String = main.field_map.area_id
	for i in range(300):
		var fm = main.field_map
		if fm.area_id != area or fm.cell == goal: return
		var previous := {goal: goal}
		var queue: Array[Vector2i] = [goal]
		while not queue.is_empty() and not previous.has(fm.cell):
			var c: Vector2i = queue.pop_front()
			for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				var n: Vector2i = c + d
				if previous.has(n) or n.x < 0 or n.y < 0 or n.x >= fm.map_size.x or n.y >= fm.map_size.y or fm.solids.has(n) or (fm.transitions.has(n) and n != fm.cell): continue
				previous[n] = c
				queue.append(n)
		if not previous.has(fm.cell): return
		var delta: Vector2i = previous[fm.cell] - fm.cell
		await _step(main, "up" if delta == Vector2i.UP else "down" if delta == Vector2i.DOWN else "left" if delta == Vector2i.LEFT else "right")

# The whole cave on foot through Main: entrance -> B2 -> B3 (deepest hall) -> B2 -> B1 -> out.
func _cave_round_trip(main) -> void:
	var saved: Dictionary = GameState.data.flags.duplicate()
	for f in ["ch01.cave_done", "ch01.cave_return_talked"]: GameState.data.flags[f] = true # no story scenes in this walk
	Engine.time_scale = 4.0
	main._clear()
	main._setup_field_map("out_front", Vector2i(39, 10))
	await _settle(main)
	await _step(main, "right")
	var legs := [[Vector2i(41, 2), "cave_b2", Vector2i(7, 21)], [Vector2i(36, 4), "cave_b3", Vector2i(6, 19)], [Vector2i(24, 5), "cave_b3", Vector2i(24, 5)],
		[Vector2i(4, 18), "cave_b2", Vector2i(34, 5)], [Vector2i(5, 20), "cave", Vector2i(43, 3)], [Vector2i(0, 26), "out_front", Vector2i(39, 10)]]
	for leg in legs:
		if main.field_map.encounter.is_connected(main._on_field_encounter): main.field_map.encounter.disconnect(main._on_field_encounter)
		await _walk_cave(main, leg[0])
		await _settle(main)
		var arrived: bool = main.field_map.area_id == leg[1] and main.field_map.cell == leg[2]
		_check("cave walk: %s reaches %s %s (now %s %s)" % [leg[0], leg[1], leg[2], main.field_map.area_id, main.field_map.cell], arrived)
		if CaveLayout.is_cave(str(leg[1])):
			_check("cave walk: %s shows its floor, keeps the dungeon BGM and saves as cave" % leg[1],
				main.place_label.text == "現在地：訓練洞窟 地下%d階" % (CaveLayout.AREAS.find(leg[1]) + 1) and AudioManager.current_track == "dungeon" and (leg[0] == Vector2i(24, 5) or GameState.data.location == "cave"))
		if leg[2] != leg[0]: # arrived by a link: a held "up" must not send the party straight back
			if CaveLayout.is_cave(str(leg[1])):
				var here: Vector2i = main.field_map.cell
				await _step(main, "up")
				_check("cave walk: holding up after the stairs stays on %s" % leg[1], main.field_map.area_id == leg[1] and main.field_map.cell == here)
	GameState.data.flags = saved
	Engine.time_scale = 1.0

# A save made in the old cave only says location "cave" (no cell): it must load at the B1 entrance in every
# cave stage of chapter 1, with the way out and the way to the deepest hall open.
func _old_cave_saves(main) -> void:
	var states := [[], ["ch01.cave_entered"], ["ch01.cave_entered", "ch01.m2_cave_calm"], ["ch01.cave_entered", "ch01.m2_cave_calm", "ch01.m2_cave_panic"],
		["ch01.cave_entered", "ch01.m2_cave_calm", "ch01.m2_cave_panic", "ch01.cave_done"]]
	var bad: Array = []
	for state in states:
		GameState.data.flags = {"ch01.tour_done": true, "ch01.lesson_done": true, "ch01.practical_briefed": true, "ch01.lesson2_done": true}
		for f in state: GameState.data.flags[f] = true
		GameState.data.location = "cave"
		if not SaveManager.save_slot("save_manual_3") or not SaveManager.load_slot("save_manual_3"): bad.append([state, "save/load"])
		main._clear()
		SceneRouter.go(GameState.data.location)
		await _settle(main)
		var fm = main.field_map
		var open: Dictionary = _reach(fm)
		if fm.area_id != "cave" or fm.cell != Vector2i(1, 26) or fm.solids.has(fm.cell) or not open.has(Vector2i(0, 26)) or not open.has(Vector2i(41, 2)): bad.append([state, fm.area_id, fm.cell])
		await _step(main, "right")
		# the first step starts the entrance talk when it is due, and the party then walks on to its places (slice 3.21)
		if fm.cell != (Vector2i(5, 26) if state.is_empty() else Vector2i(2, 26)): bad.append([state, "cannot walk", fm.cell])
		main.runner.cancel()
		if main.dialogue_box: main.dialogue_box.free(); main.dialogue_box = null
	_check("old cave saves (%d story states) load at the B1 entrance and can move %s" % [states.size(), bad], bad.is_empty())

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
