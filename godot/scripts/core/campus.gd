extends RefCounted
# Slice 3.18: names of the areas, the current objective of chapter 1, and the campus map data.
# Read only: the objective is derived from the existing flags, nothing here is saved.

const LEGACY_NAMES := {"tower": "星見の塔", "basement": "本館地下", "arena": "闘技場", "forest": "学院の森",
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
# First matching row wins: [done when this flag is set, text, area the marker points at].
static func objective(flags: Dictionary, day: int) -> Dictionary:
	if not flags.get("ch01.tour_done", false): return {"text": "入学式に出て、校内見学についていく。", "area": "hall_main"}
	if not flags.get("ch01.lesson_done", false):
		if day < 2: return {"text": "第1寮2Fの自分の部屋（203号室）で、黄色いベッドを調べて休む。", "area": OWN_ROOM}
		return {"text": "本館1Fの教室（元素魔法）へ行き、ミラ先生の授業を受ける。", "area": "cls_01"}
	for row in [
		["ch01.practical_briefed", "教室（元素魔法）のミラ先生に話しかけ、実習の説明を聞く。", "cls_01"],
		["ch01.cave_done", "前庭の東にある訓練洞窟に入り、最奥で待つミラ先生に話しかける。", "cave_b3"],
		["ch01.exam_announced", "訓練洞窟を出て教室（元素魔法）へ戻り、ミラ先生から試験の説明を聞く。", "cls_01"],
		["ch01.exam.passed", "東庭の裏門から学院の森へ入り、試験用の魔物を倒す。", "forest"],
		["ch01.report_done", "教室（元素魔法）のミラ先生に、試験の結果を報告する。", "cls_01"]]:
		if flags.get(row[0], false): continue
		return {"text": row[1], "area": row[2]}
	return {"text": "第1章の実習は終わった。学院を自由に歩ける。", "area": ""}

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

# ---- map pages: [title, size, boxes]; a box is [label, rect, areas shown by it] ----
const PAGES := ["学院全体", "本館", "別館ほか", "第1寮"]

static func _span(prefix: String, from: int, to: int, form := "%02d") -> Array:
	var out: Array = []
	for i in range(from, to + 1): out.append(prefix + form % i)
	return out

static func _dorm(n: int) -> Array:
	return records().keys().filter(func(a): return str(a).begins_with("d%d_" % n))

static func boxes(page: int) -> Array:
	match page:
		0:
			var main_building: Array = _span("cls_", 1, 10) + _span("lab_", 1, 20) + ["m1_lobby", "m1_west", "m1_east", "m1_north", "m2_hall", "m2_west", "m2_east",
				"hall_main", "lib_main", "lib_upper", "infirmary", "council", "meeting", "hm_room", "dm_room", "basement", "arena"]
			return [
				["寮エリア", Rect2(106, 0, 180, 52), ["out_dorm"]],
				["第5寮", Rect2(110, 3, 44, 14), _dorm(5)], ["第6寮", Rect2(238, 3, 44, 14), _dorm(6)],
				["大浴場", Rect2(172, 3, 48, 14), ["bath_lobby", "bath_m", "bath_w"]],
				["第3寮", Rect2(110, 19, 44, 14), _dorm(3)], ["第4寮", Rect2(238, 19, 44, 14), _dorm(4)],
				["第1寮", Rect2(110, 35, 44, 14), _dorm(1)], ["第2寮", Rect2(238, 35, 44, 14), _dorm(2)],
				["校庭", Rect2(126, 56, 140, 20), ["out_yard"]],
				["本館", Rect2(126, 80, 140, 20), main_building],
				["前庭", Rect2(106, 104, 180, 32), ["out_front"]],
				["礼拝堂", Rect2(110, 107, 44, 14), ["chapel"]], ["星見の塔", Rect2(228, 107, 54, 14), ["tower"]],
				["正門前", Rect2(172, 139, 48, 14), ["out_gate"]], ["守衛所", Rect2(224, 139, 48, 14), ["guard"]],
				["西庭", Rect2(4, 56, 98, 68), ["out_west"]],
				["別館", Rect2(10, 59, 86, 16), ["an1_dining", "an_kitchen", "an2_shop"]], ["魔導工房", Rect2(40, 104, 56, 14), ["workshop"]],
				["東庭", Rect2(290, 56, 92, 68), ["out_east"]],
				["温室", Rect2(294, 59, 34, 14), ["greenhouse"]], ["訓練場", Rect2(332, 59, 46, 14), ["train"]], ["召喚獣舎", Rect2(294, 104, 56, 14), ["beast"]],
				["学院の森", Rect2(386, 84, 28, 40), ["forest"]], ["訓練洞窟", Rect2(290, 128, 60, 14), ["cave", "cave_b2", "cave_b3"]]]
		1:
			var list: Array = [["2F 西研究廊下", Rect2(0, 18, 150, 14), ["m2_west"]], ["2F 階段ホール", Rect2(154, 18, 106, 14), ["m2_hall"]], ["2F 東研究廊下", Rect2(264, 18, 150, 14), ["m2_east"]],
				["副校長室", Rect2(154, 0, 50, 16), ["dm_room"]], ["校長室", Rect2(206, 0, 40, 16), ["hm_room"]], ["会議室", Rect2(248, 0, 40, 16), ["meeting"]],
				["研究室 T01〜T10", Rect2(0, 0, 150, 16), _span("lab_", 1, 10)], ["研究室 T11〜T20", Rect2(292, 0, 122, 16), _span("lab_", 11, 20)],
				["講堂", Rect2(0, 98, 34, 16), ["hall_main"]], ["1F 西廊下", Rect2(38, 98, 112, 16), ["m1_west"]], ["1F 大ロビー", Rect2(154, 78, 106, 36), ["m1_lobby"]],
				["1F 東廊下", Rect2(264, 98, 98, 16), ["m1_east"]], ["図書室", Rect2(366, 80, 48, 34), ["lib_main", "lib_upper"]],
				["医務室", Rect2(100, 44, 50, 16), ["infirmary"]], ["1F 北ホール", Rect2(154, 44, 106, 16), ["m1_north"]], ["自治会室", Rect2(264, 44, 60, 16), ["council"]],
				["地下", Rect2(340, 44, 34, 16), ["basement"]]]
			var subjects := ["元素", "治癒", "召喚", "結界", "変成", "薬", "占星", "幻影", "工学", "古代"]
			for i in range(5):
				list.append([subjects[i], Rect2(38 + i * 23, 80, 22, 16), ["cls_%02d" % (i + 1)]])
				list.append([subjects[i + 5], Rect2(264 + i * 20, 80, 19, 16), ["cls_%02d" % (i + 6)]])
			list.append(["前庭へ", Rect2(176, 118, 62, 14), ["out_front"]])
			list.append(["校庭へ", Rect2(176, 62, 62, 14), ["out_yard"]])
			return list
		2:
			return [["別館1F 食堂", Rect2(0, 44, 110, 30), ["an1_dining"]], ["厨房", Rect2(0, 22, 50, 18), ["an_kitchen"]], ["別館2F 売店", Rect2(54, 0, 110, 18), ["an2_shop"]],
				["西庭", Rect2(0, 78, 110, 40), ["out_west"]], ["魔導工房", Rect2(50, 98, 56, 16), ["workshop"]],
				["大浴場・休憩所", Rect2(170, 22, 96, 18), ["bath_lobby"]], ["男湯", Rect2(170, 0, 46, 18), ["bath_m"]], ["女湯", Rect2(220, 0, 46, 18), ["bath_w"]],
				["寮エリア", Rect2(170, 44, 96, 18), ["out_dorm"]],
				["第2〜6寮 2F", Rect2(290, 0, 124, 18), _rooms("f2") + _rooms("rm") + _rooms("rw")], ["第2〜6寮 1F談話室", Rect2(290, 22, 124, 18), _rooms("f1")],
				["東庭", Rect2(170, 78, 244, 40), ["out_east"]], ["温室", Rect2(176, 98, 40, 16), ["greenhouse"]], ["屋内訓練場", Rect2(220, 98, 70, 16), ["train"]], ["召喚獣舎", Rect2(294, 98, 60, 16), ["beast"]]]
		3:
			var list: Array = [["2F 男子廊下", Rect2(34, 36, 130, 14), ["d1_2m"]], ["2F 階段ホール", Rect2(168, 22, 78, 42), ["d1_f2"]], ["2F 女子廊下", Rect2(250, 36, 130, 14), ["d1_2w"]],
				["洗面", Rect2(0, 36, 32, 14), ["d1_2m_wash", "d1_2m_wc", "d1_2m_bath"]], ["洗面", Rect2(382, 36, 32, 14), ["d1_2w_wash", "d1_2w_wc", "d1_2w_bath"]],
				["寮監室", Rect2(168, 2, 38, 16), ["d1_2warden"]], ["自習室", Rect2(208, 2, 38, 16), ["d1_2study"]], ["3F 踊り場", Rect2(168, 68, 78, 14), ["d1_up"]],
				["1F 談話室", Rect2(148, 90, 118, 24), ["d1_f1"]], ["寮エリアへ", Rect2(172, 118, 70, 14), ["out_dorm"]]]
			for i in range(7):
				for spec in [[207 - i, 34, 20], [214 - i, 34, 52], [215 + i, 250, 20], [222 + i, 250, 52]]:
					list.append([str(spec[0]), Rect2(int(spec[1]) + i * 19, spec[2], 18, 14), ["d1_%d" % spec[0]]])
			return list
	return []

static func _rooms(suffix: String) -> Array:
	var out: Array = []
	for n in range(2, 7): out.append("d%d_%s" % [n, suffix])
	return out
