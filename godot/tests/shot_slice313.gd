extends Node
# Slice 3.13 screenshots: the outdoor areas and the annex named in the spec (校庭, 食堂, 売店), plus the
# 前庭 and 西庭 they connect to. Saves PNGs to --shots (default /tmp/shots313) and prints PASS/FAIL that
# each area is on screen.

var shot_dir := "/tmp/shots313"
var failures := 0

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): shot_dir = arg.trim_prefix("--shots=")
	DirAccess.make_dir_recursive_absolute(shot_dir)
	call_deferred("_run")

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

func _shot(main: Node, area: String, cell: Vector2i, label: String) -> void:
	main._clear(); main._setup_field_map(area, cell)
	await _wait(1.0)
	var ok: bool = is_instance_valid(main.field_map) and main.field_map.area_id == area
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [shot_dir, label])
	print(("PASS: " if ok else "FAIL: ") + "shot %s shows area %s" % [label, area])
	if not ok: failures += 1

func _run() -> void:
	var main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	GameState.data.flags["ch01.tour_done"] = true
	GameState.data.day = 2
	await _shot(main, "out_yard", Vector2i(30, 21), "yard")
	await _shot(main, "an1_dining", Vector2i(20, 20), "annex_dining")
	await _shot(main, "an2_shop", Vector2i(14, 6), "annex_shop")
	await _shot(main, "out_front", Vector2i(20, 20), "front")
	await _shot(main, "out_west", Vector2i(20, 30), "west")
	print("Slice 3.13 shots: ", failures, " failure(s)")
	get_tree().quit(failures)
