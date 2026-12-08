extends SceneTree
# Slice 4.58 (R14 rest, Chiba 2026-12-08): wild monsters get one signature move each, on the
# existing machinery only -- the mushroomling's poison spore (group attack that can poison),
# the thorn bird's kamaitachi (group attack), the rock beetle's charge (a stronger named blow),
# the moss slime's occasional double turn (even_round_actions). No buffs or debuffs.
# Run: godot --headless --path godot --script res://tests/drive_slice458.gd
const BattleCoreScript = preload("res://scripts/core/battle_core.gd")
var failures := 0

func _initialize() -> void:
	_run()

func _check(label: String, passed: bool) -> void:
	print(("PASS: " if passed else "FAIL: ") + label)
	if not passed: failures += 1

func _record(id: String) -> Dictionary:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/enemies/ch01.json"))
	var lists: Array = []
	if parsed is Array: lists.append(parsed)
	if parsed is Dictionary:
		for key in parsed:
			if parsed[key] is Array: lists.append(parsed[key])
	for list in lists:
		for rec in list:
			if rec is Dictionary and str(rec.get("id", "")) == id:
				var copy: Dictionary = rec.duplicate(true)
				copy["is_enemy"] = true
				copy["book"] = []
				copy["max_hp"] = int(copy.get("hp", 1))
				return copy
	return {}

func _member(id: String) -> Dictionary:
	return {"id": id, "name": id, "hp": 500, "max_hp": 500, "mp": 50, "max_mp": 50, "attack": 10, "defense": 5, "mdef": 5, "speed": 9, "is_enemy": false, "spells": [], "stages": {}}

func _core(enemy: Dictionary) -> BattleCore:
	var core = BattleCoreScript.new()
	core.setup([_member("m0"), _member("m1"), _member("m2")], [enemy], 12345)
	return core

func _run() -> void:
	# Mushroomling: every 3rd action is the spore cloud -- whole party, named, carries poison.
	var shroom = _record("enemy.mushroomling")
	var core = _core(shroom)
	shroom["actions_taken"] = 2
	var cmd: Dictionary = core.enemy_command(shroom)
	_check("mushroomling: 3rd action is the spore cloud on the whole party", str(cmd.get("move", "")) == "毒胞子" and str(cmd.get("target", "")) == "all")
	_check("mushroomling: the spore carries its own poison chance", float(cmd.get("poison_chance", 0.0)) == 0.25)
	var poisoned_seen := false
	for trial in range(40):
		var c2 = _core(_record("enemy.mushroomling"))
		var foe: Dictionary = c2.enemies[0]
		foe["actions_taken"] = 2
		var events: Array = c2.act(str(foe.id), {})
		for ev in events:
			if str(ev.get("type", "")) == "poisoned": poisoned_seen = true
		if poisoned_seen: break
	_check("mushroomling: the spore actually poisons someone over repeated casts", poisoned_seen)
	# A plain mushroomling blow never poisons (no actor-level poison chance).
	var plain_poison := false
	for trial in range(10):
		var c3 = _core(_record("enemy.mushroomling"))
		var foe3: Dictionary = c3.enemies[0]
		for ev in c3.act(str(foe3.id), {}):
			if str(ev.get("type", "")) == "poisoned": plain_poison = true
	_check("mushroomling: plain blows never poison", not plain_poison)
	# Thorn bird: every 3rd action is kamaitachi on the whole party.
	var bird = _record("enemy.thorn_bird")
	var core_b = _core(bird)
	bird["actions_taken"] = 2
	var cmd_b: Dictionary = core_b.enemy_command(bird)
	_check("thorn bird: 3rd action is kamaitachi on the whole party", str(cmd_b.get("move", "")) == "かまいたち" and str(cmd_b.get("target", "")) == "all" and int(cmd_b.get("power", 0)) >= 6)
	# Rock beetle: the charge appears among its commands, stronger than a plain blow.
	var beetle = _record("enemy.rock_beetle")
	var core_c = _core(beetle)
	var charge_seen := false
	var plain_max := 0
	for i in range(200):
		var c: Dictionary = core_c.enemy_command(beetle)
		if str(c.get("move", "")) == "突進" and int(c.get("power", 0)) >= 14: charge_seen = true
		elif str(c.get("move", "")) == "": plain_max = maxi(plain_max, int(c.get("power", 0)))
	_check("rock beetle: the charge shows up and outpowers a plain blow", charge_seen and plain_max <= 9)
	# Moss slime: one turn in round 1, two turns in round 2.
	var slime = _record("enemy.moss_slime")
	var core_d = _core(slime)
	# setup() has already opened round 1, so the next start_round is round 2 (even).
	core_d.start_round()
	var twice: int = core_d.turn_order.count(str(slime.id))
	core_d.start_round() # round 3 (odd)
	var once: int = core_d.turn_order.count(str(slime.id))
	_check("moss slime: one turn on odd rounds, two on even rounds", once == 1 and twice == 2)
	print("Slice 458 drive done: ", failures, " failure(s)")
	quit(1 if failures > 0 else 0)
