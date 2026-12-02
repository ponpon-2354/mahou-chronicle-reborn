extends "res://tests/sim_golem.gd"
# Slice 3.40: the pairs on cave floors 2 and 3, and the walk through the forest to the exam golem, played with the
# real rules (BattleCore) and the real encounter data (Encounter.roll / strengthen).
#   godot --headless --path godot --script res://tests/sim_slice340.gd
const Encounter = preload("res://scripts/core/encounter.gd")
const RUNS := 2000
const STEPS := 150 # the shortest way from the 裏門 to the golem is 131 (drive_audit), plus a few turns aside

var enemies := {}
var lists := {}
var groups := {}

func _initialize() -> void:
	for s in _json("spells/basics.json"): spells[s.id] = s
	for item in _json("items/basics.json"):
		if item.id == "item.herb": herb_power = int(item.effect.heal_hp)
	for e in _json("enemies/ch01.json"): enemies[e.id] = e
	lists = _json("maps/encounters.json")
	groups = _json("maps/encounter_groups.json")
	_draws()
	_cave()
	_forest()
	print("Slice 3.40 simulation done: ", failures, " failure(s)")
	quit(1 if failures > 0 else 0)

# How often each size comes out, and that pairs are both alike and mixed.
func _draws() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 340
	for area in lists:
		var sizes := {}
		var alike := 0
		var mixed := 0
		var ok := true
		for i in range(20000):
			var ids: Array = Encounter.roll(lists[area], groups.get(area, {}), rng)
			sizes[ids.size()] = int(sizes.get(ids.size(), 0)) + 1
			ok = ok and ids.all(func(id): return lists[area].has(id))
			if ids.size() == 2:
				if ids[0] == ids[1]: alike += 1
				else: mixed += 1
		var pairs: float = sizes.get(2, 0) / 20000.0
		print("  %-13s sizes %s (pairs %.1f%%: alike %d, mixed %d)" % [area, sizes, pairs * 100.0, alike, mixed])
		if area == "cave": _check("cave floor 1 stays one enemy", sizes.keys() == [1])
		if area in ["cave_b2", "cave_b3"]: _check("%s: pairs are 30 to 40%% of the encounters, alike and mixed" % area, ok and pairs >= 0.3 and pairs <= 0.4 and alike > 0 and mixed > 0 and not sizes.has(3))

func _foes(ids: Array, area: String) -> Array:
	var out: Array = []
	for id in ids:
		var foe: Dictionary = enemies[id].duplicate(true)
		if area.begins_with("forest"): Encounter.strengthen(foe, groups.get(area, {}))
		foe.max_hp = foe.hp; foe.is_enemy = true
		out.append(foe)
	return out

# One random battle with the party as it is (HP and MP carry over). Heal below half, else the strongest blow or
# attack spell on the weakest enemy. Returns "win" / "lose".
func _fight(party: Array, foes: Array, seed_value: int, with_magic := true) -> String:
	var core = Battle.new()
	core.setup(party, foes, seed_value, {})
	var done := ""
	var rounds := 0
	while done == "" and rounds <= 60:
		var id: String = core.next_actor_id()
		if id == "":
			core.start_round(); rounds += 1; continue
		var command := {}
		if id.begins_with("student."):
			var actor: Dictionary = core._find(id)
			var low: Array = core.party.filter(func(p): return int(p.hp) > 0 and float(p.hp) / float(p.max_hp) < 0.45)
			low.sort_custom(func(a, b): return int(a.hp) < int(b.hp))
			if not low.is_empty() and _can(actor, "spell.heal"): command = _cast(actor, "spell.heal", low[0].id)
			else:
				var living: Array = core.enemies.filter(func(e): return int(e.hp) > 0)
				living.sort_custom(func(a, b): return int(a.hp) < int(b.hp))
				command = _strike(core, actor, living[0], with_magic)
		for e in core.act(id, command):
			if e.type == "victory": done = "win"
			elif e.type == "defeat_party": done = "lose"
	for i in range(party.size()):
		party[i].hp = core.party[i].hp; party[i].mp = core.party[i].mp
	return done

