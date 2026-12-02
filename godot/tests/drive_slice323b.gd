extends "res://tests/shot_slice321.gd"
# Slice 3.23b / 3.28: the elective classes, where the hero picks the spell. Also the dining-hall meeting with Ben,
# which is over once the first lesson is done. The free period itself comes in 3.23d, so the flags are set here.
#   DISPLAY=:98 godot --path godot res://tests/drive_slice323b.tscn [-- --shots=/some/existing/dir]
const Electives = preload("res://scripts/core/electives.gd")
const Story = preload("res://scripts/core/story.gd")
const FreePeriod = preload("res://scripts/core/free_period.gd")

# The hero's spells after the two lessons (slice 3.30: Heal is learned in the second).
const BASE := ["spell.fire_1", "spell.heal"]
# field -> [classroom, corridor, what a hero who knows BASE can pick at first]
const ROOMS := {"element": [1, "m1_west", ["spell.aqua", "spell.ice_needle", "spell.wind_bird", "spell.thunder"]],
	"healing": [2, "m1_west", ["spell.heal_circle"]], "barrier": [4, "m1_west", ["spell.shield"]], "alchemy": [5, "m1_west", ["spell.soften", "spell.armor_break"]],
	"potion": [6, "m1_east", ["spell.mana_share"]], "stars": [7, "m1_east", ["spell.foresight"]],
	"illusion": [8, "m1_east", ["spell.mirage", "spell.slow", "spell.power_down"]], "craft": [9, "m1_east", ["spell.boost"]]}
# The flags of the eight classes of the old fixed system (before 3.28), as saves hold them.
const OLD := ["element", "summon", "barrier", "alchemy", "potion", "stars", "illusion", "craft"]
const FREE := {"ch01.tour_done": true, "ch01.m1_met_dorm": true, "ch01.m1_met_dining": true, "ch01.m1_met_yard": true, "ch01.m2_seen_library": true,
	"ch01.lesson_done": true, "ch01.practical_briefed": true, "ch01.cave_done": true, "ch01.cave_return_talked": true, "ch01.free_started": true}

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	Engine.time_scale = 3.0
	await _dining()
	await _data()
	_rules()
	_teachers()
	await _all_classes()
	await _removed()
	await _prerequisites()
	await _decline()
	await _limit()
	print("Slice 3.23b drive done: ", failures, " failure(s)")
	get_tree().quit(1 if failures > 0 else 0)

# 3.28: the first meeting in the dining hall is only before the first lesson.
func _dining() -> void:
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	var toured := {"ch01.tour_done": true}
	var got: Array = [_due(toured, "an1_dining"), _due(toured.merged({"ch01.lesson_done": true}), "an1_dining"), _due(FREE.merged({"ch01.m1_met_dining": false}, true), "an1_dining")]
	_check("dining: Ben is met before the first lesson, never after it %s" % [got], got == ["m1_meet_dining", "", ""])
	await _prepare(toured.merged({"ch01.lesson_done": true}), "out_west")
	await main._on_field_transition("an1_dining", Vector2i(20, 23))
	await _wait(0.5)
	_check("dining: walking in after the first lesson starts nothing", not main.runner.active and not GameState.data.flags.get("ch01.m1_met_dining", false))

func _says(ops: Array) -> Array:
	var out: Array = []
	for op in ops:
		if op.op == "say": out.append(op)
	return out

# Slice 3.33: every spell has its own lesson (the "lessons" table of the field's file); the old shared one is the fallback.
func _lesson(field: String, spell := "") -> Array:
	var head: Dictionary = DataDB.files["events/elective_%s.json" % field][0]
	return head.get("lessons", {}).get(spell, head.lesson)

func _lessons(field: String) -> Array:
	var out: Array = []
	for spell in Electives.SPELLS:
		if Electives.SPELLS[spell][0] == field: out.append([spell, _lesson(field, spell)])
	return out

