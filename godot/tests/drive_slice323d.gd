extends "res://tests/drive_slice323b.gd"
# Slice 3.23d: the free period wired into chapter 1. The assembly starting by itself whichever goal is met last, saves
# made at each point of the chapter (design 9), Mira's place, the goal screens, and the new report lines.
# The whole chapter from a new game is played by tests/drive_chapter1.
#   DISPLAY=:98 godot --path godot res://tests/drive_slice323d.tscn [-- --shots=/some/existing/dir]
const Campus = preload("res://scripts/core/campus.gd")
const QuestLog = preload("res://scripts/core/quest_log.gd")

const EVENT_FLAGS := ["ch01.ben_ev1", "ch01.ben_ev2", "ch01.chloe_ev1", "ch01.chloe_ev2"]
const DONE_QUESTS := ["quest.ch01.sub02", "quest.ch01.sub03", "quest.ch01.sub04"]
const BEN_BASE := ["spell.fire_1", "spell.heal"]

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	Engine.time_scale = 3.0
	await _lines()
	_tables()
	await _last_goal()
	await _announcement()
	await _assembly_stage()
	await _saves()
	await _mira()
	await _screens()
	print("Slice 3.23d drive: ", failures, " failure(s)")
	get_tree().quit(1 if failures > 0 else 0)

func _named(text: String) -> String:
	for i in range(3): text = text.replace("{m%d}" % i, str(GameState.data.party[i].name))
	return text

# Every line this slice adds, as the talk window shows it: two lines at most. The lines the assembly takes over from
# the old briefing are measured too, and only listed (they are not to be changed).
func _lines() -> void:
	GameState.new_game(["アリス", "ベン", "クロエ"])
	main._show_say("", "あ")
	var font: Font = main.dialogue_body.get_theme_font("font")
	var size: int = main.dialogue_body.get_theme_font_size("font_size")
	var one := font.get_multiline_string_size("あ", HORIZONTAL_ALIGNMENT_LEFT, main.DIALOGUE_TEXT_WIDTH, size).y
	main.dialogue_box.free(); main.dialogue_box = null
	var old: Array = ["exam.brief_pre", "exam.brief_quiet", "exam.brief", "exam.brief2", "exam.brief_rule", "exam.brief_when", "exam.brief_neri", "exam.brief_neri_a", "exam.brief_forest", "exam.brief_forest_a", "exam.brief.m2", "exam.brief.m1", "exam.brief_shake", "exam.brief_hero", "exam.brief_m2add", "exam.brief_m1add", "exam.next"] # r5 #4: exam_brief.json deleted (unreferenced); its say keys, in order
	var added: Array = []
	var long: Array = []
	var long_old: Array = []
	var all: Array = _says_all(DataDB.files["events/free_start.json"]) + _says_all(DataDB.files["events/assembly.json"])
	all.append({"speaker": "ミラ先生", "text_key": "free.mira"})
	for op in all:
		var speaker := _named(str(op.speaker)); var line := _named(DataDB.text(op.text_key))
		var full := ("＊「%s」" % line) if speaker.is_empty() else "%s「%s」" % [speaker, line]
		var tall: bool = font.get_multiline_string_size(full, HORIZONTAL_ALIGNMENT_LEFT, main.DIALOGUE_TEXT_WIDTH, size).y > one * 2.0 + 1.0
		if op.text_key in old:
			if tall: long_old.append(op.text_key)
		else:
			added.append(op.text_key)
			if tall: long.append(full)
	print("reused briefing lines longer than two lines (unchanged): ", long_old)
	_check("every new line fits in two lines (%d checked) %s" % [added.size(), long], long.is_empty() and added.size() == 23)  # 23 = 21 from 3.23d + the 3.38 rejoin line + the r5 level guideline
	_check("every key of the new events is in the text table", all.all(func(o): return DataDB.text(o.text_key) != o.text_key))
	var count: int = _says_all(DataDB.files["events/free_start.json"]).size()
	_check("free_start has 10 to 14 lines (%d)" % count, count >= 10 and count <= 14)
	var reused: Array = _says_all(DataDB.files["events/assembly.json"]).map(func(o): return o.text_key).filter(func(k): return k in old)
	var wanted: Array = old.filter(func(k): return not k in ["exam.brief_pre", "exam.brief_quiet", "exam.brief"])
	_check("the assembly reuses the briefing in its order, without the three classroom lines", reused == wanted)

