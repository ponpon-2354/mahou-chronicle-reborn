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
	var crash := {}
	_watch_crash(crash)
	await _play_through("flight")
	_check("flight: the crash movie plays through after Six's warning (%s)" % [crash],
		crash.get("after_trouble", false) and crash.get("seen", 0.0) > 6.0)
	_check("flight: lines of Six, Ben and Chloe", _heard("bond.six_depart") and _heard("bond.six_trouble")
		and _heard("bond.landed_ben") and _heard("bond.six_stop") and _heard("bond.landed_chloe"))
	_check("crash site: trek_heart (18,10), got %s %s" % [main.field_map.area_id, main.field_map.cell],
		main.field_map.area_id == "trek_heart" and main.field_map.cell == Vector2i(18, 10))
	_check("crash site: three in the party", main.field_map.party_sprites.size() == 3
		and GameState.data.is_present(1) and GameState.data.is_present(2))
	_check("crash: flags and forest goal (%s)" % _goal(), _flag("ch01.bond_crashed") and not _flag("ch01.bond_done")
		and _goal() == "森を抜けて学院を目指そう")
	await _shot("crash_site")
	_check("crash site: the wreck is there and solid, the landing cells and Six are clear", _wreck_there()
		and main.field_map.solids.has(Vector2i(14, 8))
		and [Vector2i(17, 10), Vector2i(18, 10), Vector2i(19, 10), Vector2i(17, 15)].all(func(c): return not main.field_map.solids.has(c))
		and _reaches(Vector2i(18, 10), Vector2i(11, 8)) and _reaches(Vector2i(18, 10), Vector2i(18, 3)))

	await _field("trek_heart", Vector2i(21, 11))
	_check("rebuilt map: still three, Six lies there", main.field_map.party_sprites.size() == 3
		and main.field_map.npc_sprites.any(func(entry): return entry.kind == "npc.madou6"))
	heard.clear()
	main._on_field_interaction("npc", "npc.madou6")
	await _wait(0.5)
	_check("talking to Six", main.dialogue_box != null and main.dialogue_full_text.contains(DataDB.text("bond.six_stop")))
	await _field("trek_heart", Vector2i(18, 10))
	main.dialogue_box = null
	main.field_command._use_return_feather()
	await _wait(0.4)
	_check("the return feather does not skip the walk home", main.field_map.area_id == "trek_heart"
		and int(GameState.data.inventory["item.return_feather"]) == 1)
	await _trek()

	print("Slice 3.59a drive done: ", failures, " failure(s)")
	get_tree().quit(1 if failures > 0 else 0)

# Slice 3.59b1: from the crash site to the glade before the boss, along the real links and collision; then a lost fight.
func _trek() -> void:
	var fm = main.field_map
	var at := Vector2i(18, 10)
	var steps := 0
	var walkable := 0
	var order := ["trek_heart", "trek_deep", "trek_forest", "forest_stream", "forest_pass"]
	for i in range(order.size()):
		await _helping_event(order[i], at)
		await _field(order[i], at)
		fm = main.field_map
		var goal := Vector2i(24, 28) # before the boss
		var arrive := at
		for t in fm.transitions:
			if i + 1 < order.size() and str(fm.transitions[t][0]) == order[i + 1]:
				goal = t
				arrive = fm.transitions[t][1]
		var distance := {fm.cell: 0}
		var queue: Array[Vector2i] = [fm.cell]
		while not queue.is_empty():
			var c: Vector2i = queue.pop_front()
			for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				var n: Vector2i = c + d
				if n.x < 0 or n.y < 0 or n.x >= fm.map_size.x or n.y >= fm.map_size.y or fm.solids.has(n) or distance.has(n): continue
				distance[n] = distance[c] + 1
				queue.append(n)
		var here := 0
		for y in range(fm.map_size.y):
			for x in range(fm.map_size.x):
				if not fm.solids.has(Vector2i(x, y)): here += 1
		walkable += here
		steps += int(distance.get(goal, 0))
		_check("trek %s: %d walkable, %d steps to %s" % [order[i], here, int(distance.get(goal, 0)), goal], distance.has(goal))
		_check("trek %s: encounters are set" % order[i], not DataDB.files.get("maps/encounters.json", {}).get(order[i], []).is_empty())
		await _shot("trek_" + order[i])
		at = arrive
	_check("trek: %d walkable cells in all (about 2700), %d steps" % [walkable, steps], walkable >= 2400 and walkable <= 3000)
	await _field("trek_forest", Vector2i(24, 34))
	await main._on_field_transition("forest_stream", Vector2i(24, 1))
	_check("the south end of the trek forest leads to the stream", main.field_map.area_id == "forest_stream")
	await _field("forest_pass", Vector2i(24, 28))
	for p in GameState.data.party:
		p["poisoned"] = true
	main._enter_battle(["enemy.forest_wolf"], {}) # a random fight, lost
	await _to_battle()
	_lose_battle()
	await _wait(2.5)
	_check("wiped: wakes at the crash site, got %s %s" % [main.field_map.area_id, main.field_map.cell],
		main.field_map.area_id == "trek_heart" and main.field_map.cell == Vector2i(18, 10))
	_check("wiped: everyone healed, three in the party, not done", main.field_map.party_sprites.size() == 3 and not _flag("ch01.bond_done")
		and GameState.data.party.all(func(p): return p.hp == p.max_hp and not p.get("poisoned", false)))
	main.dialogue_box = null
	await _boss_event()
	main.dialogue_box = null
	await _end_event()
	await _field("forest", Vector2i(24, 34))
	_check("after the event the entrance area leads back to the 東庭", main.field_map.transitions[Vector2i(24, 35)][0] == "out_east")
	await _after_state()
	await _field("trek_heart", Vector2i(18, 10))
	await _wait(2.5)
	_check("after the rescue the wreck is gone", not _wreck_there() and not main.field_map.solids.has(Vector2i(14, 8)))
	await _shot("after_rescue")

