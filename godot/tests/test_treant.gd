extends SceneTree
# Slice 4.32 / 4.37: the elder treant's battle spec (Chiba). It calls one root sprite every
# third round, at most two, flanking it; it heals with Earth Power (大地のちから, ~60 HP) at
# most twice, below 50% HP and then below 20%; its single blow deals 20-25 and its group
# attack Leaf Dance (葉の舞) about 17 against a level-10 hero's defence; below 70% HP the
# Forest Blessing (森の恵み) wakes: rain halves fire spells and water / ice / thunder cost 1 less.
const BattleCoreScript = preload("res://scripts/core/battle_core.gd")
var failures := 0

func _initialize() -> void:
	_run()

func _check(label: String, passed: bool) -> void:
	print(("PASS: " if passed else "FAIL: ") + label)
	if not passed: failures += 1

func _record(path: String, id: String) -> Dictionary:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	var lists: Array = []
	if parsed is Array: lists.append(parsed)
	if parsed is Dictionary:
		for key in parsed:
			if parsed[key] is Array: lists.append(parsed[key])
	for list in lists:
		for rec in list:
			if rec is Dictionary and str(rec.get("id", "")) == id: return rec
	return {}

func _treant() -> Dictionary:
	var treant := _record("res://data/enemies/ch01.json", "enemy.elder_treant")
	treant["max_hp"] = int(treant.hp)
	treant["is_enemy"] = true
	treant["book"] = [_record("res://data/spells/basics.json", "spell.earth_power"), _record("res://data/spells/basics.json", "spell.wind_bird")]
	treant["summon_record"] = _record("res://data/enemies/ch01.json", "enemy.root_sprite")
	return treant

func _run() -> void:
	_scenario_summons_and_heals()
	_scenario_damage_numbers()
	_scenario_forest_blessing()
	print("DONE failures=", failures)
	quit(failures)

# Summons on rounds 3 and 6, flanking; Earth Power twice only, at the two thresholds.
func _scenario_summons_and_heals() -> void:
	var party: Array = []
	for i in range(3):
		party.append({"id": "hero%d" % i, "name": "H%d" % i, "hp": 500, "max_hp": 500, "mp": 50, "max_mp": 50, "attack": 10, "defense": 30, "mdef": 30, "speed": 9, "is_enemy": false, "spells": [], "stages": {}})
	var core = BattleCoreScript.new()
	core.setup(party, [_treant()], 12345, {"type": "trek", "no_escape": true})
	var wind_casts := 0
	var heal_events := 0
	var heal_amounts: Array = []
	var summons_by_round := {}
	for round_no in range(2, 10):
		var opening: Array = core.start_round()
		summons_by_round[round_no] = opening.size()
		if round_no == 4:
			core.enemies[1 if core.enemies.size() > 1 else 0].hp = 100 # 33%: the first Earth Power
		if round_no == 5 or round_no == 7:
			core.enemies[1 if core.enemies.size() > 1 else 0].hp = 50 # 17%: the second, and no third
		var guard := 0
		while guard < 40:
			guard += 1
			var actor_id: String = core.next_actor_id()
			if actor_id == "": break
			var actor: Dictionary = core._find(actor_id)
			var events: Array = core.act(actor_id, {"type": "defend"} if not bool(actor.get("is_enemy", false)) else {})
			for e in events:
				if str(e.get("spell_id", "")) == "spell.wind_bird": wind_casts += 1
				if e.get("type", "") == "heal" and str(e.get("actor_id", "")) == "enemy.elder_treant":
					heal_events += 1
					heal_amounts.append(int(e.get("amount", 0)))
					_check("the heal is Earth Power", str(e.get("spell_id", "")) == "spell.earth_power")
		if round_no == 3:
			_check("round 3 calls one spirit", summons_by_round[3] == 1 and core.enemies.size() == 2)
			_check("the spirit stands on the treant's left", str(core.enemies[0].get("kind", "")) == "enemy.root_sprite" and str(core.enemies[1].id) == "enemy.elder_treant")
		if round_no == 6:
			_check("round 6 calls the second spirit", summons_by_round[6] == 1 and core.enemies.size() == 3)
			_check("the spirits flank the treant", str(core.enemies[0].get("kind", "")) == "enemy.root_sprite" and str(core.enemies[2].get("kind", "")) == "enemy.root_sprite" and str(core.enemies[1].id) == "enemy.elder_treant")
		if round_no == 9:
			_check("no third spirit is called", summons_by_round[9] == 0 and core.enemies.size() == 3)
	_check("the treant healed exactly twice", heal_events == 2)
	_check("Earth Power heals about 60", heal_amounts.size() == 2 and heal_amounts.all(func(a): return a >= 55 and a <= 65))
	_check("the treant casts Wind", wind_casts >= 1)