func _says_all(ops: Array) -> Array:
	var out: Array = []
	for op in ops:
		if op.op == "say": out.append(op)
		out.append_array(_says_all(op.get("then", []) + op.get("else", [])))
	return out

# free_period.gd repeats what the triggers and the events say: they must agree.
func _tables() -> void:
	var triggers: Array = DataDB.files["triggers/ch01.json"]
	var bad: Array = []
	for e in FreePeriod.EVENTS:
		var found: Array = triggers.filter(func(t): return e[1] in t.get("forbid_flags", []))
		if found.size() != 1: bad.append([e, "trigger"]); continue
		var t: Dictionary = found[0]
		var need: Array = ["ch01.free_started"] + ([e[4]] if e[4] != "" else [])
		if t.area != e[2] or int(t.min_electives) != int(e[3]) or t.require_flags != need: bad.append([e, t])
	for field in Electives.FIELDS:
		var all: Array = triggers.filter(func(x): return x.event == "elective_" + str(field))
		# slice 3.46: each classroom has a second trigger of its own for the second term
		var t: Array = all.filter(func(x): return x.require_flags == ["ch01.free_started"])
		var later: Array = all.filter(func(x): return x.require_flags == ["ch01.second_term"])
		if all.size() != 2 or later.size() != 1 or later[0].area != Electives.FIELDS[field][0] or later[0].forbid_flags != [Electives.READY_FLAG]: bad.append([field, "second term"])
		var ops: Array = DataDB.files["events/elective_%s.json" % field]
		if t.size() != 1 or t[0].area != Electives.FIELDS[field][0] or ops.size() != 1 or ops[0].op != "elective_choice" or ops[0].field != field: bad.append(field)
	_check("goal tables agree with the triggers and the class events %s" % [bad], bad.is_empty())
	var full := _taken(OLD)
	for f in EVENT_FLAGS: full[f] = true
	var quests := _reported(DONE_QUESTS)
	var seven := full.merged({"ch01.elective_craft": false}, true)
	var short: Array = []
	if not FreePeriod.ready(full, quests): short.append("all")
	if FreePeriod.ready(seven, quests): short.append("seven classes")
	for f in EVENT_FLAGS + ["ch01.elective_element", "ch01.free_started"]:
		if FreePeriod.ready(full.merged({f: false}, true), quests): short.append(f)
	if FreePeriod.ready(full, _reported(DONE_QUESTS.slice(0, 2))): short.append("two quests")
	var unreported := _reported(DONE_QUESTS.slice(0, 2)); unreported["quest.ch01.sub04"] = {"state": "complete", "count": 2}
	if FreePeriod.ready(full, unreported): short.append("done but not reported")
	if FreePeriod.ready(full.merged({"ch01.exam_announced": true}), quests): short.append("announced")
	_check("ready only with all four goals, quests counted when reported %s" % [short], short.is_empty())
	var five := _reported(DONE_QUESTS + ["quest.ch01.sub06", "quest.ch01.sub07"])
	_check("the count shown stops at 3/3", FreePeriod.summary(full, five) == "大きな目的：授業8/8・依頼3/3・仲間4/4")
	# the next objective, row by row (design 7-4)
	var party: Array = [{"name": "ア"}, {"name": "ボブ"}, {"name": "シー"}]
	var goal := func(flags: Dictionary, q: Dictionary) -> Array:
		var o := Campus.objective(flags, 2, q, party)
		return [o.text, o.area]
	var six := OLD.slice(0, 6)
	var done := _taken(OLD)
	for f in EVENT_FLAGS: done[f] = true
	var rows := [
		[goal.call({"ch01.tour_done": true, "ch01.lesson_done": true, "ch01.practical_briefed": true, "ch01.cave_done": true}, {}), ["教室（元素魔法）へ戻り、ミラ先生に実習の結果を聞く。", "cls_01"]],
		[goal.call(FREE, {}), ["受けたい授業の教室へ行く。（コマンドの「目的」で一覧を見られる）", ""]],
		[goal.call(_taken(["stars"]), {}), ["ボブが校庭で待っている。", "out_yard"]],
		[goal.call(_taken(["stars"]).merged({"ch01.ben_ev1": true}), {}), ["シーが温室で待っている。", "greenhouse"]],
		[goal.call(_taken(six.slice(0, 3)).merged({"ch01.ben_ev1": true, "ch01.chloe_ev1": true}), {}), ["ボブが大浴場の休憩所で待っている。", "bath_lobby"]],
		[goal.call(_taken(six.slice(0, 3)).merged({"ch01.ben_ev1": true, "ch01.ben_ev2": true, "ch01.chloe_ev1": true}), {}), ["シーが別館2Fの売店で待っている。", "an2_shop"]],
		[goal.call(done, {}), ["掲示板の依頼を受けて、達成する。", "m1_lobby"]],
		[goal.call(done.merged({"ch01.elective_craft": false, "ch01.elective_illusion": false}, true), {}), ["受けたい授業の教室へ行く。（コマンドの「目的」で一覧を見られる）", ""]],
		[goal.call(done, {"quest.ch01.sub02": {"state": "active", "count": 0}}), ["掲示板の依頼を受けて、達成する。", "cave"]],
		[goal.call(done, {"quest.ch01.sub02": {"state": "complete", "count": 3}}), ["大ロビーの掲示板で依頼を報告する。", "m1_lobby"]],
		[goal.call(done, quests), ["講堂へ集まる。", "hall_main"]]]
	var wrong: Array = rows.filter(func(r): return r[0] != r[1])
	_check("next objective: the first row that applies, with the party's names %s" % [wrong], wrong.is_empty())

