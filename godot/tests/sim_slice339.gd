extends "res://tests/sim_golem.gd"
# Slice 3.39: the golem's blows on a Lv8 party, its two actions in even rounds, the blow on everyone, and the win rates.
# Played with the real rules (BattleCore); the party and the policies are those of sim_golem.
#   godot --headless --path godot --script res://tests/sim_slice339.gd

func _initialize() -> void:
	for s in _json("spells/basics.json"): spells[s.id] = s
	for item in _json("items/basics.json"):
		if item.id == "item.herb": herb_power = int(item.effect.heal_hp)
	var enemies := {}
	for e in _json("enemies/ch01.json"): enemies[e.id] = e
	for id in ["enemy.exam_construct_term", "enemy.exam_construct"]:
		print("== %s (HP %d, attack %d-%d) ==" % [id, enemies[id].hp, enemies[id].attack, enemies[id].attack_max])
		_blows(enemies[id])
	_check("HP is 150 / 260 (review5 plan C)", int(enemies["enemy.exam_construct"].hp) == 150 and int(enemies["enemy.exam_construct_term"].hp) == 260)
	print("-- win rates, %d battles a row, a herb heals %d" % [28 * TRIALS, herb_power])
	for herbs in [0, HERBS, 12]:
		for policy in ["plan", "blunt"]:
			_row("term Lv8 %-5s %2d herbs" % [policy, herbs], _measure(enemies["enemy.exam_construct_term"], 8, policy, true, herbs))
			_row("old  Lv8 %-5s %2d herbs" % [policy, herbs], _measure(enemies["enemy.exam_construct"], 8, policy, false, herbs))
	for level in [4, 5, 6, 7]:
		for policy in ["plan", "blunt"]:
			_row("term Lv%d %-5s %2d herbs" % [level, policy, HERBS], _measure(enemies["enemy.exam_construct_term"], level, policy, true, HERBS))
		_row("old  Lv%d blunt %2d herbs" % [level, HERBS], _measure(enemies["enemy.exam_construct"], level, "blunt", false, HERBS))
	print("Slice 3.39 simulation done: ", failures, " failure(s)")
	quit(1 if failures > 0 else 0)

# The golem alone acts against a Lv8 party that is restored before every blow.
func _blows(record: Dictionary) -> void:
	var single := [{}, {}, {}]
	var group := [{}, {}, {}]
	var actions := 0
	var group_actions := 0
	var per_round_ok := true
	for battle in range(200):
		var core = Battle.new()
		var foe := record.duplicate(true)
		foe.max_hp = foe.hp; foe.is_enemy = true
		core.setup(_party(8, [FIRE, "spell.heal"], false), [foe], battle, {})
		for r in range(1, 13):
			var turns := 0
			var id: String = core.next_actor_id()
			while id != "":
				if id == str(record.id):
					turns += 1; actions += 1
					for p in core.party: p.hp = p.max_hp
					var hits: Array = core.act(id, {}).filter(func(e): return e.type == "damage")
					if hits.size() > 1: group_actions += 1
					for e in hits:
						var table: Array = group if hits.size() > 1 else single
						table[int(str(e.target_id).get_slice(".", 1))][int(e.amount)] = true
				id = core.next_actor_id()
			per_round_ok = per_round_ok and turns == (2 if r % 2 == 0 else 1)
			core.start_round()
	for i in range(3):
		var s: Array = single[i].keys(); s.sort()
		var g: Array = group[i].keys(); g.sort()
		print("  student.%d Lv8: single %d-%d, group %d-%d" % [i, s[0], s[-1], g[0], g[-1]])
		_check("student.%d: a single blow does 15 to 20" % i, s[0] >= 15 and s[-1] <= 20)
		_check("student.%d: the blow on everyone does 12 to 16" % i, g[0] >= 12 and g[-1] <= 16)
	_check("one action in odd rounds, two in even rounds", per_round_ok)
	_check("the blow on everyone is %.1f%% of the actions (1 in every %d at most)" % [100.0 * group_actions / actions, int(record.group_attack.every)], group_actions > 0 and group_actions * int(record.group_attack.every) <= actions)
