extends Node
# Slice 3.11 screenshots: the ceremony (line-up and speech), the common lesson, the spring of the training
# cave, and an overheard NPC talk in the dining hall. Saves PNGs to --shots (default /tmp/shots311) and prints
# PASS/FAIL for the text each shot is meant to show, so the visual check has a text anchor as well.

var shot_dir := "/tmp/shots311"
var failures := 0

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): shot_dir = arg.trim_prefix("--shots=")
	DirAccess.make_dir_recursive_absolute(shot_dir)
	call_deferred("_run")

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

func _shown(main: Node) -> String:
	return main.dialogue_full_text if main.dialogue_box != null else ""

func _bubble(main: Node) -> String:
	return main.ambient.bubble_label.text if is_instance_valid(main.ambient.bubble_label) else ""

# Waits until the given text is on screen (or gives up), then saves the frame.
func _shot_when(main: Node, text: String, label: String) -> void:
	for i in range(GameState.data.party.size()):
		text = text.replace("{m%d}" % i, str(GameState.data.party[i].name))
	var waited := 0.0
	var tap_clock := 0.0
	while not (_shown(main).contains(text) or _bubble(main).contains(text)) and waited < 60.0:
		await _wait(0.1)
		waited += 0.1
		tap_clock += 0.1
		if tap_clock >= 1.2:
			tap_clock = 0.0
			_tap(main)
	await _wait(0.5)
	var ok := _shown(main).contains(text) or _bubble(main).contains(text)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [shot_dir, label])
	print(("PASS: " if ok else "FAIL: ") + "shot %s shows %s" % [label, text])
	if not ok: failures += 1

# Presses the ▼ of the open conversation window, if any (the shots need the text to advance).
func _tap(main: Node) -> void:
	if main.dialogue_box != null:
		var next := _find_button(main.dialogue_box, "▼")
		if next != null: next.pressed.emit()

func _settle_box(main: Node) -> void:
	for i in range(300):
		await _wait(0.1)
		if main.dialogue_box != null:
			var next := _find_button(main.dialogue_box, "▼")
			if next != null: next.pressed.emit()
		elif not main.runner.active and not main.field_transitioning:
			return

func _find_button(node: Node, prefix: String) -> Button:
	if node is Button and node.text.begins_with(prefix): return node
	for child in node.get_children():
		var found := _find_button(child, prefix)
		if found != null: return found
	return null

func _run() -> void:
	var main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	main.ambient.reset()

	# 1. ceremony: the line-up (opening.n02) and the headmaster's first lines
	main._clear(); main._setup_field_map("hall_main", Vector2i(15, 9))
	main.runner.run("opening")
	await _shot_when(main, DataDB.text("opening.n02"), "opening_lineup")
	await _shot_when(main, DataDB.text("opening.al02"), "opening_speech")
	# let the whole chain finish (opening -> tour -> dorm talk) before the map is rebuilt for the next shot
	var chain := 0.0
	while not GameState.data.flags.get("ch01.m1_met_dorm", false) and chain < 240.0:
		await _wait(0.1)
		chain += 0.1
		_tap(main)
	await _settle_box(main)

	# 2. common lesson: the other students' performances, Chloe's steady flame
	GameState.data.flags["ch01.tour_done"] = true
	GameState.data.day = 2
	main._clear(); main._setup_field_map("cls_01", Vector2i(7, 11))
	main.runner.run("lesson")
	await _shot_when(main, DataDB.text("lesson.m2_n"), "lesson")
	await _settle_box(main)

	# 3. training cave, spring: the pebble and the bubble (cave_calm), with the party in place
	GameState.data.flags["ch01.practical_briefed"] = true
	GameState.data.flags["ch01.lesson_done"] = true
	main._clear(); main._setup_field_map("cave_b2", Vector2i(18, 11))
	main.runner.run("cave_calm")
	await _shot_when(main, DataDB.text("cave.calm.n02"), "cave_spring")
	await _settle_box(main)

	# 4. dining hall: an overheard talk (rikka_toma, stage s2) bubble, two cells from the host
	GameState.data.flags = {"ch01.tour_done": true, "ch01.lesson_done": true, "ch01.practical_briefed": true}
	GameState.data.day = 2
	main.ambient.reset()
	main._clear(); main._setup_field_map("an1_dining", Vector2i(13, 10))
	var talk_text := DataDB.text("amb.rikka_toma.s2.1")
	var waited := 0.0
	while not _bubble(main).contains(talk_text) and waited < 30.0:
		await _wait(0.1)
		waited += 0.1
	await _wait(0.3)
	var ok: bool = _bubble(main).contains(talk_text)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/dining_overhear.png" % shot_dir)
	print(("PASS: " if ok else "FAIL: ") + "shot dining_overhear shows the overheard bubble (%s)" % talk_text)
	if not ok: failures += 1
	print("Slice 3.11 shots: ", failures, " failure(s)")
	get_tree().quit(failures)
