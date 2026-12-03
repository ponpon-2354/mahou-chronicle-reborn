extends "res://tests/drive_slice352.gd"
# Slice 3.55: stat changes are shown as icons in battle.
#   xvfb-run godot --path godot res://tests/drive_slice355.tscn -- --shots=/absolute/path

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): tournament_shot_dir = arg.trim_prefix("--shots=")
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	_party_of_three(FREE.merged({"ch01.exam_announced": true}))
	for p in GameState.data.party: p.hp = 200; p.max_hp = 200; p.mp = 99; p.max_mp = 99
	await _field("cave")
	main._start_battle(["enemy.moss_slime", "enemy.moss_slime"], {})
	await _wait(1.0)
	var core = main.battle_core
	_check("start: no icons on anyone %s" % [_shown()], _shown() == [[], [], [], [], []])
	var height: float = _panel(0).size.y

	await _cast355("student.0", "spell.soften", str(core.enemies[0].id))
	await _cast355("student.0", "spell.boost", "student.1")
	_check("weak and boost: only the two targets %s" % [_shown()], _shown() == [[], ["magic+8"], [], ["defense-3"], []])
	await _shot("boost_weak")

	# Everything at once, set by hand: the widest rows, and two effects on one stat added up.
	core.party[0].mod_up = {"attack": 1.3, "defense": 3, "mdef": 3, "speed": 4, "magic": 2}
	core.party[2].mod_up = {"defense": 2}
	core.party[2].mod_down = {"defense": -3, "attack": 0.7}
	core.enemies[1].mod_down = {"attack": 0.7, "defense": -3, "mdef": -3, "speed": -4, "magic": -2}
	main._refresh_status_icons()
	_check("all five, and one stat netted %s" % [_shown()], _shown() == [["attack+30%", "defense+3", "mdef+3", "speed+4", "magic+2"],
		["magic+8"], ["attack-30%", "defense-1"], ["defense-3"], ["attack-30%", "defense-3", "mdef-3", "speed-4", "magic-2"]])
	await _wait(0.5)
	_check("five icons fit in the status window %s" % [_panel(0).size], _panel(0).size.x <= main.BATTLE_STATUS_RECT_SIZE.x and _panel(0).size.y > height)
	await _shot("all_stats")
	_check_inside("all stats")
	var left: Rect2 = main.battle_enemy_icons[0].get_global_rect()
	var right: Rect2 = main.battle_enemy_icons[1].get_global_rect()
	_check("enemy icons: apart from the neighbour's and above the commands %s %s" % [left, right], right.position.x - left.end.x >= 8.0
		and right.end.y <= main.BATTLE_BOTTOM_Y)

	core.enemies[1].hp = 0
	await _wait(0.2)
	_check("a defeated enemy has no icons on screen", not main.battle_enemy_icons[1].visible and main.battle_enemy_icons[0].visible)

	# The end of the battle: gone from the battle screen, and none in the next battle.
	main.battle_tournament = true # no experience, so no level-up window is left for the next battle
	main.battle_win = true
	core.enemies[0].hp = 0
	main._clear_status_icons()
	await _wait(0.2)
	_check("cleared: the windows are as they were (%s, %s)" % [_panel(0).size.y, height], _shown() == [[], [], [], [], []] and is_equal_approx(_panel(0).size.y, height))
	main._refresh_status_icons()
	main._finish_battle_action()
	_check("won: no icons left", _shown() == [[], [], [], [], []])
	await _wait(2.0)
	await _field("cave")
	main._start_battle(["enemy.forest_lord"], {})
	await _wait(1.0)
	_check("next battle: no icons %s" % [_shown()], _shown() == [[], [], [], []])
	# One enemy alone, a big one: its icons are in one line.
	main.battle_core.enemies[0].mod_down = {"attack": 0.7, "defense": -3, "mdef": -3, "speed": -4}
	main.battle_core.party[0].mod_up = {"defense": 3}
	main._refresh_status_icons()
	await _wait(0.5)
	_check("one enemy: one line", main.battle_enemy_icons[0].columns == 4)
	await _shot("one_enemy")
	main._refresh_status_icons() # a second time with the same icons
	await _wait(0.3)
	_check_inside("refreshed again")
	print("Slice 3.55 drive done: ", failures, " failure(s)")
	get_tree().quit(1 if failures > 0 else 0)

func _cast355(caster: String, spell: String, target: String) -> void:
	main._clear_battle_menu()
	var command := Battle352.spell_command(DataDB.get_record(spell))
	command.target_id = target
	main._play_action(caster, command)
	# the cast and its line only; the turns that would follow are not played
	await _wait(1.5)
	main.battle_round_events.clear()

func _check_inside(label: String) -> void:
	var out: Array = range(main.battle_party_icons.size()).filter(func(i):
		var row: Control = main.battle_party_icons[i]
		return row.visible and not _panel(i).get_global_rect().encloses(row.get_global_rect()))
	_check("%s: every row of icons is inside its status window %s" % [label, out], out.is_empty())

# The icons of the party, then of the enemies.
func _shown() -> Array:
	return (main.battle_party_icons + main.battle_enemy_icons).map(func(holder): return holder.get_children().map(
		func(i): return "%s%s%s" % [i.stat, "+" if i.raised else "-", i.amount]))

func _panel(i: int) -> Control:
	return main.battle_party_icons[i].get_parent().get_parent()
