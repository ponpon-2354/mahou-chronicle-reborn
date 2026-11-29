extends Node

func _ready() -> void:
	var main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(1.0).timeout
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	for member in GameState.data.party:
		member.joined = true
	main._clear()
	main._setup_field_map("hall", Vector2i(15, 14))
	await get_tree().create_timer(1.0).timeout
	await _shot("hall")
	main.field_map.setup("classroom", Vector2i(12, 8))
	await get_tree().create_timer(1.0).timeout
	await _shot("classroom")
	main.field_map.setup("out_front", Vector2i(20, 20))
	await get_tree().create_timer(1.0).timeout
	await _shot("out_front")
	get_tree().quit()

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img = get_viewport().get_texture().get_image()
	img.save_png("/tmp/shots/shot_%s.png" % name)
	print("SHOT ", name, " ", img.get_size())
