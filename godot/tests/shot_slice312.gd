extends Node
# Slice 3.12 screenshots: the main building (本館) rooms named in the spec, drawn from the honkan data.
# Saves PNGs to --shots (default /tmp/shots312) and prints PASS/FAIL that each room is on screen.

var shot_dir := "/tmp/shots312"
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
	await _shot(main, "m1_lobby", Vector2i(15, 22), "lobby")
	await _shot(main, "m1_west", Vector2i(37, 6), "corridor_west")
	await _shot(main, "cls_01", Vector2i(7, 8), "classroom_cls01")
	await _shot(main, "hm_room", Vector2i(10, 12), "principal_room")
	await _shot(main, "m2_hall", Vector2i(15, 12), "stair_hall_2f")
	await _shot(main, "hall_main", Vector2i(15, 9), "hall_main_ceremony")
	print("Slice 3.12 shots: ", failures, " failure(s)")
	get_tree().quit(failures)
