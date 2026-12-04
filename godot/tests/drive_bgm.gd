extends Node

# Drives the BGM switching through the real main scene: title, areas, battles and the way back.
var failures := 0

func _ready() -> void:
	call_deferred("_run")

func _check(label: String, passed: bool) -> void:
	print(("PASS: " if passed else "FAIL: ") + label)
	if not passed:
		failures += 1

func _run() -> void:
	var main = load("res://scenes/Main.tscn").instantiate()
	get_tree().root.add_child(main)
	await get_tree().process_frame
	_check("title screen plays the title track", AudioManager.current_track == "title")
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	for member in GameState.data.party:
		member.joined = true
	GameState.data.location = "school"
	main._setup_field_map("m1_lobby", Vector2i(15, 14))
	await get_tree().process_frame
	_check("school grounds play the academy track", AudioManager.current_track == "academy")
	main._setup_field_map("forest", Vector2i(24, 34))
	await get_tree().process_frame
	_check("forest plays the dungeon track", AudioManager.current_track == "dungeon")
	main._start_battle(["enemy.forest_wolf"], {})
	await get_tree().process_frame
	_check("ordinary battle plays the battle track", AudioManager.current_track == "battle")
	main._restore_battle_field()
	await get_tree().process_frame
	_check("after a battle the area track comes back", AudioManager.current_track == "dungeon")
	main._start_battle(["enemy.elder_treant"], {})
	await get_tree().process_frame
	_check("forest lord battle plays the boss track", AudioManager.current_track == "boss")
	main._restore_battle_field()
	await get_tree().process_frame
	_check("boss fight ends back on the dungeon track", AudioManager.current_track == "dungeon")
	var player = AudioManager.player
	_check("a real player exists and is playing", player != null and player.playing and player.stream != null)
	get_tree().quit(1 if failures > 0 else 0)
