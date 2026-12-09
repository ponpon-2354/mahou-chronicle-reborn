extends Node
# Shop and quest board. Each screen is a DQ window held in
# main.dialogue_box, so field movement and talking stay locked while it is open.
# Buttons work by touch / click; keys and a gamepad D-pad move the focus.

const Economy = preload("res://scripts/core/economy.gd")
const Gear = preload("res://scripts/core/gear.gd")
const QuestLog = preload("res://scripts/core/quest_log.gd")
const DQWindow = preload("res://scripts/ui/dq_window.gd")
const PLACE_NAMES := {"forest": "学院の森", "cave": "訓練洞窟", "cave_b2": "訓練洞窟の地下2階", "cave_b3": "訓練洞窟の地下3階", "forest_deep": "学院の森の奥", "forest_heart": "学院の森の最奥"}

var main
var _quantity_window: Control
var _quantity_step: Callable

static func all_quests() -> Array:
	var result: Array = []
	var paths: Array = DataDB.files.keys().filter(func(p): return p.begins_with("quests/"))
	paths.sort()
	for path in paths: result.append_array(DataDB.files[path])
	return result

# ---- window helpers ----

func close() -> void:
	if main.dialogue_box: main.dialogue_box.queue_free()
	main.dialogue_box = null
	for control in main.field_controls: control.show()
	main._announce_objective() # a quest taken or reported changes what to do next (nothing shows if not)

# Returns [header box, scrolling list]. The header stays put while the list scrolls.
func _open(lines: Array, columns := 1) -> Array:
	main.hide_banners()
	for control in main.field_controls: control.hide()
	if main.dialogue_box: main.dialogue_box.queue_free()
	main.dialogue_body = null
	var panel := DQWindow.box(main.ui_layer)
	panel.anchor_left = .12; panel.anchor_right = .88; panel.anchor_top = .05; panel.anchor_bottom = .95
	main.dialogue_box = panel
	var column := VBoxContainer.new(); column.add_theme_constant_override("separation", 3); panel.add_child(column)
	for line in lines: _label(column, line)
	var scroll := ScrollContainer.new(); scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; scroll.follow_focus = true; column.add_child(scroll)
	var list := GridContainer.new(); list.columns = columns; list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("v_separation", 3); scroll.add_child(list)
	return [column, list]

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

# ---- shop ----

func show_shop(message := "いらっしゃい。") -> void:
	var list: GridContainer = _open(["店主「%s」" % message, "所持金 %dG" % GameState.data.gold])[1]
	_button(list, "買う", show_buy_list)
	_button(list, "売る", show_sell_list)
	_button(list, "やめる", close)
	_focus_first(list)

func show_buy_list(message := "どれにする？") -> void:
	var list: GridContainer = _open([message, "所持金 %dG" % GameState.data.gold])[1]
	for record in Economy.stock(DataDB.files.get("items/basics.json", [])):
		_button(list, "%s  %dG  （もちもの %d）" % [record.name, Economy.price_of(record), int(GameState.data.inventory.get(record.id, 0))], func(): _show_quantity(record, true))
	# Slice 3.46: equipment of the terms reached, bought one at a time.
	for row in Gear.stock(GameState.data):
		var have := Gear.owned(GameState.data, row.id)
		var tail := "所持済み" if have >= Gear.MAX_OWNED else "所持 %d" % have
		_button(list, "%s  %dG  %s  （%s）" % [row.name, int(row.price), Gear.effect_text(row.id), tail], _buy_gear.bind(str(row.id)), have < Gear.MAX_OWNED)
	_button(list, "もどる", show_shop.bind("ほかに用はあるかい？"))
	_focus_first(list)

func _buy_gear(id: String) -> void:
	if Gear.buy(GameState.data, id): show_buy_list("%sを 買った！（そうびは コマンドの「そうび」で）" % Gear.name_of(id))
	else: show_buy_list("お金が 足りないよ。")

