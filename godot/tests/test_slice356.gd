extends SceneTree
# Slice 3.56: ダウン（spell.power_down）は魔力を下げる。敵の呪文が弱くなり、通常攻撃は変わらない。
# ヘイズ（spell.mirage）は逆に通常攻撃だけを弱める。
# 実行：godot --headless --path godot --script "res://tests/test_slice356.gd"（フォアグラウンド）

const BattleCoreScript = preload("res://scripts/core/battle_core.gd")
var failures := 0
var _spells := {}

func _initialize() -> void:
	for record in JSON.parse_string(FileAccess.get_file_as_string("res://data/spells/basics.json")): _spells[record.id] = record
	_run()
	print("SLICE356 DONE failures=%d" % failures)
	quit(1 if failures > 0 else 0)

func _check(label: String, passed: bool) -> void:
	print(("PASS: " if passed else "FAIL: ") + label)
	if not passed: failures += 1

# Enemy with magic 24 (a real spellcaster), party of three at Lv5.
func _battle():
	var party: Array = []
	for i in 3:
		party.append({"id":"p%d" % i, "level":5, "magic":14, "hp":100, "max_hp":100, "mp":52, "max_mp":52, "attack":16, "defense":5, "mdef":6, "speed":10 - i, "is_enemy":false})
	var enemy := {"id":"e1", "hp":500, "max_hp":500, "mp":30, "magic":24, "attack":20, "defense":5, "mdef":3, "speed":5, "is_enemy":true}
	var core = BattleCoreScript.new()
	core.setup(party, [enemy], 356)
	return core

func _cast(core, caster: String, spell_id: String, target := "") -> Array:
	var command: Dictionary = BattleCoreScript.spell_command(_spells[spell_id])
	command.target_id = target
	return core.act(caster, command)

func _enemy_hit(core, command: Dictionary) -> int:
	var events: Array = []
	core.party[0].hp = 100
	var full := command.duplicate()
	full.target_id = "p0"
	core._resolve_action(core.enemies[0], full, events)
	return 100 - int(core.party[0].hp)

func _run() -> void:
	_check("data: power_down is magic -2 stages, MP 5, single target", int(_spells["spell.power_down"].mp_cost) == 5 and _spells["spell.power_down"].target == "single" and _spells["spell.power_down"].mods.size() == 1 and float(_spells["spell.power_down"].mods.magic) == -2.0)
	var texts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/text/ja.json"))
	_check("data: description says magic", texts["spell.power_down.description"] == "敵ひとりの魔力を2段階下げる。")

	var claw := {"type":"attack","power":20,"element":"physical"}
	var flame := {"type":"spell","power":20,"element":"fire","mp_cost":0,"magic_coef":0.7,"magic_base":10}
	# magic 24: flame = 20 + floor((24-10)*0.7) - 6 = 23; claw = 20 - 5 = 15.
	var core = _battle()
	_check("baseline: claw 15, flame 23", _enemy_hit(core, claw) == 15 and _enemy_hit(core, flame) == 23)
	_cast(core, "p0", "spell.power_down")
	_check("power down: enemy magic 24 -> 14.4 (-2 stages, x0.6)", is_equal_approx(BattleCoreScript.stat_of(core.enemies[0], "magic"), 14.4))
	# magic 14.4 is read as 14: flame = 20 + floor((14-10)*0.7) - 6 = 16; claw unchanged.
	_check("power down: flame drops to 16, claw stays 15", _enemy_hit(core, flame) == 16 and _enemy_hit(core, claw) == 15)
	_check("power down: attack multiplier untouched", is_equal_approx(BattleCoreScript.stat_of(core.enemies[0], "attack"), 1.0))

	core = _battle()
	_cast(core, "p0", "spell.mirage")
	# attack -2 stages (x0.6): claw = roundi(20 * 0.6) - 5 = 7
	_check("mirage: claw drops to 7 (attack x0.6), flame stays 23", _enemy_hit(core, claw) == 7 and _enemy_hit(core, flame) == 23)
	_check("mirage: enemy magic untouched", BattleCoreScript.stat_of(core.enemies[0], "magic") == 24.0)