# Cave floors 2 and 3: one battle from full HP and MP, singles against pairs.
func _cave() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 3402
	print("-- cave, one battle from full HP/MP, %d each: win%% / HP lost (of the party's maximum) / MP spent" % RUNS)
	for who in [["three", 2], ["three", 3], ["three", 4], ["hero", 3], ["hero", 4], ["hero", 5], ["hero", 7]]:
		for area in ["cave_b2", "cave_b3"]:
			var line := "  %-5s Lv%d %s" % [who[0], who[1], area]
			var rate := {}
			for size in [1, 2]:
				var wins := 0
				var lost := 0.0
				var mp := 0.0
				for t in range(RUNS):
					var party: Array = _party(who[1], [FIRE, "spell.heal"], false)
					if who[0] == "hero": party = [party[0]]
					var ids: Array = Encounter.roll(lists[area], {"sizes": [1.0, 0.0] if size == 1 else [0.0, 1.0]}, rng)
					if _fight(party, _foes(ids, area), t) == "win": wins += 1
					var full := 0; var left := 0; var spent := 0
					for p in party:
						full += int(p.max_hp); left += int(p.hp); spent += int(p.max_mp) - int(p.mp)
					lost += float(full - left) / full; mp += spent
				rate[size] = float(wins) / RUNS
				line += "   x%d: %5.1f%% / %4.1f%% / %4.1f" % [size, rate[size] * 100.0, lost / RUNS * 100.0, mp / RUNS]
			print(line)
			if who[0] == "three": _check("three at Lv%d on %s: pairs are won 99%% of the time or more (%.1f%%)" % [who[1], area, rate[2] * 100.0], rate[2] >= 0.99)

# The walk: a roll every 6 steps (the field's rule), areas in the share of their length, then the golem with what is
# left. No healing between battles but the party's own spells and herbs spent in the golem fight.
func _forest() -> void:
	var field = FileAccess.get_file_as_string("res://scripts/modes/field_map.gd")
	var rate := float(field.get_slice("FOREST_ENCOUNTER_RATE := ", 1).get_slice("\n", 0))
	print("-- forest: encounter rate %.2f every 6 steps, %d steps" % [rate, STEPS])
	var choices := _choices()
	for level in [7, 8]:
		for policy in ["plan", "blunt"]:
			var r := {"arrive": 0.0, "battles": 0.0, "hp": 0.0, "mp": 0.0, "golem": 0.0, "fresh": 0.0}
			var arrived := 0
			for t in range(RUNS):
				var rng := RandomNumberGenerator.new(); rng.seed = 7000 + t
				var party: Array = _party(level, choices[t % choices.size()], true)
				var fresh: Array = party.duplicate(true)
				var alive := true
				for check in range(STEPS / 6):
					if rng.randf() >= rate or not alive: continue
					var area: String = "forest" if check < 15 else ("forest_deep" if check < 23 else "forest_heart")
					r.battles += 1
					alive = _fight(party, _foes(Encounter.roll(lists[area], groups[area], rng), area), t * 100 + check) == "win"
				if not alive: continue
				arrived += 1
				for p in party:
					r.hp += float(p.hp) / float(p.max_hp) / 3.0; r.mp += float(p.mp) / float(p.max_mp) / 3.0
				r.golem += 1.0 if _golem(party, policy, t) else 0.0
				r.fresh += 1.0 if _golem(fresh, policy, t) else 0.0
			print("  Lv%d %-5s arrive %5.1f%%  battles %.1f  HP left %4.1f%%  MP left %4.1f%%  golem win %5.1f%% (rested: %5.1f%%)" % [level, policy,
				100.0 * arrived / RUNS, r.battles / RUNS, 100.0 * r.hp / arrived, 100.0 * r.mp / arrived, 100.0 * r.golem / arrived, 100.0 * r.fresh / arrived])
			_check("Lv%d %s: the party reaches the golem's clearing 99%% of the time or more" % [level, policy], float(arrived) / RUNS >= 0.99)
			if policy == "plan": _check("Lv%d plan: after the walk the golem is still won 95%% of the time or more" % level, r.golem / arrived >= 0.95)

# The strong golem with a party as it stands, 5 herbs.
func _golem(party: Array, policy: String, seed_value: int) -> bool:
	var core = Battle.new()
	var foe: Dictionary = enemies["enemy.exam_construct_term"].duplicate(true)
	foe.max_hp = foe.hp; foe.is_enemy = true
	core.setup(party, [foe], seed_value, {})
	var stock := HERBS
	var rounds := 0
	while rounds <= 40:
		var id: String = core.next_actor_id()
		if id == "":
			core.start_round(); rounds += 1; continue
		var command := {}
		if id.begins_with("student."):
			command = _choose(core, id, policy, stock)
			if command.get("type", "") == "item": stock -= 1
		for e in core.act(id, command):
			if e.type == "victory": return true
			if e.type == "defeat_party": return false
	return false
