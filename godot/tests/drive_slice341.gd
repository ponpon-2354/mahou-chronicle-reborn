extends "res://tests/drive_slice323d.gd"
# Slice 3.41: the way back from the golem. The great wolf leaves the three at 1 HP, Gareth heals them and casts Fira
# (slice 3.67), nobody can run away, the vice-principal steps in and ends it with Hellfire, everyone is restored and the forest is quiet from then on.
#   xvfb-run godot --path godot res://tests/drive_slice341.tscn [-- --shots=/some/existing/dir]

const PASSED := {"ch01.exam_announced": true, "ch01.exam.passed": true, "ch01.lesson2_done": true}

var lines: Array[String] = []
var lowest := 999 # the lowest HP anyone of the party had in the fight

func _process(_delta: float) -> void:
	if main == null: return
	if main.dialogue_box != null and not lines.has("".join(PackedStringArray(main.dialogue_pages))):
		lines.append("".join(PackedStringArray(main.dialogue_pages)))
	if main.rescue != null and main.rescue.active and main.battle_core != null:
		for p in main.battle_core.party: lowest = mini(lowest, int(p.hp))

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	Engine.time_scale = 3.0
	_rules()
	_texts()
	_fira_never_kills()
	await _story()
	await _edges()
	print("Slice 3.41 drive done: ", failures, " failure(s)")
	get_tree().quit(1 if failures > 0 else 0)

func _rules() -> void:
	var core = main.Battle.new()
	core.setup([{"id": "a", "hp": 30, "max_hp": 30, "mp": 9, "speed": 99}], [{"id": "e", "hp": 10, "is_enemy": true, "speed": 1}], 1, {"type": "rescue", "no_escape": true})
	var tries := 0
	for i in range(50):
		for command in [{"type": "flee"}, {"type": "spell", "element": "escape"}, {"type": "item", "element": "escape"}]:
			if core.act("a", command)[0].type != "flee_failed": tries += 1
	_check("no escape: running, escape spells and escape items always fail (%d got through)" % tries, tries == 0)
	var record := DataDB.get_record("spell.hellfire")
	var others := ["spell.hellfire"].filter(func(id): return main.Electives.SPELLS.has(id))
	_check("hellfire is a fire spell nobody can take as a class", record.element == "fire" and others.is_empty())

# Slice 3.67: even a wolf on its last HP survives Gareth's Fira.
func _fira_never_kills() -> void:
	var core = main.Battle.new()
	core.setup([{"id": "a", "hp": 30, "max_hp": 30, "mp": 9, "speed": 1}], [{"id": "e", "hp": 1, "max_hp": 999, "is_enemy": true, "speed": 1}], 1, {"type": "rescue", "no_escape": true})
	core.add_guest(main.RescueBattle.GARETH)
	var before = main.battle_core
	main.battle_core = core
	var events: Array = main.rescue._cast_fira()
	main.battle_core = before
	_check("Fira never beats the wolf", events.size() == 1 and events[0].type == "damage" and int(core.enemies[0].hp) == 1)

# Every new or retold line fits in two lines of the talk window, and the retold ones only show once the flag is set.
func _texts() -> void:
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	main._show_say("", "あ")
	var font: Font = main.dialogue_body.get_theme_font("font")
	var size: int = main.dialogue_body.get_theme_font_size("font_size")
	var one := font.get_multiline_string_size("あ", HORIZONTAL_ALIGNMENT_LEFT, main.DIALOGUE_TEXT_WIDTH, size).y
	main.dialogue_box.free(); main.dialogue_box = null
	var table: Dictionary = DataDB.files["text/ja.json"]
	var keys: Array = table.keys().filter(func(k): return str(k).begins_with("rescue.") or str(k).begins_with("resolved."))
	var long: Array = keys.filter(func(k): return font.get_multiline_string_size("クロエ先生「%s」" % table[k], HORIZONTAL_ALIGNMENT_LEFT, main.DIALOGUE_TEXT_WIDTH, size).y > one * 2.0 + 1.0)
	_check("all %d new lines fit in two lines %s" % [keys.size(), long], long.is_empty())
	var before := DataDB.text("report.elena02")
	GameState.data.flags["ch01.forest_resolved"] = true
	var after := DataDB.text("report.elena02")
	_check("the report is retold only once the forest is quiet", before.contains("見回り") and after.contains("片づきました") and DataDB.text("report.done") == table["report.done"])

