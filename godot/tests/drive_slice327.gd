extends "res://tests/drive_slice326.gd"
# Slice 3.27: the new roster picked in the real windows. Thunder needs no target and its bolt is drawn, Boost picks
# an ally and raises spell damage, and a save holding unknown spell ids still opens every spell list.
#   DISPLAY=:98 godot --path godot res://tests/drive_slice327.tscn [-- --shots=/some/existing/dir]

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	await _old_save()
	await _thunder_and_boost()
	print("Slice 3.27 drive done: ", failures, " failure(s)")
	get_tree().quit(1 if failures > 0 else 0)

func _old_save() -> void:
	_party_of_three(_before())
	GameState.data.party[0].spells = ["spell.fire_1", "spell.power_up", "spell.no_such_spell", "spell.fire_2"]
	GameState.data.location = "school"
	SaveManager.save_slot("save_manual_3")
	_party_of_three(_before())
	_check("old save: loads", SaveManager.load_slot("save_manual_3"))
	await _field("out_front")
	main.show_menu()
	await _wait(0.3)
	main.field_command.show_spells(0)
	await _wait(0.3)
	var buttons: Array = main.dialogue_box.find_children("*", "Button", true, false).map(func(b): return b.text)
	# slice 3.30: this save is past the healing lesson, so loading it adds Heal
	_check("old save: the field list shows the known spells only, with Heal %s" % [buttons], buttons.size() == 5 and buttons.has("ヒール MP4") and not str(buttons).contains("no_such"))
	main.field_command.show_status()
	await _wait(0.3)
	_check("old save: the status window opens", main.dialogue_box != null)
	main.field_command.close()
	await _wait(0.3)
	await _field("cave")
	await _start_fight("enemy.moss_slime")
	await _turn_of("student.0")
	_button(main.mode_layer, "じゅもん").pressed.emit()
	await _wait(0.3)
	_check("old save: the battle list opens with the known spells", _button(main.mode_layer, "ファイア MP3") != null and _button(main.mode_layer, "もどる") != null)

# Plain attacks until it is this member's turn and the command window is up.
func _turn_of(id: String) -> void:
	for i in range(80):
		if main.battle_turn_actor == id and _button(main.mode_layer, "こうげき") != null: return
		if _button(main.mode_layer, "こうげき") != null: main._battle_action("defend")
		await _wait(0.3)
	_check("the turn of %s comes" % id, false)

func _thunder_and_boost() -> void:
	_party_of_three(_before())
	GameState.data.party[0].spells = ["spell.fire_1", "spell.boost"]
	GameState.data.party[2].spells = ["spell.fire_1", "spell.thunder"]
	for p in GameState.data.party: p.hp = 999; p.max_hp = 999
	await _field("cave")
	main._start_battle(["enemy.rock_beetle", "enemy.rock_beetle"], {})
	await _wait(0.6)
	await _turn_of("student.0")
	_button(main.mode_layer, "じゅもん").pressed.emit()
	await _wait(0.3)
	_button(main.mode_layer, "ブースト MP4").pressed.emit()
	await _wait(0.3)
	var target := _button(main.mode_layer, str(GameState.data.party[2].name))
	_check("boost: an ally is picked", target != null)
	if target == null: return
	target.pressed.emit()
	await _wait(0.1)
	var friend: Dictionary = main._battle_actor("student.2")
	_check("boost: magic +8 in battle, the log says so (%s)" % main.battle_message_label.text,
		int(main.Battle.stat_of(friend, "magic")) == preload("res://scripts/core/game_state.gd").magic_of(friend) + 8 and main.battle_message_label.text.contains("まりょくが あがった"))
	await _turn_of("student.2")
	var before: Array = main.battle_core.enemies.map(func(e): return int(e.hp))
	_button(main.mode_layer, "じゅもん").pressed.emit()
	await _wait(0.3)
	_button(main.mode_layer, "サンダー MP5").pressed.emit()
	await _wait(0.42)
	var bolts: Array = main.battle_stage.get_children().filter(func(n): return str(n.name).contains("SpellFx") and n.kind == "thunder")
	_check("thunder: cast at once (no target window), the bolt is drawn", not bolts.is_empty() and main.battle_pending_command.get("element", "") != "thunder")
	await _shot("thunder")
	var after: Array = main.battle_core.enemies.map(func(e): return int(e.hp))
	_check("thunder: both foes are hurt %s -> %s" % [before, after], after[0] < before[0] and after[1] < before[1])
	await _wait(3.0)
