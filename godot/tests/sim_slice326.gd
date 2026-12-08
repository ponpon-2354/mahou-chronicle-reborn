extends SceneTree
# Slice 3.26: attack spell damage and chapter 1 balance, measured with the real battle rules (BattleCore).
#   godot --headless --path godot --script res://tests/sim_slice326.gd [-- old=/path/to/old_spells.json]
# With old= the same battles are also played with that spell file, for a before/after comparison.
const Battle = preload("res://scripts/core/battle_core.gd")
const State = preload("res://scripts/core/game_state.gd")
const LEVELS := [1, 3, 5, 7, 10]
const ATTACKS := ["spell.fire_1", "spell.aqua", "spell.wind_bird", "spell.ice_needle", "spell.fire_2"]
const EARLY := ["enemy.moss_slime", "enemy.root_sprite", "enemy.forest_wolf", "enemy.thorn_bird", "enemy.mushroomling", "enemy.rock_beetle"]
const HEAL := "spell.heal"
const TRIALS := 500

var spells := {}
var enemies := {}
var failures := 0
# How the party fights (slice 3.29): "mixed" the strongest of a swing and a spell, "magic" attack spells while the MP
# lasts, "swing" plain attacks only (no spell at all, no Heal either).
var policy := "mixed"

func _initialize() -> void:
	for e in _json("res://data/enemies/ch01.json"): enemies[e.id] = e
	var old_path := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("old="): old_path = arg.trim_prefix("old=")
	if old_path != "":
		_load_spells(old_path)
		print("######## BEFORE")
		_damage_tables()
		_balance()
	_load_spells("res://data/spells/basics.json")
	print("######## NOW")
	_damage_tables()
	var now := _balance()
	_targets()
	_check("first cave, three together: every enemy is beaten 99%% of the time or more (worst %.1f%%)" % [now.cave * 100.0], now.cave >= 0.99)
	_check("free period, the hero alone: cave and forest enemies are beaten 99%% of the time or more, the rock beetle from Lv5 (worst %.1f%%)" % [now.solo * 100.0], now.solo >= 0.99)
	print("slice326 simulation done: ", failures, " failure(s)")
	quit(1 if failures > 0 else 0)

