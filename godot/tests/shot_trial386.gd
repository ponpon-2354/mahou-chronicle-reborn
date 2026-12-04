extends SceneTree
# Trial 3.86: the redesigned junior-male art on the generic student_m NPCs.
#   xvfb-run godot --path godot --script "res://tests/shot_trial386.gd" -- <screenshot dir>
var failures := 0
var main: Node
var shots := ""

func _initialize() -> void:
	_run()

func _check(label: String, passed: bool) -> void:
	print(("PASS: " if passed else "FAIL: ") + label)
	if not passed: failures += 1

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout

func _open(area: String, spawn := Vector2i(-1, -1)) -> void:
	main._clear(); main.place_shown = area; main._setup_field_map(area, spawn); main._restore_controls()
	await _wait(0.6)

func _shot(label: String) -> void:
	if shots == "": return
	await RenderingServer.frame_post_draw
	get_root().get_texture().get_image().save_png("%s/%s.png" % [shots, label])

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty(): shots = args[0]
	main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(main)
	await _wait(1.0)
	var gs := get_root().get_node("GameState")
	gs.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	gs.data.flags = {"ch01.tour_done": true, "ch01.m1_met_dorm": true, "ch01.m1_met_dining": true, "ch01.m1_met_yard": true, "ch01.m2_seen_library": true}
	gs.data.day = 2
	for pair in [["cls_01", Vector2i(13, 9)], ["out_front", Vector2i(8, 27)]]:
		var area: String = pair[0]
		main.ambient.reset()
		await _open(area, pair[1])
		var found := 0
		for node in main.field_map.get_children():
			if node is Sprite2D and node.texture and "npc_student_m_walk_sfc" in node.texture.resource_path:
				found += 1
				print("POS: %s student_m at %s region %s" % [area, node.position, node.region_rect])
				_check("%s: student_m region is 32 wide" % area, int(node.region_rect.size.x) == 32)
		print("INFO: %s has %d student_m sprites" % [area, found])
		await _shot(area)
	print("DONE failures=", failures)
	quit(failures)
