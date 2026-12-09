extends Node
# Slice 3.6 systems through the real UI: shop and quest board. (The mock battle was removed in slice 4.51.)
# Optional screenshots: pass `-- --shots=/some/existing/dir`.

const Economy = preload("res://scripts/core/economy.gd")
const QuestLog = preload("res://scripts/core/quest_log.gd")
const Battle = preload("res://scripts/core/battle_core.gd")

var failures := 0
var main
var shot_dir := ""

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): shot_dir = arg.trim_prefix("--shots=")
	call_deferred("_run")

func _check(label: String, passed: bool) -> void:
	print(("PASS: " if passed else "FAIL: ") + label)
	if not passed: failures += 1

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

func _shot(label: String) -> void:
	if shot_dir == "": return
	await _wait(0.2)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [shot_dir, label])

func _find_button(node: Node, prefix: String) -> Button:
	if node is Button and node.text.begins_with(prefix) and node.is_visible_in_tree() and not node.is_queued_for_deletion(): return node
	for child in node.get_children():
		if child.is_queued_for_deletion(): continue
		var found := _find_button(child, prefix)
		if found != null: return found
	return null

# Presses an enabled button in the open window. False if it is missing or disabled.
func _press(prefix: String, root: Node = null) -> bool:
	var button := _find_button(root if root else main.dialogue_box, prefix) if root or main.dialogue_box else null
	if button == null or button.disabled: return false
	button.pressed.emit()
	return true

func _text(node: Node) -> String:
	if node == null or node.is_queued_for_deletion(): return ""
	var result := ""
	if node is Label or node is Button: result = node.text + "\n"
	for child in node.get_children(): result += _text(child)
	return result

func _window() -> String:
	return _text(main.dialogue_box)

func _key(action: String) -> void:
	for down in [true, false]:
		var event := InputEventAction.new(); event.action = action; event.pressed = down
		Input.parse_input_event(event)
		await _wait(0.1)

func _open_map(area: String, cell: Vector2i) -> void:
	if main.dialogue_box: main.dialogue_box.free(); main.dialogue_box = null
	main._clear(); main._setup_field_map(area, cell); GameState.data.location = main._location_for(area)
	await _wait(0.3)

# Stand where you are, face `direction`, press talk.
func _talk(direction: String) -> void:
	main.field_map.move_dir(direction)
	await _wait(0.3)
	main.field_map.interact()
	await _wait(0.2)

func _total_exp(p: Dictionary) -> int:
	return int(p.exp) + 10 * int(p.level) * (int(p.level) - 1)

func _in_battle() -> bool:
	return is_instance_valid(main.battle_stage) and not main.battle_stage.is_queued_for_deletion()

# A level-up window (slice 3.25) is tapped through like a player does. False when none is open.
func _tap_level_up() -> bool:
	if main.dialogue_box == null or not str(main.dialogue_full_text).contains("に あがった！") or not _window().contains("▼"): return false
	return _press("▼")

# Attacks with every member until the battle screen is gone.
func _fight() -> void:
	for i in range(1500):
		await _wait(0.1)
		if not _in_battle(): return
		if _tap_level_up(): continue
		if main.battle_round_events.is_empty():
			if not _press("こうげき", main.mode_layer):
				var target := _find_button(main.mode_layer, "")
				if target != null: target.pressed.emit()
	_check("battle finished in time", false)

func _run() -> void:
	seed(36)
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(0.5)
	GameState.new_game(["アリス", "ベン", "クロエ"])
	for member in GameState.data.party: member.joined = true
	GameState.data.day = 2
	GameState.data.flags = {"ch01.tour_done": true, "ch01.lesson_done": true}
	await _test_shop()
	await _test_quests()
	await _test_normal_wipe()
	print("Systems drive done: ", failures, " failure(s)")
	get_tree().quit(failures)