# Every line of the classes, with every spell of the field, as the talk window shows it: two lines at most.
func _data() -> void:
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	main._show_say("", "あ")
	var font: Font = main.dialogue_body.get_theme_font("font")
	var size: int = main.dialogue_body.get_theme_font_size("font_size")
	var one := font.get_multiline_string_size("あ", HORIZONTAL_ALIGNMENT_LEFT, main.DIALOGUE_TEXT_WIDTH, size).y
	main.dialogue_box.free(); main.dialogue_box = null
	var lines: Array = []
	var per_class: Array = []
	var missing: Array = []
	for field in ROOMS:
		var info: Array = Electives.FIELDS[field]
		for spell in Electives.SPELLS:
			if Electives.SPELLS[spell][0] != field: continue
			var says := _says(_lesson(field, spell))
			per_class.append(says.size())
			var record := DataDB.get_record(spell)
			for op in says:
				if not [str(info[2]), "{m0}", "生徒", ""].has(str(op.speaker)): missing.append([spell, "speaker", op.speaker])
				if DataDB.text(op.text_key) == op.text_key: missing.append(op.text_key)
				lines.append([str(op.speaker), DataDB.text(op.text_key).replace("{spell}", record.name).replace("{spell_desc}", DataDB.text(record.description_key))])
		for kind in ["full", "empty"]:
			var key := "elective.%s.%s" % [field, kind]
			if DataDB.text(key) == key: missing.append(key)
			lines.append([str(info[2]), DataDB.text(key)])
	for key in ["ben1", "ben2", "chloe1", "chloe2"]: lines.append(["", DataDB.text("elective.notice." + key)])
	var long: Array = []
	for l in lines:
		var speaker: String = l[0]; var line: String = l[1]
		for i in range(3):
			var name: String = GameState.data.party[i].name
			speaker = speaker.replace("{m%d}" % i, name); line = line.replace("{m%d}" % i, name)
		line = line.replace("{electives}", "8")
		var full := ("＊「%s」" % line) if speaker.is_empty() else "%s「%s」" % [speaker, line]
		if font.get_multiline_string_size(full, HORIZONTAL_ALIGNMENT_LEFT, main.DIALOGUE_TEXT_WIDTH, size).y > one * 2.0 + 1.0: long.append(full)
	_check("every text key exists %s" % [missing], missing.is_empty())
	_check("every class line fits in two lines (%d checked) %s" % [lines.size(), long], long.is_empty())
	_check("each class has 11 to 40 lines, one lesson per spell (%d) %s" % [per_class.size(), per_class], per_class.size() == 17 and per_class.all(func(n): return n >= 11 and n <= 40))
	_check("the announcement and the count speak of eight", DataDB.text("free.choose").contains("八つまで") and DataDB.text("elective.count").contains("/8") and Electives.LIMIT == 8)
	var base: Dictionary = DataDB.files["stages/elective.json"]
	var before := JSON.stringify(base)
	var bad: Array = []
	for field in ROOMS:
		for entry in _lessons(field):
			bad.append_array(_stage_problems(field, entry[1], base))
	_check("stages: the teacher's own art, 4-5 seated students without Ben or Chloe, known props and effect points %s" % [bad], bad.is_empty())
	_check("merging a stage leaves the shared file untouched", JSON.stringify(base) == before)

