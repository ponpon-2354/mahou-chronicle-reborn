extends "res://tests/drive_slice346.gd"
# Tournament route test: run with -- --route=win|round3-loss|final-loss [--shots=/absolute/path].

var tournament_route := "win"
var tournament_shot_dir := ""
var award_shot := false
var heard_lines: Array[String] = []

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--route="): tournament_route = arg.trim_prefix("--route=")
		if arg.begins_with("--shots="): tournament_shot_dir = arg.trim_prefix("--shots=")
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	Engine.time_scale = 3.0
	main.runner.say.connect(func(_speaker, text): heard_lines.append(text))
	await _select_tournament()
	if tournament_route == "win":
		for round_number in range(1, 7):
			await _start_round(round_number)
			if round_number == 3: await _shot("battle_ben")
			if round_number == 6: await _shot("battle_final")
			_win_battle()
			await _drain_event()
			if round_number < 6:
				_check("round %d advances" % round_number, GameState.data.flags.get("ch01.tm_round%d_done" % round_number, false))
		await _wait(1.0)
		_check("tournament win: prize, completion and companions stay away",
			GameState.data.flags.get("ch01.tournament_done", false)
			and GameState.data.gold == 510
			and Gear.owned(GameState.data, "equip.necklace_magic") == 1
			and GameState.data.party.all(func(member): return member.hp == member.max_hp and member.mp == member.max_mp)
			and not GameState.data.is_present(1) and not GameState.data.is_present(2)
			and main.field_map.area_id == "out_front" and main.field_map.party_sprites.size() == 1)
		_check("no tournament XP", int(GameState.data.party[0].level) == 1)
	elif tournament_route == "round3-loss":
		for round_number in [1, 2]:
			await _start_round(round_number)
			_win_battle()
			await _drain_event()
		await _start_round(3)
		_lose_battle()
		await _drain_event()
		await _wait(1.0)
		_check("round 3 loss: observed final and Gareth wins",
			heard_lines.any(func(l): return l.contains("最後まで食い下がった"))
			and heard_lines.has(DataDB.text("tournament.final_winner")))
		_check("round 3 loss: completed, no prize, companions stay away",
			GameState.data.flags.get("ch01.tournament_done", false)
			and not GameState.data.flags.get("ch01.tm_round3_done", false)
			and GameState.data.gold == 10
			and Gear.owned(GameState.data, "equip.necklace_magic") == 0
			and GameState.data.party.all(func(member): return member.hp == member.max_hp and member.mp == member.max_mp)
			and not GameState.data.is_present(1) and not GameState.data.is_present(2)
			and main.field_map.party_sprites.size() == 1)
	elif tournament_route == "final-loss":
		for round_number in range(1, 6):
			await _start_round(round_number)
			_win_battle()
			await _drain_event()
		await _start_round(6)
		_lose_battle()
		await _drain_event()
		await _wait(1.0)
		_check("final loss: Luke wins the final he just fought, no observed-final text",
			heard_lines.has(DataDB.text("tournament.final_scene_r6loss"))
			and heard_lines.has(DataDB.text("tournament.final_winner"))
			and not heard_lines.has(DataDB.text("tournament.eliminated"))
			and not heard_lines.any(func(l): return l.contains("最後まで食い下がった")))
		_check("final loss: completed, no prize, companions stay away",
			GameState.data.flags.get("ch01.tournament_done", false)
			and not GameState.data.flags.get("ch01.tm_round6_done", false)
			and GameState.data.gold == 10
			and Gear.owned(GameState.data, "equip.necklace_magic") == 0
			and GameState.data.party.all(func(member): return member.hp == member.max_hp and member.mp == member.max_mp)
			and not GameState.data.is_present(1) and not GameState.data.is_present(2)
			and main.field_map.party_sprites.size() == 1)
	else:
		_check("known route", false)
	print("Slice 3.47 %s drive done: %d failure(s)" % [tournament_route, failures])
	get_tree().quit(1 if failures > 0 else 0)

func _select_tournament() -> void:
	_party_of_three(_term2({"ch01.term2_ready": true}))
	GameState.data.party[1].spells = ["spell.heal", "spell.shield", "spell.power_up", "spell.wind_bird"]
	GameState.data.party[2].spells = ["spell.power_down", "spell.armor_break", "spell.thunder"]
	for member in GameState.data.party:
		member.level = 1
		member.max_hp = 40
		member.hp = 40
		member.max_mp = 60
		member.mp = 60
	await _field("m2_hall", Vector2i(16, 10))
	_check("ready state starts selection", main.tournament_waiting())
	main._on_field_interaction("lab", "mock_device")
	await _drain_event()
	var selected_line := DataDB.text("tournament.selected")
	for i in GameState.data.party.size(): selected_line = selected_line.replace("{m%d}" % i, str(GameState.data.party[i].name))
	_check("selection announces 50 and selects the three", GameState.data.flags.get("ch01.tm_selected", false)
		and heard_lines.has(DataDB.text("tournament.select"))
		and heard_lines.has(selected_line))
	_check("arena has the judge and no student sprites on the stands",
		main.field_map.area_id == "arena"
		and main.field_map.npc_sprites.any(func(n): return n.kind == "teacher_mira")
		and not main.field_map.npc_sprites.any(func(n): return str(n.kind).begins_with("npc.mob")))
	if tournament_route == "win": await _shot("arena")

