extends SceneTree
# Slice 3.62: a buff or debuff that changes nothing (the target is already at that limit) shows 無効 on its target;
# a buff or debuff that changes something shows ▲▼ as before, and no 無効.
#   xvfb-run godot --path godot --script "res://tests/drive_slice362.gd"   (foreground, under 5 minutes)

var failures := 0
var main: Node

const DEBUFF := {"element": "debuff", "mods": {"attack": -3}, "spell_id": "test.drive_debuff"}
const BUFF := {"element": "buff", "mods": {"defense": 3}, "spell_id": "test.drive_buff"}

func _initialize() -> void:
	_run()

func _check(label: String, passed: bool) -> void:
	print(("PASS: " if passed else "FAIL: ") + label)
	if not passed: failures += 1

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout

func _db() -> Node: return get_root().get_node("DataDB")
func _gs() -> Node: return get_root().get_node("GameState")

# The popups still on screen that read one of these texts. Found by text, not by node name: Godot renames a second
# "ModPop" sibling to "@Label@N" while the first is still alive. The turn markers are ▼ too, so they are left out.
func _pops(texts: Array) -> Array:
	var out: Array = []
	if not is_instance_valid(main.battle_stage): return out
	for child in main.battle_stage.get_children():
		if child is Label and child.text in texts and not str(child.name).begins_with("ActiveMarker") and not child.is_queued_for_deletion():
			out.append(child)
	return out

# Runs the real stat rule (battle_core) for one cast and returns its event.
func _cast(command: Dictionary, aim: String, targets: Array) -> Dictionary:
	var events: Array = []
	main.battle_core._apply_mods(main.battle_core.party[0], targets, command, aim, events)
	return events[0]

# Shows the event on the screen as the battle does, and returns how many popups of each kind it added.
func _show(event: Dictionary) -> Dictionary:
	var before_no := _pops(["無効"]).size()
	var before_mod := _pops(["▲", "▼"]).size()
	main._show_mod(event)
	return {"no_effect": _pops(["無効"]).size() - before_no, "mod": _pops(["▲", "▼"]).size() - before_mod}

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(main)
	await _wait(1.0)
	_gs().new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	for i in range(3): _gs().data.party[i].joined = true
	_db().records["test.drive_foe"] = {"id": "test.drive_foe", "name": "的", "hp": 500, "mp": 0, "attack": 1, "defense": 0,
		"mdef": 0, "speed": 0, "exp": 0, "resistances": {}, "traits": []}
	main._start_battle(["test.drive_foe"], {})
	await _wait(1.0)
	var core = main.battle_core
	_check("battle is on screen", is_instance_valid(main.battle_stage) and core != null)
	if core == null:
		print("SLICE362 DONE failures=%d" % (failures + 1))
		quit(1)
		return
	var foe: Dictionary = core.enemies[0]
	var ally: Dictionary = core.party[0]
	var foe_targets: Array = [foe]
	var ally_targets: Array = [ally]

	# Debuff that works: lowers the attack of the foe. ▼ only, no 無効.
	var ev1 := _cast(DEBUFF, "one", foe_targets)
	var s1 := _show(ev1)
	_check("debuff that works: changed, nothing unchanged (%s)" % [ev1.unchanged_ids], ev1.changed and ev1.unchanged_ids.is_empty())
	_check("debuff that works: ▼ shows, 無効 does not (%s)" % [s1], s1.mod == 1 and s1.no_effect == 0)

	# The same debuff again: the foe is already at this limit, so nothing changes. 無効 on the foe, no ▼.
	var ev2 := _cast(DEBUFF, "one", foe_targets)
	var s2 := _show(ev2)
	_check("debuff at the limit: not changed, the foe is named (%s)" % [ev2.unchanged_ids], not ev2.changed and ev2.unchanged_ids == [str(foe.id)])
	_check("debuff at the limit: 無効 shows, ▼ does not (%s)" % [s2], s2.no_effect == 1 and s2.mod == 0)

	# Buff that works: raises the defense of the first ally. ▲ only, no 無効.
	var ev3 := _cast(BUFF, "ally", ally_targets)
	var s3 := _show(ev3)
	_check("buff that works: ▲ shows, 無効 does not (%s)" % [s3], ev3.changed and s3.mod == 1 and s3.no_effect == 0)

	# The same buff again: at the limit. 無効 on the ally.
	var ev4 := _cast(BUFF, "ally", ally_targets)
	var s4 := _show(ev4)
	_check("buff at the limit: 無効 shows, ▲ does not (%s)" % [s4], not ev4.changed and s4.no_effect == 1 and s4.mod == 0)

	# Through the real battle playback: a debuff with no effect on the foe shows 無効 when its event plays.
	var ev5 := _cast(DEBUFF, "one", foe_targets)
	main.battle_round_events = [ev5]
	main.battle_event_index = 0
	var before_no := _pops(["無効"]).size()
	main._play_next_battle_event()
	var played := _pops(["無効"]).size() - before_no
	_check("playback: a debuff at the limit shows 無効 when it plays (%d)" % played, played == 1)
	main.battle_round_events = []

	# A cast on several targets, one of which is already at the limit: 無効 only on that one.
	var ev6 := {"type": "buff", "actor_id": str(ally.id), "target_id": str(ally.id), "target_ids": [str(ally.id), str(core.party[1].id)],
		"stats": ["defense"], "aim": "all_allies", "changed": true, "unchanged_ids": [str(ally.id)], "spell_id": "test.drive_buff"}
	var s6 := _show(ev6)
	_check("several targets: 無効 on the one at the limit only (%s)" % [s6], s6.no_effect == 1 and s6.mod == 1)
	var where: float = _pops(["無効"]).back().position.x
	var limit_node: Control = main._battle_actor_node(str(ally.id))
	_check("several targets: that 無効 is over the one at the limit (%.1f)" % where, absf(where - (limit_node.position.x + limit_node.size.x / 2.0 - 22.0)) < 1.0)

	# Slice 3.66: short of the limit still counts as a change (+2 then +2 stops at +3), the third cast does nothing.
	var step := {"element": "buff", "mods": {"magic": 2}, "spell_id": "test.drive_buff"}
	var shown: Array = []
	for _i in range(3): shown.append(_show(_cast(step, "ally", ally_targets)))
	_check("stages: ▲, ▲ (clamped), then 無効 (%s)" % [shown], shown.map(func(s): return [s.mod, s.no_effect]) == [[1, 0], [1, 0], [0, 1]])
	_check("stages: stopped at +3", main.battle_core.stage_of(ally, "magic") == 3)

	print("SLICE362 DONE failures=%d" % failures)
	quit(1 if failures > 0 else 0)
