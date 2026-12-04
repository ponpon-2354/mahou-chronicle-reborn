extends "res://tests/drive_slice326.gd"
# Slice 3.46: the base of the second term. The hero goes alone from the report of the exam, takes two more classes
# before the tournament, and equipment with real effects (staves, robes, accessories).
#   xvfb-run godot --path godot res://tests/drive_slice346.tscn [-- --shots=/some/existing/dir]
const Gear = preload("res://scripts/core/gear.gd")
const Battle346 = preload("res://scripts/core/battle_core.gd")

const GOAL_TAKE := "大会に向けて、呪文を2つ受講しよう"
const GOAL_WAIT := "寮で休んで、大会の日を迎えよう"
const PASSED := {"ch01.tour_done": true, "ch01.lesson_done": true, "ch01.lesson2_done": true, "ch01.practical_briefed": true,
	"ch01.cave_done": true, "ch01.cave_return_talked": true, "ch01.free_started": true, "ch01.exam_announced": true,
	"ch01.exam.passed": true, "ch01.forest_resolved": true}

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	Engine.time_scale = 3.0
	await _solo_after_report()
	await _scenes_together()
	await _term2_classes()
	_shop_rules()
	_saves()
	await _shop_and_equip()
	_battle_numbers()
	_accessories()
	await _accessories_on_screen()
	print("Slice 3.46 drive done: ", failures, " failure(s)")
	get_tree().quit(1 if failures > 0 else 0)

func _goal() -> String:
	return str(main.field_command.objective().text)

func _term2(extra := {}) -> Dictionary:
	return PASSED.merged({"ch01.report_done": true, "ch01.term_rested": true, "ch01.term1_done": true, "ch01.second_term": true}).merged(extra, true)

func _solo_after_report() -> void:
	_party_of_three(PASSED)
	await _field("cls_01", Vector2i(7, 11))
	_counts("before the report", 3)
	main.runner.run("report")
	await _play("report")
	await _wait(0.6)
	var walk: Button = _button(main, "学院を歩く")
	_check("report: done, the chapter card is shown", GameState.data.flags.get("ch01.report_done", false) and walk != null)
	if walk != null: walk.pressed.emit()
	await _wait(0.6)
	_counts("after the report", 1)
	main._start_battle(["enemy.moss_slime"], {})
	await _wait(0.6)
	_check("after the report: the hero fights alone", main.battle_core.party.size() == 1 and main.battle_party_nodes.size() == 1)
	_party_of_three(_term2({"ch01.tournament_done": true}))
	await _field("out_front")
	_counts("tournament over (slice 3.49): the hero alone", 1)

# The assembly and the departure keep their look: the companions are there, and gone again afterwards.
func _scenes_together() -> void:
	for c in [["term_end", "hall_main", Vector2i(15, 15), PASSED.merged({"ch01.report_done": true, "ch01.term_rested": true})],
			["departure", "out_port", Vector2i(20, 12), PASSED.merged({"ch01.report_done": true, "ch01.term_rested": true, "ch01.term1_done": true})]]:
		_party_of_three(c[3])
		await _field(c[1], c[2])
		_counts("%s: before the scene" % c[0], 1)
		var seen: Array = []
		var watch := func(_speaker, _text):
			seen.append(main.field_map.followers.filter(func(s): return s.visible).size())
		main.runner.say.connect(watch)
		main.runner.run(c[0])
		await _wait(0.4)
		await _shot("scene_" + c[0])
		await _play(c[0])
		main.runner.say.disconnect(watch)
		await _wait(0.6)
		# while the ship flies away (one line) all three are aboard and out of sight, as before (slice 3.44)
		var hidden := 1 if c[0] == "departure" else 0
		_check("%s: both companions walk along in the scene %s" % [c[0], seen], not seen.is_empty() and seen.count(2) == seen.size() - hidden)
		_counts("%s: after the scene" % c[0], 1)
	main.runner.run("term_end")
	main.runner.cancel()
	_check("a cancelled scene leaves the hero alone", not GameState.data.is_present(1))

