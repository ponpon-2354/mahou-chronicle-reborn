extends SceneTree
# Slice 3.60: NPC lines follow the second-term phases (A back home to the tournament, B after the tournament,
# C after the bond event, D after the exam notice). Slice 3.65: each NPC says their own npc2 lines (the pool is the
# fallback), and each phase has its own talk scenes and voices. The first term stays as before.
#   xvfb-run godot --path godot --script "res://tests/drive_slice360.gd"   (foreground, under 5 minutes)

var failures := 0
var main: Node

# Flags that a real second-term save has, with the first-term exam already passed (the state that used to
# keep the old exam lines on screen).
const BASE := {"ch01.tour_done": true, "ch01.lesson_done": true, "ch01.cave_done": true, "ch01.exam_announced": true,
	"ch01.exam.passed": true, "ch01.forest_resolved": true, "ch01.report_done": true, "ch01.term1_done": true,
	"ch01.second_term": true}
const PHASE_EXTRA := {
	"A": {},
	"B": {"ch01.tournament_done": true},
	"C": {"ch01.tournament_done": true, "ch01.bond_done": true},
	"D": {"ch01.tournament_done": true, "ch01.bond_done": true, "ch01.year_end_notice_done": true},
}
const REPRESENTATIVE_STUDENTS := ["npc.toma", "npc.anna", "npc.neri"]
const REPRESENTATIVE_TEACHERS := ["npc.t01", "npc.t09"]
# Slice 3.65: the talk scenes by phase [scene id, area], and the voices by phase [voice id, area].
const SCENES := {
	"A": [["amb2.rikka_anna.A", "m1_lobby"], ["amb2.toma_kevin.A", "an1_dining"], ["amb2.sophie_neri.A", "d1_f1"]],
	"B": [["amb2.gareth_dean.B", "m1_lobby"], ["amb2.roy_neri.B", "d1_f1"]],
	"C": [["amb2.elena_neri.C", "m1_lobby"]],
	"D": [],
}
const VOICES := {
	"A": [["t02_kurt", "cls_01"], ["bruno_kai", "out_yard"]],
	"B": [["bruno_kai", "out_yard"], ["sera_fina", "lib_main"], ["lily_derek", "an1_dining"]],
	"C": [["t03_lena", "cls_02"], ["lise_t12", "greenhouse"], ["sera_colette", "lib_main"], ["toma_gustav", "an1_dining"]],
	"D": [["anna_dean", "m1_lobby"], ["t01_roy", "cls_01"], ["toma_sophie", "an1_dining"], ["sera_fina", "lib_main"], ["helen_billy", "d1_f1"]],
}

func _initialize() -> void:
	_run()

func _check(label: String, passed: bool) -> void:
	print(("PASS: " if passed else "FAIL: ") + label)
	if not passed: failures += 1

# Autoloads are not known at compile time under --script, so they are fetched from the root.
func _db() -> Node: return get_root().get_node("DataDB")
func _gs() -> Node: return get_root().get_node("GameState")

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout

# The pool of one kind ("student" or "teacher") in one phase, read from the text table.
func _pool(kind: String, phase: String) -> Array:
	var lines: Array = []
	var n := 1
	while _db().text("term2pool.%s.%s.%d" % [kind, phase, n]) != "term2pool.%s.%s.%d" % [kind, phase, n]:
		lines.append(_db().text("term2pool.%s.%s.%d" % [kind, phase, n]))
		n += 1
	return lines

