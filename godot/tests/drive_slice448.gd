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

	# The end of the victim's own turn: max_hp/16 = 10 damage from the poison.
	var victim: Dictionary = {}
	for m in core.party:
		if bool(m.get("poisoned", false)): victim = m
	var hp_before := int(victim.hp)
	events = core.act(str(victim.id), {"type": "defend"})
	_check("tick: poison damage event of 10", events.any(func(e): return str(e.get("type", "")) == "poison_damage" and int(e.get("amount", 0)) == 10))
	_check("tick: HP fell by the poison only", int(victim.hp) == hp_before - 10)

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

	print("DONE failures=", failures)
	quit(failures)
