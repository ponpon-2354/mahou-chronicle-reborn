extends "res://tests/drive_slice323b.gd"
# Slice 3.23c: the four companion events. The free period itself comes in 3.23d, so the flags are set here.
#   DISPLAY=:98 godot --path godot res://tests/drive_slice323c.tscn [-- --shots=/some/existing/dir]

# event -> [area, area walked in from, arrival cell, member, spells, flag, electives needed, flag needed first]
const EVENTS := {
	"ev_ben_yard": ["out_yard", "out_west", Vector2i(1, 22), 1, ["spell.cheer", "spell.protect"], "ch01.ben_ev1", 1, ""],
	"ev_ben_bath": ["bath_lobby", "out_dorm", Vector2i(10, 9), 1, ["spell.heal_high", "spell.heal_circle"], "ch01.ben_ev2", 3, "ch01.ben_ev1"],
	"ev_chloe_green": ["greenhouse", "out_east", Vector2i(10, 15), 2, ["spell.ice_needle", "spell.slow"], "ch01.chloe_ev1", 1, ""],
	"ev_chloe_shop": ["an2_shop", "an1_dining", Vector2i(31, 17), 2, ["spell.power_down", "spell.armor_break"], "ch01.chloe_ev2", 3, "ch01.chloe_ev1"]}
const YARD_CELL := Vector2i(12, 13) # inside the trigger area around the targets

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	Engine.time_scale = 3.0
	await _event_data()
	await _unlock_rules()
	await _all_events()
	await _heal_branches()
	await _late_notice()
	await _aura()
	print("Slice 3.23c drive done: ", failures, " failure(s)")
	get_tree().quit(1 if failures > 0 else 0)

func _all_ops(ops: Array) -> Array:
	var out: Array = []
	for op in ops:
		out.append(op)
		out.append_array(_all_ops(op.get("then", []) + op.get("else", [])))
	return out

# The lines one run shows, with or without the healing lesson behind it.
func _shown(ops: Array, healed: bool) -> Array:
	var out: Array = []
	for op in ops:
		if op.op == "say": out.append(op)
		elif op.op == "if": out.append_array(_shown(op.get("then", []) if healed else op.get("else", []), healed))
	return out

func _event_data() -> void:
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	main._show_say("", "あ")
	var font: Font = main.dialogue_body.get_theme_font("font")
	var size: int = main.dialogue_body.get_theme_font_size("font_size")
	var one := font.get_multiline_string_size("あ", HORIZONTAL_ALIGNMENT_LEFT, main.DIALOGUE_TEXT_WIDTH, size).y
	main.dialogue_box.free(); main.dialogue_box = null
	var lines: Array = []
	var counts: Array = []
	var bad: Array = []
	for event in EVENTS:
		var ops: Array = DataDB.files["events/%s.json" % event]
		for healed in [true, false]: counts.append(_shown(ops, healed).size())
		for op in _all_ops(ops):
			if op.op == "say": lines.append([str(op.speaker), DataDB.text(op.text_key)])
		var spec: Dictionary = DataDB.files["stages/%s.json" % event]
		var partner := "companion_m" if EVENTS[event][3] == 1 else "companion_f"
		var points: Array = ["hero", "student_m2"] + spec.actors.map(func(a): return a.id) + spec.props.map(func(p): return p.id)
		if spec.has("camera_y") or not spec.hide_people or spec.get("keep_party", false) or not spec.actors.any(func(a): return a.id == partner): bad.append([event, "stage"])
		if spec.actors.any(func(a): return str(a.art).begins_with("companion") and a.id != partner): bad.append([event, "other companion"])
		for p in spec.props:
			if InteriorArt.trimmed(str(p.art)).is_empty(): bad.append([event, "art", p.art])
		for op in ops:
			if op.op == "fx" and not (op.from in points and Array(str(op.to).split("+", false)).all(func(t): return t in points)): bad.append([event, "fx", op.from, op.to])
		if str(ops).contains("bath_m") or str(ops).contains("bath_w"): bad.append([event, "bath"])
	for key in ["ben2", "chloe2"]: lines.append(["", DataDB.text("elective.notice." + key)])
	var long: Array = []
	for l in lines:
		var speaker: String = l[0]; var line: String = l[1]
		for i in range(3):
			var name: String = GameState.data.party[i].name
			speaker = speaker.replace("{m%d}" % i, name); line = line.replace("{m%d}" % i, name)
		var full := ("＊「%s」" % line) if speaker.is_empty() else "%s「%s」" % [speaker, line]
		if font.get_multiline_string_size(full, HORIZONTAL_ALIGNMENT_LEFT, main.DIALOGUE_TEXT_WIDTH, size).y > one * 2.0 + 1.0: long.append(full)
	_check("every new line fits in two lines (%d checked) %s" % [lines.size(), long], long.is_empty())
	_check("each event shows 18 to 26 lines %s" % [counts], counts.all(func(n): return n >= 18 and n <= 26))
	_check("stages: open scenes with only the partner, known props and effect points %s" % [bad], bad.is_empty())

