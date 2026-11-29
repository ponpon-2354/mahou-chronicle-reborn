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
	GameState.data.flags["ch01.tour_done"] = true
	GameState.data.day = 1
	main._setup_field_map("d1_203", Vector2i(2, 3))
	await get_tree().process_frame
	await get_tree().process_frame
	main.runner.run("sleep")
	await get_tree().process_frame
	await get_tree().process_frame
	var button := _find_button(main, "まだ起きている")
	_check("stay-awake button exists", button != null)
	if button != null:
		button.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	_check("runner finished after stay-awake", not main.runner.active)
	_check("player not blocked after stay-awake", not main._field_blocked())
	var hidden := 0
	for control in main.field_controls:
		if not control.visible: hidden += 1
	_check("operation buttons visible after stay-awake (%d hidden)" % hidden, not main.field_controls.is_empty() and hidden == 0)
	var fm = main.field_map
	var start_cell: Vector2i = fm.cell
	fm.move_dir("right") # the bed (1,3) is west of the spawn (2,3)
	await get_tree().create_timer(0.3).timeout
	_check("player can move after stay-awake", fm.cell != start_cell or fm.walking)
	print("FAILURES: ", failures)
	get_tree().quit(failures)
