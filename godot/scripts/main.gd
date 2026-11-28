extends Control
const Runner = preload("res://scripts/core/event_runner.gd")
const Battle = preload("res://scripts/core/battle_core.gd")
const DQWindow = preload("res://scripts/ui/dq_window.gd")
const BUILD_ID = "slice32-castle-20261128"
var root_box: VBoxContainer
var mode_layer: Control
var ui_layer: Control
var system_layer: Control
var runner: Node
var dialogue_box: PanelContainer
var dialogue_body: Label
var dialogue_full_text := ""
var dialogue_visible_chars := 0.0
var battle_core
var battle_names: Array[String] = []
var battle_win := false
var battle_flee_allowed := false
var battle_actor_cursor := 0
var forest_steps := 0
var color_pick := 0
var route_test := false
var route_failures := 0
var field_controls: Array[Control] = []
var field_transitioning := false
var field_map
var battle_actions: Array = []
var battle_menu: String = ""
var battle_log: Array = []
var battle_event_index := 0
var battle_event_timer := 0.0
var battle_anim_clock := 0.0
var battle_party_nodes: Array = []
var battle_enemy_nodes: Array = []
var battle_status_labels: Array = []
var battle_hp_bars: Array = []
var battle_mp_bars: Array = []
var battle_message_label: Label
var battle_actor_id := ""
var battle_pending_command: Dictionary = {}
var battle_round_events: Array = []
func _ready() -> void:
	var jp_font = load("res://fonts/DotGothic16-Regular.ttf")
	if jp_font != null:
		ThemeDB.fallback_font = jp_font
		ThemeDB.fallback_font_size = 16
		theme = load("res://fonts/theme.tres")
	mode_layer=$ModeLayer; ui_layer=$UILayer; system_layer=$SystemLayer
	SceneRouter.mode_requested.connect(_on_mode); runner=Runner.new(); add_child(runner); runner.say.connect(_show_say); runner.choice_requested.connect(_show_choice); runner.battle_requested.connect(_start_battle)
	AudioManager.play_bgm(); show_title()
	route_test=OS.get_cmdline_user_args().has("--route-test")
	if route_test: call_deferred("_run_route_test")
func _clear() -> void:
	field_controls.clear()
	for c in mode_layer.get_children(): c.queue_free()
	for c in system_layer.get_children(): c.queue_free()
	var scroll=ScrollContainer.new(); scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED; mode_layer.add_child(scroll)
	root_box=VBoxContainer.new(); root_box.size_flags_horizontal=Control.SIZE_EXPAND_FILL; root_box.size_flags_vertical=Control.SIZE_EXPAND_FILL; root_box.add_theme_constant_override("separation",5); root_box.alignment=BoxContainer.ALIGNMENT_CENTER; scroll.add_child(root_box)
func _setup_field_map(area: Variant, spawn: Vector2i = Vector2i(-1,-1)) -> void:
	field_controls.clear()
	var MapScript=load("res://scripts/modes/field_map.gd"); field_map=MapScript.new(); field_map.z_index=-1; field_map.setup(area,spawn); field_map.interacted.connect(_on_field_interaction); field_map.encounter.connect(_on_field_encounter); field_map.transition_requested.connect(_on_field_transition); mode_layer.add_child(field_map)
	for spec in [["上","up",Vector2(42,168)],["左","left",Vector2(8,202)],["右","right",Vector2(76,202)],["下","down",Vector2(42,236)]]:
		var b=Button.new(); b.text=spec[0]; b.position=spec[2]; b.size=Vector2(40,30); DQWindow.apply(b); b.pressed.connect(func(): if is_instance_valid(field_map): field_map.move_dir(spec[1])); system_layer.add_child(b); field_controls.append(b)
	var a=Button.new(); a.text="話す"; a.position=Vector2(414,218); a.size=Vector2(54,42); DQWindow.apply(a); a.pressed.connect(func(): if is_instance_valid(field_map): field_map.interact()); system_layer.add_child(a); field_controls.append(a)

func _on_field_transition(area: String, spawn: Vector2i) -> void:
	if field_transitioning: return
	field_transitioning=true
	for control in field_controls: control.hide()
	var curtain=ColorRect.new(); curtain.color=Color.BLACK; curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); curtain.modulate.a=0; ui_layer.add_child(curtain)
	var fade=create_tween(); fade.tween_property(curtain,"modulate:a",1.0,0.25); await fade.finished
	field_map.setup(area,spawn)
	GameState.data.location="forest" if area=="forest" else "school"
	var in_tween=create_tween(); in_tween.tween_property(curtain,"modulate:a",0.0,0.25); await in_tween.finished
	curtain.queue_free(); field_map.complete_transition(); field_transitioning=false
	for control in field_controls: control.show()