func show_sell_list(message := "どれを売る？") -> void:
	var list: GridContainer = _open([message, "所持金 %dG" % GameState.data.gold])[1]
	for id in GameState.data.inventory:
		var record := DataDB.get_record(str(id))
		var owned := int(GameState.data.inventory[id])
		if owned <= 0 or Economy.sell_price(record) <= 0: continue
		_button(list, "%s  売値 %dG  （もちもの %d）" % [record.name, Economy.sell_price(record), owned], func(): _show_quantity(record, false))
	if list.get_child_count() == 0: _label(list, "売れる物がない。")
	_button(list, "もどる", show_shop.bind("ほかに用はあるかい？"))
	_focus_first(list)

func _show_quantity(record: Dictionary, buying: bool) -> void:
	var owned := int(GameState.data.inventory.get(record.id, 0))
	var limit := Economy.MAX_STACK - owned if buying else owned
	var back := show_buy_list if buying else show_sell_list
	if limit < 1:
		back.call("%sは これ以上 持てないよ。" % record.name)
		return
	var unit := Economy.price_of(record) if buying else Economy.sell_price(record)
	var parts := _open(["%s  1こ %dG  （もちもの %d）" % [record.name, unit, owned], "所持金 %dG　▲▼で 個数を かえる" % GameState.data.gold], 4)
	var info := _label(parts[0], "")
	parts[0].move_child(info, 2)
	var row: GridContainer = parts[1]
	var count := [1]
	var buttons := {}
	var refresh := func():
		var total: int = unit * count[0]
		var short: bool = buying and total > GameState.data.gold
		info.text = "%d こ　合計 %dG%s" % [count[0], total, "\nお金が 足りない！" if short else ""]
		if buttons.has("ok"): buttons.ok.disabled = short
	var step := func(amount: int):
		count[0] = clampi(count[0] + amount, 1, limit)
		refresh.call()
	_button(row, "▼", step.bind(-1))
	_button(row, "▲", step.bind(1))
	buttons.ok = _button(row, "買う" if buying else "売る", func():
		var done: bool = Economy.buy(GameState.data, record, count[0]) if buying else Economy.sell(GameState.data, record, count[0])
		if done: back.call("%sを %dこ %s！" % [record.name, count[0], "買った" if buying else "売った"]))
	_button(row, "もどる", func(): back.call())
	refresh.call()
	_quantity_window = main.dialogue_box
	_quantity_step = step
	if not buttons.ok.disabled: buttons.ok.grab_focus()
	else: _focus_first(row)

# Up / down change the quantity (left / right still move between the buttons).
func _input(event: InputEvent) -> void:
	if not is_instance_valid(_quantity_window) or main.dialogue_box != _quantity_window: return
	for pair in [["ui_up", 1], ["ui_down", -1]]:
		if event.is_action_pressed(pair[0], true):
			_quantity_step.call(pair[1])
			get_viewport().set_input_as_handled()

# ---- quest board ----

func show_quest_board(message := "") -> void:
	var quests := all_quests()
	for quest in quests: QuestLog.refresh(GameState.data, quest) # slice 4.50: stocked deliveries complete themselves
	var reported := quests.filter(func(q): return QuestLog.state_of(GameState.data, q.id) == QuestLog.REPORTED).size()
	var head := ["クエスト掲示板　（報告ずみ %d件）" % reported]
	if message != "": head.append(message)
	var list: GridContainer = _open(head)[1]
	var shown := 0
	for section in [[QuestLog.COMPLETE, "【達成・報告できる】"], ["", "【受けられる依頼】"], [QuestLog.ACTIVE, "【進行中】"]]:
		var rows := quests.filter(func(q): return QuestLog.can_accept(GameState.data, q) if section[0] == "" else QuestLog.state_of(GameState.data, q.id) == section[0])
		if rows.is_empty(): continue
		_label(list, section[1])
		for quest in rows:
			var progress := ""
			if section[0] != "":
				if str(quest.get("type", "")) == "delivery": progress = "  %d/%d" % [mini(int(GameState.data.inventory.get(str(quest.get("deliver_item", "")), 0)), int(quest.get("deliver_count", 1))), int(quest.get("deliver_count", 1))]
				elif str(quest.get("type", "")) == "gather": progress = "  %d/%d" % [mini(int(GameState.data.inventory.get(str(quest.get("gather_item", "")), 0)), int(quest.get("gather_count", 1))), int(quest.get("gather_count", 1))]
				elif str(quest.get("type", "")) == "bounty": progress = "  %d/%d" % [QuestLog.count_of(GameState.data, quest.id), int(quest.target_count)]
			_button(list, quest.name + progress, show_quest.bind(quest))
			shown += 1
	if shown == 0: _label(list, "いま受けられる依頼はない。")
	_button(list, "やめる", close)
	_focus_first(list)