func _test_shop() -> void:
	var by_id := func(id: String) -> int: return Economy.sell_price(DataDB.get_record(id))
	_check("sell price is 40% rounded down (5G->2, 8G->3, 4G->1, no price->0)", by_id.call("item.herb") == 2 and by_id.call("item.magic_water") == 3 and by_id.call("item.antidote_herb") == 1 and by_id.call("item.return_feather") == 0)
	await _open_map("an2_shop", Vector2i(14, 3))
	await _talk("up")
	_check("shop: talking to the keeper opens buy / sell / leave and locks the field", main.dialogue_box != null and _find_button(main.dialogue_box, "買う") != null and _find_button(main.dialogue_box, "売る") != null and _find_button(main.dialogue_box, "やめる") != null and main._field_blocked())
	await _shot("shop_menu")
	_press("やめる")
	await _wait(0.2)
	await _key("ui_accept")
	var opened_at_root := _window().contains("いらっしゃい") and _find_button(main.dialogue_box, "やめる") != null
	await _key("ui_down"); await _key("ui_down")
	await _key("ui_accept")
	await _wait(0.2)
	_check("shop: the talk key opens the menu without pressing through it, and leaving does not reopen it", opened_at_root and main.dialogue_box == null)
	main.field_map.interact()
	await _wait(0.2)
	await _key("ui_down")
	await _key("ui_accept")
	_check("shop: D-pad / keys move the focus and confirm (down, accept -> sell list)", _window().contains("どれを売る？"))
	_press("もどる")
	_press("買う")
	_check("shop: stock is the priced consumables with price and owned count", _window().contains("薬草  5G  （もちもの 3）") and _window().contains("魔法の水  8G") and _window().contains("解毒草  4G") and not _window().contains("帰還の羽"))
	await _shot("shop_buy")
	GameState.data.gold = 12
	_press("薬草")
	await _key("ui_up")
	_check("shop: up raises the quantity and the total", _window().contains("2 こ　合計 10G"))
	await _key("ui_up")
	var buy := _find_button(main.dialogue_box, "買う")
	_check("shop: not enough money is shown and buying is disabled", _window().contains("3 こ　合計 15G") and _window().contains("お金が 足りない") and buy.disabled)
	await _shot("shop_short")
	_check("shop: the buy rule itself also refuses an unaffordable purchase", not Economy.buy(GameState.data, DataDB.get_record("item.herb"), 3) and GameState.data.gold == 12 and GameState.data.inventory["item.herb"] == 3)
	await _key("ui_down")
	_press("買う")
	_check("shop: buying 2 herbs costs 10G", GameState.data.gold == 2 and GameState.data.inventory["item.herb"] == 5)
	_press("もどる")
	_press("売る")
	_check("shop: sell list shows 40% prices and hides the unpriced return feather", _window().contains("薬草  売値 2G  （もちもの 5）") and _window().contains("魔法の水  売値 3G") and _window().contains("解毒草  売値 1G") and not _window().contains("帰還の羽"))
	await _shot("shop_sell")
	_press("薬草")
	for i in range(9): _press("▲")
	_check("shop: sell quantity stops at the owned count", _window().contains("5 こ　合計 10G"))
	await _shot("shop_quantity")
	_press("▼"); _press("▼")
	_press("売る")
	_check("shop: selling 3 herbs pays 6G", GameState.data.gold == 8 and GameState.data.inventory["item.herb"] == 2)
	_press("解毒草"); _press("売る")
	_check("shop: selling the last one removes it from the list", GameState.data.gold == 9 and GameState.data.inventory["item.antidote_herb"] == 0 and _find_button(main.dialogue_box, "解毒草") == null)
	_press("もどる"); _press("やめる")
	await _wait(0.2)
	_check("shop: leaving restores the field controls", main.dialogue_box == null and not main._field_blocked() and main.field_controls.all(func(c): return c.visible))
	SaveManager.save_slot("save_manual_3")
	GameState.data.gold = 999
	GameState.data.inventory = {}
	_check("shop: gold and items survive save / load", SaveManager.load_slot("save_manual_3") and GameState.data.gold == 9 and GameState.data.inventory["item.herb"] == 2)

func _win_against(enemy_id: String) -> void:
	for member in GameState.data.party: member.hp = member.max_hp
	main._start_battle([enemy_id], {})
	await _fight()
	await _wait(0.3)