func _on_field_interaction(kind: String, id: String) -> void:
	match kind:
		"classroom":
			if GameState.data.flags.get("ch01.forest.boss_cleared",false): runner.run("exam")
			elif GameState.data.flags.get("ch01.fire_learned",false): _say_once("エレナ","ファイアの練習を続けよう。")
			else:
				for p in GameState.data.party:
					if not p.spells.has("spell.fire_1"): p.spells.append("spell.fire_1")
				runner.run("lesson")
		"dorm": _show_dorm_choice()
		"exit": _on_field_transition(id,Vector2i(24,34) if id=="forest" else Vector2i(18,17))
		"chest": _say_once("","（からっぽ）")
		"npc" when id=="sealed_door": _say_once("","扉は封印されている。")
		"boss":
			if not GameState.data.flags.get("ch01.fire_learned",false): _say_once("","先に教室で授業を受けよう。")
			elif not GameState.data.flags.get("ch01.forest.boss_cleared",false): runner.run("boss")
		"board","lab": _say_once("","準備中です。")
		"shop": _say_once("店主","いらっしゃい。")
		"npc":
			var names={"headmaster":"校長","elena":"エレナ","student_m":"生徒","student_f":"生徒"}
			if id=="elena" and GameState.data.flags.get("ch01.forest.boss_cleared",false): runner.run("exam")
			else: _say_once(names.get(id,"生徒"),DataDB.text("npc.student") if id.begins_with("student") else "よく来たね。")

func _on_field_encounter() -> void:
	var list=DataDB.files.get("maps/encounters.json",{}).get("forest",[])
	if not list.is_empty(): _start_battle([list.pick_random()],{})

func _show_dorm_choice() -> void:
	for control in field_controls: control.hide()
	if dialogue_box: dialogue_box.queue_free()
	dialogue_box=DQWindow.box(ui_layer); dialogue_box.anchor_left=.55; dialogue_box.anchor_right=.96; dialogue_box.anchor_top=.56; dialogue_box.anchor_bottom=.88
	var v=VBoxContainer.new(); dialogue_box.add_child(v)
	for answer in ["はい","いいえ"]:
		var b=Button.new(); b.text="▶ " + answer; DQWindow.apply(b); b.pressed.connect(func():
			var accept=answer=="はい"
			dialogue_box.queue_free(); dialogue_box=null
			for control in field_controls: control.show()
			if accept: GameState.heal_party(); SaveManager.save_slot("save_manual_1"); _say_once("","全員の体力と魔力が回復した。")
		)
		v.add_child(b)
func _label(text: String, size := 16) -> Label:
	var l=Label.new(); l.text=text; l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; l.add_theme_font_size_override("font_size",size); root_box.add_child(l); return l
func _button(text: String, cb: Callable) -> Button:
	var b=Button.new(); b.text="▶ " + text; b.custom_minimum_size=Vector2(280,34); b.focus_mode=Control.FOCUS_ALL; DQWindow.apply(b); b.pressed.connect(cb); root_box.add_child(b)
	if root_box.get_child_count()==1: b.grab_focus()
	return b
func _on_mode(mode: String, _payload: Dictionary) -> void:
	if mode == "school": show_school()
	elif mode == "forest": show_forest()
	elif mode == "promotion": show_promotion()
func show_title() -> void:
	_clear(); _label("魔法学校クロニクル",28); _label("ビルド %s" % BUILD_ID,10); _button("はじめから",show_create); _button("つづきから",show_load); _button("セーブ書き出し / 読み込み",show_transfer)
func show_create() -> void:
	_clear(); _label("仲間を作成",24)
	var edits: Array[LineEdit]=[]
	for i in 3:
		var row=HBoxContainer.new(); row.alignment=BoxContainer.ALIGNMENT_CENTER; root_box.add_child(row); var label=Label.new(); label.text="仲間%d 名前" % (i+1); row.add_child(label); var edit=LineEdit.new(); edit.text=["アリス","ベン","クロエ"][i]; edit.custom_minimum_size.x=190; row.add_child(edit); edits.append(edit)
	var color_label=_label("色: 青",12); var difficulty=OptionButton.new(); difficulty.add_item("やさしい",0); difficulty.add_item("ふつう",1); difficulty.add_item("むずかしい",2); root_box.add_child(difficulty)
	_button("色を切替",func(): color_pick=(color_pick+1)%3; color_label.text="色: %s" % ["青","赤","緑"][color_pick])
	_button("入学式へ",func():
		var names=[]; for e in edits: names.append(e.text.strip_edges() if not e.text.strip_edges().is_empty() else "生徒")
		_clear(); _setup_field_map("hall",Vector2i(15,14)); GameState.data.location="school"; GameState.new_game(names,[color_pick,(color_pick+1)%3,(color_pick+2)%3],["easy","normal","hard"][difficulty.selected]); runner.run("opening"))
	_button("戻る",show_title)
