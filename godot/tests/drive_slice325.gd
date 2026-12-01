extends Node
# Slice 3.25: the level-up jingle and window, through the real screens. The amounts read off the screen are compared
# with differences this test measures itself (not with LevelUp, and not with the growth table).
#   xvfb-run -a godot --path godot res://tests/drive_slice325.tscn -- --shots=/some/existing/dir

# name on screen -> member key. "まりょく" is "magic".
const KEYS := {"さいだいHP": "max_hp", "さいだいMP": "max_mp", "こうげき": "attack", "ぼうぎょ": "defense", "まほうぼうぎょ": "mdef", "まりょく": "magic", "すばやさ": "speed"}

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

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

func _shot(label: String) -> void:
	if shot_dir == "": return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [shot_dir, label])

func _button(node: Node, text: String) -> Button:
	if node is Button and node.text.begins_with(text) and node.is_visible_in_tree() and not node.disabled and not node.is_queued_for_deletion(): return node
	for child in node.get_children():
		var found := _button(child, text)
		if found != null: return found
	return null

func _new_game(joined := 3) -> void:
	main.show_title(); main.talk_queue.clear(); main.talk_done = Callable()
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	for i in 3: GameState.data.party[i].joined = i < joined
	GameState.data.location = "forest"

func _field(area := "forest", cell := Vector2i(24, 30)) -> void:
	main._clear(); main.ambient.reset(); main._setup_field_map(area, cell)
	await _wait(0.4)

func _stats() -> Array:
	return GameState.data.party.map(func(p):
		var result := {"level": int(p.level)}
		for key in KEYS.values(): result[key] = int(p[key])
		return result)

# What the stats did since `before`: only those that changed.
func _diff(before: Array, index: int) -> Dictionary:
	var result := {}
	var now: Dictionary = _stats()[index]
	for key in KEYS.values():
		if now[key] != before[index][key]: result[key] = now[key] - before[index][key]
	return result

# {"name", "level", "gains"} read from the text of a window ({} when it is not a level up).
func _parse(text: String) -> Dictionary:
	var head := RegEx.create_from_string("＊「(.+)は レベル(\\d+)に あがった！").search(text)
	if head == null: return {}
	var gains := {}
	for hit in RegEx.create_from_string("([^\\s　」！]+) \\+(\\d+)").search_all(text):
		gains[KEYS.get(hit.get_string(1), hit.get_string(1))] = int(hit.get_string(2))
	return {"name": head.get_string(1), "level": int(head.get_string(2)), "gains": gains}

# Taps through the level-up windows the way a player does (▼): one tap finishes the typing, the next goes on.
# Returns the reports read off the screen.
func _read_windows(shot: String) -> Array:
	var seen: Array = []
	var one_page := true
	for i in range(12):
		if main.dialogue_box == null or main.dialogue_body == null or _parse(main.dialogue_full_text).is_empty(): break
		var text: String = main.dialogue_full_text
		one_page = one_page and main.dialogue_pages.size() == 1
		await get_tree().process_frame
		_button(main.dialogue_box, "▼").pressed.emit()
		await _wait(0.1)
		var body: Label = main.dialogue_body
		var inside: bool = body.get_line_count() <= 3 and main.dialogue_box.get_global_rect().end.y <= 270.5
		_check("%s: window %d is inside the screen with at most 3 lines (%d lines)" % [shot, seen.size() + 1, body.get_line_count()], body.text == text and inside)
		await _shot("%s_%d" % [shot, seen.size() + 1])
		seen.append(_parse(text))
		_button(main.dialogue_box, "▼").pressed.emit()
		await _wait(0.15)
	_check("%s: each member's level up fits one page" % shot, one_page)
	return seen

