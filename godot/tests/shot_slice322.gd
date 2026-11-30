extends "res://tests/shot_slice321.gd"
# Slice 3.22: the healing lesson on screen (a shot of every line), the healing formula, the herb, and saves made
# before this slice at each stage between lesson 1 and the end of the cave.
#   DISPLAY=:98 godot --path godot res://tests/shot_slice322.tscn -- --shots=/some/existing/dir
const Campus = preload("res://scripts/core/campus.gd")
const Battle = preload("res://scripts/core/battle_core.gd")
const State = preload("res://scripts/core/game_state.gd")

const BRIEFED := {"ch01.tour_done": true, "ch01.lesson_done": true, "ch01.practical_briefed": true}

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	Engine.time_scale = 3.0
	_formula()
	await _lesson()
	await _old_saves()
	await _battle_and_status()
	print("Slice 3.22 shots done: ", failures, " failure(s)")
	get_tree().quit(failures)

func _formula() -> void:
	var heal := DataDB.get_record("spell.heal")
	var rng := RandomNumberGenerator.new(); rng.seed = 322
	for c in [[10, 15, 25], [13, 18, 28], [20, 25, 35], [5, 15, 25]]:
		var low := 999; var high := 0
		for i in range(3000):
			var v := Battle.heal_roll(heal, c[0], rng)
			low = mini(low, v); high = maxi(high, v)
		_check("heal with magic %d is %d..%d (got %d..%d)" % [c[0], c[1], c[2], low, high], low == c[1] and high == c[2])
	_check("a record without a range or coefficient (item) heals its power exactly", Battle.heal_roll(DataDB.get_record("item.herb").effect.merged({"power": 12}), 30, rng) == 12)
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	var ben: Dictionary = GameState.data.party[1]
	_check("magic starts at 10", State.magic_of(ben) == 10)
	GameState.grant_exp(20 + 40 + 60)
	_check("magic gains 1 a level (Lv%d -> %d)" % [ben.level, State.magic_of(ben)], ben.level == 4 and State.magic_of(ben) == 13)
	ben.erase("magic")
	_check("a save without magic derives it from the level", State.magic_of(ben) == 13)
	GameState.grant_exp(80)
	_check("and keeps growing from there", ben.level == 5 and ben.magic == 14)

func _lesson() -> void:
	# walking in from the corridor starts it
	await _start("m1_west", Vector2i(22, 2), BRIEFED, 2, 3, "none")
	_check("while the lesson is due, Marta is not in her lab", not await _person_in("lab_03", "npc.t03"))
	main._clear(); main._setup_field_map("m1_west", Vector2i(22, 2))
	await _wait(0.4)
	await main._on_field_transition("cls_02", Vector2i(7, 11))
	await _wait(0.3)
	_check("the lesson starts by itself on entering the healing classroom", main.runner.active and main.runner.current_event == "lesson2")
	var fm = main.field_map
	var marta: Sprite2D = fm.stage_points.get("marta")
	_check("stage: the teacher and the three of the party are placed", marta != null and ["hero", "m1", "m2"].all(func(id): return fm.stage_points.has(id)))
	_check("stage: the party followers and the map's own people are hidden", fm.followers.all(func(s): return not s.visible) and fm.npc_sprites.all(func(e): return not e.sprite.visible))
	var seats := 0
	for a in DataDB.files["stages/lesson2.json"].actors:
		if a.get("seat", false): seats += 1
	_check("stage: all seven students besides the hero are seated, only the teacher stands", seats == DataDB.files["stages/lesson2.json"].actors.size() - 1 and seats == 7)
	await _wait(0.8)
	var feet := _screen(marta)
	_check("stage: the whole teacher is on screen above the talk window (feet %s)" % feet.round(), feet.y < 150.0 and feet.y - 24.0 > 0.0 and feet.x > 0.0 and feet.x < 480.0)
	_check("stage: the hero sits like the others (no leftover talk spacing)", fm.leader.offset == Vector2(0, -12) and fm.leader.position.y == fm.stage_points.m1.position.y)
	# the green light, mid flight
	var lines := await _play_with_fx("lesson2")
	_check("every line was played (%d)" % lines, lines == DataDB.files["events/lesson2.json"].filter(func(o): return o.op == "say").size())
	await _wait(0.5)
	_check("after the lesson: flag set, Ben knows Heal, the party is back on its feet", GameState.data.flags.get("ch01.lesson2_done", false) and GameState.data.party[1].spells.has("spell.heal") and main.field_map.followers.size() == 2 and main.field_map.followers.all(func(s): return s.visible))
	var banner = main.objective_banner
	_check("after the lesson: the next objective is the cave", Campus.objective(GameState.data.flags, 2).area == "cave_b3" and is_instance_valid(banner) and banner.get_child(0).text.contains("訓練洞窟"))
	await _shot("lesson2_after")
	_check("after the lesson Marta is back in her lab", await _person_in("lab_03", "npc.t03"))
	await _open_map("cls_02", Vector2i(7, 9))
	main.field_map.move_dir("up")
	await _wait(0.6)
	_check("the lesson does not play twice", not main.runner.active)

# _play, plus one shot while each healing light is up.
func _play_with_fx(prefix: String) -> int:
	var seen: Array = []
	var watcher := func():
		if not is_instance_valid(main.field_map): return
		for child in main.field_map.get_children():
			if child.get_script() == main.SpellFx and child.progress > 0.35 and not seen.has(child.get_instance_id()):
				seen.append(child.get_instance_id())
				_shot("%s_fx%d" % [prefix, seen.size()])
	get_tree().process_frame.connect(watcher)
	var lines := await _play(prefix)
	get_tree().process_frame.disconnect(watcher)
	_check("three healing lights were shown (%d)" % seen.size(), seen.size() == 3)
	return lines

