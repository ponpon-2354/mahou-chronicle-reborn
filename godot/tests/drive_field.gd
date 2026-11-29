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

func _run() -> void:
	var main = load("res://scenes/Main.tscn").instantiate()
	get_tree().root.add_child(main)
	await get_tree().process_frame
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	for member in GameState.data.party:
		member.joined = true
	GameState.data.location = "school"
	main._setup_field_map("m1_lobby", Vector2i(15, 14))
	await get_tree().process_frame
	await get_tree().process_frame
	var fm = main.field_map
	_check("field map created in the lobby", fm != null and fm.area_id == "m1_lobby")
	_check("leader sprite exists after setup", is_instance_valid(fm.leader))
	var start_cell: Vector2i = fm.cell
	for i in range(3):
		fm.move_dir("left")
		await get_tree().create_timer(0.3).timeout
	_check("walking in hall moves the leader cell", fm.cell.x < start_cell.x)
	print("STATE before menu: area=", fm.area_id, " cell=", fm.cell, " walking=", fm.walking, " pending=", fm.pending_transition)
	main.show_menu()
	await get_tree().process_frame
	var back := _find_button(main, "戻る")
	_check("menu has a back button", back != null)
	if back != null:
		back.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	var fm2 = main.field_map
	print("STATE after menu close: map=", fm2, " area=", fm2.area_id if fm2 else "?", " cell=", fm2.cell if fm2 else "?", " walking=", fm2.walking if fm2 else "?", " pending=", fm2.pending_transition if fm2 else "?", " leader=", fm2.leader if fm2 else "?")
	_check("field map exists after menu close", fm2 != null)
	if fm2 != null:
		_check("menu close returns to the same area", fm2.area_id == "m1_lobby")
		_check("menu close returns to the same cell", fm2.cell == Vector2i(12, 14))
	if fm2 != null:
		_check("leader exists after menu close", is_instance_valid(fm2.leader))
		var before: Vector2i = fm2.cell
		var moved := false
		for dir in ["left", "up", "right", "down"]:
			for i in range(3):
				fm2.move_dir(dir)
				await get_tree().create_timer(0.3).timeout
				if fm2.cell != before:
					moved = true
					before = fm2.cell
		print("STATE final: cell=", fm2.cell, " walking=", fm2.walking, " pending=", fm2.pending_transition)
		_check("player can move after menu close", moved)
	main.free()
	get_tree().quit(1 if failures > 0 else 0)
