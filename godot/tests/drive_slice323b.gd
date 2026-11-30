extends "res://tests/shot_slice321.gd"
# Slice 3.23b: the eight elective classes. The free period itself comes in 3.23d, so the flags are set here.
#   DISPLAY=:98 godot --path godot res://tests/drive_slice323b.tscn [-- --shots=/some/existing/dir]
const Electives = preload("res://scripts/core/electives.gd")
const Story = preload("res://scripts/core/story.gd")

# id -> [classroom, corridor, spell]
const CLASSES := {"element": [1, "m1_west", "spell.aqua"], "summon": [3, "m1_west", "spell.wind_bird"], "barrier": [4, "m1_west", "spell.shield"],
	"alchemy": [5, "m1_west", "spell.soften"], "potion": [6, "m1_east", "spell.mana_share"], "stars": [7, "m1_east", "spell.foresight"],
	"illusion": [8, "m1_east", "spell.mirage"], "craft": [9, "m1_east", "spell.power_up"]}
const FREE := {"ch01.tour_done": true, "ch01.m1_met_dorm": true, "ch01.m1_met_dining": true, "ch01.m1_met_yard": true, "ch01.m2_seen_library": true,
	"ch01.lesson_done": true, "ch01.practical_briefed": true, "ch01.cave_done": true, "ch01.cave_return_talked": true, "ch01.free_started": true}

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	Engine.time_scale = 3.0
	await _data()
	_rules()
	await _teachers()
	await _all_classes()
	await _decline()
	await _limit()
	print("Slice 3.23b drive done: ", failures, " failure(s)")
	get_tree().quit(1 if failures > 0 else 0)

func _says(ops: Array) -> Array:
	var out: Array = []
	for op in ops:
		if op.op == "say": out.append(op)
		for o in op.get("options", []): out.append_array(_says(o.commands))
	return out

# Every new line, with the default names, as the talk window shows it: two lines at most.
func _data() -> void:
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	main._show_say("", "あ")
	var font: Font = main.dialogue_body.get_theme_font("font")
	var size: int = main.dialogue_body.get_theme_font_size("font_size")
	var one := font.get_multiline_string_size("あ", HORIZONTAL_ALIGNMENT_LEFT, main.DIALOGUE_TEXT_WIDTH, size).y
	main.dialogue_box.free(); main.dialogue_box = null
	var lines: Array = []
	var per_class: Array = []
	for id in CLASSES:
		var says := _says(DataDB.files["events/elective_%s.json" % id])
		per_class.append(says.size())
		for op in says: lines.append([str(op.speaker), DataDB.text(op.text_key)])
	for key in ["ben1", "ben2", "chloe1", "chloe2"]: lines.append(["", DataDB.text("elective.notice." + key)])
	var long: Array = []
	for l in lines:
		var speaker: String = l[0]; var line: String = l[1]
		for i in range(3):
			var name: String = GameState.data.party[i].name
			speaker = speaker.replace("{m%d}" % i, name); line = line.replace("{m%d}" % i, name)
		line = line.replace("{electives}", "6")
		var full := ("＊「%s」" % line) if speaker.is_empty() else "%s「%s」" % [speaker, line]
		if font.get_multiline_string_size(full, HORIZONTAL_ALIGNMENT_LEFT, main.DIALOGUE_TEXT_WIDTH, size).y > one * 2.0 + 1.0: long.append(full)
	_check("every new line fits in two lines (%d checked) %s" % [lines.size(), long], long.is_empty())
	_check("each class has 12 to 16 lines %s" % [per_class], per_class.all(func(n): return n >= 12 and n <= 16))
	var base: Dictionary = DataDB.files["stages/elective.json"]
	var before := JSON.stringify(base)
	var bad: Array = []
	for id in CLASSES:
		var stage_op: Dictionary = DataDB.files["events/elective_%s.json" % id][0].options[0].commands[0]
		var spec: Dictionary = load("res://scripts/modes/field_map.gd").merged_stage(base, stage_op)
		var teacher: Dictionary = spec.actors.filter(func(a): return a.id == "teacher")[0]
		var record: Array = DataDB.files["npc/teachers.json"].filter(func(t): return t.id == Electives.TEACHERS[id])
		if teacher.art != record[0].art or teacher.cell.map(func(v): return int(v)) != [9, 4]: bad.append([id, "teacher", teacher])
		var points: Array = ["hero"] + spec.actors.map(func(a): return a.id) + spec.props.map(func(p): return p.id)
		for p in spec.props:
			if InteriorArt.trimmed(str(p.art)).is_empty(): bad.append([id, "art", p.art])
		for op in DataDB.files["events/elective_%s.json" % id][0].options[0].commands:
			if op.op == "fx" and not (op.from in points and op.to in points): bad.append([id, "fx", op.from, op.to])
		var students: Array = spec.actors.filter(func(a): return a.id != "teacher")
		if students.size() < 4 or students.size() > 5 or not students.all(func(a): return a.seat and not str(a.art).begins_with("companion")): bad.append([id, "students"])
	_check("stages: the teacher's own art, 4-5 seated students without Ben or Chloe, known props and effect points %s" % [bad], bad.is_empty())
	_check("merging a stage leaves the shared file untouched", JSON.stringify(base) == before)

