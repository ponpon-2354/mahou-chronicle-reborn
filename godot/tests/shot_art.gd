extends Node
func _ready() -> void:
	var main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(1.2).timeout
	await _shot("title")
	main.show_school()
	await get_tree().create_timer(0.8).timeout
	await _shot("school")
	main.show_forest()
	await get_tree().create_timer(0.8).timeout
	await _shot("forest")
	main._start_battle(["enemy.elder_treant"], {})
	await get_tree().create_timer(0.8).timeout
	await _shot("battle_boss")
	main._start_battle(["enemy.moss_slime", "enemy.forest_wolf"], {})
	await get_tree().create_timer(0.8).timeout
	await _shot("battle_duo")
	get_tree().quit()
func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img = get_viewport().get_texture().get_image()
	img.save_png("/home/hatch/workspace/art-check/ai-cast/shot_%s.png" % name)
	print("SHOT ", name, " ", img.get_size())