func _compare(label: String, seen: Array, before: Array, indices: Array) -> void:
	_check("%s: one window each for members %s in party order (got %s)" % [label, indices, seen.map(func(r): return r.name)], seen.map(func(r): return r.name) == indices.map(func(i): return str(GameState.data.party[i].name)))
	if seen.size() != indices.size(): return
	for n in indices.size():
		var i: int = indices[n]
		var expected := _diff(before, i)
		_check("%s: %s Lv%d, shown %s = measured %s" % [label, seen[n].name, seen[n].level, seen[n].gains, expected], seen[n].level == int(GameState.data.party[i].level) and seen[n].gains == expected and not expected.is_empty())

# One blow that ends the battle, then waits until a window or the next screen is up.
func _win() -> void:
	for i in range(200):
		if main.battle_round_events.is_empty() and not main.battle_changing and _button(main.mode_layer, "こうげき") != null: break
		await _wait(0.1)
	for enemy in main.battle_core.enemies: enemy.hp = 1
	_button(main.mode_layer, "こうげき").pressed.emit()
	for i in range(200):
		await _wait(0.1)
		if main.battle_win and main.battle_round_events.is_empty(): break
	await _wait(0.2)

func _until(condition: Callable) -> bool:
	for i in range(100):
		if condition.call(): return true
		await _wait(0.1)
	return false

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _wait(0.5)
	_reports()
	await _sound()
	await _random_battle()
	await _quiet_battle()
	await _story_battle()
	await _mock()
	await _quest_report()
	await _event_exp()
	print("Slice 3.25 drive done: ", failures, " failure(s)")
	main.free()
	get_tree().quit(1 if failures > 0 else 0)

func _reports() -> void:
	_new_game()
	_check("reports: too little experience, no report", GameState.grant_exp(19).is_empty())
	var before := _stats()
	var reports: Array = GameState.grant_exp(1)
	_check("reports: one for each of the three, equal to the measured difference", reports.size() == 3 and [0, 1, 2].all(func(i): return reports[i].gains == _diff(before, i) and reports[i].level == 2))
	_check("reports: Lv2 does not list defence, magic defence is listed", not reports[0].gains.has("defense") and reports[0].gains.has("mdef") and not reports[0].gains.has("speed"))
	_new_game()
	before = _stats()
	reports = GameState.grant_exp(20 + 40 + 60 + 80)
	_check("reports: four levels at once are one report each with the totals (%s)" % [reports[0].gains], reports.size() == 3 and [0, 1, 2].all(func(i): return reports[i].level == 5 and reports[i].gains == _diff(before, i)))
	_new_game(1)
	reports = GameState.grant_exp(20)
	_check("reports: those who have not joined are not told (they still grow)", reports.size() == 1 and reports[0].name == "アリス" and int(GameState.data.party[2].level) == 2)
	_new_game()
	GameState.data.party[0].erase("magic")
	reports = GameState.grant_exp(20)
	_check("reports: a save without magic shows +1, not the whole value", reports[0].gains.magic == 1)
	_new_game()
	GameState.data.party[1].hp = 0
	before = _stats()
	reports = GameState.grant_exp(20)
	_check("reports: a fallen member is told too and stays down", reports.size() == 3 and reports[1].gains == _diff(before, 1) and int(GameState.data.party[1].hp) == 0)

func _sound() -> void:
	var stream: AudioStream = AudioManager.LEVEL_UP_JINGLE
	_check("jingle: a new ogg of 1 to 2 seconds (%.2f), not looping, none of the BGM tracks" % stream.get_length(), stream.get_length() >= 1.0 and stream.get_length() <= 2.0 and not stream.loop and not AudioManager.TRACKS.values().has(stream))
	AudioManager.play_track("battle")
	await _wait(0.3)
	var count: int = AudioManager.jingle_count
	AudioManager.play_level_up()
	await _wait(0.3)
	_check("jingle: it plays on its own player while the BGM goes on", AudioManager.jingle_count == count + 1 and AudioManager.jingle_player != null and AudioManager.jingle_player != AudioManager.player and AudioManager.jingle_player.playing and AudioManager.player.playing and AudioManager.current_track == "battle")
	AudioManager.jingle_player.stop()