# The event that is due on this map with these flags ("" = none). All matches are counted too.
func _due(flags: Dictionary, area: String) -> String:
	GameState.data.flags = flags.duplicate()
	main._setup_field_map(area, Vector2i(7, 11))
	return main._due_trigger()

func _taken(ids: Array) -> Dictionary:
	var out := FREE.duplicate()
	for id in ids: out["ch01.elective_" + id] = true
	return out

func _rules() -> void:
	var ids: Array = CLASSES.keys()
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	GameState.data.day = 2
	var wrong: Array = []
	for id in ids:
		var room := "cls_%02d" % CLASSES[id][0]
		var event := "elective_" + str(id)
		main._clear()
		for c in [["free", FREE, event], ["not started", FREE.merged({"ch01.free_started": false}, true), "exam_brief" if id == "element" else ""],
			["announced", FREE.merged({"ch01.exam_announced": true}), ""], ["taken", _taken([id]), ""],
			["five others", _taken(ids.filter(func(i): return i != id).slice(0, 5)), event],
			["six others", _taken(ids.filter(func(i): return i != id).slice(0, 6)), ""]]:
			var got := _due(c[1], room)
			if got != c[2]: wrong.append([id, c[0], got])
	_check("triggers: offered only in the free period, once each, until six are taken %s" % [wrong], wrong.is_empty())
	main.trigger_list = [{"event": "probe", "area": "cls_02", "min_electives": 3, "require_flags": ["ch01.free_started"]}]
	var seen: Array = [2, 3, 4].map(func(n): return _due(_taken(ids.slice(0, n)), "cls_02"))
	main.trigger_list = []
	_check("triggers: min_electives is a lower bound %s" % [seen], seen == ["", "probe", "probe"])
	# the element classroom is shared with the end of the chapter: never two triggers at once
	var overlap: Array = []
	for flags in [FREE, _taken(["element"]), FREE.merged({"ch01.exam_announced": true}), FREE.merged({"ch01.exam_announced": true, "ch01.exam.passed": true}), FREE.merged({"ch01.free_started": false}, true)]:
		var matches: Array = DataDB.files["triggers/ch01.json"].filter(func(t): return t.area == "cls_01" and not t.has("rect") \
			and t.get("require_flags", []).all(func(f): return flags.get(f, false)) and not t.get("forbid_flags", []).any(func(f): return flags.get(f, false)))
		if matches.size() > 1: overlap.append(matches.map(func(t): return t.event))
	_check("triggers: nothing overlaps in the element classroom %s" % [overlap], overlap.is_empty())
	var notice := func(n: int, extra: Dictionary) -> Array: return Electives.notices(_taken(ids.slice(0, n)).merged(extra))
	_check("notices: the first events after class 1, the second after class 3 if the first is done",
		notice.call(1, {}) == ["elective.notice.ben1", "elective.notice.chloe1"] and notice.call(2, {}) == [] and notice.call(3, {}) == []
		and notice.call(3, {"ch01.ben_ev1": true}) == ["elective.notice.ben2"] and notice.call(3, {"ch01.chloe_ev1": true, "ch01.chloe_ev2": true}) == [])

