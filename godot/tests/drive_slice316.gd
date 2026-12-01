extends Node
# Slice 3.16 regression drive (device feedback). Battle commands, the title step and the field pad are
# operated with real pointer events at the button's position, not by calling handlers or emitting "pressed":
# a window covering the buttons (the mock battle freeze) is invisible to pressed.emit().

const FieldMap = preload("res://scripts/modes/field_map.gd")
var failures := 0
var main

func _ready() -> void:
	call_deferred("_run")

func _check(label: String, passed: bool) -> void:
	print(("PASS: " if passed else "FAIL: ") + label)
	if not passed: failures += 1

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

func _find(node: Node, prefix: String) -> Button:
	if node == null: return null
	if node is Button and node.text.begins_with(prefix) and node.is_visible_in_tree() and not node.disabled and not node.is_queued_for_deletion(): return node
	for child in node.get_children():
		if child.is_queued_for_deletion(): continue
		var found := _find(child, prefix)
		if found != null: return found
	return null

func _point(button: Button) -> Vector2:
	return get_viewport().get_final_transform() * (button.get_global_transform_with_canvas() * (button.size / 2.0))

# A real left click (or screen touch) at the middle of the button.
func _tap(button: Button, touch := false, hold := 0.05) -> void:
	await _wait(0.1) # containers need a frame to lay the button out
	var at := _point(button)
	if not touch:
		var motion := InputEventMouseMotion.new(); motion.position = at; motion.global_position = at
		Input.parse_input_event(motion)
		await _wait(0.05)
	for down in [true, false]:
		var event: InputEvent
		if touch:
			var t := InputEventScreenTouch.new(); t.position = at; t.pressed = down; event = t
		else:
			var m := InputEventMouseButton.new(); m.button_index = MOUSE_BUTTON_LEFT; m.position = at; m.global_position = at; m.pressed = down; event = m
		Input.parse_input_event(event)
		await _wait(hold if down else 0.05)

func _new_game() -> void:
	main.runner.cancel()
	if main.dialogue_box: main.dialogue_box.free(); main.dialogue_box = null
	main.talk_queue = []; main.talk_done = Callable()
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")

func _open(area: String, cell: Vector2i) -> void:
	main._clear(); main._setup_field_map(area, cell); main._restore_controls()
	await _wait(0.4)

# Reads through the running event. Returns the speakers' lines seen.
func _read_all(stop: Callable = Callable()) -> Array:
	var seen: Array = []
	var quiet := 0
	for i in range(4000):
		await _wait(0.05)
		if stop.is_valid() and bool(stop.call()): return seen
		if main.dialogue_box != null:
			quiet = 0
			var next := _find(main.dialogue_box, "▼")
			if next != null:
				if seen.is_empty() or seen.back() != main.dialogue_full_text: seen.append(main.dialogue_full_text)
				next.pressed.emit()
		elif main.runner.active or main.field_transitioning: quiet = 0
		else:
			quiet += 1
			if quiet >= 12: return seen
	_check("event finished in time", false)
	return seen

func _npc(kind: String) -> Dictionary:
	for entry in main.field_map.npc_sprites:
		if str(entry.kind) == kind: return entry
	return {}

func _row(kind: String) -> int:
	return int(_npc(kind).get("row", -1))

func _run() -> void:
	seed(316)
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(0.8)
	await _test_title_and_ceremony()
	await _test_after_tour_movement()
	await _test_staff_and_pairs()
	await _test_lesson()
	await _test_battle("normal", false)
	await _test_battle("normal", true)
	await _test_battle("mock", false)
	await _test_battle("mock", true)
	_test_no_old_door_tiles()
	print("Slice 3.16 drive done: ", failures, " failure(s)")
	get_tree().quit(failures)

