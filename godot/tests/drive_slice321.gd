extends Node
# Slice 3.21: blow timing, battle transitions, opening balance, Mira and the classroom students, the story beats
# that start by themselves, and the spacing in a talk.
#   DISPLAY=:98 godot --path godot res://tests/drive_slice321.tscn [-- --shots=/some/existing/dir]
const SpellFx = preload("res://scripts/ui/spell_fx.gd")
const Campus = preload("res://scripts/core/campus.gd")
const Battle = preload("res://scripts/core/battle_core.gd")
var main
var shot_dir := ""
var failures := 0

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): shot_dir = arg.trim_prefix("--shots=")
	call_deferred("_run")

func _check(label: String, passed: bool) -> void:
	print(("PASS: " if passed else "FAIL: ") + label)
	if not passed: failures += 1

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _shot(label: String) -> void:
	if shot_dir == "": return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [shot_dir, label])

func _new_game(joined: int, flags := {}, day := 2) -> void:
	main.runner.cancel(); main.talk_queue.clear(); main.talk_done = Callable()
	if main.dialogue_box: main.dialogue_box.free(); main.dialogue_box = null
	main.mock_return = {}
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	for i in range(3): GameState.data.party[i].joined = i < joined
	GameState.data.flags = {"ch01.tour_done": true, "ch01.m1_met_dorm": true, "ch01.m1_met_dining": true, "ch01.m1_met_yard": true, "ch01.m2_seen_library": true}
	GameState.data.flags.merge(flags, true)
	GameState.data.day = day
	main.ambient.reset()

func _open(area: String, cell: Vector2i) -> void:
	main._clear(); main.place_shown = area; main._setup_field_map(area, cell); main._restore_controls()
	await _wait(0.4)

func _in_battle() -> bool:
	return is_instance_valid(main.battle_stage) and not main.battle_stage.is_queued_for_deletion()

func _pop() -> Node:
	if not _in_battle(): return null
	for child in main.battle_stage.get_children():
		if str(child.name).contains("DamagePop") and not child.is_queued_for_deletion(): return child
	return null

func _ball() -> Node:
	if not _in_battle(): return null
	for child in main.battle_stage.get_children():
		if child.get_script() == SpellFx: return child
	return null

func _quiet() -> void:
	for i in range(200):
		if main.battle_round_events.is_empty() and not main.battle_turn_actor.begins_with("enemy"): return
		await _wait(0.1)

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(0.5)
	await _balance()
	await _blows()
	await _transitions()
	await _mira_and_students()
	await _story_beats()
	await _talk_spacing()
	print("Slice 3.21 drive done: ", failures, " failure(s)")
	get_tree().quit(1 if failures > 0 else 0)

func _balance() -> void:
	_new_game(3)
	_check("balance: the party starts with HP 20 / 22 / 17", GameState.data.party.map(func(p): return [p.hp, p.max_hp]) == [[20, 20], [22, 22], [17, 17]])
	var seen := {}
	var ok := true
	var encounters: Dictionary = DataDB.files["maps/encounters.json"]
	for area in encounters:
		for id in encounters[area]:
			for member in GameState.data.party:
				var hit: int = int(DataDB.get_record(id).attack) - int(member.defense)
				seen[hit] = true
				if hit < 3 or hit > 5: ok = false
	_check("balance: every cave and forest enemy takes 3 to 5 HP from the starting party %s" % [seen.keys()], ok)
	GameState.data.party[0].hp = 9; GameState.data.party[0].mp = 31; GameState.data.party[1].hp = 0
	GameState.grant_exp(20)
	var a: Dictionary = GameState.data.party[0]
	_check("level up: the gain is added, the damage stays (HP %d/%d MP %d/%d)" % [a.hp, a.max_hp, a.mp, a.max_mp], a.level == 2 and a.hp == 13 and a.max_hp == 24 and a.mp == 34 and a.max_mp == 43)
	_check("level up: the fallen stay down", GameState.data.party[1].hp == 0)
	# the reported bug, through the real screens: HP lost in a battle is still lost back on the field after a level up
	_new_game(3)
	await _open("cave", Vector2i(3, 26))
	GameState.data.party[0].exp = 19
	main._start_battle(["enemy.moss_slime"], {})
	await _quiet()
	main.battle_core.party[0].hp = 11
	main.battle_core.enemies[0].hp = 1
	main._battle_action("attack")
	for i in range(100):
		await _wait(0.1)
		if main.battle_win and main.battle_round_events.is_empty() and not main.battle_changing: break
	await _wait(0.6)
	_check("after the battle the wound is still there (HP %d/%d, Lv%d)" % [GameState.data.party[0].hp, GameState.data.party[0].max_hp, GameState.data.party[0].level], GameState.data.party[0].level == 2 and GameState.data.party[0].hp == 15)

