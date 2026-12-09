extends Node
# Field command window (top-left entry, and ESC): じゅもん / どうぐ / つよさ / そうび,
# plus save and title. It is a DQ window held in main.dialogue_box, so the field stays
# where it is underneath, and movement and talking stay locked while it is open.

const ForestLayout = preload("res://scripts/modes/forest_layout.gd")
const Campus = preload("res://scripts/core/campus.gd")
const Battle = preload("res://scripts/core/battle_core.gd")
const State = preload("res://scripts/core/game_state.gd")
const FreePeriod = preload("res://scripts/core/free_period.gd")
const Electives = preload("res://scripts/core/electives.gd")
const Gear = preload("res://scripts/core/gear.gd")
const CampusMap = preload("res://scripts/ui/campus_map.gd")
const DQWindow = preload("res://scripts/ui/dq_window.gd")
var main
var _panel: Control

# Spells usable on the field: healing, for one ally or for the whole party.
static func field_usable(record: Dictionary) -> bool:
	return str(record.get("element", "")) == "heal" and str(record.get("target", "")) in ["ally", "all_allies"]

func is_open() -> bool:
	return is_instance_valid(_panel) and main.dialogue_box == _panel

func close() -> void:
	if main.dialogue_box: main.dialogue_box.queue_free()
	main.dialogue_box = null
	_panel = null
	for control in main.field_controls: control.show()

# ---- window helpers ----

# Returns the scrolling list. `lines` stay above it; the list holds the buttons.
func _open(lines: Array, columns := 2) -> GridContainer:
	for control in main.field_controls: control.hide()
	if main.dialogue_box: main.dialogue_box.queue_free()
	main.dialogue_body = null
	main.hide_banners()
	var panel := DQWindow.box(main.ui_layer)
	panel.anchor_left = .06; panel.anchor_right = .94; panel.anchor_top = .04; panel.anchor_bottom = .96
	main.dialogue_box = panel; _panel = panel
	var column := VBoxContainer.new(); column.add_theme_constant_override("separation", 3); panel.add_child(column)
	for line in lines: _label(column, line)
	var scroll := ScrollContainer.new(); scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; scroll.follow_focus = true; column.add_child(scroll)
	var list := GridContainer.new(); list.columns = columns; list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("v_separation", 3); scroll.add_child(list)
	return list

func _label(parent: Node, text: String) -> Label:
	var label := Label.new(); label.text = text; label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL; label.add_theme_font_size_override("font_size", 12)
	parent.add_child(label)
	return label

func _button(parent: Node, text: String, cb: Callable, enabled := true) -> Button:
	var button := Button.new(); button.text = text; button.disabled = not enabled
	button.custom_minimum_size = Vector2(60, 26); button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 12); DQWindow.apply(button); button.pressed.connect(cb)
	parent.add_child(button)
	return button

func _focus_first(node: Node) -> bool:
	if node is Button and not node.disabled:
		node.grab_focus()
		return true
	return node.get_children().any(_focus_first)

func _joined_indices() -> Array[int]:
	var result: Array[int] = []
	for i in GameState.data.party.size():
		if GameState.data.is_present(i): result.append(i)
	return result

# ---- top level ----

func show_root() -> void:
	var lines := ["所持金 %dG　　現在地：%s" % [GameState.data.gold, Campus.area_name(_area())], "目的：%s" % objective().text]
	var free := FreePeriod.active(GameState.data.flags)
	if free: lines.append(FreePeriod.summary(GameState.data.flags, GameState.data.quests))
	var list := _open(lines)
	_button(list, "地図", show_map)
	if free: _button(list, "目的", show_goals)
	_button(list, "じゅもん", show_casters)
	_button(list, "どうぐ", show_items)
	_button(list, "つよさ", show_status)
	_button(list, "そうび", show_equipment)
	_button(list, "セーブ", show_save_slots)
	_button(list, "タイトルへ", main.show_title)
	_button(list, "戻る", close)
	_focus_first(list)

# ---- 目的 ----

