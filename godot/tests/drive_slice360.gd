extends SceneTree
# Slice 3.60: NPC lines follow the second-term phases (A back home to the tournament, B after the tournament,
# C after the bond event, D after the exam notice). Talks to representative NPCs in each phase, and checks that
# every NPC has a line of the phase's pool.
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

	# Representative talks in every phase: the window shows a line of that phase's pool, never a first-term one.
	for phase in ["A", "B", "C", "D"]:
		_set_flags(phase)
		var student_pool := _pool("student", phase)
		var teacher_pool := _pool("teacher", phase)
		for id in REPRESENTATIVE_STUDENTS:
			main._talk_student(id)
			await _wait(0.1)
			_check("phase %s: %s says a student line (%s)" % [phase, id, main.dialogue_full_text], _in_pool(main.dialogue_full_text, student_pool))
		for id in REPRESENTATIVE_TEACHERS:
			main._talk_student(id)
			await _wait(0.1)
			_check("phase %s: %s says a teacher line (%s)" % [phase, id, main.dialogue_full_text], _in_pool(main.dialogue_full_text, teacher_pool))
		main._talk_fixed("elena")
		await _wait(0.1)
		_check("phase %s: elena says a teacher-pool line" % phase, _in_pool(main.dialogue_full_text, teacher_pool))
		main._talk_mira()
		await _wait(0.1)
		var mira_ok: bool = (phase == "A" and main.dialogue_full_text.contains(_db().text("term2.mira"))) or (phase != "A" and _in_pool(main.dialogue_full_text, teacher_pool))
		_check("phase %s: Mira says her phase line (%s)" % [phase, main.dialogue_full_text], mira_ok)

	# Every NPC (students, campus residents, teachers) gets a line of the current phase's pool.
	var ids: Array = []
	for s in _db().files.get("npc/students.json", []): ids.append(str(s.id))
	for r in _db().files.get("npc/campus.json", []): ids.append(str(r.id))
	for t in _db().files.get("npc/teachers.json", []): ids.append(str(t.id))
	for phase in ["A", "B", "C", "D"]:
		_set_flags(phase)
		var missing: Array = []
		for id in ids:
			var key: String = main._npc_line_key(id)
			if not key.begins_with("term2pool.") or not key.contains(".%s." % phase): missing.append(id)
		_check("phase %s: all %d NPCs get a pool line (missing: %s)" % [phase, ids.size(), missing], missing.is_empty())

	# Talk scenes on the map: the first term's exam-passed scenes (stage s5) do not play in the second term.
	# (Story itself is not preloaded here: it needs the DataDB autoload at compile time.)
	for phase in ["A", "B", "C", "D"]:
		_set_flags(phase)
		var scene_off := true
		for area in ["dining", "dorm", "yard", "forest", "hall_main", "out_yard", "out_front"]:
			main.ambient.reset()
			main.ambient.plan(area)
			if not main.ambient.scene.is_empty(): scene_off = false
		_check("phase %s: no first-term talk scene in any area" % phase, scene_off)

	# Before the second term nothing changes: the first-term lines still come, and never a pool line.
	_set_flags("")
	var first_term_key: String = main._npc_line_key("npc.toma")
	_check("first term: toma keeps his own stage line (%s)" % first_term_key, first_term_key.begins_with("npc.toma.") and not first_term_key.begins_with("term2pool"))

	print("SLICE360 DONE failures=%d" % failures)
	quit(1 if failures > 0 else 0)

# The window shows "speaker「line」", so a line counts when the shown text contains it.
func _in_pool(text: String, pool: Array) -> bool:
	for line in pool:
		if text.contains(line): return true
	return false

func _unique(items: Array) -> int:
	var seen := {}
	for item in items: seen[item] = true
	return seen.size()
