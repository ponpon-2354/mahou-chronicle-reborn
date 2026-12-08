extends "res://tests/drive_slice326.gd"
# Slice 451 (R8/B5): the mock battle is gone. The hall device, outside the tournament
# window, only says it is not running; no teacher menu opens and no battle starts.
#   xvfb-run -a godot --path godot res://tests/drive_slice451.tscn

func _all_text(node: Node) -> String:
	var out := ""
	if node is Label: out += node.text + "\n"
	for child in node.get_children(): out += _all_text(child)
	return out

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	_party_of_three({})
	await _field("m2_hall", Vector2i(16, 10))
	_check("the tournament is not waiting in the first term", not main.tournament_waiting())
	main._on_field_interaction("lab", "mock_device")
	await _wait(0.5)
	var shown := _all_text(main.dialogue_box) if main.dialogue_box != null else ""
	_check("the device only says it is not running", shown.contains("動いていない"))
	_check("no teacher menu opens", not shown.contains("ミラ先生") and not shown.contains("エレナ"))
	_check("no battle starts", main.battle_stage == null)
	print("Slice 451 drive done: ", failures, " failure(s)")
	get_tree().quit(1 if failures > 0 else 0)
