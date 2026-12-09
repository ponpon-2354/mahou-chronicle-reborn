extends SceneTree
# Slice 4.50 (B2/B3 + R17): the term allowances and the wider quest board --
# delivery and survey quest types, two repeatable bounties, and three teacher requests.
# Slice 467 (review r2 #18/#19): the term-1 allowances are gone, delivery quests are
# abolished, and a gather type (monster drops) takes their place.
# Run: godot --headless --path godot --script res://tests/drive_slice450.gd
const QuestLog = preload("res://scripts/core/quest_log.gd")
var failures := 0

func _initialize() -> void:
	_run()

func _check(label: String, passed: bool) -> void:
	print(("PASS: " if passed else "FAIL: ") + label)
	if not passed: failures += 1

func _quest(id: String) -> Dictionary:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/quests/ch01.json"))
	for rec in parsed:
		if rec is Dictionary and str(rec.get("id", "")) == id: return rec
	return {}

func _all_quests() -> Array:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/quests/ch01.json"))
	return parsed if parsed is Array else []

func _event_has(path: String, gold: int, flag_id: String) -> bool:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	var text := JSON.stringify(parsed)
	return text.contains("\"gold\":%d" % gold) and text.contains(flag_id)

func _run() -> void:
	_check("the board now holds 15 quests", _all_quests().size() == 15)
	_check("no delivery quests remain", _all_quests().all(func(q): return str(q.get("type", "")) != "delivery"))
	_check("four gather quests were added", _all_quests().filter(func(q): return str(q.get("type", "")) == "gather").size() == 4)
	var teachers := 0
	var repeatables := 0
	for q in _all_quests():
		if str(q.get("giver", "")).contains("先生"): teachers += 1
		if bool(q.get("repeatable", false)): repeatables += 1
	_check("three of them are teacher requests (R17)", teachers == 3)
	_check("two of them are repeatable", repeatables == 2)

	# Gather: accept, collect the drops, refresh completes it, report hands them over.
	var state = CoreGameState.new()
	state.flags["ch01.exam_announced"] = true
	var gather := _quest("quest.ch01.sub15")
	_check("gather: can be accepted once its flag stands", QuestLog.can_accept(state, gather))
	QuestLog.accept(state, gather)
	QuestLog.refresh(state, gather)
	_check("gather: not complete while the fangs are missing", QuestLog.state_of(state, gather.id) == QuestLog.ACTIVE)
	state.inventory["item.wolf_fang"] = 3
	QuestLog.refresh(state, gather)
	_check("gather: complete once the party holds 3 fangs", QuestLog.state_of(state, gather.id) == QuestLog.COMPLETE)
	var gold_before: int = state.gold
	_check("gather: report pays and takes the fangs", QuestLog.report(state, gather) and state.gold == gold_before + 35 and int(state.inventory["item.wolf_fang"]) == 0)

	# Slice 475 (review r4): selling the findings after completion must not leave
	# the quest silently unreportable; it goes back to active and can be redone.
	var state4 = CoreGameState.new()
	state4.flags["ch01.exam_announced"] = true
	QuestLog.accept(state4, gather)
	state4.inventory["item.wolf_fang"] = 3
	QuestLog.refresh(state4, gather)
	state4.inventory["item.wolf_fang"] = 0 # sold at the shop
	_check("gather: reporting after selling fails back to active, not silence", not QuestLog.report(state4, gather) and QuestLog.state_of(state4, gather.id) == QuestLog.ACTIVE)
	state4.inventory["item.wolf_fang"] = 3
	QuestLog.refresh(state4, gather)
	_check("gather: re-gathered findings complete and report again", QuestLog.report(state4, gather))

	# Survey: entering the target area completes it.
	var state2 = CoreGameState.new()
	state2.flags["ch01.exam_announced"] = true
	var survey := _quest("quest.ch01.sub09")
	QuestLog.accept(state2, survey)
	_check("survey: another area does not complete it", QuestLog.record_area(state2, "forest", _all_quests()).is_empty())
	var messages := QuestLog.record_area(state2, "forest_heart", _all_quests())
	_check("survey: reaching the forest heart completes it", messages.size() == 1 and QuestLog.state_of(state2, survey.id) == QuestLog.COMPLETE)

	# Repeatable bounty: after reporting, the slot frees and it can be taken again.
	var state3 = CoreGameState.new()
	state3.flags["ch01.free_started"] = true
	state3.flags["ch01.exam_announced"] = true # slice 475: sub10 opens with the forest, at the exam announcement
	var bounty := _quest("quest.ch01.sub10")
	QuestLog.accept(state3, bounty)
	var wolves: Array = []
	for i in range(3): wolves.append({"id": "enemy.forest_wolf", "hp": 0})
	QuestLog.record_victory(state3, wolves, _all_quests())
	_check("repeatable: the third wolf completes it", QuestLog.state_of(state3, bounty.id) == QuestLog.COMPLETE)
	QuestLog.report(state3, bounty)
	_check("repeatable: reporting frees the slot for another round", QuestLog.can_accept(state3, bounty))

	# Allowances: the term-1 grants were abolished (review r2 #18); only the term-2 grant remains.
	_check("allowance: no term-1 grant in the opening", not _event_has("res://data/events/opening.json", 400, "ch01.allowance_t1_hero"))
	_check("allowance: no term-1 grant in the first lesson", not _event_has("res://data/events/lesson.json", 400, "ch01.allowance_t1_ben"))
	_check("allowance: no term-1 grant in the practical briefing", not _event_has("res://data/events/practical_brief.json", 400, "ch01.allowance_t1_chloe"))
	_check("allowance: no term-2 grant in the departure either (abolished, review r3 #3)", not _event_has("res://data/events/departure.json", 1200, "ch01.allowance_term2"))
	print("Slice 450 drive done: ", failures, " failure(s)")
	quit(1 if failures > 0 else 0)
