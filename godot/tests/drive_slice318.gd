extends Node
# Slice 3.18: area names (band and corner label), field menu map and objective, door plates, the hero's bed.
# Saves screenshots to --shots (default /tmp/shots318ui).
const Campus = preload("res://scripts/core/campus.gd")
const CampusMap = preload("res://scripts/ui/campus_map.gd")
var shot_dir := "/tmp/shots318ui"
var failures := 0
var main

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): shot_dir = arg.trim_prefix("--shots=")
	DirAccess.make_dir_recursive_absolute(shot_dir)
	call_deferred("_run")

func _check(label: String, ok: bool) -> void:
	print(("PASS: " if ok else "FAIL: ") + label)
	if not ok: failures += 1

func _wait(s: float) -> void: await get_tree().create_timer(s).timeout

func _shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [shot_dir, label])

func _texts(node: Node) -> String:
	var out := ""
	for c in node.get_children():
		if (c is Label or c is Button) and not c.is_queued_for_deletion(): out += c.text + "\n"
		out += _texts(c)
	return out

func _go(area: String, cell: Vector2i, facing := Vector2i.DOWN) -> void:
	main._clear(); main.dialogue_box = null
	main._setup_field_map(area, cell)
	main.ambient.heard.clear()
	await _wait(0.4)
	main.field_map.facing = facing; main.field_map._face_sprites()

func _said() -> String:
	return "".join(PackedStringArray(main.dialogue_pages)).replace("\n", "")

