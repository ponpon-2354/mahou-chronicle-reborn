extends "res://tests/drive_slice348.gd"

const Battle349 = preload("res://scripts/core/battle_core.gd")
const TRIALS := 500

var spell_records := {}

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(0.8)
	main.route_test = true
	main.runner.instant = true
	Engine.time_scale = 3.0
	GameState.new_game(["アリス", "ベン", "クロエ"])
	for spell in DataDB.files["spells/basics.json"]: spell_records[str(spell.id)] = spell
	# Slice 3.52: the exam is made for three at level 10; a hero who is only 8 must still have a fair chance.
	var at_ten := _simulate_exam(10)
	var at_eight := _simulate_exam(8)
	print("Year-end exam simulation: %d trials, pass rate %.1f%% (hero 10), %.1f%% (hero 8)" % [TRIALS, at_ten * 100.0, at_eight * 100.0])
	_check("three at level 10: a close exam (50-80%; this sim reads 77% after the r3 spell unification, sim_slice453 reads 66%)", at_ten >= 0.5 and at_ten <= 0.8)
	_check("hero at level 8: at least 30%", at_eight >= 0.3)
	await _exam_route()
	print("Slice 3.49 drive done: %d failure(s)" % failures)
	get_tree().quit(1 if failures > 0 else 0)

func _exam_route() -> void:
	var flags := _term2({"ch01.tournament_done": true, "ch01.bond_done": true})
	_party_of_three(flags)
	for i in range(3):
		var member: Dictionary = GameState.data.party[i]
		member.joined = i == 0
		member.level = 1
		member.spells = [["spell.fire_1", "spell.heal"], ["spell.fire_1", "spell.heal"], ["spell.fire_1", "spell.heal"]][i]
	await _field("arena", Vector2i(14, 11))
	main.route_test = false
	_check("bond completion unlocks the exam objective", main.field_command.objective().text == "闘技場でミラ先生に話しかけて、学年末試験に臨もう")
	_check("the second-term free period remains solo before the exam",
		not GameState.data.is_present(1) and not GameState.data.is_present(2)
		and main.field_map.party_sprites.size() == 1)
	_check("arena reuses the tournament layout: Mira, no student sprites on the stands",
		main.field_map.npc_sprites.any(func(n): return n.kind == "teacher_mira")
		and not main.field_map.npc_sprites.any(func(n): return str(n.kind).begins_with("npc.mob")))

	_teacher_action_rules()
	main._talk_mira()
	_check("talking to Mira opens the exam confirmation", main.runner.current_event == "exam_year1" and main.runner.waiting)
	_choose_exam()
	var battle_started := await _wait_for_exam_battle()
	_check("confirmation starts a three-person Mira battle", battle_started
		and main.battle_core.party.size() == 3 and main.battle_core.enemies.size() == 1
		and main.battle_core.enemies[0].id == "enemy.teacher_mira" and main.battle_year_end_exam
		and main.battle_core.no_escape and GameState.data.party[1].level == 10
		and GameState.data.party[2].level == 10 and GameState.data.is_present(1) and GameState.data.is_present(2))
	await _shot("exam_battle")

	for member in main.battle_core.party: member.hp = 0
	main.battle_win = false
	main._finish_battle_action()
	await _drain_event()
	_check("a wipe wakes in the infirmary, heals the party, and returns for unlimited retries",
		main.field_map.area_id == "arena" and GameState.data.party.all(func(p): return p.hp == p.max_hp and p.mp == p.max_mp)
		and not GameState.data.flags.get("ch01.year_end_exam_lost", false)
		and not GameState.data.flags.get("ch01.year_end_exam_passed", false)
		and not GameState.data.is_present(1) and not GameState.data.is_present(2)
		and not main.runner.active)

	main._talk_mira()
	_choose_exam()
	var retry_started := await _wait_for_exam_battle()
	_check("Mira can start a retry after a wipe", retry_started and main.battle_core.party.size() == 3)
	var enemy: Dictionary = main.battle_core.enemies[0]
	var line := int(enemy.max_hp) / 5
	enemy.hp = line + 1
	var final_hit: Array = main.battle_core.act(str(main.battle_core.party[0].id),
		{"type": "attack", "target_id": str(enemy.id), "power": 1, "element": "physical"})
	_check("20% HP emits victory without defeating Mira", enemy.hp == line and enemy.hp > 0
		and final_hit.any(func(event): return event.type == "victory"))
	main.battle_win = true
	main._finish_battle_action()
	print("Victory display state: ", main.route_test, " ", main.runner.active, " ", main.runner.current_event, " ", main.dialogue_full_text)
	_check("the victory scene starts with Mira's words", await _wait_for_dialogue(DataDB.text("exam349.pass"))
		and main.runner.current_event == "exam_year1")
	await _shot("exam_pass")
	await _drain_event()
	_check("passing closes the year, clears the objective, and shows the chapter card",
		GameState.data.flags.get("ch01.year1_done", false)
		and main.field_command.objective().text.is_empty()
		and SceneRouter.current_mode == "chapter1_end"
		and main._has_label(main.root_box, "第1章 終わり")
		and main._has_label(main.root_box, "三人の学院生活は、まだ始まったばかり。"))
	await _shot("chapter_card")
	var saved = SaveManager.core.load_game("save_auto")
	_check("year-end completion is autosaved without exam XP",
		saved != null and saved.flags.get("ch01.year1_done", false)
		and int(GameState.data.party[0].exp) == 0)