func _stage_problems(field: String, ops: Array, base: Dictionary) -> Array:
	var bad: Array = []
	for _once in range(1):
		var stage_op: Dictionary = ops[0]
		var spec: Dictionary = load("res://scripts/modes/field_map.gd").merged_stage(base, stage_op)
		var teacher: Dictionary = spec.actors.filter(func(a): return a.id == "teacher")[0]
		var record: Array = DataDB.files["npc/teachers.json"].filter(func(t): return t.id == Electives.FIELDS[field][1])
		if teacher.art != record[0].art or teacher.cell.map(func(v): return int(v)) != [9, 4] or Electives.FIELDS[field][2] != record[0].name + "先生" \
			or not str(record[0].title).begins_with(Electives.FIELDS[field][3]): bad.append([field, "teacher", teacher])
		var points: Array = ["hero"] + spec.actors.map(func(a): return a.id) + spec.props.map(func(p): return p.id)
		for p in spec.props:
			if InteriorArt.trimmed(str(p.art)).is_empty(): bad.append([field, "art", p.art])
		for op in ops:
			if op.op == "fx" and not (op.from in points and (op.to == "" or Array(str(op.to).split("+")).all(func(t): return t in points))): bad.append([field, "fx", op.from, op.to])
		var students: Array = spec.actors.filter(func(a): return a.id != "teacher")
		if students.size() < 4 or students.size() > 5 or not students.all(func(a): return a.seat and not str(a.art).begins_with("companion")): bad.append([field, "students"])
	return bad

# Slice 3.30: a save already past the healing lesson gets Heal on loading; one before it does not.
func _old_saves() -> void:
	var cases := [[{}, 0], [{"ch01.practical_briefed": true}, 0], [{"ch01.lesson2_done": true}, 1], [{"ch01.cave_entered": true}, 1], [{"ch01.cave_done": true}, 1]]
	var wrong: Array = []
	for c in cases:
		for has in [false, true]:
			GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
			GameState.data.flags = c[0].duplicate()
			for p in GameState.data.party: p.spells = BASE.duplicate() if has else ["spell.fire_1"]
			var loaded = SaveManager.core.load_game("save_manual_3") if SaveManager.save_slot("save_manual_3") else null
			var want: int = 1 if has else c[1]
			if loaded == null or not loaded.party.all(func(p): return p.spells.count("spell.heal") == want): wrong.append([c[0], has])
	_check("old saves: Heal is given on loading only past the lesson, never twice %s" % [wrong], wrong.is_empty())

# The event that is due on this map with these flags ("" = none).
func _due(flags: Dictionary, area: String) -> String:
	GameState.data.flags = flags.duplicate()
	main._setup_field_map(area, Vector2i(7, 11))
	return main._due_trigger()

# A free period with these elective flags set (the part after "ch01.elective_").
func _taken(ids: Array) -> Dictionary:
	var out := FREE.duplicate()
	for id in ids: out["ch01.elective_" + id] = true
	return out

