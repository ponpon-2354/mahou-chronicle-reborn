extends "res://tests/drive_slice337.gd"
# Slice 3.38: at the assembly, after the companions rejoin, the narration says Ben and Chloe also did board quests.
# It is shown whether or not anyone was raised.
#   DISPLAY=:98 godot --path godot res://tests/drive_slice338.tscn [-- --shots=/some/existing/dir]

const LINE := "ベンとクロエも、掲示板の依頼をこなして腕を上げていたようだ。"

# The narration lines shown during the current assembly, each once.
var narrated: Array[String] = []

func _process(delta: float) -> void:
	super(delta)
	if main != null and main.dialogue_box != null and main.dialogue_full_text.contains("掲示板の依頼") and not narrated.has(main.dialogue_full_text):
		narrated.append(main.dialogue_full_text)

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	Engine.time_scale = 3.0
	narrated.clear()
	await _assemble("behind", func():
		GameState.data.party[2] = _at_level(2, 3, 25)
		GameState.data.party[1].hp = 0
		GameState.data.party[0] = _at_level(0, 8, 7))
	_check("behind: the rejoin narration is shown once %s" % [narrated], narrated.size() == 1 and narrated[0].contains(LINE))
	narrated.clear()
	await _assemble("ahead", func():
		GameState.data.party[1] = _at_level(1, 7, 30)
		GameState.data.party[2] = _at_level(2, 6, 11))
	_check("ahead: the rejoin narration is shown once even with no level up %s" % [narrated], narrated.size() == 1 and narrated[0].contains(LINE))
	_check("ahead: no level up is told %s" % [told], told.is_empty())
	print("Slice 3.38 drive done: ", failures, " failure(s)")
	get_tree().quit(1 if failures > 0 else 0)