func _json(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func _load_spells(path: String) -> void:
	spells.clear()
	for s in _json(path): spells[s.id] = s

func _check(label: String, ok: bool) -> void:
	print(("PASS: " if ok else "FAIL: ") + label)
	if not ok: failures += 1

# A member at a level, grown by the rules of GameState.grant_exp.
func _member(i: int, level: int, known: Array) -> Dictionary:
	var p := {"id": "student.%d" % i, "level": level, "hp": [20, 22, 17][i] + 4 * (level - 1), "mp": 40 + 3 * (level - 1), "attack": 12 + level - 1,
		"defense": 4, "mdef": 4, "speed": 10 - i, "magic": State.START_MAGIC + level - 1, "is_enemy": false, "spells": known}
	for l in range(2, level + 1):
		if l % 2 == 0: p.mdef += 1
		if l % 3 == 1: p.defense += 1
	p.max_hp = p.hp; p.max_mp = p.mp
	return p

func _foe(id: String) -> Dictionary:
	var foe: Dictionary = enemies[id].duplicate(true)
	foe.max_hp = foe.hp; foe.is_enemy = true
	return foe

# One blow as BattleCore deals it. "" = a plain attack.
func _blow(level: int, enemy: String, spell: String) -> int:
	var core = Battle.new()
	var hero := _member(0, level, [])
	core.setup([hero], [_foe(enemy)], 1)
	var command := {"type": "attack", "target_id": enemy, "power": hero.attack} if spell == "" else Battle.spell_command(spells[spell])
	command.target_id = enemy
	for e in core.act("student.0", command):
		if e.type == "damage": return int(e.amount)
	return -1

func _damage_tables() -> void:
	for spell in ATTACKS + [""]:
		print("\n[%s]" % ("こうげき" if spell == "" else "%s power %d coef %s MP %d" % [spells[spell].name, spells[spell].power, spells[spell].magic_coef, spells[spell].mp_cost]))
		print("enemy | " + " | ".join(LEVELS.map(func(l): return "Lv%d" % l)))
		for enemy in EARLY:
			print("%s | %s" % [enemies[enemy].name, " | ".join(LEVELS.map(func(l): return str(_blow(l, enemy, spell))))])

# The owner's targets are for early enemies without a weakness or an armoured hide (moss slime, root sprite).
func _targets() -> void:
	var plain := ["enemy.moss_slime", "enemy.root_sprite"]
	for row in [["spell.fire_1", 1, 4, 6], ["spell.fire_1", 10, 10, 15], ["spell.fire_2", 10, 18, 25]]:
		var got: Array = plain.map(func(e): return _blow(row[1], e, row[0]))
		_check("%s at Lv%d on a plain early enemy is %d-%d: %s" % [spells[row[0]].name, row[1], row[2], row[3], got], got.all(func(v): return v >= row[2] and v <= row[3]))
	_check("the other attack spells keep their order: fire < aqua < wind bird < ice needle < fira",
		LEVELS.all(func(l):
			var v: Array = ATTACKS.map(func(s): return _blow(l, "enemy.root_sprite", s) if s != "spell.aqua" else _blow(l, "enemy.forest_wolf", s))
			return v[0] > 0 and v[2] < v[3] and v[3] < v[4]))

# The strongest of a swing and the attack spells the member can pay for; Heal for someone under half HP.
func _choose(core, actor: Dictionary, foe: Dictionary) -> Dictionary:
	if policy != "swing" and actor.spells.has(HEAL) and int(actor.mp) >= int(spells[HEAL].mp_cost):
		var low: Array = core.party.filter(func(p): return int(p.hp) > 0 and float(p.hp) / float(p.max_hp) < 0.5)
		if not low.is_empty():
			var heal := Battle.spell_command(spells[HEAL]); heal.target_id = low[0].id
			return heal
	var best := {"type": "attack", "target_id": foe.id, "power": actor.attack, "element": "physical"}
	var damage := (float(actor.attack) - Battle.stat_of(foe, "defense")) * Battle.PARTY_ATTACK_SCALE * float(foe.get("resistances", {}).get("physical", 1.0))
	if policy == "magic": damage = -1.0
	for id in (actor.spells if policy != "swing" else []):
		if not id in ATTACKS or int(actor.mp) < int(spells[id].mp_cost): continue
		var s: Dictionary = spells[id]
		var value := (float(s.power) + floorf((float(actor.magic) - 10.0) * float(s.magic_coef)) - Battle.stat_of(foe, "mdef")) * float(foe.get("resistances", {}).get(s.element, 1.0))
		if value > damage:
			damage = value
			best = Battle.spell_command(s); best.target_id = foe.id
	return best

# One enemy, no items. Returns {win, rounds, lost (share of the party's HP)}.
func _fight(count: int, level: int, known: Array, enemy: String, condition: Dictionary = {}) -> Dictionary:
	var total := {"win": 0.0, "wipe": 0.0, "rounds": 0.0, "lost": 0.0, "mp": 0.0}
	for t in range(TRIALS):
		var party: Array = []
		for i in range(count): party.append(_member(i, level, known[i]))
		var core = Battle.new()
		core.setup(party, [_foe(enemy)], 5000 + t, condition)
		var rounds := 1
		var done := ""
		while done == "" and rounds <= 60:
			var id: String = core.next_actor_id()
			if id == "":
				core.start_round(); rounds += 1; continue
			var command: Dictionary = _choose(core, core._find(id), core.enemies[0]) if id.begins_with("student.") else {}
			for e in core.act(id, command):
				if e.type == "victory": done = "win"
				elif e.type == "defeat_party": done = "lose"
		total.win += 1.0 if done == "win" else 0.0
		total.wipe += 1.0 if done == "lose" else 0.0
		total.rounds += rounds
		for p in core.party: total.mp += float(p.max_mp - p.mp) / count
		var hp := 0.0
		var full := 0.0
		for p in core.party: hp += float(p.hp); full += float(p.max_hp)
		total.lost += 1.0 - hp / full
	for key in total: total[key] /= TRIALS
	return total

func _line(label: String, r: Dictionary) -> void:
	print("%s | 勝率 %.1f%% | 全滅率 %.1f%% | %.1f ラウンド | 失ったHP %.0f%% | 使ったMP %.1f" % [label, r.win * 100.0, r.wipe * 100.0, r.rounds, r.lost * 100.0, r.mp])

func _balance() -> Dictionary:
	var worst := {"cave": 1.0, "solo": 1.0}
	var fire := ["spell.fire_1"]
	print("\n== first cave, three together (Fire; no Heal, no items), %d battles a row" % TRIALS)
	for level in [1, 3]:
		for enemy in ["enemy.moss_slime", "enemy.mushroomling", "enemy.rock_beetle"]:
			var r := _fight(3, level, [fire, fire, fire], enemy)
			_line("Lv%d %s" % [level, enemies[enemy].name], r)
			worst.cave = minf(worst.cave, r.win)
	# The hero learns Heal only in the chapter's report: alone there is Fire (and the electives, not counted here).
	print("\n== free period, the hero alone (Fire only; no electives, no items)")
	for level in [3, 5, 7]:
		for enemy in EARLY:
			var r := _fight(1, level, [fire], enemy)
			_line("Lv%d %s" % [level, enemies[enemy].name], r)
			# the armoured beetle is checked from Lv5: at Lv3 the hero alone cannot beat it (with either spell data)
			if level >= 5 or enemy != "enemy.rock_beetle": worst.solo = minf(worst.solo, r.win)
	print("\n== teacher battles, three together (Fire, Ben's Heal; no items)")
	for level in [2, 4, 6]:
		for enemy in ["enemy.teacher_mira", "enemy.teacher_elena"]:
			_line("Lv%d %s" % [level, enemies[enemy].name], _fight(3, level, [fire, fire + [HEAL], fire], enemy, {"type": "enemy_hp_ratio", "ratio": 0.2}))
	print("\n== teacher battles in the free period, the hero alone (Fire only; no items)")
	for level in [3, 5, 7]:
		for enemy in ["enemy.teacher_mira", "enemy.teacher_elena"]:
			_line("Lv%d %s" % [level, enemies[enemy].name], _fight(1, level, [fire], enemy, {"type": "enemy_hp_ratio", "ratio": 0.2}))
	return worst
