extends SceneTree
# Slice 4.49 (R10, Chiba 2026-12-08): stat stages wear off. A stage ends at a round end with a
# chance by how many rounds it has been on: round 3 -> 10%, 4 -> 30%, 5 -> 75%, 6+ -> 80%.
# The round it was cast in does not count, and casting again restarts the count from 0.
# Run: godot --headless --path godot --script res://tests/drive_slice449.gd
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

func _core(seed_value: int) -> BattleCore:
	var party: Array = []
	for i in range(3):
		party.append({"id": "hero%d" % i, "name": "H%d" % i, "hp": 500, "max_hp": 500, "mp": 50, "max_mp": 50, "attack": 10, "defense": 5, "mdef": 5, "speed": 9, "is_enemy": false, "spells": [], "stages": {}})
	var enemy := {"id": "dummy", "name": "D", "hp": 5000, "max_hp": 5000, "mp": 0, "attack": 1, "defense": 50, "mdef": 50, "speed": 1, "is_enemy": true, "book": []}
	var core = BattleCoreScript.new()
	core.setup(party, [enemy], seed_value, {})
	return core

func _run() -> void:
	_check("chance table: 0/0/10/30/75/80/80", BattleCoreScript.stage_expire_chance(1) == 0.0 and BattleCoreScript.stage_expire_chance(2) == 0.0 and BattleCoreScript.stage_expire_chance(3) == 0.1 and BattleCoreScript.stage_expire_chance(4) == 0.3 and BattleCoreScript.stage_expire_chance(5) == 0.75 and BattleCoreScript.stage_expire_chance(6) == 0.8 and BattleCoreScript.stage_expire_chance(9) == 0.8)

	var shield := _record("res://data/spells/basics.json", "spell.shield")
	# Across seeds: no stage ever ends before its 3rd counted round, and some end exactly then.
	var earliest := 99
	var saw_expire := false
	for seed_value in range(60):
		var core := _core(seed_value)
		core.start_round()
		var cmd := BattleCoreScript.spell_command(shield)
		cmd["target_id"] = "hero1"
		core.act("hero0", cmd)
		if BattleCoreScript.stage_of(core.party[1], "defense") == 0: continue
		for round_no in range(2, 14):
			var opening: Array = core.start_round()
			for e in opening:
				if str(e.get("type", "")) == "stage_expire":
					saw_expire = true
					earliest = mini(earliest, round_no)
			if BattleCoreScript.stage_of(core.party[1], "defense") == 0: break
	_check("expiry happens", saw_expire)
	# Cast in round 1; counted rounds are 2,3,4,... so the 3rd counted round ends at round 5's opening.
	_check("nothing ends before the 3rd counted round", earliest >= 5)

	# Casting again restarts the count: two quiet round ends, re-cast, two more quiet round ends.
	var core2 := _core(4242)
	core2.start_round()
	var cmd2 := BattleCoreScript.spell_command(shield)
	cmd2["target_id"] = "hero1"
	core2.act("hero0", cmd2)
	core2.start_round() # round 2 (cast round does not count)
	core2.start_round() # round 3 (count 1)
	var cmd3 := BattleCoreScript.spell_command(shield)
	cmd3["target_id"] = "hero1"
	core2.act("hero0", cmd3) # re-cast during round 3: the count restarts
	var quiet := true
	for r in range(2):
		var opening2: Array = core2.start_round()
		if opening2.any(func(e): return str(e.get("type", "")) == "stage_expire"): quiet = false
	_check("re-cast restarts the count (no expiry in the next 2 round ends)", quiet and BattleCoreScript.stage_of(core2.party[1], "defense") != 0)

	print("DONE failures=", failures)
	quit(failures)
