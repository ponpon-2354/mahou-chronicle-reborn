extends "res://tests/drive_slice326.gd"
# Slice 3.79: the flight scenes on a window wider than 16:9 (a phone held sideways).
#   xvfb-run -a -s "-screen 0 1600x900x24" godot --path godot res://tests/shot_slice379.tscn -- --shots=/some/existing/dir

func _run() -> void:
	get_window().size = Vector2i(852, 393) # about 585x270 logical
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	_party_of_three({"ch01.term1_done": true})
	print("visible ", get_viewport().get_visible_rect().size)
	for small in [false, true]:
		await _field("out_port", Vector2i(20, 15))
		main.field_map._fly_airship(small)
		await _wait(2.5)
		await _shot("flight_small" if small else "flight_large")
	main.field_map._crash_airship()
	var at := 0.0
	for shot in [["crash_smoke", 1.5], ["crash_fall", 4.4], ["crash_jolt", 5.5], ["crash_dust", 6.2]]:
		await _wait(shot[1] - at)
		at = shot[1]
		await _shot(shot[0])
	get_tree().quit()
