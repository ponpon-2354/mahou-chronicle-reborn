extends "res://tests/drive_slice347.gd"
# Slice 3.57 screenshots of the arena (field and battle): -- --shots=/absolute/path

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): tournament_shot_dir = arg.trim_prefix("--shots=")
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	_party_of_three(_term2({"ch01.term2_ready": true, "ch01.tm_selected": true}))
	for view in [["field", Vector2i(14, 11)], ["field_north", Vector2i(14, 3)]]:
		await _field("arena", view[1])
		await _wait(3.0)
		await _shot(view[0])
	await _field("arena", Vector2i(14, 11))
	main._talk_mira()
	await _advance_until_battle()
	await _wait(1.5)
	await _shot("battle")
	get_tree().quit(1 if failures > 0 else 0)