func _teacher_action_rules() -> void:
	var actor := {"id": "test.student", "hp": 50, "max_hp": 50, "mp": 10, "max_mp": 10, "attack": 10,
		"defense": 5, "mdef": 5, "speed": 10, "level": 1, "spells": [], "is_enemy": false}
	var teacher: Dictionary = DataDB.get_record("enemy.teacher_mira").duplicate(true)
	teacher.hp = 100
	teacher.max_hp = 100
	teacher.is_enemy = true
	# Slice 452: a teacher's second turn comes only from the half-HP rule (the old
	# even-round guarantee was dropped then); slice 472 updates the expectations.
	var no_action := Battle349.new()
	no_action.setup([actor], [teacher], 3491, {"type": "enemy_hp_ratio", "ratio": 0.2})
	no_action.enemies[0].hp = 51
	no_action.teacher_extra_action_chance_override = 1.0
	no_action.start_round()
	_check("Mira has no bonus turn above half HP", no_action.turn_order.count("enemy.teacher_mira") == 1)
	var always := Battle349.new()
	always.setup([actor], [teacher], 3492, {"type": "enemy_hp_ratio", "ratio": 0.2})
	always.enemies[0].hp = 50
	always.teacher_extra_action_chance_override = 1.0
	always.start_round()
	_check("at half HP the fixed 100% chance adds one action", always.turn_order.count("enemy.teacher_mira") == 2)
	var never := Battle349.new()
	never.setup([actor], [teacher], 3493, {"type": "enemy_hp_ratio", "ratio": 0.2})
	never.enemies[0].hp = 50
	never.teacher_extra_action_chance_override = 0.0
	never.start_round()
	_check("at half HP the fixed 0% chance adds none", never.turn_order.count("enemy.teacher_mira") == 1)

func _wait_for_exam_battle() -> bool:
	for _i in range(200):
		if main.battle_year_end_exam and is_instance_valid(main.battle_stage): return true
		if is_instance_valid(main.dialogue_body): _tap_dialogue()
		await _wait(0.02)
	return false

func _choose_exam() -> void:
	for button in main.dialogue_box.find_children("*", "Button", true, false):
		if button.text == "試験を受ける":
			button.pressed.emit()
			return
	_check("exam confirmation option exists", false)

func _wait_for_dialogue(text: String) -> bool:
	for _i in range(500):
		if main.dialogue_box != null and main.dialogue_full_text.contains(text): return true
		if is_instance_valid(main.dialogue_body): _tap_dialogue()
		await _wait(0.02)
	return false

