extends RefCounted
# Chapter 1 story helpers (design.md 4-2, 4-3, 4-5; ambient.md 2-1). Pure functions over flags and the
# data files: nothing here is saved. What has been heard lives in the ambient node (memory only).

const FIXED := ["teacher_mira", "elena", "headmaster"]

# Story stage for the student NPCs (design 4-2): the first matching rule wins.
static func stage(flags: Dictionary) -> String:
	if flags.get("ch01.exam.passed", false): return "s5"
	if flags.get("ch01.exam_announced", false): return "s4"
	if flags.get("ch01.cave_done", false): return "s3"
	if flags.get("ch01.lesson_done", false): return "s2"
	return "s1"

# Slice 3.60: the phase of the second term that NPC talk follows. "" before the second term. A: back from home to
# the tournament day; B: after the tournament to the bond event; C: after the bond event to the exam notice;
# D: from the notice to the year-end exam. (Old saves without the notice flag: the exam having begun counts as D.)
static func term2_phase(flags: Dictionary) -> String:
	if not flags.get("ch01.second_term", false): return ""
	if flags.get("ch01.year1_done", false) or flags.get("ch01.year_end_notice_done", false) or flags.get("ch01.year_end_exam_active", false): return "D"
	if flags.get("ch01.bond_done", false): return "C"
	if flags.get("ch01.tournament_done", false): return "B"
	return "A"

# The stage that picks the overheard scenes and voices. In the second term it is the phase (A-D, slice 3.65),
# so the first term's stages (the exam, the forest) do not come back there.
static func talk_stage(flags: Dictionary) -> String:
	var phase := term2_phase(flags)
	return phase if phase != "" else stage(flags)

static func is_teacher(id: String) -> bool:
	return DataDB.files.get("npc/teachers.json", []).any(func(t): return str(t.id) == id)

static func student_grade(id: String) -> int:
	for s in DataDB.files.get("npc/students.json", []) + DataDB.files.get("npc/campus.json", []):
		if str(s.id) == id: return int(s.get("grade", 1))
	return 1

static func student_name(short_id: String) -> String:
	for s in DataDB.files.get("npc/students.json", []):
		if str(s.id) == "npc." + short_id: return str(s.name)
	return "生徒"

# People who stay in one place (slice 3.17): the 20 teachers in their labs and the students around campus.
static func residents() -> Array:
	return DataDB.files.get("npc/teachers.json", []) + DataDB.files.get("npc/campus.json", [])

# Name shown in the talk window. Teachers also show their subject, which is how a lab is identified.
static func speaker_name(id: String) -> String:
	for r in residents():
		if str(r.id) == id:
			return "%s先生（%s）" % [r.name, r.title] if r.has("title") else str(r.name)
	return student_name(id.trim_prefix("npc."))

static func _tint(value: Variant) -> Color:
	if value is Array and value.size() == 3: return Color(float(value[0]), float(value[1]), float(value[2]))
	return Color.WHITE

# One placement entry for the map: [kind, cell, art, tint]. The kind "npc.<id>" is also the interaction id.
static func _student_entry(student: Dictionary, cell: Array) -> Array:
	return ["%s" % student.id, Vector2i(int(cell[0]), int(cell[1])), str(student.art), _tint(student.get("tint", null))]

static func _conditions_met(rec: Dictionary, flags: Dictionary, day: int) -> bool:
	if int(rec.get("max_day", 999)) < day: return false
	for f in rec.get("require_flags", []):
		if not flags.get(str(f), false): return false
	for f in rec.get("forbid_flags", []):
		if flags.get(str(f), false): return false
	return true

