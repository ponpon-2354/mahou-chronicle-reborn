extends Node
# Screenshots of every interior area and the battle screen (visual check).
# Run: godot --path . res://tests/shot_interior.tscn -- --shots=<existing dir>

var shot_dir := "user://"
var main

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): shot_dir = arg.trim_prefix("--shots=")
	call_deferred("_run")

func _shot(label: String) -> void:
	await get_tree().create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [shot_dir, label])

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	for member in GameState.data.party:
		member.joined = true
	GameState.data.day = 2
	for view in [["hall", Vector2i(15, 7)], ["hall", Vector2i(15, 14), "hall_south"], ["hall", Vector2i(15, 2), "hall_north"], ["classroom", Vector2i(21, 7)], ["dorm", Vector2i(5, 8)], ["dining", Vector2i(3, 8)], ["shop", Vector2i(5, 7)], ["floor2", Vector2i(10, 7)], ["floor2", Vector2i(23, 8), "floor2_office"], ["basement", Vector2i(2, 2)], ["tower", Vector2i(2, 10)]]:
		main._clear()
		main._setup_field_map(view[0], view[1])
		main.field_map.facing = Vector2i.RIGHT
		main.field_map.call_deferred("_build_party_sprites")
		await _shot(view[2] if view.size() > 2 else view[0])
	for member in GameState.data.party:
		member.spells = ["spell.fire_1"]
	main._start_battle(["enemy.exam_construct"], {})
	await _shot("battle_command")
	main._show_spell_menu()
	await _shot("battle_spell")
	main._show_item_menu()
	await _shot("battle_item")
	main._show_battle_commands()
	main._battle_action("attack")
	if main.battle_round_events.is_empty(): main._submit_battle_command(main.battle_pending_command)
	await _shot("battle_log")
	get_tree().quit()