func show_school() -> void:
	_clear(); _setup_field_map("courtyard"); GameState.data.location="school"
func show_forest() -> void:
	_clear(); _setup_field_map("forest"); GameState.data.location="forest"
func show_save_slots() -> void:
	_clear(); _label("セーブスロット",23)
	for i in 3:
		var slot="save_manual_%d" % (i+1); _button("スロット%dへ保存" % (i+1),func(): _toast("保存しました" if SaveManager.save_slot(slot) else "保存できませんでした"))
	_button("戻る",show_school)
func show_load() -> void:
	_clear(); _label("つづきから",23)
	for slot in ["save_manual_1","save_manual_2","save_manual_3","save_auto"]:
		_button(slot,func(): if SaveManager.load_slot(slot): SceneRouter.go(GameState.data.location if GameState.data.location in ["forest","school"] else "school") else: _toast("このスロットにデータがありません"))
	_button("タイトルへ",show_title)
func show_transfer() -> void:
	_clear(); _label("セーブ文字列",22); var edit=TextEdit.new(); edit.custom_minimum_size=Vector2(400,110); edit.text=SaveManager.export_string(); root_box.add_child(edit)
	_button("書き出し",func(): edit.text=SaveManager.export_string())
	_button("読み込み",func(): _toast("読み込みました" if SaveManager.import_string("save_manual_1",edit.text) and SaveManager.load_slot("save_manual_1") else "文字列を確認してください"))
	_button("タイトルへ",show_title)
func show_menu() -> void:
	_clear(); _label("メニュー",24)
	for p in GameState.data.party: _label("%s Lv%d  HP %d/%d  MP %d/%d" % [p.name,p.level,p.hp,p.max_hp,p.mp,p.max_mp],12)
	_label("持ち物: %s" % str(GameState.data.inventory),10); _button("薬草を使用",func(): _use_item("item.herb")); _button("魔法の水を使用",func(): _use_item("item.magic_water"))
	_button("セーブ",show_save_slots); _button("タイトルへ",show_title); _button("戻る",func(): SceneRouter.go(GameState.data.location))
func _use_item(id: String) -> void:
	if GameState.data.inventory.get(id,0)<1: _toast("持っていません"); return
	GameState.data.inventory[id]-=1
	for p in GameState.data.party:
		if id=="item.herb": p.hp=min(p.max_hp,p.hp+20)
		else: p.mp=min(p.max_mp,p.mp+12)
	_toast("使用しました"); show_menu()
func _show_say(speaker: String, text: String) -> void:
	if route_test: runner.advance(); return
	for control in field_controls: control.hide()
	if dialogue_box: dialogue_box.queue_free()
	dialogue_box=DQWindow.box(ui_layer); dialogue_box.anchor_left=.04; dialogue_box.anchor_right=.96; dialogue_box.anchor_top=.70; dialogue_box.anchor_bottom=.98
	var v=VBoxContainer.new(); dialogue_box.add_child(v); dialogue_body=Label.new(); dialogue_full_text=("＊「%s」" % text) if speaker.is_empty() else "%s「%s」" % [speaker,text]; dialogue_visible_chars=0.0; dialogue_body.text=""; dialogue_body.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; v.add_child(dialogue_body); var b=Button.new(); b.text="▼"; DQWindow.apply(b); b.pressed.connect(func():
		if dialogue_visible_chars < dialogue_full_text.length(): dialogue_visible_chars=dialogue_full_text.length(); dialogue_body.text=dialogue_full_text
		else: dialogue_box.queue_free(); dialogue_box=null; for control in field_controls: control.show(); runner.advance()
	); v.add_child(b)