func _random_battle() -> void:
	_new_game()
	await _field()
	var before := _stats()
	var count: int = AudioManager.jingle_count
	for p in GameState.data.party: p.exp = 19
	main._start_battle(["enemy.moss_slime"], {})
	_check("random battle: nothing before the victory", AudioManager.jingle_count == count)
	await _win()
	_check("random battle: the window opens on the battle screen with the jingle, BGM still on", main.dialogue_box != null and is_instance_valid(main.battle_stage) and AudioManager.jingle_count == count + 1 and AudioManager.jingle_player.playing and AudioManager.player.playing)
	_check("random battle: the status windows show the new level", main.battle_status_labels.all(func(l): return l.text.contains("Lv2")))
	await _wait(1.5)
	_check("random battle: it waits for the player", main.dialogue_box != null and is_instance_valid(main.battle_stage) and _button(main, "続ける") == null)
	var seen := await _read_windows("random")
	_compare("random battle", seen, before, [0, 1, 2])
	_check("random battle: one jingle for the whole victory", AudioManager.jingle_count == count + 1)
	_check("random battle: then the victory screen", await _until(func(): return _button(main, "続ける") != null))
	_button(main, "続ける").pressed.emit()
	_check("random battle: and back to a free field", await _until(func(): return is_instance_valid(main.field_map) and not main.battle_changing and not main._field_blocked()))

func _quiet_battle() -> void:
	_new_game()
	await _field()
	var count: int = AudioManager.jingle_count
	var windows := [0]
	main._start_battle(["enemy.moss_slime"], {})
	await _win()
	var watcher := func():
		if main.dialogue_box != null: windows[0] += 1
	get_tree().process_frame.connect(watcher)
	var shown := await _until(func(): return _button(main, "続ける") != null)
	await _wait(0.5)
	await _shot("quiet_result")
	get_tree().process_frame.disconnect(watcher)
	_check("no level up: straight to the victory screen, no window, no jingle", shown and windows[0] == 0 and AudioManager.jingle_count == count and int(GameState.data.party[0].level) == 1)

# A battle an event asked for (the year-end exam goes this way): the event goes on after the last window.
func _story_battle() -> void:
	_new_game()
	await _field()
	for p in GameState.data.party: p.exp = 19
	var before := _stats()
	var count: int = AudioManager.jingle_count
	main.runner.commands = [{"op": "battle", "enemies": ["enemy.exam_construct"]}, {"op": "flag", "id": "test.after_battle"}]
	main.runner.cursor = 0; main.runner.active = true; main.runner.current_event = "test325"
	main.runner._next()
	await _until(func(): return is_instance_valid(main.battle_stage) and not main.battle_changing)
	await _win()
	_check("story battle: the event waits for the level-up windows", main.dialogue_box != null and main.runner.active and not GameState.data.flags.has("test.after_battle") and AudioManager.jingle_count == count + 1)
	var seen := await _read_windows("story")
	_compare("story battle (several levels)", seen, before, [0, 1, 2])
	_check("story battle: then the field comes back and the event goes on", await _until(func(): return GameState.data.flags.has("test.after_battle") and not main.runner.active and is_instance_valid(main.field_map) and not main._field_blocked()))

