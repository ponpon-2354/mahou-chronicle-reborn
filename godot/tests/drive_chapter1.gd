extends Node
const Campus = preload("res://scripts/core/campus.gd")
const FreePeriod = preload("res://scripts/core/free_period.gd")
const Electives = preload("res://scripts/core/electives.gd")
# Plays chapter 1 through the real UI: walks the maps, presses the dialogue / choice /
# battle buttons, and goes through the real fades. Random encounters are fought too.
# Optional screenshots: pass `-- --shots=/some/dir`.

var failures := 0
var main
var lines: Array[String] = []
var battles: Array[String] = []
var shot_dir := ""

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): shot_dir = arg.trim_prefix("--shots=")
	call_deferred("_run")

func _check(label: String, passed: bool) -> void:
	print(("PASS: " if passed else "FAIL: ") + label)
	if not passed: failures += 1

func _flag(id: String) -> bool:
	return bool(GameState.data.flags.get(id, false))

func _joined() -> int:
	return GameState.data.party.filter(func(p): return p.joined).size()

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

func _button(node: Node, prefix: String) -> Button:
	if node is Button and node.text.begins_with(prefix) and node.is_visible_in_tree() and not node.disabled and not node.is_queued_for_deletion(): return node
	for child in node.get_children():
		var found := _button(child, prefix)
		if found != null: return found
	return null

func _in_battle() -> bool:
	return is_instance_valid(main.battle_stage) and not main.battle_stage.is_queued_for_deletion()

func _map_ready() -> bool:
	return is_instance_valid(main.field_map) and is_instance_valid(main.field_map.leader) and not main.field_transitioning and not main.sleeping and not main.field_map.walking and not main.field_map.pending_transition

# Clicks through dialogue, choices and battles until the player has control again.
func _settle(choice: Variant = "") -> void: # a button prefix, or several (the first shown is pressed)
	var quiet := 0
	for i in range(3000):
		await _wait(0.1)
		if _in_battle() and main.dialogue_box == null: # level-up windows (slice 3.25) are tapped through below
			quiet = 0
			if battles.is_empty() or battles.back() != str(main.battle_core.enemies[0].id) + "@" + str(main.battle_core.get_instance_id()):
				battles.append(str(main.battle_core.enemies[0].id) + "@" + str(main.battle_core.get_instance_id()))
				await _shot("battle_%d" % battles.size())
			if main.battle_round_events.is_empty() and _in_battle() and str(main.battle_core.enemies[0].id) == "enemy.exam_construct_term":
				await _exam_turn()
				continue
			if main.battle_round_events.is_empty() and _in_battle():
				await _plain_turn()
			continue
		if main.dialogue_box != null:
			quiet = 0
			var next := _button(main.dialogue_box, "▼")
			if next != null:
				if lines.is_empty() or lines.back() != main.dialogue_full_text: lines.append(main.dialogue_full_text)
				next.pressed.emit()
			else:
				for prefix in (choice if choice is Array else [choice]):
					var option := _button(main.dialogue_box, prefix) if prefix != "" else null
					if option != null:
						option.pressed.emit()
						break
			continue
		var resume := _button(main, "続ける") # victory screen of a random encounter
		if resume != null:
			quiet = 0
			resume.pressed.emit()
			continue
		if _button(main, "学院を歩く") != null: return # the chapter clear card: no map until it is closed
		if main.runner.active or not _map_ready():
			quiet = 0
			continue
		quiet += 1
		if quiet >= 3: return
	print("settle timeout: area=", main.field_map.area_id if is_instance_valid(main.field_map) else "?", " cell=", main.field_map.cell if is_instance_valid(main.field_map) else "?", " dialogue=", main.dialogue_box != null, " runner=", main.runner.active, " map_ready=", _map_ready(), " battle=", _in_battle())
	_check("settle timed out", false)

# Reports the open quest, then taps through the level-up windows (slice 3.25) until the board is back.
func _report_quest() -> void:
	await _press("報告する")
	for i in range(12):
		if main.dialogue_box == null or not str(main.dialogue_full_text).contains("に あがった！"): return
		var next := _button(main.dialogue_box, "▼")
		if next == null: return
		next.pressed.emit()
		await _wait(0.2)

func _path(goal: Vector2i) -> Array[Vector2i]:
	var fm = main.field_map
	var previous := {fm.cell: fm.cell}
	var queue: Array[Vector2i] = [fm.cell]
	while not queue.is_empty():
		var here: Vector2i = queue.pop_front()
		if here == goal: break
		for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var n: Vector2i = here + d
			if n.x < 0 or n.y < 0 or n.x >= fm.map_size.x or n.y >= fm.map_size.y or fm.solids.has(n) or previous.has(n): continue
			if fm.transitions.has(n) and n != goal: continue
			previous[n] = here
			queue.append(n)
	var path: Array[Vector2i] = []
	if not previous.has(goal): return path
	var at := goal
	while at != fm.cell:
		path.push_front(at)
		at = previous[at]
	return path