func _rules() -> void:
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	GameState.data.day = 2
	var wrong: Array = []
	for field in ROOMS:
		var room := "cls_%02d" % ROOMS[field][0]
		var event := "elective_" + str(field)
		main._clear()
		for c in [["free", FREE, event], ["not started", FREE.merged({"ch01.free_started": false}, true), "free_start" if field == "element" else ""],
			["announced", FREE.merged({"ch01.exam_announced": true}), ""], ["eight taken", _taken(OLD), event]]:
			var got := _due(c[1], room)
			if got != c[2]: wrong.append([field, c[0], got])
	_check("triggers: every classroom with a spell opens in the free period only %s" % [wrong], wrong.is_empty())
	_check("summoning: its classroom holds no class", _due(FREE, "cls_03") == "" and not FileAccess.file_exists("res://data/events/elective_summon.json"))
	var pool: Array = DataDB.files["spells/basics.json"].map(func(r): return r.id).filter(func(id): return Electives.SPELLS.has(id))
	var flags: Array = Electives.SPELLS.keys().map(func(id): return Electives.flag_of(id))
	_check("table: the roster without Heal (17 with Fire, 16 left for the hero), each with its own flag", pool.size() == 17 and Electives.SPELLS.size() == 17 and not Electives.SPELLS.has("spell.heal") and flags.all(func(f): return flags.count(f) == 1))
	_check("old saves: the eight old class flags count as eight, six as six", Electives.count(_taken(OLD)) == 8 and Electives.count(_taken(OLD.slice(0, 6))) == 6)
	# a save from before 3.27: the craft class taught Power Up, so Boost is neither counted twice nor offered
	_check("old saves: a flag already set closes its spell, a known spell is not offered", Electives.available("craft", _taken(["craft"]), ["spell.fire_1", "spell.power_up"]) == []
		and Electives.available("element", FREE, ["spell.fire_1", "spell.aqua"]) == ["spell.ice_needle", "spell.wind_bird", "spell.thunder"])
	# slice 3.30: a 3.28 save that picked Heal keeps the spell; that class no longer counts
	_check("3.28 save with Heal as an elective: not counted, Heal Circle open", Electives.count(_taken(["heal", "element"])) == 1
		and Electives.available("healing", _taken(["heal"]), BASE) == ["spell.heal_circle"])
	_old_saves()
	var announced := _taken(OLD.slice(0, 6)).merged({"ch01.exam_announced": true})
	_check("old saves: announced with six goes on (no class, no second assembly)", _due(announced, "cls_09") == "" and not FreePeriod.ready(announced, {}))
	main.trigger_list = [{"event": "probe", "area": "cls_02", "min_electives": 3, "require_flags": ["ch01.free_started"]}]
	var seen: Array = [2, 3, 4].map(func(n): return _due(_taken(OLD.slice(0, n)), "cls_02"))
	main.trigger_list = []
	_check("triggers: min_electives is a lower bound %s" % [seen], seen == ["", "probe", "probe"])
	# the element classroom is shared with the end of the chapter: never two triggers at once
	var overlap: Array = []
	for f in [FREE, _taken(["element"]), FREE.merged({"ch01.exam_announced": true}), FREE.merged({"ch01.exam_announced": true, "ch01.exam.passed": true}), FREE.merged({"ch01.free_started": false}, true)]:
		var matches: Array = DataDB.files["triggers/ch01.json"].filter(func(t): return t.area == "cls_01" and not t.has("rect") \
			and t.get("require_flags", []).all(func(x): return f.get(x, false)) and not t.get("forbid_flags", []).any(func(x): return f.get(x, false)))
		if matches.size() > 1: overlap.append(matches.map(func(t): return t.event))
	_check("triggers: nothing overlaps in the element classroom %s" % [overlap], overlap.is_empty())
	var notice := func(n: int, extra: Dictionary) -> Array: return Electives.notices(_taken(OLD.slice(0, n)).merged(extra))
	_check("notices: the first events after class 1, the second after class 3 if the first is done",
		notice.call(1, {}) == ["elective.notice.ben1", "elective.notice.chloe1"] and notice.call(2, {}) == [] and notice.call(3, {}) == []
		and notice.call(3, {"ch01.ben_ev1": true}) == ["elective.notice.ben2"] and notice.call(3, {"ch01.chloe_ev1": true, "ch01.chloe_ev2": true}) == [])

func _in_lab(teacher: String) -> bool:
	var area := "lab_" + teacher.right(2)
	return Story.plan(area, GameState.data.flags, 2, {}, "", []).entries.any(func(e): return e[0] == teacher)

func _teachers() -> void:
	var wrong: Array = []
	for field in ROOMS:
		var t: String = Electives.FIELDS[field][1]
		for c in [[FREE.merged({"ch01.free_started": false}, true), true], [FREE, false], [_taken(OLD), false], [FREE.merged({"ch01.exam_announced": true}), true]]:
			GameState.data.flags = c[0].duplicate()
			if _in_lab(t) != c[1]: wrong.append([field, c])
	GameState.data.flags = FREE.duplicate()
	_check("teachers: on classroom duty for the whole free period %s" % [wrong.size()], wrong.is_empty())
	_check("teachers: the summoning teachers and the chiefs stay", [1, 5, 6, 7, 9, 11, 13, 15, 17].all(func(n): return _in_lab("npc.t%02d" % n)))

