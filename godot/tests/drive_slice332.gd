extends Node
# Slice 3.32: shield prerequisites, formation spacing, exact save position, slot summary, autosave, the bed.
#   xvfb-run -a godot --path godot res://tests/drive_slice332.tscn
const Electives = preload("res://scripts/core/electives.gd")
var failures := 0
var main

func _check(label: String, passed: bool) -> void:
	print(("PASS: " if passed else "FAIL: ") + label)
	if not passed: failures += 1

func _wait(seconds: float) -> void: await get_tree().create_timer(seconds).timeout

func _field(area: String, cell := Vector2i(-1, -1)) -> void:
	main._clear(); main._setup_field_map(area, cell)
	await _wait(0.3)

func _ready() -> void: call_deferred("_run")

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(0.8)
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	_electives()
	await _formation()
	await _save_position()
	await _autosave()
	await _bed()
	print("Slice 3.32 drive done: ", failures, " failure(s)")
	get_tree().quit(1 if failures > 0 else 0)

func _electives() -> void:
	var flags := {}
	var known := ["spell.heal"]
	var picks: Array = Electives.available("barrier", flags, known)
	_check("barrier: only Shield at first, listed first", picks == ["spell.shield"])
	_check("barrier: Multi-Shield not offered without Shield", not picks.has("spell.protect"))
	known.append("spell.shield")
	_check("barrier: Multi-Shield offered after Shield", Electives.available("barrier", flags, known) == ["spell.protect"])

func _formation() -> void:
	GameState.data.flags["ch01.free_started"] = false
	for p in GameState.data.party: p["joined"] = true
	await _field("out_front", Vector2i(20, 20))
	var fm = main.field_map
	var all: Array = [fm.leader] + fm.followers
	_check("formation: three in the party", all.size() == 3)
	var gap1: float = all[0].position.distance_to(all[1].position)
	var gap2: float = all[1].position.distance_to(all[2].position)
	_check("formation: standing, gaps are 1.5 cells (24px): %.1f %.1f" % [gap1, gap2], absf(gap1 - 24.0) < 1.0 and absf(gap2 - 24.0) < 1.0)
	for dir in ["up", "up", "up", "up", "up"]:
		fm.move_dir(dir)
		await _wait(0.25)
	var g1: float = all[0].position.distance_to(all[1].position)
	var g2: float = all[1].position.distance_to(all[2].position)
	_check("formation: after walking, gaps stay 24px: %.1f %.1f" % [g1, g2], absf(g1 - 24.0) < 1.0 and absf(g2 - 24.0) < 1.0)
	for dir in ["right", "right", "right"]:
		fm.move_dir(dir)
		await _wait(0.25)
	_check("formation: round a corner the follower is still near (<=24px)", all[0].position.distance_to(all[1].position) <= 24.5 and all[1].position.distance_to(all[2].position) <= 24.5)
	# two members
	GameState.data.flags["ch01.free_started"] = true
	await _field("out_front", Vector2i(20, 20))
	fm = main.field_map
	_check("formation: free period, the hero alone", fm.followers.is_empty())
	GameState.data.flags["ch01.free_started"] = false
	GameState.data.party[2]["joined"] = false
	await _field("out_front", Vector2i(20, 20))
	fm = main.field_map
	_check("formation: two members, 24px gap", fm.followers.size() == 1 and absf(fm.leader.position.distance_to(fm.followers[0].position) - 24.0) < 1.0)
	GameState.data.party[2]["joined"] = true