# Against a level-10 hero (defence 7): single blows 20-25, Leaf Dance 16-18 on everyone.
func _scenario_damage_numbers() -> void:
	var hero := {"id": "hero0", "name": "H0", "hp": 10000, "max_hp": 10000, "mp": 50, "max_mp": 50, "attack": 10, "defense": 7, "mdef": 9, "speed": 9, "is_enemy": false, "spells": [], "stages": {}}
	var core = BattleCoreScript.new()
	core.setup([hero], [_treant()], 777, {"type": "trek", "no_escape": true})
	var singles: Array = []
	var dances: Array = []
	for round_no in range(1, 16):
		if round_no > 1: core.start_round()
		var guard := 0
		while guard < 40:
			guard += 1
			var actor_id: String = core.next_actor_id()
			if actor_id == "": break
			var events: Array = core.act(actor_id, {"type": "attack", "target_id": "enemy.elder_treant", "power": 0} if not bool(core._find(actor_id).get("is_enemy", false)) else {})
			for e in events:
				if e.get("type", "") == "damage" and str(e.get("actor_id", "")) == "enemy.elder_treant" and str(e.get("action", "")) == "attack":
					if str(e.get("move", "")) == "葉の舞": dances.append(int(e.get("amount", 0)))
					elif str(e.get("move", "")) == "": singles.append(int(e.get("amount", 0)))
	_check("single blows were seen", singles.size() >= 3)
	_check("single blows deal 20-25", singles.all(func(a): return a >= 20 and a <= 25))
	_check("Leaf Dance was seen", dances.size() >= 2)
	_check("Leaf Dance deals about 17", dances.all(func(a): return a >= 16 and a <= 18))

# Below 70% HP the blessing wakes: rain, fire halved, water costs 1 MP less.
func _scenario_forest_blessing() -> void:
	var hero := {"id": "hero0", "name": "H0", "hp": 500, "max_hp": 500, "mp": 50, "max_mp": 50, "attack": 10, "defense": 30, "mdef": 30, "speed": 9, "magic": 19, "is_enemy": false, "spells": [], "stages": {}}
	var core = BattleCoreScript.new()
	core.setup([hero], [_treant()], 42, {"type": "trek", "no_escape": true})
	var fire_cmd := BattleCoreScript.spell_command(_record("res://data/spells/basics.json", "spell.fire_1"))
	fire_cmd["target_id"] = "enemy.elder_treant"
	var aqua_cmd := BattleCoreScript.spell_command(_record("res://data/spells/basics.json", "spell.aqua"))
	aqua_cmd["target_id"] = "enemy.elder_treant"
	var plan := [{"type": "attack", "target_id": "enemy.elder_treant", "power": 260}, fire_cmd, aqua_cmd]
	var blessing_seen := false
	var fire_damage := -1
	for step in range(3):
		if step > 0: core.start_round()
		var guard := 0
		while guard < 40:
			guard += 1
			var actor_id: String = core.next_actor_id()
			if actor_id == "": break
			var is_hero := not bool(core._find(actor_id).get("is_enemy", false))
			var events: Array = core.act(actor_id, plan[step] if is_hero else {})
			for e in events:
				if e.get("type", "") == "forest_blessing": blessing_seen = true
				if step == 1 and e.get("type", "") == "damage" and str(e.get("actor_id", "")) == "hero0": fire_damage = int(e.get("amount", -1))
		if step == 0:
			_check("the blessing wakes below 70% HP", blessing_seen and core.rain)
	_check("fire is halved in the rain (15 -> 7)", fire_damage == 7)
	var hero_now: Dictionary = core._find("hero0")
	_check("aqua cost 2 in the rain (3 - 1)", int(hero_now.mp) == 45)
	_check("wind keeps its cost in the rain", core.effective_spell_cost(hero_now, 3, "wind") == 3)
	_check("thunder costs 1 less in the rain", core.effective_spell_cost(hero_now, 5, "thunder") == 4)