# Slice 3.59d: the look-out, the rescue, the infirmary and the exam notice, stepped into on foot.
func _end_event() -> void:
	heard.clear()
	await _step_in("forest_pass", ["bond_end", Vector2i(24, 32), "down"])
	await _play_through("end")
	_check("end: pass, rescue and infirmary lines", ["bond.pass_alice", "bond.pass_ben", "bond.pass_chloe", "bond.collapse",
		"bond.rescue_elena", "bond.wake_search", "bond.wake_found", "bond.wake_errand", "bond.exam", "bond.promise", "bond.next"]
		.all(func(key): return _heard_named(key)))
	_check("end: the exam notice follows", ["bond.notice_gather", "bond.notice_date", "bond.notice_wait"].all(func(key): return _heard_named(key)))
	_check("end: bond done and notice flags, alone again (goal %s)" % _goal(), _flag("ch01.bond_done")
		and _flag("ch01.year_end_notice_done") and main.field_map.party_sprites.size() == 1)

# Slice 3.59d: until the second year one small ship is gone and Six is under repair.
func _after_state() -> void:
	for year in [1, 2]:
		GameState.data.year = year
		await _field("out_port", Vector2i(20, 17))
		var third: Node = main.field_map.find_child("AirshipSmall3", true, false)
		_check("year %d: small ships at the port" % year, main.field_map.find_child("AirshipSmall2", true, false) != null
			and (third == null) == (year == 1))
	GameState.data.year = 1
	await _field("port_guard", Vector2i(5, 4))
	main.dialogue_box = null
	main._on_field_interaction("npc", "npc.madou6")
	await _wait(0.2)
	_check("guard room: Six is under repair", main.dialogue_box != null and main.dialogue_full_text.contains(DataDB.text("bond.six_repair")))

# Slice 3.59b2: the helping event of the area, stepped into on foot. Once done it does not come again.
func _helping_event(area: String, entry: Vector2i) -> void:
	# area: [event, cell before, step, flag, line keys, cell beyond]
	var events := {
		"trek_forest": ["bond_log", Vector2i(24, 22), "down", "ch01.bond_log", ["bond.log_ben", "bond.log_chloe"], Vector2i(24, 35)],
		"forest_stream": ["bond_river", Vector2i(24, 24), "down", "ch01.bond_river", ["bond.river_chloe"], Vector2i(24, 35)],
		"forest_pass": ["bond_swarm", Vector2i(17, 27), "right", "ch01.bond_swarm", ["bond.swarm_ben"], Vector2i(24, 28)]}
	if not events.has(area): return
	var data: Array = events[area]
	await _field(area, entry)
	if area != "forest_pass":
		_check("%s: the way is shut before it" % data[0], not _reaches(entry, data[5]))
		await _field(area, data[1])
		await _wait(2.5) # the place name goes away
		await _shot(data[0] + "_before")
	await _step_in(area, data)
	if area == "forest_pass":
		await _to_battle()
		_check("swarm: four enemies, no running away (%d)" % main.battle_core.enemies.size(),
			main.battle_core.enemies.size() == 4 and main.battle_core.no_escape and not main.battle_flee_allowed)
		await _shot("swarm_battle")
		_lose_battle()
		await _wait(2.5)
		_check("swarm lost: wakes at the crash site, event dropped, got %s %s" % [main.field_map.area_id, main.field_map.cell],
			main.field_map.area_id == "trek_heart" and main.field_map.cell == Vector2i(18, 10)
			and not main.runner.active and not _flag(data[3]))
		main.dialogue_box = null
		await _step_in(area, data)
		await _to_battle()
		for enemy in main.battle_core.enemies: enemy.hp = 0
		main.battle_win = true
		main._finish_battle_action()
	await _play_through(data[0])
	await _wait(0.8)
	_check("%s: lines said, flag set" % data[0], data[4].all(func(key): return _heard_named(key)) and _flag(data[3]))
	await _shot(data[0] + "_after")
	if area != "forest_pass": _check("%s: the way is open after it" % data[0], _reaches(entry, data[5]))
	heard.clear()
	await _step_in(area, data, false)
	_check("%s: does not come again" % data[0], not main.runner.active)

