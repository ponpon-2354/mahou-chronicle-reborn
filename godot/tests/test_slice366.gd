extends SceneTree
# Slice 3.66: stat changes are stage counters (-3..+3); the stat is base x the factor of the stage.
# Run: godot --headless --path godot --script "res://tests/test_slice366.gd" (foreground)

const Core = preload("res://scripts/core/battle_core.gd")
var failures := 0
var _spells := {}

func _initialize() -> void:
	for record in JSON.parse_string(FileAccess.get_file_as_string("res://data/spells/basics.json")): _spells[record.id] = record
	_run()
	print("SLICE366 DONE failures=%d" % failures)
	quit(1 if failures > 0 else 0)

func _check(label: String, passed: bool) -> void:
	print(("PASS: " if passed else "FAIL: ") + label)
	if not passed: failures += 1

# One cast of the rules alone: no MP, no turn order. Returns the event.
func _cast(core, spell_id: String, targets: Array) -> Dictionary:
	var events: Array = []
	core._apply_mods(core.party[0], targets, Core.spell_command(_spells["spell." + spell_id]), "", events)
	return events[0]

func _run() -> void:
	var base := {"hp": 100, "max_hp": 100, "mp": 50, "level": 5, "magic": 20, "attack": 20, "defense": 20, "mdef": 20, "speed": 20}
	var core = Core.new()
	core.setup([base.merged({"id": "p0"}), base.merged({"id": "p1"})], [base.merged({"id": "e1", "is_enemy": true})], 366)
	core.debuff_roll_override = 0.0 # slice 457 made debuffs probabilistic; this test checks the stage arithmetic, so pin the roll to a hit (slice 472)
	var a: Dictionary = core.party[0]
	var b: Dictionary = core.party[1]

	_cast(core, "boost", [a])
	_check("single buff is +2: magic 20 -> 28", Core.stage_of(a, "magic") == 2 and Core.stat_of(a, "magic") == 28.0)
	core._apply_mods(core.enemies[0], [a], {"element": "debuff", "mods": {"magic": -1}}, "all", [])
	_check("+2 then a whole-side -1 leaves +1: magic 24", Core.stage_of(a, "magic") == 1 and Core.stat_of(a, "magic") == 24.0)
	_cast(core, "multi_boost", [a, b])
	_check("whole-side buff is +1", Core.stage_of(a, "magic") == 2 and Core.stage_of(b, "magic") == 1)

	var event := _cast(core, "boost", [a])
	_check("stops at +3 (a part step still counts as a change)", Core.stage_of(a, "magic") == 3 and Core.stat_of(a, "magic") == 32.0 and event.changed and event.unchanged_ids.is_empty())
	event = _cast(core, "multi_boost", [a, b])
	_check("at +3 only the capped target is unchanged", event.changed and event.unchanged_ids == ["p0"])
	event = _cast(core, "boost", [a])
	_check("nothing moves at +3: not changed, named", not event.changed and event.unchanged_ids == ["p0"])
	_cast(core, "power_down", [a])
	_check("from +3 a -2 gives +1", Core.stage_of(a, "magic") == 1)

	var foe: Dictionary = core.enemies[0]
	_cast(core, "slow", [foe])
	event = _cast(core, "slow", [foe])
	_check("stops at -3: speed 20 -> 8", Core.stage_of(foe, "speed") == -3 and Core.stat_of(foe, "speed") == 8.0 and event.changed)
	event = _cast(core, "slow", [foe])
	_check("nothing moves at -3", not event.changed and event.unchanged_ids == ["e1"])

	var expected := {"magic": [8, 12, 16, 20, 24, 28, 32], "speed": [8, 12, 16, 20, 24, 28, 32],
		"defense": [20, 20, 20, 20, 20, 20, 20], "mdef": [20, 20, 20, 20, 20, 20, 20],
		"attack": [0.4, 0.6, 0.8, 1.0, 1.2, 1.4, 1.6]}
	for stat in expected:
		var got: Array = []
		for stage in range(-3, 4):
			got.append(Core.stat_of(base.merged({"stages": {stat: stage}}), stat))
		_check("rates of %s: %s" % [stat, got], range(7).all(func(i): return is_equal_approx(got[i], float(expected[stat][i]))))

	# the defend command is a flat x0.8 on damage taken, whatever the stages (2026-12-04)
	_cast(core, "barrier", [b])
	core._resolve_action(b, {"type": "defend"}, [])
	_check("defend: guard_rate is a flat 0.2", is_equal_approx(b.guard_rate, 0.2))
	# guard stages scale the damage taken itself (2026-12-04): barrier +2 -> x0.6, mdef -3 -> x1.6
	var hit := {"type": "spell", "power": 40, "element": "fire"}
	var ev: Array = []
	b.guard_rate = 0.0
	b.hp = 100
	core._deal_damage(core.enemies[0], b, hit, ev)
	_check("barrier +2: a 40-power spell vs mdef 20 deals (40-20) x 0.6 = 12", ev[0].amount == 12)
	b.stages = {"mdef": -3}
	ev = []
	b.hp = 100
	core._deal_damage(core.enemies[0], b, hit, ev)
	_check("mdef -3: the same spell deals (40-20) x 1.6 = 32", ev[0].amount == 32)
	b.stages = {}
	ev = []
	b.hp = 100
	core._deal_damage(core.enemies[0], b, hit, ev)
	_check("no stage: the same spell deals 20", ev[0].amount == 20)
