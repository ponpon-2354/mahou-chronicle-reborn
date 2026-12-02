extends Node
# Slice 3.20: the campus map against the real maps (lines = real ways, on the right side; dot and flag on the
# right box), the map opened while standing in areas all over the campus, and the front doors.
# Saves screenshots to --shots (default /tmp/shots320).
const Campus = preload("res://scripts/core/campus.gd")
const CampusMap = preload("res://scripts/ui/campus_map.gd")
const SIDES := {"north": Vector2(0, -1), "south": Vector2(0, 1), "west": Vector2(-1, 0), "east": Vector2(1, 0)}
var shot_dir := "/tmp/shots320"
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

func _go(area: String, cell: Vector2i) -> void:
	main.runner.cancel(); main._clear(); main.dialogue_box = null
	main._setup_field_map(area, cell)
	main.ambient.heard.clear()
	await _wait(0.35)

# The side of an area a door is on, when it is on its rim ("" for a door inside the area).
func _side(table: Dictionary, from: String, to: String) -> String:
	var size: Vector2i = table[from].size
	for c: Vector2i in table[from].transitions:
		if str(table[from].transitions[c][0]) != to: continue
		if c.x == 0: return "west"
		if c.x == size.x - 1: return "east"
		if c.y <= 1: return "north"
		if c.y >= size.y - 2: return "south"
	return ""

func _check_pages(table: Dictionary, font: Font) -> void:
	for page in range(Campus.PAGES.size()):
		var list: Array = Campus.boxes(page)
		var bad: Array = []
		for i in range(list.size()):
			var a: Rect2 = list[i][1]
			if not Rect2(0, 0, 414, 154).encloses(a): bad.append([list[i][0], "outside"])
			for k in range(i + 1, list.size()):
				var b: Rect2 = list[k][1]
				if a.intersects(b) and not a.encloses(b) and not b.encloses(a): bad.append([list[i][0], list[k][0]])
		_check("page %d: boxes only overlap when one holds the other %s" % [page, bad], bad.is_empty())
		bad = []
		for i in range(list.size()):
			if list[i][2].is_empty(): continue
			for spot in [["dot", CampusMap.dot_at(list[i], font)], ["flag", CampusMap.flag_at(list[i], font) + Vector2(4, -9)]]:
				for k in range(list.size()):
					var other: Rect2 = list[k][1]
					# a narrow box carries its marks on its corner, so they may touch the neighbour
					if k == i or other.encloses(list[i][1]) or list[i][1].size.x < 60: continue
					if other.has_point(spot[1]): bad.append([spot[0], list[i][0], "on", list[k][0]])
		_check("page %d: no dot or flag lands on another box %s" % [page, bad], bad.is_empty())
		bad = []
		for way: Array in Campus.paths(page):
			var from := str(way[0])
			var to := str(way[1])
			var start := Vector2(way[2], way[3])
			var end := Vector2(way[way.size() - 2], way[way.size() - 1])
			if not table[from].transitions.values().any(func(t): return str(t[0]) == to): bad.append([from, to, "no such way"])
			for tip in [[from, to, start, Vector2(way[4], way[5])], [to, from, end, Vector2(way[way.size() - 4], way[way.size() - 3])]]:
				var box := CampusMap.box_of(list, tip[0])
				if box < 0 or not (list[box][1] as Rect2).grow(1.5).has_point(tip[2]): bad.append([tip[0], "line does not start at its box", tip[2]])
				# the cellar and the forest are left by a stair / a south path that the flat plan cannot show, and the
				# block for the five other dorms stands beside the 寮エリア instead of inside it
				if tip[0] in ["basement", "forest", "d2_f1"]: continue
				var side := _side(table, tip[0], tip[1])
				if side != "" and (tip[3] - tip[2]).dot(SIDES[side]) <= 0: bad.append([tip[0], "->", tip[1], "door is on the", side])
		_check("page %d: all %d lines are real ways and leave on the door's side %s" % [page, Campus.paths(page).size(), bad], bad.is_empty())

