extends RefCounted
# Slice 3.18: names of the areas, the current objective of chapter 1, and the campus map data.
# Read only: the objective is derived from the existing flags, nothing here is saved.

const FreePeriod = preload("res://scripts/core/free_period.gd")

const LEGACY_NAMES := {"tower": "星見の塔", "basement": "本館地下", "arena": "闘技場", "forest": "学院の森", "forest_deep": "学院の森 奥", "forest_heart": "学院の森 最奥", "forest_stream": "学院の森 沢", "forest_pass": "学院の森 峠道", "trek_heart": "学院の森 不時着地点", "trek_deep": "学院の森 深部", "trek_forest": "学院の森 踏破路",
	"cave": "訓練洞窟 地下1階", "cave_b2": "訓練洞窟 地下2階", "cave_b3": "訓練洞窟 地下3階"}
const OWN_ROOM := "d1_203"

static var _records: Dictionary = {}

static func records() -> Dictionary:
	if _records.is_empty():
		for part in ["honkan", "annex", "dorm"]:
			for rec in JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/%s.json" % part)): _records[str(rec.id)] = rec
	return _records

static func area_name(area: String) -> String:
	if LEGACY_NAMES.has(area): return LEGACY_NAMES[area]
	var text := str(records().get(area, {}).get("name", area))
	return text + "（自分の部屋）" if area == OWN_ROOM else text

# What a door plate or a labelled thing says. id: a text key (sign.*) or the area behind the door.
static func sign_text(id: String, party: Array) -> String:
	if id.begins_with("sign."): return DataDB.text(id)
	if id.begins_with("d1_") and id.trim_prefix("d1_").is_valid_int():
		var number := id.trim_prefix("d1_")
		var owner: int = {"203": 0, "210": 1, "217": 2}.get(number, -1)
		if owner >= 0 and owner < party.size(): return "第1寮 %s号室。名札に「%s」と書いてある。" % [number, party[owner].name]
		if number == "207": return "第1寮 207号室。「空室・予備寝具置場」と書いてある。"
		return "第1寮 %s号室。" % number
	return "名札に「%s」と書いてある。" % area_name(id)

# ---- what to do next (chapter 1) ----
# The healing lesson (slice 3.22) comes between the briefing and the cave. A save from before it whose party has
# already been in the cave is not held back: for them the lesson stays open (its trigger) but is not required.
static func healing_lesson_due(flags: Dictionary) -> bool:
	if not flags.get("ch01.practical_briefed", false): return false
	return not (flags.get("ch01.lesson2_done", false) or flags.get("ch01.cave_entered", false) or flags.get("ch01.cave_done", false))

