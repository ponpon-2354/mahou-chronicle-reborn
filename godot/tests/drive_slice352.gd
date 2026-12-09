extends "res://tests/drive_slice347.gd"
const SpellFx = preload("res://scripts/ui/spell_fx.gd")
const Battle352 = preload("res://scripts/core/battle_core.gd")
# Slice 3.52: what Chiba found playing on a real device.
#   xvfb-run godot --path godot res://tests/drive_slice352.tscn

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): tournament_shot_dir = arg.trim_prefix("--shots=")
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	Engine.time_scale = 3.0
	main.runner.say.connect(func(_speaker, text): heard_lines.append(text))
	await _sleep_to_tournament()
	await _hero_comes_back_at_nine()
	await _cards()
	await _fira()
	print("Slice 3.52 drive done: ", failures, " failure(s)")
	get_tree().quit(1 if failures > 0 else 0)

# Plays the running event to its end; every choice takes `pick`. `areas` collects where each line was said.
func _play_through(pick := 0, areas: Array = []) -> void:
	for _i in range(1500):
		if not main.runner.active: return
		var op := _pending_op()
		if op == "raise_party" and main.dialogue_box != null:
			_tap_dialogue_box()
		elif op == "say" and main.runner.waiting:
			areas.append([main.field_map.area_id, main.dialogue_full_text])
			_tap_dialogue()
		elif op == "choice" and main.runner.waiting:
			if main.dialogue_box != null:
				main.dialogue_box.queue_free()
				main.dialogue_box = null
			main.runner.choose(pick)
		await _wait(0.05)
	_check("event finishes", not main.runner.active)

# Item 1: two classes, a night in the dorm, Mira opens the tournament in the hall, then the arena.
func _sleep_to_tournament() -> void:
	_party_of_three(_term2())
	await _field("d1_203", Vector2i(3, 4))
	main.runner.run("sleep")
	await _play_through()
	await _wait(0.6)
	_check("one class short: sleeping is only a night", main.field_map.area_id == "d1_203" and not GameState.data.flags.get("ch01.tm_selected", false))
	_party_of_three(_term2({"ch01.term2_ready": true}))
	await _field("d1_203", Vector2i(3, 4))
	_check("ready: the goal says to sleep (%s)" % _goal(), _goal() == GOAL_WAIT)
	main.runner.run("sleep")
	await _play_through(1)
	_check("ready: staying up starts nothing", main.field_map.area_id == "d1_203" and not GameState.data.flags.get("ch01.tm_selected", false))
	var said: Array = []
	var day := int(GameState.data.day)
	main.runner.run("sleep")
	await _play_through(0, said)
	await _wait(0.8)
	_check("tournament day: Mira opens it in the hall", _said_in(said, "hall_main", "tournament.day_open"))
	_check("tournament day: then everyone is in the arena", _said_in(said, "arena", "tournament.arena")
		and main.field_map.area_id == "arena" and GameState.data.flags.get("ch01.tm_selected", false) and int(GameState.data.day) == day + 1)
	_check("tournament day: the hero is alone", main.field_map.party_sprites.size() == 1)
	var saved = SaveManager.core.load_game("save_auto")
	_check("tournament day: the autosave is in the tournament", saved != null and saved.flags.get("ch01.tm_selected", false))
	await _start_round(1)
	_win_battle()
	await _drain_event()
	_check("tournament day: round 1 is the existing flow", GameState.data.flags.get("ch01.tm_round1_done", false))

# The window text carries the speaker's name around the line.
func _said_in(said: Array, area: String, key: String) -> bool:
	return said.any(func(l): return l[0] == area and str(l[1]).contains(DataDB.text(key)))

# Item 2 (revised by review r3 #4, extended 2026-12-10): coming back from the holidays everyone gains exactly one level, each from their own level.
func _hero_comes_back_at_nine() -> void:
	for c in [[5, 6], [9, 10], [12, 13]]:
		_party_of_three(PASSED.merged({"ch01.report_done": true, "ch01.term_rested": true, "ch01.term1_done": true}))
		GameState.grant_exp(_exp_to(c[0]))
		GameState.data.party[1].level = 4
		GameState.data.party[2].level = 4
		var attack := int(GameState.data.party[0].attack)
		await _field("out_port", Vector2i(20, 12))
		main.runner.run("departure")
		var said: Array = []
		await _play_through(0, said)
		await _wait(0.8)
		var levels: Array = GameState.data.party.map(func(p): return int(p.level))
		_check("back from the holidays at level %d: %s" % [c[0], levels], levels == [c[1], 5, 5]
			and int(GameState.data.party[0].attack) == attack + c[1] - c[0])
		# Item 4: the second term opens in the hall with the headmaster, then the hero is free.
		var words: Array = range(1, 7).map(func(i): return DataDB.text("term2_open.al0%d" % i))
		# Slice 3.53: Mira's four lines follow the headmaster's six, to all first years.
		words.append_array(range(1, 5).map(func(i): return DataDB.text("term2_open.mira0%d" % i)))
		var heard: Array = said.filter(func(l): return l[0] == "hall_main" and words.any(func(w): return str(l[1]).contains(w)))
		_check("back: the headmaster's six lines, then Mira's four, in the hall, in order (%d)" % heard.size(), heard.size() == 10
			and range(10).all(func(i): return str(heard[i][1]).contains(words[i])))
		_check("back: free in the hall, alone, with the second-term goal (%s)" % _goal(), main.field_map.area_id == "hall_main" and not main.runner.active
			and main.can_open_command() and main.field_map.party_sprites.size() == 1 and _goal() == GOAL_TAKE)
		var saved = SaveManager.core.load_game("save_auto")
		_check("back from the holidays at level %d: saved" % c[0], saved != null and int(saved.party[0].level) == c[1])