# Areas that stand next to each other must be drawn that way. [page, area, relation, area]
func _check_order() -> void:
	var rules := [[0, "out_port", "east", "out_dorm"], [0, "cave", "east", "out_front"], [0, "out_dorm", "north", "out_yard"], [0, "out_gate", "south", "out_front"], [0, "forest", "east", "out_east"],
		[0, "workshop", "south", "an1_dining"], [0, "workshop", "east", "an1_dining"], [1, "out_yard", "north", "m1_north"], [1, "out_front", "south", "m1_lobby"],
		[1, "m1_north", "north", "m1_lobby"], [1, "basement", "south", "m1_north"], [1, "basement", "north", "m1_lobby"], [1, "infirmary", "west", "m1_north"],
		[1, "council", "east", "m1_north"], [1, "hall_main", "west", "m1_west"], [1, "lib_main", "east", "m1_east"], [1, "cls_01", "west", "cls_05"],
		[1, "cls_06", "west", "cls_10"], [1, "m2_hall", "north", "m1_north"], [1, "dm_room", "west", "hm_room"], [1, "meeting", "east", "hm_room"],
		[2, "out_yard", "south", "out_dorm"], [2, "out_front", "south", "out_yard"], [2, "an_kitchen", "north", "an1_dining"], [2, "bath_m", "west", "bath_w"],
		[3, "d1_up", "north", "d1_f2"], [3, "d1_f1", "south", "d1_f2"], [3, "d1_2warden", "west", "d1_2study"], [3, "d1_207", "west", "d1_201"],
		[3, "d1_214", "west", "d1_208"], [3, "d1_215", "west", "d1_221"], [3, "d1_222", "south", "d1_215"]]
	var bad: Array = []
	for r in rules:
		var list: Array = Campus.boxes(r[0])
		var a: Vector2 = (list[CampusMap.box_of(list, r[1])][1] as Rect2).get_center()
		var b: Vector2 = (list[CampusMap.box_of(list, r[3])][1] as Rect2).get_center()
		if (a - b).dot(SIDES[r[2]]) <= 0: bad.append(r)
	_check("order: %d north/south/east/west relations %s" % [rules.size(), bad], bad.is_empty())

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(0.8)
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	GameState.data.flags["ch01.tour_done"] = true
	await _go("out_front", Vector2i(20, 20))
	var table: Dictionary = main.field_map._table
	_check_pages(table, main.ui_layer.get_child(0).get_theme_default_font() if main.ui_layer.get_child(0) is Control else ThemeDB.fallback_font)
	_check_order()
	# open the map while standing in places all over the campus: [area, page it opens, box under the dot]
	var stands := [["m1_lobby", 1, "1F 大ロビー"], ["m2_hall", 1, "2F 階段ホール"], ["m1_north", 1, "1F 北ホール"], ["basement", 1, "地下"], ["cls_07", 1, "占星"], ["lab_14", 1, "研究室 T11〜T20"],
		["d1_f1", 3, "1F 談話室"], ["d1_f2", 3, "2F 階段ホール"], ["d1_203", 3, "203"], ["d1_up", 3, "3F 踊り場"], ["d1_2w_wc", 3, "洗面"],
		["an1_dining", 2, "別館1F 食堂"], ["an2_shop", 2, "別館2F 売店"], ["bath_w", 2, "女湯"], ["workshop", 2, "魔導工房"], ["greenhouse", 2, "温室"],
		["out_front", 0, "前庭"], ["out_yard", 0, "校庭"], ["out_west", 0, "西庭"], ["out_east", 0, "東庭"], ["out_dorm", 0, "寮エリア"], ["out_gate", 0, "正門前"], ["out_port", 0, "飛空艇港"],
		["chapel", 0, "礼拝堂"], ["tower", 0, "星見の塔"], ["guard", 0, "守衛所"], ["d3_f1", 0, "第3寮"], ["d6_rw", 0, "第6寮"], ["cave_b2", 0, "訓練洞窟"], ["forest", 0, "学院の森"]]
	for s in stands:
		await _go(s[0], Vector2i(-1, -1))
		main.field_command.show_map()
		await _wait(0.1)
		var view = main.dialogue_box.find_child("CampusMap", true, false)
		var list: Array = Campus.boxes(view.page)
		var mine := CampusMap.box_of(list, view.here)
		var ok: bool = view.here == s[0] and view.page == s[1] and mine >= 0 and list[mine][0] == s[2] and "現在地：%s" % Campus.area_name(s[0]) in _texts(main.dialogue_box)
		_check("stand %s: page %d, dot on '%s'" % [s[0], view.page, list[mine][0] if mine >= 0 else "-"], ok)
		view.set_process(false); view.clock = 0.0; view.queue_redraw()
		await _wait(0.1)
		await _shot("map_%s" % s[0])
		if s[0] in ["m1_lobby", "d1_f1", "an1_dining", "out_yard"]:
			# the same spot on the campus page
			main.field_command.show_map(0)
			await _wait(0.1)
			var all = main.dialogue_box.find_child("CampusMap", true, false)
			all.set_process(false); all.clock = 0.0; all.queue_redraw()
			await _wait(0.1)
			await _shot("map_%s_campus" % s[0])
		main.field_command.close()
		await _wait(0.05)
	# the flag: on the box that shows the objective's area
	var goals := [[{}, 1, "d1_203", 3, "203"], [{}, 2, "cls_01", 1, "元素"], [{"ch01.lesson_done": true, "ch01.practical_briefed": true}, 2, "cls_02", 1, "治癒"], [{"ch01.lesson_done": true, "ch01.practical_briefed": true, "ch01.lesson2_done": true}, 2, "cave_b3", 0, "訓練洞窟"],
		[{"ch01.cave_done": true}, 2, "cls_01", 1, "元素"], [{"ch01.free_started": true, "ch01.elective_stars": true}, 2, "out_yard", 0, "校庭"],
		[{"ch01.exam_announced": true}, 2, "forest", 0, "学院の森"]]
	await _go("out_yard", Vector2i(30, 20))
	for g in goals:
		GameState.data.flags.merge(g[0], true); GameState.data.day = g[1]
		main.field_command.show_map(g[3])
		await _wait(0.1)
		var view = main.dialogue_box.find_child("CampusMap", true, false)
		var list: Array = Campus.boxes(g[3])
		var at := CampusMap.box_of(list, view.target)
		_check("flag: objective %s is flagged on '%s'" % [g[2], list[at][0] if at >= 0 else "-"], view.target == g[2] and at >= 0 and list[at][0] == g[4])
		view.set_process(false); view.clock = 0.0; view.queue_redraw()
		await _wait(0.1)
		await _shot("flag_%s" % g[2])
		main.field_command.close()
		await _wait(0.05)
	# doors drawn three cells wide open from all three cells; the windows beside the 大扉 do not open
	var doors := [["out_front", 19, 6, "m1_lobby"], ["out_front", 6, 18, "chapel"], ["out_west", 13, 14, "an1_dining"], ["out_east", 27, 14, "train"],
		["out_dorm", 11, 40, "d1_f1"], ["out_dorm", 51, 40, "d2_f1"], ["out_dorm", 11, 26, "d3_f1"], ["out_dorm", 51, 26, "d4_f1"], ["out_dorm", 11, 12, "d5_f1"], ["out_dorm", 51, 12, "d6_f1"]]
	for d in doors:
		var shut: Array = []
		for dx in range(3):
			await _go(d[0], Vector2i(d[1] + dx, d[2] + 1))
			main.field_map.move_dir("up")
			await _wait(0.9)
			if main.field_map.area_id != d[3]: shut.append(d[1] + dx)
		_check("door: %s -> %s opens from all 3 cells %s" % [d[0], d[3], shut], shut.is_empty())
	await _go("tower", Vector2i(-1, -1))
	await _go("out_front", Vector2i(33, 19))
	main.field_map.move_dir("up")
	await _wait(0.9)
	_check("door: the star tower door opens", main.field_map.area_id == "tower")
	# the side openings of the 前庭 can be walked through
	for way in [[Vector2i(39, 30), "right", "out_east"], [Vector2i(1, 30), "left", "out_west"]]:
		await _go("out_front", way[0])
		await _shot("opening_%s" % way[2])
		main.field_map.move_dir(way[1])
		await _wait(0.9)
		_check("opening: 前庭 %s -> %s" % [way[1], way[2]], main.field_map.area_id == way[2])
	await _go("out_front", Vector2i(36, 10))
	await _shot("opening_cave")
	await _go("out_front", Vector2i(20, 10))
	await _shot("facade")
	print("FAILURES: %d" % failures)
	get_tree().quit(1 if failures > 0 else 0)