# The free period in full: the four goals, the companions who are waiting, and what each classroom offers now, so
# that nobody has to walk round all the rooms to choose.
func show_goals() -> void:
	var flags: Dictionary = GameState.data.flags
	var list := _open([], 1)
	for line in FreePeriod.goal_lines(flags, GameState.data.quests, GameState.data.party): _label(list, _named(line))
	var open := FreePeriod.waiting(flags)
	if not open.is_empty():
		_label(list, "【待っている仲間】")
		for event in open: _label(list, "・" + _named(DataDB.text("elective.notice." + str(event[0]))))
	var left := Electives.LIMIT - Electives.count(flags)
	_label(list, "【選択授業】%s" % ("あと%dつ選べる" % left if left > 0 else "%dつ受講した（受付終了）" % Electives.LIMIT))
	var known: Array = GameState.data.party[0].spells
	for field in Electives.FIELDS:
		var taken: Array = Electives.SPELLS.keys().filter(func(id): return Electives.SPELLS[id][0] == field and flags.get(Electives.flag_of(id), false))
		var offered: Array = Electives.available(field, flags, known) if left > 0 else []
		var text := Campus.area_name(str(Electives.FIELDS[field][0]))
		if not taken.is_empty(): text += "\n　【受講済】%s" % "、".join(taken.map(func(id): return str(DataDB.get_record(id).name)))
		for id in offered:
			var spell := DataDB.get_record(id)
			text += "\n　%s MP%d：%s" % [spell.name, int(spell.mp_cost), DataDB.text(str(spell.description_key))]
		if left > 0 and offered.is_empty(): text += "\n　いま受けられる授業はない"
		_label(list, text)
	# Back stays under the list, in sight however far it is scrolled. Up and down scroll the list from it.
	var scroll: ScrollContainer = list.get_parent()
	var back := _button(scroll.get_parent(), "もどる", show_root)
	back.gui_input.connect(func(event: InputEvent):
		for pair in [["ui_up", -40], ["ui_down", 40]]:
			if event.is_action_pressed(pair[0], true):
				scroll.scroll_vertical += int(pair[1])
				back.accept_event())
	back.grab_focus()

func _named(text: String) -> String:
	for i in GameState.data.party.size(): text = text.replace("{m%d}" % i, str(GameState.data.party[i].name))
	return text

# ---- 地図 ----

func _area() -> String:
	return main.field_map.area_id if is_instance_valid(main.field_map) else ""

func objective() -> Dictionary:
	return Campus.objective(GameState.data.flags, int(GameState.data.day), GameState.data.quests, GameState.data.party)

# page -1 opens the most detailed page that shows the player.
func show_map(page := -1) -> void:
	var here := _area()
	var goal := objective()
	if page < 0:
		page = 0
		for i in [1, 2, 3]:
			# 別館ほか also draws the main building and dorms 2-6 as single blocks: the campus page says more there
			if i == 2 and (here.begins_with("d") or CampusMap.box_of(Campus.boxes(1), here) >= 0): continue
			if CampusMap.box_of(Campus.boxes(i), here) >= 0 and not here.begins_with("out_"): page = i
	for control in main.field_controls: control.hide()
	if main.dialogue_box: main.dialogue_box.queue_free()
	main.dialogue_body = null
	main.hide_banners()
	var panel := DQWindow.box(main.ui_layer)
	panel.anchor_left = .04; panel.anchor_right = .96; panel.anchor_top = .01; panel.anchor_bottom = .99
	main.dialogue_box = panel; _panel = panel
	var column := VBoxContainer.new(); column.add_theme_constant_override("separation", 2); panel.add_child(column)
	_label(column, "目的：%s" % goal.text)
	if FreePeriod.active(GameState.data.flags): _label(column, FreePeriod.summary(GameState.data.flags, GameState.data.quests)).add_theme_font_size_override("font_size", 10)
	# inside the forest the way to the goal leads on to the golem, not back to the entrance area (slice 3.40)
	var aim := "forest_heart" if str(goal.area) == "forest" and ForestLayout.is_forest(here) else str(goal.area)
	var table: Dictionary = main.field_map._table if is_instance_valid(main.field_map) else {}
	# Slice 3.59b1: on the way home after the crash the goal is the far end of the pass, through the stream.
	if GameState.data.flags.get("ch01.bond_crashed", false) and not GameState.data.flags.get("ch01.bond_done", false) and ForestLayout.is_forest(here) and not table.is_empty():
		aim = "forest_pass"
		table = table.duplicate(true)
	var route: Array = Campus.route(table, here, aim) if not table.is_empty() else []
	var where := "現在地：%s" % Campus.area_name(here)
	if route.size() > 1: where += "　→ 次は「%s」へ" % Campus.area_name(str(route[1]))
	elif aim == here: where += "（目的地）"
	_label(column, where).add_theme_font_size_override("font_size", 10)
	var view := CampusMap.new(); view.name = "CampusMap"; view.page = page; view.here = here; view.target = str(goal.area)
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL; column.add_child(view)
	var row := HBoxContainer.new(); column.add_child(row)
	for i in range(Campus.PAGES.size()):
		_button(row, Campus.PAGES[i], show_map.bind(i), i != page).custom_minimum_size = Vector2(56, 24)
	_button(row, "もどる", show_root).custom_minimum_size = Vector2(56, 24)
	row.get_child(row.get_child_count() - 1).grab_focus()