func _drain_event() -> void:
	for _i in range(1000):
		if not main.runner.active: return
		if is_instance_valid(main.dialogue_body): _tap_dialogue()
		await _wait(0.02)
	_check("exam story event completes", not main.runner.active)

func _tap_dialogue() -> void:
	if not is_instance_valid(main.dialogue_body): return
	main.dialogue_visible_chars = main.dialogue_full_text.length()
	main.dialogue_body.text = main.dialogue_full_text
	main._dialogue_tap()

# What each of the three has learned by the year-end exam (the class events; the hero also took Ice).
const EXAM_SPELLS := [
	["spell.fire_1", "spell.heal", "spell.ice_needle"],
	["spell.fire_1", "spell.heal", "spell.wind_bird", "spell.heal_circle", "spell.multi_boost", "spell.boost", "spell.protect"],
	["spell.fire_1", "spell.heal", "spell.ice_needle", "spell.slow", "spell.power_down", "spell.armor_break", "spell.thunder"]
]

# The three as the game grows them, wearing the middle staff and robe the shop sells
# from term 2 (the loadout the balance pass in sim_slice453 is tuned against; no
# accessory, no items used).
func _exam_party(hero_level: int) -> Array:
	GameState.new_game(["アリス", "ベン", "クロエ"])
	GameState.raise_hero(hero_level)
	GameState.raise_companions(10)
	var party: Array = []
	for i in range(3):
		var member: Dictionary = GameState.data.party[i].duplicate(true)
		member.spells = EXAM_SPELLS[i].duplicate()
		member.equipment = {"staff": "equip.staff_middle", "robe": "equip.robe_middle", "accessory": ""}
		member.is_enemy = false
		party.append(member)
	return party

func _simulate_exam(hero_level: int) -> float:
	var wins := 0
	var sample_turns := 0
	var sample_hp := 0
	var sample_enemy_actions := 0
	var sample_party_hp := []
	var base := _exam_party(hero_level)
	for trial in range(TRIALS):
		var party: Array = base.duplicate(true)
		var teacher: Dictionary = DataDB.get_record("enemy.teacher_mira").duplicate(true)
		teacher.max_hp = teacher.hp
		teacher.is_enemy = true
		teacher.book = main._spell_records(teacher.spells)
		var core := Battle349.new()
		core.setup(party, [teacher], 349000 + trial, {"type": "enemy_hp_ratio", "ratio": 0.2})
		if trial == 0: print("Simulation Mira: ", core.enemies[0].smart, " ", core.enemies[0].spells, " book=", core.enemies[0].book, " cmd=", core.enemy_command(core.enemies[0]))
		var outcome := ""
		var turns := 0
		var enemy_turns := 0
		var enemy_damage := 0
		var sim_flags := {}
		for _turn in range(120):
			var id := core.next_actor_id()
			if id.is_empty():
				core.start_round()
				continue
			turns += 1
			if id == "enemy.teacher_mira": enemy_turns += 1
			var command: Dictionary = _sim_command(core, id, sim_flags) if id.begins_with("student.") else {}
			for event in core.act(id, command):
				if str(event.get("actor_id", "")) == "enemy.teacher_mira" and event.type == "damage": enemy_damage += int(event.amount)
				if event.type == "victory": outcome = "pass"
				elif event.type == "defeat_party": outcome = "wipe"
			if not outcome.is_empty(): break
		if outcome == "pass": wins += 1
		if trial == 0:
			sample_turns = turns
			sample_enemy_actions = enemy_turns
			print("Simulation Mira damage: ", enemy_damage, " attacks, hp=%s" % [core.party.map(func(p): return p.hp)])
			sample_hp = core.enemies[0].hp
			sample_party_hp = core.party.map(func(p): return p.hp)
	if TRIALS > 0: print("Simulation sample: %d actions, %d Mira turns, Mira HP %d, party HP %s" % [sample_turns, sample_enemy_actions, sample_hp, sample_party_hp])
	return float(wins) / TRIALS

