extends SceneTree
# Slice 4.57 (R11, Chiba 2026-12-09): a debuff lands by target kind: ordinary monster 80%,
# boss 60%, teacher 40%, a party member 60%. Buffs always land.
# Run: godot --headless --path godot --script res://tests/drive_slice457.gd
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

func _member(id: String) -> Dictionary:
	return {"id": id, "name": id, "hp": 500, "max_hp": 500, "mp": 50, "max_mp": 50, "attack": 10, "defense": 5, "mdef": 5, "speed": 9, "is_enemy": false, "spells": [], "stages": {}}

func _run() -> void:
	_check("chance: monster 80%", BattleCoreScript.debuff_chance({"id": "enemy.forest_wolf", "is_enemy": true}) == 0.8)
	_check("chance: boss 60%", BattleCoreScript.debuff_chance({"id": "enemy.elder_treant", "is_enemy": true, "boss": true}) == 0.6)
	_check("chance: teacher 40%", BattleCoreScript.debuff_chance({"id": "enemy.teacher_mira", "is_enemy": true}) == 0.4)
	_check("chance: party member 60%", BattleCoreScript.debuff_chance({"id": "hero", "is_enemy": false}) == 0.6)
	_check("data: the treant, both golems and the great wolf are flagged boss", bool(_record("res://data/enemies/ch01.json", "enemy.elder_treant").get("boss", false)) and bool(_record("res://data/enemies/ch01.json", "enemy.exam_construct").get("boss", false)) and bool(_record("res://data/enemies/ch01.json", "enemy.exam_construct_term").get("boss", false)) and bool(_record("res://data/enemies/ch01.json", "enemy.black_fang").get("boss", false)))

	var soften := _record("res://data/spells/basics.json", "spell.soften")
	var hits := 0
	var trials := 400
	for seed_value in range(trials):
		var core = BattleCoreScript.new()
		var enemy := {"id": "enemy.forest_wolf", "name": "W", "hp": 500, "max_hp": 500, "mp": 0, "attack": 1, "defense": 5, "mdef": 5, "speed": 1, "is_enemy": true, "book": [], "stages": {}}
		core.setup([_member("hero0"), _member("hero1"), _member("hero2")], [enemy], seed_value, {})
		core.start_round()
		var cmd := BattleCoreScript.spell_command(soften)
		cmd["target_id"] = "enemy.forest_wolf"
		core.act("hero0", cmd)
		if BattleCoreScript.stage_of(core.enemies[0], "defense") != 0: hits += 1
	var rate := float(hits) / float(trials)
	_check("monster debuff lands about 80% (got %.2f)" % rate, rate > 0.7 and rate < 0.9)

	var shield := _record("res://data/spells/basics.json", "spell.shield")
	var buff_always := true
	for seed_value in range(30):
		var core2 = BattleCoreScript.new()
		core2.setup([_member("hero0"), _member("hero1"), _member("hero2")], [{"id": "enemy.forest_wolf", "name": "W", "hp": 500, "max_hp": 500, "mp": 0, "attack": 1, "defense": 5, "mdef": 5, "speed": 1, "is_enemy": true, "book": [], "stages": {}}], seed_value, {})
		core2.start_round()
		var cmd2 := BattleCoreScript.spell_command(shield)
		cmd2["target_id"] = "hero1"
		core2.act("hero0", cmd2)
		if BattleCoreScript.stage_of(core2.party[1], "defense") == 0: buff_always = false
	_check("buffs always land", buff_always)

	print("DONE failures=", failures)
	quit(failures)
