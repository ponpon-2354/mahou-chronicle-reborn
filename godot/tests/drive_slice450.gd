extends SceneTree
# Slice 4.50 (B2/B3 + R17): the term allowances and the wider quest board --
# delivery and survey quest types, two repeatable bounties, and three teacher requests.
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
	_check("the board now holds 14 quests", _all_quests().size() == 14)
	var teachers := 0
	var repeatables := 0
	for q in _all_quests():
		if str(q.get("giver", "")).contains("先生"): teachers += 1
		if bool(q.get("repeatable", false)): repeatables += 1
	_check("three of them are teacher requests (R17)", teachers == 3)
	_check("two of them are repeatable", repeatables == 2)

	# Delivery: accept, stock the item, refresh completes it, report hands the items over.
	var state = CoreGameState.new()
	state.flags["ch01.practical_briefed"] = true
	var delivery := _quest("quest.ch01.sub08")
	_check("delivery: can be accepted once its flag stands", QuestLog.can_accept(state, delivery))
	QuestLog.accept(state, delivery)
	QuestLog.refresh(state, delivery)
	_check("delivery: not complete while the herbs are missing", QuestLog.state_of(state, delivery.id) == QuestLog.ACTIVE)
	state.inventory["item.herb"] = 3
	QuestLog.refresh(state, delivery)
	_check("delivery: complete once the party holds 3 herbs", QuestLog.state_of(state, delivery.id) == QuestLog.COMPLETE)
	var gold_before: int = state.gold
	_check("delivery: report pays and takes the herbs", QuestLog.report(state, delivery) and state.gold == gold_before + 30 and int(state.inventory["item.herb"]) == 0)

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
	_check("allowance: the term-2 1,200G is in the departure", _event_has("res://data/events/departure.json", 1200, "ch01.allowance_term2"))
	print("Slice 450 drive done: ", failures, " failure(s)")
	quit(1 if failures > 0 else 0)