# §0 and §7
func _test_title_and_ceremony() -> void:
	main.audio_gate = true # on in the web build
	main.show_title()
	await _wait(0.3)
	var gate := _find(main, "タップしてはじめる")
	_check("title (web): one tap-to-start step comes before the menu, with the title track already requested", gate != null and _find(main, "はじめから") == null and AudioManager.current_track == "title")
	if gate != null: await _tap(gate, true)
	await _wait(0.3)
	_check("title (web): after the tap the menu is shown and the title track is playing", _find(main, "はじめから") != null and _find(main, "つづきから") != null and AudioManager.current_track == "title" and AudioManager.player.playing)
	await _tap(_find(main, "はじめから"))
	await _wait(0.3)
	var enter := _find(main, "入学式へ")
	_check("title: はじめから opens character creation", enter != null)
	enter.pressed.emit()
	await _wait(0.6)
	_check("ceremony: a BGM keeps playing during the entrance ceremony", AudioManager.current_track == "academy" and AudioManager.player.playing)
	_check("ceremony: headmaster and vice are on the platform, facing the students", _row("headmaster") == 0 and _row("elena") == 0 and not _npc("headmaster").is_empty())
	var students: Array = main.field_map.npc_sprites.filter(func(e): return str(e.kind).begins_with("freshman") or str(e.kind) == "npc.rikka")
	_check("ceremony: every student on the map faces the platform", students.size() == 5 and students.all(func(e): return int(e.row) == 3) and main.field_map.facing == Vector2i.UP)
	var lights := [false]
	var seen := await _read_all(func():
		if is_instance_valid(main.field_map) and main.field_map.get_node_or_null("SpellFx") != null: lights[0] = true
		return main.runner.current_event == "tour")
	_check("ceremony: the headmaster shows a small spell with a new line, between al03 and al04", lights[0] and _order(seen, ["opening.al03", "opening.magic01", "opening.magic02", "opening.al04"]))

func _order(seen: Array, keys: Array) -> bool:
	var at := -1
	for key in keys:
		var head: String = DataDB.text(key).substr(0, 12)
		var found := -1
		for i in range(at + 1, seen.size()):
			if str(seen[i]).contains(head):
				found = i
				break
		if found < 0: return false
		at = found
	return true

# §8: finish the tour for real, then move with the on-screen pad (real pointer), also in the front yard.
func _test_after_tour_movement() -> void:
	await _read_all()
	var fm = main.field_map
	_check("tour: ends in the dorm with the field free", GameState.data.flags.get("ch01.tour_done", false) and fm.area_id == "d1_2m" and not main._field_blocked() and not fm.pending_transition and not fm.walking)
	await _pad_moves("right after the tour (dorm)")
	await main._on_field_transition("out_front", Vector2i(20, 10))
	await _read_all()
	_check("front yard after the tour: not blocked, only the hero walks", not main._field_blocked() and main.field_map.party_sprites.size() == 1 and not main.field_map.pending_transition)
	await _pad_moves("in the front yard after the tour")

func _pad_moves(where: String) -> void:
	var fm = main.field_map
	var moved := 0
	var drawn := true
	for pair in [["上", Vector2i.UP], ["左", Vector2i.LEFT], ["下", Vector2i.DOWN], ["右", Vector2i.RIGHT]]:
		if fm.solids.has(fm.cell + pair[1]) or fm.transitions.has(fm.cell + pair[1]): continue
		var before: Vector2i = fm.cell
		var pixel: Vector2 = fm.leader.position
		var button := _find(main.system_layer, pair[0])
		if button == null: continue
		await _tap(button, false, 0.12)
		await _wait(0.5)
		if fm.cell != before:
			moved += 1
			if fm.leader.position == pixel or fm.leader.position != fm._pos(fm.cell): drawn = false
		await _read_all() # a trigger may have started on the way
		fm = main.field_map
	_check("movement %s: pad presses move the hero (%d steps) and the sprite follows" % [where, moved], moved >= 2 and drawn and not main._field_blocked())

