extends "res://tests/drive_slice323b.gd"
# Slice 3.26: the hero goes alone in the free period, and Ben's yard scene starts on entering the yard.
#   DISPLAY=:98 godot --path godot res://tests/drive_slice326.tscn [-- --shots=/some/existing/dir]

# The links into the yard: [area walked from, arrival cell in the yard]
const YARD_WAYS := [["out_west", Vector2i(1, 22)], ["m1_north", Vector2i(30, 43)]]
const PROBES := [Vector2i(1, 22), Vector2i(30, 43), Vector2i(40, 20), Vector2i(12, 13)]

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	Engine.time_scale = 3.0
	await _who_is_there()
	await _free_start()
	await _save_load()
	await _battles()
	await _assembly()
	await _yard_rules()
	await _yard_walk()
	await _companion_stage()
	print("Slice 3.26 drive done: ", failures, " failure(s)")
	get_tree().quit(1 if failures > 0 else 0)

func _party_of_three(flags: Dictionary) -> void:
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	GameState.data.day = 2
	GameState.data.flags = flags.duplicate()
	for p in GameState.data.party:
		p.joined = true
		p.spells = ["spell.fire_1"]

func _field(area: String, cell := Vector2i(-1, -1)) -> void:
	main._clear()
	main._setup_field_map(area, cell)
	await _wait(0.4)

func _before() -> Dictionary:
	var flags := FREE.duplicate()
	flags.erase("ch01.free_started")
	return flags

# How many walk on the field, can be chosen in the command window, and fight.
func _counts(label: String, want: int) -> void:
	var fm = main.field_map
	var walking: int = fm.party_sprites.size()
	var chosen: Array = main.field_command._joined_indices()
	_check("%s: %d on the field (%d sprites, %d followers), %d in the command window" % [label, want, walking, fm.followers.size(), chosen.size()],
		walking == want and fm.followers.size() == want - 1 and chosen.size() == want)

func _who_is_there() -> void:
	var done := {"ch01.exam_announced": true}
	for c in [["before the free period", _before(), 3], ["free period", FREE, 1], ["exam announced", FREE.merged(done), 3],
			["passed", FREE.merged(done).merged({"ch01.exam.passed": true}), 3]]:
		_party_of_three(c[1])
		for area in ["out_front", "m1_lobby", "cave"]:
			await _field(area)
			_counts("%s, %s" % [c[0], area], c[2])
	_party_of_three(FREE)
	await _field("out_front", Vector2i(20, 20))
	for d in ["right", "right", "down", "left"]:
		main.field_map.move_dir(d)
		await _wait(0.4)
	_counts("free period, after walking", 1)
	await _shot("solo_field")
	var reports: Array = GameState.grant_exp(500)
	var levels: Array = GameState.data.party.map(func(p): return int(p.level))
	_check("free period: everyone grows %s, only the hero's level up is told" % [levels], levels[0] > 1 and levels[1] == levels[0] and levels[2] == levels[0]
		and reports.size() == 1 and reports[0].name == "アリス")
	_check("free period: joined is not touched", GameState.data.party.all(func(p): return p.joined))

# The real announcement: three while Mira speaks, the hero alone once it is over.
func _free_start() -> void:
	_party_of_three(_before())
	await _field("m1_west")
	await main._on_field_transition("cls_01", Vector2i(7, 11))
	await _wait(0.6)
	var started: bool = main.runner.active and main.runner.current_event == "free_start"
	_check("free_start: starts in the classroom with three", started and main.field_map.followers.size() == 2)
	if not started: return
	await _play("free_start")
	await _wait(0.6)
	_check("free_start: the flag is set", GameState.data.flags.get("ch01.free_started", false))
	_counts("free_start: over", 1)

func _save_load() -> void:
	_party_of_three(FREE)
	GameState.data.location = "school"
	SaveManager.save_slot("save_manual_3")
	_party_of_three(_before())
	var loaded: bool = SaveManager.load_slot("save_manual_3")
	await _field("out_front")
	_check("a save made in the free period loads", loaded)
	_counts("loaded save", 1)

func _start_fight(enemy: String) -> void:
	main._start_battle([enemy], {})
	await _wait(0.6)

func _battles() -> void:
	for c in [["before the free period", _before(), 3], ["free period", FREE, 1], ["exam announced", FREE.merged({"ch01.exam_announced": true}), 3]]:
		_party_of_three(c[1])
		await _field("cave")
		await _start_fight("enemy.moss_slime")
		_check("%s: %d in battle (%d backs on screen)" % [c[0], c[2], main.battle_party_nodes.size()], main.battle_core.party.size() == c[2] and main.battle_party_nodes.size() == c[2])
		if c[2] == 1: await _shot("solo_battle")
	# A hero who fell in the last fight of three is not left unable to fight alone.
	_party_of_three(FREE)
	GameState.data.party[0].hp = 0
	await _field("cave")
	await _start_fight("enemy.moss_slime")
	await _wait(1.0)
	_check("free period, a fallen hero: gets up with 1 HP and has the command window", main.battle_core.party.size() == 1
		and int(main.battle_core.party[0].hp) == 1 and main.battle_turn_actor == "student.0")
	_party_of_three(_before())
	GameState.data.party[0].hp = 0
	await _field("cave")
	await _start_fight("enemy.moss_slime")
	_check("three, a fallen hero stays down", int(main.battle_core.party[0].hp) == 0)