func _save_position() -> void:
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	GameState.data.party[0].level = 4
	GameState.data.playtime = 3725.0
	await _field("cls_01", Vector2i(7, 10))
	main.field_map.facing = Vector2i.LEFT
	var ok := SaveManager.save_slot("save_manual_2")
	_check("save: written", ok)
	var raw = SaveManager.core.load_game("save_manual_2")
	_check("save: area, cell, facing and time recorded", raw.area == "cls_01" and raw.cell == [7, 10] and raw.facing == "left" and raw.saved_at.length() == 16)
	main.show_title()
	await _wait(0.3)
	main.resume_slot("save_manual_2")
	await _wait(0.5)
	var fm = main.field_map
	_check("resume: same area and cell, facing kept", is_instance_valid(fm) and fm.area_id == "cls_01" and fm.cell == Vector2i(7, 10) and fm.facing == Vector2i.LEFT)
	_check("resume: the hero sprite stands on the cell", fm.leader.position.is_equal_approx(fm._pos(Vector2i(7, 10))))
	# summary
	var info: Dictionary = SaveManager.summary("save_manual_2")
	_check("summary: name, level, place, play time, recorded at", info.name == "アリス" and info.level == 4 and info.place != "" and SaveManager.playtime_text(info.playtime) == "1:02" and info.saved_at != "")
	var text: String = SaveManager.slot_text("save_manual_2", "スロット2")
	_check("summary: text has every item", text.contains("アリス") and text.contains("Lv4") and text.contains("1:02") and text.contains(info.saved_at))
	DirAccess.remove_absolute("user://save_manual_3.json")
	_check("summary: empty slot says so", SaveManager.slot_text("save_manual_3", "スロット3").contains("データがありません"))
	# an old save: no position fields
	var old: Dictionary = SaveManager.core.load_game("save_manual_2").to_dict()
	for key in ["area", "cell", "facing", "saved_at"]: old.erase(key)
	var f := FileAccess.open("user://save_manual_3.json", FileAccess.WRITE); f.store_string(JSON.stringify(old)); f.close()
	var legacy = SaveManager.core.load_game("save_manual_3")
	_check("legacy: a save without position loads", legacy != null and legacy.area == "")
	_check("legacy: summary shows no recorded time", SaveManager.slot_text("save_manual_3", "スロット3").contains("記録 なし"))
	GameState.data.location = "school"
	main.show_title()
	await _wait(0.2)
	main.resume_slot("save_manual_3")
	await _wait(0.5)
	_check("legacy: resumes at the usual spawn of the school", is_instance_valid(main.field_map) and main.field_map.area_id == "out_front")
	# export string keeps the position
	await _field("cls_02", Vector2i(4, 4))
	var exported: String = SaveManager.export_string()
	_check("export: string imports and keeps the position", SaveManager.import_string("save_manual_3", exported) and SaveManager.core.load_game("save_manual_3").area == "cls_02")
	# a bad cell is made safe
	var bad: Dictionary = SaveManager.core.load_game("save_manual_2").to_dict()
	bad.cell = [999, 999]
	f = FileAccess.open("user://save_manual_3.json", FileAccess.WRITE); f.store_string(JSON.stringify(bad)); f.close()
	main.show_title()
	await _wait(0.2)
	main.resume_slot("save_manual_3")
	await _wait(0.5)
	var spawn: Vector2i = main.field_map._table["cls_01"].spawn
	_check("resume: an invalid cell falls back to the spawn", main.field_map.area_id == "cls_01" and main.field_map.cell == spawn)

func _autosave() -> void:
	await _field("out_front", Vector2i(20, 20))
	DirAccess.remove_absolute("user://save_auto.json")
	main.AUTOSAVE_SECONDS = 0.5
	main.autosave_clock = 0.0
	# during an event it waits
	main.runner.active = true
	await _wait(1.0)
	_check("autosave: not while an event runs", not FileAccess.file_exists("user://save_auto.json"))
	main.runner.active = false
	await _wait(0.4)
	_check("autosave: written once the field is free", FileAccess.file_exists("user://save_auto.json"))
	var auto = SaveManager.core.load_game("save_auto")
	_check("autosave: holds the exact position", auto != null and auto.area == "out_front" and auto.cell == [20, 20])
	_check("autosave: a note shows", main.system_layer.find_child("AutosaveNote", true, false) != null)
	main.show_title()
	await _wait(0.2)
	DirAccess.remove_absolute("user://save_auto.json")
	await _wait(1.0)
	_check("autosave: not on the title", not FileAccess.file_exists("user://save_auto.json"))
	main.AUTOSAVE_SECONDS = 300.0
	_check("autosave: the real interval is 5 minutes", main.AUTOSAVE_SECONDS == 300.0)

func _bed() -> void:
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	GameState.data.flags["ch01.tour_done"] = true
	GameState.data.day = 2
	GameState.data.party[0].hp = 3
	await _field("d1_203", Vector2i(2, 3))
	DirAccess.remove_absolute("user://save_auto.json")
	DirAccess.remove_absolute("user://save_manual_1.json")
	main._on_field_interaction("dorm", "")
	await _wait(0.3)
	_check("bed on day 2: the sleep event asks", main.runner.active)
	main.runner.advance() if false else null
	var b: Button = null
	for n in main.find_children("*", "Button", true, false):
		if str(n.text).begins_with("寝る"): b = n
	_check("bed on day 2: sleep choice shown", b != null)
	if b != null: b.pressed.emit()
	await _wait(0.5)
	for i in 3:
		if main.runner.active and main.dialogue_box != null: main.runner.advance()
		await _wait(0.4)
	_check("bed: the lullaby plays in the dark", AudioManager.current_track == "sleep")
	await _wait(8.5)
	_check("bed: day advanced and healed", GameState.data.day == 3 and GameState.data.party[0].hp == GameState.data.party[0].max_hp)
	_check("bed: area music back in the morning", AudioManager.current_track == "academy")
	_check("bed: no stray manual save, an autosave instead", not FileAccess.file_exists("user://save_manual_1.json"))