func _set_flags(phase: String) -> void:
	var flags := BASE.duplicate()
	if phase != "":
		for k in PHASE_EXTRA[phase]: flags[k] = true
	else:
		flags.erase("ch01.second_term")
	_gs().data.flags = flags

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(main)
	await _wait(1.0)
	_gs().data.day = 20

	# The pools: 23 lines in all, four phases, and no line shared between phases.
	var all_lines: Array = []
	for phase in ["A", "B", "C", "D"]:
		for kind in ["student", "teacher"]:
			all_lines.append_array(_pool(kind, phase))
	_check("pools: 23 lines, none empty or shared across phases", all_lines.size() == 23 and all_lines.size() == _unique(all_lines))

	# Representative talks in every phase: the window shows that NPC's own npc2 line, all different.
	for phase in ["A", "B", "C", "D"]:
		_set_flags(phase)
		main.ambient.reset() # no scene placed: talking gives the personal line
		var said: Array = []
		for id in REPRESENTATIVE_STUDENTS + REPRESENTATIVE_TEACHERS + ["elena", "headmaster", "mira"]:
			if id == "mira": main._talk_mira()
			elif id == "elena" or id == "headmaster": main._talk_fixed(id)
			else: main._talk_student(id)
			await _wait(0.1)
			var shown: String = main.dialogue_full_text
			var own := _lines("npc2.%s.%s" % [id.trim_prefix("npc."), phase])
			if id == "mira" and phase == "A": own = [_db().text("term2.mira")]
			_check("phase %s: %s says their own line (%s)" % [phase, id, shown], _in_pool(shown, own))
			said.append(shown)
		_check("phase %s: the %d representatives all say different lines" % [phase, said.size()], said.size() == _unique(said))

	# Every NPC (students, campus residents, teachers) has individual lines in every phase; no two say the same.
	var ids: Array = []
	for f in ["npc/students.json", "npc/campus.json", "npc/teachers.json"]:
		for r in _db().files.get(f, []): ids.append(str(r.id))
	for phase in ["A", "B", "C", "D"]:
		_set_flags(phase)
		var missing: Array = []
		var texts: Array = []
		for id in ids:
			var key: String = main._npc_line_key(id)
			if not key.begins_with("npc2.%s.%s." % [id.trim_prefix("npc."), phase]): missing.append(id)
			texts.append(_db().text(key))
		_check("phase %s: all %d NPCs get an npc2 line (missing: %s)" % [phase, ids.size(), missing], missing.is_empty())
		_check("phase %s: no two NPCs say the same line (%d different)" % [phase, _unique(texts)], _unique(texts) == ids.size())

	# Without individual lines the pool still answers.
	_set_flags("B")
	var fallback: String = main._npc_line_key("npc.nobody")
	_check("no individual line: falls back to the pool (%s)" % fallback, fallback.begins_with("term2pool.student.B."))

	# Talk scenes: each is placed in its area and phase, the others stand on their cells, and talking plays it.
	# (Story is loaded at run time: it needs the DataDB autoload at compile time.)
	var story = load("res://scripts/core/story.gd")
	for phase in ["A", "B", "C", "D"]:
		_set_flags(phase)
		for row in SCENES[phase]:
			main.ambient.reset()
			var entries: Array = main.ambient.plan(row[1])
			var scene: Dictionary = main.ambient.scene
			_check("phase %s: %s has scene %s" % [phase, row[1], row[0]], str(scene.get("id", "")) == row[0])
			if scene.is_empty(): continue
			for m in scene.members:
				if str(m.who) == "elena": continue
				var cell := Vector2i(int(m.cell[0]), int(m.cell[1]))
				var here: Array = entries.filter(func(e): return str(e[0]) == "npc." + str(m.who))
				_check("%s: %s stands once, on %s" % [row[0], m.who, cell], here.size() == 1 and here[0][1] == cell)
				var others: Array = entries.filter(func(e): return e[1] == cell)
				_check("%s: nobody else on %s" % [row[0], cell], others.size() == 1)
			var texts: Array = scene.lines.map(func(l): return _db().text(str(l.text_key)))
			_check("%s: lines are in the text table" % row[0], texts.all(func(t): return not str(t).begins_with("amb2.")))
			var who: String = story.member_ids(scene)[0]
			main._talk_student(who)
			await _wait(0.1)
			_check("%s: talking to %s plays the scene" % [row[0], who], main.dialogue_full_text.contains(texts[0]))
			main.talk_queue.clear()
		for row in VOICES[phase]:
			var voice: Dictionary = story.voice_for(row[1], _gs().data.flags, {})
			_check("phase %s: %s has voice %s" % [phase, row[1], row[0]], str(voice.get("id", "")) == "amb2.%s.%s" % [row[0], phase])

	# The first term's scenes (stage s5, exam passed) do not play in the second term, and none of the new ones before it.
	for phase in ["A", "B", "C", "D", ""]:
		_set_flags(phase)
		var wrong: Array = []
		for area in ["m1_lobby", "an1_dining", "an2_shop", "d1_f1", "d1_f2", "m2_hall", "cls_01", "forest", "out_front"]:
			main.ambient.reset()
			main.ambient.plan(area)
			var sid := str(main.ambient.scene.get("id", ""))
			if sid != "" and sid.begins_with("amb2.") != (phase != ""): wrong.append(sid)
		_check("phase '%s': only that term's talk scenes (wrong: %s)" % [phase, wrong], wrong.is_empty())
	_set_flags("")
	main.ambient.reset()
	main.ambient.plan("m1_lobby")
	_check("first term s5: the lobby still has elena_rikka", str(main.ambient.scene.get("id", "")) == "amb.elena_rikka.s5")

	# Before the second term nothing changes: the first-term lines still come, and never a pool line.
	_set_flags("")
	var first_term_key: String = main._npc_line_key("npc.toma")
	_check("first term: toma keeps his own stage line (%s)" % first_term_key, first_term_key.begins_with("npc.toma.") and not first_term_key.begins_with("term2pool"))

	print("SLICE360 DONE failures=%d" % failures)
	quit(1 if failures > 0 else 0)

# The numbered lines under one key base.
func _lines(base: String) -> Array:
	var lines: Array = []
	var n := 1
	while _db().text("%s.%d" % [base, n]) != "%s.%d" % [base, n]:
		lines.append(_db().text("%s.%d" % [base, n]))
		n += 1
	return lines

# The window shows "speaker「line」", so a line counts when the shown text contains it.
func _in_pool(text: String, pool: Array) -> bool:
	for line in pool:
		if text.contains(line): return true
	return false

func _unique(items: Array) -> int:
	var seen := {}
	for item in items: seen[item] = true
	return seen.size()