# The free period with `taken` classes and these companion flags.
func _with(taken: int, extra := {}) -> Dictionary:
	return _taken(CLASSES.keys().slice(0, taken)).merged(extra, true)

func _due_at(flags: Dictionary, area: String, cell: Vector2i) -> String:
	GameState.data.flags = flags.duplicate()
	main._setup_field_map(area, cell)
	return main._due_trigger()

func _unlock_rules() -> void:
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	GameState.data.day = 2
	var wrong: Array = []
	for event in EVENTS:
		var e: Array = EVENTS[event]
		var cell: Vector2i = YARD_CELL if event == "ev_ben_yard" else e[2]
		var first := {} if e[7] == "" else {e[7]: true}
		var cases := [["open", _with(e[6], first), event], ["six classes", _with(6, first), event],
			["one class short", _with(e[6] - 1, first), ""], ["done", _with(6, first.merged({e[5]: true})), ""],
			["announced", _with(6, first.merged({"ch01.exam_announced": true})), ""],
			["no free period", _with(6, first.merged({"ch01.free_started": false}, true)), ""]]
		if e[7] != "": cases.append(["first event missing", _with(6), ""])
		for c in cases:
			main._clear()
			var got := _due_at(c[1], e[0], cell)
			if got != c[2]: wrong.append([event, c[0], got])
	_check("unlock: by classes taken, in order, once, only in the free period %s" % [wrong], wrong.is_empty())
	var order: Array = []
	# either companion can go first
	for flags in [_with(3, {"ch01.chloe_ev1": true, "ch01.chloe_ev2": true}), _with(3, {"ch01.ben_ev1": true, "ch01.ben_ev2": true})]:
		for event in EVENTS:
			main._clear()
			if _due_at(flags, EVENTS[event][0], YARD_CELL if event == "ev_ben_yard" else EVENTS[event][2]) == event: order.append(event)
	_check("unlock: the two companions do not wait for each other %s" % [order], order == ["ev_ben_yard", "ev_chloe_green"])
	main._clear()
	_check("unlock: nothing in the yard away from the targets", _due_at(_with(1), "out_yard", Vector2i(40, 20)) == "")
	await _wait(0.2)

# Walks into the place (for the yard: steps into the area around the targets).
func _enter(event: String, flags: Dictionary) -> void:
	var e: Array = EVENTS[event]
	if event == "ev_ben_yard":
		await _prepare(flags, "out_yard")
		main.field_map.setup("out_yard", Vector2i(12, 15))
		await _wait(0.4)
		main.field_map.move_dir("up")
	else:
		await _prepare(flags, e[1])
		await main._on_field_transition(e[0], e[2])
	await _wait(0.5)

func _flags_for(event: String, extra := {}) -> Dictionary:
	var e: Array = EVENTS[event]
	var first := {} if e[7] == "" else {e[7]: true}
	return _with(e[6], first.merged({"ch01.lesson2_done": true}).merged(extra, true))

