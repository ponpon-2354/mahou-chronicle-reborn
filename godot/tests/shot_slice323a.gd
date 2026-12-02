extends "res://tests/shot_slice321.gd"
# Slice 3.23a on screen: the spell menu with eight spells, who can be picked for each kind of target, the lines
# and effects of the new spells, and the whole-party heal on the field.
#   DISPLAY=:98 godot --path godot res://tests/shot_slice323a.tscn -- --shots=/some/existing/dir

const HERO := ["spell.fire_1", "spell.aqua", "spell.wind_bird", "spell.shield", "spell.soften", "spell.mana_share", "spell.foresight", "spell.heal"]
const BEN := ["spell.fire_1", "spell.heal", "spell.boost", "spell.protect", "spell.heal_circle", "spell.multi_boost"]
const CHLOE := ["spell.fire_1", "spell.ice_needle", "spell.slow", "spell.power_down", "spell.armor_break", "spell.thunder"]
const OTHER := ["spell.mirage", "spell.boost", "spell.thunder"]

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	await _start("cave", Vector2i(3, 26), {"ch01.tour_done": true, "ch01.lesson_done": true, "ch01.practical_briefed": true, "ch01.lesson2_done": true, "ch01.cave_entered": true}, 2, 3, "none")
	GameState.grant_exp(20 + 40 + 60 + 80)
	GameState.heal_party()
	for i in 3: GameState.data.party[i].spells = [HERO, BEN, CHLOE][i].duplicate()
	main._start_battle(["enemy.exam_construct"], {})
	await _wait(0.5)
	main.battle_core.enemies[0].hp = 150
	# This checks the spells, not the golem: it hits as lightly and as seldom as before slice 3.39, so that nobody at
	# 10 HP falls and its lines do not cover the cast being checked.
	main.battle_core.enemies[0].merge({"attack": 11, "attack_max": 11, "group_attack": {}, "even_round_actions": 1}, true)
	await _menus()
	await _targets()
	await _casts()
	await _field()
	print("Slice 3.23a shots done: ", failures, " failure(s)")
	get_tree().quit(failures)

# Gives the turn to a member (the enemy never moves by itself here) and opens the spell list.
func _turn(i: int) -> void:
	main.battle_round_events.clear(); main.battle_held_hp.clear(); main.battle_impact = Callable()
	main.battle_actor_cursor = i
	main.battle_turn_actor = str(GameState.data.party[i].id)
	main._show_battle_commands()
	main._show_spell_menu()

func _buttons() -> Array:
	return main.mode_layer.find_children("*", "Button", true, false)

func _menu_fits(label: String, count: int) -> void:
	await _wait(0.3)
	var buttons := _buttons()
	var scroll: ScrollContainer = main.mode_layer.find_children("*", "ScrollContainer", true, false)[0]
	var area := scroll.get_global_rect().grow(0.5)
	var inside := buttons.all(func(b): return area.encloses(b.get_global_rect()))
	var whole := buttons.all(func(b): return b.get_theme_font("font").get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x <= b.size.x - 14.0)
	var panel: Control = scroll.get_parent()
	_check("%s: %d spells and もどる in sight without scrolling, names uncut, window on screen (%s)" % [label, count, panel.get_global_rect()], buttons.size() == count + 1 and inside and whole and panel.get_global_rect().end.y <= 270.0)

func _menus() -> void:
	var names := ["hero", "ben", "chloe"]
	for i in 3:
		_turn(i)
		await _menu_fits(names[i], [HERO, BEN, CHLOE][i].size())
		await _shot("menu_%s" % names[i])
	GameState.data.party[0].spells = OTHER + HERO.slice(3, 8)
	main.battle_core.party[0].spells = GameState.data.party[0].spells
	_turn(0)
	await _menu_fits("hero, other eight", 8)
	await _shot("menu_hero_other")
	main.battle_core.party[0].spells = HERO.duplicate()
	main._show_battle_commands()
	await _wait(0.2)
	var panel: Control = main.mode_layer.find_children("*", "ScrollContainer", true, false)[0].get_parent()
	_check("the command window keeps its old size", panel.get_global_rect() == main.BATTLE_COMMAND_RECT)

func _press(text: String) -> void:
	var button := _button(main.mode_layer, text)
	_check("button %s is there and enabled" % text, button != null and not button.disabled)
	if button != null: button.pressed.emit()

func _texts() -> Array:
	return _buttons().map(func(b): return b.text)

func _targets() -> void:
	var all: Array = main.battle_core.party.map(func(p): return str(p.name))
	for c in [[1, "ヒール MP4", all], [1, "ブースト MP4", all], [0, "シールド MP4", all], [0, "マナシェア MP8", all.slice(1)]]:
		_turn(c[0]); _press(c[1])
		await _wait(0.2)
		_check("%s asks for an ally: %s (got %s)" % [c[1], str(c[2]), str(_texts())], _texts() == c[2])
		if c[1].begins_with("マナ"): await _shot("target_mana_share")
	# With one foe there is nothing to pick: a spell on the foe goes straight to it.
	_turn(2); _press("レジストダウン MP4")
	_check("a debuff goes straight to the only foe", main.battle_round_events.size() > 0 and main.battle_round_events[0].type == "debuff" and main.battle_round_events[0].target_id == "enemy.exam_construct")
	await _wait(0.25)
	_check("resist down on the golem shows whole: '%s'" % main.battle_message_label.text, _log_fits())
	await _shot("cast_resist_down")
	await _wait(1.5)
	main.battle_core.party[2].hp = 0
	_turn(0)
	_check("mana share stays usable with one companion standing", not _button(main.mode_layer, "マナシェア MP8").disabled)
	main.battle_core.party[1].hp = 0
	_turn(0)
	await _wait(0.2)
	_check("mana share is disabled with no companion standing (only the caster left)", _button(main.mode_layer, "マナシェア MP8").disabled)
	for p in main.battle_core.party: p.hp = p.max_hp