func _dir(delta: Vector2i) -> String:
	return "up" if delta == Vector2i.UP else "down" if delta == Vector2i.DOWN else "left" if delta == Vector2i.LEFT else "right"

# Walks to a cell in the current area. Stops early if the area changes or a dialogue opens.
func _walk(goal: Vector2i) -> bool:
	var area: String = main.field_map.area_id
	for i in range(300):
		if not _map_ready() or main.dialogue_box != null or main.runner.active or _in_battle():
			if main.dialogue_box != null or main.runner.active: return true
			if is_instance_valid(main.field_map) and main.field_map.walking and not _in_battle():
				await _wait(0.1) # let the step finish; it may open the plaza prompt
				continue
			await _settle()
		if not is_instance_valid(main.field_map): return true # the chapter clear card
		if main.field_map.area_id != area: return true
		if main.field_map.cell == goal: return true
		var path := _path(goal)
		if path.is_empty():
			print("no path in ", area, " from ", main.field_map.cell, " to ", goal)
			return false
		main.field_map.move_dir(_dir(path[0] - main.field_map.cell))
		await _wait(0.2)
	return false

# Walks to a goal even when a trigger (scripted event) interrupts the walk on the way.
func _walk_to(goal: Vector2i) -> void:
	for i in range(6):
		await _walk(goal)
		await _settle()
		if main.field_map.cell == goal: return

func _go(route: Array) -> void:
	for leg in route:
		await _walk(leg[0])
		await _settle()
		if main.field_map.area_id != leg[1]:
			_check("walk to %s (now %s %s)" % [leg[1], main.field_map.area_id, main.field_map.cell], false)
			return

# Walks to a stair or exit that may be many steps and several random battles away.
func _climb(goal: Vector2i, area: String) -> void:
	for i in range(30):
		await _walk(goal)
		await _settle()
		if main.field_map.area_id == area: return
	_check("climb to %s (now %s %s)" % [area, main.field_map.area_id, main.field_map.cell], false)

func _line_index(key: String) -> int:
	var text := DataDB.text(key)
	for i in range(GameState.data.party.size()):
		text = text.replace("{m%d}" % i, str(GameState.data.party[i].name))
	for i in range(lines.size()):
		if lines[i].contains(text): return i
	return -1

# Stand on `from`, face `target`, press talk.
func _talk(from: Vector2i, target: Vector2i, choice := "") -> void:
	await _walk(from)
	await _settle()
	main.field_map.move_dir(_dir(target - from))
	await _wait(0.2)
	main.field_map.interact()
	await _settle(choice)

func _saw(key: String) -> bool:
	var text := DataDB.text(key)
	for i in range(GameState.data.party.size()):
		text = text.replace("{m%d}" % i, str(GameState.data.party[i].name))
	return lines.any(func(line): return line.contains(text))

func _all_lines_seen(event_id: String) -> bool:
	var missing: Array[String] = []
	_collect_missing(DataDB.files["events/%s.json" % event_id], missing)
	if not missing.is_empty(): print("missing lines in ", event_id, ": ", missing)
	return missing.is_empty()

func _collect_missing(commands: Array, missing: Array[String]) -> void:
	for command in commands:
		if command.op == "say" and not _saw(command.text_key): missing.append(command.text_key)
		if command.op == "choice": _collect_missing(command.options[0].commands, missing)

func _shot(label: String) -> void:
	if shot_dir == "": return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [shot_dir, label])

# Any other fight, as a player would: Heal for someone who is hurt, else Fire, and a swing only without the MP for
# either. Swinging alone wipes the party on the way through the cave since slice 3.29.
# Casts through the command window: since slice 4.19 the spell menu asks for a
# kind first, so pick the kind from the record before the spell itself.
func _cast_from_menu(record: Dictionary, target_name := "") -> bool:
	var category := "攻撃"
	if record.element in ["heal", "cure_poison", "restore_mp"]: category = "回復"
	elif record.element in ["buff", "buff_attack"]: category = "強化"
	elif record.element == "debuff": category = "弱体化"
	_button(main.mode_layer, "じゅもん").pressed.emit()
	await _wait(0.2)
	var kind := _button(main.mode_layer, category)
	if kind == null: return false
	kind.pressed.emit()
	await _wait(0.2)
	var spell := _button(main.mode_layer, "%s MP%d" % [record.name, record.mp_cost])
	if spell == null: return false
	spell.pressed.emit()
	await _wait(0.2)
	if target_name != "":
		var target := _button(main.mode_layer, target_name) # no button when there is only one to aim at
		if target != null: target.pressed.emit()
	return true

