extends RefCounted
# Slice 3.23d: the free period of chapter 1 (docs/slice323-design.md 6, 7). The one place for what ends it and
# what the player is told about it. Nothing is saved: every number comes from the flags, quests and spells.
# Names are left as {m1} / {m2}; the caller puts the party's names in.

const Electives = preload("res://scripts/core/electives.gd")
const QuestLog = preload("res://scripts/core/quest_log.gd")

const QUESTS_NEEDED := 3
# elective id -> [classroom, spell]
const CLASSES := {"element": ["cls_01", "spell.aqua"], "summon": ["cls_03", "spell.wind_bird"], "barrier": ["cls_04", "spell.shield"],
	"alchemy": ["cls_05", "spell.soften"], "potion": ["cls_06", "spell.mana_share"], "stars": ["cls_07", "spell.foresight"],
	"illusion": ["cls_08", "spell.mirage"], "craft": ["cls_09", "spell.power_up"]}
# The companion events, with the same conditions as their triggers (tests/drive_slice323d checks that).
# [notice key, flag, area, electives needed, flag needed first ("" = none)]
const EVENTS := [
	["ben1", "ch01.ben_ev1", "out_yard", 1, ""], ["ben2", "ch01.ben_ev2", "bath_lobby", 3, "ch01.ben_ev1"],
	["chloe1", "ch01.chloe_ev1", "greenhouse", 1, ""], ["chloe2", "ch01.chloe_ev2", "an2_shop", 3, "ch01.chloe_ev1"]]
# How many spells a companion has with the free period complete (design 4-3, 4-4): only shown, never judged.
const SPELLS_FULL := {1: 6, 2: 5}

static func active(flags: Dictionary) -> bool:
	return Electives.free_period(flags)

static func reported(quests: Dictionary) -> int:
	return quests.values().filter(func(q): return str(q.get("state", "")) == QuestLog.REPORTED).size()

static func events_done(flags: Dictionary) -> int:
	return EVENTS.filter(func(e): return flags.get(e[1], false)).size()

# True when all four conditions hold and the exam is still to be announced: the assembly is due.
static func ready(flags: Dictionary, quests: Dictionary) -> bool:
	return active(flags) and Electives.count(flags) >= Electives.LIMIT and events_done(flags) == EVENTS.size() and reported(quests) >= QUESTS_NEEDED

# The companion events that are open and not yet seen.
static func waiting(flags: Dictionary) -> Array:
	var taken := Electives.count(flags)
	return EVENTS.filter(func(e): return not flags.get(e[1], false) and taken >= int(e[3]) and (e[4] == "" or flags.get(e[4], false)))

static func _classes_shown(flags: Dictionary) -> int:
	return mini(Electives.count(flags), Electives.LIMIT)

static func summary(flags: Dictionary, quests: Dictionary) -> String:
	return "大きな目的：授業%d/%d・依頼%d/%d・仲間%d/%d" % [_classes_shown(flags), Electives.LIMIT,
		mini(reported(quests), QUESTS_NEEDED), QUESTS_NEEDED, events_done(flags), EVENTS.size()]

static func goal_lines(flags: Dictionary, quests: Dictionary, party: Array) -> Array[String]:
	var lines: Array[String] = ["【大きな目的】学期末試験にそなえる",
		"・授業を6つ選んで呪文を習得する（現在 %d/%d）" % [_classes_shown(flags), Electives.LIMIT],
		"・サブクエストを3つクリアする（現在 %d/%d）" % [mini(reported(quests), QUESTS_NEEDED), QUESTS_NEEDED]]
	for member in SPELLS_FULL:
		var known: int = party[member].spells.size() if member < party.size() else 0
		lines.append("・{m%d}の呪文をそろえる（現在 %d/%d）" % [member, mini(known, SPELLS_FULL[member]), SPELLS_FULL[member]])
	return lines

# What to do next in the free period: the first row that applies (design 7-4). area "" = no marker on the map.
static func objective(flags: Dictionary, quests: Dictionary) -> Dictionary:
	var open := waiting(flags)
	if not open.is_empty(): return {"text": DataDB.text("elective.notice." + str(open[0][0])), "area": str(open[0][2])}
	if Electives.count(flags) < Electives.LIMIT: return {"text": "受けたい授業の教室へ行く。（コマンドの「目的」で一覧を見られる）", "area": ""}
	if reported(quests) < QUESTS_NEEDED:
		var states: Array = quests.values().map(func(q): return str(q.get("state", "")))
		if states.has(QuestLog.COMPLETE): return {"text": "大ロビーの掲示板で依頼を報告する。", "area": "m1_lobby"}
		return {"text": "掲示板の依頼を受けて、達成する。", "area": "cave" if states.has(QuestLog.ACTIVE) else "m1_lobby"}
	# Everything is done (with six classes taken, an unseen companion event is always open above): the assembly starts
	# with the next step.
	return {"text": "講堂へ集まる。", "area": "hall_main"}
