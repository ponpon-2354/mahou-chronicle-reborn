extends "res://tests/drive_slice326.gd"
# Slice 462: dungeon floor transitions autosave (R15); speed grows +1 on even levels like mdef (B8).
#   xvfb-run -a godot --path godot res://tests/drive_slice462.tscn

func _auto_area() -> String:
	var state = SaveManager.core.load_game("save_auto")
	return str(state.area) if state != null else "<none>"

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	# B8: speed growth on even levels only (the same rhythm as magic defence).
	_party_of_three({})
	var speeds: Array = []
	for p in GameState.data.party: speeds.append(int(p.get("speed", 0)))
	GameState.grant_exp(20) # -> Lv2 (even): +1
	_check("B8: Lv2 raises speed by 1", [0, 1, 2].all(func(i): return int(GameState.data.party[i].get("speed", 0)) == speeds[i] + 1))
	GameState.grant_exp(40) # -> Lv3 (odd): no change
	_check("B8: Lv3 leaves speed alone", [0, 1, 2].all(func(i): return int(GameState.data.party[i].get("speed", 0)) == speeds[i] + 1))
	GameState.grant_exp(60) # -> Lv4 (even): +1 again
	_check("B8: Lv4 raises speed by 1 more", [0, 1, 2].all(func(i): return int(GameState.data.party[i].get("speed", 0)) == speeds[i] + 2))
	# R15: entering a dungeon floor writes the auto save; a campus move does not.
	await _field("out_front")
	await main._fade_to("cave", Vector2i(-1, -1))
	await _wait(0.3)
	_check("R15: entering the cave autosaves with the cave as the saved area", _auto_area() == "cave")
	await main._fade_to("out_front", Vector2i(-1, -1))
	await _wait(0.3)
	_check("R15: returning to the campus does not overwrite the auto save", _auto_area() == "cave")
	await main._fade_to("forest", Vector2i(-1, -1))
	await _wait(0.3)
	_check("R15: entering the forest autosaves too", _auto_area() == "forest")
	print("Slice 462 drive done: ", failures, " failure(s)")
	get_tree().quit(1 if failures > 0 else 0)