# ---- じゅもん ----

func show_casters() -> void:
	var list := _open(["じゅもん", "だれの呪文？"])
	for index in _joined_indices():
		var p = GameState.data.party[index]
		_button(list, "%s  HP %d/%d  MP %d/%d" % [p.name, p.hp, p.max_hp, p.mp, p.max_mp], show_spells.bind(index), int(p.hp) > 0)
	_button(list, "もどる", show_root)
	_focus_first(list)

func show_spells(caster: int) -> void:
	var p = GameState.data.party[caster]
	var header := ["%sのじゅもん" % p.name, "MP %d/%d" % [p.mp, p.max_mp], "フィールドで使えるのは回復呪文だけです"]
	if p.spells.is_empty(): header.append("まだ呪文を覚えていません")
	var list := _open(header)
	# Slice 419: same lineage order as the battle menu （ヒール→ハイヒール→マルチ・ヒール).
	var ordered: Array = p.spells.duplicate()
	ordered.sort_custom(func(a, b): return BattleCore.spell_order_index(str(a)) < BattleCore.spell_order_index(str(b)))
	for sid in ordered:
		var record := DataDB.get_record(str(sid))
		if record.is_empty(): continue
		var cost := Gear.mp_cost(p, int(record.get("mp_cost", 0)))
		var usable := field_usable(record)
		var text := "%s MP%d" % [str(record.get("name", sid)), cost]
		if not usable: text += "（戦闘中のみ）"
		elif int(p.mp) < cost: text += "（MP不足）"
		_button(list, text, show_targets.bind(caster, str(sid)), usable and int(p.mp) >= cost)
	_button(list, "もどる", show_casters)
	_focus_first(list)

func show_targets(caster: int, spell_id: String) -> void:
	var record := DataDB.get_record(spell_id)
	var everyone := str(record.get("target", "")) == "all_allies"
	var list := _open(["だれに使う？", "%s  MP%d" % [str(record.get("name", spell_id)), Gear.mp_cost(GameState.data.party[caster], int(record.get("mp_cost", 0)))]], 1 if everyone else 2)
	if everyone: _button(list, "味方全員", _cast.bind(caster, spell_id, -1))
	for index in _joined_indices():
		var t = GameState.data.party[index]
		if int(t.hp) <= 0: continue
		var text := "%s  HP %d/%d" % [t.name, t.hp, t.max_hp]
		if everyone: _label(list, text)
		else: _button(list, text, _cast.bind(caster, spell_id, index))
	_button(list, "もどる", show_spells.bind(caster))
	_focus_first(list)

# target -1: the whole party (those still standing).
func _cast(caster: int, spell_id: String, target: int) -> void:
	var record := DataDB.get_record(spell_id)
	var c = GameState.data.party[caster]
	var cost := Gear.mp_cost(c, int(record.get("mp_cost", 0)))
	if int(c.mp) < cost:
		main._toast("MPが足りません"); show_spells(caster); return
	var targets: Array = []
	for index in _joined_indices():
		var t = GameState.data.party[index]
		if (target < 0 or index == target) and int(t.hp) > 0 and int(t.hp) < int(t.max_hp): targets.append(t)
	if targets.is_empty():
		main._toast("全員のHPは満タンです" if target < 0 else "%sのHPは満タンです" % GameState.data.party[target].name)
		show_targets(caster, spell_id); return
	# Same rule as battle: the same roll (one for each target), capped at the missing HP.
	var roller := RandomNumberGenerator.new(); roller.randomize()
	c.mp = int(c.mp) - cost
	var lines: Array[String] = ["%sは%sを唱えた！" % [c.name, str(record.get("name", spell_id))]]
	for t in targets:
		var amount := mini(Battle.heal_roll(record, int(Battle.stat_of(c, "magic")), roller), int(t.max_hp) - int(t.hp))
		t.hp = int(t.hp) + amount
		lines.append("%sのHPが%d回復した" % [t.name, amount])
	main._toast("\n".join(lines))
	show_spells(caster)