func _close() -> void:
	for i in range(12):
		if main.dialogue_box == null: return
		main._dialogue_tap()
		await _wait(0.1)

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(0.8)
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	GameState.data.flags["ch01.tour_done"] = true
	# names and map pages
	await _go("out_front", Vector2i(20, 20))
	var table: Dictionary = main.field_map._table
	var names := {}
	var unnamed: Array = []
	var unmapped: Array = []
	for area in table:
		var n := Campus.area_name(area)
		if n == area or n.is_empty() or names.has(n): unnamed.append([area, n])
		names[n] = true
		var found := false
		for page in range(Campus.PAGES.size()):
			if CampusMap.box_of(Campus.boxes(page), area) >= 0: found = true
		if not found or CampusMap.box_of(Campus.boxes(0), area) < 0: unmapped.append(area)
	_check("names: all %d areas have their own name %s" % [table.size(), unnamed], unnamed.is_empty() and table.size() == 133)
	_check("map: every area is on the campus page %s" % [unmapped], unmapped.is_empty())
	_check("names: lab and dorm room are specific", Campus.area_name("lab_05") == "研究室（T05 オズワルド）" and Campus.area_name("d1_210") == "第1寮 210号室")
	# band and corner label
	_check("band: shown on entering the front", is_instance_valid(main.place_banner) and "前庭" in _texts(main.place_banner))
	_check("label: current area in the corner", main.place_label.text == "現在地：前庭" and main.place_label.visible)
	await _shot("banner_front")
	await _wait(3.2)
	_check("band: gone after a few seconds", not is_instance_valid(main.place_banner))
	main._on_event_finished("none")
	await _wait(0.2)
	_check("band: not repeated when the same area is rebuilt", not is_instance_valid(main.place_banner))
	await main._fade_to("m1_lobby", Vector2i(15, 23))
	_check("band: shown after walking through a door", is_instance_valid(main.place_banner) and "本館1F大ロビー" in _texts(main.place_banner) and main.place_label.text == "現在地：本館1F大ロビー")
	await _shot("banner_lobby")
	# objective for each step of chapter 1
	var steps := [["day 1", {}, 1, "d1_203"], ["day 2", {}, 2, "cls_01"], ["lesson", {"ch01.lesson_done": true}, 2, "cls_01"], ["practical", {"ch01.practical_briefed": true}, 2, "cls_02"], ["healing", {"ch01.lesson2_done": true}, 2, "cave_b3"],
		["cave done", {"ch01.cave_done": true}, 2, "cls_01"], ["free period", {"ch01.free_started": true}, 2, ""], ["exam", {"ch01.exam_announced": true}, 2, "forest"], ["passed", {"ch01.exam.passed": true}, 2, "cls_01"], ["report", {"ch01.report_done": true}, 2, "d1_203"], ["rested", {"ch01.term_rested": true}, 2, "hall_main"], ["term over", {"ch01.term1_done": true}, 2, ""]]
	var seen_text := {}
	for s in steps:
		GameState.data.flags.merge(s[1], true); GameState.data.day = s[2]
		var o := Campus.objective(GameState.data.flags, s[2])
		main.field_command.show_map()
		await _wait(0.1)
		var shown := _texts(main.dialogue_box)
		var way: Array = Campus.route(table, main.field_map.area_id, o.area) if o.area != "" else ["-"]
		_check("objective %s: '%s' -> %s, on the map screen, reachable" % [s[0], o.text, o.area], o.area == s[3] and o.text in shown and not way.is_empty() and not seen_text.has(o.text))
		seen_text[o.text] = true
		if s[0] in ["day 1", "exam"]:
			for page in range(Campus.PAGES.size()):
				main.field_command.show_map(page)
				await _wait(0.1)
				await _shot("map_%s_%d" % [str(s[0]).replace(" ", ""), page])
		main.field_command.close()
		await _wait(0.1)
	_check("objective before the tour", "校内見学" in Campus.objective({}, 1).text)
	GameState.data.flags.clear(); GameState.data.flags["ch01.tour_done"] = true; GameState.data.day = 1
	main.show_menu()
	await _wait(0.1)
	var menu := _texts(main.dialogue_box)
	_check("menu: map entry, current area and objective", "地図" in menu and "現在地：本館1F大ロビー" in menu and "203号室" in menu)
	await _shot("menu")
	main.field_command.close()
	# door plates of all 28 rooms of 第1寮
	var bad: Array = []
	for hall in ["d1_2m", "d1_2w"]:
		await _go(hall, Vector2i(23, 5))
		if hall == "d1_2m": await _shot("corridor")
		for t in main.field_map.transitions.duplicate():
			var dest := str(main.field_map.transitions[t][0])
			if not dest.trim_prefix("d1_").is_valid_int(): continue
			var dir := Vector2i.UP if t.y == 1 else Vector2i.DOWN
			main.field_map.cell = t + Vector2i.RIGHT - dir
			main.field_map.facing = dir
			if main.field_map.solids.has(main.field_map.cell): bad.append([dest, "cannot stand there"])
			main.field_map.interact()
			if not ("第1寮 %s号室" % dest.trim_prefix("d1_")) in _said(): bad.append([dest, _said()])
			if dest == "d1_203" and not "アリス" in _said() or dest == "d1_210" and not "ベン" in _said() or dest == "d1_217" and not "クロエ" in _said(): bad.append([dest, "owner", _said()])
			if dest == "d1_203": await _wait(1.2); await _shot("plate_203")
			await _close()
	_check("plates: all 28 rooms tell their number (and the three owners) %s" % [bad], bad.is_empty())
	# beds
	await _go("d1_203", Vector2i(2, 3), Vector2i.LEFT)
	_check("bed: the hero's bed has a marker", main.field_map.has_node("BedMarker"))
	await _shot("room_203")
	var others := 0
	for p in main.field_map.places:
		if main.field_map.places[p][0] == "sign" and main.field_map.places[p][1] == "sign.bed203": others += 1
	var sleepers: Array = main.field_map.places.keys().filter(func(p): return main.field_map.places[p][0] == "dorm")
	_check("bed: only one bed sleeps, the other three answer", others == 6 and sleepers.size() == 2)
	main.field_map.interact()
	await _wait(0.2)
	_check("bed: 'アリスのベッド。休めそうだ。' comes with the question", "アリスのベッド。休めそうだ" in _texts(main.dialogue_box))
	await _shot("bed_prompt")
	main.dialogue_box.queue_free(); main.dialogue_box = null
	main.runner.choose(0)
	for i in range(60):
		await _wait(0.15)
		if main.dialogue_box != null: main._dialogue_tap()
		if GameState.data.day == 2 and not main.runner.active: break
	_check("bed: sleeping still leads to day 2", GameState.data.day == 2 and not main.runner.active)
	await _go("d1_203", Vector2i(8, 3), Vector2i.RIGHT)
	main.field_map.interact()
	_check("bed: another bed of the room points to the hero's", "黄色い毛布" in _said())
	await _close()
	await _go("d1_210", Vector2i(2, 3), Vector2i.LEFT)
	await _go("m1_lobby", Vector2i(15, 7), Vector2i.UP)
	await _shot("lobby_stairs")
	await _go("m2_hall", Vector2i(15, 6), Vector2i.UP)
	await _shot("m2_hall")
	print("Slice 3.18 drive: ", failures, " failure(s)")
	get_tree().quit(failures)