# First matching row wins: [done when this flag is set, text, area the marker points at].
# quests and party are only read in the free period (slice 3.23d): its progress and the companions' names.
static func objective(flags: Dictionary, day: int, quests: Dictionary = {}, party: Array = []) -> Dictionary:
	if flags.get("ch01.year1_done", false): return {"text": "", "area": ""}
	if not flags.get("ch01.tour_done", false): return {"text": "入学式に出て、校内見学についていく。", "area": "hall_main"}
	if not flags.get("ch01.lesson_done", false):
		if day < 2: return {"text": "第1寮2Fの自分の部屋（203号室）で、黄色いベッドを調べて休む。", "area": OWN_ROOM}
		return {"text": "本館1Fの教室（元素魔法）へ行き、ミラ先生の授業を受ける。", "area": "cls_01"}
	if healing_lesson_due(flags): return {"text": "本館1Fの教室（治癒術）へ行き、マルタ先生の授業を受ける。", "area": "cls_02"}
	for row in [
		["ch01.practical_briefed", "教室（元素魔法）で、ミラ先生から実習の説明を聞く。", "cls_01"],
		["ch01.cave_done", "前庭の東にある訓練洞窟に入り、最奥で待つミラ先生のところへ行く。", "cave_b3"],
		["ch01.exam_announced", "教室（元素魔法）へ戻り、ミラ先生に実習の結果を聞く。", "cls_01"],
		["ch01.exam.passed", "東庭の裏門から学院の森へ入り、試験用の魔物を倒す。", "forest"],
		["ch01.report_done", "教室（元素魔法）へ戻り、ミラ先生に試験の結果を報告する。", "cls_01"]]:
		if flags.get(row[0], false): continue
		if row[0] == "ch01.exam_announced" and FreePeriod.active(flags): return _named(FreePeriod.objective(flags, quests), party)
		return {"text": row[1], "area": row[2]}
	# Slice 3.43 / 3.44: the end of the first term and the airship home. Slice 3.46: the second term, where two classes
	# come before the tournament (made in slice 3.47).
	if flags.get("ch01.second_term", false):
		if not flags.get("ch01.tournament_done", false):
			# Slice 3.52: once both classes are taken, a night's sleep brings the day of the tournament (data/events/sleep.json).
			if flags.get("ch01.term2_ready", false) and not flags.get("ch01.tm_selected", false): return {"text": "寮で休んで、大会の日を迎えよう", "area": OWN_ROOM}
			return {"text": "闘技場でミラ先生に話しかけて、大会を進めよう" if flags.get("ch01.tm_selected", false) else "大会に向けて、呪文を2つ受講しよう", "area": "arena" if flags.get("ch01.tm_selected", false) else ""}
		if not flags.get("ch01.bond_done", false):
			# Slice 3.59a: the call to the meeting room, a night's sleep, the port, the crash in the forest.
			if flags.get("ch01.bond_crashed", false): return {"text": "森を抜けて学院を目指そう", "area": "forest"}
			if flags.get("ch01.bond_ready", false): return {"text": "飛空艇港へ行こう", "area": "out_port"}
			if flags.get("ch01.bond_called", false): return {"text": "寮で休んで、出発の朝を迎えよう", "area": OWN_ROOM}
			return {"text": "教員会議室へ行こう", "area": "meeting"}
		return {"text": "闘技場でミラ先生に話しかけて、学年末試験に臨もう", "area": "arena"}
	if flags.get("ch01.term1_done", false): return {"text": "飛空艇乗り場へ行こう", "area": "out_port"}
	if flags.get("ch01.term_rested", false): return {"text": "ホールの集会に参加しよう", "area": "hall_main"}
	return {"text": "寮で休もう", "area": OWN_ROOM}

static func _named(goal: Dictionary, party: Array) -> Dictionary:
	for i in range(party.size()): goal.text = goal.text.replace("{m%d}" % i, str(party[i].name))
	return goal

# Areas to walk through from `from` to `to`, both included (empty when unreachable). table: field_map's areas.
static func route(table: Dictionary, from: String, to: String) -> Array:
	var previous := {from: ""}
	var queue := [from]
	while not queue.is_empty():
		var here: String = queue.pop_front()
		if here == to:
			var path: Array = []
			while here != "":
				path.push_front(here)
				here = previous[here]
			return path
		for t in table.get(here, {}).get("transitions", {}):
			var next := str(table[here].transitions[t][0])
			if not previous.has(next):
				previous[next] = here
				queue.append(next)
	return []

# ---- map pages ----
# A box is [label, rect, areas shown by it, label baseline below the top of the rect (optional)].
# Places follow the maps in data/maps (slice 3.20): up is north, and a line joins two boxes only where
# there is a way between them. north / south / west / east are the sides of the area that holds the door.
const PAGES := ["学院全体", "本館", "別館ほか", "第1寮"]
const FLOOR_LINE := {1: 34.0} # page -> y of the line between 2F (above) and 1F

static func _span(prefix: String, from: int, to: int, form := "%02d") -> Array:
	var out: Array = []
	for i in range(from, to + 1): out.append(prefix + form % i)
	return out

