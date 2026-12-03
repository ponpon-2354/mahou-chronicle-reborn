extends "res://tests/drive_slice347.gd"
# Slice 3.52: what Chiba found playing on a real device.
#   xvfb-run godot --path godot res://tests/drive_slice352.tscn

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	Engine.time_scale = 3.0
	main.runner.say.connect(func(_speaker, text): heard_lines.append(text))
	await _sleep_to_tournament()
	print("Slice 3.52 drive done: ", failures, " failure(s)")
	get_tree().quit(1 if failures > 0 else 0)

# Plays the running event to its end; every choice takes `pick`. `areas` collects where each line was said.
func _play_through(pick := 0, areas: Array = []) -> void:
	for _i in range(1500):
		if not main.runner.active: return
		var op := _pending_op()
		if op == "say" and main.runner.waiting:
			areas.append([main.field_map.area_id, main.dialogue_full_text])
			_tap_dialogue()
		elif op == "choice" and main.runner.waiting:
			if main.dialogue_box != null:
				main.dialogue_box.queue_free()
				main.dialogue_box = null
			main.runner.choose(pick)
		await _wait(0.05)
	_check("event finishes", not main.runner.active)

# Item 1: two classes, a night in the dorm, Mira opens the tournament in the hall, then the arena.
func _sleep_to_tournament() -> void:
	_party_of_three(_term2())
	await _field("d1_203", Vector2i(3, 4))
	main.runner.run("sleep")
	await _play_through()
	await _wait(0.6)
	_check("one class short: sleeping is only a night", main.field_map.area_id == "d1_203" and not GameState.data.flags.get("ch01.tm_selected", false))
	_party_of_three(_term2({"ch01.term2_ready": true}))
	await _field("d1_203", Vector2i(3, 4))
	_check("ready: the goal says to sleep (%s)" % _goal(), _goal() == GOAL_WAIT)
	main.runner.run("sleep")
	await _play_through(1)
	_check("ready: staying up starts nothing", main.field_map.area_id == "d1_203" and not GameState.data.flags.get("ch01.tm_selected", false))
	var said: Array = []
	var day := int(GameState.data.day)
	main.runner.run("sleep")
	await _play_through(0, said)
	await _wait(0.8)
	_check("tournament day: Mira opens it in the hall", _said_in(said, "hall_main", "tournament.day_open"))
	_check("tournament day: then everyone is in the arena", _said_in(said, "arena", "tournament.arena")
		and main.field_map.area_id == "arena" and GameState.data.flags.get("ch01.tm_selected", false) and int(GameState.data.day) == day + 1)
	_check("tournament day: the hero is alone", main.field_map.party_sprites.size() == 1)
	var saved = SaveManager.core.load_game("save_auto")
	_check("tournament day: the autosave is in the tournament", saved != null and saved.flags.get("ch01.tm_selected", false))
	await _start_round(1)
	_win_battle()
	await _drain_event()
	_check("tournament day: round 1 is the existing flow", GameState.data.flags.get("ch01.tm_round1_done", false))

# The window text carries the speaker's name around the line.
func _said_in(said: Array, area: String, key: String) -> bool:
	return said.any(func(l): return l[0] == area and str(l[1]).contains(DataDB.text(key)))