# One action; returns what the screen showed while the ball was in the air and when the number appeared.
func _watch_blow(target_index: int, on_enemy: bool, shots: String) -> Dictionary:
	var seen := {"early_pop": false, "early_hp": false, "ball_at_pop": -1.0, "popped": false, "flying_frames": 0}
	var node: Control = (main.battle_enemy_nodes if on_enemy else main.battle_party_nodes)[target_index]
	var label_before: String = "" if on_enemy else main.battle_status_labels[target_index].text
	var frame := 0
	var shot_at := [0.2, 0.45, 0.62]
	for i in range(400):
		await get_tree().process_frame
		var ball := _ball()
		var pop := _pop()
		if ball != null and ball.progress < SpellFx.IMPACT - 0.02 and main.battle_impact.is_valid():
			seen.flying_frames += 1
			if pop != null: seen.early_pop = true
			if on_enemy and not node.visible: seen.early_hp = true
			if not on_enemy and main.battle_status_labels[target_index].text != label_before: seen.early_hp = true
			if not shot_at.is_empty() and ball.progress >= shot_at[0]:
				shot_at.pop_front(); frame += 1
				await _shot("%s_%d_flying" % [shots, frame])
		if pop != null:
			seen.popped = true
			seen.ball_at_pop = ball.progress if ball != null else 1.0
			await _shot("%s_4_impact" % shots)
			break
	return seen

func _blows() -> void:
	_new_game(3)
	await _open("cave", Vector2i(3, 26))
	DataDB.records["test.target"] = {"id": "test.target", "name": "的", "hp": 5, "mp": 0, "attack": 1, "defense": 0, "mdef": 0, "speed": 0, "exp": 0, "resistances": {}, "traits": []}
	main._start_battle(["test.target"], {})
	await _quiet()
	# the ball kills the target: it must stay on screen until the ball arrives
	main._submit_battle_command({"type": "spell", "target_id": "test.target", "power": 12, "element": "fire", "mp_cost": 3})
	var s := await _watch_blow(0, true, "fire_enemy")
	_check("fireball on an enemy: no number and no vanishing while it flies (%d frames)" % s.flying_frames, s.flying_frames > 3 and not s.early_pop and not s.early_hp)
	await _wait(0.1)
	_check("fireball on an enemy: number, defeat and log appear when it arrives (ball %.2f)" % s.ball_at_pop, s.popped and s.ball_at_pop >= SpellFx.IMPACT - 0.03 and not main.battle_enemy_nodes[0].visible and main.battle_message_label.text.contains("ダメージ"))
	# an enemy's fire spell on the party: the HP number and bar wait too
	_new_game(1)
	await _open("cave", Vector2i(3, 26))
	DataDB.records["test.caster"] = {"id": "test.caster", "name": "火の的", "hp": 500, "mp": 30, "attack": 1, "defense": 0, "mdef": 0, "speed": 99, "exp": 0, "resistances": {}, "traits": [], "spells": ["spell.fire_1"]}
	main._start_battle(["test.caster"], {})
	s = await _watch_blow(0, false, "fire_party")
	await _wait(0.1)
	var hp: int = main.battle_core.party[0].hp
	_check("enemy fireball: the party's HP waits for the ball (%d frames)" % s.flying_frames, s.flying_frames > 3 and not s.early_pop and not s.early_hp)
	_check("enemy fireball: HP number and bar drop on arrival (HP %d)" % hp, s.popped and hp < 20 and main.battle_status_labels[0].text.contains("HP%d/20" % hp) and is_equal_approx(main.battle_hp_bars[0].value, 100.0 * hp / 20.0))
	await _quiet()
	main.battle_core.party[0].hp = 500; main.battle_core.party[0].max_hp = 500 # outlast the rest of this fight
	# a tap that skips ahead lands the blow at once
	main._submit_battle_command({"type": "spell", "target_id": "test.caster", "power": 12, "element": "fire", "mp_cost": 3})
	var waiting: bool = main.battle_impact.is_valid()
	main.battle_event_index += 1; main._play_next_battle_event()
	# (the enemy's own turn starts straight away, so only the skipped blow is looked at)
	_check("skipping a fireball lands it at once", waiting and _pop() != null and not main.battle_held_hp.has("test.caster"))
	# a plain attack shows its damage immediately
	await _quiet()
	var before: int = main.battle_core.enemies[0].hp
	main._battle_action("attack")
	_check("plain attack: number at once", main.battle_core.enemies[0].hp < before and _pop() != null and not main.battle_impact.is_valid())
	await _quiet()

