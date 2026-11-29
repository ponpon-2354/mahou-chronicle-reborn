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
	_check("ambient: 21 scenes, 19 overheard voices, every line has a registered text key", scene_ok and scene_count == 21 and voice_count == 19)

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
	_check("triggers: each names an existing event and registered flags; rects are [x, y, w, h]", trigger_ok and triggers.size() == 6)

	print("Story data checks: ", failures, " failure(s)")
	quit(1 if failures > 0 else 0)