# Slice 3.59c: the elder treant, in the clearing south of the end of the trek. Lost once, then won.
func _boss_event() -> void:
	var data := ["bond_boss", Vector2i(24, 30), "down", "ch01.bond_boss", ["bond.boss_chloe"]]
	heard.clear()
	await _step_in("forest_pass", data)
	await _to_battle()
	_check("boss: the elder treant alone, no running away", main.battle_core.enemies.size() == 1
		and str(main.battle_core.enemies[0].name) == "森の古老トレント" and main.battle_core.no_escape and not main.battle_flee_allowed)
	await _shot("boss_battle")
	_lose_battle()
	await _wait(2.5)
	_check("boss lost: wakes at the crash site, event dropped, got %s %s" % [main.field_map.area_id, main.field_map.cell],
		main.field_map.area_id == "trek_heart" and main.field_map.cell == Vector2i(18, 10)
		and not main.runner.active and not _flag(data[3]))
	main.dialogue_box = null
	await _step_in("forest_pass", data)
	await _to_battle()
	for enemy in main.battle_core.enemies: enemy.hp = 0
	main.battle_win = true
	main._finish_battle_action()
	await _play_through(data[0])
	await _wait(0.8)
	_check("bond_boss: line said, flag set", _heard_named(data[4][0]) and _flag(data[3]))
	_check("bond_boss: the way back up to the pass is open", _reaches(main.field_map.cell, Vector2i(24, 28)))
	await _shot("boss_after")
	await _step_in("forest_pass", data, false)
	_check("bond_boss: does not come again", not main.runner.active)

func _step_in(area: String, data: Array, expect := true) -> void:
	await _field(area, data[1])
	main.dialogue_box = null
	main.field_map.steps = 0
	main.field_map.move_dir(data[2])
	await _wait(0.6)
	if expect: _check("%s: stepping in starts it (%s)" % [data[0], main.runner.current_event],
		main.runner.active and main.runner.current_event == data[0])

func _to_battle() -> void:
	for i in range(600):
		await _wait(0.05)
		if main.dialogue_box != null:
			main.dialogue_visible_chars = main.dialogue_full_text.length(); main.dialogue_body.text = main.dialogue_full_text
			main._dialogue_tap()
		elif main.battle_core != null and not main.battle_turn_actor.is_empty() and is_instance_valid(main.battle_stage):
			await _wait(1.0)
			return
	_check("the battle starts", false)

func _reaches(from: Vector2i, to: Vector2i) -> bool:
	var fm = main.field_map
	var seen := {from: true}
	var queue: Array[Vector2i] = [from]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var n: Vector2i = c + d
			if n.x < 0 or n.y < 0 or n.x >= fm.map_size.x or n.y >= fm.map_size.y or fm.solids.has(n) or seen.has(n): continue
			seen[n] = true
			queue.append(n)
	return seen.has(to)

func _heard_named(key: String) -> bool:
	var text := DataDB.text(key)
	for i in range(3): text = text.replace("{m%d}" % i, str(GameState.data.party[i].name))
	return heard.any(func(line): return line[1] == text)

func _enter(area: String, spawn: Vector2i) -> void:
	main.dialogue_box = null
	await main._on_field_transition(area, spawn)
	await _wait(0.4)

func _play_through(label: String) -> void:
	var shot_keys := ["bond.errand", "bond.six_depart", "bond.six_trouble", "bond.landed_chloe",
		"bond.pass_alice", "bond.collapse", "bond.rescue_elena", "bond.wake_search"]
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

# Slice 3.77a: follows the flight picture beside _play_through, noting how far the crash got and taking pictures.
func _watch_crash(seen: Dictionary) -> void:
	var shots := [["1_flight", -1.0], ["2_smoke_start", 1.0], ["3_smoke_thick", 1.9], ["4_tilt", 3.0], ["5_fall", 4.6], ["6_impact", 5.65], ["7_dust", 6.4]]
	while not _flag("ch01.bond_crashed"):
		await get_tree().process_frame
		var scene = main.field_map.get_node_or_null("FlightScene")
		if scene == null: continue
		var t: float = scene.crash_time()
		if t >= 0.0:
			if not seen.has("after_trouble"): seen["after_trouble"] = _heard("bond.six_trouble")
			seen["seen"] = maxf(seen.get("seen", 0.0), t)
		if shots.is_empty() or main.dialogue_box != null: continue
		var due: bool = t >= shots[0][1] if shots[0][1] >= 0.0 else t < 0.0 and scene.clock > 2.0
		if due: await _shot("crash_" + shots.pop_front()[0])

func _wreck_there() -> bool:
	return main.field_map.find_child("Wreck", false, false) != null

func _flag(id: String) -> bool:
	return GameState.data.flags.get(id, false)

func _heard(key: String) -> bool:
	return heard.any(func(line): return line[1] == DataDB.text(key))
