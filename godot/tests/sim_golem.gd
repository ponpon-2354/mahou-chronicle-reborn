extends SceneTree
# Slice 3.23d: the exam golem, played out with the real battle rules (BattleCore) to settle its numbers.
#   godot --headless --path godot --script res://tests/sim_golem.gd [-- hp=240 attack=16 defense=6 mdef=4]
# 28 sets of eight electives (slice 3.28: picked from 16 spells, in an order the prerequisites allow; fixed seed) are
# played, at the levels a free period can end at.
# Policies: "plan"  buffs and debuffs first, then the best attack; heals and herbs when someone is low.
#           "blunt" the best attack spell or a swing, Heal and herbs when someone is low: the new spells unused.
#           "swing" plain attacks only, herbs when someone is low: no magic at all.
const Battle = preload("res://scripts/core/battle_core.gd")
const State = preload("res://scripts/core/game_state.gd")
const Electives = preload("res://scripts/core/electives.gd")
const FIRE := "spell.fire_1"
const BEN := [FIRE, "spell.heal", "spell.boost", "spell.protect", "spell.heal_circle", "spell.multi_boost"]
const CHLOE := [FIRE, "spell.heal", "spell.ice_needle", "spell.slow", "spell.power_down", "spell.armor_break", "spell.thunder"]
# Herbs carried: 3 at the start, 2 from the practical and a few from quest rewards or the shop. 0 and 12 are shown too.
const HERBS := 5
const TRIALS := 40 # for each of the 28 choices

var spells := {}
var herb_power := 0
var failures := 0

func _initialize() -> void:
	for s in _json("spells/basics.json"): spells[s.id] = s
	for item in _json("items/basics.json"):
		if item.id == "item.herb": herb_power = int(item.effect.heal_hp)
	var enemies := {}
	for e in _json("enemies/ch01.json"): enemies[e.id] = e
	var custom := {}
	for arg in OS.get_cmdline_user_args(): custom[arg.get_slice("=", 0)] = int(arg.get_slice("=", 1))
	var golem: Dictionary = enemies["enemy.exam_construct_term"].duplicate(true)
	golem.merge(custom, true)
	print("a herb heals %d, %d herbs carried unless said, %d battles a row" % [herb_power, HERBS, 28 * TRIALS])
	print("golem: HP %d attack %d defense %d mdef %d" % [golem.hp, golem.attack, golem.defense, golem.mdef])
	var results := {}
	for level in [4, 5, 6, 7]:
		for policy in ["plan", "blunt", "swing"]:
			var r := _measure(golem, level, policy, true, HERBS)
			results["%s%d" % [policy, level]] = r
			_row("Lv%d %-5s" % [level, policy], r)
	for level in [4, 5]:
		for stock in [0, 12]:
			for policy in ["plan", "blunt"]:
				var r := _measure(golem, level, policy, true, stock)
				results["%s%d_%d" % [policy, level, stock]] = r
				_row("Lv%d %-5s, %d herbs" % [level, policy, stock], r)
	print("-- for comparison: a save from before the free period against the old golem (Fire and Heal)")
	var old: Dictionary = enemies["enemy.exam_construct"]
	for level in [4, 5]: _row("Lv%d old golem" % level, _measure(old, level, "blunt", false, HERBS))
	for level in [4, 5, 6, 7]: _row("Lv%d old golem, swing" % level, _measure(old, level, "swing", false, HERBS))
	if custom.is_empty():
		_check("a planned fight is won nearly always at Lv4 to Lv7", [4, 5, 6, 7].all(func(l): return results["plan%d" % l].win >= 0.97))
		_check("it stays winnable without a single herb at Lv5", results.plan5_0.win >= 0.9)
		# Slice 3.30: all three know Heal, so the blunt party hardly needs herbs any more (until 3.29 it had to spend
		# more than the planned fight). What planning still saves is time.
		_check("hitting with spells and healing also wins at Lv4 and Lv5, in a longer fight", [4, 5].all(func(l): return results["blunt%d" % l].win >= 0.9 and results["blunt%d" % l].rounds > results["plan%d" % l].rounds + 1.5))
		_check("the new spells matter: planned blows land at 60%% or less at Lv5 (%.1f against %.1f)" % [results.plan5.hit, results.blunt5.hit], results.plan5.hit <= results.blunt5.hit * 0.6)
		_check("magic matters: plain attacks alone lose at Lv4 and do worse than a planned fight at Lv5", results.swing4.win <= 0.2 and results.swing5.win < results.plan5.win - 0.15)
		_check("the fight is not over at once: 5 rounds or more at Lv5", results.plan5.rounds >= 5.0)
		print("Golem simulation done: ", failures, " failure(s)")
	quit(1 if failures > 0 else 0)