func _sim_command(core: Battle349, actor_id: String, flags: Dictionary) -> Dictionary:
	var actor: Dictionary = core._find(actor_id)
	var teacher: Dictionary = core.enemies[0]
	# Hurt: below 45%, or one more of Mira's spells would fell them (a player sees this after the first hit).
	var fire: Dictionary = spell_records["spell.fire_2"]
	var blow := float(fire.power) + floorf((float(teacher.magic) - float(fire.magic_base)) * float(fire.magic_coef))
	var hurt: Array = core.party.filter(func(p): return p.hp > 0 and p.hp < p.max_hp and (float(p.hp) / p.max_hp < 0.45 or p.hp <= blow - Battle349.stat_of(p, "mdef")))
	if actor.spells.has("spell.heal_circle") and hurt.size() >= 2 and actor.mp >= int(spell_records["spell.heal_circle"].mp_cost):
		return Battle349.spell_command(spell_records["spell.heal_circle"])
	if actor.spells.has("spell.heal") and actor.mp >= int(spell_records["spell.heal"].mp_cost) and not hurt.is_empty():
		hurt.sort_custom(func(a, b): return float(a.hp) / a.max_hp < float(b.hp) / b.max_hp)
		var heal: Dictionary = Battle349.spell_command(spell_records["spell.heal"])
		heal.target_id = str(hurt[0].id)
		return heal
	# Slice 472: the old mod_up/mod_down fields are gone (the stage system replaced
	# them in slice 452); the standard strategy is tracked with per-fight flags,
	# like sim_slice453: lower the teacher's magic defence up to twice, boost once.
	if actor.spells.has("spell.power_down") and not flags.get("downed", false) and actor.mp >= int(spell_records["spell.power_down"].mp_cost):
		flags["downed"] = true
		var pdown: Dictionary = Battle349.spell_command(spell_records["spell.power_down"])
		pdown.target_id = str(teacher.id)
		return pdown
	if actor.spells.has("spell.armor_break") and int(flags.get("breaks", 0)) < 2 and actor.mp >= int(spell_records["spell.armor_break"].mp_cost):
		flags["breaks"] = int(flags.get("breaks", 0)) + 1
		var down: Dictionary = Battle349.spell_command(spell_records["spell.armor_break"])
		down.target_id = str(teacher.id)
		return down
	if actor.spells.has("spell.multi_boost") and not flags.get("boosted", false) and actor.mp >= int(spell_records["spell.multi_boost"].mp_cost):
		flags["boosted"] = true
		return Battle349.spell_command(spell_records["spell.multi_boost"])
	var best := {"type": "attack", "target_id": str(teacher.id), "power": int(actor.attack), "element": "physical"}
	var best_value := (float(actor.attack) - Battle349.stat_of(teacher, "defense")) * Battle349.PARTY_ATTACK_SCALE
	for id in actor.spells:
		if not spell_records.has(id): continue
		var spell: Dictionary = spell_records[id]
		if spell.element in ["heal", "buff", "buff_attack", "debuff"] or actor.mp < int(spell.mp_cost): continue
		var value := float(spell.power) + floorf((Battle349.stat_of(actor, "magic") - float(spell.get("magic_base", 0))) * float(spell.get("magic_coef", 0.0))) - Battle349.stat_of(teacher, "mdef")
		if value > best_value:
			best_value = value
			best = Battle349.spell_command(spell)
			best.target_id = str(teacher.id)
	return best

func _shot(label: String) -> void:
	if shot_dir.is_empty(): return
	DirAccess.make_dir_recursive_absolute(shot_dir)
	await RenderingServer.frame_post_draw
	var path := shot_dir.path_join("%s.png" % label)
	_check("screenshot %s" % label, get_viewport().get_texture().get_image().save_png(path) == OK)