func _test_quests() -> void:
	var quests: Array = main.FacilityMenu.all_quests()
	_check("quests: chapter 1 has 15 quests, 9 of them bounty (slice 4.50, gather added in 4.67)", quests.size() == 15 and quests.filter(func(q): return q.type == "bounty").size() == 9)
	await _open_map("m1_lobby", Vector2i(4, 22))
	await _talk("up")
	_check("board: nothing is offered before the cave and forest open", _window().contains("いま受けられる依頼はない"))
	_press("やめる")
	GameState.data.flags["ch01.practical_briefed"] = true
	await _wait(0.2)
	await _talk("up")
	_check("board: cave quests appear after the practical briefing, forest quests do not", _window().contains("苔スライムの掃除") and _window().contains("岩甲虫") and not _window().contains("森狼の討伐"))
	_press("やめる")
	GameState.data.flags["ch01.exam_announced"] = true
	await _wait(0.2)
	await _shot("hall_board")
	await _talk("up")
	var not_yet := ["quest.ch01.sub06", "quest.ch01.sub07", "quest.ch01.sub10", "quest.ch01.sub11", "quest.ch01.sub18"]
	_check("board: 10 quests are offered by the exam announcement; the free-period and healing-lesson ones are not", quests.all(func(q): return (_find_button(main.dialogue_box, q.name) != null) != (str(q.id) in not_yet)))
	_press("やめる")
	GameState.data.flags["ch01.free_started"] = true
	await _wait(0.2)
	await _talk("up")
	_check("board: all but the healing teacher's request are offered once the free period has begun", quests.all(func(q): return (_find_button(main.dialogue_box, q.name) != null) == (str(q.id) != "quest.ch01.sub18")))
	await _shot("quest_list")
	var wolf: Dictionary = DataDB.get_record("quest.ch01.sub01")
	await _win_against("enemy.forest_wolf")
	_press("続ける", main)
	await _wait(0.4)
	_check("quest: kills before accepting do not count", QuestLog.state_of(GameState.data, wolf.id) == "" and QuestLog.count_of(GameState.data, wolf.id) == 0)
	await _open_map("m1_lobby", Vector2i(4, 22))
	await _talk("up")
	_press("森狼の討伐")
	_check("board: detail shows target, count, place and reward", _window().contains("討伐：森狼 3体") and _window().contains("場所：学院の森") and _window().contains("報酬：20G"))
	await _shot("quest_detail")
	_press("受注する")
	_check("quest: accepting makes it active and lists it as in progress", QuestLog.state_of(GameState.data, wolf.id) == "active" and _window().contains("【進行中】") and _window().contains("森狼の討伐  0/3"))
	_check("quest: cannot be accepted twice", not QuestLog.accept(GameState.data, wolf))
	_press("森狼の討伐")
	_check("quest: an unfinished quest offers no report button", _find_button(main.dialogue_box, "報告する") == null and not QuestLog.report(GameState.data, wolf))
	_press("もどる"); _press("やめる")
	await _win_against("enemy.moss_slime")
	_press("続ける", main)
	await _wait(0.4)
	_check("quest: other enemies do not count", QuestLog.count_of(GameState.data, wolf.id) == 0)
	await _win_against("enemy.forest_wolf")
	_check("quest: a won battle counts one kill and says so", QuestLog.count_of(GameState.data, wolf.id) == 1 and _text(main.ui_layer).contains("依頼「森狼の討伐」 1/3"))
	await _shot("quest_progress")
	_press("続ける", main)
	await _wait(0.4)
	SaveManager.save_slot("save_manual_3")
	GameState.data.quests = {}
	_check("quest: progress survives save / load", SaveManager.load_slot("save_manual_3") and QuestLog.state_of(GameState.data, wolf.id) == "active" and QuestLog.count_of(GameState.data, wolf.id) == 1)
	for i in range(3):
		await _win_against("enemy.forest_wolf")
		_press("続ける", main)
		await _wait(0.4)
	_check("quest: completes at 3 kills and the count does not overflow", QuestLog.state_of(GameState.data, wolf.id) == "complete" and QuestLog.count_of(GameState.data, wolf.id) == 3)
	await _open_map("m1_lobby", Vector2i(4, 22))
	var gold: int = GameState.data.gold
	var herbs := int(GameState.data.inventory.get("item.herb", 0))
	var exp_before := _total_exp(GameState.data.party[0])
	await _talk("up")
	_check("board: completed quest is listed for report", _window().contains("【達成・報告できる】"))
	_press("森狼の討伐")
	_press("報告する")
	# The board comes back once any level-up lines are tapped through; wait for its
	# header instead of guessing how many taps that takes (the old fixed loop raced
	# the typewriter and read the detail window instead, slice 4.72).
	# A level-up message spans several pages and only the first says に あがった！,
	# so tap the ▼ button itself while any talk page is up (the board has no ▼).
	for i in range(60):
		await _wait(0.1)
		_tap_level_up() or _press("▼")
		if _window().contains("クエスト掲示板"): break
	_check("quest: reporting pays gold, item and exp", GameState.data.gold == gold + 20 and GameState.data.inventory["item.herb"] == herbs + 1 and _total_exp(GameState.data.party[0]) == exp_before + 15)
	_check("quest: reported state is recorded", QuestLog.state_of(GameState.data, wolf.id) == "reported")
	_check("quest: reported quest leaves the board", _find_button(main.dialogue_box, "森狼の討伐") == null)
	_check("quest: board counts the report", _window().contains("報告ずみ 1件"))
	_check("quest: a reported quest pays only once and cannot be re-accepted", not QuestLog.report(GameState.data, wolf) and not QuestLog.accept(GameState.data, wolf))
	await _shot("quest_reported")
	_press("やめる")
	SaveManager.save_slot("save_manual_3")
	GameState.data.quests = {}
	_check("quest: reported state survives save / load", SaveManager.load_slot("save_manual_3") and QuestLog.state_of(GameState.data, wolf.id) == "reported")
	# save compatibility
	var old_save: Dictionary = GameState.data.to_dict()
	old_save.erase("quests")
	var restored = GameState.State.new()
	_check("save: a slice 3.5 save without quests loads with no quests", restored.from_dict(old_save) and restored.quests.is_empty())
	var broken: Dictionary = GameState.data.to_dict()
	broken.quests = {"quest.ch01.sub01": {"state": "unknown", "count": 0}}
	_check("save: a malformed quest entry is rejected", not GameState.State.validate_dict(broken))

# Opens the device on floor 2 and picks a teacher; returns once the battle screen is up.
# A wipe outside an event battle is a game over.
func _test_normal_wipe() -> void:
	for condition in [{}, {"type": "enemy_hp_ratio", "ratio": 0.2}]:
		await _open_map("forest", Vector2i(24, 30))
		for member in GameState.data.party: member.hp = 1
		main._start_battle(["enemy.teacher_mira"], condition)
		await _fight()
		_check("%s: a wiped party is still a game over" % ("normal battle" if condition.is_empty() else "exam-style battle"), _text(main.ui_layer).contains("ゲームオーバー"))
		main.battle_round_events.clear()
