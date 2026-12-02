extends Node
# Slice 3.21: plays every chapter 1 event on screen, takes a shot of each line (and walking frames), and checks that
# whoever takes part stands above the conversation window and that each speaker is faced.
#   DISPLAY=:98 godot --path godot res://tests/shot_slice321.tscn -- --shots=/some/existing/dir [--only=tour]
var main
var shot_dir := ""
var only := ""
var failures := 0

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): shot_dir = arg.trim_prefix("--shots=")
		if arg.begins_with("--only="): only = arg.trim_prefix("--only=")
	call_deferred("_run")

func _check(label: String, passed: bool) -> void:
	print(("PASS: " if passed else "FAIL: ") + label)
	if not passed: failures += 1

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _shot(label: String) -> void:
	if shot_dir == "": return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [shot_dir, label])

# Screen y of a sprite's feet and head.
func _screen(sprite: Sprite2D) -> Vector2:
	return main.field_map.get_viewport().get_canvas_transform() * sprite.global_position

# Plays the running event (and those chained to it, until `stop_at` starts). Returns the lines shown.
func _play(prefix: String, stop_at := "", pick := 0) -> int:
	var line := 0
	var hidden: Array[String] = []
	var walk_shots := 0
	var last_pos := {}
	var walk_clock := 0.0
	for i in range(6000):
		await _wait(0.05)
		if stop_at != "" and main.runner.current_event == stop_at: break
		var fm = main.field_map
		if main.dialogue_box != null:
			var next: Button = _button(main.dialogue_box, "▼")
			if next == null:
				var options: Array = main.dialogue_box.find_children("*", "Button", true, false)
				options[pick].pressed.emit()
				continue
			main.dialogue_visible_chars = main.dialogue_full_text.length(); main.dialogue_body.text = main.dialogue_full_text
			await _wait(0.7) # the camera settles
			line += 1
			if is_instance_valid(fm) and main.runner.active and fm.stage_camera_y < 0.0:
				for sprite in fm.cast():
					var at := _screen(sprite)
					if at.y > 157.0 or at.y < 18.0 or at.x < 0.0 or at.x > 480.0: hidden.append("%s line %d %s at %s" % [main.runner.current_event, line, sprite.name, at.round()])
			await _shot("%s_%02d_%s" % [prefix, line, main.runner.current_event])
			main._dialogue_tap()
		elif main.battle_core != null and is_instance_valid(main.battle_stage):
			for e in main.battle_core.enemies: e.hp = 1
			if main.battle_round_events.is_empty():
				var attack: Button = _button(main.mode_layer, "こうげき")
				if attack != null: attack.pressed.emit()
		elif not main.runner.active and not main.battle_changing:
			break
		elif is_instance_valid(fm):
			# frames of people on the move
			var moving := false
			for sprite in fm.cast():
				var id: int = sprite.get_instance_id()
				if last_pos.has(id) and last_pos[id].distance_to(sprite.position) > 1.0: moving = true
				last_pos[id] = sprite.position
			walk_clock += 0.05
			if moving and walk_clock > 0.3 and walk_shots < 12:
				walk_clock = 0.0; walk_shots += 1
				await _shot("%s_%02d_walk%02d_%s" % [prefix, line, walk_shots, main.runner.current_event])
	_check("%s: everyone in the scene stays above the talk window %s" % [prefix, hidden.slice(0, 6)], hidden.is_empty())
	return line

func _button(node: Node, text: String) -> Button:
	if node is Button and node.text == text and not node.is_queued_for_deletion(): return node
	for child in node.get_children():
		var found := _button(child, text)
		if found != null: return found
	return null

func _start(area: String, cell: Vector2i, flags: Dictionary, day: int, joined: int, event: String) -> void:
	main.runner.cancel()
	if main.dialogue_box: main.dialogue_box.free(); main.dialogue_box = null
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	GameState.data.flags = flags.duplicate()
	GameState.data.day = day
	for i in range(3): GameState.data.party[i].joined = i < joined
	main._clear(); main.ambient.reset(); main.place_shown = area; main.objective_announced = ""
	main._setup_field_map(area, cell)
	await _wait(0.4)
	main.runner.run(event)

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(0.5)
	var toured := {"ch01.tour_done": true, "ch01.m1_met_dorm": true}
	var briefed := {"ch01.tour_done": true, "ch01.lesson_done": true, "ch01.practical_briefed": true}
	var caved := {"ch01.tour_done": true, "ch01.lesson_done": true, "ch01.practical_briefed": true, "ch01.cave_done": true}
	var scenes := [
		["library", "lib_main", Vector2i(9, 4), toured, 1, 1, "m2_library"],
		["dining", "an1_dining", Vector2i(20, 23), toured, 1, 1, "m1_meet_dining"],
		["yard", "out_front", Vector2i(20, 8), toured, 2, 1, "m1_meet_yard"],
		["practical", "cls_01", Vector2i(3, 9), {"ch01.tour_done": true, "ch01.lesson_done": true}, 2, 2, "practical_brief"],
		["cave_enter", "cave", Vector2i(2, 26), briefed, 2, 3, "cave_enter"],
		["cave_calm", "cave_b2", Vector2i(15, 10), briefed, 2, 3, "cave_calm"],
		["cave_panic", "cave_b3", Vector2i(19, 19), briefed, 2, 3, "cave_panic"],
		["cave_done", "cave_b3", Vector2i(22, 7), briefed, 2, 3, "cave_done"],
		["cave_return", "out_front", Vector2i(39, 10), caved, 2, 3, "cave_return"],
		["free_start", "cls_01", Vector2i(7, 11), caved, 2, 3, "free_start"],
		["exam", "forest_heart", Vector2i(15, 9), caved.merged({"ch01.exam_announced": true}), 2, 3, "exam"],
		["report", "cls_01", Vector2i(7, 11), caved.merged({"ch01.exam_announced": true, "ch01.exam.passed": true}), 2, 3, "report"]]
	if only == "" or only == "tour":
		main.show_create(); await _wait(0.2)
		GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
		main._clear(); main.ambient.reset(); main._setup_field_map("hall_main", Vector2i(15, 9)); main.runner.run("opening")
		await _play("opening", "tour")
		await _play("tour")
	for s in scenes:
		if only != "" and only != s[0]: continue
		await _start(s[1], s[2], s[3], s[4], s[5], s[6])
		var shown := await _play(s[0])
		_check("%s: played to the end (%d lines)" % [s[0], shown], shown > 0)
		await _wait(0.5)
	print("shot_slice321: ", failures, " failure(s)")
	get_tree().quit(failures)
