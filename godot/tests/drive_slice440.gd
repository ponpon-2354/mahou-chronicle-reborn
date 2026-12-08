extends "res://tests/drive_slice326.gd"
# Slice 4.40: the treant's leaf-cutter and root-slam effects run, land the blow and free their nodes.
#   xvfb-run godot --path godot res://tests/drive_slice440.tscn
func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	_party_of_three({})
	await _field("cave")
	main._start_battle(["enemy.elder_treant"], {})
	await _wait(0.8)
	var core = main.battle_core
	var treant: Dictionary = core.enemies[0]
	var target: Dictionary = core.party[0]
	print("IDS ", treant.id, " ", target.id, " ", core.enemies.size())
	var before: int = main.battle_stage.get_child_count()
	for ev in [{"type": "damage", "actor_id": str(treant.id), "target_id": str(target.id), "amount": 5, "action": "attack", "move": "葉の舞", "element": "physical", "rate": 1.0},
			{"type": "damage", "actor_id": str(treant.id), "target_id": str(target.id), "amount": 5, "action": "attack", "move": "", "element": "physical", "rate": 1.0}]:
		main.battle_round_events = [ev]
		main.battle_event_index = 0
		main._play_next_battle_event()
		_check("%s: blow waits for the effect" % ev.move, main.battle_impact.is_valid())
		_check("%s: effect nodes appeared" % ev.move, main.battle_stage.get_child_count() > before + 2)
		await _wait(0.2)
		_check("%s: blow not yet landed at 0.2s" % ev.move, main.battle_impact.is_valid())
		await _wait(0.5)
		_check("%s: blow landed" % ev.move, not main.battle_impact.is_valid())
		await _wait(1.0)
		_check("%s: nodes freed" % ev.move, main.battle_stage.get_child_count() <= before + 2)
	print("Slice 4.40 drive done: ", failures, " failure(s)")
	get_tree().quit(1 if failures > 0 else 0)
