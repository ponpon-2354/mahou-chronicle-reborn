extends Node
# Slice 3.34: the transfer devices (six places). xvfb-run -a godot --path godot res://tests/drive_slice334.tscn
var failures := 0
const FM = preload("res://scripts/modes/field_map.gd")
var main

func _check(label: String, passed: bool) -> void:
	print(("PASS: " if passed else "FAIL: ") + label)
	if not passed: failures += 1

func _wait(seconds: float) -> void: await get_tree().create_timer(seconds).timeout

func _field(area: String, cell := Vector2i(-1, -1)) -> void:
	main._clear(); main._setup_field_map(area, cell)
	await _wait(0.4)

func _ready() -> void: call_deferred("_run")

func _button(name: String) -> Button:
	return main.dialogue_box.find_child(name, true, false) if main.dialogue_box != null else null

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(0.8)
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	for p in GameState.data.party: p["joined"] = true
	_check("build id", main.BUILD_ID == "slice334-transfer-20261202")
	# 1. every device stands on a plain walkable cell, with a walkable arrival cell next to it
	for area in FM.TRANSFER_AREAS:
		await _field(area)
		var fm = main.field_map
		var at: Vector2i = fm.TRANSFER_CELLS[area]
		var arrive: Vector2i = fm.transfer_arrival(area)
		_check("%s: device cell walkable and interactive" % area, not fm.solids.has(at) and not fm.transitions.has(at) and fm.places.get(at, []) == ["transfer", area])
		_check("%s: arrival cell walkable" % area, not fm.solids.has(arrive) and not fm.transitions.has(arrive) and not fm.places.has(arrive))
	# 2. use every device once: the destinations are the other five, and every arrival is right
	var order: Array = FM.TRANSFER_AREAS
	for i in range(order.size()):
		var from: String = order[i]
		var to: String = order[(i + 1) % order.size()]
		await _field(from, main.field_map.transfer_arrival(from))
		var fm = main.field_map
		fm.facing = Vector2i.UP
		fm.interact()
		await _wait(0.2)
		_check("%s: menu opens" % from, main.dialogue_box != null and main.dialogue_box.name == "TransferMenu")
		var count := 0
		for a in order:
			var b := _button("Go_" + a)
			if a == from: _check("%s: own place not listed" % from, b == null)
			elif b != null: count += 1
		_check("%s: five destinations and cancel" % from, count == 5 and _button("Go_cancel") != null)
		_check("%s: field blocked while the menu is open" % from, main._field_blocked())
		_button("Go_" + to).pressed.emit()
		await _wait(0.3)
		_check("%s: moving blocks input" % from, main.field_transitioning or main.field_map.pending_transition)
		await _wait(2.2)
		fm = main.field_map
		var arrive: Vector2i = fm.transfer_arrival(to)
		_check("%s -> %s: area" % [from, to], fm.area_id == to)
		_check("%s -> %s: arrival cell" % [from, to], fm.cell == arrive and not fm.solids.has(fm.cell))
		_check("%s -> %s: free again" % [from, to], not main.field_transitioning and not fm.pending_transition and not main._field_blocked())
		_check("%s -> %s: party behind the hero" % [from, to], fm.followers.size() == 2 and fm.followers[0].position.distance_to(fm.leader.position) > 20.0 and fm.followers[0].position.y > fm.leader.position.y)
		_check("%s -> %s: save position matches" % [from, to], main.field_map.area_id == to and SaveManager.position_provider.call().area == to and SaveManager.position_provider.call().cell == arrive)
	# 3. cancel does nothing; walking, events and the command window refuse
	await _field("out_front", main.field_map.transfer_arrival("out_front"))
	var fm = main.field_map
	fm.facing = Vector2i.UP
	fm.interact(); await _wait(0.2)
	_button("Go_cancel").pressed.emit(); await _wait(0.3)
	_check("cancel: stays, free", main.dialogue_box == null and fm.area_id == "out_front" and not main._field_blocked())
	main.runner.run("sleep") if false else null
	main.field_transitioning = true
	main._show_transfer_menu()
	_check("refused during a transition", main.dialogue_box == null)
	main.field_transitioning = false
	fm.walking = true
	main._show_transfer_menu()
	_check("refused while walking", main.dialogue_box == null)
	fm.walking = false
	main.dialogue_box = PanelContainer.new(); main.ui_layer.add_child(main.dialogue_box)
	fm.interact()
	_check("refused while a window is open", main.dialogue_box.name != "TransferMenu")
	main.dialogue_box.queue_free(); main.dialogue_box = null
	print("Slice 3.34 drive done: ", failures, " failure(s)")
	get_tree().quit(1 if failures > 0 else 0)
