extends Node
# Slice 3.15 screenshots of the exterior areas, the forest and the cave. Saves PNGs to --shots
# (default /tmp/shots315). Also checks that each painted area is on screen, that water / fountains /
# torches actually change frames, and that no atlas part name was missed (push_error shows in the log).

var shot_dir := "/tmp/shots315"
var failures := 0

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): shot_dir = arg.trim_prefix("--shots=")
	DirAccess.make_dir_recursive_absolute(shot_dir)
	call_deferred("_run")

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

func _check(label: String, ok: bool) -> void:
	print(("PASS: " if ok else "FAIL: ") + label)
	if not ok: failures += 1

func _shot(main: Node, area: String, cell: Vector2i, label: String) -> void:
	main._clear()
	var before := Time.get_ticks_msec()
	main._setup_field_map(area, cell)
	var build_ms := Time.get_ticks_msec() - before
	await _wait(0.7)
	var map: Node = main.field_map
	_check("shot %s shows area %s, painted (build %d ms)" % [label, area, build_ms],
		is_instance_valid(map) and map.area_id == area and map.get_node_or_null("ExteriorGround") != null)
	_check("shot %s: the leader stands on the requested cell" % label, map.cell == cell)
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [shot_dir, label])

# Distinct textures each animated sprite shows within one cycle; keyed by part name or water layer.
func _animated(map: Node) -> Dictionary:
	var animator: Node = map.get_node("ExteriorAnimator")
	var seen: Array = animator.entries.map(func(_e): return {})
	for step in range(10):
		for i in range(animator.entries.size()): seen[i][animator.entries[i][0].texture] = true
		await _wait(0.12)
	var out := {}
	for i in range(animator.entries.size()):
		var sprite: Node = animator.entries[i][0]
		var key := str(sprite.get_meta("part")) if sprite.has_meta("part") else "water" if str(sprite.name).begins_with("ExteriorWater") else str(sprite.name)
		out[key] = mini(int(out.get(key, 9)), seen[i].size())
	return out

func _run() -> void:
	var main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	for flag in ["ch01.tour_done", "ch01.cave_entered", "ch01.m2_cave_calm", "ch01.m2_cave_panic"]: GameState.data.flags[flag] = true
	GameState.data.day = 2
	await _shot(main, "out_front", Vector2i(20, 12), "front_lobby")
	await _shot(main, "out_front", Vector2i(20, 24), "front_fountain")
	await _shot(main, "out_front", Vector2i(10, 20), "front_chapel")
	await _shot(main, "out_front", Vector2i(31, 20), "front_tower")
	await _shot(main, "out_front", Vector2i(20, 38), "front_south")
	var anim: Dictionary = await _animated(main.field_map)
	_check("front: fountain animates through 3 frames %s" % str(anim), anim.get("噴水", 0) == 3)
	await _shot(main, "out_gate", Vector2i(15, 12), "gate")
	await _shot(main, "out_yard", Vector2i(30, 22), "yard_center")
	await _shot(main, "out_yard", Vector2i(13, 14), "yard_northwest")
	await _shot(main, "out_yard", Vector2i(46, 18), "yard_northeast")
	anim = await _animated(main.field_map)
	_check("yard: practice tank water animates %s" % str(anim), anim.get("water", 0) == 3)
	await _shot(main, "out_yard", Vector2i(44, 9), "yard_tank")
	await _shot(main, "out_yard", Vector2i(48, 33), "yard_stands")
	await _shot(main, "out_yard", Vector2i(30, 38), "yard_south")
	await _shot(main, "out_west", Vector2i(16, 20), "west_annex")
	await _shot(main, "out_west", Vector2i(28, 31), "west_workshop")
	await _shot(main, "out_east", Vector2i(10, 16), "east_greenhouse")
	await _shot(main, "out_east", Vector2i(29, 18), "east_training")
	await _shot(main, "out_east", Vector2i(15, 33), "east_beast")
	await _shot(main, "out_dorm", Vector2i(12, 42), "dorm_first")
	await _shot(main, "out_dorm", Vector2i(32, 30), "dorm_plaza")
	await _shot(main, "out_dorm", Vector2i(32, 13), "dorm_bath")
	await _shot(main, "out_dorm", Vector2i(32, 47), "dorm_avenue")
	await _shot(main, "forest", Vector2i(24, 20), "forest_clearing")
	await _shot(main, "forest", Vector2i(10, 22), "forest_pond")
	anim = await _animated(main.field_map)
	_check("forest: pond water animates %s" % str(anim), anim.get("water", 0) == 3)
	await _shot(main, "forest", Vector2i(24, 33), "forest_entrance")
	await _shot(main, "forest", Vector2i(9, 7), "forest_northwest")
	await _shot(main, "forest_deep", Vector2i(20, 26), "forest_deep_entrance")
	await _shot(main, "forest_deep", Vector2i(20, 10), "forest_deep_meeting")
	await _shot(main, "forest_heart", Vector2i(15, 12), "forest_heart_golem")
	GameState.data.flags["ch01.practical_briefed"] = true # Mira waits in the deepest hall
	await _shot(main, "cave", Vector2i(3, 26), "cave_entrance")
	await _shot(main, "cave", Vector2i(26, 12), "cave_b1_hall")
	await _shot(main, "cave", Vector2i(41, 3), "cave_b1_stairs")
	await _shot(main, "cave", Vector2i(37, 21), "cave_b1_pool")
	await _shot(main, "cave_b2", Vector2i(7, 21), "cave_b2_arrival")
	await _shot(main, "cave_b2", Vector2i(35, 21), "cave_b2_camp")
	await _shot(main, "cave_b3", Vector2i(21, 17), "cave_b3_spores")
	await _shot(main, "cave_b3", Vector2i(24, 7), "cave_deepest")
	await _shot(main, "cave_b2", Vector2i(18, 10), "cave_b2_spring")
	anim = await _animated(main.field_map)
	_check("cave: water, wall torches and waterfall animate %s" % str(anim), anim.get("water", 0) == 3 and anim.get("壁の松明", 0) == 3 and anim.get("滝 地底", 0) == 3)
	print("Slice 3.15 shots: ", failures, " failure(s)")
	get_tree().quit(failures)