func _reported(ids: Array) -> Dictionary:
	var out := {}
	for id in ids: out[id] = {"state": "reported", "count": int(DataDB.get_record(id).target_count)}
	return out

# A free period with everything done except what the case leaves out.
func _almost(classes: Array, without: String, quests: Array) -> Dictionary:
	var flags := _taken(classes)
	for f in EVENT_FLAGS:
		if f != without: flags[f] = true
	return {"flags": flags, "quests": _reported(quests)}

func _set_up(state: Dictionary, area: String, cell: Vector2i) -> void:
	await _prepare(state.flags, area)
	GameState.data.quests = state.quests.duplicate(true)
	for p in GameState.data.party: p.spells = ["spell.fire_1"]
	GameState.data.party[1].spells = BEN_BASE.duplicate()
	main._clear(); main._setup_field_map(area, cell)
	await _wait(0.3)

# One step in any open direction, as the player would take.
func _step_once() -> void:
	var before: Vector2i = main.field_map.cell
	for d in ["down", "left", "right", "up"]:
		var to: Vector2i = before + {"down": Vector2i.DOWN, "left": Vector2i.LEFT, "right": Vector2i.RIGHT, "up": Vector2i.UP}[d]
		if main.field_map.solids.has(to) or main.field_map.transitions.has(to): continue
		main.field_map.move_dir(d)
		await _wait(0.6)
		return

func _assembled(label: String) -> void:
	var started: bool = main.runner.active and main.runner.current_event == "assembly"
	_check("%s: one step later the assembly starts by itself" % label, started)
	if not started: return
	await _play("assembly_" + label.replace(" ", "_"))
	await _wait(0.5)
	var saved = SaveManager.core.load_game("save_auto")
	_check("%s: it ends in the hall with the exam announced and autosaved" % label, main.field_map.area_id == "hall_main" and GameState.data.flags.get("ch01.exam_announced", false) and saved != null and saved.flags.get("ch01.exam_announced", false))
	await _step_once()
	_check("%s: and does not come again" % label, not main.runner.active)

