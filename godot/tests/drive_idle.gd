extends Node

var failures := 0

func _ready() -> void:
	call_deferred("_run")

func _check(label: String, passed: bool) -> void:
	print(("PASS: " if passed else "FAIL: ") + label)
	if not passed:
		failures += 1

func _run() -> void:
	var main = load("res://scenes/Main.tscn").instantiate()
	get_tree().root.add_child(main)
	await get_tree().process_frame
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	for member in GameState.data.party:
		member.joined = true
	GameState.data.location = "school"
	main._setup_field_map("out_front", Vector2i(20, 20))
	await get_tree().process_frame
	await get_tree().process_frame
	var fm = main.field_map
	_check("field map in out_front", fm != null and fm.area_id == "out_front")
	_check("npc sprites registered for idle", fm.npc_sprites.size() >= 2)
	var leader_frames := {}
	var npc_frames := {}
	var npc: Sprite2D = fm.npc_sprites[0].sprite
	for i in range(10):
		leader_frames[fm.leader.region_rect.position.x] = true
		npc_frames[npc.region_rect.position.x] = true
		await get_tree().create_timer(0.09).timeout
	_check("leader steps in place while idle (multiple frames)", leader_frames.size() >= 3)
	_check("npc steps in place while idle (multiple frames)", npc_frames.size() >= 3)
	_check("leader stays on the front row while idle", fm.leader.region_rect.position.y == 0)
	print("FAILURES: ", failures)
	get_tree().quit(failures)