func _plain_turn() -> void:
	if main.battle_changing or _button(main.mode_layer, "こうげき") == null: return
	var core = main.battle_core
	var actor: Dictionary = main._battle_actor(main.battle_turn_actor)
	var hurt: Array = core.party.filter(func(p): return int(p.hp) > 0 and float(p.hp) / float(p.max_hp) < 0.5)
	for pair in ([["spell.heal", hurt[0]]] if not hurt.is_empty() else []) + [["spell.fire_1", core.enemies[0]]]:
		var record := DataDB.get_record(pair[0])
		if not actor.spells.has(pair[0]) or int(actor.mp) < int(record.mp_cost): continue
		if await _cast_from_menu(record, str(pair[1].name)): return
		return
	_button(main.mode_layer, "こうげき").pressed.emit()
	await _wait(0.2)
	# two enemies (cave floors 2 and 3, the forest): the target menu is up; go for the weaker one
	var living: Array = core.enemies.filter(func(e): return int(e.hp) > 0)
	living.sort_custom(func(a, b): return int(a.hp) < int(b.hp))
	var aim := _button(main.mode_layer, str(living[0].name)) if living.size() > 1 else null
	if aim != null: aim.pressed.emit()

# The term exam is fought with the spells the free period taught, picked in the command window: each takes the first
# that is wanted and can be cast. Plain attacks alone are not meant to win it (tests/sim_golem.gd).
var exam_casts := {}

func _exam_turn() -> void:
	if main.battle_changing or _button(main.mode_layer, "こうげき") == null:
		return
	var core = main.battle_core
	var actor: Dictionary = main._battle_actor(main.battle_turn_actor)
	var foe: Dictionary = core.enemies[0]
	var hurt: Array = core.party.filter(func(p): return int(p.hp) > 0 and float(p.hp) / float(p.max_hp) < 0.55)
	hurt.sort_custom(func(a, b): return int(a.hp) < int(b.hp))
	var wanted: Array = []
	if hurt.size() >= 2: wanted.append(["spell.heal_circle", null])
	if not hurt.is_empty(): wanted.append(["spell.heal", hurt[0]])
	var foe_stages: Dictionary = foe.get("stages", {}) # stage system (slice 4.49): no mod_down any more
	if int(foe_stages.get("mdef", 0)) == 0: wanted.append(["spell.armor_break", null])
	if int(foe_stages.get("magic", 0)) == 0: wanted.append(["spell.power_down", null])
	if int(core.party[0].get("stages", {}).get("defense", 0)) == 0: wanted.append(["spell.protect", null])
	if int(foe_stages.get("attack", 0)) == 0: wanted.append(["spell.mirage", null])
	for attack_spell in ["spell.ice_needle", "spell.thunder", "spell.wind_bird", "spell.aqua"]: wanted.append([attack_spell, null])
	for pair in wanted:
		if not actor.spells.has(pair[0]): continue
		var record := DataDB.get_record(pair[0])
		if int(actor.mp) < int(record.mp_cost): continue
		if not await _cast_from_menu(record, str(pair[1].name) if pair[1] != null else ""): return
		exam_casts[pair[0]] = int(exam_casts.get(pair[0], 0)) + 1
		return
	_button(main.mode_layer, "こうげき").pressed.emit()

# Into an area from its door, the way a player arrives (the long walks are covered by drive_audit), then whatever
# starts by itself is read through. One step is taken for the triggers that only look at a step.
func _visit(area: String, cell: Vector2i, choice: Variant = "") -> void:
	await main._on_field_transition(area, cell)
	await _settle(choice)

func _press(text: String) -> bool:
	var button := _button(main.dialogue_box, text) if main.dialogue_box != null else null
	if button == null: return false
	button.pressed.emit()
	await _wait(0.3)
	return true

func _board() -> void:
	await _visit("m1_lobby", Vector2i(4, 22))
	main.field_map.move_dir("up")
	await _wait(0.3)
	main.field_map.interact()
	await _wait(0.4)