# Each of the four goals as the last one, finished the way the player finishes it.
func _last_goal() -> void:
	# eight classes, the last of them the craft one
	var eight: Array = OLD
	# 1. the eighth class
	await _set_up(_almost(eight.slice(0, 7), "", DONE_QUESTS), "m1_east", Vector2i(7, 2))
	await main._on_field_transition("cls_09", Vector2i(7, 11))
	await _wait(0.5)
	_check("last = class: not before the eighth class is taken", main.runner.current_event == "elective_craft")
	await _take("spell.boost")
	await _play("last_class")
	await _wait(0.5)
	_check("last = class: nothing starts while standing still", Electives.count(GameState.data.flags) == 8 and not main.runner.active)
	await _step_once()
	await _assembled("last = class")
	# 2. Ben's event, 3. Chloe's event
	for c in [["ben", "ch01.ben_ev2", "out_dorm", "bath_lobby", Vector2i(10, 9)], ["chloe", "ch01.chloe_ev2", "an1_dining", "an2_shop", Vector2i(31, 17)]]:
		await _set_up(_almost(eight, c[1], DONE_QUESTS), c[2], Vector2i(-1, -1))
		await main._on_field_transition(c[3], c[4])
		await _wait(0.5)
		_check("last = %s: the event comes first" % c[0], main.runner.active and str(main.runner.current_event).begins_with("ev_" + c[0]))
		await _play("last_" + c[0])
		await _wait(0.5)
		_check("last = %s: nothing starts while standing still" % c[0], GameState.data.flags.get(c[1], false) and not main.runner.active)
		await _step_once()
		await _assembled("last = " + c[0])
	# 4. the third report, at the board
	var state := _almost(eight, "", DONE_QUESTS.slice(0, 2))
	state.quests["quest.ch01.sub04"] = {"state": "complete", "count": 2}
	await _set_up(state, "m1_lobby", Vector2i(4, 22))
	main.field_map.move_dir("up"); await _wait(0.3); main.field_map.interact(); await _wait(0.4)
	_button(main.dialogue_box, "キノコ小鬼の胞子  2/2").pressed.emit(); await _wait(0.3)
	_button(main.dialogue_box, "報告する").pressed.emit(); await _wait(0.5)
	_check("last = quest: nothing starts while the board is open", not main.runner.active and FreePeriod.ready(GameState.data.flags, GameState.data.quests))
	_button(main.dialogue_box, "やめる").pressed.emit(); await _wait(0.4)
	var banner = main.objective_banner
	_check("last = quest: the banner shows the finished goals", is_instance_valid(banner) and banner.visible and banner.get_child(0).text.contains("依頼3/3"))
	await _shot("banner_all_done")
	await _step_once()
	await _assembled("last = quest")
	# entering an area starts it too
	await _set_up(_almost(eight, "", DONE_QUESTS), "out_front", Vector2i(20, 10))
	await main._on_field_transition("m1_lobby", Vector2i(15, 23))
	await _wait(0.4)
	_check("entering an area starts it as well", main.runner.current_event == "assembly" and main.runner.active)
	main.runner.cancel()
	# it comes before a scene of the place, and holds off a random battle on the step
	await _set_up(_almost(eight, "", DONE_QUESTS), "cave", Vector2i(3, 26))
	main._on_field_encounter()
	await _wait(0.3)
	_check("no random battle on the step that calls the assembly", main.battle_core == null or not is_instance_valid(main.battle_stage))

func _announcement() -> void:
	var caved := FREE.duplicate()
	caved.erase("ch01.free_started")
	await _set_up({"flags": caved, "quests": {}}, "m1_west", Vector2i(7, 2))
	await main._on_field_transition("cls_01", Vector2i(7, 11))
	await _wait(0.4)
	_check("free_start begins on entering the element classroom", main.runner.active and main.runner.current_event == "free_start")
	var count := await _play("free_start")
	await _wait(0.5)
	_check("free_start: all %d lines, flag, autosave" % count, count == _says_all(DataDB.files["events/free_start.json"]).size() and GameState.data.flags.get("ch01.free_started", false)
		and SaveManager.core.load_game("save_auto").flags.get("ch01.free_started", false))
	var banner = main.objective_banner
	_check("free_start: the banner gives the next objective and the progress", is_instance_valid(banner) and banner.get_child(0).text.contains("受けたい授業") and banner.get_child(0).text.contains("授業0/8・依頼0/3・仲間0/4"))
	await _shot("banner_free_start")
	await _step_once()
	_check("free_start: the element class is not offered on the next step", not main.runner.active)

