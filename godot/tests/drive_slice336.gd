extends Node
# Slice 3.36: "話す" works while standing on a transfer circle. xvfb-run -a godot --path godot res://tests/drive_slice336.tscn
var failures := 0
const FM = preload("res://scripts/modes/field_map.gd")
const DIRS := [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
var main

func _check(label: String, passed: bool) -> void:
	print(("PASS: " if passed else "FAIL: ") + label)
	if not passed: failures += 1

func _wait(seconds: float) -> void: await get_tree().create_timer(seconds).timeout

func _field(area: String, cell: Vector2i) -> void:
	main._clear(); main._setup_field_map(area, cell)
	await _wait(0.4)

func _menu_open() -> bool:
	return main.dialogue_box != null and main.dialogue_box.name == "TransferMenu"

func _press_talk() -> void:
	for control in main.field_controls:
		if control is Button and control.text == "話す": control.pressed.emit()
	await _wait(0.2)

func _choose(name: String) -> void:
	var button: Button = main.dialogue_box.find_child(name, true, false) if main.dialogue_box != null else null
	_check("button %s exists" % name, button != null)
	if button != null: button.pressed.emit()

func _ready() -> void: call_deferred("_run")

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(0.8)
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	for p in GameState.data.party: p["joined"] = true
	_check("build id", main.BUILD_ID == "slice336-transferfix-20261202")
	# 1. on the circle, every facing, all six places: the talk button opens the menu
	for area in FM.TRANSFER_AREAS:
		await _field(area, FM.TRANSFER_CELLS[area])
		for dir in DIRS:
			main.field_map.facing = dir
			await _press_talk()
			_check("%s: on the circle facing %s opens the menu" % [area, dir], _menu_open())
			if _menu_open():
				_choose("Go_cancel"); await _wait(0.2)
	# 2. from the next cell, facing the circle (as before)
	for area in FM.TRANSFER_AREAS:
		await _field(area, FM.transfer_arrival(area))
		main.field_map.facing = Vector2i.UP
		await _press_talk()
		_check("%s: from the next cell opens the menu" % area, _menu_open())
		if _menu_open():
			_choose("Go_cancel"); await _wait(0.2)
		main.field_map.facing = Vector2i.DOWN
		await _press_talk()
		_check("%s: next cell facing away does nothing" % area, main.dialogue_box == null)
	# 3. walk onto the circle like a player, talk, choose: the party arrives
	await _field("out_front", FM.transfer_arrival("out_front"))
	main.field_map.press_direction("up"); await _wait(0.05)
	main.field_map.held_direction = ""
	await _wait(0.5)
	_check("walked onto the circle", main.field_map.cell == FM.TRANSFER_CELLS["out_front"])
	await _press_talk()
	_check("menu opens after walking on", _menu_open())
	for to in ["m1_lobby", "out_dorm"]:
		_choose("Go_" + to)
		await _wait(2.5)
		var fm = main.field_map
		_check("-> %s: area and cell" % to, fm.area_id == to and fm.cell == FM.transfer_arrival(to))
		_check("-> %s: free again" % to, not main.field_transitioning and not fm.pending_transition and not main._field_blocked())
		if to == "m1_lobby":
			fm.press_direction("up"); await _wait(0.05)
			fm.held_direction = ""
			await _wait(0.5)
			await _press_talk()
			_check("menu opens on the arrival side's circle", _menu_open())
	print("Slice 3.36 drive done: ", failures, " failure(s)")
	get_tree().quit(1 if failures > 0 else 0)
