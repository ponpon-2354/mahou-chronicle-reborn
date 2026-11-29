extends Node
# Slice 3.14 screenshots: 第1寮2F の廊下・203号室 (the hero's room) and the 寮エリア exterior, plus the
# 東庭 and the 礼拝堂 that the stage added. Saves PNGs to --shots (default /tmp/shots314) and prints PASS/FAIL
# that each area is on screen.

var shot_dir := "/tmp/shots314"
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
	GameState.data.day = 1
	await _shot(main, "d1_2m", Vector2i(29, 2), "dorm_corridor")
	await _shot(main, "d1_203", Vector2i(2, 3), "dorm_203")
	await _shot(main, "out_dorm", Vector2i(12, 42), "dorm_exterior")
	await _shot(main, "out_dorm", Vector2i(32, 30), "dorm_exterior_plaza")
	await _shot(main, "out_east", Vector2i(20, 37), "east_garden")
	await _shot(main, "chapel", Vector2i(8, 17), "chapel")
	print("Slice 3.14 shots: ", failures, " failure(s)")
	get_tree().quit(failures)