func _free_period() -> void:
	var flags: Dictionary = GameState.data.flags
	var summary := func() -> String: return FreePeriod.summary(GameState.data.flags, GameState.data.quests)
	_check("free period: announced in the classroom, autosaved, no exam yet", _flag("ch01.free_started") and not _flag("ch01.exam_announced") and _all_lines_seen("free_start")
		and SaveManager.core.load_game("save_auto").flags.get("ch01.free_started", false))
	_check("free period: the element class is not offered on top of the announcement", not main.runner.active and main.dialogue_box == null)
	_check("free period: nothing done yet (%s)" % summary.call(), summary.call() == "大きな目的：授業0/8・依頼0/3・仲間0/4" and Campus.objective(flags, 2).text.begins_with("受けたい授業の教室"))
	# three quests of the cave, taken at the board
	await _board()
	for title in ["苔スライムの掃除", "温室の土集め", "工房の石材調べ"]:
		var opened: bool = await _press(title)
		var taken: bool = await _press("受注する")
		_check("board: %s is taken" % title, opened and taken)
	await _press("やめる")
	await _settle()
	# eight classes, picked from the lists; after the first one the companions are waiting
	var classes := [["cls_02", "spell.heal_circle"], ["cls_04", "spell.shield"], ["cls_05", "spell.soften"], ["cls_07", "spell.foresight"],
		["cls_08", "spell.mirage"], ["cls_01", "spell.ice_needle"], ["cls_06", "spell.mana_share"], ["cls_04", "spell.protect"]]
	for i in range(classes.size()):
		await _visit(classes[i][0], Vector2i(7, 11), [str(DataDB.get_record(classes[i][1]).name) + "　MP", "受ける"])
		_check("elective %d of 8 (%s %s): picked from the list and taken" % [i + 1, classes[i][0], classes[i][1]], Electives.count(GameState.data.flags) == i + 1 and GameState.data.party[0].spells.has(classes[i][1]))
		if i == 0:
			_check("objective: Ben is waiting in the yard", Campus.objective(GameState.data.flags, 2, GameState.data.quests, GameState.data.party).text == "ベンが校庭で待っている。")
			await _visit("out_yard", Vector2i(12, 13))
			await _step_until("ch01.ben_ev1")
			await _visit("greenhouse", Vector2i(10, 15))
		if i == 2:
			await _visit("bath_lobby", Vector2i(10, 9))
			await _visit("an2_shop", Vector2i(31, 17))
	_check("the four companion events were played on the way", ["ben_ev1", "ben_ev2", "chloe_ev1", "chloe_ev2"].all(func(f): return _flag("ch01." + f)))
	_check("Ben knows ten spells and Chloe ten (%d/%d)" % [GameState.data.party[1].spells.size(), GameState.data.party[2].spells.size()], GameState.data.party[1].spells.size() == 10 and GameState.data.party[2].spells.size() == 10)
	_check("with classes and companions done, only the quests are left: no assembly yet (%s)" % summary.call(), summary.call() == "大きな目的：授業8/8・依頼0/3・仲間4/4" and not _flag("ch01.exam_announced") and not main.runner.active)
	# the kills, fought through the battle window in the cave
	await _visit("cave", Vector2i(1, 26))
	for enemy in ["enemy.moss_slime", "enemy.moss_slime", "enemy.moss_slime", "enemy.moss_slime", "enemy.rock_beetle", "enemy.rock_beetle", "enemy.rock_beetle"]:
		GameState.heal_party() # a rest between the fights; the walk to the infirmary is not what is tested here
		main._enter_battle([enemy], {})
		await _wait(1.5)
		await _settle()
	await _board()
	for title in ["苔スライムの掃除", "温室の土集め"]:
		await _press(title)
		await _report_quest()
	await _press("やめる")
	await _settle()
	_check("two quests reported: still no assembly (%s)" % summary.call(), summary.call() == "大きな目的：授業8/8・依頼2/3・仲間4/4" and not main.runner.active and not _flag("ch01.exam_announced"))
	await _board()
	await _press("工房の石材調べ")
	await _report_quest()
	await _shot("board_third")
	_check("the assembly waits while the board is open", not main.runner.active)
	await _press("やめる")
	await _wait(0.3)
	var banner = main.objective_banner
	_check("after the third report: the progress is shown for a few seconds", is_instance_valid(banner) and banner.visible and banner.get_child(0).text.contains("依頼3/3"))
	main.field_map.move_dir("down")
	await _settle()
	_check("one step after the last goal: the assembly in the hall announces the exam", _flag("ch01.exam_announced") and main.field_map.area_id == "hall_main" and _all_lines_seen("assembly"))
	var auto = SaveManager.core.load_game("save_auto")
	_check("assembly: autosaved with the exam announced", auto != null and auto.flags.get("ch01.exam_announced", false))
	_check("assembly: the objective is the forest now", Campus.objective(GameState.data.flags, 2).area == "forest")
	main.field_map.move_dir("down")
	await _wait(0.5)
	_check("assembly: it does not come again", not main.runner.active)

# Walks a step to and fro until the flag is set (the yard's trigger looks at where the player walks).
func _step_until(flag: String) -> void:
	for d in ["left", "right", "left", "right"]:
		if _flag(flag): return
		main.field_map.move_dir(d)
		await _wait(0.4)
		await _settle()