func _process(delta: float) -> void:
	battle_anim_clock += delta
	if battle_core != null and battle_message_label != null:
		for i in range(battle_party_nodes.size()):
			var actor = battle_core.party[i]
			battle_party_nodes[i].position.y = 166 + sin(battle_anim_clock * 2.2 + i) * 1.5
			battle_party_nodes[i].modulate = Color(0.55,0.55,0.55) if actor.hp <= 0 else Color.WHITE
			var marker=mode_layer.find_child("ActiveMarker%d" % i,true,false)
			if marker: marker.position.y=150+sin(battle_anim_clock*5.0)*2.0
		for i in range(battle_enemy_nodes.size()):
			var actor = battle_core.enemies[i]
			battle_enemy_nodes[i].position.y = 39 + sin(battle_anim_clock * 1.7 + i) * 2.0
			battle_enemy_nodes[i].visible = actor.hp > 0
		for i in range(battle_status_labels.size()):
			var p = battle_core.party[i]
			battle_status_labels[i].text = "%s Lv%d  HP %d/%d  MP %d/%d" % [p.name,p.level,p.hp,p.max_hp,p.mp,p.max_mp]
			battle_status_labels[i].add_theme_color_override("font_color", Color.YELLOW if float(p.hp)/maxf(1.0,float(p.max_hp)) <= .25 else Color.WHITE)
			battle_hp_bars[i].value=100.0*float(p.hp)/maxf(1.0,float(p.max_hp)); battle_mp_bars[i].value=100.0*float(p.mp)/maxf(1.0,float(p.max_mp))
		if not battle_round_events.is_empty():
			battle_event_timer += delta
			if battle_event_timer >= 1.2:
				battle_event_timer = 0
				battle_event_index += 1
				_play_next_battle_event()
	if dialogue_box != null and dialogue_body != null and dialogue_visible_chars < dialogue_full_text.length():
		dialogue_visible_chars=minf(float(dialogue_full_text.length()),dialogue_visible_chars+delta*30.0)
		dialogue_body.text=dialogue_full_text.substr(0,int(dialogue_visible_chars))
func _show_choice(prompt: String, options: Array) -> void:
	for control in field_controls: control.hide()
	if dialogue_box: dialogue_box.queue_free()
	dialogue_box=DQWindow.box(ui_layer); dialogue_box.anchor_left=.12; dialogue_box.anchor_right=.88; dialogue_box.anchor_top=.3; dialogue_box.anchor_bottom=.8
	var v=VBoxContainer.new(); dialogue_box.add_child(v); var title=Label.new(); title.text=prompt; v.add_child(title)
	for i in range(options.size()):
		var choice_index=i; var option: Dictionary=options[i]; var button=Button.new(); button.text="▶ " + str(option.get("text", "選ぶ")); DQWindow.apply(button); button.pressed.connect(func(): dialogue_box.queue_free(); dialogue_box=null; runner.choose(choice_index)); v.add_child(button)
func _say_once(speaker: String, text: String) -> void: _show_say(speaker,text)
func _toast(message: String) -> void:
	var d=AcceptDialog.new(); d.dialog_text=message; system_layer.add_child(d); d.popup_centered()
func _start_battle(enemy_ids: Array, condition: Dictionary) -> void:
	_clear(); battle_win=false; battle_flee_allowed=(condition.is_empty()); battle_names.clear()
	var party=[]
	for p in GameState.data.party: var actor=p.duplicate(true); actor.is_enemy=false; party.append(actor); battle_names.append(str(p.id))
	var enemies=[]
	for id in enemy_ids:
		var record=DataDB.get_record(str(id)); if record.is_empty(): continue
		var actor=record.duplicate(true); actor.id=str(id); actor.max_hp=actor.hp; actor.is_enemy=true; enemies.append(actor)
	battle_core=Battle.new(); battle_core.setup(party,enemies,Time.get_ticks_msec(),condition); _label("戦闘",24)
	if route_test:
		var won=false
		for turn in range(20):
			var events=battle_core.submit_command(battle_names[turn%battle_names.size()],{"type":"attack","target_id":str(battle_core.enemies[0].id),"power":35,"element":"fire"})
			for event in events:
				if event.type=="victory": won=true
				if event.type=="defeat_party": break
			if won: break
		for i in range(GameState.data.party.size()): GameState.data.party[i].hp=battle_core.party[i].hp
		if not won: route_failures+=1
		else: GameState.grant_exp(20)
		runner.battle_done(); return
	battle_actions.clear(); battle_actor_cursor=0; battle_log.clear(); _add_battle_display(enemies); _show_battle_commands()
