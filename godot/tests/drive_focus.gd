extends Node

var failures := 0

func _ready() -> void:
	call_deferred("_run")

func _check(label: String, passed: bool) -> void:
	print(("PASS: " if passed else "FAIL: ") + label)
	if not passed:
		failures += 1

func _find_button(node: Node, text: String) -> Button:
	if node is Button and node.text == text:
		return node
	for child in node.get_children():
		var found := _find_button(child, text)
		if found != null:
			return found
	return null

func _key_event(keycode: Key, pressed: bool) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.pressed = pressed
	return ev

func _run() -> void:
	var main = load("res://scenes/Main.tscn").instantiate()
	get_tree().root.add_child(main)
	await get_tree().process_frame
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	for member in GameState.data.party:
		member.joined = true
	GameState.data.location = "school"
	main._clear()
	main._setup_field_map("m1_lobby", Vector2i(15, 14))
	await get_tree().process_frame
	await get_tree().process_frame
	var fm = main.field_map
	_check("leader exists", is_instance_valid(fm.leader))
	# Baseline: real key event through the viewport, no button focused
	Input.parse_input_event(_key_event(KEY_LEFT, true))
	await get_tree().create_timer(0.5).timeout
	Input.parse_input_event(_key_event(KEY_LEFT, false))
	await get_tree().process_frame
	print("BASELINE cell after LEFT key: ", fm.cell, " (started 15,14)")
	_check("arrow key moves player when nothing focused", fm.cell.x < 15)
	# Now simulate what a mouse click on the D-pad does: the button grabs focus
	var pad := _find_button(main, "右")
	_check("dpad right button found", pad != null)
	if pad != null:
		pad.grab_focus()
		await get_tree().process_frame
		print("Focused control: ", get_viewport().gui_get_focus_owner())
		var before: Vector2i = fm.cell
		Input.parse_input_event(_key_event(KEY_LEFT, true))
		await get_tree().create_timer(0.5).timeout
		Input.parse_input_event(_key_event(KEY_LEFT, false))
		await get_tree().process_frame
		print("FOCUSED cell after LEFT key: ", fm.cell, " (before ", before, ") walking=", fm.walking)
		_check("arrow key still moves player after a button took focus", fm.cell.x < before.x)
	main.free()
	get_tree().quit(1 if failures > 0 else 0)