# Walks in from the corridor, as a player does.
func _walk_in(field: String, flags: Dictionary, known: Array = BASE) -> void:
	var c: Array = ROOMS[field]
	await _prepare(flags, c[1])
	GameState.data.party[0].spells = known.duplicate()
	await _enter_room(field)

func _enter_room(field: String) -> void:
	await main._on_field_transition("cls_%02d" % ROOMS[field][0], Vector2i(7, 11))
	await _wait(0.5)

func _leave_and_return(field: String) -> void:
	await main._on_field_transition(ROOMS[field][1], Vector2i(7, 2))
	await _enter_room(field)

func _prepare(flags: Dictionary, area: String) -> void:
	main.runner.cancel()
	if main.dialogue_box: main.dialogue_box.free(); main.dialogue_box = null
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	GameState.data.flags = flags.duplicate()
	GameState.data.day = 2
	GameState.data.party[0].spells = BASE.duplicate()
	for p in GameState.data.party: p.joined = true
	main._clear(); main.ambient.reset(); main.place_shown = area; main.objective_announced = ""
	main._setup_field_map(area, Vector2i(7, 2))
	await _wait(0.4)

# The buttons of the open window, [] when there is none.
func _choices() -> Array:
	if main.dialogue_box == null: return []
	return main.dialogue_box.find_children("*", "Button", true, false).filter(func(b): return not b.is_queued_for_deletion()).map(func(b): return b.text)

func _label_of(spell: String) -> String:
	var record := DataDB.get_record(spell)
	return "%s　MP%d" % [record.name, record.mp_cost]

# The list of classes of the room is open with exactly these spells.
func _offers(spells: Array) -> bool:
	return _choices() == spells.map(_label_of) + ["やめる"]

func _asking() -> bool:
	return main.dialogue_box != null and _button(main.dialogue_box, "やめる") != null and _prompt().contains("どの授業を受けますか")

func _prompt() -> String:
	return main.dialogue_box.find_children("*", "Label", true, false)[0].text

func _on_screen(control: Control) -> bool:
	var r := control.get_global_rect()
	return r.position.x >= 0 and r.position.y >= 0 and r.end.x <= 480 and r.end.y <= 270

func _pick(text: String) -> void:
	_button(main.dialogue_box, text).pressed.emit()
	await _wait(0.5)

# Picks a class from the open list and says yes.
func _take(spell: String) -> void:
	await _pick(_label_of(spell))
	await _pick("受ける")

