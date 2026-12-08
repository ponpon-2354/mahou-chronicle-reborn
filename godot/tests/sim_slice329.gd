extends "res://tests/sim_slice326.gd"
# Slice 3.29: a plain attack does 0.6 to 0.8 of Fire on a plain early enemy, and chapter 1 does not depend on it.
# Same battle conditions as sim_slice326 (the exam golem is in sim_golem).
#   godot --headless --path godot --script res://tests/sim_slice329.gd

func _initialize() -> void:
	for e in _json("res://data/enemies/ch01.json"): enemies[e.id] = e
	_load_spells("res://data/spells/basics.json")
	print("PARTY_ATTACK_SCALE %.2f" % Battle.PARTY_ATTACK_SCALE)
	print("\nenemy | " + " | ".join(LEVELS.map(func(l): return "Lv%d こうげき/ファイア (比)" % l)))
	for enemy in EARLY:
		var cells: Array = LEVELS.map(func(l):
			var swing := _blow(l, enemy, "")
			var fire := _blow(l, enemy, "spell.fire_1")
			return "%d/%d (%.2f)" % [swing, fire, float(swing) / fire])
		print("%s | %s" % [enemies[enemy].name, " | ".join(cells)])
	for enemy in ["enemy.moss_slime", "enemy.root_sprite"]:
		for level in LEVELS:
			var ratio := float(_blow(level, enemy, "")) / _blow(level, enemy, "spell.fire_1")
			_check("Lv%d %s: attack / Fire = %.3f is within 0.6-0.8" % [level, enemies[enemy].name, ratio], ratio >= 0.6 - 0.0001 and ratio <= 0.8 + 0.0001)
	var worst := {}
	for mode in ["mixed", "magic", "swing"]:
		policy = mode
		print("\n######## ", mode)
		worst[mode] = _balance()
	policy = "mixed"
	print("\n== teacher battles in the free period, the hero alone with Fire, Ice and Heal (no items)")
	var three := ["spell.fire_1", "spell.ice_needle", HEAL]
	for level in [3, 5, 7]:
		for enemy in ["enemy.teacher_mira", "enemy.teacher_elena"]:
			_line("Lv%d %s" % [level, enemies[enemy].name], _fight(1, level, [three], enemy, {"type": "enemy_hp_ratio", "ratio": 0.2}))
	_check("magic only (a swing only without MP): the first cave and the solo free period are beaten 99%% of the time or more (%.1f%%, %.1f%%)" % [worst.magic.cave * 100.0, worst.magic.solo * 100.0], worst.magic.cave >= 0.99 and worst.magic.solo >= 0.99)
	print("slice329 simulation done: ", failures, " failure(s)")
	quit(1 if failures > 0 else 0)