func _log_fits() -> bool:
	var label: Label = main.battle_message_label
	return label.get_visible_line_count() >= label.get_line_count() and label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x <= label.size.x

func _casts() -> void:
	for p in main.battle_core.party: p.mp = p.max_mp; p.hp = 10
	var cases := [
		# [caster, button, ally to pick, event type, events, text in the log]
		[0, "シールド MP4", 1, "buff", 1, "しゅびりょくと まほうぼうぎょが あがった"],
		[0, "ヘイスト MP5", -1, "buff", 1, "みんなの すばやさと しゅびりょくが あがった"],
		[1, "マルチ・シールド MP6", -1, "buff", 1, "みんなの しゅびりょくが あがった"],
		[1, "マルチ・シールド MP6", -1, "buff", 1, "しかし これいじょうは かわらない"],
		[1, "ブースト MP4", 0, "buff", 1, "まりょくが あがった"],
		[1, "マルチ・ブースト MP4", -1, "buff", 1, "みんなの まりょくが あがった"],
		[0, "ウィーク MP4", -1, "debuff", 1, "しゅびりょくが さがった"],
		[2, "レジストダウン MP4", -1, "debuff", 1, "しかし これいじょうは かわらない"],
		[2, "スロウ MP3", -1, "debuff", 1, "すばやさが さがった"],
		[2, "ダウン MP5", -1, "debuff", 1, "こうげきりょくが さがった"],
		[1, "ヒールサークル MP9", -1, "heal", 3, "かいふくした"],
		[0, "マナシェア MP8", 2, "restore_mp", 1, "MPを かいふくした"]]
	var index := 0
	for c in cases:
		index += 1
		_turn(c[0]); _press(c[1])
		if c[2] >= 0:
			await _wait(0.15)
			_press(str(main.battle_core.party[c[2]].name))
		var events: Array = main.battle_round_events.duplicate()
		await _wait(0.6 if c[3] == "restore_mp" else 0.3) # shared MP is told when its lights arrive (slice 3.29)
		_check("%s: %d %s event(s), log '%s'" % [c[1], c[4], c[3], main.battle_message_label.text], events.size() == c[4] and events.all(func(e): return e.type == c[3]) and main.battle_message_label.text.contains(c[5]))
		_check("%s: the whole line shows in the log" % c[1], _log_fits())
		await _shot("cast_%02d" % index)
		await _wait(1.2 * c[4])
	for c in [[2, "アイス MP3", "iceball"], [0, "ウィンド MP3", "windblade"], [0, "ファイア MP3", "fireball"], [2, "サンダー MP5", "thunder"]]:
		_turn(c[0]); _press(c[1])
		await _wait(0.3)
		var fx: Array = main.battle_stage.get_children().filter(func(n): return n.get_script() == main.SpellFx)
		_check("%s flies as %s" % [c[1], c[2]], fx.any(func(n): return n.kind == c[2]))
		await _shot("fly_%s" % c[2])
		await _wait(0.3)
		await _shot("hit_%s" % c[2])
		await _wait(1.2)

func _field() -> void:
	main.battle_core = null
	main._clear(); main._setup_field_map("out_front", Vector2i(20, 20))
	await _wait(0.4)
	var ben: Dictionary = GameState.data.party[1]
	ben.mp = 30
	for p in GameState.data.party: p.hp = 1
	main.field_command.show_spells(1)
	await _wait(0.3)
	await _shot("field_spells")
	var circle := _button(main.dialogue_box, "ヒールサークル MP9")
	_check("field: heal circle can be chosen", circle != null and not circle.disabled)
	_check("field: protect is battle only", _button(main.dialogue_box, "マルチ・シールド MP6（戦闘中のみ）") != null)
	circle.pressed.emit()
	await _wait(0.3)
	await _shot("field_circle_target")
	var everyone := _button(main.dialogue_box, "味方全員")
	_check("field: one button for the whole party", everyone != null)
	everyone.pressed.emit()
	await _wait(0.4)
	await _shot("field_circle_done")
	var gains: Array = GameState.data.party.map(func(p): return int(p.hp) - 1)
	_check("field: heal circle gives each member 12..18 (got %s) for 9 MP" % str(gains), gains.all(func(g): return g >= 12 and g <= 18) and int(ben.mp) == 21)
	_close_dialogs()
	for p in GameState.data.party: p.hp = p.max_hp
	main.field_command._cast(1, "spell.heal_circle", -1)
	_check("field: nothing is spent when everyone is full", int(ben.mp) == 21)
	_close_dialogs()
	main.field_command.close()

func _close_dialogs() -> void:
	for node in main.system_layer.get_children():
		if node is AcceptDialog: node.free()
