extends Node
# Slice 4.04: the new-game prologue (caption -> [movie: web only] -> welcome at the port -> dark cut -> ceremony).
#   godot --path godot res://tests/drive_slice404.tscn
var main: Node
var failures := 0
func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok: failures += 1
func _ready() -> void: call_deferred("_run")
func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(1.0).timeout
	_check("build id", main.BUILD_ID.length() >= 8 and main.BUILD_ID.contains("-")) # the value changes every publish; only its form is pinned
	_check("movie not available off the web (skipped)", not preload("res://scripts/ui/intro_movie.gd").available())
	GameState.new_game(["アリス","ベン","クロエ"])
	var lines: Array = []
	var areas: Array = []
	main.runner.say.connect(func(_s, t):
		lines.append(t); areas.append(main.field_map.area_id if is_instance_valid(main.field_map) else "")
		main.runner.advance.call_deferred())
	main._run_prologue()
	await get_tree().create_timer(1.0).timeout
	_check("caption is up before the port", main.prologue_running and not is_instance_valid(main.field_map))
	await get_tree().create_timer(12.0).timeout
	_check("first line is the arrival narration at the port", lines.size() > 0 and lines[0] == DataDB.text("opening_arrival.n01") and areas[0] == "out_port")
	_check("all five arrival lines in order", lines.size() >= 5 and lines[4] == DataDB.text("opening_arrival.el04"))
	_check("then the ceremony starts in the hall", lines.size() > 5 and lines[5] == DataDB.text("opening.n01") and areas[5] == "hall_main")
	_check("prologue flag released", not main.prologue_running)
	print("Slice 4.04 drive done: ", failures, " failure(s)")
	get_tree().quit(1 if failures > 0 else 0)
