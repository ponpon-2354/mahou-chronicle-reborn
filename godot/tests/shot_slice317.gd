extends Node
# Slice 3.17 screenshots: teachers in their labs and the students around campus. Saves PNGs to --shots
# (default /tmp/shots317). Each shot also talks to one person through the real field interaction.

var shot_dir := "/tmp/shots317"
var failures := 0

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): shot_dir = arg.trim_prefix("--shots=")
	DirAccess.make_dir_recursive_absolute(shot_dir)
	call_deferred("_run")

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

func _check(label: String, ok: bool) -> void:
	print(("PASS: " if ok else "FAIL: ") + label)
	if not ok: failures += 1

func _save(label: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [shot_dir, label])

func _shot(main: Node, area: String, cell: Vector2i, label: String) -> void:
	main._clear()
	main._setup_field_map(area, cell)
	await _wait(0.6)
	_check("shot %s: leader stands on %s in %s" % [label, cell, area], main.field_map.area_id == area and main.field_map.cell == cell)
	await _save(label)

# Close the talk window the way a player does (tapping through its pages).
func _close(main: Node) -> void:
	for i in range(12):
		if main.dialogue_box == null: return
		main._dialogue_tap()
		await _wait(0.15)

# Stand below (or, behind furniture, above) the resident, face them, press the interaction and expect their name and current-stage line.
func _talk(main: Node, id: String, label: String, side := Vector2i.DOWN) -> void:
	var Story = load("res://scripts/core/story.gd")
	var who: Dictionary = Story.residents().filter(func(r): return r.id == id)[0]
	var at := Vector2i(int(who.cell[0]), int(who.cell[1]))
	await _shot(main, str(who.area), at + side, label)
	main.field_map.facing = -side
	main.field_map._face_sprites()
	var key := "%s.%s.1" % [id, Story.stage(GameState.data.flags)]
	main.ambient.talk_counts.clear()
	main.field_map.interact()
	await _wait(1.5)
	var seen := "".join(PackedStringArray(main.dialogue_pages)).replace("\n", "") # long lines span pages
	_check("talk %s: shows %s and its line" % [id, Story.speaker_name(id)], Story.speaker_name(id) in seen and DataDB.text(key) in seen)
	await _save(label + "_talk")
	await _close(main)

func _run() -> void:
	var main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	for member in GameState.data.party: member.joined = true
	for flag in ["ch01.tour_done", "ch01.m1_met_yard", "ch01.m1_met_dining", "ch01.m2_seen_library", "ch01.lesson_done"]: GameState.data.flags[flag] = true
	GameState.data.day = 2
	await _talk(main, "npc.t01", "lab01_t01")
	await _talk(main, "npc.t03", "lab03_t03")
	await _talk(main, "npc.t20", "lab20_t20")
	await _talk(main, "npc.lutz", "library", Vector2i.UP)
	await _talk(main, "npc.kevin", "dining")
	await _talk(main, "npc.bruno", "yard")
	await _talk(main, "npc.sophie", "dorm_lounge")
	await _shot(main, "m1_lobby", Vector2i(15, 17), "lobby")
	await _shot(main, "m2_west", Vector2i(23, 6), "research_corridor")
	await _shot(main, "cls_02", Vector2i(7, 7), "classroom")
	await _shot(main, "an1_dining", Vector2i(16, 16), "dining_wide")
	await _shot(main, "lib_main", Vector2i(20, 12), "library_wide")
	await _shot(main, "out_front", Vector2i(20, 27), "front_yard")
	await _shot(main, "train", Vector2i(15, 13), "training_hall")
	await _shot(main, "tower", Vector2i(7, 7), "tower")
	await _shot(main, "d1_2study", Vector2i(7, 7), "dorm_study")
	print("Slice 3.17 shots: ", failures, " failure(s)")
	get_tree().quit(failures)
