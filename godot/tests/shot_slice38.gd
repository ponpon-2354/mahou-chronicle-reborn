extends Node

# Slice 3.8 check: new character art on the field. Saves screenshots to --shots dir
# (default /tmp/shots38) and prints the feet line of every NPC relative to its cell.
# Expected: every NPC prints FEET 12 (same ground line as the standard 16x24 NPCs).

var shot_dir := "/tmp/shots38"

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shot_dir = arg.trim_prefix("--shots=")
	DirAccess.make_dir_recursive_absolute(shot_dir)
	var main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(1.0).timeout
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	for member in GameState.data.party:
		member.joined = true
	main._clear()
	main._setup_field_map("hall", Vector2i(15, 14))
	await get_tree().create_timer(1.0).timeout
	_report_feet(main.field_map, "hall")
	await _shot("hall")
	# Walking: step the leader right, capture mid-walk.
	main.field_map.move_dir("right")
	await get_tree().create_timer(0.08).timeout
	await _shot("hall-walk")
	await get_tree().create_timer(1.0).timeout
	main.field_map.setup("out_front", Vector2i(20, 20))
	await get_tree().create_timer(1.0).timeout
	_report_feet(main.field_map, "out_front")
	await _shot("out_front")
	main.field_map.setup("an2_shop", Vector2i(5, 7))
	await get_tree().create_timer(1.0).timeout
	_report_feet(main.field_map, "an2_shop")
	await _shot("an2_shop")
	main.field_map.setup("floor2", Vector2i(15, 15))
	await get_tree().create_timer(1.0).timeout
	_report_feet(main.field_map, "floor2")
	await _shot("floor2")
	main.field_map.setup("classroom", Vector2i(12, 8))
	await get_tree().create_timer(1.0).timeout
	_report_feet(main.field_map, "classroom")
	await _shot("classroom")
	get_tree().quit()

func _report_feet(field: Node, area: String) -> void:
	for child in field.get_children():
		if child is Sprite2D and not child.region_enabled and child.texture != null and child.texture.resource_path.contains("npc_"):
			# Sprite2D draws its top-left at position+offset, so the feet (bottom edge) sit at offset.y + height.
			var feet: float = child.offset.y + float(child.texture.get_height())
			print("FEET ", area, " tex=", child.texture.resource_path.get_file(), " feet_from_cell=", feet)

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img = get_viewport().get_texture().get_image()
	img.save_png("%s/shot_%s.png" % [shot_dir, name])
	print("SHOT ", name, " ", img.get_size())