func _reward_text(rewards: Dictionary) -> String:
	var parts: Array[String] = ["%dG" % int(rewards.gold), "経験値 %d" % int(rewards.exp)]
	for item in rewards.items: parts.append("%s×%d" % [DataDB.get_record(item.id).get("name", item.id), int(item.count)])
	return "、".join(parts)

func show_quest(quest: Dictionary) -> void:
	QuestLog.refresh(GameState.data, quest) # slice 4.50
	var state := QuestLog.state_of(GameState.data, quest.id)
	var status: String = {"": "未受注", QuestLog.ACTIVE: "進行中", QuestLog.COMPLETE: "達成"}.get(state, "報告ずみ")
	var parts := _open(["%s　[%s]" % [quest.name, status]], 2)
	var list: GridContainer = parts[1]
	var kind := str(quest.get("type", ""))
	var detail := ""
	if kind == "delivery":
		var item_name := str(DataDB.get_record(str(quest.get("deliver_item", ""))).get("name", quest.get("deliver_item", "")))
		detail = "納品：%s ×%d（持っている数 %d）" % [item_name, int(quest.get("deliver_count", 1)), int(GameState.data.inventory.get(str(quest.get("deliver_item", "")), 0))]
	elif kind == "gather":
		var item_name := str(DataDB.get_record(str(quest.get("gather_item", ""))).get("name", quest.get("gather_item", "")))
		detail = "採取：%s ×%d（持っている数 %d）\n場所：%s" % [item_name, int(quest.get("gather_count", 1)), int(GameState.data.inventory.get(str(quest.get("gather_item", "")), 0)), PLACE_NAMES.get(quest.location, quest.location)]
	elif kind == "survey":
		detail = "調査：%sへ行く" % PLACE_NAMES.get(str(quest.get("target_area", "")), str(quest.get("target_area", "")))
	else:
		var target := str(DataDB.get_record(quest.target_enemy).get("name", quest.target_enemy))
		detail = "討伐：%s %d体（%d/%d）\n場所：%s" % [target, int(quest.target_count), QuestLog.count_of(GameState.data, quest.id), int(quest.target_count), PLACE_NAMES.get(quest.location, quest.location)]
	_label(parts[0], "%s\n%s\n依頼人：%s\n報酬：%s" % [quest.description, detail, str(quest.get("giver", "")), _reward_text(quest.rewards)])
	parts[0].move_child(parts[0].get_child(parts[0].get_child_count() - 1), 1)
	if state == "":
		_button(list, "受注する", func():
			if QuestLog.accept(GameState.data, quest): show_quest_board("「%s」を 受けた！" % quest.name))
	elif state == QuestLog.COMPLETE:
		_button(list, "報告する", func(): _report(quest))
	_button(list, "もどる", func(): show_quest_board())
	_focus_first(list)

func _report(quest: Dictionary) -> void:
	if not QuestLog.report(GameState.data, quest):
		show_quest_board("報告できなかった。集めた素材が足りないようだ")
		return
	var reports: Array = GameState.grant_exp(int(quest.rewards.exp))
	main.show_level_ups(reports, show_quest_board.bind("報酬を 受け取った！ %s" % _reward_text(quest.rewards)))
