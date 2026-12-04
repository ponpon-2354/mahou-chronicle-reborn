extends "res://tests/drive_slice326.gd"
# Slice 3.61: pictures of the 飛空艇港 and the flight scenes (the ships' design and the berths).
#   xvfb-run -a godot --path godot res://tests/shot_slice361.tscn -- --shots=/some/existing/dir

# The port as seen with the camera held at `centre` (map pixels), `zoom` times the usual size, nobody in view.
func _look(centre: Vector2, zoom: float, label: String) -> void:
	await _field("out_port", Vector2i(2, 15))
	var fm = main.field_map
	for sprite in fm.party_sprites: sprite.hide()
	var camera := Camera2D.new()
	camera.position = centre; camera.zoom = Vector2(zoom, zoom)
	fm.add_child(camera); camera.make_current()
	await _wait(0.5)
	await _shot(label)

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	_party_of_three({"ch01.term1_done": true})
	await _look(Vector2(840, 140), 0.72, "port_large")
	await _look(Vector2(328, 370), 0.9, "port_small")
	var width: int = (await _width()) * 16
	await _look(Vector2(width / 2.0, 210), 480.0 / width, "port_all")
	await _field("out_port", Vector2i(52, 12))
	await _shot("port_gate")
	for small in [false, true]:
		await _field("out_port", Vector2i(52, 15))
		main.field_map._fly_airship(small)
		await _wait(2.5)
		await _shot("flight_small" if small else "flight_large")
	get_tree().quit()

func _width() -> int:
	await _field("out_port", Vector2i(2, 15))
	return main.field_map.map_size.x