# Seconds from the call until the battle screen is there and uncovered; shots along the way.
func _enter(call: Callable, label: String) -> float:
	var start := Time.get_ticks_msec()
	call.call()
	_check("%s: the field stays on screen while it closes, and is locked" % label, not _in_battle() and main.battle_changing and (not is_instance_valid(main.field_map) or main.field_map.is_blocked()))
	var n := 0
	var next := 0.04
	for i in range(600):
		await get_tree().process_frame
		var t := (Time.get_ticks_msec() - start) / 1000.0
		if shot_dir != "" and t >= next and n < 8:
			n += 1; next = t + 0.12
			await _shot("%s_%d" % [label, n])
		if _in_battle() and not main.battle_transition.screen.visible: break
	return (Time.get_ticks_msec() - start) / 1000.0

func _transitions() -> void:
	_new_game(3, {"ch01.practical_briefed": true})
	await _open("cave", Vector2i(3, 26))
	var seconds := await _enter(main._on_field_encounter, "encounter")
	_check("encounter: swirl, then the battle (%.2f s)" % seconds, _in_battle() and seconds > 0.7 and (seconds < 1.6 or shot_dir != ""))
	await _quiet()
	main._battle_action("flee")
	var faded := false
	for i in range(200):
		await _wait(0.03)
		if main.battle_transition.screen.visible and main.battle_transition.black > 0.5: faded = true
		if is_instance_valid(main.field_map) and not main.battle_changing and not main.battle_transition.screen.visible: break
		if not main.battle_changing and main.battle_round_events.is_empty() and _in_battle() and main.battle_turn_actor.begins_with("student") and main.battle_message_label.text.ends_with("ばん"):
			main._battle_action("flee")
	_check("leaving a battle fades through black back to the field", faded and is_instance_valid(main.field_map) and not _in_battle())
	# an event battle (the exam, the spore room) uses the same way in, and the event goes on afterwards
	_new_game(3, {"ch01.practical_briefed": true})
	await _open("cave_b3", Vector2i(19, 19))
	main.runner.run("cave_panic")
	for i in range(400):
		await _wait(0.05)
		if main.battle_changing: break
		if main.dialogue_box != null: main._dialogue_tap()
	_check("event battle: the same closing effect", main.battle_changing and main.battle_transition.screen.visible)
	for i in range(100):
		await _wait(0.05)
		if _in_battle(): break
	await _quiet()
	main.battle_core.enemies[0].hp = 1
	main._battle_action("attack")
	for i in range(200):
		await _wait(0.1)
		if main.dialogue_box != null: break
	# this win levels the party up: its windows (slice 3.25) come first, on the battle screen
	for i in range(200):
		if not _in_battle() and main.dialogue_box != null: break
		if main.dialogue_box != null and str(main.dialogue_full_text).contains("に あがった！"): main._dialogue_tap()
		await _wait(0.1)
	await _wait(0.8)
	_check("event battle: back on the field and the event continues", main.runner.active and is_instance_valid(main.field_map) and not main.battle_changing and main.dialogue_full_text.contains("取り乱しました"))
	# the title cancels a transition that is still running
	_new_game(3)
	await _open("cave", Vector2i(3, 26))
	main._on_field_encounter()
	await _wait(0.2)
	main.show_title()
	await _wait(1.3)
	_check("going to the title during the effect starts no battle", not _in_battle() and not main.battle_changing and not main.battle_transition.screen.visible)