# §2 and §4
func _test_staff_and_pairs() -> void:
	await _open("hall_main", Vector2i(15, 9))
	_check("after the ceremony the headmaster and the vice have left the hall", _npc("headmaster").is_empty() and _npc("elena").is_empty() and not main.field_map.places.has(Vector2i(15, 4)))
	await _open("hm_room", Vector2i(10, 7))
	_check("headmaster is in his office", not _npc("headmaster").is_empty())
	await _open("dm_room", Vector2i(7, 7))
	_check("vice is in her office", not _npc("elena").is_empty())
	_check("vice is not hidden behind the furniture", not _npc("elena").is_empty() and _covering(_npc("elena").sprite).is_empty())
	main.field_map.move_dir("up")
	await _wait(0.3)
	main.field_map.interact()
	await _wait(0.2)
	_check("vice can be talked to across her desk", main.dialogue_box != null and main.dialogue_full_text.begins_with("エレナ"))
	await _read_all()
	GameState.data.day = 1
	await _open("out_front", Vector2i(13, 14))
	_check("talking pair faces each other (Gareth right, Rikka left)", _row("npc.gareth") == 2 and _row("npc.rikka") == 1)
	await _wait(0.8)
	_check("facing survives the idle animation", int(_npc("npc.gareth").sprite.region_rect.position.y) == 72 and int(_npc("npc.rikka").sprite.region_rect.position.y) == 36)
	main.ambient.heard["amb.gareth_rikka.s1"] = true
	await _open("out_front", Vector2i(12, 10))
	_check("once the talk is over and the visitor gone, the host faces front again", _npc("npc.rikka").is_empty() and _row("npc.gareth") == 0)
	main.field_map.move_dir("right")
	await _wait(0.3)
	main.field_map.interact()
	await _wait(0.2)
	_check("a student who is talked to turns to the player", _row("npc.gareth") == 1)
	await _read_all()

# §3 and §6
func _test_lesson() -> void:
	GameState.data.flags = {"ch01.tour_done": true, "ch01.m1_met_dorm": true, "ch01.m1_met_dining": true, "ch01.m1_met_yard": true}
	GameState.data.day = 1
	await _open("m1_west", Vector2i(7, 2))
	await main._on_field_transition("cls_01", Vector2i(7, 11))
	await _wait(0.4)
	_check("day 1: entering the classroom starts no lesson", not main.runner.active)
	GameState.data.day = 2
	await _open("m1_west", Vector2i(7, 2))
	main.field_map.move_dir("up") # through the classroom door, as a player does
	await _wait(1.5)
	_check("day 2: the lesson starts by itself on entering the classroom", main.runner.active and main.runner.current_event == "lesson")
	var fm = main.field_map
	var seats := 0
	for id in ["m1", "m2", "roy", "neri", "toma", "student_a", "student_b"]:
		var node: Node = fm.get_node_or_null("Stage_" + id)
		if node != null and int(node.region_rect.position.y) == 108: seats += 1
	_check("lesson: everyone sits facing the front, the hero too", seats == 7 and fm.facing == Vector2i.UP and fm.leader.position.y < fm._pos(Vector2i(3, 9)).y)
	var mira: Sprite2D = fm.get_node("Stage_mira")
	_check("lesson: nothing is drawn over the teacher (whole figure visible)", _covering(mira).is_empty())
	var fireballs := {}
	var seen := await _read_all(func():
		var fx: Node = main.field_map.get_node_or_null("SpellFx")
		if fx != null and fx.kind == "fireball": fireballs[fx.get_instance_id()] = fx.to.distance_to(fx.from)
		return false)
	_check("lesson: fireballs fly from the caster to a target (3 casts)", fireballs.size() == 3 and fireballs.values().all(func(d): return d > 20.0))
	_check("lesson: ends with the next objective in words", GameState.data.flags.get("ch01.lesson_done", false) and _order(seen, ["lesson.m1_mira", "lesson.next"]))
	var banner: Node = main.ui_layer.get_node_or_null("ObjectiveBanner")
	_check("lesson: the next objective is also shown on screen", banner != null and banner.visible and banner.get_child(0).text.contains("実習の説明"))
	_check("lesson: the field is free again and the staging is gone", not main._field_blocked() and main.field_map.stage_camera_y < 0.0 and main.field_map.get_node_or_null("Stage_mira") == null and not _npc("teacher_mira").is_empty())
	main.field_command.show_root()
	await _wait(0.2)
	_check("objective can be looked up in the command window", _has_text(main.dialogue_box, "目的：") and not banner.visible)
	main.field_command.close()
	await _wait(0.2)
	# An old save made before the lesson, standing inside the classroom: the first step starts it.
	GameState.data.flags.erase("ch01.lesson_done")
	await _open("cls_01", Vector2i(7, 11))
	main.field_map.move_dir("left")
	await _wait(0.5)
	_check("old save inside the classroom: the lesson starts on the first step", main.runner.active and main.runner.current_event == "lesson")
	await _read_all()