func _battle_action(kind: String) -> void:
	if battle_core == null: return
	if kind=="flee":
		if randf()<.65: runner.battle_done(); SceneRouter.go("forest"); return
	if kind=="skill": _battle_message("まだ おぼえていない。"); return
	if kind=="equip": _show_equip_menu(); return
	if kind=="spell": _show_spell_menu(); return
	if kind=="item": _show_item_menu(); return
	var cmd={"type":"attack","target_id":"","power":12}
	if kind=="defend": cmd={"type":"defend"}
	_submit_battle_command(cmd)

func _first_living_enemy() -> Dictionary:
	for enemy in battle_core.enemies:
		if enemy.hp > 0: return enemy
	return {}

func _submit_battle_command(cmd: Dictionary) -> void:
	if battle_actor_cursor >= battle_names.size(): return
	var actor_id=battle_names[battle_actor_cursor]
	var target_id=str(cmd.get("target_id",""))
	var candidates=battle_core.party if cmd.get("type","")=="heal" else battle_core.enemies
	var alive=[]
	for target in candidates:
		if target.hp>0: alive.append(target)
	if alive.size()>1:
		battle_pending_command=cmd; _show_target_menu(alive); return
	if not alive.is_empty() and target_id.is_empty(): cmd["target_id"]=str(alive[0].id)
	battle_actions.append({"actor_id":actor_id,"command":cmd.duplicate(true)})
	battle_actor_cursor+=1
	if battle_actor_cursor>=battle_names.size():
		_clear_battle_menu(); battle_round_events=battle_core.resolve_round(battle_actions); battle_actions.clear(); battle_event_index=0; battle_event_timer=0; _play_next_battle_event()
	else: _show_battle_commands()

func _show_target_menu(targets: Array) -> void:
	_clear_battle_menu(); var panel=DQWindow.box(mode_layer,Rect2(Vector2(250,185),Vector2(215,75))); var list=VBoxContainer.new(); panel.add_child(list)
	for index in range(targets.size()):
		var target=targets[index]; var suffix=" %s" % char(65+index) if candidates_same_name(targets) else ""
		var b=Button.new(); b.text="▶ %s%s" % [target.name,suffix]; DQWindow.apply(b); b.pressed.connect(func():
			battle_pending_command["target_id"]=str(target.id); battle_actions.append({"actor_id":battle_names[battle_actor_cursor],"command":battle_pending_command.duplicate(true)}); battle_actor_cursor+=1
			if battle_actor_cursor>=battle_names.size(): battle_round_events=battle_core.resolve_round(battle_actions); battle_actions.clear(); battle_event_index=0; _play_next_battle_event()
			else: _show_battle_commands()
		); list.add_child(b)

func candidates_same_name(targets: Array) -> bool:
	if targets.size()<2: return false
	for target in targets:
		if target.name!=targets[0].name: return false
	return true

func _show_spell_menu() -> void:
	_clear_battle_menu(); var panel=DQWindow.box(mode_layer,Rect2(Vector2(12,178),Vector2(230,82))); var list=VBoxContainer.new(); panel.add_child(list)
	var member=battle_core.party[battle_actor_cursor]
	for spell_id in member.get("spells",[]):
		var spell=DataDB.get_record(str(spell_id)); if spell.is_empty(): continue
		var cost=int(spell.get("mp_cost",0)); var button=Button.new(); button.text="▶ %s MP%d" % [spell.name,cost]; button.disabled=member.mp<cost; DQWindow.apply(button); button.pressed.connect(func():
			member.mp-=cost; var el=str(spell.get("element","fire")); var cmd={"type":"attack","target_id":"","power":int(spell.get("power",12)),"element":el}
			if el=="heal": cmd={"type":"heal","target_id":"","power":int(spell.get("power",18))}
			_submit_battle_command(cmd)
		); list.add_child(button)
	if list.get_child_count()==0: var label=Label.new(); label.text="つかえる じゅもんがない"; list.add_child(label)

func _show_item_menu() -> void:
	_clear_battle_menu(); var panel=DQWindow.box(mode_layer,Rect2(Vector2(12,178),Vector2(230,82))); var list=VBoxContainer.new(); panel.add_child(list)
	for item_id in GameState.data.inventory:
		var count=int(GameState.data.inventory[item_id]); if count<=0: continue
		var record=DataDB.get_record(str(item_id)); var button=Button.new(); button.text="▶ %s ×%d" % [record.get("name",item_id),count]; DQWindow.apply(button); button.pressed.connect(func():
			GameState.data.inventory[item_id]-=1; _submit_battle_command({"type":"heal","target_id":"","power":int(record.get("effect",{}).get("heal_hp",20))})
		); list.add_child(button)
	if list.get_child_count()==0: var label=Label.new(); label.text="どうぐがない"; list.add_child(label)

