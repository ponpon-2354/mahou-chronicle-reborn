extends SceneTree
# Slice 4.32: the elder treant's battle spec (Chiba): High Heal at most twice, Wind in its
# rotation, and one root sprite called in every third round, at most two, flanking it.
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

func _run() -> void:
	var treant := _record("res://data/enemies/ch01.json", "enemy.elder_treant")
	treant["max_hp"] = int(treant.hp)
	treant["is_enemy"] = true
	treant["book"] = [_record("res://data/spells/basics.json", "spell.heal_high"), _record("res://data/spells/basics.json", "spell.wind_bird")]
	treant["summon_record"] = _record("res://data/enemies/ch01.json", "enemy.root_sprite")
	var party: Array = []
	for i in range(3):
		party.append({"id": "hero%d" % i, "name": "H%d" % i, "hp": 500, "max_hp": 500, "mp": 50, "max_mp": 50, "attack": 10, "defense": 30, "mdef": 30, "speed": 9, "is_enemy": false, "spells": [], "stages": {}})
	var core = BattleCoreScript.new()
	core.setup(party, [treant], 12345, {"type": "trek", "no_escape": true})
	var wind_casts := 0
	var heal_events := 0
	var summons_by_round := {}
	var forced_heals := 0
	for round_no in range(2, 10):
		var opening: Array = core.start_round()
		summons_by_round[round_no] = opening.size()
		if round_no == 4 or round_no == 5 or round_no == 7:
			core.enemies[1 if core.enemies.size() > 1 else 0].hp = 100 # the treant, hurt: it should heal (twice only)
			forced_heals += 1
		var guard := 0
		while guard < 40:
			guard += 1
			var actor_id: String = core.next_actor_id()
			if actor_id == "": break
			var actor: Dictionary = core._find(actor_id)
			var events: Array = core.act(actor_id, {"type": "defend"} if not bool(actor.get("is_enemy", false)) else {})
			for e in events:
				if str(e.get("spell_id", "")) == "spell.wind_bird": wind_casts += 1
				if e.get("type", "") == "heal" and str(e.get("actor_id", "")) == "enemy.elder_treant": heal_events += 1
		if round_no == 3:
			_check("round 3 calls one spirit", summons_by_round[3] == 1 and core.enemies.size() == 2)
			_check("the spirit stands on the treant's left", str(core.enemies[0].get("kind", "")) == "enemy.root_sprite" and str(core.enemies[1].id) == "enemy.elder_treant")
		if round_no == 6:
			_check("round 6 calls the second spirit", summons_by_round[6] == 1 and core.enemies.size() == 3)
			_check("the spirits flank the treant", str(core.enemies[0].get("kind", "")) == "enemy.root_sprite" and str(core.enemies[2].get("kind", "")) == "enemy.root_sprite" and str(core.enemies[1].id) == "enemy.elder_treant")
		if round_no == 9:
			_check("no third spirit is called", summons_by_round[9] == 0 and core.enemies.size() == 3)
	_check("the treant healed exactly twice", heal_events == 2)
	_check("the treant casts Wind", wind_casts >= 1)
	print("DONE failures=", failures)
	quit(failures)