# Every classroom, every spell it offers at first: the list, the question, the lesson, the result.
func _all_classes() -> void:
	for field in ROOMS:
		for spell in ROOMS[field][2]:
			var label := "%s %s" % [field, str(spell).get_extension()]
			await _walk_in(field, FREE)
			var asked: bool = _asking() and main.runner.current_event == "elective_" + str(field)
			_check("%s: entering the classroom lists the classes %s" % [label, _choices()], asked and _offers(ROOMS[field][2]) and _prompt().contains("残り8"))
			DirAccess.remove_absolute("user://save_auto.json") # only this class may have written it
			if not asked: continue
			await _wait(0.3)
			_check("%s: the list fits the screen" % label, _on_screen(main.dialogue_box))
			await _shot("%s_00_list" % field)
			await _pick(_label_of(spell))
			var record: Dictionary = DataDB.get_record(spell)
			_check("%s: the question names the spell, its cost and effect and the places left" % label, _prompt().contains("覚える呪文：" + _label_of(spell))
				and _prompt().contains(DataDB.text(record.description_key)) and _prompt().contains("残り8") and _on_screen(main.dialogue_box) and _choices() == ["受ける", "もどる"])
			await _shot("%s_01_ask_%s" % [field, str(spell).get_extension()])
			await _pick("もどる")
			_check("%s: back returns to the list" % label, _offers(ROOMS[field][2]) and GameState.data.party[0].spells == BASE)
			await _pick(_label_of(spell))
			_button(main.dialogue_box, "受ける").pressed.emit()
			await _wait(0.8)
			var fm = main.field_map
			var teacher: Sprite2D = fm.stage_points.get("teacher")
			var feet := _screen(teacher) if teacher != null else Vector2.ZERO
			_check("%s: the teacher stands on screen above the window, the party is not in the room" % label, teacher != null and feet.y < 150.0 and feet.y > 24.0
				and fm.followers.all(func(s): return not s.visible) and fm.npc_sprites.all(func(e): return not e.sprite.visible))
			var lines := await _play("%s_%s" % [field, str(spell).get_extension()])
			await _wait(0.5)
			var want: int = _says(_lesson(field, spell)).size() + 2 # the two notices of the first class
			_check("%s: every line was played (%d of %d)" % [label, lines, want], lines == want)
			_check("%s: one class counted, only the hero learned it" % label, GameState.data.flags.get(Electives.flag_of(spell), false) and Electives.count(GameState.data.flags) == 1
				and GameState.data.party[0].spells == BASE + [spell] and not GameState.data.party[1].spells.has(spell) and not GameState.data.party[2].spells.has(spell))
			var saved = SaveManager.core.load_game("save_auto")
			_check("%s: autosaved after the class" % label, saved != null and saved.flags.get(Electives.flag_of(spell), false) and saved.party[0].spells.has(spell))
			_check("%s: the party is back" % label, main.field_map.followers.all(func(s): return s.visible))
			main.field_map.move_dir("up")
			await _wait(0.6)
			_check("%s: one class a visit" % label, not main.runner.active)

# A spell once learned is gone from the list; a room with nothing left gives one line and no class.
func _removed() -> void:
	await _walk_in("element", FREE)
	await _take("spell.ice_needle")
	await _play("removed_ice")
	await _wait(0.5)
	main.field_map.move_dir("up"); await _wait(0.5)
	main._clear(); main._setup_field_map("cls_01", Vector2i(7, 5)); main.elective_declined = "cls_01"; main.elective_attended = "cls_01"
	await _wait(0.4)
	main.field_map.move_dir("up"); main.field_map.interact()
	await _wait(0.4)
	_check("one class a visit: the desk is closed after it too", not main.runner.active)
	await _leave_and_return("element")
	_check("removed: next visit the learned spell is gone %s" % [_choices()], _offers(["spell.aqua", "spell.wind_bird", "spell.thunder"]) and _prompt().contains("残り7"))
	await _walk_in("stars", FREE)
	await _take("spell.foresight")
	await _play("removed_stars")
	await _wait(0.5)
	await _leave_and_return("stars")
	var line: String = main.dialogue_full_text if main.dialogue_box != null else ""
	_check("empty room: the teacher's line only, no class %s" % [line], main.runner.active and _button(main.dialogue_box, "やめる") == null and line.contains("ノルン先生")
		and line.replace("\n", "").contains(DataDB.text("elective.stars.empty").replace("\n", "")))
	await _shot("empty_line")
	var count := await _play("empty")
	await _wait(0.3)
	main.field_map.move_dir("up"); await _wait(0.5)
	_check("empty room: one line, then quiet for the rest of the visit", count == 1 and not main.runner.active and Electives.count(GameState.data.flags) == 1)

