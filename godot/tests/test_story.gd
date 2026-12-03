extends SceneTree
# Data invariants for slice 3.11 (story stages, student placements, ambient scenes, triggers).
# Reads the JSON files directly, so it runs with --script like test_core.

var failures := 0

func _initialize() -> void:
	_run()

func _check(label: String, passed: bool) -> void:
	print(("PASS: " if passed else "FAIL: ") + label)
	if not passed: failures += 1

func _json(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/" + path))

func _run() -> void:
	var students: Array = _json("npc/students.json")
	var scenes: Array = _json("ambient/ch01.json")
	var triggers: Array = _json("triggers/ch01.json")
	var text: Dictionary = _json("text/ja.json")
	var flags: Dictionary = _json("flags.json")
	var stages := ["s1", "s2", "s3", "s4", "s5"]

	_check("students: 8 NPCs, each with a place in all five stages", students.size() == 8 and students.all(func(s): return stages.all(func(st): return s.places.has(st))))
	var clean := true
	for st in stages:
		var seen := {}
		var count := 0
		for s in students:
			if not s.places.has(st): continue
			count += 1
			var p: Dictionary = s.places[st]
			var key := "%s@%s" % [p.area, p.cell]
			if seen.has(key): clean = false
			seen[key] = s.id
		if count != 8: clean = false
	_check("students: eight NPCs per stage, each on its own cell of an area", clean)

	var lines_ok := true
	for s in students:
		for st in stages:
			var base := "%s.%s" % [s.id, st]
			if not text.has(base + ".1"): lines_ok = false
			if s.name != "生徒" and not text.has(base + ".2"): lines_ok = false
	_check("students: every stage has a personal line (named NPCs have at least two)", lines_ok)

	# Slice 3.17: 20 teachers in lab_01..lab_20 and the students around campus.
	var teachers: Array = _json("npc/teachers.json")
	var campus: Array = _json("npc/campus.json")
	var labs_ok: bool = teachers.size() == 20
	for i in range(teachers.size()):
		if str(teachers[i].id) != "npc.t%02d" % (i + 1) or str(teachers[i].area) != "lab_%02d" % (i + 1): labs_ok = false
		if not str(teachers[i].art) in ["teacher_m", "teacher_f"] or str(teachers[i].title).is_empty(): labs_ok = false
	_check("teachers: T01..T20 each in the lab of the same number, with a subject and teacher art", labs_ok)
	var names := {}
	var ids := {}
	var every_line := true
	for r in students + teachers + campus:
		ids[r.id] = true
		if r.name != "生徒": names[r.name] = int(names.get(r.name, 0)) + 1
	for r in teachers + campus:
		for st in stages:
			if not text.has("%s.%s.1" % [r.id, st]): every_line = false
	_check("residents: unique ids and names across students, teachers and campus", ids.size() == students.size() + teachers.size() + campus.size() and names.values().all(func(n): return n == 1))
	_check("residents: every teacher and campus student has a line in all five stages", every_line)

	var fixed_ok := true
	for who in ["elena", "headmaster"]:
		for st in stages:
			if not text.has("npc.%s.%s.1" % [who, st]): fixed_ok = false
	_check("fixed NPCs (Elena, Albert) have one line per stage", fixed_ok)

	var scene_ok := true
	var scene_count := 0
	var voice_count := 0
	var seen_scene := {}
	for rec in scenes:
		if rec.kind == "voice": voice_count += 1
		if rec.kind == "scene":
			scene_count += 1
			var cells := {}
			for m in rec.members:
				var key := "%s,%s" % [m.cell[0], m.cell[1]]
				if cells.has(key): scene_ok = false
				cells[key] = true
		for line in rec.lines:
			if not text.has(line.text_key): scene_ok = false
			if not str(line.text_key).begins_with(str(rec.id) + "."): scene_ok = false
		if seen_scene.has(rec.id): scene_ok = false
		seen_scene[rec.id] = true
	_check("ambient: 27 scenes (21 first-term, 6 second-term), 33 overheard voices, every line has a registered text key", scene_ok and scene_count == 27 and voice_count == 33)

	var scene_area := {}
	for rec in scenes:
		if rec.kind != "scene": continue
		var key := "%s@%s" % [rec.area, rec.stage]
		if scene_area.has(key): scene_ok = false
		scene_area[key] = true
	_check("ambient: at most one scene per area and stage (ambient.md 1-2 rule)", scene_ok)

	var trigger_ok := true
	var flag_list: Array = flags.flags
	for t in triggers:
		if not FileAccess.file_exists("res://data/events/%s.json" % t.event): trigger_ok = false
		for f in t.get("require_flags", []) + t.get("forbid_flags", []):
			if not flag_list.has(f): trigger_ok = false
		if t.has("rect") and t.rect.size() != 4: trigger_ok = false
	_check("triggers: each names an existing event and registered flags; rects are [x, y, w, h]", trigger_ok and triggers.size() == 25)

	# Slice 3.23d: the free period has one way in (the classroom) and one way out (the assembly, which has no place).
	var starts := triggers.filter(func(t): return t.event == "free_start")
	_check("triggers: free_start takes the place of exam_brief in the element classroom", starts.size() == 1 and starts[0].area == "cls_01" and starts[0].require_flags == ["ch01.cave_done"]
		and starts[0].forbid_flags == ["ch01.exam_announced", "ch01.free_started"] and not triggers.any(func(t): return t.event in ["exam_brief", "assembly"]))
	var sets := func(event: String) -> Array: return (_json("events/%s.json" % event) as Array).filter(func(o): return o.op == "flag").map(func(o): return o.id)
	_check("events: free_start opens the free period, the assembly announces the exam", sets.call("free_start") == ["ch01.free_started"] and sets.call("assembly") == ["ch01.exam_announced"])

	print("Story data checks: ", failures, " failure(s)")
	quit(1 if failures > 0 else 0)
