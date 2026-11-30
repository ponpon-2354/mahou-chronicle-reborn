extends Node
# Slice 3.16 screenshots through the real events: ceremony, lesson (seats, teacher, fireball), talking pairs,
# stairs and doors. Run with `-- --shots=/some/existing/dir`.
var main
var shot_dir := ""

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): shot_dir = arg.trim_prefix("--shots=")
	call_deferred("_run")

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _shot(label: String) -> void:
	if shot_dir == "": return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [shot_dir, label])

# Runs the current event line by line; takes a shot at each named line, and mid-flight of each effect.
func _play(shots: Dictionary, prefix: String) -> void:
	var fx_count := 0
	var seen_fx := {}
	for i in range(4000):
		await _wait(0.05)
		if is_instance_valid(main.field_map):
			var fx: Node = main.field_map.get_node_or_null("SpellFx")
			if fx != null and not seen_fx.has(fx.get_instance_id()) and fx.progress > 0.42:
				seen_fx[fx.get_instance_id()] = true; fx_count += 1
				await _shot("%s_fx%d_%s" % [prefix, fx_count, fx.kind])
		if main.dialogue_box != null:
			for key in shots.keys():
				var text: String = DataDB.text(key)
				if main.dialogue_full_text.contains(text.substr(0, 10)) and main.dialogue_visible_chars >= main.dialogue_full_text.length():
					await _shot(shots[key]); shots.erase(key)
			if main.dialogue_visible_chars >= main.dialogue_full_text.length(): main._dialogue_tap()
			else:
				main.dialogue_visible_chars = main.dialogue_full_text.length(); main.dialogue_body.text = main.dialogue_full_text
		elif not main.runner.active:
			return
		if prefix == "ceremony" and GameState.data.flags.get("ch01.tour_done", false) == false and main.runner.current_event == "tour": return

func _open(area: String, cell: Vector2i, label: String) -> void:
	main.runner.cancel()
	if main.dialogue_box: main.dialogue_box.free(); main.dialogue_box = null
	main._clear(); main.place_shown = area; main._setup_field_map(area, cell); main._restore_controls()
	await _wait(0.5)
	await _shot(label)

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(0.5)
	main.show_create(); await _wait(0.2)
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	main._clear(); main.ambient.reset(); main._setup_field_map("hall_main", Vector2i(15, 9)); main.runner.run("opening")
	await _play({"opening.n04": "ceremony_lineup", "opening.al03": "ceremony_speech", "opening.magic02": "ceremony_after_magic", "opening.el04": "ceremony_end"}, "ceremony")
	main.runner.cancel()
	GameState.data.flags = {"ch01.tour_done": true, "ch01.m1_met_dorm": true}
	await _open("hall_main", Vector2i(15, 9), "hall_after_ceremony")
	await _open("hm_room", Vector2i(10, 8), "office_headmaster")
	await _open("dm_room", Vector2i(7, 8), "office_vice")
	GameState.data.day = 2
	await _open("cls_01", Vector2i(7, 5), "classroom_before_lesson_desk")
	await _open("cls_01", Vector2i(7, 11), "classroom_before_lesson_door")
	main._check_triggers()
	await _wait(0.6)
	await _shot("lesson_start")
	await _play({"lesson.theory": "lesson_theory", "lesson.m1_fail": "lesson_m1_fail"}, "lesson")
	await _wait(0.4)
	await _shot("lesson_end_objective")
	GameState.data.day = 1
	await _open("out_front", Vector2i(13, 12), "pair_gareth_rikka")
	GameState.data.day = 2
	await _open("an1_dining", Vector2i(13, 12), "pair_rikka_toma")
	main.field_map.move_dir("up"); await _wait(0.3)
	GameState.data.flags = {"ch01.tour_done": true}
	await _open("an1_dining", Vector2i(12, 10), "talk_before")
	main.field_map.move_dir("right"); await _wait(0.3); main.field_map.interact(); await _wait(0.6)
	await _shot("talk_faces_player")
	await _open("m1_lobby", Vector2i(15, 8), "stairs_lobby_top")
	await _open("m2_hall", Vector2i(15, 13), "stairs_m2_bottom")
	await _open("m2_hall", Vector2i(15, 4), "doors_m2_top")
	await _open("m1_west", Vector2i(37, 5), "doors_corridor")
	await _open("m1_north", Vector2i(15, 6), "stairs_north")
	await _open("tower", Vector2i(6, 10), "legacy_tower")
	await _open("basement", Vector2i(3, 3), "legacy_basement")
	await _open("hall_main", Vector2i(28, 20), "door_side_hall")
	await _open("cave", Vector2i(2, 14), "legacy_cave")
	await _open("out_front", Vector2i(20, 8), "door_front")
	await _open("out_front", Vector2i(34, 19), "door_tower_outside")
	await _open("out_front", Vector2i(38, 11), "door_cave_outside")
	await _open("out_yard", Vector2i(30, 41), "door_yard")
	await _open("an1_dining", Vector2i(3, 10), "door_dining")
	await _open("d1_f2", Vector2i(18, 8), "stairs_dorm")
	await _open("lib_main", Vector2i(36, 7), "stairs_library")
	get_tree().quit()