func _term2_classes() -> void:
	# eight classes taken in the first term: the first term is full, the second has its own two places
	var first := _term2()
	for id in OLD: first["ch01.elective_" + id] = true
	var known: Array = BASE + ["spell.aqua", "spell.wind_bird", "spell.shield", "spell.soften", "spell.mana_share", "spell.foresight", "spell.mirage"]
	await _prepare(first, "m1_west")
	GameState.data.party[0].spells = known.duplicate()
	_check("second term: the goal is two classes (%s)" % _goal(), _goal() == GOAL_TAKE)
	_check("second term: the teachers are on classroom duty", not _in_lab("npc.t02") and not _in_lab("npc.t18"))
	await _enter_room("element")
	_check("second term: only spells not learned are offered %s, two places" % [_choices()], _offers(["spell.ice_needle", "spell.thunder"]) and _prompt().contains("残り2"))
	await _shot("term2_list")
	# an old class flag does not close its spell in the second term (the craft class taught Power Up before 3.27)
	_check("second term: Boost is offered to a save with the old craft flag", Electives.available("craft", GameState.data.flags, known) == ["spell.boost"])
	await _take("spell.ice_needle")
	var said: Array = []
	var watch := func(_speaker, text): said.append(text)
	main.runner.say.connect(watch)
	await _play("term2_ice")
	main.runner.say.disconnect(watch)
	await _wait(0.5)
	_check("second term: the count line speaks of two", said.any(func(t): return t.contains("後期の選択授業 1/2")))
	_check("second term: one of two, not ready, the first term's count unchanged", GameState.data.party[0].spells.has("spell.ice_needle")
		and Electives.taken(GameState.data.flags) == 1 and Electives.count(GameState.data.flags) == 8 and not GameState.data.flags.get("ch01.term2_ready", false) and _goal() == GOAL_TAKE)
	await _prepare_keep("m1_west")
	await _enter_room("element")
	_check("second term: one place left %s" % [_choices()], _offers(["spell.thunder"]) and _prompt().contains("残り1"))
	await _take("spell.thunder")
	await _play("term2_thunder")
	await _wait(0.5)
	_check("second term: two classes set the flag and the goal (%s)" % _goal(), GameState.data.flags.get("ch01.term2_ready", false) and _goal() == GOAL_WAIT)
	var saved = SaveManager.core.load_game("save_auto")
	_check("second term: autosaved with both classes", saved != null and saved.flags.get("ch01.term2_class1", false) and saved.flags.get("ch01.term2_class2", false))
	_check("second term: no third class, the teachers are back", _due(GameState.data.flags, "cls_04") == "" and _due(GameState.data.flags, "cls_01") == "" and _in_lab("npc.t02"))

# Another visit with the same save.
func _prepare_keep(area: String) -> void:
	main.runner.cancel()
	main.elective_declined = ""; main.elective_attended = ""
	main._clear(); main._setup_field_map(area, Vector2i(7, 2))
	await _wait(0.4)

func _shop_rules() -> void:
	_party_of_three(_before())
	_check("shop: no equipment in the first term", Gear.stock(GameState.data).is_empty())
	_party_of_three(_term2())
	var stock: Array = Gear.stock(GameState.data).map(func(r): return [r.name, int(r.price)])
	_check("shop: second term of year 1 %s" % [stock], stock == [["中級魔杖", 400], ["中級魔導の衣", 350]])
	var table: Array = Gear.table()
	_check("data: 7 staves, 7 robes, 5 accessories with the effects of the spec",
		table.filter(func(r): return r.kind == "staff").map(func(r): return int(r.effect.magic)) == [0, 2, 4, 7, 10, 14, 18]
		and table.filter(func(r): return r.kind == "robe").map(func(r): return [int(r.effect.defense), int(r.effect.mdef)]) == [0, 2, 4, 6, 9, 12, 16].map(func(v): return [v, v])
		and table.filter(func(r): return r.kind == "accessory").map(func(r): return int(r.price)) == [800, 1200, 1500, 2500, 5000])
	_check("data: the item index knows the equipment, and none of it can be sold", DataDB.get_record("equip.staff_middle").name == "中級魔杖"
		and not GameState.data.inventory.has("equip.staff_middle"))
	GameState.data.gold = 9999
	_check("buy: not before its time, never the student things", not Gear.buy(GameState.data, "equip.necklace_magic") and not Gear.buy(GameState.data, "equip.staff_student") and GameState.data.gold == 9999)
	var bought: Array = [0, 1, 2, 3].map(func(_i): return Gear.buy(GameState.data, "equip.staff_middle"))
	_check("buy: up to three of a kind %s" % [bought], bought == [true, true, true, false] and GameState.data.gold == 9999 - 1200)
	GameState.data.gold = 349
	_check("buy: refused without the money", not Gear.buy(GameState.data, "equip.robe_middle") and GameState.data.gold == 349)