func _mira_here() -> bool:
	return main.field_map.npc_sprites.any(func(e): return e.kind == "teacher_mira")

func _mira_and_students() -> void:
	# [label, flags, day, area where she is ("" = nowhere on the map until her scene)]
	var cases := [
		["day 1", {}, 1, "meeting"], ["day 2 before the lesson", {}, 2, ""],
		["between lesson and briefing", {"ch01.lesson_done": true}, 2, "cls_01"],
		["practical", {"ch01.lesson_done": true, "ch01.practical_briefed": true}, 2, "cave_b3"],
		["exam announced", {"ch01.lesson_done": true, "ch01.practical_briefed": true, "ch01.cave_done": true, "ch01.exam_announced": true}, 2, "meeting"],
		["chapter done", {"ch01.lesson_done": true, "ch01.practical_briefed": true, "ch01.cave_done": true, "ch01.exam_announced": true, "ch01.exam.passed": true, "ch01.report_done": true}, 2, "meeting"]]
	for c in cases:
		_new_game(1, c[1], c[2])
		var found: Array = []
		for area in ["meeting", "cls_01", "cave_b3"]:
			await _open(area, Vector2i(-1, -1))
			if _mira_here(): found.append(area)
		_check("Mira, %s: %s" % [c[0], found], found == ([] if c[3] == "" else [c[3]]))
	for c in [[{}, 1, "lesson.before"], [cases[4][1], 2, "exam.remind"], [cases[5][1], 2, "clear.mira"]]:
		_new_game(1, c[0], c[1])
		await _open("meeting", Vector2i(11, 4))
		main.ambient.heard["amb.mira_roy.s1"] = true; main.ambient.scene = {}
		main.field_map.move_dir("up")
		main.field_map.interact()
		_check("teachers' room: talking to Mira says %s" % c[2], main.dialogue_box != null and main.dialogue_full_text.contains(DataDB.text(c[2]).left(10)))
		await _wait(2.0)
		await _shot("mira_office_%s" % c[2].replace(".", "_"))
	_new_game(1, {}, 1)
	await _open("cls_01", Vector2i(7, 5))
	main.field_map.move_dir("up"); main.field_map.interact()
	_check("day 1: nobody at the classroom desk, so nobody answers", main.dialogue_box == null and not main.runner.active)
	var spots := {}
	var all_ok := true
	_new_game(1, {}, 2)
	for i in range(1, 11):
		var area := "cls_%02d" % i
		for r in DataDB.files["npc/campus.json"]:
			if r.area != area: continue
			var at := Vector2i(int(r.cell[0]), int(r.cell[1]))
			spots[at] = true
			GameState.data.flags["ch01.lesson_done"] = true; GameState.data.flags["ch01.practical_briefed"] = true
			await _open(area, Vector2i(7, 11))
			var fm = main.field_map
			# a free neighbour that can be walked to from the door: the student can be talked to
			var reach: bool = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT].any(func(d): return not fm._walk_path(Vector2i(7, 11), at + d).is_empty())
			if not reach or not fm.places.has(at): all_ok = false; print("  unreachable: ", area, " ", at)
			await _shot("student_%s" % area)
	_check("classroom students: ten different spots, each can be walked up to", spots.size() == 10 and all_ok)

# Walks one step and lets the triggers run, as a player would.
func _step(d: String) -> void:
	main.field_map.move_dir(d)
	await _wait(0.4)