func _show_equip_menu() -> void:
	_clear_battle_menu(); var panel=DQWindow.box(mode_layer,Rect2(Vector2(12,175),Vector2(300,82))); var label=Label.new(); label.text="そうび（確認のみ）\n%s\n%s" % [battle_core.party[battle_actor_cursor].name,str(battle_core.party[battle_actor_cursor].get("equipment",{}))]; panel.add_child(label)
	var close=Button.new(); close.text="とじる"; DQWindow.apply(close); close.position=Vector2(325,220); close.pressed.connect(_show_battle_commands); mode_layer.add_child(close)

func _clear_battle_menu() -> void:
	for child in mode_layer.get_children():
		if child.name!="BattleStage": child.queue_free()

func _battle_message(message: String) -> void:
	if battle_message_label: battle_message_label.text=message

func _play_next_battle_event() -> void:
	if battle_event_index>=battle_round_events.size(): _finish_battle_round(); return
	var event=battle_round_events[battle_event_index]; var actor=_battle_actor(str(event.get("actor_id",""))); var target=_battle_actor(str(event.get("target_id",""))); var line=""
	if event.type in ["damage","heal"]:
		var target_node=_battle_actor_node(str(event.get("target_id","")))
		if target_node:
			target_node.modulate=Color(1.0,0.55,0.45) if event.type=="damage" else Color(0.55,1.0,0.55)
			var pop=Label.new(); pop.text=str(event.amount); pop.position=target_node.position+Vector2(4,-12); pop.add_theme_font_size_override("font_size",20); pop.add_theme_color_override("font_color",Color(0.3,1.0,0.4) if event.type=="heal" else Color(1.0,0.68,0.16)); mode_layer.find_child("BattleStage").add_child(pop)
			var tween=create_tween(); tween.tween_property(pop,"position:y",pop.position.y-18,0.65); tween.parallel().tween_property(pop,"modulate:a",0.0,0.65); tween.tween_callback(pop.queue_free)
	match event.type:
		"damage": line="%sの こうげき！ %sに %dの ダメージ！！" % [actor.get("name",""),target.get("name",""),event.amount]
		"heal": line="%sは %sを かいふくした！" % [actor.get("name",""),target.get("name","")]
		"defend": line="%sは みを まもっている。" % actor.get("name","")
		"victory": battle_win=true; line="まものを たおした！"
		"defeat_party": _game_over(); return
		"defeat": line="%sを たおした！" % target.get("name","")
	if line!="": _battle_message(line)
	battle_event_timer=0

func _battle_actor(id: String) -> Dictionary:
	for actor in battle_core.party+battle_core.enemies:
		if str(actor.id)==id: return actor
	return {}

func _battle_actor_node(id: String) -> Control:
	for i in range(battle_core.party.size()):
		if str(battle_core.party[i].id)==id and i<battle_party_nodes.size(): return battle_party_nodes[i]
	for i in range(battle_core.enemies.size()):
		if str(battle_core.enemies[i].id)==id and i<battle_enemy_nodes.size(): return battle_enemy_nodes[i]
	return null

func _finish_battle_round() -> void:
	battle_round_events.clear(); battle_event_index=0
	for i in range(GameState.data.party.size()): GameState.data.party[i].hp=battle_core.party[i].hp; GameState.data.party[i].mp=battle_core.party[i].mp
	if battle_win: _battle_victory(); return
	if battle_core.party.all(func(p): return p.hp<=0): _game_over(); return
	battle_actor_cursor=0; _show_battle_commands()
func _enemy_texture_path(enemy_id: String) -> String:
	var images={"enemy.moss_slime":"enemy_moss_slime.png","enemy.forest_wolf":"enemy_forest_wolf.png","enemy.thorn_bird":"enemy_thorn_bird.png","enemy.root_sprite":"enemy_root_sprite.png","enemy.mushroomling":"enemy_mushroomling.png","enemy.rock_beetle":"enemy_rock_beetle.png","enemy.forest_lord":"enemy_forest_lord.png","enemy.teacher_elena":"npc_elena.png"}
	return "res://assets/sprites/ai/%s" % images.get(enemy_id, "enemy_moss_slime.png")