func _saves() -> void:
	_party_of_three(_term2())
	_check("new game: student staff and robe, no accessory", GameState.data.party.all(func(m): return m.equipment == {"staff": "equip.staff_student", "robe": "equip.robe_student", "accessory": ""}))
	GameState.data.gear = {"equip.staff_middle": 1}
	Gear.equip(GameState.data, 0, "staff", "equip.staff_middle")
	SaveManager.save_slot("save_manual_3")
	var loaded = SaveManager.core.load_game("save_manual_3")
	_check("save: owned and worn equipment come back", loaded != null and Gear.owned(loaded, "equip.staff_middle") == 1 and Gear.worn(loaded.party[0], "staff") == "equip.staff_middle")
	var old: Dictionary = GameState.data.to_dict()
	old.erase("gear")
	for m in old.party: m.erase("equipment")
	var state = load("res://scripts/core/game_state.gd").new()
	_check("old save: loads with the student staff and robe", state.from_dict(JSON.parse_string(JSON.stringify(old))) and state.gear.is_empty()
		and state.party.all(func(m): return m.equipment == {"staff": "equip.staff_student", "robe": "equip.robe_student", "accessory": ""}))

func _shop_and_equip() -> void:
	_party_of_three(_term2())
	GameState.data.gold = 1000
	await _field("an2_shop", Vector2i(31, 17))
	main.facility.show_buy_list()
	await _wait(0.3)
	var names: Array = main.dialogue_box.find_children("*", "Button", true, false).map(func(b): return b.text)
	_check("shop screen: the two pieces, no accessory %s" % [names], names.any(func(t): return t.begins_with("中級魔杖  400G")) and names.any(func(t): return t.begins_with("中級魔導の衣  350G"))
		and not names.any(func(t): return t.contains("首飾り") or t.contains("魔術師")))
	await _shot("shop")
	for prefix in ["中級魔杖", "中級魔導の衣"]:
		var b: Button = main.dialogue_box.find_children("*", "Button", true, false).filter(func(x): return x.text.begins_with(prefix) and not x.is_queued_for_deletion())[0]
		b.pressed.emit()
		await _wait(0.3)
	_check("shop screen: both bought for 750G", GameState.data.gold == 250 and Gear.owned(GameState.data, "equip.staff_middle") == 1 and Gear.owned(GameState.data, "equip.robe_middle") == 1)
	main.facility.close()
	main.show_menu()
	main.field_command.show_equipment()
	await _wait(0.3)
	for step in [["アリスの そうびを かえる"], ["武器：学生の杖"], ["中級魔杖　魔力+2"], ["防具：学生のローブ"], ["中級魔導の衣　防御・魔法防御+2"]]:
		var b: Button = _button(main.dialogue_box, step[0])
		_check("equip screen: %s" % step[0], b != null)
		if b == null: break
		b.pressed.emit()
		await _wait(0.3)
	var hero: Dictionary = GameState.data.party[0]
	_check("equip screen: the hero wears both", Gear.worn(hero, "staff") == "equip.staff_middle" and Gear.worn(hero, "robe") == "equip.robe_middle")
	await _shot("equipped")
	_check("equip: a piece someone wears is not offered to another", not Gear.choices(GameState.data, 1, "staff").has("equip.staff_middle") and not Gear.equip(GameState.data, 1, "staff", "equip.staff_middle"))
	_check("equip: back to the student staff", Gear.equip(GameState.data, 0, "staff", "equip.staff_student") and Gear.spare(GameState.data, "equip.staff_middle") == 1)
	main.field_command.close()
	await _wait(0.3)

# One mage against one dummy, with a fixed seed.
func _duel(gear: Dictionary = {}, enemy: Dictionary = {}, seed_value := 7):
	var mage := {"id": "a", "name": "a", "level": 1, "hp": 100, "max_hp": 100, "mp": 40, "max_mp": 40, "attack": 12, "defense": 4, "mdef": 4, "speed": 99, "magic": 10, "equipment": gear}
	var dummy := {"id": "e", "name": "e", "hp": 200, "mp": 0, "attack": 30, "defense": 2, "mdef": 2, "speed": 1, "is_enemy": true}.merged(enemy, true)
	var core = Battle346.new()
	core.setup([mage], [dummy], seed_value)
	return core

