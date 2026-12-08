extends SceneTree
# Slice 3.54, kept current with the stage system (slices 4.49/4.57): マルチダウン
# (spell.armor_break) lowers every enemy's magic-defense stage by 1; the other
# debuffs stay single-target. Debuff rolls are pinned so the checks are exact.
# 実行：godot --headless --path godot --script "res://tests/test_slice354.gd"（フォアグラウンド）

const BattleCoreScript = preload("res://scripts/core/battle_core.gd")
var failures := 0
var _spells := {}

func _initialize() -> void:
	for record in JSON.parse_string(FileAccess.get_file_as_string("res://data/spells/basics.json")): _spells[record.id] = record
	_run()
	print("SLICE354 DONE failures=%d" % failures)
	quit(1 if failures > 0 else 0)

func _check(label: String, passed: bool) -> void:
	print(("PASS: " if passed else "FAIL: ") + label)
	if not passed: failures += 1

# Lv5 party of three (magic 14, MP 52) against two enemies with mdef 10 and defense 10.
func _battle(foe_hp_two := 500):
	var party: Array = []
	for i in 3:
		party.append({"id":"p%d" % i, "level":5, "magic":14, "hp":10, "max_hp":100, "mp":52, "max_mp":52, "attack":16, "defense":5, "mdef":6, "speed":10 - i, "is_enemy":false})
	var foes: Array = []
	for i in 2:
		foes.append({"id":"e%d" % (i + 1), "hp":500 if i == 0 else foe_hp_two, "max_hp":500, "mp":30, "attack":20, "defense":10, "mdef":10, "speed":5, "is_enemy":true})
	var core = BattleCoreScript.new()
	core.debuff_roll_override = 0.0 # slice 4.57: debuffs are rolled by target; pin the roll to a hit
	core.setup(party, foes, 354)
	return core

func _cast(core, caster: String, spell_id: String, target: String) -> Array:
	var command: Dictionary = BattleCoreScript.spell_command(_spells[spell_id])
	command.target_id = target
	return core.act(caster, command)

func _run() -> void:
	_check("data: armor_break targets all, MP 4, mdef stage -1", _spells["spell.armor_break"].target == "all" and int(_spells["spell.armor_break"].mp_cost) == 4 and _spells["spell.armor_break"].mods.size() == 1 and int(_spells["spell.armor_break"].mods.mdef) == -1)

	var core = _battle()
	var mp_before := int(core.party[0].mp)
	var events := _cast(core, "p0", "spell.armor_break", "e1")
	var debuffs := events.filter(func(e): return e.type == "debuff")
	_check("armor_break: one debuff event naming both foes", debuffs.size() == 1 and debuffs[0].target_ids == ["e1", "e2"])
	_check("armor_break: both enemies at mdef stage -1", core.enemies.all(func(foe): return BattleCoreScript.stage_of(foe, "mdef") == -1))
	_check("armor_break: costs 4 MP once", int(core.party[0].mp) == mp_before - 4)
	_check("armor_break: physical defense untouched", core.enemies.all(func(foe): return BattleCoreScript.stage_of(foe, "defense") == 0))

	core = _battle(0)
	events = _cast(core, "p0", "spell.armor_break", "e1")
	debuffs = events.filter(func(e): return e.type == "debuff")
	_check("armor_break: a defeated foe is not named, the living one is", debuffs.size() == 1 and debuffs[0].target_ids == ["e1"] and BattleCoreScript.stage_of(core.enemies[0], "mdef") == -1)

	core = _battle()
	events = _cast(core, "p0", "spell.soften", "e2")
	debuffs = events.filter(func(e): return e.type == "debuff")
	_check("soften stays single: only e2 drops two defense stages", debuffs.size() == 1 and debuffs[0].target_ids == ["e2"] and BattleCoreScript.stage_of(core.enemies[0], "defense") == 0 and BattleCoreScript.stage_of(core.enemies[1], "defense") == -2)
