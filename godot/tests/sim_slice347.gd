extends SceneTree
# Tournament balance simulation using BattleCore, 500 full-health duels per round.
#   godot --headless --path godot --script res://tests/sim_slice347.gd

const Battle = preload("res://scripts/core/battle_core.gd")
const State = preload("res://scripts/core/game_state.gd")
const TRIALS := 500
const LEVEL := 9
const COMPANION_LEVEL := 8 # companions are not raised on the way back
const KNOWN := ["spell.fire_1", "spell.heal", "spell.ice_needle", "spell.power_down"]
# What each companion knows by the tournament: both lesson spells, the assembly's and the two companion events (all required).
const COMPANION_SPELLS := {
	1: ["spell.fire_1", "spell.heal", "spell.wind_bird", "spell.heal_circle", "spell.multi_boost", "spell.boost", "spell.protect"],
	2: ["spell.fire_1", "spell.heal", "spell.ice_needle", "spell.slow", "spell.power_down", "spell.armor_break", "spell.thunder"]}
const Electives = preload("res://scripts/core/electives.gd")
const IDS := ["enemy.tm_rikka", "enemy.tm_toma", "enemy.tm_ben", "enemy.tm_chloe", "enemy.tm_roy", "enemy.tm_luke"]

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
		var hp_left := 0.0
		var used := {"debuff": 0, "heal": 0, "item": 0, "blow": 0, "spell": 0}
		for trial in range(TRIALS):
			var core = Battle.new()
			var hero := _hero()
			var enemy: Dictionary = _foe(IDS[round_index])
			core.setup([hero], [enemy], 347000 + round_index * TRIALS + trial, {"type": "tournament"})
			var result := _duel(core, used)
			if result.win: wins += 1
			rounds_total += result.rounds
			hp_left += float(core.party[0].hp) / core.party[0].max_hp
		var rate := float(wins) / TRIALS
		rates.append(rate)
		print("round %d %-14s win %5.1f%% average %4.1f turns, HP left %3.0f%%" % [round_index + 1, str(enemies[IDS[round_index]].name), rate * 100.0, float(rounds_total) / TRIALS, hp_left / TRIALS * 100.0])
		var per := []
		for key in used: per.append("%s %.2f" % [key, float(used[key]) / TRIALS])
		print("    foe per duel: ", ", ".join(per))
	var allowed: Array = Electives.SPELLS.keys() + ["spell.heal"]
	for id in IDS:
		var book: Array = _foe(id).get("spells", [])
		_check("%s only casts first-chapter spells" % id, book.all(func(spell_id): return allowed.has(spell_id)))
	_check("the final is the hardest opponent", rates[5] < rates[4] and rates[5] < rates[2] and rates[5] < rates[3])
	print("Slice 3.47 tournament simulation done: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)

func _json(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func _hero() -> Dictionary:
	var hero := _member(0, "アリス", KNOWN)
	hero.equipment = {"staff": "equip.staff_middle", "robe": "equip.robe_middle", "accessory": ""}
	return hero

func _member(index: int, name: String, known: Array, level := LEVEL) -> Dictionary:
	var max_hp: int = [20, 22, 17][index] + 4 * (level - 1)
	var member := {
		"id": "student.%d" % index, "name": name, "level": level, "hp": max_hp, "max_hp": max_hp,
		"mp": 40 + 3 * (level - 1), "max_mp": 40 + 3 * (level - 1),
		"attack": 12 + level - 1, "defense": 4, "mdef": 4, "speed": 10 - index,
		"magic": State.START_MAGIC + level - 1, "spells": known,
		"equipment": {"staff": "equip.staff_student", "robe": "equip.robe_student", "accessory": ""}
	}
	for attained in range(2, level + 1):
		if attained % 2 == 0: member.mdef += 1
		if attained % 3 == 1: member.defense += 1
	return member

func _foe(id: String) -> Dictionary:
	var foe: Dictionary = enemies[id].duplicate(true)
	if foe.has("member"):
		var index := int(foe.member)
		foe = Battle.member_copy(foe, _member(index, str(foe.name), COMPANION_SPELLS[index], COMPANION_LEVEL))
	foe["max_hp"] = foe.hp
	foe["is_enemy"] = true
	foe["smart"] = true
	foe["book"] = foe.get("spells", []).map(func(spell_id): return spells[spell_id])
	return foe

func _duel(core, used: Dictionary) -> Dictionary:
	var rounds := 1
	var power_downs := 0 # a sensible player gives up on the debuff war after two tries (slice 3.58d2)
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
			elif power_downs < 2 and Battle.stage_of(core.enemies[0], "magic") >= 0 and int(hero.mp) >= int(spells["spell.power_down"].mp_cost):
				power_downs += 1
				command = Battle.spell_command(spells["spell.power_down"])
				command.target_id = str(core.enemies[0].id)
			elif int(hero.mp) >= int(spells["spell.ice_needle"].mp_cost):
				command = Battle.spell_command(spells["spell.ice_needle"])
				command.target_id = str(core.enemies[0].id)
			else:
				command = {"type": "attack", "target_id": str(core.enemies[0].id), "power": int(hero.attack), "element": "physical"}
		var events: Array = core.act(id, command)
		if id != "student.0": _count(events, used)
		for event in events:
			if event.type == "victory": return {"win": true, "rounds": rounds}
			if event.type == "defeat_party": return {"win": false, "rounds": rounds}
	return {"win": false, "rounds": rounds}

func _count(events: Array, used: Dictionary) -> void:
	for event in events:
		var action := str(event.get("action", ""))
		if event.type == "debuff": used.debuff += 1
		elif event.type == "heal": used["item" if action == "item" else "heal"] += 1
		elif event.type == "damage": used["spell" if action == "spell" else "blow"] += 1

func _check(label: String, ok: bool) -> void:
	print(("PASS: " if ok else "FAIL: ") + label)
	if not ok: failures += 1
