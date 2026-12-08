extends "res://tests/drive_slice326.gd"
# Slice 4.43: ぼうぎょ is free at any MP (D4); もどる backs out of the target menu without spending anything (D5);
# the field's 薬草・魔法の水 heal one chosen living member only and never revive (D3).
#   xvfb-run -a godot --path godot res://tests/drive_slice443.tscn

# The inherited _button matches the whole label; these labels carry counts and HP, so match the prefix.
func _prefix_button(node: Node, prefix: String) -> Button:
	if node is Button and node.text.begins_with(prefix) and node.is_visible_in_tree() and not node.disabled and not node.is_queued_for_deletion(): return node
	for child in node.get_children():
		var found := _prefix_button(child, prefix)
		if found != null: return found
	return null

# Plain defends until it is this member's turn and the command window is up.
func _command_turn(id: String) -> bool:
	for i in range(80):
		if main.battle_turn_actor == id and _button(main.mode_layer, "こうげき") != null: return true
		if _button(main.mode_layer, "こうげき") != null: main._battle_action("defend")
		await _wait(0.3)
	return false

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	_party_of_three({})
	for p in GameState.data.party:
		p.hp = 999; p.max_hp = 999
	GameState.data.party[0].mp = 0
	GameState.data.party[1].mp = 1
	GameState.data.inventory["item.herb"] = 1
	await _field("cave")
	main._start_battle(["enemy.rock_beetle", "enemy.rock_beetle"], {})
	await _wait(0.6)
	var core = main.battle_core
	# D4: ぼうぎょ at MP 0 and MP 1
	for index in [0, 1]:
		var id: String = str(core.party[index].id)
		_check("D4: turn of party %d comes" % index, await _command_turn(id))
		var mp_before: int = int(core.party[index].mp)
		var button = _button(main.mode_layer, "ぼうぎょ")
		_check("D4: ぼうぎょ is offered at MP %d" % mp_before, button != null)
		if button != null:
			button.pressed.emit()
			_check("D4: defend is sent at MP %d" % mp_before, main.battle_round_events.any(func(e): return str(e.get("type", "")) == "defend"))
			_check("D4: defend costs no MP", int(core.party[index].mp) == mp_before)
		await _wait(0.3)
	# D5: もどる in the target menu of the attack (two foes); the turn is kept and nothing is spent.
	_check("D5: turn of party 2 comes", await _command_turn(str(core.party[2].id)))
	var events_before: int = main.battle_round_events.size()
	_button(main.mode_layer, "こうげき").pressed.emit()
	await _wait(0.2)
	var back = _button(main.mode_layer, "もどる")
	_check("D5: attack's target menu has もどる", back != null)
	if back != null:
		back.pressed.emit()
		await _wait(0.2)
		_check("D5: もどる returns to the command list", _button(main.mode_layer, "こうげき") != null)
		_check("D5: attack was not sent", main.battle_round_events.size() == events_before and main.battle_turn_actor == str(core.party[2].id))
	# D5: もどる in the item's target menu gives the herb back
	_check("D5: herb in the bag before", int(GameState.data.inventory.get("item.herb", 0)) == 1)
	_button(main.mode_layer, "どうぐ").pressed.emit()
	await _wait(0.2)
	var herb = _prefix_button(main.mode_layer, "薬草")
	_check("D5: herb is listed", herb != null)
	if herb != null:
		herb.pressed.emit()
		await _wait(0.2)
		_check("D5: herb is taken while choosing", int(GameState.data.inventory.get("item.herb", 0)) == 0)
		var item_back = _button(main.mode_layer, "もどる")
		_check("D5: item's target menu has もどる", item_back != null)
		if item_back != null:
			item_back.pressed.emit()
			await _wait(0.2)
			_check("D5: herb goes back into the bag", int(GameState.data.inventory.get("item.herb", 0)) == 1)
			_check("D5: command list is back after the item", _button(main.mode_layer, "こうげき") != null)
	await _wait(0.3)
	# D3: field 薬草 heals one chosen living member; the fallen stays down
	await _field("out_front")
	var party = GameState.data.party
	party[0].hp = 5; party[0].max_hp = 30
	party[1].hp = 0; party[1].max_hp = 30
	party[2].hp = 5; party[2].max_hp = 30
	party[0].mp = 0; party[0].max_mp = 20
	GameState.data.inventory["item.herb"] = 2
	GameState.data.inventory["item.magic_water"] = 1
	main.field_command.show_items()
	await _wait(0.2)
	main.field_command._use_item("item.herb")
	await _wait(0.2)
	_check("D3: fallen member is not offered", _prefix_button(main.dialogue_box, str(party[1].name)) == null)
	var pick = _prefix_button(main.dialogue_box, str(party[2].name))
	_check("D3: a living member is offered", pick != null)
	if pick != null:
		pick.pressed.emit()
		await _wait(0.2)
	_check("D3: chosen member healed 12", int(party[2].hp) == 17)
	_check("D3: others not healed", int(party[0].hp) == 5)
	_check("D3: fallen member not revived", int(party[1].hp) == 0)
	_check("D3: one herb used", int(GameState.data.inventory["item.herb"]) == 1)
	main.field_command.show_items()
	await _wait(0.2)
	main.field_command._use_item("item.magic_water")
	await _wait(0.2)
	var mp_other: int = int(party[2].mp)
	var water = _prefix_button(main.dialogue_box, str(party[0].name))
	if water != null:
		water.pressed.emit()
		await _wait(0.2)
	_check("D3: magic water heals MP of the chosen member only", int(party[0].mp) == 12 and int(party[2].mp) == mp_other)
	print("Slice 4.43 drive done: ", failures, " failure(s)")
	get_tree().quit(1 if failures > 0 else 0)