# The experience from level 1 to `level`.
func _exp_to(level: int) -> int:
	var total := 0
	for l in range(1, level): total += l * 20
	return total

func _tap_dialogue_box() -> void:
	main.dialogue_visible_chars = main.dialogue_full_text.length()
	main.dialogue_body.text = main.dialogue_full_text
	main._dialogue_tap()

# Item 3: the first term does not end the chapter; the year-end exam does.
func _cards() -> void:
	for c in [["report", {}, "前期の実習 終わり", "第1章 終わり"], ["year1_end", {"ch01.report_done": true, "ch01.year_end_exam_passed": true}, "第1章 終わり", "前期の実習 終わり"]]:
		_party_of_three(PASSED.merged(c[1]))
		await _field("cls_01", Vector2i(7, 11))
		main.runner.run(c[0])
		await _play_through()
		await _wait(0.8)
		_check("%s: the card says %s" % [c[0], c[2]], main._has_label(main.root_box, c[2]) and not main._has_label(main.root_box, c[3]))

# Item 6: Fira is three of Fire's balls at once, from whoever casts it to whoever it is aimed at.
func _fira() -> void:
	_check("Fira has its own cast, Fire is unchanged", SpellFx.cast_of("spell.fire_2") == "fireball3+burst:fire" and SpellFx.cast_of("spell.fire_1") == "fireball+burst:fire")
	var a := Vector2(240, 90)
	var b := Vector2(105, 180)
	var mid: Array = range(3).map(func(i): return SpellFx.volley_point(a, b, 0.5, i, 1.6))
	_check("three balls apart in flight, together on arrival %s" % [mid], mid[0].distance_to(mid[1]) > 14.0 * 1.6 and mid[1].distance_to(mid[2]) > 14.0 * 1.6
		and range(3).all(func(i): return SpellFx.volley_point(a, b, 1.0, i, 1.6).is_equal_approx(b)))
	for enemy_casts in [true, false]:
		_party_of_three(_term2({"ch01.tournament_done": true, "ch01.bond_done": true, "ch01.year_end_exam_active": true}))
		for member in GameState.data.party: member.hp = 200; member.max_hp = 200
		GameState.data.party[0].spells = ["spell.fire_2"]
		await _field("arena", Vector2i(14, 11))
		main._start_battle(["enemy.teacher_mira"], {"type": "enemy_hp_ratio", "ratio": 0.2, "year_end_exam": true, "no_escape": true})
		await _wait(1.0)
		main._clear_battle_menu()
		var command := {} if enemy_casts else Battle352.spell_command(DataDB.get_record("spell.fire_2"))
		if not enemy_casts: command.target_id = "enemy.teacher_mira"
		var caster := "enemy.teacher_mira" if enemy_casts else "student.0"
		Engine.time_scale = 1.0
		main._play_action(caster, command)
		var hit: Dictionary = main.battle_round_events[0]
		var from_node: Control = main._battle_actor_node(caster)
		var to_node: Control = main._battle_actor_node(str(hit.target_id))
		var found: Array = main.battle_stage.get_children().filter(func(n): return n.get("kind") == "fireball3")
		var who := "Mira" if enemy_casts else "the hero"
		_check("%s casts Fira: the volley flies from the caster to the target (%s)" % [who, hit.target_id], found.size() == 1
			and found[0].from.is_equal_approx(from_node.position + from_node.size / 2.0) and found[0].to.is_equal_approx(to_node.position + to_node.size / 2.0)
			and str(hit.target_id).begins_with("student." if enemy_casts else "enemy."))
		await _wait(0.3)
		await _shot("fira_%s" % ("enemy" if enemy_casts else "hero"))
		await _wait(1.0)
		Engine.time_scale = 3.0
