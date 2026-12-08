extends "res://tests/drive_slice326.gd"
# Slice 454 (R18): when the headmaster calls them second-years, the year counter
# follows -- and with it the things that wait for year 2 (the sixth machine's return,
# the third small ship). A save that finished year 1 before this change is corrected
# on load instead of breaking.
#   xvfb-run -a godot --path godot res://tests/drive_slice454.tscn

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	_party_of_three({"ch01.year_end_exam_passed": true})
	_check("before the ceremony the year is still 1", GameState.data.year == 1)
	main.runner.run("year1_end")
	await _play("year1_end")
	await _wait(0.6)
	_check("the ceremony sets the finished flag", GameState.data.flags.get("ch01.year1_done", false))
	_check("the year advances to 2", GameState.data.year == 2)
	var saved = SaveManager.core.load_game("save_auto")
	_check("the autosave carries year 2", saved != null and int(saved.year) == 2)

	# A save written before the counter advanced: finished year 1, still year 1 inside.
	var legacy: Dictionary = GameState.data.to_dict()
	legacy["year"] = 1
	_check("a finished year-1 save is corrected to year 2 on load", GameState.data.from_dict(legacy) and GameState.data.year == 2)
	var unfinished: Dictionary = GameState.data.to_dict()
	unfinished["year"] = 1
	unfinished["flags"] = (unfinished["flags"] as Dictionary).duplicate(true)
	unfinished["flags"]["ch01.year1_done"] = false
	_check("an unfinished save keeps year 1", GameState.data.from_dict(unfinished) and GameState.data.year == 1)
	print("Slice 454 drive done: ", failures, " failure(s)")
	get_tree().quit(1 if failures > 0 else 0)