# Sprites standing further south that overlap the figure, so they are drawn over it.
func _covering(who: Sprite2D) -> Array:
	var shown := _screen_rect(who)
	return main.field_map.get_children().filter(func(n): return n is Sprite2D and n != who and n.visible and n.position.y > who.position.y and _screen_rect(n).intersects(shown))

func _screen_rect(sprite: Sprite2D) -> Rect2:
	var r := sprite.get_rect()
	return Rect2(sprite.position + r.position, r.size).grow(-1.0)

func _has_text(node: Node, text: String) -> bool:
	if node is Label and node.text.contains(text): return true
	return node.get_children().any(func(c): return _has_text(c, text))

# §1: every command is given by pointer. One full round, then the fight to its end and back to the field.
func _test_battle(kind: String, touch: bool) -> void:
	var label := "%s battle (%s)" % [kind, "touch" if touch else "mouse"]
	_new_game()
	for member in GameState.data.party: member.joined = true
	GameState.data.day = 2
	GameState.data.flags = {"ch01.tour_done": true, "ch01.lesson_done": true, "ch01.practical_briefed": true, "ch01.cave_done": true}
	await _open("m2_hall", Vector2i(27, 15))
	if kind == "normal":
		# sturdy enough to survive the first round, slow enough that all three act first
		DataDB.records["test.drive_enemy"] = {"id": "test.drive_enemy", "name": "試験用スライム", "hp": 100, "mp": 0, "attack": 1, "defense": 0, "mdef": 0, "speed": 1, "exp": 0, "resistances": {}, "traits": []}
		main._start_battle(["test.drive_enemy"], {})
	else:
		main.field_map.move_dir("up")
		await _wait(0.3)
		main.field_map.interact()
		await _wait(0.3)
		var teacher := _find(main.dialogue_box, "ミラ")
		_check(label + ": the mock menu opens at the practice target", teacher != null)
		if teacher == null: return
		await _tap(teacher, touch)
	for i in range(60):
		await _wait(0.1)
		if _find(main.mode_layer, "こうげき") != null: break
	_check(label + ": battle commands appear", _find(main.mode_layer, "こうげき") != null)
	var full_hp: int = main.battle_core.enemies[0].hp
	var commanded := {}
	var used_spell := false
	var fire_seen := false
	for i in range(900):
		await _wait(0.1)
		if main.battle_stage != null and is_instance_valid(main.battle_stage) and main.battle_stage.get_node_or_null("SpellFx") != null: fire_seen = true
		if commanded.size() >= 3 and main.battle_round_events.is_empty() and main.battle_turn_actor == "student.0" and _find(main.mode_layer, "こうげき") != null: break
		if not main.battle_round_events.is_empty(): continue
		var attack := _find(main.mode_layer, "こうげき")
		if attack == null: continue
		var actor: String = main.battle_turn_actor
		if commanded.has(actor): continue
		await _tap(attack, touch)
		await _wait(0.1)
		if not main.battle_round_events.is_empty(): commanded[actor] = true
		else: break
	_check(label + ": each of the three takes a command by pointer and the next turn comes round", commanded.size() == 3 and main.battle_turn_actor == "student.0" and main.battle_core.enemies[0].hp < full_hp)
	# sub menus by pointer: spell list and back
	var spell := _find(main.mode_layer, "じゅもん")
	if spell != null:
		await _tap(spell, touch)
		var back := _find(main.mode_layer, "もどる")
		used_spell = back != null
		if back != null: await _tap(back, touch)
	_check(label + ": the spell list opens and closes by pointer", used_spell and _find(main.mode_layer, "こうげき") != null)
	if kind == "normal": await _test_every_command(label, touch)
	if kind == "mock":
		for i in range(1500):
			await _wait(0.1)
			if _find(main, "続ける") != null: break
			if main.dialogue_box != null: # level-up windows (slice 3.25)
				var page := _find(main.dialogue_box, "▼")
				if page != null: await _tap(page, touch)
				continue
			if main.battle_round_events.is_empty() and is_instance_valid(main.battle_stage):
				var next := _find(main.mode_layer, "こうげき")
				if next != null: await _tap(next, touch)
		var resume := _find(main, "続ける")
		_check(label + ": the mock fight reaches its result screen", resume != null and main.mock_return.is_empty())
		if resume == null: return
		await _wait(0.4) # the result screen fades in; the effect takes taps until it is clear (slice 3.21)
		await _tap(resume, touch)
		await _wait(0.5)
		_check(label + ": 続ける returns to the same place with the field free", is_instance_valid(main.field_map) and main.field_map.area_id == "m2_hall" and main.field_map.cell == Vector2i(27, 15) and not main._field_blocked())