# Heal Circle, Multi Boost and Shield only after the spell they build on.
func _prerequisites() -> void:
	for c in [["craft", "spell.boost", "spell.multi_boost"], ["barrier", "spell.shield", "spell.protect"]]:
		var field: String = c[0]
		await _walk_in(field, FREE)
		_check("prerequisite %s: not listed before %s %s" % [str(c[2]).get_extension(), str(c[1]).get_extension(), _choices()], _offers([c[1]]))
		await _take(c[1])
		await _play("pre_" + field)
		await _wait(0.5)
		await _leave_and_return(field)
		_check("prerequisite %s: listed after it %s" % [str(c[2]).get_extension(), _choices()], _offers([c[2]]))
		await _take(c[2])
		await _play("post_" + field)
		await _wait(0.5)
		_check("prerequisite %s: learned" % str(c[2]).get_extension(), GameState.data.party[0].spells.has(c[2]) and Electives.count(GameState.data.flags) == 2)
	# Heal Circle builds on Heal, which the hero has from the second lesson: Heal itself is never listed
	await _walk_in("healing", FREE)
	_check("healing room: only Heal Circle is listed, not Heal %s" % [_choices()], _offers(["spell.heal_circle"]))
	await _take("spell.heal_circle")
	await _play("circle")
	await _wait(0.5)
	await _leave_and_return("healing")
	_check("healing room: with Heal Circle taken the teacher says there is nothing left", _button(main.dialogue_box, "やめる") == null
		and main.dialogue_full_text.replace("\n", "").contains(DataDB.text("elective.healing.empty").replace("\n", "")))
	await _play("circle_empty")
	_check("prerequisite heal_circle: closed without Heal", Electives.available("healing", FREE, ["spell.fire_1"]) == [])

func _decline() -> void:
	await _walk_in("barrier", FREE)
	var spells: Array = GameState.data.party[0].spells.duplicate()
	await _pick("やめる")
	_check("decline: nothing is learned or flagged", not main.runner.active and main.dialogue_box == null and Electives.count(GameState.data.flags) == 0 and GameState.data.party[0].spells == spells)
	for d in ["up", "up", "down"]:
		main.field_map.move_dir(d)
		await _wait(0.5)
	_check("decline: walking about in the room does not ask again", not main.runner.active and main.field_map.cell == Vector2i(7, 10))
	await _leave_and_return("barrier")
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
	_check("desk: checking the element desk offers the classes", _asking() and main.runner.current_event == "elective_element")
	await _pick("やめる")
	# the announcement of the free period (3.23d) ends in this room: it must not run into the element class
	await _prepare(FREE, "cls_01")
	main._on_event_finished("free_start")
	await _wait(0.3)
	_check("free_start ending here counts as a refusal for the room", main._due_trigger() == "")

func _limit() -> void:
	await _walk_in("craft", _taken(["element", "barrier", "alchemy", "potion", "stars", "illusion", "summon"]))
	_check("eighth class: one place left in the question", _asking() and _prompt().contains("残り1"))
	await _take("spell.boost")
	await _play("eighth")
	await _wait(0.5)
	_check("eighth class: eight taken", Electives.count(GameState.data.flags) == 8)
	var flags: Dictionary = GameState.data.flags.duplicate()
	var known: Array = GameState.data.party[0].spells.duplicate()
	var wrong: Array = []
	for field in ROOMS:
		await _walk_in(field, flags, known)
		var line: String = main.dialogue_full_text.replace("\n", "") if main.dialogue_box != null else ""
		if _button(main.dialogue_box if main.dialogue_box != null else main, "やめる") != null or not line.contains(DataDB.text("elective.%s.full" % field).replace("\n", "")): wrong.append([field, line])
		if field == "craft": await _shot("full_line")
		await _play("full_" + str(field))
		await _wait(0.3)
		if Electives.count(GameState.data.flags) != 8 or GameState.data.party[0].spells != known or main.runner.active: wrong.append([field, "changed"])
	_check("after eight every classroom only says so %s" % [wrong], wrong.is_empty())
	main._clear(); main._setup_field_map("cls_01", Vector2i(7, 5))
	await _wait(0.4)
	main.field_map.move_dir("up"); main.field_map.interact()
	await _wait(0.4)
	_check("after eight the element desk says so too", main.runner.active and _button(main.dialogue_box, "やめる") == null and main.dialogue_full_text.replace("\n", "").contains(DataDB.text("elective.element.full").replace("\n", "")))
	await _play("full_desk")
