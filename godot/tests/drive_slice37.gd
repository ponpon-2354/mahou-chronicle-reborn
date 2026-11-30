extends Node

var failures := 0
var main
var shot_dir := ""

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): shot_dir = arg.trim_prefix("--shots=")
	call_deferred("_run")

func _check(label: String, passed: bool) -> void:
	print(("PASS: " if passed else "FAIL: ") + label)
	if not passed: failures += 1

func _wait() -> void:
	await get_tree().process_frame

func _find_button(node: Node, text: String) -> Button:
	if node is Button and node.text.begins_with(text) and node.is_visible_in_tree() and not node.is_queued_for_deletion(): return node
	for child in node.get_children():
		if child.is_queued_for_deletion(): continue
		var found := _find_button(child, text)
		if found != null: return found
	return null

func _text(node: Node) -> String:
	if node == null or node.is_queued_for_deletion(): return ""
	var result: String = ""
	if node is Label or node is Button: result = node.text + "\n"
	for child in node.get_children(): result += _text(child)
	return result

func _shot(name: String) -> void:
	if shot_dir.is_empty(): return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [shot_dir, name])

func _dismiss_toasts() -> void:
	for child in main.system_layer.get_children():
		if child is AcceptDialog:
			child.hide()
			child.queue_free()

func _tap_dialogue() -> void:
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	main._on_dialogue_gui_input(touch)

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait()
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	for member in GameState.data.party: member.joined = true
	for member in GameState.data.party: member.spells = ["spell.heal", "spell.fire_1"]
	GameState.data.party[0].mp = 12
	GameState.data.party[1].hp = 1
	GameState.data.inventory["item.herb"] = 2
	main._clear()
	main._setup_field_map("out_front", Vector2i(20, 20))
	await _wait()

	var entry: Button = null
	for control in main.field_controls:
		if control is Button and control.text == "コマンド": entry = control
	_check("field has a single always-visible command entry at the upper-left", entry != null and entry.visible and entry.position == Vector2(2, 2))
	await _shot("slice37-field-entry")
	if entry != null: entry.pressed.emit()
	await _wait()
	var root_text := _text(main.dialogue_box)
	_check("one command menu exposes spells, items, status and equipment", ["じゅもん", "どうぐ", "つよさ", "そうび"].all(func(name): return root_text.contains(name)))
	_check("opening commands locks field movement", main._field_blocked() and main.field_map.cell == Vector2i(18, 17))
	await _shot("slice37-command")

	var spell_button := _find_button(main.dialogue_box, "じゅもん")
	if spell_button != null: spell_button.pressed.emit()
	await _wait()
	var caster := _find_button(main.dialogue_box, "アリス")
	if caster != null: caster.pressed.emit()
	await _wait()
	var offensive_spell := _find_button(main.dialogue_box, "ファイア MP3")
	_check("field healing spell is enabled while offensive spell is disabled as battle-only", _find_button(main.dialogue_box, "ヒール MP4") != null and offensive_spell != null and offensive_spell.disabled)
	var heal := _find_button(main.dialogue_box, "ヒール MP4")
	if heal != null: heal.pressed.emit()
	await _wait()
	var target := _find_button(main.dialogue_box, "ベン")
	if target != null: target.pressed.emit()
	await _wait()
	_check("field heal targets an ally, restores HP, and spends MP", GameState.data.party[1].hp >= 16 and GameState.data.party[1].hp <= 22 and GameState.data.party[0].mp == 8)
	_dismiss_toasts()
	await _wait()

	main.field_command.show_root()
	await _wait()
	var status := _find_button(main.dialogue_box, "つよさ")
	if status != null: status.pressed.emit()
	await _wait()
	var status_text := _text(main.dialogue_box)
	_check("status shows real HP/MP, combat stats and EXP", status_text.contains("Lv1") and status_text.contains("HP 20/20") and status_text.contains("MP 8/40") and status_text.contains("攻撃 12") and status_text.contains("防御 4") and status_text.contains("魔法防御 4") and status_text.contains("素早さ 10") and status_text.contains("EXP 0"))
	main.field_command.show_root()
	await _wait()
	var equipment := _find_button(main.dialogue_box, "そうび")
	if equipment != null: equipment.pressed.emit()
	await _wait()
	_check("equipment shows explicit empty weapon and armor slots", _text(main.dialogue_box).contains("武器：なし") and _text(main.dialogue_box).contains("防具：なし"))
	main.field_command.show_root()
	await _wait()
	var items := _find_button(main.dialogue_box, "どうぐ")
	if items != null: items.pressed.emit()
	await _wait()
	var herb := _find_button(main.dialogue_box, "薬草")
	if herb != null: herb.pressed.emit()
	await _wait()
	_check("items use the existing inventory and consume one healing herb", int(GameState.data.inventory["item.herb"]) == 1)
	_dismiss_toasts()
	await _wait()

	main.field_command.close()
	await _wait()
	_check("closing commands restores the same field position and movement", main.dialogue_box == null and main.field_map.cell == Vector2i(18, 17) and not main._field_blocked())

	var original_text: Dictionary = DataDB.files["text/ja.json"]
	DataDB.files["text/ja.json"] = original_text.duplicate()
	DataDB.files["text/ja.json"]["slice37.long"] = "会話ウィンドウのタップで次へ進み、長い会話は複数ページで表示されます。".repeat(10)
	DataDB.files["events/slice37_test.json"] = [
		{"op": "say", "speaker": "ミラ先生", "text_key": "slice37.long"},
		{"op": "say", "speaker": "ミラ先生", "text_key": "report.done"}
	]
	main.runner.run("slice37_test")
	await _wait()
	_check("dialogue window is raised and long lines have multiple pages", is_equal_approx(main.dialogue_box.anchor_top, 0.58) and main.dialogue_pages.size() > 1)
	_check("dialogue text and layout allow taps to reach the window", main.dialogue_body.mouse_filter == Control.MOUSE_FILTER_IGNORE and main.dialogue_box.get_child(0).mouse_filter == Control.MOUSE_FILTER_IGNORE)
	_tap_dialogue()
	await _shot("slice37-dialogue")
	_tap_dialogue()
	_check("first tap reveals page text; duplicate same-frame event does not advance", main.dialogue_visible_chars == main.dialogue_full_text.length() and main.runner.cursor == 1)
	while main.dialogue_page + 1 < main.dialogue_pages.size():
		await _wait()
		_tap_dialogue()
		await _wait()
		_tap_dialogue()
	await _wait()
	_tap_dialogue()
	_check("one final tap advances exactly one event dialogue line", main.runner.cursor == 2 and main.dialogue_box != null and main.dialogue_page == 0)
	DataDB.files.erase("events/slice37_test.json")
	DataDB.files["text/ja.json"] = original_text

	print("Slice 3.7 drive done: ", failures, " failure(s)")
	main.queue_free()
	await _wait()
	get_tree().quit(failures)