func _check(label: String, ok: bool) -> void:
	print(("PASS: " if ok else "FAIL: ") + label)
	if not ok: failures += 1

func _json(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/" + path))

func _row(label: String, r: Dictionary) -> void:
	print("%-20s win %5.1f%%  wiped %5.1f%%  rounds %4.1f  fallen %.2f  a hit %4.1f  herbs used %4.1f" % [label, r.win * 100.0, r.wipe * 100.0, r.rounds, r.down, r.hit, r.herbs])

# The party at a level, grown by the rules of GameState.grant_exp.
func _party(level: int, hero: Array, free: bool) -> Array:
	var out: Array = []
	var start := [20, 22, 17]
	for i in range(3):
		var p := {"id": "student.%d" % i, "level": level, "hp": start[i] + 4 * (level - 1), "mp": 40 + 3 * (level - 1), "attack": 12 + level - 1,
			"defense": 4, "mdef": 4, "speed": 10 - i, "magic": State.START_MAGIC + level - 1, "is_enemy": false}
		for l in range(2, level + 1):
			if l % 2 == 0: p.mdef += 1
			if l % 3 == 1: p.defense += 1
		p.max_hp = p.hp; p.max_mp = p.mp
		p.spells = hero if i == 0 else ((BEN if free else [FIRE, "spell.heal"]) if i == 1 else (CHLOE if free else [FIRE, "spell.heal"]))
		out.append(p)
	return out

# 28 ways to take the eight classes: each class is drawn from what the classrooms offer at that point.
func _choices() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 328
	var out: Array = []
	for n in range(28):
		var known: Array = [FIRE, "spell.heal"]
		for i in range(Electives.LIMIT):
			var open: Array = []
			for field in Electives.FIELDS: open.append_array(Electives.available(field, {}, known))
			known.append(open[rng.randi_range(0, open.size() - 1)])
		out.append(known)
	return out

func _measure(golem: Dictionary, level: int, policy: String, free: bool, herbs: int) -> Dictionary:
	var total := {"win": 0.0, "wipe": 0.0, "rounds": 0.0, "down": 0.0, "hit": 0.0, "herbs": 0.0}
	var hits := 0
	var battles := 0
	for choice in _choices():
		for t in range(TRIALS):
			var core = Battle.new()
			var foe := golem.duplicate(true)
			foe.max_hp = foe.hp; foe.is_enemy = true
			core.setup(_party(level, choice if free else [FIRE, "spell.heal"], free), [foe], 1000 + battles, {"type": "all_enemies_defeated"})
			var stock := herbs
			var rounds := 1
			var done := ""
			while done == "" and rounds <= 40:
				var id: String = core.next_actor_id()
				if id == "":
					core.start_round(); rounds += 1; continue
				var command := {}
				if id.begins_with("student."):
					command = _choose(core, id, policy, stock)
					if command.get("type", "") == "item": stock -= 1
				for e in core.act(id, command):
					if e.type == "victory": done = "win"
					elif e.type == "defeat_party": done = "lose"
					elif e.type == "damage" and not str(e.target_id).begins_with("student."): pass
					elif e.type == "damage":
						total.hit += e.amount; hits += 1
					elif e.type in ["unavailable", "no_target"]: push_error("policy chose a command that does nothing: %s %s" % [id, command])
			battles += 1
			total.win += 1.0 if done == "win" else 0.0
			total.wipe += 1.0 if done == "lose" else 0.0
			total.rounds += rounds
			total.down += core.party.filter(func(p): return int(p.hp) <= 0).size()
			total.herbs += herbs - stock
	for key in ["win", "wipe", "rounds", "down", "herbs"]: total[key] /= battles
	total.hit /= maxi(1, hits)
	return total

func _incoming(foe: Dictionary, target: Dictionary) -> int:
	return maxi(1, roundi(float(foe.get("attack_max", foe.attack)) * Battle.stat_of(foe, "attack")) - int(Battle.stat_of(target, "defense")))

func _cast(actor: Dictionary, id: String, target := "") -> Dictionary:
	var command := Battle.spell_command(spells[id])
	command.target_id = target
	return command

func _can(actor: Dictionary, id: String) -> bool:
	return actor.spells.has(id) and int(actor.mp) >= int(spells[id].mp_cost)

# Whether a spell would still change something on any of these.
func _adds(id: String, targets: Array) -> bool:
	for target in targets:
		for stat in spells[id].get("mods", {"attack": spells[id].power}):
			var value := float(spells[id].get("mods", {"attack": spells[id].power})[stat])
			var neutral := 1.0 if stat == "attack" else 0.0
			var current := float(target.get("mod_up" if value > neutral else "mod_down", {}).get(stat, neutral))
			if (value > neutral and value > current) or (value < neutral and value < current): return true
	return false

# What a blow with this command does on average.
func _expected(core, actor: Dictionary, foe: Dictionary, id: String) -> float:
	var magic := id != ""
	var power := float(actor.attack)
	if magic: power = float(spells[id].power) + floorf(maxf(0.0, Battle.stat_of(actor, "magic") - 10.0) * float(spells[id].magic_coef))
	var element := str(spells[id].element) if magic else "physical"
	var multiplier := 1.0 if magic else Battle.stat_of(actor, "attack") # as BattleCore (slice 3.26)
	var through := roundf(power * multiplier) - Battle.stat_of(foe, "defense" if element == "physical" else "mdef")
	return maxf(1.0, through if magic else roundf(through * Battle.PARTY_ATTACK_SCALE)) # as BattleCore (slice 3.29)

func _strike(core, actor: Dictionary, foe: Dictionary, with_magic: bool) -> Dictionary:
	var best := ""
	var damage := _expected(core, actor, foe, "")
	if with_magic:
		for id in actor.spells:
			if not str(spells[id].element) in ["fire", "water", "wind", "ice", "thunder"] or not _can(actor, id): continue
			var d := _expected(core, actor, foe, id)
			if d > damage: damage = d; best = id
	if best == "": return {"type": "attack", "target_id": foe.id, "power": actor.attack, "element": "physical"}
	return _cast(actor, best, foe.id)

func _choose(core, id: String, policy: String, herbs: int) -> Dictionary:
	var actor: Dictionary = core._find(id)
	var foe: Dictionary = core.enemies[0]
	var allies: Array = core.party.filter(func(p): return int(p.hp) > 0)
	var falls := func(p): return int(p.hp) <= _incoming(foe, p) # the next blow would fell them
	var low: Array = allies.filter(func(p): return float(p.hp) / float(p.max_hp) < 0.5 or falls.call(p))
	low.sort_custom(func(a, b): return int(a.hp) < int(b.hp))
	if not low.is_empty() and policy != "swing":
		var hurt: Array = allies.filter(func(p): return int(p.max_hp) - int(p.hp) >= 12)
		if policy == "plan" and hurt.size() >= 2 and _can(actor, "spell.heal_circle"): return _cast(actor, "spell.heal_circle")
		if _can(actor, "spell.heal"): return _cast(actor, "spell.heal", low[0].id)
	# a herb for someone close to falling (the next blow or two)
	if herbs > 0 and not low.is_empty() and (float(low[0].hp) / float(low[0].max_hp) < 0.35 or falls.call(low[0])):
		return {"type": "item", "target_id": low[0].id, "power": herb_power, "element": "heal"}
	if policy == "plan":
		# Ben and Chloe set up first; the hero adds what the others have not made stronger.
		var order: Array = ["spell.armor_break", "spell.power_down", "spell.protect", "spell.multi_boost"] if id != "student.0" else ["spell.mirage", "spell.power_down", "spell.armor_break", "spell.shield", "spell.protect", "spell.soften", "spell.foresight", "spell.boost", "spell.multi_boost", "spell.slow"]
		for spell_id in order:
			if not _can(actor, spell_id): continue
			var spec: Dictionary = spells[spell_id]
			var targets: Array = allies if spec.target == "all_allies" else ([actor] if spec.target == "self" else ([foe] if spec.target == "single" else [low[0] if not low.is_empty() else allies[0]]))
			if _adds(spell_id, targets): return _cast(actor, spell_id, "" if spec.target in ["all_allies", "self"] else targets[0].id)
		if id == "student.1":
			for friend in [core.party[0], core.party[2]]:
				if int(friend.hp) > 0 and _can(actor, "spell.boost") and _adds("spell.boost", [friend]) and int(actor.mp) >= 20: return _cast(actor, "spell.boost", friend.id)
			# Ben keeps his magic for healing
			return _strike(core, actor, foe, int(actor.mp) >= 24)
		if _can(actor, "spell.mana_share"):
			var ben: Dictionary = core.party[1]
			if int(ben.hp) > 0 and int(ben.mp) < 8: return _cast(actor, "spell.mana_share", ben.id)
	if policy == "blunt" and id == "student.1": return _strike(core, actor, foe, int(actor.mp) >= 16)
	return _strike(core, actor, foe, policy != "swing")