static func _dorm(n: int) -> Array:
	return records().keys().filter(func(a): return str(a).begins_with("d%d_" % n))

static func _main_building() -> Array:
	return _span("cls_", 1, 10) + _span("lab_", 1, 20) + ["m1_lobby", "m1_west", "m1_east", "m1_north", "m2_hall", "m2_west", "m2_east",
		"hall_main", "lib_main", "lib_upper", "infirmary", "council", "meeting", "hm_room", "dm_room", "basement", "arena"]

static func boxes(page: int) -> Array:
	match page:
		0:
			return [
				["寮エリア", Rect2(106, 0, 180, 52), ["out_dorm"], 30],
				["第5寮", Rect2(110, 3, 44, 14), _dorm(5)], ["第6寮", Rect2(238, 3, 44, 14), _dorm(6)],
				["大浴場", Rect2(172, 3, 48, 14), ["bath_lobby", "bath_m", "bath_w"]],
				["第3寮", Rect2(110, 19, 44, 14), _dorm(3)], ["第4寮", Rect2(238, 19, 44, 14), _dorm(4)],
				["第1寮", Rect2(110, 35, 44, 14), _dorm(1)], ["第2寮", Rect2(238, 35, 44, 14), _dorm(2)],
				["校庭", Rect2(126, 56, 140, 20), ["out_yard"]],
				["本館", Rect2(126, 80, 140, 20), _main_building()],
				["前庭", Rect2(106, 104, 180, 32), ["out_front"], 30],
				["礼拝堂", Rect2(110, 107, 44, 14), ["chapel"]], ["星見の塔", Rect2(228, 107, 54, 14), ["tower"]],
				["正門前", Rect2(106, 139, 180, 15), ["out_gate"]], ["守衛所", Rect2(224, 140, 56, 13), ["guard"]],
				["西庭", Rect2(4, 56, 98, 48), ["out_west"], 29],
				["別館", Rect2(10, 59, 86, 15), ["an1_dining", "an_kitchen", "an2_shop"]], ["魔導工房", Rect2(40, 87, 56, 14), ["workshop"]],
				["東庭", Rect2(290, 56, 92, 48), ["out_east"], 29],
				["温室", Rect2(294, 59, 34, 14), ["greenhouse"]], ["訓練場", Rect2(332, 59, 46, 14), ["train"]], ["召喚獣舎", Rect2(294, 87, 56, 14), ["beast"]],
				["学院の森", Rect2(386, 70, 28, 36), ["forest", "forest_deep", "forest_heart", "trek_heart", "trek_deep", "trek_forest", "forest_stream", "forest_pass"]],
				# the cave door is on the upper part of the 前庭's east side; the way to the 東庭 leaves it lower down
				["訓練洞窟", Rect2(290, 107, 60, 14), ["cave", "cave_b2", "cave_b3"]],
			["飛空艇港", Rect2(302, 14, 84, 24), ["out_port", "port_guard"]]]
		1:
			var list: Array = [["研究室 T01〜T10", Rect2(0, 0, 146, 14), _span("lab_", 1, 10)], ["研究室 T11〜T20", Rect2(268, 0, 146, 14), _span("lab_", 11, 20)],
				["副校長室", Rect2(150, 0, 40, 14), ["dm_room"]], ["校長室", Rect2(192, 0, 30, 14), ["hm_room"]], ["会議室", Rect2(224, 0, 40, 14), ["meeting"]],
				["2F 西研究廊下", Rect2(0, 17, 150, 14), ["m2_west"]], ["2F 階段ホール", Rect2(154, 17, 106, 14), ["m2_hall"]], ["2F 東研究廊下", Rect2(264, 17, 150, 14), ["m2_east"]],
				["校庭へ", Rect2(176, 38, 62, 13), ["out_yard"]],
				["医務室", Rect2(100, 55, 50, 14), ["infirmary"]], ["1F 北ホール", Rect2(154, 55, 106, 14), ["m1_north"]], ["自治会室", Rect2(264, 55, 60, 14), ["council"]],
				["地下", Rect2(190, 72, 34, 12), ["basement"]], # its stairs are in the middle of the north hall
				["1F 大ロビー", Rect2(154, 86, 106, 42), ["m1_lobby"], 33], ["▲大階段2Fへ", Rect2(171, 89, 72, 13), []],
				["講堂", Rect2(0, 103, 34, 14), ["hall_main"]], ["1F 西廊下", Rect2(38, 103, 112, 14), ["m1_west"]],
				["1F 東廊下", Rect2(264, 103, 98, 14), ["m1_east"]], ["図書室", Rect2(366, 92, 48, 34), ["lib_main", "lib_upper"]],
				["前庭へ", Rect2(176, 134, 62, 14), ["out_front"]]]
			var subjects := ["元素", "治癒", "召喚", "結界", "変成", "薬", "占星", "幻影", "工学", "古代"]
			for i in range(5):
				list.append([subjects[i], Rect2(38 + i * 23, 87, 22, 14), ["cls_%02d" % (i + 1)]])
				list.append([subjects[i + 5], Rect2(264 + i * 20, 87, 19, 14), ["cls_%02d" % (i + 6)]])
			return list
		2:
			return [["厨房", Rect2(0, 2, 46, 14), ["an_kitchen"]], ["別館2F 売店", Rect2(50, 2, 72, 14), ["an2_shop"]], ["別館1F 食堂", Rect2(0, 20, 122, 26), ["an1_dining"]],
				["西庭", Rect2(0, 52, 122, 62), ["out_west"], 28], ["魔導工房", Rect2(60, 94, 58, 15), ["workshop"]],
				["男湯", Rect2(134, 0, 54, 13), ["bath_m"]], ["女湯", Rect2(196, 0, 54, 13), ["bath_w"]], ["大浴場・休憩所", Rect2(140, 17, 104, 14), ["bath_lobby"]],
				["寮エリア", Rect2(134, 35, 116, 15), ["out_dorm"]],
				["第2〜6寮 2F", Rect2(276, 17, 138, 14), _rooms("f2") + _rooms("rm") + _rooms("rw")], ["第2〜6寮 1F談話室", Rect2(276, 35, 138, 15), _rooms("f1")],
				["校庭", Rect2(134, 55, 116, 16), ["out_yard"]], ["本館", Rect2(134, 76, 116, 16), _main_building()],
				["前庭", Rect2(134, 97, 116, 40), ["out_front"], 24],
				["東庭", Rect2(262, 52, 152, 62), ["out_east"], 38], ["温室", Rect2(268, 56, 40, 15), ["greenhouse"]], ["屋内訓練場", Rect2(340, 56, 70, 15), ["train"]], ["召喚獣舎", Rect2(268, 94, 60, 15), ["beast"]]]
		3:
			var list: Array = [["寮監室", Rect2(130, 0, 44, 15), ["d1_2warden"]], ["3F 踊り場", Rect2(179, 0, 56, 15), ["d1_up"]], ["自習室", Rect2(240, 0, 44, 15), ["d1_2study"]],
				["2F 男子廊下", Rect2(34, 36, 130, 14), ["d1_2m"]], ["2F 階段ホール", Rect2(168, 22, 78, 42), ["d1_f2"]], ["2F 女子廊下", Rect2(250, 36, 130, 14), ["d1_2w"]],
				["洗面", Rect2(0, 36, 32, 14), ["d1_2m_wash", "d1_2m_wc", "d1_2m_bath"]], ["洗面", Rect2(382, 36, 32, 14), ["d1_2w_wash", "d1_2w_wc", "d1_2w_bath"]],
				["1F 談話室", Rect2(148, 78, 118, 24), ["d1_f1"]], ["寮エリアへ", Rect2(172, 112, 70, 14), ["out_dorm"]]]
			for i in range(7):
				for spec in [[207 - i, 34, 20], [214 - i, 34, 52], [215 + i, 250, 20], [222 + i, 250, 52]]:
					list.append([str(spec[0]), Rect2(int(spec[1]) + i * 19, spec[2], 18, 14), ["d1_%d" % spec[0]]])
			return list
	return []