func _all_events() -> void:
	for event in EVENTS:
		var e: Array = EVENTS[event]
		var member: int = e[3]
		await _enter(event, _flags_for(event))
		var started: bool = main.runner.active and main.runner.current_event == event
		_check("%s: starts on the spot" % event, started)
		if not started: continue
		DirAccess.remove_absolute("user://save_auto.json")
		GameState.data.party[1].spells = ["spell.fire_1", "spell.heal"]
		GameState.data.party[2].spells = ["spell.fire_1"]
		var others: Array = [GameState.data.party[0].spells.duplicate(), GameState.data.party[3 - member].spells.duplicate()]
		await _wait(0.3)
		var fm = main.field_map
		var partner := "companion_m" if member == 1 else "companion_f"
		# the party sprites stay hidden: the partner is on stage once, the other one not at all
		_check("%s: the followers and the residents are hidden, the partner is on stage" % event, fm.followers.size() == 2
			and fm.followers.all(func(s): return not s.visible) and fm.npc_sprites.all(func(n): return not n.sprite.visible)
			and fm.event_actors.has(partner) and not fm.event_actors.has("companion_f" if member == 1 else "companion_m"))
		var lines := await _play(event)
		await _wait(0.5)
		var want: int = _shown(DataDB.files["events/%s.json" % event], true).size()
		_check("%s: every line was played (%d of %d)" % [event, lines, want], lines == want)
		var known: Array = GameState.data.party[member].spells
		_check("%s: only the partner learned the spells" % event, e[4].all(func(s): return known.count(s) == 1)
			and GameState.data.party[0].spells == others[0] and GameState.data.party[3 - member].spells == others[1])
		var saved = SaveManager.core.load_game("save_auto")
		_check("%s: flagged and autosaved" % event, GameState.data.flags.get(e[5], false) and saved != null and saved.flags.get(e[5], false) and saved.party[member].spells.has(e[4][1]))
		_check("%s: the party is back and nothing starts again" % event, main.field_map.followers.size() == 2
			and main.field_map.followers.all(func(s): return s.visible) and main._due_trigger() == "")

# A save that never took the healing lesson (design 9).
func _heal_branches() -> void:
	var heal_line := DataDB.text("ev.ben_bath.learned_heal").replace("{m1}", "ベン")
	for healed in [true, false]:
		for event in ["ev_ben_yard", "ev_ben_bath"]:
			await _enter(event, _flags_for(event, {"ch01.lesson2_done": healed}))
			GameState.data.party[1].spells = ["spell.fire_1", "spell.heal"] if healed else ["spell.fire_1"]
			var heard: Array = []
			var listen := func(_speaker, text): heard.append(text)
			main.runner.say.connect(listen)
			var lines := await _play("%s_%s" % [event, "healed" if healed else "noheal"])
			main.runner.say.disconnect(listen)
			var want: int = _shown(DataDB.files["events/%s.json" % event], healed).size()
			if event == "ev_ben_yard":
				_check("%s (healing lesson %s): the memory of the lesson only if he took it" % [event, healed], lines == want and heard.any(func(t): return t.contains("マルタ")) == healed)
			else:
				_check("%s (healing lesson %s): Heal is announced only if new, and known once" % [event, healed], lines == want and heard.has(heal_line) != healed
					and GameState.data.party[1].spells.count("spell.heal") == 1)

# The first event finished after the third class: its end announces the second, since no later class would.
func _late_notice() -> void:
	for who in ["ben", "chloe"]:
		var event := "ev_ben_yard" if who == "ben" else "ev_chloe_green"
		var notice := DataDB.text("elective.notice.%s2" % who).replace("{m1}", "ベン").replace("{m2}", "クロエ")
		for taken in [2, 3]:
			await _enter(event, _with(taken, {"ch01.lesson2_done": true}))
			var heard: Array = []
			var listen := func(_speaker, text): heard.append(text)
			main.runner.say.connect(listen)
			await _play("notice_%s_%d" % [who, taken])
			main.runner.say.disconnect(listen)
			_check("%s finished with %d classes: the second event is %sannounced" % [event, taken, "" if taken == 3 else "not "], heard.has(notice) == (taken == 3))

func _aura() -> void:
	var SpellFx = load("res://scripts/ui/spell_fx.gd")
	await _prepare(FREE, "greenhouse")
	for strength in [1.4, -1.4]:
		var tween: Tween = main.field_map.play_fx("aura", "hero", "hero", strength)
		await _wait(0.5)
		await _shot("aura_%s" % ("up" if strength > 0 else "down"))
		await tween.finished
	await _wait(0.2)
	var left: int = main.field_map.get_children().filter(func(n): return n.get_script() == SpellFx).size()
	main.field_map.play_fx("aura", "hero", "hero+hero+hero", 1.0)
	var made: int = main.field_map.get_children().filter(func(n): return n.get_script() == SpellFx).size()
	_check("aura: plays both ways, frees itself, one for each of several targets", left == 0 and made == 3)
