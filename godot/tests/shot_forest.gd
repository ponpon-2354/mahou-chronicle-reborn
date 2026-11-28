extends Node

func _ready() -> void:
	var main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(1.0).timeout
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	for member in GameState.data.party:
		member.joined = true
	main._clear()
	main._setup_field_map("forest", Vector2i(24, 34))
	await get_tree().create_timer(1.0).timeout
	await _shot("forest_spawn")
	var fm = main.field_map
	var encounters := [0]
	fm.encounter.connect(func() -> void: encounters[0] += 1)
	var dirs := ["up", "up", "left", "down", "down", "right"]
	var di := 0
	var moved := 0
	var last_cell: Vector2i = fm.cell
	while moved < 150:
		if not is_instance_valid(fm):
			break
		if is_instance_valid(main.battle_stage):
			break
		if not fm.walking and not fm.pending_transition:
			fm.move_dir(dirs[di % dirs.size()])
			di += 1
		await get_tree().create_timer(0.05).timeout
		if is_instance_valid(fm) and fm.cell != last_cell:
			moved += 1
			last_cell = fm.cell
	print("ENCOUNTER_TEST moved=", moved, " encounters=", encounters[0], " battle_started=", is_instance_valid(main.battle_stage), " map_alive=", is_instance_valid(fm))
	await _shot("forest_after")
	get_tree().quit()

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img = get_viewport().get_texture().get_image()
	img.save_png("/tmp/shots/shot_%s.png" % name)
	print("SHOT ", name, " ", img.get_size())