# Waits for Ben's turn (the others attack), then casts Heal on the hero. Returns the HP restored (0: never cast).
func _heal_in_battle() -> int:
	for i in range(600):
		await _wait(0.1)
		if not _in_battle() or main.battle_changing or not main.battle_round_events.is_empty(): continue
		if main.battle_turn_actor != str(GameState.data.party[1].id):
			var attack := _button(main.mode_layer, "こうげき")
			if attack != null: attack.pressed.emit()
			continue
		var spell := _button(main.mode_layer, "じゅもん")
		if spell == null: continue
		spell.pressed.emit()
		await _wait(0.3)
		var category := _button(main.mode_layer, "回復") # slice 4.19: the battle spell menu asks for a kind first
		if category == null: return 0
		category.pressed.emit()
		await _wait(0.3)
		var heal := _button(main.mode_layer, "ヒール MP4")
		if heal == null: return 0
		heal.pressed.emit()
		await _wait(0.3)
		var target := _button(main.mode_layer, str(GameState.data.party[0].name))
		if target == null: return 0
		var before := int(main.battle_core.party[0].hp)
		target.pressed.emit()
		return int(main.battle_core.party[0].hp) - before
	return 0

func _heal_on_field() -> int:
	var before := int(GameState.data.party[0].hp)
	main.show_menu()
	for label in ["じゅもん", str(GameState.data.party[1].name), "ヒール MP4", str(GameState.data.party[0].name)]:
		await _wait(0.3)
		var button := _button(main.dialogue_box, label)
		if button == null: return 0
		button.pressed.emit()
	await _wait(0.3)
	main.field_command.close()
	for child in main.system_layer.get_children():
		if child is AcceptDialog: child.hide(); child.queue_free()
	await _wait(0.3)
	return int(GameState.data.party[0].hp) - before