func _add_battle_display(enemies: Array) -> void:
	_clear(); battle_party_nodes.clear(); battle_enemy_nodes.clear(); battle_status_labels.clear(); battle_hp_bars.clear(); battle_mp_bars.clear()
	var stage=Control.new(); stage.name="BattleStage"; stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); stage.mouse_filter=Control.MOUSE_FILTER_IGNORE; mode_layer.add_child(stage)
	var bg=TextureRect.new(); bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); var grad=Gradient.new(); grad.colors=PackedColorArray([Color(0.018,0.09,0.055),Color(0.06,0.22,0.12)]) if GameState.data.location=="forest" else PackedColorArray([Color(0.018,0.035,0.12),Color(0.055,0.09,0.2)]); var grad_texture=GradientTexture2D.new(); grad_texture.gradient=grad; grad_texture.fill_from=Vector2(0,0); grad_texture.fill_to=Vector2(0,1); bg.texture=grad_texture; bg.stretch_mode=TextureRect.STRETCH_SCALE; stage.add_child(bg)
	var ground=ColorRect.new(); ground.position=Vector2(0,142); ground.size=Vector2(480,128); ground.color=Color(0.12,0.19,0.12) if GameState.data.location=="forest" else Color(0.16,0.18,0.25); stage.add_child(ground)
	var enemy_width=minf(185.0,360.0/maxf(1.0,float(enemies.size())))
	for i in range(enemies.size()):
		var enemy=enemies[i]; var texture=TextureRect.new(); texture.texture=load(_enemy_texture_path(str(enemy.id))); texture.position=Vector2(240-enemy_width*enemies.size()/2+enemy_width*i,39); texture.size=Vector2(110 if str(enemy.id)!="enemy.forest_lord" else 145,88 if str(enemy.id)!="enemy.forest_lord" else 110); texture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED; stage.add_child(texture); battle_enemy_nodes.append(texture)
		var name_label=Label.new(); name_label.position=Vector2(texture.position.x,123); name_label.size=Vector2(texture.size.x,20); name_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; name_label.text=str(enemy.name)+(" %s" % char(65+i) if candidates_same_name(enemies) else ""); name_label.add_theme_color_override("font_color",Color.YELLOW); stage.add_child(name_label)
	for i in range(GameState.data.party.size()):
		var p=GameState.data.party[i]; var walk_paths={"hero.alice":"alice_walk_sfc.png","hero.ben":"ben_walk_sfc.png","hero.chloe":"chloe_walk_sfc.png"}; var path="res://assets/sprites/sfc/%s" % walk_paths.get(str(p.id),"alice_walk_sfc.png")
		var member=TextureRect.new(); var sheet=load(path); var frame=AtlasTexture.new(); frame.atlas=sheet; frame.region=Rect2(0,48,16,24); member.texture=frame; member.position=Vector2(95+i*48,166); member.size=Vector2(32,48); member.stretch_mode=TextureRect.STRETCH_SCALE; member.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST; stage.add_child(member); battle_party_nodes.append(member)
		var marker=Label.new(); marker.name="ActiveMarker%d" % i; marker.text="▼"; marker.position=Vector2(member.position.x+5,150); marker.add_theme_color_override("font_color",Color.YELLOW); marker.visible=i==battle_actor_cursor; stage.add_child(marker)
	var status_top=5.0
	for p in battle_core.party:
		var panel=DQWindow.box(stage,Rect2(Vector2(365,status_top),Vector2(110,51))); var box=VBoxContainer.new(); box.add_theme_constant_override("separation",0); panel.add_child(box); var info=Label.new(); info.text="%s Lv%d  HP %d/%d  MP %d/%d" % [p.name,p.level,p.hp,p.max_hp,p.mp,p.max_mp]; info.add_theme_font_size_override("font_size",8); box.add_child(info); battle_status_labels.append(info)
		var hpbar=ProgressBar.new(); hpbar.custom_minimum_size=Vector2(85,6); hpbar.show_percentage=false; hpbar.value=100.0*float(p.hp)/maxf(1.0,float(p.max_hp)); hpbar.add_theme_stylebox_override("fill",_bar_style(Color(0.15,0.82,0.25))); box.add_child(hpbar); battle_hp_bars.append(hpbar)
		var mpbar=ProgressBar.new(); mpbar.custom_minimum_size=Vector2(85,6); mpbar.show_percentage=false; mpbar.value=100.0*float(p.mp)/maxf(1.0,float(p.max_mp)); mpbar.add_theme_stylebox_override("fill",_bar_style(Color(0.2,0.45,1.0))); box.add_child(mpbar); battle_mp_bars.append(mpbar); status_top+=54
	battle_message_label=Label.new(); battle_message_label.position=Vector2(35,244); battle_message_label.size=Vector2(330,22); battle_message_label.add_theme_color_override("font_color",Color.WHITE); battle_message_label.add_theme_color_override("font_shadow_color",Color.BLACK); battle_message_label.add_theme_constant_override("shadow_offset_x",2); battle_message_label.add_theme_constant_override("shadow_offset_y",2); battle_message_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; stage.add_child(battle_message_label)
	var escape=Button.new(); escape.text="▶ たたかう"; escape.position=Vector2(12,202); escape.size=Vector2(125,26); DQWindow.apply(escape); escape.pressed.connect(_show_battle_commands); stage.add_child(escape)
	var flee=Button.new(); flee.text="にげる"; flee.position=Vector2(12,230); flee.size=Vector2(125,26); DQWindow.apply(flee); flee.disabled=not battle_flee_allowed; flee.pressed.connect(func(): _battle_action("flee")); stage.add_child(flee)