func _mock() -> void:
	for won in [true, false]:
		_new_game()
		await _field("m2_hall", Vector2i(27, 15))
		for p in GameState.data.party: p.exp = 19; p.hp = 5
		var before := _stats()
		var count: int = AudioManager.jingle_count
		main.mock_return = {"area": "m2_hall", "cell": Vector2i(27, 15)}
		main._start_battle(["enemy.teacher_mira"], {"type": "enemy_hp_ratio", "ratio": 0.2})
		await _wait(0.5)
		if won:
			for i in range(200):
				if main.battle_round_events.is_empty() and _button(main.mode_layer, "こうげき") != null: break
				await _wait(0.1)
			main.battle_core.enemies[0].hp = int(main.battle_core.enemies[0].max_hp * 0.2) + 1
			for p in main.battle_core.party: p.hp = 5
			_button(main.mode_layer, "こうげき").pressed.emit()
			await _until(func(): return main.dialogue_box != null)
			await _wait(0.2)
			_check("mock win: the level up comes with the jingle, before the teacher's healing shows", main.dialogue_box != null and AudioManager.jingle_count == count + 1 and main.battle_status_labels.all(func(l): return not l.text.contains("HP%d/" % int(GameState.data.party[0].max_hp))))
			var seen := await _read_windows("mock")
			_compare("mock win", seen, before, [0, 1, 2])
			_check("mock win: then the result screen", await _until(func(): return _button(main, "続ける") != null))
			_check("mock win: and the party is healed", GameState.data.party.all(func(p): return p.hp == p.max_hp))
		else:
			main._party_wiped()
			var shown := await _until(func(): return _button(main, "続ける") != null)
			_check("mock loss: no window, no jingle", shown and main.dialogue_box == null and AudioManager.jingle_count == count)
		_button(main, "続ける").pressed.emit()
		await _until(func(): return is_instance_valid(main.field_map) and not main.battle_changing)

func _quest_report() -> void:
	for level_up in [true, false]:
		_new_game()
		await _field("out_front", Vector2i(20, 20))
		var quest: Dictionary = main.FacilityMenu.all_quests()[0]
		GameState.data.quests[quest.id] = {"state": "complete", "count": int(quest.target_count)}
		if level_up:
			for p in GameState.data.party: p.exp = 19
		else:
			for p in GameState.data.party: p.level = 30
		var before := _stats()
		var count: int = AudioManager.jingle_count
		main.facility.show_quest(quest)
		await _wait(0.2)
		_button(main.dialogue_box, "報告する").pressed.emit()
		await _wait(0.2)
		if level_up:
			_check("quest report: the level up comes with the jingle", AudioManager.jingle_count == count + 1 and not _parse(main.dialogue_full_text).is_empty())
			var seen := await _read_windows("quest")
			_compare("quest report", seen, before, [0, 1, 2])
		else:
			_check("quest report without a level up: no jingle", AudioManager.jingle_count == count)
		var board: bool = main.dialogue_box != null and main.dialogue_box.find_children("*", "Label", true, false).any(func(l): return l.text.begins_with("報酬を 受け取った！"))
		_check("quest report: the board comes back with the reward line (level up %s)" % level_up, board)
		main.facility.close()
		await _wait(0.1)
		_check("quest report: closing the board frees the field", not main._field_blocked())

# "give exp" in event data (no chapter 1 event uses it yet).
func _event_exp() -> void:
	_new_game()
	await _field("out_front", Vector2i(20, 20))
	var before := _stats()
	var count: int = AudioManager.jingle_count
	main.runner.commands = [{"op": "give", "exp": 20}, {"op": "flag", "id": "test.after_give"}]
	main.runner.cursor = 0; main.runner.active = true; main.runner.current_event = "test325"
	main.runner._next()
	await _wait(0.3)
	_check("event exp: the event waits at the level up", AudioManager.jingle_count == count + 1 and not GameState.data.flags.has("test.after_give"))
	var seen := await _read_windows("event")
	_compare("event exp", seen, before, [0, 1, 2])
	_check("event exp: then it goes on", GameState.data.flags.has("test.after_give") and not main.runner.active and not main._field_blocked())
	# The longest message growth can give today: four levels at once, every stat that grows.
	_new_game()
	await _field("out_front", Vector2i(20, 20))
	before = _stats()
	main.show_level_ups(GameState.grant_exp(20 + 40 + 60 + 80), func(): pass)
	await _wait(0.3)
	seen = await _read_windows("six_stats")
	_compare("six stats", seen, before, [0, 1, 2])