# ---- どうぐ ----

func show_items() -> void:
	var entries: Array = []
	for id in GameState.data.inventory:
		var count := int(GameState.data.inventory[id])
		if count > 0: entries.append([str(id), count])
	var list := _open(["もちもの"] if not entries.is_empty() else ["もちもの", "もちものはありません"])
	for entry in entries:
		_button(list, "%s ×%d" % [str(DataDB.get_record(entry[0]).get("name", entry[0])), entry[1]], _use_item.bind(entry[0]))
	_button(list, "もどる", show_root)
	_focus_first(list)

func _use_item(id: String) -> void:
	var inventory: Dictionary = GameState.data.inventory
	if int(inventory.get(id, 0)) < 1:
		main._toast("持っていません"); show_items(); return
	if str(DataDB.get_record(id).get("kind", "")) != "consumable":
		main._toast("これは使うものではありません"); return # quest materials (slice 467) are only for handing over
	if id == "item.return_feather":
		_use_return_feather(); return
	if id == "item.antidote_herb":
		var any_poisoned := false
		for p in GameState.data.party:
			if bool(p.get("poisoned", false)): any_poisoned = true
		if not any_poisoned:
			main._toast("毒状態の仲間はいません"); return
		for p in GameState.data.party: p["poisoned"] = false
		inventory[id] = int(inventory[id]) - 1
		main._toast("毒を消しました"); show_items(); return
	show_item_targets(id)

# Slice 443: like battle, one living member is chosen; the fallen are not revived here.
func show_item_targets(id: String) -> void:
	var list := _open(["だれに使う？", str(DataDB.get_record(id).get("name", id))], 2)
	for index in _joined_indices():
		var t = GameState.data.party[index]
		if int(t.hp) <= 0: continue
		_button(list, "%s  HP %d/%d  MP %d/%d" % [t.name, t.hp, t.max_hp, t.mp, t.max_mp], _apply_item.bind(id, index))
	_button(list, "もどる", show_items)
	_focus_first(list)

func _apply_item(id: String, index: int) -> void:
	var inventory: Dictionary = GameState.data.inventory
	if int(inventory.get(id, 0)) < 1:
		main._toast("持っていません"); show_items(); return
	var effect: Dictionary = DataDB.get_record(id).get("effect", {})
	var t = GameState.data.party[index]
	# Review r4: a full member still ate the item. Spells already refuse at full;
	# items now refuse the same way and stay in the bag.
	if id == "item.herb" and int(t.hp) >= int(t.max_hp):
		main._toast("HPは まんたんです"); show_item_targets(id); return
	if id != "item.herb" and int(t.mp) >= int(t.max_mp):
		main._toast("MPは まんたんです"); show_item_targets(id); return
	inventory[id] = int(inventory[id]) - 1
	if id == "item.herb": t.hp = mini(int(t.max_hp), int(t.hp) + int(effect.get("heal_hp", 0)))
	else: t.mp = mini(int(t.max_mp), int(t.mp) + int(effect.get("heal_mp", 0)))
	main._toast("使用しました"); show_items()

func _use_return_feather() -> void:
	var area: String = main.field_map.area_id if is_instance_valid(main.field_map) else ""
	if not ForestLayout.is_forest(area):
		main._toast("森の中でだけ使えます"); return
	if GameState.data.flags.get("ch01.bond_crashed", false) and not GameState.data.flags.get("ch01.bond_done", false): # slice 3.59a: the way home is walked
		main._toast("羽が 反応しない……。歩いて戻ろう。"); return
	if main._rescue_due(): # slice 3.41: the way back from the golem is walked
		main._toast("羽が 反応しない……。歩いて戻ろう。"); return
	GameState.data.inventory["item.return_feather"] = int(GameState.data.inventory["item.return_feather"]) - 1
	close()
	main._clear(); main._setup_field_map("out_front", Vector2i(20, 20)); GameState.data.location = "school"
	main._toast("学院に戻りました")