# The next party member's command window (false when it never comes).
func _command_turn() -> bool:
	for i in range(600):
		await _wait(0.1)
		if main.battle_round_events.is_empty() and _find(main.mode_layer, "こうげき") != null: return true
	return false

# Taps the buttons in order. True when the last tap started an action.
func _tap_path(path: Array, touch: bool) -> bool:
	if not await _command_turn(): return false
	for prefix in path:
		var button := _find(main.mode_layer, prefix)
		if button == null: return false
		await _tap(button, touch)
		await _wait(0.1)
	return not main.battle_round_events.is_empty()

# All five commands, each carried through to an action (normal battle: fleeing is allowed).
func _test_every_command(label: String, touch: bool) -> void:
	main.battle_core.enemies[0].hp = 1000
	main.battle_core.party[0].spells = ["spell.fire_1"]
	GameState.data.inventory["item.herb"] = 2
	var spell_name: String = DataDB.get_record("spell.fire_1").name
	var herb_name: String = DataDB.get_record("item.herb").name
	var hp: int = main.battle_core.enemies[0].hp
	var cast := await _tap_path(["じゅもん", spell_name], touch)
	_check(label + ": じゅもん casts the chosen spell", cast and main.battle_core.enemies[0].hp < hp)
	_check(label + ": ぼうぎょ takes the turn", await _tap_path(["ぼうぎょ"], touch))
	var used := await _tap_path(["どうぐ", herb_name, str(GameState.data.party[0].name)], touch)
	_check(label + ": どうぐ uses an item on the chosen member", used and int(GameState.data.inventory["item.herb"]) == 1)
	# fleeing can fail by chance, so it is retried
	var fled := false
	for i in range(30):
		if not await _tap_path(["にげる"], touch): break
		for j in range(100):
			await _wait(0.1)
			fled = is_instance_valid(main.field_map) and main.battle_stage == null
			if fled or (main.battle_round_events.is_empty() and not main.battle_changing): break
		if fled: break
	await _wait(0.5)
	_check(label + ": にげる leaves the battle and the field is free", fled and not main._field_blocked())

# §5: no link cell of any area is drawn with the old castle tiles.
func _test_no_old_door_tiles() -> void:
	var map = FieldMap.new(); add_child(map)
	map._ensure_table()
	var bad: Array = []
	for area in map._table:
		map.setup(area)
		for child in map.get_children():
			if child is Sprite2D and child.texture == FieldMap.CASTLE and area != "arena":
				var c := Vector2i(int(child.position.x) / 16, int(child.position.y) / 16 - 1)
				if map.transitions.has(c): bad.append("%s %s" % [area, c])
	if not bad.is_empty(): print(bad)
	_check("no door or stair cell is drawn with the old castle tiles (%d areas)" % map._table.size(), bad.is_empty())
	map.queue_free()
