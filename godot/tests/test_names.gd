extends "res://tests/drive_slice346.gd"
# The party's names are the ones set at the start: no line may call the hero (or the other two)
# by a fixed name. Sets custom names, feeds the touched lines through the real say path and checks.

var got: Array[String] = []

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	GameState.new_game(["ハルト", "ソラ", "リン"], [0, 1, 2], "normal")
	main.runner.say.connect(func(_speaker, text): got.append(text))
	var keys := ["elesson.boost.15", "elesson.shield.16", "elesson.barrier.16", "elesson.mana_share.18",
		"tournament.selected", "tournament.r2_win", "tournament.r3_win", "tournament.r4_win",
		"assembly.rejoin_line", "tournament.after_ben.2", "tournament.after_chloe.2"]
	for key in keys:
		got.clear()
		main.runner.commands = [{"op": "say", "speaker": "", "text_key": key}]
		main.runner.cursor = 0
		main.runner.active = true
		main.runner.waiting = false
		main.runner._next()
		_check("%s: a line was shown" % key, got.size() == 1)
		if got.size() == 1:
			var line: String = got[0]
			_check("%s: no placeholder left (%s)" % [key, line], not line.contains("{m"))
			_check("%s: no fixed name left (%s)" % [key, line], not line.contains("アリス") and not line.contains("クロエ") and not line.replace("リベンジ", "").contains("ベン"))
	var expect := {"elesson.boost.15": "ハルト", "tournament.selected": "ソラ", "tournament.r3_win": "リン"}
	for key in expect:
		got.clear()
		main.runner.commands = [{"op": "say", "speaker": "", "text_key": key}]
		main.runner.cursor = 0
		main.runner.active = true
		main.runner.waiting = false
		main.runner._next()
		_check("%s: uses the set names (%s)" % [key, got[0] if got.size() == 1 else ""], got.size() == 1 and got[0].contains(expect[key]))
	print("Names test done: %d failure(s)" % failures)
	get_tree().quit(1 if failures > 0 else 0)
