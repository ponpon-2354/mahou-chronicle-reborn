extends SceneTree
# Slice 4.53 (B4): win-rate curves for the late chapter-1 bosses by party level, with a
# standard spell-using strategy. Prints rates only; the judgement lives in the report.
#   godot --headless --path godot --script res://tests/sim_slice453.gd
const Battle = preload("res://scripts/core/battle_core.gd")
const State = preload("res://scripts/core/game_state.gd")
const TRIALS := 300

var spells: Dictionary = {}
var ch01: Dictionary = {}
var tournament: Dictionary = {}

func _initialize() -> void:
	for spell in _json("res://data/spells/basics.json"): spells[spell.id] = spell
	for rec in _json("res://data/enemies/ch01.json"): ch01[rec.id] = rec
	for rec in _json("res://data/enemies/tournament.json"): tournament[rec.id] = rec
	print("== treant (party of 3, trek) ==")
	for level in [8, 9, 10, 11, 12]:
		_rate("treant Lv%d" % level, _treant_rate(level))
	print("== mira exam (party of 3, win at 20% HP) ==")
	for level in [9, 10, 11, 12, 13]:
		_rate("mira Lv%d" % level, _mira_rate(level))
	print("== luke final (hero solo) ==")
	for level in [7, 8, 9, 10, 11]:
		_rate("luke Lv%d" % level, _luke_rate(level))
	quit(0)

func _rate(label: String, rate: float) -> void:
	print("%s win %5.1f%%" % [label, rate * 100.0])

func _json(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func _member(index: int, level: int, known: Array) -> Dictionary:
	var max_hp: int = [20, 22, 17][index] + 4 * (level - 1)
	var member := {
		"id": "student.%d" % index, "name": "M%d" % index, "level": level, "hp": max_hp, "max_hp": max_hp,
		"mp": 40 + 3 * (level - 1), "max_mp": 40 + 3 * (level - 1),
		"attack": 12 + level - 1, "defense": 4, "mdef": 4, "speed": 10 - index,
		"magic": State.START_MAGIC + level - 1, "spells": known,
		"equipment": {"staff": "equip.staff_middle", "robe": "equip.robe_middle", "accessory": ""}}
	for attained in range(2, level + 1):
		if attained % 2 == 0:
			member.mdef += 1
			member.speed += 1 # slice 462
		if attained % 3 == 1: member.defense += 1
	return member

func _party(level: int) -> Array:
	return [
		_member(0, level, ["spell.fire_1", "spell.heal", "spell.power_down", "spell.boost", "spell.ice_needle"]),
		_member(1, level, ["spell.heal", "spell.heal_circle", "spell.wind_bird", "spell.shield"]),
		_member(2, level, ["spell.ice_needle", "spell.thunder", "spell.power_down", "spell.slow", "spell.armor_break"])]

func _book(ids: Array) -> Array:
	return ids.map(func(spell_id): return spells[spell_id])

# A standard, spell-using way to fight: heal the hurt, lower the boss's magic once,
# boost once, then lean on the best damage spells.
func _party_command(core, id: String, flags: Dictionary) -> Dictionary:
	var me: Dictionary = core._find(id)
	var boss: Dictionary = core.enemies[0]
	var idx := int(id.get_slice(".", 1))
	var cast := func(spell_id: String, target_id: String) -> Dictionary:
		var command := Battle.spell_command(spells[spell_id])
		command.target_id = target_id
		return command
	if idx == 1: # Ben keeps the party standing
		var hurt: Array = core.party.filter(func(m): return int(m.hp) > 0 and float(m.hp) / float(m.max_hp) < 0.75)
		var lowest: Dictionary = {}
		for m in core.party:
			if int(m.hp) > 0 and (lowest.is_empty() or int(m.hp) * int(lowest.max_hp) < int(lowest.hp) * int(m.max_hp)): lowest = m
		if not lowest.is_empty() and float(lowest.hp) / float(lowest.max_hp) < 0.55:
			if hurt.size() >= 2 and int(me.mp) >= 9: return cast.call("spell.heal_circle", str(me.id))
			if int(me.mp) >= 4: return cast.call("spell.heal", str(lowest.id))
		if int(me.mp) >= 3: return cast.call("spell.wind_bird", str(boss.id))
	elif idx == 2: # Chloe opens with Down, then Thunder
		if not flags.get("downed", false) and int(me.mp) >= 5:
			flags["downed"] = true
			return cast.call("spell.power_down", str(boss.id))
		if int(me.mp) >= 5: return cast.call("spell.thunder", str(boss.id))
		if int(me.mp) >= 3: return cast.call("spell.ice_needle", str(boss.id))
	else: # the hero boosts once, then Fire
		if float(me.hp) / float(me.max_hp) < 0.35 and int(me.mp) >= 4: return cast.call("spell.heal", str(me.id))
		if not flags.get("boosted", false) and int(me.mp) >= 4:
			flags["boosted"] = true
			return cast.call("spell.boost", str(me.id))
		if int(me.mp) >= 3: return cast.call("spell.fire_1", str(boss.id))
	return {"type": "attack", "target_id": str(boss.id), "power": int(me.attack), "element": "physical"}

func _fight(core, solo := false) -> bool:
	var flags := {}
	var rounds := 1
	while rounds <= 80:
		var id: String = core.next_actor_id()
		if id.is_empty():
			core.start_round()
			rounds += 1
			continue
		var command: Dictionary = {}
		if not solo or id == "student.0":
			if id.begins_with("student."): command = _party_command(core, id, flags)
		var events: Array = core.act(id, command)
		for event in events:
			if event.type == "victory": return true
			if event.type == "defeat_party": return false
	return false

func _treant_rate(level: int) -> float:
	var wins := 0
	for trial in range(TRIALS):
		var treant: Dictionary = ch01["enemy.elder_treant"].duplicate(true)
		treant["max_hp"] = int(treant.hp)
		treant["is_enemy"] = true
		treant["book"] = _book(["spell.wind_bird"])
		treant["summon_record"] = ch01["enemy.root_sprite"].duplicate(true)
		var core = Battle.new()
		core.setup(_party(level), [treant], 453100 + level * TRIALS + trial, {"type": "trek", "no_escape": true})
		if _fight(core): wins += 1
	return float(wins) / TRIALS

func _mira_rate(level: int) -> float:
	var wins := 0
	for trial in range(TRIALS):
		var mira: Dictionary = ch01["enemy.teacher_mira"].duplicate(true)
		mira["max_hp"] = int(mira.hp)
		mira["is_enemy"] = true
		mira["book"] = _book(mira.get("spells", []))
		var core = Battle.new()
		core.setup(_party(level), [mira], 453200 + level * TRIALS + trial, {"type": "enemy_hp_ratio", "ratio": 0.2})
		if _fight(core): wins += 1
	return float(wins) / TRIALS

func _luke_rate(level: int) -> float:
	var wins := 0
	for trial in range(TRIALS):
		var luke: Dictionary = tournament["enemy.tm_luke"].duplicate(true)
		luke["max_hp"] = int(luke.hp)
		luke["is_enemy"] = true
		luke["book"] = _book(luke.get("spells", []))
		var hero := _member(0, level, ["spell.fire_1", "spell.heal", "spell.ice_needle", "spell.power_down"])
		var core = Battle.new()
		core.setup([hero], [luke], 453300 + level * TRIALS + trial, {"type": "tournament"})
		if _fight(core, true): wins += 1
	return float(wins) / TRIALS