func _cast(core, id: String, target := "e") -> Array:
	var command: Dictionary = Battle346.spell_command(DataDB.get_record(id))
	command.target_id = target
	return core.act("a", command)

func _battle_numbers() -> void:
	var plain: int = _cast(_duel(), "spell.fire_1")[0].amount
	var staffed: int = _cast(_duel({"staff": "equip.staff_sage"}), "spell.fire_1")[0].amount
	var middle: int = _cast(_duel({"staff": "equip.staff_middle"}), "spell.fire_1")[0].amount
	_check("staff: spell damage %d, with the middle staff %d, the sage staff %d" % [plain, middle, staffed], middle == plain + 1 and staffed == plain + 12)
	var healed: Array = []
	for gear in [{}, {"staff": "equip.staff_sage"}]:
		var core = _duel(gear)
		core.party[0].hp = 1
		healed.append(int(_cast(core, "spell.heal", "a")[0].amount))
	_check("staff: healing grows by 18 with the sage staff %s" % [healed], healed[1] == healed[0] + 18)
	for element in ["physical", "fire"]:
		var taken: Array = []
		for gear in [{}, {"robe": "equip.robe_middle"}]:
			var core = _duel(gear, {} if element == "physical" else {"spells": ["x"], "mp": 3})
			taken.append(int(core.act("e", {})[0].amount))
		_check("robe: %s damage taken %s (2 less)" % [element, taken], taken[1] == taken[0] - 2)

func _accessories() -> void:
	var neck := {"accessory": "equip.necklace_magic"}
	_check("necklace: two thirds rounded up", [3, 4, 5, 6, 8, 9].map(func(c): return Gear.mp_cost({"equipment": neck}, c)) == [2, 3, 4, 4, 6, 6]
		and Gear.mp_cost({}, 8) == 8)
	var core = _duel(neck)
	_cast(core, "spell.fire_1")
	_check("necklace: Fire takes 2 MP in battle", int(core.party[0].mp) == 38)
	core.party[0].mp = 2
	_check("necklace: castable with the reduced MP", _cast(core, "spell.fire_1")[0].type == "damage" and int(core.party[0].mp) == 0)

	core = _duel({"accessory": "equip.necklace_silver"})
	core.party[0].hp = 50; core.party[0].mp = 35
	core.finish(); core.finish()
	_check("silver necklace: +10 HP and MP once, MP capped (%d/%d)" % [core.party[0].hp, core.party[0].mp], int(core.party[0].hp) == 60 and int(core.party[0].mp) == 40)
	core = _duel({"accessory": "equip.necklace_silver"})
	core.party[0].hp = 0
	core.finish()
	_check("silver necklace: nothing for someone who has fallen", int(core.party[0].hp) == 0)

	for id in ["equip.ring_magic", "equip.ring_silver", "equip.bracelet_sage"]:
		var twice := 0
		for seed_value in range(2000):
			core = _duel({"accessory": id}, {}, seed_value * 7919 + 1)
			if _cast(core, "spell.fire_1").any(func(e): return e.type == "double"): twice += 1
		var want: float = Gear.record(id).effect.double_chance
		_check("%s: casts twice %.3f of the time (%.2f)" % [id, twice / 2000.0, want], absf(twice / 2000.0 - want) < 0.04)

	var ring := {"accessory": "equip.ring_magic"}
	for chance in [1.0, 0.0]:
		core = _duel(ring)
		core.double_chance_override = chance
		var events: Array = _cast(core, "spell.fire_1")
		var hits: Array = events.filter(func(e): return e.type == "damage")
		_check("double cast fixed at %d: %d hit(s), MP paid once" % [int(chance), hits.size()], hits.size() == (2 if chance == 1.0 else 1) and int(core.party[0].mp) == 37)
	core = _duel(ring); core.double_chance_override = 1.0; core.party[0].hp = 1
	var heals: Array = _cast(core, "spell.heal", "a").filter(func(e): return e.type == "heal")
	_check("double cast: healing twice", heals.size() == 2)
	core = _duel(ring); core.double_chance_override = 1.0
	var buffs: Array = _cast(core, "spell.shield", "a").filter(func(e): return e.type == "buff")
	_check("double cast: a buff is cast twice, and does not stack", buffs.size() == 2 and buffs[0].changed and not buffs[1].changed and int(Battle346.stat_of(core.party[0], "defense")) == 7)
	core = _duel(ring, {"hp": 1}); core.double_chance_override = 1.0
	var events: Array = _cast(core, "spell.fire_1")
	_check("double cast: nothing more once the foes are down, never at one's own side", events.map(func(e): return e.type) == ["damage", "defeat", "victory"] and int(core.party[0].hp) == 100)
	core = Battle346.new()
	core.setup([_duel(ring).party[0]], [{"id": "e", "hp": 1, "speed": 1, "is_enemy": true}, {"id": "f", "hp": 100, "speed": 1, "is_enemy": true}], 3)
	core.double_chance_override = 1.0
	var targets: Array = _cast(core, "spell.fire_1").filter(func(e): return e.type == "damage").map(func(e): return e.target_id)
	_check("double cast: the second goes to the next foe %s" % [targets], targets == ["e", "f"])
	core = _duel({}, {"spells": ["x"], "mp": 3, "equipment": ring}); core.double_chance_override = 1.0
	_check("double cast: enemies never do", core.act("e", {}).filter(func(e): return e.type == "damage").size() == 1)