# Every line of the assembly, with the people on screen above the window.
func _assembly_stage() -> void:
	await _set_up(_almost(OLD, "", DONE_QUESTS), "m1_lobby", Vector2i(15, 20))
	main.runner.run("assembly")
	for i in range(100):
		await _wait(0.1)
		if main.dialogue_box != null and main.dialogue_full_text.contains("講堂に集まって"): break
		if main.dialogue_box != null: main._dialogue_tap()
	main._dialogue_tap(); await _wait(0.2); main._dialogue_tap()
	for i in range(100):
		await _wait(0.1)
		if main.dialogue_box != null and main.field_map.area_id == "hall_main": break
	await _wait(1.0)
	var fm = main.field_map
	var spec: Dictionary = DataDB.files["stages/assembly.json"]
	var bare: Array = []
	for a in spec.actors:
		var at := Vector2i(int(a.cell[0]), int(a.cell[1]))
		var sprite: Sprite2D = fm.stage_points.get(a.id)
		var feet := _screen(sprite) if sprite != null else Vector2(-1, -1)
		if sprite == null or fm.solids.has(at) or feet.y > 157.0 or feet.y - 24.0 < 0.0 or feet.x < 0.0 or feet.x > 480.0: bare.append([a.id, at, feet.round()])
	_check("hall: all %d people stand on open cells, on screen above the window %s" % [spec.actors.size(), bare], bare.is_empty())
	var party: Array = [fm.leader] + fm.followers
	_check("hall: the three stand together before the platform", party.size() == 3 and party.all(func(s): return s.visible and _screen(s).y <= 157.0)
		and party.map(func(s): return s.position.y).max() == party.map(func(s): return s.position.y).min())
	var cells: Array = spec.actors.map(func(a): return [int(a.cell[0]), int(a.cell[1])]) + [[14, 10], [15, 10], [16, 10]]
	_check("hall: nobody shares a cell", cells.all(func(c): return cells.count(c) == 1))
	_check("hall: the map's own people are hidden", fm.npc_sprites.all(func(e): return not e.sprite.visible))
	_check("hall: no movement buttons over the scene, the corner names the hall", main.field_controls.all(func(c): return not c.visible) and main.system_layer.get_children().all(func(c): return not c.visible or c.is_queued_for_deletion()) and main.place_label.text == "現在地：%s" % Campus.area_name("hall_main"))
	await _shot("hall_stage")
	await _play("hall")

# A save written to a file and loaded the way the title screen does it.
func _load(flags: Dictionary, area: String, quests: Dictionary, ben: Array) -> void:
	main.runner.cancel()
	if main.dialogue_box: main.dialogue_box.free(); main.dialogue_box = null
	GameState.new_game(["アリス", "ベン", "クロエ"])
	GameState.data.flags = flags.duplicate(); GameState.data.quests = quests.duplicate(true); GameState.data.day = 2
	for p in GameState.data.party: p.joined = true; p.spells = ["spell.fire_1"]
	GameState.data.party[1].spells = ben.duplicate()
	GameState.data.location = "cave" if area == "cave" else "school"
	SaveManager.save_slot("save_manual_2")
	GameState.new_game(["x", "y", "z"])
	main.ambient.reset(); main.objective_announced = ""
	SaveManager.load_slot("save_manual_2")
	SceneRouter.go(GameState.data.location)
	await _wait(0.5)

func _objective() -> Dictionary:
	return Campus.objective(GameState.data.flags, 2, GameState.data.quests, GameState.data.party)

func _enter(from: String, to: String, cell: Vector2i) -> void:
	main._clear(); main._setup_field_map(from, Vector2i(-1, -1))
	await _wait(0.3)
	await main._on_field_transition(to, cell)
	await _wait(0.4)

func _menu_text() -> String:
	main.show_menu()
	var out := ""
	for c in main.dialogue_box.find_children("*", "", true, false):
		if c is Label or c is Button: out += c.text + "\n"
	main.field_command.close()
	return out