func _in_lab(teacher: String) -> bool:
	var area := "lab_" + teacher.right(2)
	return Story.plan(area, GameState.data.flags, 2, {}, "", []).entries.any(func(e): return e[0] == teacher)

func _teachers() -> void:
	var wrong: Array = []
	for id in CLASSES:
		var t: String = Electives.TEACHERS[id]
		for c in [[FREE.merged({"ch01.free_started": false}, true), true], [FREE, false], [_taken([id]), true], [FREE.merged({"ch01.exam_announced": true}), true]]:
			GameState.data.flags = c[0].duplicate()
			if _in_lab(t) != c[1]: wrong.append([id, c])
	GameState.data.flags = FREE.duplicate()
	_check("teachers: out of the lab only in the free period while their class is to be taken %s" % [wrong.size()], wrong.is_empty())
	_check("teachers: the chiefs stay", [1, 5, 7, 9, 11, 13, 15, 17].all(func(n): return _in_lab("npc.t%02d" % n)))

# Walks in from the corridor, as a player does.
func _walk_in(id: String, flags: Dictionary) -> void:
	var c: Array = CLASSES[id]
	await _prepare(flags, c[1])
	await main._on_field_transition("cls_%02d" % c[0], Vector2i(7, 11))
	await _wait(0.5)

func _prepare(flags: Dictionary, area: String) -> void:
	main.runner.cancel()
	if main.dialogue_box: main.dialogue_box.free(); main.dialogue_box = null
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	GameState.data.flags = flags.duplicate()
	GameState.data.day = 2
	for p in GameState.data.party: p.joined = true
	main._clear(); main.ambient.reset(); main.place_shown = area; main.objective_announced = ""
	main._setup_field_map(area, Vector2i(7, 2))
	await _wait(0.4)

func _asking() -> bool:
	return main.dialogue_box != null and _button(main.dialogue_box, "受ける") != null and _button(main.dialogue_box, "やめる") != null

func _prompt() -> String:
	return main.dialogue_box.find_children("*", "Label", true, false)[0].text

func _on_screen(control: Control) -> bool:
	var r := control.get_global_rect()
	return r.position.x >= 0 and r.position.y >= 0 and r.end.x <= 480 and r.end.y <= 270

func _pick(text: String) -> void:
	_button(main.dialogue_box, text).pressed.emit()
	await _wait(0.5)

func _all_classes() -> void:
	for id in CLASSES:
		var spell: String = CLASSES[id][2]
		await _walk_in(id, FREE)
		var asked: bool = _asking() and main.runner.current_event == "elective_" + str(id)
		_check("%s: entering the classroom asks first" % id, asked)
		DirAccess.remove_absolute("user://save_auto.json") # only this class may have written it
		if not asked: continue
		var record: Dictionary = DataDB.get_record(spell)
		_check("%s: the question names the spell, its cost and the places left" % id, _prompt().contains("覚える呪文：%s　MP%d" % [record.name, record.mp_cost]) and _prompt().contains("残り6"))
		await _wait(0.3)
		_check("%s: the question fits the screen" % id, _on_screen(main.dialogue_box))
		await _shot("%s_00_ask" % id)
		_button(main.dialogue_box, "受ける").pressed.emit()
		await _wait(0.8)
		var fm = main.field_map
		var teacher: Sprite2D = fm.stage_points.get("teacher")
		var feet := _screen(teacher) if teacher != null else Vector2.ZERO
		_check("%s: the teacher stands on screen above the window, the party is not in the room" % id, teacher != null and feet.y < 150.0 and feet.y > 24.0
			and fm.followers.all(func(s): return not s.visible) and fm.npc_sprites.all(func(e): return not e.sprite.visible))
		var lines := await _play(str(id))
		await _wait(0.5)
		var want: int = _says(DataDB.files["events/elective_%s.json" % id]).size() + 2 # the two notices of the first class
		_check("%s: every line was played (%d of %d)" % [id, lines, want], lines == want)
		_check("%s: the flag is set, only the hero learned %s" % [id, spell], GameState.data.flags.get("ch01.elective_" + str(id), false) and Electives.count(GameState.data.flags) == 1
			and GameState.data.party[0].spells.count(spell) == 1 and (spell == "spell.fire_1" or not GameState.data.party[1].spells.has(spell) and not GameState.data.party[2].spells.has(spell)))
		var saved = SaveManager.core.load_game("save_auto")
		_check("%s: autosaved after the class" % id, saved != null and saved.flags.get("ch01.elective_" + str(id), false) and saved.party[0].spells.has(spell))
		_check("%s: the party is back and the teacher returns to the lab" % id, main.field_map.followers.all(func(s): return s.visible) and _in_lab(Electives.TEACHERS[id]))
		main.field_map.move_dir("up")
		await _wait(0.6)
		_check("%s: the class does not come again" % id, not main.runner.active)