# ---- つよさ ----

func show_status() -> void:
	var list := _open(["つよさ"], 1)
	for index in _joined_indices():
		var p = GameState.data.party[index]
		_label(list, "%s  Lv%d  EXP %d" % [p.name, p.level, p.exp])
		_label(list, "HP %d/%d  MP %d/%d" % [p.hp, p.max_hp, p.mp, p.max_mp])
		# with the equipment (slice 3.46), as the battle counts them
		_label(list, "攻撃 %d  防御 %d  魔法防御 %d  素早さ %d" % [int(p.get("attack", 0)), int(Battle.stat_of(p, "defense")), int(Battle.stat_of(p, "mdef")), int(p.get("speed", 0))])
		_label(list, "魔力 %d" % int(Battle.stat_of(p, "magic")))
		var names: Array[String] = []
		for sid in p.spells:
			var record := DataDB.get_record(str(sid))
			if not record.is_empty(): names.append(str(record.name))
		_label(list, "魔法: %s" % ("・".join(names) if not names.is_empty() else "なし"))
	_button(list, "もどる", show_root)
	_focus_first(list)

# ---- そうび ----

func show_equipment() -> void:
	var list := _open(["そうび"], 1)
	for index in _joined_indices():
		var p = GameState.data.party[index]
		_button(list, "%sの そうびを かえる" % p.name, show_slots.bind(index))
		for slot in Gear.SLOTS: _label(list, "  %s：%s" % [Gear.SLOT_NAMES[slot], Gear.name_of(Gear.worn(p, slot))])
	_button(list, "もどる", show_root)
	_focus_first(list)

func show_slots(index: int) -> void:
	var p = GameState.data.party[index]
	var list := _open(["%sの そうび" % p.name, "魔力 %d　防御 %d　魔法防御 %d" % [int(Battle.stat_of(p, "magic")), int(Battle.stat_of(p, "defense")), int(Battle.stat_of(p, "mdef"))]], 1)
	for slot in Gear.SLOTS:
		_button(list, "%s：%s" % [Gear.SLOT_NAMES[slot], Gear.name_of(Gear.worn(p, slot))], show_gear.bind(index, slot))
	_button(list, "もどる", show_equipment)
	_focus_first(list)

# What can go into one slot: the pieces nobody else wears.
func show_gear(index: int, slot: String) -> void:
	var p = GameState.data.party[index]
	var now := Gear.worn(p, slot)
	var list := _open(["%sの %s　（いま：%s）" % [p.name, Gear.SLOT_NAMES[slot], Gear.name_of(now)]], 1)
	for id in Gear.choices(GameState.data, index, slot):
		var text := "はずす" if id == "" else "%s　%s" % [Gear.name_of(id), Gear.effect_text(id)]
		if id == now: text = "● " + ("なし" if id == "" else text)
		_button(list, text, func():
			Gear.equip(GameState.data, index, slot, id)
			show_slots(index))
	_button(list, "もどる", show_slots.bind(index))
	_focus_first(list)

# ---- セーブ ----

func show_save_slots() -> void:
	var list := _open(["セーブ"], 1)
	for i in 10:
		_button(list, SaveManager.slot_text("save_manual_%d" % (i + 1), "スロット%d" % (i + 1)), _save.bind("save_manual_%d" % (i + 1)))
	_button(list, "もどる", show_root)
	_focus_first(list)

func _save(slot: String) -> void:
	# Saving over an existing record asks first (review r2 #3).
	if not SaveManager.summary(slot).get("empty", true):
		var list := _open(["そのスロットには記録があります。", "上書きしても よろしいですか？"], 1)
		_button(list, "はい、上書きする", _do_save.bind(slot))
		_button(list, "やめる", show_save_slots)
		_focus_first(list)
		return
	_do_save(slot)

func _do_save(slot: String) -> void:
	var ok: bool = SaveManager.save_slot(slot)
	main._toast("保存しました" if ok else "保存できませんでした")
	if ok: show_save_slots()  # 一覧の表示を保存直後の状態に更新する
