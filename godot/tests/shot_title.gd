extends SceneTree

func _initialize() -> void:
	_capture()

func _capture() -> void:
	var packed = load("res://scenes/Main.tscn")
	if packed == null:
		print("SHOT FAIL: no scene")
		quit(1)
		return
	root.add_child(packed.instantiate())
	for i in range(45):
		await process_frame
	var img = root.get_texture().get_image()
	img.save_png("/tmp/shot_title.png")
	var big = img.duplicate()
	big.resize(img.get_width() * 3, img.get_height() * 3, Image.INTERPOLATE_NEAREST)
	big.save_png("/tmp/shot_title_big.png")
	print("SHOT OK ", img.get_width(), "x", img.get_height())
	quit(0)
