extends "res://tests/drive_slice323d.gd"
# Slice 3.39: the exam golem on screen. The field picture, the battle (whole figure below the status windows, forest
# behind), and the blow on everyone, with the commands given through the battle's own functions.
#   xvfb-run godot --path godot res://tests/drive_slice339.tscn -- --shots=/some/existing/dir

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	await _load(FREE.merged({"ch01.exam_announced": true}), "school", {}, BEN_BASE)
	GameState.grant_exp(560) # Lv8
	GameState.heal_party()
	await _enter("out_east", "forest", Vector2i(24, 21))
	main._setup_field_map("forest_heart", Vector2i(15, 11))
	await _wait(0.5)
	var golem: Sprite2D = main.field_map.get_node("ExamGolem")
	_check("field: the golem has the battle's design", golem.texture.resource_path.ends_with("enemy_exam_construct_field.png"))
	await _wait(4.0) # the area name goes away
	await _shot("field_golem")
	main.field_map.cell = Vector2i(15, 9)
	main.runner.run("exam")
	for i in range(400):
		await _wait(0.1)
		if main.battle_core != null and is_instance_valid(main.battle_stage): break
		if main.dialogue_box != null:
			var next: Button = _button(main.dialogue_box, "▼")
			if next != null: next.pressed.emit()
			else:
				var go: Button = _button(main.dialogue_box, "挑む")
				if go != null: go.pressed.emit()
	await _wait(1.5)
	var art: Control = main.battle_enemy_nodes[0]
	var status_bottom := 0.0
	for label in main.battle_status_labels:
		var panel: Control = label.get_parent().get_parent()
		status_bottom = maxf(status_bottom, panel.position.y + panel.size.y)
	_check("battle: the whole golem is below the status windows (top %.0f, windows end %.0f)" % [art.position.y, status_bottom], art.position.y >= status_bottom)
	var back: TextureRect = main.battle_stage.get_child(0)
	_check("battle: forest background", back.texture.resource_path.ends_with("bg_forest.png"))
	await _shot("battle_start")
	var line := ""
	for i in range(600):
		await _wait(0.1)
		if main.battle_message_label.text.contains("じならし"):
			line = main.battle_message_label.text
			break
		if main.battle_round_events.is_empty() and main.battle_turn_actor.begins_with("student."):
			main._battle_action("attack")
	_check("battle: the blow on everyone is named in the log '%s' (round %d)" % [line, main.battle_core.round_number], line.contains("ダメージ") and main.battle_core.round_number == 2)
	_check("battle: the log line fits", _fits(line))
	await _shot("group_attack")
	print("Slice 3.39 drive done: ", failures, " failure(s)")
	get_tree().quit(1 if failures > 0 else 0)

func _fits(line: String) -> bool:
	var label: Label = main.battle_message_label
	return label.get_theme_font("font").get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x <= label.size.x