func _commands() -> Array:
	return main.mode_layer.find_children("*", "Button", true, false).filter(func(b): return not b.is_queued_for_deletion())

func _command(text: String) -> Button:
	for b in _commands():
		if b.text == text: return b
	return null

# Taps through windows until `until` is true.
func _tap_until(until: Callable, label: String) -> bool:
	for i in range(900):
		if until.call(): return true
		await _wait(0.1)
		if main.dialogue_box != null: main._dialogue_tap()
	_check("reached: " + label, false)
	return false

func _arrive(area: String, cell: Vector2i, flags := PASSED) -> void:
	await _load(FREE.merged(flags, true), "school", {}, BEN_BASE)
	for p in GameState.data.party: p.hp = int(p.max_hp) - 3; p.mp = 5
	main._clear(); main._setup_field_map(area, cell)
	GameState.data.location = "forest"
	await _wait(0.5)

func _step(direction: String) -> void:
	main.field_map.move_dir(direction)
	await _wait(0.7)

func _story() -> void:
	# the way back: down the only trail of the entrance area
	await _arrive("forest", Vector2i(24, 23))
	await _step("down")
	_check("not on the first cells of the trail", not main.runner.active)
	var encounter_off: Array = main.field_map.encounter.get_connections()
	for c in encounter_off: main.field_map.encounter.disconnect(c.callable)
	main.field_map.move_dir("down")
	# slice 3.69b: the wolf shows up on the field and comes at the party before the battle
	var seen: Array = []
	var shot := false
	for i in range(1200):
		await get_tree().process_frame
		if main.battle_core != null and is_instance_valid(main.battle_stage): break
		if not is_instance_valid(main.field_map) or not main.field_map.event_actors.has("black_fang"): continue
		seen.append(main.field_map.event_actors["black_fang"].sprite.position.y)
		if not shot and seen.back() >= main.field_map._pos(Vector2i(24, 27)).y:
			shot = true
			await _wait(0.3); await _shot("0_field_wolf")
	_check("walking back starts the event", main.runner.active and main.runner.current_event == "forest_return")
	_check("the wolf stands on the field and closes in before the battle %s" % [[seen.front(), seen.back()] if seen else seen], not seen.is_empty() and seen.front() < seen.back() and shot)
	for i in range(100):
		await _wait(0.1)
		if main.battle_core != null and is_instance_valid(main.battle_stage): break
	var core = main.battle_core
	_check("the great wolf appears alone", core != null and core.enemies.size() == 1 and core.enemies[0].id == "enemy.black_fang")
	var art: TextureRect = main.battle_enemy_nodes[0]
	_check("it is boss sized %s" % art.size, art.size.x >= 80 and art.size.x <= 128)
	await _wait(0.4); await _shot("1_appear")
	if not await _tap_until(func(): return not core.guests.is_empty(), "Gareth"): return
	_check("all three are left with 1 HP %s" % [GameState.data.party.map(func(p): return p.hp)], core.party.size() == 3 and core.party.all(func(p): return p.hp == 1) and GameState.data.party.all(func(p): return p.hp == 1))
	_check("Gareth joins first, as a guest", core.guests.size() == 1 and core.guests[0].name == "ガレス" and main.battle_stage.has_node("GuestGareth"))
	var guest: Control = main.battle_stage.get_node("GuestGareth")
	_check("Gareth stands behind the party, so he is drawn before them", main.battle_party_nodes.all(func(n): return guest.get_index() < n.get_index()))
	var wolf_hp := int(core.enemies[0].hp)
	var hooded: Texture2D = main.rescue.GARETH_WALK
	_check("Gareth steps in with his own sprite", guest.texture is AtlasTexture and guest.texture.atlas == hooded)
	await _wait(0.6); await _shot("2_gareth")
	if not await _tap_until(func(): return core.party.all(func(p): return p.hp > 1), "Heal Circle"): return
	_check("Heal Circle heals the three before the wolf is burned %s" % [core.party.map(func(p): return p.hp)], int(core.enemies[0].hp) == wolf_hp and GameState.data.party.all(func(p): return p.hp > 1))
	_check("his sprite does not change through Multi Heal", guest.texture is AtlasTexture and guest.texture.atlas == hooded)
	await _wait(0.3); await _shot("2_heal_circle")
	if not await _tap_until(func(): return int(core.enemies[0].hp) < wolf_hp, "Fira"): return
	_check("his sprite and feet stay put through Fira %s" % [guest.position + Vector2(guest.size.x / 2.0, guest.size.y)], guest.texture is AtlasTexture and guest.texture.atlas == hooded and (guest.position + Vector2(guest.size.x / 2.0, guest.size.y)).is_equal_approx(main.rescue.GARETH_FEET))
	await _shot("2_fira_unhooded")
	_check("Fira hurts the wolf but does not beat it (%d)" % core.enemies[0].hp, int(core.enemies[0].hp) > 0 and _command("こうげき") == null)
	if not await _tap_until(func(): return _command("にげる") != null, "the command window"): return
	_check("にげる cannot be chosen", _command("にげる").disabled)
	main._battle_action("flee")
	_check("and asking for it anyway does nothing", not main.battle_fled and main.battle_round_events.is_empty())
	await _shot("2_commands")
	# one command each: attack, defend, attack
	var ids: Array = []
	for command in ["こうげき", "ぼうぎょ", "こうげき"]:
		if not await _tap_until(func(): return _command(command) != null, command): return
		ids.append(main.battle_turn_actor)
		_command(command).pressed.emit()
		await _wait(0.2)
	_check("each of the three has one command %s" % [ids], ids == core.party.map(func(p): return p.id))
	for i in range(100):
		await _wait(0.1)
		if core.guests.size() > 1: break
	_check("Elena joins as a guest, outside the party", core.guests.size() == 2 and core.guests[1].name == "エレナ" and core.party.size() == 3 and main.battle_stage.has_node("GuestElena"))
	_check("no command window while she acts", _commands().filter(func(b): return b.text == "にげる").is_empty())
	await _wait(0.6); await _shot("3_elena")
	if not await _tap_until(func(): return main.battle_stage.has_node("SpellFx") and main.battle_stage.get_node("SpellFx").kind == "hellfire", "the cast"): return
	var fx = main.battle_stage.get_node("SpellFx")
	for c in [[0.4, "4_hellfire_charge"], [0.6, "5_hellfire_fly"], [0.76, "6_hellfire_blast"], [0.88, "7_hellfire_after"]]:
		for i in range(400):
			if not is_instance_valid(fx) or fx.progress >= c[0]: break
			await get_tree().process_frame
		await _shot(c[1])
	_check("Hellfire beats it in one blow", int(core.enemies[0].hp) == 0)
	if not await _tap_until(func(): return is_instance_valid(main.field_map) and main.dialogue_box != null, "the field again"): return
	_check("nobody ever fell: lowest HP %d" % lowest, lowest == 1)
	await _wait(1.0); await _shot("8_field_elena")
	if not await _tap_until(func(): return "".join(PackedStringArray(main.dialogue_pages)) == "ガレス「%s」" % DataDB.text("rescue.gareth_safe"), "Gareth's line"): return
	var map = main.field_map
	var g: Sprite2D = map.event_actors["gareth"].sprite
	var e: Sprite2D = map.event_actors["elena"].sprite
	var up: int = map.FACE_ROWS["up"]
	var patrol: Array = map.npc_sprites.filter(func(n): return n.kind == "npc.gareth")
	_check("Gareth stands beside Elena, both facing the party", g.position == e.position + Vector2(map.TILE, 0) and g.get_meta("row") == up and e.get_meta("row") == up)
	var bare: Texture2D = map.NPC_WALKS["gareth_unhooded"]
	_check("Gareth walks in without the hood", g.texture == bare)
	_check("only one Gareth is on the map %s" % patrol.size(), g.visible and patrol.all(func(n): return not n.sprite.visible))
	await _wait(0.3); await _shot("8b_field_gareth")
	var dark := 0.0
	for i in range(900):
		if not main.runner.active: break
		await get_tree().process_frame
		if main.dialogue_box != null and i % 10 == 0: main._dialogue_tap()
		if is_instance_valid(main.fade_curtain): dark = maxf(dark, main.fade_curtain.modulate.a)
	_check("the screen goes dark and clears before control returns (%.2f)" % dark, dark > 0.99 and not main.runner.active and not is_instance_valid(main.fade_curtain))
	if not await _tap_until(func(): return not main.runner.active, "the end of the event"): return
	_check("everyone is restored", GameState.data.party.all(func(p): return p.hp == p.max_hp and p.mp == p.max_mp))
	var saved = SaveManager.core.load_game("save_auto")
	_check("the flag is set and autosaved", GameState.data.flags.get("ch01.forest_resolved", false) and saved != null and saved.flags.get("ch01.forest_resolved", false))
	var want := ["！　なんだ、あの魔物は", "つ、強すぎる", "3人を 薙ぎ払った", "下がっていろ", "こいつは俺たち", "よく持ちこたえました", "下がりなさい", "ヘルファイア！", "怪我はない", "見回りの途中でな", "底知れない力"]
	var order: Array = want.map(func(w): return range(lines.size()).filter(func(i): return lines[i].contains(w)).front())
	var sorted: Array = order.duplicate()
	_check("the lines come in order %s" % [order], not order.has(null) and (func(): sorted.sort(); return sorted == order).call())
	var told: Array = range(1, 5).map(func(i): return DataDB.text("npc.gareth.s5.%d" % i))
	_check("Gareth talks about the rescue afterwards %s" % [told], told[0].contains("あの狼の件") and told[1].contains("上級生の役目") and told[2].contains("ファイラ"))
	var after: Array = main.field_map.npc_sprites.filter(func(n): return n.kind == "npc.gareth")
	_check("afterwards the Gareth on patrol has no hood", after.size() == 1 and after[0].sprite.texture == main.field_map.NPC_WALKS["gareth_unhooded"])
	await _shot("9_patrol_after")
	await _step("up")
	await _step("down")
	_check("and it happens once only", not main.runner.active)