func _open_map(area: String, cell: Vector2i) -> void:
	if main.dialogue_box: main.dialogue_box.free(); main.dialogue_box = null
	main._clear(); main.ambient.reset(); main._setup_field_map(area, cell)
	await _wait(0.4)

func _person_in(area: String, id: String) -> bool:
	await _open_map(area, Vector2i(-1, -1))
	return main.field_map.npc_sprites.any(func(e): return e.kind == id)

# Walks into the cave from the front. true: let in.
func _enter_cave() -> bool:
	await _open_map("out_front", Vector2i(39, 10))
	main.field_map.move_dir("right")
	await _wait(1.5)
	return main.field_map.area_id == "cave"

# Saves written by the previous build: no lesson2 flag, no "magic". None of them may get stuck.
func _old_saves() -> void:
	var cases := [
		# [label, extra flags, objective area, cave open, lesson still offered]
		["after lesson 1", {"ch01.practical_briefed": false}, "cls_01", false, false],
		["after the briefing", {}, "cls_02", false, true],
		["inside the cave", {"ch01.cave_entered": true}, "cave_b3", true, true],
		["cave finished", {"ch01.cave_entered": true, "ch01.cave_done": true}, "cls_01", true, false],
		["chapter finished", {"ch01.cave_entered": true, "ch01.cave_done": true, "ch01.cave_return_talked": true, "ch01.exam_announced": true, "ch01.exam.passed": true, "ch01.report_done": true}, "", true, false]]
	for c in cases:
		await _start("out_front", Vector2i(20, 20), BRIEFED.merged(c[1], true), 2, 3 if BRIEFED.merged(c[1], true)["ch01.practical_briefed"] else 2, "none")
		for p in GameState.data.party: p.erase("magic")
		var ok: bool = SaveManager.save_slot("save_manual_3") and SaveManager.load_slot("save_manual_3") and not GameState.data.party[0].has("magic")
		var goal: String = Campus.objective(GameState.data.flags, 2).area
		await _open_map("cls_02", Vector2i(7, 11))
		var offered: bool = main._due_trigger() == "lesson2"
		var open := false
		if c[1].get("ch01.practical_briefed", true):
			open = await _enter_cave()
			if not open:
				_check("old save %s: the gate says why" % c[0], main.dialogue_box != null and main.dialogue_full_text.contains(DataDB.text("guard.cave_heal")) and main.field_map.cell == Vector2i(39, 10))
		_check("old save %s: loads; objective %s; cave open %s; lesson offered %s" % [c[0], goal, open, offered], ok and goal == c[2] and open == c[3] and offered == c[4])
		main.runner.cancel()
		if main.dialogue_box: main.dialogue_box.free(); main.dialogue_box = null
	# the way out of "after the briefing": take the lesson, then the gate opens
	await _start("cls_02", Vector2i(7, 11), BRIEFED, 2, 3, "lesson2")
	for p in GameState.data.party: p.erase("magic")
	await _play("oldsave")
	_check("old save: after the lesson the cave opens", await _enter_cave())
	main.runner.cancel()
	# the end of chapter 1 still teaches the others, and does not give Ben the spell twice
	await _start("cls_01", Vector2i(7, 11), BRIEFED.merged({"ch01.lesson2_done": true, "ch01.cave_done": true, "ch01.exam_announced": true, "ch01.exam.passed": true}), 2, 3, "none")
	GameState.data.party[1].spells = ["spell.fire_1", "spell.heal"]
	main.runner._learn(1, ["spell.heal"])
	_check("learning Heal again at the report adds nothing for Ben", GameState.data.party[1].spells.count("spell.heal") == 1)

func _battle_and_status() -> void:
	await _start("cave", Vector2i(3, 26), BRIEFED.merged({"ch01.lesson2_done": true, "ch01.cave_entered": true}), 2, 3, "none")
	Engine.time_scale = 1.0
	GameState.data.party[1].spells = ["spell.fire_1", "spell.heal"]
	GameState.data.party[0].hp = 2
	main._start_battle(["enemy.moss_slime"], {})
	await _wait(0.5)
	main.battle_turn_actor = str(GameState.data.party[1].id)
	main.battle_round_events.clear()
	main._show_spell_menu()
	await _wait(0.3)
	await _shot("battle_spell_menu")
	var heal := _button(main.mode_layer, "ヒール MP4")
	_check("battle: Heal is in Ben's spell list", heal != null and not heal.disabled)
	if heal != null: heal.pressed.emit()
	await _wait(0.2)
	await _shot("battle_target_menu")
	var target := _button(main.mode_layer, "アリス")
	if target != null: target.pressed.emit()
	await _wait(0.15)
	await _shot("battle_healed")
	var gained: int = int(main.battle_core.party[0].hp) - 2
	_check("battle: +%d HP (15..25, capped at max HP 20), 4 MP" % gained, gained >= 15 and gained <= 18 and int(main.battle_core.party[1].mp) == 36)
	await _open_map("out_front", Vector2i(20, 20))
	main.show_menu()
	await _wait(0.3)
	_button(main.dialogue_box, "つよさ").pressed.emit()
	await _wait(0.4)
	await _shot("status_magic")
	_check("status shows magic", main.dialogue_box.find_children("*", "Label", true, false).any(func(l): return l.text == "魔力 10"))
	main.field_command.close()
	# the herb: 12 to each member
	for p in GameState.data.party: p.hp = 1
	main.field_command._use_item("item.herb")
	_check("field herb: +12", GameState.data.party.all(func(p): return int(p.hp) == 13))
	await _open_map("out_front", Vector2i(20, 20))
	main.field_command.show_map()
	await _wait(0.4)
	await _shot("map_after")
