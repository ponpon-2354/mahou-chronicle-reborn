extends "res://tests/drive_slice347.gd"
# Slice 3.64 screenshots of the tournament entrance: -- --shots=/absolute/path

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): tournament_shot_dir = arg.trim_prefix("--shots=")
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	_party_of_three(_term2({"ch01.term2_ready": true, "ch01.tm_selected": true}))
	await _field("arena", Vector2i(14, 11))
	await _wait(1.0)
	main._talk_mira()
	var n := 0
	while n < 8:
		await _wait(0.7)
		n += 1
		await _shot("entrance_%d" % n)
		if main.battle_core != null:
			break
	get_tree().quit(1 if failures > 0 else 0)