func _assembly() -> void:
	var flags := _taken(Electives.TEACHERS.keys().slice(0, 6))
	for f in ["ch01.ben_ev1", "ch01.ben_ev2", "ch01.chloe_ev1", "ch01.chloe_ev2"]: flags[f] = true
	_party_of_three(flags)
	GameState.data.quests = {}
	for id in ["quest.ch01.sub02", "quest.ch01.sub03", "quest.ch01.sub04"]: GameState.data.quests[id] = {"state": "reported", "count": int(DataDB.get_record(id).target_count)}
	await _field("m1_lobby", Vector2i(15, 17))
	_counts("before the assembly", 1)
	main._check_triggers()
	_check("assembly: starts", main.runner.active and main.runner.current_event == "assembly")
	var seen: Array = []
	var watch := func(_speaker, _text):
		if main.field_map.area_id == "hall_main" and seen.is_empty():
			seen.append(main.field_map.followers.size())
			seen.append(main.field_map.followers.all(func(s): return s.visible))
	main.runner.say.connect(watch)
	await _play("assembly")
	main.runner.say.disconnect(watch)
	await _wait(0.6)
	_check("assembly: both companions are in the hall for the announcement %s" % [seen], seen == [2, true])
	_counts("after the assembly", 3)
	var saved = SaveManager.core.load_game("save_auto")
	_check("assembly: the autosave has the exam announced", saved != null and saved.flags.get("ch01.exam_announced", false))

# The trigger itself: anywhere in the yard, with the other conditions as before.
func _yard_rules() -> void:
	var one := _taken(["stars"])
	var wrong: Array = []
	for c in [["open", one, "ev_ben_yard"], ["six classes", _taken(Electives.TEACHERS.keys().slice(0, 6)), "ev_ben_yard"], ["no class yet", FREE, ""],
			["seen", one.merged({"ch01.ben_ev1": true}), ""], ["announced", one.merged({"ch01.exam_announced": true}), ""],
			["no free period", one.merged({"ch01.free_started": false}, true), ""]]:
		for cell in PROBES:
			_party_of_three(c[1])
			main._clear(); main._setup_field_map("out_yard", cell)
			var got: String = main._due_trigger()
			if got != c[2]: wrong.append([c[0], cell, got])
	_check("yard: due anywhere in the yard, with the other conditions kept %s" % [wrong], wrong.is_empty())
	var trigger: Dictionary = DataDB.files["triggers/ch01.json"].filter(func(t): return t.event == "ev_ben_yard")[0]
	_check("yard: the trigger has no rectangle and keeps its conditions", not trigger.has("rect") and int(trigger.min_electives) == 1
		and trigger.require_flags == ["ch01.free_started"] and trigger.forbid_flags == ["ch01.ben_ev1", "ch01.exam_announced"])
	await _wait(0.2)

# Through each way in, as the player comes: the scene starts at once and plays to its end.
func _yard_walk() -> void:
	for way in YARD_WAYS:
		var label := "yard from %s" % way[0]
		_party_of_three(_taken(["stars"]))
		await _field(way[0])
		await main._on_field_transition("out_yard", way[1])
		await _wait(0.4)
		var started: bool = main.runner.active and main.runner.current_event == "ev_ben_yard"
		_check("%s: starts on entering" % label, started)
		if not started: continue
		for i in range(40):
			if main.dialogue_box != null: break
			await _wait(0.2)
		var fm = main.field_map
		_check("%s: the hero stands by Ben, who is on stage, and nobody follows" % label, fm.area_id == "out_yard" and fm.cell == Vector2i(11, 10)
			and fm.event_actors.has("companion_m") and fm.followers.is_empty() and fm.leader.position.distance_to(fm._pos(Vector2i(11, 10))) < 12.0)
		await _shot("yard_" + str(way[0]))
		await _play("yard_" + str(way[0]))
		await _wait(0.6)
		_check("%s: ends with the flag, and nothing starts again" % label, GameState.data.flags.get("ch01.ben_ev1", false) and not main.runner.active and main._due_trigger() == "")
		_counts(label + ", after", 1)

# In the other companion events the partner still comes on stage while the hero is alone.
func _companion_stage() -> void:
	for c in [["ev_chloe_green", "out_east", "greenhouse", Vector2i(10, 15), "companion_f", 1, {}],
			["ev_ben_bath", "out_dorm", "bath_lobby", Vector2i(10, 9), "companion_m", 3, {"ch01.ben_ev1": true}],
			["ev_chloe_shop", "an1_dining", "an2_shop", Vector2i(31, 17), "companion_f", 3, {"ch01.chloe_ev1": true}]]:
		_party_of_three(_taken(Electives.TEACHERS.keys().slice(0, c[5])).merged(c[6]))
		await _field(c[1])
		await main._on_field_transition(c[2], c[3])
		await _wait(0.8)
		var fm = main.field_map
		_check("%s: the partner is on stage, nobody follows" % c[0], main.runner.current_event == c[0] and fm.event_actors.has(c[4])
			and fm.event_actors[c[4]].sprite.visible and fm.followers.is_empty())
		await _play(c[0])
		await _wait(0.6)
		_counts(c[0] + ", after", 1)