func _battle_exam() -> String:
	await _enter("out_east", "forest", Vector2i(24, 22))
	main._fade_free_move("forest_heart", Vector2i(15, 12))
	main.field_map.cell = Vector2i(15, 9)
	main.runner.run("exam")
	for i in range(400):
		await _wait(0.1)
		if main.battle_core != null and is_instance_valid(main.battle_stage): break
		if main.dialogue_box != null:
			var next: Button = _button(main.dialogue_box, "▼")
			if next != null: next.pressed.emit()
			else:
				var go: Button = _button(main.dialogue_box, "挑む")
				if go != null: go.pressed.emit()
	if main.battle_core == null or not is_instance_valid(main.battle_stage): return ""
	var foe: Dictionary = main.battle_core.enemies[0]
	var out := "%s %d/%d" % [foe.id, int(foe.max_hp), int(foe.attack)]
	await _wait(0.8)
	await _shot("exam_battle_" + str(foe.id).get_extension())
	main.show_title()
	await _wait(1.0)
	return out

# Design 9: saves at each point of the chapter.
func _saves() -> void:
	var tour := {"ch01.tour_done": true, "ch01.m1_met_dorm": true, "ch01.m1_met_dining": true, "ch01.m1_met_yard": true, "ch01.m2_seen_library": true}
	var briefed := tour.merged({"ch01.lesson_done": true, "ch01.practical_briefed": true})
	var caved := briefed.merged({"ch01.cave_done": true, "ch01.cave_return_talked": true})
	var announced := caved.merged({"ch01.exam_announced": true})
	# 1. before the end of the practical
	await _load(briefed.merged({"ch01.lesson2_done": true}), "school", {}, BEN_BASE)
	await _enter("m1_west", "cls_01", Vector2i(7, 11))
	_check("save before cave_done: loads as before, no free period yet", _objective().area == "cave_b3" and not main.runner.active and not _menu_text().contains("大きな目的"))
	# 2. practical reported, exam not announced
	await _load(caved, "school", _reported(DONE_QUESTS), ["spell.fire_1"])
	_check("save after cave_done: the objective is the element classroom", _objective().area == "cls_01" and _objective().text.contains("実習の結果"))
	await _enter("m1_west", "cls_01", Vector2i(7, 11))
	_check("save after cave_done: free_start begins on entering", main.runner.current_event == "free_start" and main.runner.active)
	await _play("save_caved")
	await _wait(0.5)
	_check("save after cave_done: quests reported before count (3/3), Ben without Heal is let in", FreePeriod.summary(GameState.data.flags, GameState.data.quests) == "大きな目的：授業0/8・依頼3/3・仲間0/4" and not main.runner.active)
	# the desk starts it too
	await _load(caved, "school", {}, BEN_BASE)
	main._clear(); main._setup_field_map("cls_01", Vector2i(7, 5))
	await _wait(0.3)
	_check("save after cave_done: the desk gives the same scene", main._mira_event() == "free_start")
	# saved inside the cave before the way out
	await _load(briefed.merged({"ch01.cave_done": true}), "cave", {}, BEN_BASE)
	_check("save inside the cave: loads at the entrance", main.field_map.area_id == "cave")
	await main._on_field_transition("out_front", Vector2i(39, 10))
	await _wait(0.4)
	_check("save inside the cave: the walk out plays the three's talk first", main.runner.current_event == "cave_return" and main.runner.active)
	await _play("save_cave_return")
	await _enter("m1_west", "cls_01", Vector2i(7, 11))
	_check("save inside the cave: then free_start", main.runner.current_event == "free_start" and main.runner.active)
	main.runner.cancel()
	# 3. exam announced, not taken
	await _load(announced, "school", _reported(DONE_QUESTS), BEN_BASE)
	await _enter("m1_west", "cls_01", Vector2i(7, 11))
	var quiet: bool = not main.runner.active
	await _step_once()
	_check("save with the exam announced: no free period, nothing starts, straight to the forest", quiet and not main.runner.active and _objective().area == "forest" and not _menu_text().contains("大きな目的") and not _menu_text().contains("目的\n"))
	_check("save with the exam announced: the free period's two quests are not offered", ["quest.ch01.sub06", "quest.ch01.sub07"].all(func(id): return not QuestLog.can_accept(GameState.data, DataDB.get_record(id)))
		and ["quest.ch01.sub01", "quest.ch01.sub05"].all(func(id): return QuestLog.can_accept(GameState.data, DataDB.get_record(id))))
	var foe := await _battle_exam()
	_check("save with the exam announced: the old golem (%s)" % foe, foe == "enemy.exam_construct 150/21")
	await _load(announced.merged({"ch01.free_started": true}), "school", {}, BEN_BASE)
	foe = await _battle_exam()
	_check("after the free period: the stronger golem (%s)" % foe, foe == "enemy.exam_construct_term 260/21")
	# 4. passed, not reported. Slice 3.30: the report teaches nothing, whatever the save knew before loading.
	var passed := announced.merged({"ch01.exam.passed": true})
	for c in [["after the lesson", passed.merged({"ch01.lesson2_done": true}), BEN_BASE],
			["from before the lesson", passed, ["spell.fire_1"]]]:
		await _load(c[1], "school", {}, c[2])
		var before: Array = GameState.data.party.map(func(p): return p.spells.duplicate())
		await _enter("m1_west", "cls_01", Vector2i(7, 11))
		_check("save after the exam, %s: the report starts" % c[0], main.runner.current_event == "report" and main.runner.active)
		var seen: Array[String] = []
		for i in range(600):
			await _wait(0.1)
			if main.dialogue_box != null:
				seen.append("".join(PackedStringArray(main.dialogue_pages)).replace("\n", ""))
				main._dialogue_tap(); main._dialogue_tap()
				await _wait(0.1)
				if main.dialogue_box != null: main._dialogue_tap()
			if GameState.data.flags.get("ch01.report_done", false) and not main.runner.active: break
		_check("report, %s: finishes with nothing taught or announced" % c[0], GameState.data.flags.get("ch01.report_done", false)
			and not seen.any(func(s): return s.contains("おぼえた") or s.contains("教えます")) and GameState.data.party.map(func(p): return p.spells) == before)
		_check("report, %s: no spell is held twice" % c[0], GameState.data.party.all(func(p): return p.spells.all(func(x): return p.spells.count(x) == 1)))
	# 5. chapter finished
	await _load(passed.merged({"ch01.report_done": true}), "school", {}, BEN_BASE)
	await _enter("m1_west", "cls_01", Vector2i(7, 11))
	await _step_once()
	_check("save after the chapter: nothing changes", not main.runner.active and _objective().text == "寮で休もう" and not _menu_text().contains("大きな目的"))