func _accessories_on_screen() -> void:
	_party_of_three(_term2())
	var hero: Dictionary = GameState.data.party[0]
	GameState.data.gear = {"equip.necklace_magic": 1, "equip.necklace_silver": 1, "equip.ring_magic": 1}
	Gear.equip(GameState.data, 0, "accessory", "equip.necklace_magic")
	hero.hp = 5; hero.mp = 20; hero.spells = ["spell.fire_1", "spell.heal"]
	await _field("out_front")
	main.field_command._cast(0, "spell.heal", 0)
	_check("necklace on the field: Heal takes 3 MP", int(hero.mp) == 17)
	for c in main.system_layer.get_children():
		if c is AcceptDialog: c.queue_free()
	main.field_command.close()
	await _field("cave")
	main._start_battle(["enemy.elder_treant"], {})
	await _wait(0.8)
	main._show_spell_menu()
	await _wait(0.2)
	_check("necklace: the battle list shows the reduced cost", _button(main.mode_layer, "ファイア MP2") != null)

	# a double cast through the screen: the line, and the HP in step with the two blows
	Gear.equip(GameState.data, 0, "accessory", "equip.ring_magic")
	main.battle_core.party[0].equipment = hero.equipment.duplicate()
	main.battle_core.double_chance_override = 1.0
	var foe: Dictionary = main.battle_core.enemies[0]
	foe.hp = 500
	var command: Dictionary = Battle346.spell_command(DataDB.get_record("spell.fire_1"))
	command.target_id = str(foe.id)
	main._submit_battle_command(command)
	var shown: Array = []
	var lines: Array = []
	for i in range(80):
		await _wait(0.1)
		var hp: int = main._shown_hp(foe)
		if shown.is_empty() or shown[-1] != hp: shown.append(hp)
		var line: String = main.battle_message_label.text
		if not lines.has(line): lines.append(line)
		if main.battle_round_events.is_empty(): break
	_check("double cast on screen: the HP falls in two steps %s" % [shown], shown.size() == 3 and shown[0] == 500)
	_check("double cast on screen: it is told", lines.has("じゅもんが もういちど はつどうした！"))

	# the end of a battle: the silver necklace restores, and the save keeps it
	Gear.equip(GameState.data, 0, "accessory", "equip.necklace_silver")
	await _field("cave")
	hero.hp = 5; hero.mp = 5
	main._start_battle(["enemy.moss_slime"], {})
	await _wait(0.8)
	main.battle_core.enemies[0].hp = 0
	var before := [int(main.battle_core.party[0].hp), int(main.battle_core.party[0].mp)]
	main.battle_win = true
	main._finish_battle_action()
	await _wait(0.3)
	var gained: Array = [int(main.battle_core.party[0].hp) - before[0], int(main.battle_core.party[0].mp) - before[1]]
	_check("silver necklace: restored when the battle is won %s" % [gained], gained[0] >= 10 and gained[1] >= 10)