func _bar_style(color: Color) -> StyleBoxFlat:
	var style=StyleBoxFlat.new(); style.bg_color=color; return style

func _show_battle_commands() -> void:
	_clear_battle_menu()
	for child in mode_layer.get_children():
		if child.name=="BattleStage":
			for node in child.get_children():
				if node.name.begins_with("ActiveMarker"): node.visible=node.name=="ActiveMarker%d" % battle_actor_cursor
		if battle_message_label: battle_message_label.text="%s の ばん" % battle_core.party[battle_actor_cursor].name
	var panel=DQWindow.box(mode_layer,Rect2(Vector2(12,181),Vector2(205,82))); var heading=Label.new(); heading.text=battle_core.party[battle_actor_cursor].name; panel.add_child(heading); var grid=GridContainer.new(); grid.columns=2; panel.add_child(grid)
	for pair in [["こうげき","attack"],["じゅもん","spell"],["ぼうぎょ","defend"],["とくぎ","skill"],["どうぐ","item"],["そうび","equip"]]:
		var b=Button.new(); b.text=pair[0]; b.custom_minimum_size=Vector2(88,18); DQWindow.apply(b); b.pressed.connect(func(): _battle_action(pair[1])); grid.add_child(b)

func _start_battle_from_existing() -> void:
	_add_battle_display(battle_core.enemies); _show_battle_commands()
func _battle_victory() -> void:
	var xp=12; for e in battle_core.enemies: xp+=int(e.get("exp",0)); GameState.grant_exp(xp)
	_clear(); _label("勝利！ 経験値 %d" % xp,22); _button("続ける",func():
		if runner.waiting: runner.battle_done()
		elif GameState.data.location=="forest": SceneRouter.go("forest")
		else: SceneRouter.go("school"))
func _game_over() -> void:
	_clear(); _label("ゲームオーバー",26); _label("オートセーブがあればタイトルから再開できます"); _button("タイトルへ",show_title)
func show_promotion() -> void:
	_clear(); _label("2年生へ進級！",30); _label("プレイ時間 %.1f 分" % (GameState.data.playtime/60.0)); _label(DataDB.text("ending.congrats"),14); _button("学院を歩く",func(): SceneRouter.go("school")); _button("オートセーブ",func(): SaveManager.save_slot("save_auto"); _toast("進級状態を保存しました"))
func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE: show_menu()
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and battle_round_events.size()>0:
		battle_event_timer=0; battle_event_index+=1; _play_next_battle_event(); get_viewport().set_input_as_handled()

func _run_route_test() -> void:
	GameState.new_game(["アリス","ベン","クロエ"],[0,1,2],"normal")
	runner.run("opening")
	var opening_ok=GameState.data.location=="school"
	for member in GameState.data.party: member.spells.append("spell.fire_1")
	runner.run("lesson")
	var lesson_ok=GameState.data.flags.get("ch01.fire_learned",false) and GameState.data.party.all(func(p): return p.spells.has("spell.fire_1"))
	SceneRouter.go("forest"); runner.run("boss")
	var boss_ok=GameState.data.flags.get("ch01.forest.boss_cleared",false) and FileAccess.file_exists("user://save_auto.json")
	runner.run("exam")
	var exam_ok=GameState.data.flags.get("ch01.exam.passed",false) and SceneRouter.current_mode=="promotion"
	for check in [["opening -> school",opening_ok],["lesson grants Fire to all",lesson_ok],["boss defeat and autosave",boss_ok],["exam threshold -> promotion",exam_ok],["all route battles won",route_failures==0]]:
		print(("PASS: " if check[1] else "FAIL: ")+str(check[0]))
	get_tree().quit(0 if opening_ok and lesson_ok and boss_ok and exam_ok and route_failures==0 else 1)