func _run() -> void:
	seed(34)
	Engine.time_scale = 4.0
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	main.show_create()
	await _wait(0.3)
	_button(main, "入学式へ").pressed.emit()
	# The opening now runs its caption and arrival movie before the field exists;
	# wait for the field map instead of a fixed pause (slice455).
	for i in 600:
		if main.field_map != null: break
		await _wait(0.1)

	# --- opening + tour: the player cannot walk or talk while the event owns them
	var cell_before: Vector2i = main.field_map.cell
	main.field_map.move_dir("left")
	Input.action_press("ui_left")
	await _wait(0.6)
	Input.action_release("ui_left")
	_check("tour: free movement is locked during the opening", main.field_map.cell == cell_before)
	var line_before: String = main.dialogue_full_text
	main.field_map.interact()
	_check("tour: talk is locked during the opening", main.dialogue_full_text == line_before)
	await _settle()
	_check("opening and tour end in the dorm with only the hero", main.field_map.area_id == "d1_2m" and main.field_map.cell == Vector2i(29, 2) and _flag("ch01.tour_done") and _joined() == 1)
	_check("every opening / tour line is shown (no skipped lines)", _all_lines_seen("opening") and _all_lines_seen("tour"))

	# --- day 1 free time: the scripted talks, the ambient scenes, then bed
	_check("dorm talk after the tour (ch01.m1_met_dorm)", _flag("ch01.m1_met_dorm") and _all_lines_seen("m1_meet_dorm"))
	await main._on_field_transition("out_front", Vector2i(20, 10)) # the 寮エリア walk is covered by drive_audit
	await _settle()
	await _go([[Vector2i(0, 30), "out_west"], [Vector2i(14, 14), "an1_dining"]])
	await _settle()
	_check("dining trigger: Ben's bread talk starts on entering (R1)", _flag("ch01.m1_met_dining") and _all_lines_seen("m1_meet_dining"))
	await _talk(Vector2i(13, 9), Vector2i(13, 10))
	_check("student NPC: Toma's first personal line for day 1 (npc.toma.s1.1)", _saw("npc.toma.s1.1"))
	await _go([[Vector2i(20, 24), "out_west"], [Vector2i(20, 40), "out_front"], [Vector2i(20, 6), "m1_lobby"], [Vector2i(30, 15), "m1_east"], [Vector2i(74, 6), "lib_main"]])
	await _walk(Vector2i(5, 3))
	await _settle()
	_check("library trigger: the rug walk-in plays once (ch01.m2_seen_library)", _flag("ch01.m2_seen_library") and _all_lines_seen("m2_library"))
	await _go([[Vector2i(0, 24), "m1_east"], [Vector2i(0, 6), "m1_lobby"], [Vector2i(15, 24), "out_front"]])
	await _walk(Vector2i(15, 10))
	var overheard := 0.0
	while not main.ambient.heard.has("amb.gareth_rikka.s1") and overheard < 60.0:
		await _wait(0.2)
		overheard += 0.2
		if main.dialogue_box != null or main.runner.active: await _settle()
	_check("overhear: Gareth and Rikka's talk is heard from 2 cells away (ambient.md 3-1)", main.ambient.heard.has("amb.gareth_rikka.s1"))
	print("overhear done; player at ", main.field_map.cell)
	await _talk(Vector2i(13, 9), Vector2i(13, 10))
	print("after talk player at ", main.field_map.cell, " lines tail: ", lines.slice(maxi(0, lines.size() - 3)))
	_check("talk to a participant after the overhear: the scene is read in the window", _saw("amb.gareth_rikka.s1.1") and _saw("amb.gareth_rikka.s1.7"))

	# --- day 1 free time, then bed
	await main._on_field_transition("d1_2m", Vector2i(29, 2)) # the 寮エリア walk is covered by drive_audit
	await _settle()
	await _go([[Vector2i(29, 1), "d1_203"]])
	await _talk(Vector2i(2, 3), Vector2i(1, 3), "まだ起きている")
	_check("bed: staying up keeps day 1", GameState.data.day == 1)
	await _talk(Vector2i(2, 3), Vector2i(1, 3), "寝る")
	var auto = SaveManager.core.load_game("save_auto")
	_check("bed: sleeping gives day 2, morning line and autosave", GameState.data.day == 2 and lines.any(func(l): return l.contains("――朝になった。今日は共通授業の日だ。")) and auto != null and auto.day == 2)

	# --- common lesson
	await main._on_field_transition("out_front", Vector2i(20, 10))
	await _settle()
	_check("morning yard trigger: Ben's first sight on day 2 (ch01.m1_met_yard)", _flag("ch01.m1_met_yard") and _all_lines_seen("m1_meet_yard"))
	await _go([[Vector2i(20, 6), "m1_lobby"], [Vector2i(0, 15), "m1_west"], [Vector2i(7, 1), "cls_01"]])
	await _shot("classroom_day2")
	# the lesson starts by itself on entering the classroom (slice 3.16); _go has read it through
	_check("lesson: party of 2, hero and companion know Fire", _flag("ch01.lesson_done") and _joined() == 2 and GameState.data.party[1].spells.has("spell.fire_1"))
	_check("every lesson line is shown", _all_lines_seen("lesson"))
	await _settle()
	_check("lesson: companion follows as a party sprite", main.field_map.followers.size() == 1)

	# --- practical briefing (Neri stands on (13,4) during the scene, so Mira is talked to from (12,5))
	await _talk(Vector2i(7, 5), Vector2i(7, 4))
	_check("briefing: party of 3", _flag("ch01.practical_briefed") and _joined() == 3 and main.field_map.followers.size() == 2)
	_check("every briefing line is shown", _all_lines_seen("practical_brief"))

	# --- the cave stays closed until the healing lesson (slice 3.22)
	await _go([[Vector2i(7, 12), "m1_west"], [Vector2i(74, 6), "m1_lobby"], [Vector2i(15, 24), "out_front"]])
	await _walk(Vector2i(39, 10))
	await _settle()
	main.field_map.move_dir("right")
	await _wait(1.0)
	_check("cave gate: closed before the healing lesson, with the reason", main.field_map.area_id == "out_front" and main.dialogue_box != null and main.dialogue_full_text.contains(DataDB.text("guard.cave_heal")))
	await _settle()
	_check("cave gate: the party is put back in front of it", main.field_map.cell == Vector2i(39, 10))
	_check("objective: the healing classroom", Campus.objective(GameState.data.flags, 2).area == "cls_02")

	# --- healing lesson: starts by itself on entering the healing classroom
	await _go([[Vector2i(20, 6), "m1_lobby"], [Vector2i(0, 15), "m1_west"], [Vector2i(22, 1), "cls_02"]])
	await _settle()
	var party: Array = GameState.data.party
	_check("healing lesson: all three learn Heal, each shown", _flag("ch01.lesson2_done") and party.all(func(p): return p.spells.count("spell.heal") == 1)
		and ["lesson2.learned", "lesson2.learned_hero", "lesson2.learned_m2"].all(func(k): return _saw(k)))
	_check("every healing lesson line is shown", _all_lines_seen("lesson2"))
	_check("objective: now the cave", Campus.objective(GameState.data.flags, 2).area == "cave_b3")

	# --- training cave
	await _go([[Vector2i(7, 12), "m1_west"], [Vector2i(74, 6), "m1_lobby"], [Vector2i(15, 24), "out_front"]])
	await _walk(Vector2i(39, 10))
	await _settle()
	await _shot("cave_gate")
	await _go([[Vector2i(40, 10), "cave"]])
	await _shot("cave_entrance")
	# force one cave encounter so the cave table + return-to-cave path is always exercised
	await _walk_to(Vector2i(6, 26))
	_check("cave trigger: entrance talk at (2,26) (ch01.cave_entered)", _flag("ch01.cave_entered") and _all_lines_seen("cave_enter"))
	var encounter_cell: Vector2i = main.field_map.cell
	var fought := battles.size()
	GameState.data.party[0].hp = 3 # someone for Ben to heal
	var ben_mp := int(GameState.data.party[1].mp)
	main.field_map.encounter.emit()
	await _wait(0.5)
	await _shot("cave_battle")
	var healed := await _heal_in_battle()
	_check("battle: Ben casts Heal from the command window on the hurt hero (+%d)" % healed, healed > 0)
	await _settle()
	_check("battle: the cast cost 4 MP (and the level-up added its own)", int(GameState.data.party[1].mp) <= ben_mp - 4 + 3 * 3)
	# and the same spell from the field command window
	GameState.data.party[0].hp = 1
	ben_mp = int(GameState.data.party[1].mp)
	var field_gain := await _heal_on_field()
	_check("field: じゅもん heals the hero with Ben's Heal (+%d), 4 MP" % field_gain, field_gain >= mini(15, int(GameState.data.party[0].max_hp) - 1) and int(GameState.data.party[1].mp) == ben_mp - 4)
	GameState.data.party[0].hp = GameState.data.party[0].max_hp
	var cave_table: Array = DataDB.files["maps/encounters.json"]["cave"]
	_check("cave encounter: enemy from the cave table, returns to the same cave cell", battles.size() == fought + 1 and cave_table.has(battles.back().get_slice("@", 0)) and main.field_map.area_id == "cave" and main.field_map.cell == encounter_cell)
	var herbs := int(GameState.data.inventory.get("item.herb", 0))
	await _climb(Vector2i(41, 2), "cave_b2")
	await _shot("cave_b2")
	_check("B1 -> B2: the spring has not fired yet", main.field_map.cell == Vector2i(7, 21) and not _flag("ch01.m2_cave_calm"))
	# an encounter drawn on the very step that reaches a story trigger must give way to the story
	var before_cell: Vector2i = main.field_map.cell
	var before_fights := battles.size()
	main.field_map.cell = Vector2i(15, 10)
	main.field_map.encounter.emit()
	await _wait(0.5)
	_check("no random battle on a story trigger step", not _in_battle() and battles.size() == before_fights)
	main.field_map.cell = before_cell
	await _climb(Vector2i(36, 4), "cave_b3")
	await _shot("cave_b3")
	_check("B2 -> B3: the spring fired on B2, the spore room not yet", main.field_map.cell == Vector2i(6, 19) and _flag("ch01.m2_cave_calm") and not _flag("ch01.m2_cave_panic"))
	await _walk_to(Vector2i(24, 5))
	_check("cave triggers: spring (B2) and spore room (B3) fire on the way (R1)", _flag("ch01.m2_cave_calm") and _flag("ch01.m2_cave_panic") and _all_lines_seen("cave_calm") and _all_lines_seen("cave_panic"))
	_check("spore room: the scripted battle was fought and won", battles.any(func(b): return b.begins_with("enemy.mushroomling")))
	await _shot("cave_deepest")
	await _talk(Vector2i(24, 5), Vector2i(24, 4))
	var story_order: Array = ["cave.enter.n", "cave.calm.n01", "cave.panic.m2a", "cave.light"].map(func(k): return _line_index(k))
	_check("cave story keeps its order %s" % [story_order], story_order[0] >= 0 and story_order[0] < story_order[1] and story_order[1] < story_order[2] and story_order[2] < story_order[3])
	_check("cave: goal reached on foot, 2 herbs", _flag("ch01.cave_done") and int(GameState.data.inventory.get("item.herb", 0)) == herbs + 2 and _all_lines_seen("cave_done"))
	# the autosave made inside the cave loads back into the cave
	_check("cave autosave loads", SaveManager.load_slot("save_auto") and GameState.data.location == "cave")
	main.runner.cancel()
	SceneRouter.go("cave")
	await _settle()
	_check("loaded game is back at the cave entrance", main.field_map.area_id == "cave" and main.field_map.cell == Vector2i(1, 26))
	# the way back on foot, as Mira asks: down to the deepest floor again and up through all three
	await _climb(Vector2i(41, 2), "cave_b2")
	await _climb(Vector2i(36, 4), "cave_b3")
	await _climb(Vector2i(4, 18), "cave_b2")
	await _climb(Vector2i(5, 20), "cave")
	_check("the way back up the stairs does not play the bond talk early", not _flag("ch01.cave_return_talked"))
	await _climb(Vector2i(0, 26), "out_front")
	_check("cave exit plays the three impressions and Chloe's bond once", _flag("ch01.cave_return_talked") and _flag("ch01.m2_bonded") and _all_lines_seen("cave_return"))

	# --- the free period: it starts in the element classroom and ends with the assembly
	await _go([[Vector2i(20, 6), "m1_lobby"], [Vector2i(0, 15), "m1_west"], [Vector2i(7, 1), "cls_01"]])
	await _settle()
	await _free_period()

	# --- the term exam
	GameState.heal_party()
	await _visit("m1_lobby", Vector2i(15, 23))
	await _go([[Vector2i(15, 24), "out_front"], [Vector2i(40, 30), "out_east"], [Vector2i(40, 28), "forest"]])
	await _climb(Vector2i(24, 0), "forest_deep")
	await _climb(Vector2i(20, 0), "forest_heart")
	# The construct is tuned for a level-8 party (sim_golem: spell use wins, plain
	# attacks do not), while the straight story path only reaches about level 6, so
	# the party trains on the forest_heart encounters first, as a player would.
	var home_cell: Vector2i = main.field_map.cell
	var training := 0
	while int(GameState.data.party[0].level) < 8 and training < 40:
		training += 1
		await _walk(Vector2i(15, 10))
		await _settle()
		await _walk(home_cell)
		await _settle()
		GameState.heal_party()
	_check("training in the forest brings the hero to level 8 for the exam", int(GameState.data.party[0].level) >= 8)
	await _walk(Vector2i(15, 10))
	await _settle()
	await _shot("forest_golem")
	await _walk(Vector2i(15, 9))
	await _settle("まだ準備する")
	_check("plaza: stepping in asks for confirmation; declining starts no battle", _saw("exam.confirm") and not _flag("ch01.exam.passed") and not battles.any(func(b): return b.begins_with("enemy.exam_construct")))
	var hp_before: Array = GameState.data.party.map(func(p): return "Lv%d HP%d" % [p.level, p.hp])
	await _walk(Vector2i(15, 10))
	await _settle()
	await _walk(Vector2i(15, 9))
	await _settle("挑む")
	print("party before exam: ", hp_before, " after: ", GameState.data.party.map(func(p): return "Lv%d HP%d" % [p.level, p.hp]))
	print("exam casts: ", exam_casts)
	_check("exam: the stronger construct of the free period is the one fought", battles.any(func(b): return b.begins_with("enemy.exam_construct_term@")) and not battles.any(func(b): return b.begins_with("enemy.exam_construct@")))
	_check("exam: construct defeated through the battle UI", _flag("ch01.exam.passed"))
	_check("every exam line is shown", _all_lines_seen("exam"))
	_check("exam: golem is gone afterwards", not main.field_map.places.has(Vector2i(15, 8)))

	# --- report -> chapter clear -> free roam
	# the report starts by itself on entering the classroom (slice 3.21); _go reads it through to the clear card
	# the way back from the golem is the way in, southwards
	await _climb(Vector2i(15, 23), "forest_deep")
	await _climb(Vector2i(20, 29), "forest")
	await _climb(Vector2i(24, 35), "out_east")
	await _go([[Vector2i(20, 40), "out_front"], [Vector2i(20, 6), "m1_lobby"], [Vector2i(0, 15), "m1_west"]])
	await _walk(Vector2i(7, 1))
	await _settle()
	await _wait(0.3)
	await _shot("chapter_end")
	var roam := _button(main, "学院を歩く")
	_check("report: the first term card is shown", _flag("ch01.report_done") and _all_lines_seen("report") and roam != null)
	_check("report: no spell is taught, and all three still know Heal once", ["report.heal", "report.learned", "report.heal_known", "report.learned_known"].all(func(k): return DataDB.text(k) == k)
		and GameState.data.party.all(func(p): return p.spells.count("spell.heal") == 1))
	if roam != null:
		roam.pressed.emit()
		await _settle()
		_check("free roam resumes in the classroom", main.field_map.area_id == "cls_01")
		await _go([[Vector2i(7, 12), "m1_west"], [Vector2i(74, 6), "m1_lobby"], [Vector2i(15, 24), "out_front"], [Vector2i(40, 30), "out_east"], [Vector2i(40, 28), "forest"], [Vector2i(24, 35), "out_east"], [Vector2i(20, 40), "out_front"], [Vector2i(40, 10), "cave"], [Vector2i(0, 26), "out_front"]])
		await main._on_field_transition("d1_2m", Vector2i(29, 2))
		await _settle()
		await _go([[Vector2i(29, 1), "d1_203"]])
		GameState.data.party[0].hp = 1
		await _talk(Vector2i(2, 3), Vector2i(1, 3), "寝る")
		_check("after clear: forest and cave stay open, the bed heals and the rest is recorded", GameState.data.party[0].hp == GameState.data.party[0].max_hp and _flag("ch01.term_rested"))
	print("party at the end: ", GameState.data.party.map(func(p): return "Lv%d HP%d/%d" % [p.level, p.hp, p.max_hp]))
	print("battles fought: ", battles.map(func(b): return b.get_slice("@", 0)))
	print("Chapter 1 drive done: ", failures, " failure(s)")
	get_tree().quit(failures)
