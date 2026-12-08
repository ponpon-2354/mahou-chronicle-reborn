extends SceneTree
# Slice 4.48: poison and the poison snake (Chiba, 2026-12-08). The snake lives in the academy
# forest; its plain bite poisons 15% of the time; poison bites for max_hp/16 at the end of the
# victim's own turn, can finish them, outlasts the battle, and the antidote herb cures it.
# Run: godot --headless --path godot --script res://tests/drive_slice448.gd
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

func _snake(chance: float) -> Dictionary:
	var snake := _record("res://data/enemies/ch01.json", "enemy.poison_snake")
	snake["max_hp"] = int(snake.hp)
	snake["is_enemy"] = true
	snake["poison_chance"] = chance
	snake["book"] = []
	return snake

func _party() -> Array:
	var party: Array = []
	for i in range(3):
		party.append({"id": "hero%d" % i, "name": "H%d" % i, "hp": 160, "max_hp": 160, "mp": 50, "max_mp": 50, "attack": 10, "defense": 30, "mdef": 30, "speed": 9, "is_enemy": false, "spells": [], "stages": {}})
	return party

func _run() -> void:
	# The record itself, as Chiba specified it.
	var rec := _record("res://data/enemies/ch01.json", "enemy.poison_snake")
	_check("record: poison snake exists", not rec.is_empty())
	_check("record: resistances ice 1.5 / fire 1.25 / water 0.75", float(rec.get("resistances", {}).get("ice", 0)) == 1.5 and float(rec.get("resistances", {}).get("fire", 0)) == 1.25 and float(rec.get("resistances", {}).get("water", 0)) == 0.75)
	_check("record: poison chance is 15%", float(rec.get("poison_chance", 0)) == 0.15)
	var enc = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/encounters.json"))
	_check("encounters: the snake is in the forest", enc is Dictionary and "enemy.poison_snake" in enc.get("forest", []) and "enemy.poison_snake" in enc.get("forest_deep", []) and "enemy.poison_snake" in enc.get("forest_heart", []))

	# A bite that always poisons: the member is poisoned and the event says so.
	var core = BattleCoreScript.new()
	core.setup(_party(), [_snake(1.0)], 777, {})
	var events: Array = core.act("enemy.poison_snake", {"type": "attack"})
	_check("bite: a poisoned event fires", events.any(func(e): return str(e.get("type", "")) == "poisoned"))
	_check("bite: the bitten member is poisoned", core.party.any(func(m): return bool(m.get("poisoned", false))))

	# The end of the victim's own turn: a fixed 5 damage from the poison (slice 4.56).
	var victim: Dictionary = {}
	for m in core.party:
		if bool(m.get("poisoned", false)): victim = m
	var hp_before := int(victim.hp)
	events = core.act(str(victim.id), {"type": "defend"})
	_check("tick: poison damage event of 5", events.any(func(e): return str(e.get("type", "")) == "poison_damage" and int(e.get("amount", 0)) == 5))
	_check("tick: HP fell by the poison only", int(victim.hp) == hp_before - 5)

	# The antidote cures, in battle, through the item command.
	events = core.act(str(victim.id), {"type": "item", "element": "cure_poison", "target_id": str(victim.id), "item_id": "item.antidote_herb"})
	_check("antidote: cure event fires", events.any(func(e): return str(e.get("type", "")) == "cure_poison"))
	_check("antidote: no longer poisoned", not bool(victim.get("poisoned", false)))

	# Poison can finish a member.
	var core2 = BattleCoreScript.new()
	var party2 := _party()
	party2[0]["poisoned"] = true
	party2[0]["hp"] = 5
	core2.setup(party2, [_snake(0.0)], 778, {})
	events = core2.act("hero0", {"type": "defend"})
	_check("tick: poison can defeat", int(core2.party[0].hp) == 0 and events.any(func(e): return str(e.get("type", "")) == "defeat"))

	# Slice 4.56: the antidote spell. Record: MP 3, cure_poison, one ally.
	var antidote := _record("res://data/spells/basics.json", "spell.antidote")
	_check("antidote record: MP 3", int(antidote.get("mp_cost", 0)) == 3)
	_check("antidote record: element cure_poison and one ally", str(antidote.get("element", "")) == "cure_poison" and str(antidote.get("target", "")) == "ally")
	# Category: the spell menu shows it under 回復 (recover).
	_check("antidote category: recover", BattleCoreScript.spell_category(antidote) == "recover")
	_check("antidote order: after multi heal, last of the recover block", BattleCoreScript.spell_order_index("spell.antidote") == BattleCoreScript.spell_order_index("spell.heal_circle") + 2)
	# Ben learns it in the first term (the list is his learn order).
	var ElectivesScript = preload("res://scripts/core/electives.gd")
	_check("ben: antidote in his first-term spell list", ElectivesScript.COMPANION_SPELLS[1].has("spell.antidote"))
	_check("hero: antidote is an elective under healing", str(ElectivesScript.SPELLS["spell.antidote"][0]) == "healing")

	# Cast in battle: two members poisoned; the caster cures only the target.
	var core3 = BattleCoreScript.new()
	var party3 := _party()
	party3[0]["poisoned"] = true
	party3[1]["poisoned"] = true
	core3.double_chance_override = 0.0
	core3.setup(party3, [_snake(0.0)], 779, {})
	var cast := BattleCoreScript.spell_command(antidote)
	cast["target_id"] = "hero0"
	var mp_before := int(core3.party[2].mp)
	var caster_mp_before := int(core3.party[0].mp)
	events = core3.act("hero0", cast)
	_check("cast: cure event fires for the target", events.any(func(e): return str(e.get("type", "")) == "cure_poison" and str(e.get("target_id", "")) == "hero0"))
	_check("cast: caster MP fell by 3", int(core3.party[0].mp) == caster_mp_before - 3)
	_check("cast: the target is no longer poisoned", not bool(core3.party[0].get("poisoned", false)))
	_check("cast: the other poisoned member stays poisoned", bool(core3.party[1].get("poisoned", false)))
	_check("cast: a third member's MP is untouched", int(core3.party[2].mp) == mp_before)

	print("DONE failures=", failures)
	quit(failures)