func _here(area: String) -> bool:
	main._clear(); main._setup_field_map(area, Vector2i(-1, -1))
	await _wait(0.3)
	return main.field_map.npc_sprites.any(func(e): return e.kind == "teacher_mira")

func _mira() -> void:
	var caved := FREE.duplicate()
	caved.erase("ch01.free_started")
	for c in [["before the announcement", caved, [false, true]], ["in the free period", FREE, [true, false]]]:
		await _set_up({"flags": c[1], "quests": {}}, "m1_west", Vector2i(7, 2))
		var found := [await _here("meeting"), await _here("cave_b3")]
		_check("Mira %s: teachers' room / cave %s" % [c[0], found], found == c[2])
	main._clear(); main._setup_field_map("meeting", Vector2i(11, 4))
	await _wait(0.3)
	main.field_map.move_dir("up"); main.field_map.interact()
	await _wait(0.3)
	_check("Mira in the free period: talking gives her word for it", main.dialogue_box != null and "".join(PackedStringArray(main.dialogue_pages)).replace("\n", "").contains(DataDB.text("free.mira")))
	main.dialogue_box.free(); main.dialogue_box = null

func _all_text() -> String:
	var out := ""
	for c in main.dialogue_box.find_children("*", "", true, false):
		if c is Label or c is Button: out += c.text + "\n"
	return out