func _edges() -> void:
	# slice 3.70: Gareth's picture around the school follows the flag
	for case in [["before the wolf", PASSED, "student_m2", "9_school_before"], ["after the wolf", PASSED.merged({"ch01.forest_resolved": true}), "gareth_unhooded", "9_school_after"]]:
		await _arrive("out_front", Vector2i(13, 12), case[1])
		var map = main.field_map
		var sprite: Sprite2D = map._actor_sprite("npc.gareth", "student_m2")
		_check("school Gareth %s uses %s" % [case[0], case[2]], sprite.texture == map.NPC_WALKS[case[2]])
		sprite.free()
		await _shot(case[3])
	# a save loaded at the entrance is one step from the edge
	await _arrive("forest", Vector2i(24, 34))
	await _step("down")
	_check("the way out of the forest starts it too", main.runner.current_event == "forest_return" and main.runner.active and main.field_map.area_id == "forest")
	main.show_title(); await _wait(1.0)
	# the return feather does not skip it
	await _arrive("forest_heart", Vector2i(15, 12))
	var feathers := int(GameState.data.inventory["item.return_feather"])
	main.field_command._use_return_feather()
	_check("the return feather does not work on the way back", main.field_map.area_id == "forest_heart" and int(GameState.data.inventory["item.return_feather"]) == feathers)
	for case in [["before the exam is won", {"ch01.exam_announced": true}], ["after the report", PASSED.merged({"ch01.report_done": true})]]:
		await _arrive("forest", Vector2i(24, 24), case[1])
		await _step("down")
		_check("nothing %s" % case[0], not main.runner.active)