func _start_round(round_number: int) -> void:
	heard_lines.clear()
	GameState.data.party[0].hp = 1
	GameState.data.party[0].mp = 0
	main._talk_mira()
	_check("round %d opens a tournament battle" % round_number, await _advance_until_battle())
	if main.battle_core == null: return
	# Slice 3.58: the judge opens the match, then (rounds 1-5 so far) the opponent speaks, then the fight.
	var lines: Array = [DataDB.text("tournament.r%d" % round_number)]
	if round_number <= 6: lines.append(DataDB.text("tournament.r%d_foe" % round_number).replace("{m0}", str(GameState.data.party[0].name)))
	_check("round %d: opening words come before the battle" % round_number, heard_lines == lines)
	var expected: String = ["enemy.tm_rikka", "enemy.tm_toma", "enemy.tm_ben", "enemy.tm_chloe", "enemy.tm_roy", "enemy.tm_luke"][round_number - 1]
	_check("round %d opponent is %s" % [round_number, expected],
		main.battle_core.enemies.size() == 1 and str(main.battle_core.enemies[0].id) == expected
		and main.battle_core.party.size() == 1 and main.battle_tournament)
	_check("round %d starts fully restored" % round_number,
		int(GameState.data.party[0].hp) == int(GameState.data.party[0].max_hp)
		and int(GameState.data.party[0].mp) == int(GameState.data.party[0].max_mp))
	if round_number == 3:
		var ben: Dictionary = main.battle_core.enemies[0]
		# Slice 3.58: the copy keeps the member's status and spells, plus the record's one-on-one hp_bonus.
		_check("Ben uses his current status and support spells",
			int(ben.max_hp) == int(GameState.data.party[1].max_hp) + int(DataDB.get_record("enemy.tm_ben").get("hp_bonus", 0))
			and int(ben.max_mp) == int(GameState.data.party[1].max_mp)
			and ben.spells == GameState.data.party[1].spells
			and ben.smart and not ben.book.is_empty())

func _advance_until_battle() -> bool:
	for _i in range(500):
		if main.battle_tournament and is_instance_valid(main.battle_stage):
			await _wait(0.3)
			return true
		if main.runner.active and main.runner.waiting and _pending_op() == "say": _tap_dialogue()
		await _wait(0.05)
	return false

func _drain_event() -> void:
	for _i in range(1000):
		if not main.runner.active: return
		var op := _pending_op()
		if op == "say" and main.runner.waiting:
			if not award_shot and tournament_route == "win" and main.dialogue_full_text.contains("魔導の首飾り"):
				award_shot = true
				await _shot("award")
			_tap_dialogue()
		await _wait(0.04)
	_check("event finishes", not main.runner.active)

func _pending_op() -> String:
	var cursor := int(main.runner.cursor) - 1
	if cursor < 0 or cursor >= main.runner.commands.size(): return ""
	return str(main.runner.commands[cursor].get("op", ""))

func _tap_dialogue() -> void:
	if main.dialogue_box == null:
		main.runner.advance()
		return
	main.dialogue_visible_chars = main.dialogue_full_text.length()
	main.dialogue_body.text = main.dialogue_full_text
	main._dialogue_tap()

func _win_battle() -> void:
	main.battle_core.enemies[0].hp = 0
	main.battle_win = true
	main._finish_battle_action()

func _lose_battle() -> void:
	for member in main.battle_core.party: member.hp = 0
	main._finish_battle_action()

func _shot(label: String) -> void:
	if tournament_shot_dir.is_empty(): return
	DirAccess.make_dir_recursive_absolute(tournament_shot_dir)
	if main.dialogue_box != null:
		main.dialogue_visible_chars = main.dialogue_full_text.length()
		main.dialogue_body.text = main.dialogue_full_text
	await get_tree().process_frame
	await get_tree().process_frame
	var image := get_viewport().get_texture().get_image()
	var path := tournament_shot_dir.path_join("%s.png" % label)
	_check("screenshot %s" % path, image.save_png(path) == OK)
