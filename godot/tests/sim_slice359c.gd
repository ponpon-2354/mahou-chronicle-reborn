extends "res://tests/sim_golem.gd"
# Slice 3.59c: the elder treant against the three, with the real battle rules (BattleCore) and sim_golem's policies.
#   godot --headless --path godot --script res://tests/sim_slice359c.gd [-- hp=380 attack=22 attack_max=26]
# "plan" sets up buffs and debuffs first; "blunt" only hits and heals. Level 10 is the target; the hero knows one of
# 28 sets of eight electives, equipment is the middle set for the hero and the student set for the others.
# "worn" starts the fight at 70% HP and MP (the walk before it).

func _initialize() -> void:
	for s in _json("spells/basics.json"): spells[s.id] = s
	for item in _json("items/basics.json"):
		if item.id == "item.herb": herb_power = int(item.effect.heal_hp)
	var boss: Dictionary = {}
	for e in _json("enemies/ch01.json"):
		if e.id == "enemy.elder_treant": boss = e
	var custom := false
	for arg in OS.get_cmdline_user_args():
		custom = true
		boss[arg.get_slice("=", 0)] = int(arg.get_slice("=", 1))
	print("treant: HP %d attack %d-%d group %s, %d battles a row" % [boss.hp, boss.attack, boss.attack_max, boss.group_attack, 28 * TRIALS])
	var results := {}
	for level in [9, 10, 11]:
		for policy in ["plan", "blunt"]:
			results["%s%d" % [policy, level]] = _measure(boss, level, policy, true, HERBS)
			_row("Lv%d %-5s" % [level, policy], results["%s%d" % [policy, level]])
	worn = 0.7
	for policy in ["plan", "blunt"]:
		_row("Lv10 %-5s worn" % policy, _measure(boss, 10, policy, true, HERBS))
	# for information: the levels the tournament is balanced for (sim_slice347), hero 9 and the others 8
	worn = 1.0
	behind = 1
	for policy in ["plan", "blunt"]:
		_row("Lv9/8/8 %-5s" % policy, _measure(boss, 9, policy, true, HERBS))
	if not custom:
		for policy in ["plan", "blunt"]:
			var r: Dictionary = results[policy + "10"]
			_check("Lv10 %s: a close fight to a fairly easy one (80%% or more, %.1f%%)" % [policy, r.win * 100.0], r.win >= 0.8)
			_check("Lv10 %s: not over at once (6 rounds or more)" % policy, r.rounds >= 6.0)
		_check("Lv9 is clearly harder than Lv10 (blunt)", results.blunt9.win < results.blunt10.win)
		print("Slice 3.59c simulation done: ", failures, " failure(s)")
	quit(1 if failures > 0 else 0)

var worn := 1.0
var behind := 0 # levels the two companions are below the hero

func _party(level: int, hero: Array, free: bool) -> Array:
	var out := super(level, hero, free)
	if behind > 0:
		var low := super(level - behind, hero, free)
		out = [out[0], low[1], low[2]]
	if not out[1].spells.has("spell.wind_bird"): out[1].spells = out[1].spells + ["spell.wind_bird"]
	for i in range(3):
		var grade := "middle" if i == 0 else "student"
		out[i].equipment = {"staff": "equip.staff_" + grade, "robe": "equip.robe_" + grade, "accessory": ""}
		out[i].hp = int(out[i].max_hp * worn)
		out[i].mp = int(out[i].max_mp * worn)
	return out