func _decline() -> void:
	await _walk_in("barrier", FREE)
	var spells: Array = GameState.data.party[0].spells.duplicate()
	await _pick("やめる")
	_check("decline: nothing is learned or flagged", not main.runner.active and main.dialogue_box == null and Electives.count(GameState.data.flags) == 0 and GameState.data.party[0].spells == spells)
	for d in ["up", "up", "down"]:
		main.field_map.move_dir(d)
		await _wait(0.5)
	_check("decline: walking about in the room does not ask again", not main.runner.active and main.field_map.cell == Vector2i(7, 10))
	await main._on_field_transition("m1_west", Vector2i(52, 2))
	await main._on_field_transition("cls_04", Vector2i(7, 11))
	await _wait(0.5)
	_check("decline: after leaving the room it is asked again", _asking())
	await _pick("やめる")
	main._clear(); main._setup_field_map("cls_04", Vector2i(7, 11)) # as after loading a save
	await _wait(0.4)
	_check("decline: not remembered by a new map (it is never saved)", main._due_trigger() == "elective_barrier")
	# the element classroom: the desk asks even after "no"
	await _walk_in("element", FREE)
	await _pick("やめる")
	main._clear(); main._setup_field_map("cls_01", Vector2i(7, 5))
	await _wait(0.4)
	main.elective_declined = "cls_01"
	main.field_map.move_dir("up"); main.field_map.interact()
	await _wait(0.4)
	_check("desk: checking the element desk offers the class", _asking() and main.runner.current_event == "elective_element")
	await _pick("やめる")
	GameState.data.flags["ch01.elective_element"] = true
	main.field_map.interact()
	await _wait(0.4)
	_check("desk: nothing once the element class is taken (no exam talk in the free period)", not main.runner.active)
	# the announcement of the free period (3.23d) ends in this room: it must not run into the element class
	await _prepare(FREE, "cls_01")
	main._on_event_finished("free_start")
	await _wait(0.3)
	_check("free_start ending here counts as a refusal for the room", main._due_trigger() == "")

func _limit() -> void:
	var ids: Array = CLASSES.keys()
	await _walk_in("craft", _taken(ids.slice(0, 5)))
	_check("sixth class: one place left in the question", _asking() and _prompt().contains("残り1"))
	await _pick("受ける")
	await _play("sixth")
	_check("sixth class: six taken", Electives.count(GameState.data.flags) == 6)
	var asked: Array = []
	for id in ["potion", "illusion"]: # the two that were left out
		var flags: Dictionary = GameState.data.flags.duplicate()
		await _walk_in(id, flags)
		if main.runner.active: asked.append(id)
	_check("after six the other two classes are closed %s" % [asked], asked.is_empty())
	GameState.data.flags = _taken(ids.slice(1, 7))
	main._clear(); main._setup_field_map("cls_01", Vector2i(7, 5))
	await _wait(0.4)
	main.field_map.move_dir("up"); main.field_map.interact()
	await _wait(0.4)
	_check("after six the element desk offers nothing", not main.runner.active)