# The ways drawn between boxes: [area the line starts at, area it ends at, x, y, x, y, ...].
static func paths(page: int) -> Array:
	match page:
		0:
			return [["out_dorm", "out_port", 286, 26, 302, 26], ["out_yard", "out_dorm", 196, 56, 196, 52], ["m1_north", "out_yard", 196, 80, 196, 76], ["m1_lobby", "out_front", 196, 100, 196, 104],
				["out_front", "out_gate", 196, 136, 196, 139],
				["out_yard", "out_west", 126, 66, 102, 66], ["out_yard", "out_east", 266, 66, 290, 66], ["out_east", "forest", 382, 88, 386, 88],
				["out_front", "cave", 286, 114, 290, 114],
				["out_front", "out_west", 106, 130, 53, 130, 53, 104], ["out_front", "out_east", 286, 130, 366, 130, 366, 104]]
		1:
			return [["m2_hall", "m2_west", 154, 24, 150, 24], ["m2_hall", "m2_east", 260, 24, 264, 24],
				["m1_north", "out_yard", 207, 55, 207, 51], ["m1_north", "infirmary", 154, 62, 150, 62], ["m1_north", "council", 260, 62, 264, 62],
				["m1_north", "basement", 207, 69, 207, 72], ["m1_lobby", "m1_north", 166, 86, 166, 69], ["m1_lobby", "m1_north", 248, 86, 248, 69],
				["m1_lobby", "m1_west", 154, 110, 150, 110], ["m1_lobby", "m1_east", 260, 110, 264, 110],
				["m1_west", "hall_main", 38, 110, 34, 110], ["m1_east", "lib_main", 362, 110, 366, 110], ["m1_lobby", "out_front", 207, 128, 207, 134]]
		2:
			return [["an1_dining", "an_kitchen", 23, 20, 23, 16], ["an1_dining", "an2_shop", 100, 20, 100, 16], ["out_west", "an1_dining", 41, 52, 41, 46],
				["bath_lobby", "bath_m", 161, 17, 161, 13], ["bath_lobby", "bath_w", 223, 17, 223, 13], ["out_dorm", "bath_lobby", 192, 35, 192, 31],
				["out_dorm", "d2_f1", 250, 42, 276, 42], ["d2_f1", "d2_f2", 345, 35, 345, 31],
				["out_yard", "out_dorm", 192, 55, 192, 50], ["m1_north", "out_yard", 192, 76, 192, 71], ["m1_lobby", "out_front", 192, 92, 192, 97],
				["out_yard", "out_west", 134, 63, 122, 63], ["out_yard", "out_east", 250, 63, 262, 63],
				["out_front", "out_west", 134, 128, 41, 128, 41, 114], ["out_front", "out_east", 250, 128, 338, 128, 338, 114]]
		3:
			return [["d1_f2", "d1_2warden", 178, 22, 160, 15], ["d1_f2", "d1_up", 207, 22, 207, 15], ["d1_f2", "d1_2study", 236, 22, 254, 15],
				["d1_f2", "d1_2m", 168, 43, 164, 43], ["d1_f2", "d1_2w", 246, 43, 250, 43],
				["d1_2m", "d1_2m_wash", 34, 43, 32, 43], ["d1_2w", "d1_2w_wash", 380, 43, 382, 43],
				["d1_f2", "d1_f1", 207, 64, 207, 78], ["d1_f1", "out_dorm", 207, 102, 207, 112]]
	return []

static func _rooms(suffix: String) -> Array:
	var out: Array = []
	for n in range(2, 7): out.append("d%d_%s" % [n, suffix])
	return out
