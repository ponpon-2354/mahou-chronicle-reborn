extends SceneTree
# Tournament balance simulation using BattleCore, 500 full-health duels per round.
#   godot --headless --path godot --script res://tests/sim_slice347.gd

const Battle = preload("res://scripts/core/battle_core.gd")
const State = preload("res://scripts/core/game_state.gd")
const TRIALS := 500
const LEVEL := 7
const KNOWN := ["spell.fire_1", "spell.heal", "spell.ice_needle", "spell.power_down"]
const IDS := ["enemy.tm_rikka", "enemy.tm_toma", "enemy.tm_ben", "enemy.tm_chloe", "enemy.tm_sera", "enemy.tm_gareth"]

var spells: Dictionary = {}
var enemies: Dictionary = {}
var failures := 0

func _initialize() -> void:
	for spell in _json("res://data/spells/basics.json"): spells[spell.id] = spell
	for enemy in _json("res://data/enemies/tournament.json"): enemies[enemy.id] = enemy
	var rates: Array[float] = []
	for round_index in range(IDS.size()):
		var wins := 0
		var rounds_total := 0
		for trial in range(TRIALS):
			var core = Battle.new()
			var hero := _hero()
			var enemy: Dictionary = _foe(IDS[round_index])
			core.setup([hero], [enemy], 347000 + round_index * TRIALS + trial, {"type": "tournament"})
			var result := _duel(core)
			if result.win: wins += 1
			rounds_total += result.rounds
		var rate := float(wins) / TRIALS
		rates.append(rate)
		print("round %d %-14s win %5.1f%% average %4.1f turns" % [round_index + 1, str(enemies[IDS[round_index]].name), rate * 100.0, float(rounds_total) / TRIALS])
	_check("the final is the hardest opponent", rates[5] < rates[4] and rates[5] < rates[2] and rates[5] < rates[3])
	print("Slice 3.47 tournament simulation done: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)

func _json(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func _hero() -> Dictionary:
	return _member(0, "アリス", KNOWN)

func _member(index: int, name: String, known: Array) -> Dictionary:
	var max_hp: int = [20, 22, 17][index] + 4 * (LEVEL - 1)
	var member := {
		"id": "student.%d" % index, "name": name, "level": LEVEL, "hp": max_hp, "max_hp": max_hp,
		"mp": 40 + 3 * (LEVEL - 1), "max_mp": 40 + 3 * (LEVEL - 1),
		"attack": 12 + LEVEL - 1, "defense": 4, "mdef": 4, "speed": 10 - index,
		"magic": State.START_MAGIC + LEVEL - 1, "spells": known,
		"equipment": {"staff": "equip.staff_student", "robe": "equip.robe_student", "accessory": ""}
	}
	for attained in range(2, LEVEL + 1):
		if attained % 2 == 0: member.mdef += 1
		if attained % 3 == 1: member.defense += 1
	return member

func _foe(id: String) -> Dictionary:
	var foe: Dictionary = enemies[id].duplicate(true)
	if foe.has("member"):
		var index := int(foe.member)
		var known := ["spell.heal", "spell.shield", "spell.power_up", "spell.wind_bird"] if index == 1 else ["spell.power_down", "spell.armor_break", "spell.thunder"]
		foe = _member(index, str(foe.name), known)
		foe.hp = maxi(1, int(foe.hp) + int(enemies[id].get("hp_bonus", 0)))
	foe["max_hp"] = foe.hp
	foe["is_enemy"] = true
	foe["smart"] = true
	foe["book"] = foe.get("spells", []).map(func(spell_id): return spells[spell_id])
	if id == "enemy.tm_ben":
		foe.spells = ["spell.heal", "spell.shield", "spell.power_up", "spell.wind_bird"]
		foe.book = foe.spells.map(func(spell_id): return spells[spell_id])
	elif id == "enemy.tm_chloe":
		foe.spells = ["spell.power_down", "spell.armor_break", "spell.thunder"]
		foe.book = foe.spells.map(func(spell_id): return spells[spell_id])
	return foe

func _duel(core) -> Dictionary:
	var rounds := 1
	while rounds <= 60:
		var id: String = core.next_actor_id()
		if id.is_empty():
			core.start_round()
			rounds += 1
			continue
		var command: Dictionary = {}
		if id == "student.0":
			var hero: Dictionary = core.party[0]
			if float(hero.hp) / hero.max_hp < 0.4 and int(hero.mp) >= 4:
				command = Battle.spell_command(spells["spell.heal"])
				command.target_id = "student.0"
			elif not core.enemies[0].get("mod_down", {}).has("attack") and int(hero.mp) >= int(spells["spell.power_down"].mp_cost):
				command = Battle.spell_command(spells["spell.power_down"])
				command.target_id = str(core.enemies[0].id)
			elif int(hero.mp) >= int(spells["spell.ice_needle"].mp_cost):
				command = Battle.spell_command(spells["spell.ice_needle"])
				command.target_id = str(core.enemies[0].id)
			else:
				command = {"type": "attack", "target_id": str(core.enemies[0].id), "power": int(hero.attack), "element": "physical"}
		for event in core.act(id, command):
			if event.type == "victory": return {"win": true, "rounds": rounds}
			if event.type == "defeat_party": return {"win": false, "rounds": rounds}
	return {"win": false, "rounds": rounds}

func _check(label: String, ok: bool) -> void:
	print(("PASS: " if ok else "FAIL: ") + label)
	if not ok: failures += 1
