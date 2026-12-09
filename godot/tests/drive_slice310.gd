extends Node

# Slice 3.10 check: battle art and layout. Checks positions numerically (feet line, party row,
# status row, window translucency) and saves screenshots only when --shots=<dir> is given
# (slice 4.72: with no --shots the old default made _shot await frame_post_draw, which never
# fires headless, and the run hung after the fifth check).
# Expected: every enemy stands with its feet on y=148 (thorn bird 8px higher), party backs stand
# with feet on y=216, the three status windows share one row at the top.

var failures := 0
var shot_dir := ""

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shot_dir = arg.trim_prefix("--shots=")
	if shot_dir != "":
		DirAccess.make_dir_recursive_absolute(shot_dir)
	call_deferred("_run")

func _check(label: String, passed: bool) -> void:
	print(("PASS: " if passed else "FAIL: ") + label)
	if not passed:
		failures += 1

func _run() -> void:
	var main = load("res://scenes/Main.tscn").instantiate()
	get_tree().root.add_child(main)
	await get_tree().process_frame
	GameState.new_game(["アリス", "ベン", "クロエ"])
	for member in GameState.data.party:
		member.joined = true

	# Forest: a normal enemy (wolf) and the thorn bird, both from the real encounter table.
	main._clear()
	main._setup_field_map("forest", Vector2i(24, 34))
	await get_tree().create_timer(0.5).timeout
	main._start_battle(["enemy.forest_wolf"], {})
	await get_tree().process_frame
	await get_tree().create_timer(0.3).timeout
	_check_background(main, "bg_forest", "forest uses the forest background")
	_check_enemy(main, 0, 48, 48, 148, "forest wolf (48x48) native size, feet on y=148")
	_check_party(main, 3)
	_check_status_row(main)
	_check_windows(main)
	await _shot("forest")
	main.battle_core.enemies[0].hp = 0
	await get_tree().create_timer(0.1).timeout
	main._clear()

	# Cave: rock beetle (large-ish) in the cave background.
	main._setup_field_map("cave_b3", Vector2i(24, 5))
	await get_tree().create_timer(0.5).timeout
	main._start_battle(["enemy.rock_beetle"], {})
	await get_tree().process_frame
	await get_tree().create_timer(0.3).timeout
	_check_background(main, "bg_cave", "cave uses the cave background")
	_check_enemy(main, 0, 64, 64, 148, "rock beetle (64x64, Chiba art since 4.34) native size, feet on y=148")
	await _shot("cave")
	main._clear()

	# Thorn bird: flying, so its feet sit 8px above the ground line.
	main._setup_field_map("forest", Vector2i(24, 34))
	await get_tree().create_timer(0.5).timeout
	main._start_battle(["enemy.thorn_bird"], {})
	await get_tree().process_frame
	await get_tree().create_timer(0.3).timeout
	_check_enemy(main, 0, 64, 64, 140, "thorn bird (64x64, Chiba art since 4.34) hovers 8px above the ground line (feet y=140)")
	main._clear()

	# Exam construct (128x128 boss): academy background, feet on the ground line.
	main._setup_field_map("forest", Vector2i(24, 34))
	await get_tree().create_timer(0.5).timeout
	main._start_battle(["enemy.exam_construct"], {})
	await get_tree().process_frame
	await get_tree().create_timer(0.3).timeout
	_check_background(main, "bg_forest", "exam construct fight uses the forest background")
	_check_enemy(main, 0, 76, 76, 148, "exam construct (128x128 art, shown 76 tall under the 4.39 window cap), feet on y=148")
	await _shot("exam")
	main._clear()

	# Teacher fight in the arena: arena background and the teacher picture enlarged.
	main._setup_field_map("arena", Vector2i(12, 8))
	await get_tree().create_timer(0.5).timeout
	main._start_battle(["enemy.teacher_mira"], {"type": "enemy_hp_ratio", "ratio": 0.2})
	await get_tree().create_timer(2.0).timeout
	_check_background(main, "bg_arena", "arena fight uses the arena background")
	_check_enemy(main, 0, 48, 72, 148, "teacher opponent (16x24 enlarged) feet on y=148")
	await _shot("arena")

	print("FAILURES: %d" % failures)
	get_tree().quit(1 if failures > 0 else 0)

func _stage(main: Node) -> Control:
	return main.battle_stage if is_instance_valid(main.battle_stage) else null

func _check_background(main: Node, name_part: String, label: String) -> void:
	var stage := _stage(main)
	var found := false
	if stage != null:
		for child in stage.get_children():
			if child is TextureRect and child.texture != null and child.texture.resource_path.contains(name_part):
				found = true
				break
	_check(label, found)

func _check_enemy(main: Node, index: int, w: int, h: int, feet: int, label: String) -> void:
	var node: TextureRect = main.battle_enemy_nodes[index]
	var native := node.texture.get_size()
	var bottom: float = node.position.y + node.size.y
	var center: float = node.position.x + node.size.x / 2.0
	var ok: bool = abs(bottom - feet) < 0.01 and abs(node.size.x - w) < 0.01 and abs(node.size.y - h) < 0.01 and abs(center - 240.0) < 0.01
	print("  enemy node pos=%s size=%s native=%s bottom=%.1f center=%.1f" % [node.position, node.size, native, bottom, center])
	_check(label, ok)

func _check_party(main: Node, count: int) -> void:
	var expected := [105.0, 232.0, 359.0]
	var ok: bool = main.battle_party_nodes.size() == count
	for i in range(count):
		var node: TextureRect = main.battle_party_nodes[i]
		var bottom: float = node.position.y + node.size.y
		var center: float = node.position.x + node.size.x / 2.0
		ok = ok and abs(bottom - 216.0) < 0.01 and node.size.is_equal_approx(Vector2(48, 72)) and abs(center - expected[i]) < 0.01
		ok = ok and node.texture.get_size() == Vector2(24, 36)
	_check("party backs (24x36 at 2x) stand with feet on y=216 at x=105/232/359", ok)

func _check_status_row(main: Node) -> void:
	var ok: bool = main.battle_status_labels.size() == 3
	var tops: Array = []
	var stage := _stage(main)
	for child in stage.get_children():
		if child is PanelContainer and child.position.y < 60.0:
			tops.append(child.position.y)
	ok = ok and tops.size() == 3 and tops.all(func(y): return abs(float(y) - 4.0) < 0.01)
	_check("status windows form one row across the top (y=4)", ok)

func _check_windows(main: Node) -> void:
	var stage := _stage(main)
	var bottom_ok := true
	var translucent := true
	for child in stage.get_children():
		if child is PanelContainer and child.position.y >= 200.0:
			bottom_ok = bottom_ok and abs(child.position.y - 220.0) < 0.01
	var style: StyleBoxFlat = null
	for child in main.mode_layer.get_children():
		if child is PanelContainer and abs(child.position.y - 220.0) < 0.01:
			style = child.get_theme_stylebox("panel")
			translucent = translucent and style.bg_color.a < 0.9
	_check("command and log windows start at y=220 and are translucent", bottom_ok and style != null and translucent)

func _shot(name: String) -> void:
	if shot_dir == "": return
	await RenderingServer.frame_post_draw
	var img = get_viewport().get_texture().get_image()
	img.save_png("%s/battle_%s.png" % [shot_dir, name])
	print("SHOT ", name, " ", img.get_size())