# Placements for one map. Returns {"entries": [...], "scene": {...} or {}, "visitors": ["npc.x", ...]}.
# Before the tour is over only Rikka stands in the hall (design 4-5); no scenes are shown before it.
static func plan(area: String, flags: Dictionary, day: int, heard: Dictionary, prev_area: String, prev_visitors: Array) -> Dictionary:
	var result := {"entries": [], "scene": {}, "visitors": []}
	var students: Array = DataDB.files.get("npc/students.json", [])
	if not flags.get("ch01.tour_done", false):
		if area == "hall_main":
			for s in students:
				if str(s.id) == "npc.rikka": result.entries.append(_student_entry(s, [13, 9]) + ["up"])
		return result
	var st := stage(flags)
	for s in students:
		var p: Dictionary = s.places.get(st, {})
		if str(p.get("area", "")) == area: result.entries.append(_student_entry(s, p.cell))
	# Slice 3.22: while the healing lesson is due, its teacher is getting ready in the classroom (staged by the
	# event), not in her lab.
	# Slice 3.23b: the same for the teachers of the electives still to be taken in the free period.
	var teaching: Array = preload("res://scripts/core/electives.gd").away_teachers(flags)
	if preload("res://scripts/core/campus.gd").healing_lesson_due(flags): teaching.append("npc.t03")
	for r in residents():
		if str(r.area) == area and not str(r.id) in teaching:
			var entry := _student_entry(r, r.cell)
			if r.has("face"): entry.append(str(r.face))
			result.entries.append(entry)
	var scene := {}
	var talk := talk_stage(flags)
	for rec in DataDB.files.get("ambient/ch01.json", []):
		if str(rec.get("kind", "")) != "scene" or str(rec.area) != area or str(rec.stage) != talk: continue
		if heard.has(str(rec.id)) or not _conditions_met(rec, flags, day): continue
		var visitor_ids := _visitor_ids(rec)
		# Rule 4 (ambient.md 2-1): a visitor from the previous map does not appear on a different area.
		if prev_area != "" and prev_area != area and _overlaps(visitor_ids, prev_visitors): continue
		scene = rec
		break
	if not scene.is_empty():
		for m in scene.members:
			var who := str(m.who)
			if who in FIXED: continue
			var id := "npc." + who
			# Only students move. A resident in a scene (slice 3.65) stays on their own cell.
			for s in students:
				if str(s.id) == id:
					_remove_entry(result.entries, id)
					result.entries.append(_student_entry(s, m.cell))
			if str(m.role) == "visitor": result.visitors.append(id)
	result.scene = scene
	# Talking pairs turn to each other (slice 3.16). This also holds once the scene has been heard, as long as
	# the same people still stand on their cells.
	for rec in DataDB.files.get("ambient/ch01.json", []):
		if str(rec.get("kind", "")) == "scene" and str(rec.area) == area and str(rec.stage) == talk: _face_members(result.entries, rec)
	return result

# The host turns to the first other member, everyone else turns to the host. Entries gain a 5th value (facing).
static func _face_members(entries: Array, rec: Dictionary) -> void:
	var members: Array = rec.get("members", [])
	if members.size() < 2: return
	# Only while everyone of the talk is here: a host whose visitor has left faces front again.
	for m in members:
		if str(m.who) in FIXED: continue
		var cell := Vector2i(int(m.cell[0]), int(m.cell[1]))
		if not entries.any(func(e): return str(e[0]) == "npc." + str(m.who) and e[1] == cell): return
	for i in range(members.size()):
		var me: Dictionary = members[i]
		if str(me.who) in FIXED: continue
		var other: Dictionary = members[1 if i == 0 else 0]
		var at := Vector2i(int(me.cell[0]), int(me.cell[1]))
		var delta := Vector2i(int(other.cell[0]), int(other.cell[1])) - at
		var face := ("right" if delta.x > 0 else "left") if delta.x != 0 and absi(delta.x) >= absi(delta.y) else ("up" if delta.y < 0 else "down")
		for entry in entries:
			if str(entry[0]) != "npc." + str(me.who) or entry[1] != at: continue
			if entry.size() > 4: entry[4] = face
			else: entry.append(face)

# Overhear voice for an area and stage (one per area visit; the caller tracks that).
static func voice_for(area: String, flags: Dictionary, heard: Dictionary) -> Dictionary:
	if not flags.get("ch01.tour_done", false): return {}
	var st := talk_stage(flags)
	for rec in DataDB.files.get("ambient/ch01.json", []):
		if str(rec.get("kind", "")) == "voice" and str(rec.area) == area and str(rec.stage) == st and not heard.has(str(rec.id)):
			return rec
	return {}

# Ids that a scene's participants answer to: "npc.<id>" for students, the plain id for fixed NPCs.
static func member_ids(scene: Dictionary) -> Array:
	var out: Array = []
	for m in scene.get("members", []):
		var who := str(m.who)
		out.append(who if who in FIXED else "npc." + who)
	return out

static func _visitor_ids(rec: Dictionary) -> Array:
	var out: Array = []
	for m in rec.get("members", []):
		if str(m.role) == "visitor": out.append("npc." + str(m.who))
	return out

static func _overlaps(a: Array, b: Array) -> bool:
	for x in a:
		if b.has(x): return true
	return false

static func _remove_entry(entries: Array, id: String) -> void:
	for i in range(entries.size() - 1, -1, -1):
		if str(entries[i][0]) == id: entries.remove_at(i)
