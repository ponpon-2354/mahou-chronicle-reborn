extends SceneTree
# Slice 3.72: the six magic machines stand in their places, can be walked up to and talked to (first and second
# term), speak without hiragana, and the new guard room of the 飛空艇港 is reached through its door.
#   xvfb-run godot --path godot --script "res://tests/drive_slice372.gd" [-- <screenshot dir>]

# id suffix, area, cell of the machine, cell the party comes in on
const UNITS := [
	[1, "an_kitchen", Vector2i(3,2), Vector2i(8,9)],
	[2, "an_kitchen", Vector2i(12,6), Vector2i(8,9)],
	[3, "guard", Vector2i(5,3), Vector2i(5,7)],
	[4, "hm_room", Vector2i(3,3), Vector2i(10,17)],
	[5, "dm_room", Vector2i(2,3), Vector2i(7,11)],
	[6, "port_guard", Vector2i(5,3), Vector2i(5,7)],
]
var failures := 0
var main: Node
var shots := ""

func _initialize() -> void:
	_run()

func _check(label: String, passed: bool) -> void:
	print(("PASS: " if passed else "FAIL: ") + label)
	if not passed: failures += 1

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout

func _open(area: String, cell: Vector2i) -> void:
	main._clear(); main.place_shown = area; main._setup_field_map(area, cell); main._restore_controls()
	await _wait(0.5)

func _shot(label: String) -> void:
	if shots == "": return
	await RenderingServer.frame_post_draw
	get_root().get_texture().get_image().save_png("%s/%s.png" % [shots, label])

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty(): shots = args[0]
	main = load("res://scenes/Main.tscn").instantiate()
	get_root().add_child(main)
	await _wait(1.0)
	var gs := get_root().get_node("GameState")
	gs.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	var hiragana := RegEx.create_from_string("[ぁ-ゖ]")
	for second in [false, true]:
		var flags := {"ch01.tour_done": true, "ch01.m1_met_dorm": true, "ch01.m1_met_dining": true, "ch01.m1_met_yard": true, "ch01.m2_seen_library": true}
		if second:
			for f in ["ch01.lesson_done", "ch01.cave_done", "ch01.exam_announced", "ch01.exam.passed", "ch01.forest_resolved", "ch01.report_done", "ch01.term1_done", "ch01.second_term"]: flags[f] = true
		gs.data.flags = flags
		gs.data.day = 20 if second else 2
		var term := "second" if second else "first"
		for unit in UNITS:
			main.ambient.reset()
			await _open(unit[1], unit[3])
			var fm = main.field_map
			var at: Vector2i = unit[2]
			var id := "npc.madou%d" % unit[0]
			_check("%s term: %s stands in %s on %s" % [term, id, unit[1], at], fm.places.get(at, []) == ["npc", id])
			var from := Vector2i(-1, -1)
			for d in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
				if not fm._walk_path(unit[3], at + d).is_empty(): from = at + d; break
			_check("%s term: %s can be walked up to" % [term, id], from.x >= 0)
			if from.x < 0: continue
			await _open(unit[1], from)
			fm = main.field_map
			fm.facing = at - from; fm._face_sprites()
			fm.interact()
			await _wait(1.5)
			var said: String = main.dialogue_full_text
			var prefix := "npc2." if second else "npc."
			var key_ok: bool = main._npc_line_key(id).begins_with(prefix + "madou%d." % unit[0])
			_check("%s term: %s answers without hiragana (%s)" % [term, id, said], main.dialogue_box != null and said != "" and hiragana.search(said) == null and key_ok)
			await _shot("%s_madou%d" % [term, unit[0]])
			# Close the talk window before teleporting on: _clear() keeps an open dialogue and
			# _restore_controls() then refuses to hand control back, which would block all movement.
			for i in range(10):
				if main.dialogue_box == null: break
				main._dialogue_tap()
				await _wait(0.2)
	# the door of the new guard room, there and back
	for step in [["out_port", Vector2i(33,18), "up", "port_guard"], ["port_guard", Vector2i(5,7), "down", "out_port"]]:
		await _open(step[0], step[1])
		if step[0] == "out_port": await _shot("port_guard_outside")
		main.field_map.move_dir(step[2])
		await _wait(2.0)
		_check("door: %s leads to %s" % [step[0], step[3]], main.field_map.area_id == step[3])
	print("SLICE372 DONE failures=%d" % failures)
	quit(1 if failures > 0 else 0)
