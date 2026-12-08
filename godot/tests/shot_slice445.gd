extends Node
# Slice 4.45: the character creation screen fits 480x270 with nothing scrolled off (D9).
# Run with `-- --shots=/some/existing/dir`.
#   xvfb-run -a godot --path godot res://tests/shot_slice445.tscn -- --shots=/path/to/dir
var main
var shot_dir := ""

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): shot_dir = arg.trim_prefix("--shots=")
	call_deferred("_run")

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(0.5)
	main.show_create()
	await _wait(0.5)
	await RenderingServer.frame_post_draw
	if shot_dir != "":
		get_viewport().get_texture().get_image().save_png("%s/create_screen.png" % shot_dir)
	var bottom := 0.0
	for child in main.root_box.get_children():
		bottom = maxf(bottom, child.get_global_rect().end.y)
	print("CREATE_BOTTOM ", bottom, " VIEWPORT ", get_viewport().get_visible_rect().size)
	get_tree().quit(0)