func _screens() -> void:
	var state := {"flags": _taken(["element", "summon", "stars"]).merged({"ch01.ben_ev1": true}), "quests": _reported(["quest.ch01.sub02"])}
	await _set_up(state, "m1_lobby", Vector2i(15, 20))
	GameState.data.party[1].spells = ["spell.fire_1", "spell.heal", "spell.boost", "spell.protect"]
	main.show_menu()
	await _wait(0.3)
	var text := _all_text()
	_check("command window: the next objective, the one-line summary and the goal button", text.contains("目的：ベンが大浴場の休憩所で待っている。") and text.contains("大きな目的：授業3/8・依頼1/3・仲間1/4") and _button(main.dialogue_box, "目的") != null)
	var buttons: Array = main.dialogue_box.find_children("*", "Button", true, false)
	_check("command window: all nine buttons are on screen", buttons.size() == 9 and buttons.all(_on_screen))
	await _shot("menu_free")
	_button(main.dialogue_box, "目的").pressed.emit()
	await _wait(0.4)
	text = _all_text()
	var want := ["【大きな目的】学期末試験にそなえる", "・授業を8つ選んで呪文を習得する（現在 3/8）", "・サブクエストを3つクリアする（現在 1/3）", "・ベンの呪文をそろえる（現在 4/6）", "・クロエの呪文をそろえる（現在 1/7）",
		"ベンが大浴場の休憩所で待っている。", "クロエが温室で待っている。", "あと5つ選べる"]
	var missing: Array = want.filter(func(w): return not text.contains(w))
	_check("goal screen: the four goals and who is waiting %s" % [missing], missing.is_empty())
	var rooms: Array = Electives.FIELDS.values().filter(func(f): return not text.contains(Campus.area_name(f[0])))
	_check("goal screen: all eight classrooms, the taken ones named, no locked spell %s" % [rooms], rooms.is_empty() and text.count("【受講済】") == 2
		and text.contains("【受講済】アクア、ウィンド") and text.contains("【受講済】ヘイスト") and text.contains("アイス MP3") and not text.contains("アクア MP") and text.contains("　シールド MP4")
		and not text.contains("マルチ・ブースト MP") and not text.contains("ヒールサークル MP") and not text.contains("マルチ・シールド MP"))
	var back: Button = _button(main.dialogue_box, "もどる")
	var scroll: ScrollContainer = main.dialogue_box.find_children("*", "ScrollContainer", true, false)[0]
	_check("goal screen: back is on screen under the list, and holds the focus", _on_screen(back) and back.has_focus())
	await _shot("goals_top")
	var press := InputEventAction.new(); press.action = "ui_down"; press.pressed = true
	for i in range(12): back.gui_input.emit(press)
	await _wait(0.3)
	var last: Control = scroll.get_child(0).get_child(scroll.get_child(0).get_child_count() - 1)
	_check("goal screen: the keys scroll to the last class", scroll.scroll_vertical > 0 and last.get_global_rect().end.y <= scroll.get_global_rect().end.y + 1.0)
	await _shot("goals_bottom")
	back.pressed.emit()
	await _wait(0.3)
	_check("goal screen: back returns to the command window", _button(main.dialogue_box, "目的") != null)
	main.field_command.show_map()
	await _wait(0.4)
	text = _all_text()
	var panel: Control = main.dialogue_box
	_check("map: the summary under the objective, and everything fits the screen", text.contains("大きな目的：授業3/8・依頼1/3・仲間1/4") and _on_screen(panel)
		and panel.find_children("*", "Button", true, false).all(_on_screen))
	await _shot("map_free")
	main.field_command.close()
	GameState.data.flags = _taken(OLD)
	main.field_command.show_goals()
	await _wait(0.3)
	text = _all_text()
	_check("goal screen after eight: closed, no class offered", text.contains("8つ受講した（受付終了）") and not text.contains(" MP") and text.count("【受講済】") == 7)
	main.field_command.close()
	# a progress step with the same next objective still shows the banner
	await _set_up({"flags": FREE, "quests": {}}, "m1_lobby", Vector2i(15, 20))
	main._announce_objective()
	await _wait(0.2)
	main.objective_banner.hide()
	GameState.data.flags["ch01.elective_stars"] = true; GameState.data.flags["ch01.ben_ev1"] = true; GameState.data.flags["ch01.chloe_ev1"] = true
	main._on_event_finished("x")
	await _wait(0.2)
	_check("banner: progress is shown after a step forward", is_instance_valid(main.objective_banner) and main.objective_banner.visible and main.objective_banner.get_child(0).text.contains("授業1/8"))
	await _shot("banner_progress")