func _story_beats() -> void:
	var lesson := {"ch01.lesson_done": true}
	_new_game(2, lesson)
	await _open("cls_01", Vector2i(7, 9))
	await _step("up")
	_check("briefing starts by itself in the classroom after the lesson", main.runner.active and main.runner.current_event == "practical_brief")
	var caved := {"ch01.lesson_done": true, "ch01.practical_briefed": true, "ch01.cave_done": true, "ch01.cave_return_talked": true}
	for c in [[caved, "free_start"], [caved.merged({"ch01.exam_announced": true, "ch01.exam.passed": true}), "report"]]:
		_new_game(3, c[0])
		await _open("m1_west", Vector2i(7, 2))
		await main._on_field_transition("cls_01", Vector2i(7, 11))
		await _wait(0.2)
		_check("%s starts on entering the classroom" % c[1], main.runner.active and main.runner.current_event == c[1])
	_new_game(3, {"ch01.lesson_done": true, "ch01.practical_briefed": true, "ch01.m2_cave_calm": true, "ch01.m2_cave_panic": true})
	await _open("cave_b3", Vector2i(22, 8))
	await _step("up")
	_check("reaching Mira's hall starts the end of the practical", main.runner.active and main.runner.current_event == "cave_done")
	# every cell a gather sends someone to is open on its map, with its people on it
	var bad: Array = []
	var areas := {"m1_meet_dorm": "d1_2m", "m1_meet_dining": "an1_dining", "m1_meet_yard": "out_front", "m2_library": "lib_main", "practical_brief": "cls_01",
		"exam_brief": "cls_01", "free_start": "cls_01", "report": "cls_01", "cave_enter": "cave", "cave_calm": "cave_b2", "cave_panic": "cave_b3", "cave_done": "cave_b3", "cave_return": "out_front", "exam": "forest_heart"}
	for event in areas:
		_new_game(3, {"ch01.practical_briefed": true})
		await _open(areas[event], Vector2i(-1, -1))
		for op in DataDB.files["events/%s.json" % event]:
			if op.op != "gather": continue
			for c in [op.hero] + op.get("party", []):
				if not main.field_map._is_open(Vector2i(int(c[0]), int(c[1]))): bad.append([event, c])
	_check("gather cells are all open %s" % [bad], bad.is_empty())

func _talk_spacing() -> void:
	# a line of three: the middle one stays, the ends move out, so both gaps are the same half tile
	await _open("an1_dining", Vector2i(10, 15))
	var line: Array = []
	for x in [10, 11, 12]:
		var one := Sprite2D.new(); one.position = main.field_map._pos(Vector2i(x, 15)); main.field_map.add_child(one); line.append(one)
	main.field_map.spread(line)
	var pushed: Array = line.map(func(e): return e.offset.x)
	_check("a line of three: half a tile in both gaps %s" % [pushed], pushed == [-8.0, 0.0, 8.0])
	# an overheard pair (Gareth and Rikka, neighbours who face each other) stands half a tile apart from the start
	_new_game(1, {}, 2)
	await _open("out_front", Vector2i(20, 12))
	var pair: Array = main.field_map.npc_sprites.filter(func(e): return e.kind in ["npc.gareth", "npc.rikka"])
	var gaps: Array = pair.map(func(e): return e.sprite.offset.x)
	_check("overheard pair: half a tile of air %s" % [gaps], gaps.size() == 2 and absf(gaps[0] - gaps[1]) == 8.0)
	await _shot("pair_spacing")
	_new_game(1, {}, 2)
	await _open("an1_dining", Vector2i(22, 10))
	var fm = main.field_map
	var kevin: Sprite2D
	for e in fm.npc_sprites:
		if e.kind == "npc.kevin": kevin = e.sprite
	var base: Vector2 = kevin.offset
	var hero_base: Vector2 = fm.leader.offset
	fm.move_dir("right"); fm.interact()
	await _wait(0.3)
	_check("talk: they face each other with half a tile of air (drawing only)", kevin.offset.x == base.x + 4 and fm.leader.offset.x == hero_base.x - 4 and fm.cell == Vector2i(22, 10) and kevin.region_rect.position.y == 36.0 and fm.leader.region_rect.position.y == 72.0)
	await _wait(1.5)
	await _shot("talk_spacing")
	for i in range(20):
		if main.dialogue_box == null: break
		main._dialogue_tap(); await _wait(0.1)
	_check("talk: the spacing goes away with the window", kevin.offset == base and fm.leader.offset == hero_base)
