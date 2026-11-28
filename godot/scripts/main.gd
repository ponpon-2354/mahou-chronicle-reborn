extends Control
const Runner = preload("res://scripts/core/event_runner.gd")
const Battle = preload("res://scripts/core/battle_core.gd")
const BUILD_ID = "slice2-fontfix-20261128"
var root_box: VBoxContainer
var mode_layer: Control
var ui_layer: Control
var system_layer: Control
var runner: Node
var dialogue_box: PanelContainer
var battle_core
var battle_names: Array[String] = []
var battle_win := false
var battle_flee_allowed := false
var battle_actor_cursor := 0
var forest_steps := 0
var color_pick := 0
var route_test := false
var route_failures := 0
var field_map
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
	for c in mode_layer.get_children(): c.queue_free()
	for c in system_layer.get_children(): c.queue_free()
	var scroll=ScrollContainer.new(); scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED; mode_layer.add_child(scroll)
	root_box=VBoxContainer.new(); root_box.size_flags_horizontal=Control.SIZE_EXPAND_FILL; root_box.size_flags_vertical=Control.SIZE_EXPAND_FILL; root_box.add_theme_constant_override("separation",5); root_box.alignment=BoxContainer.ALIGNMENT_CENTER; scroll.add_child(root_box)
func _setup_field_map(is_forest: bool) -> void:
	var MapScript=load("res://scripts/modes/field_map.gd"); field_map=MapScript.new(); field_map.z_index=-1; field_map.setup(is_forest); mode_layer.add_child(field_map)
	for spec in [["↑","up",Vector2(42,156)],["←","left",Vector2(8,192)],["→","right",Vector2(76,192)],["↓","down",Vector2(42,228)]]:
		var b=Button.new(); b.text=spec[0]; b.position=spec[2]; b.size=Vector2(42,32); b.pressed.connect(func(): field_map.move_dir(spec[1])); system_layer.add_child(b)
func _label(text: String, size := 16) -> Label:
	var l=Label.new(); l.text=text; l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; l.add_theme_font_size_override("font_size",size); root_box.add_child(l); return l
func _button(text: String, cb: Callable) -> Button:
	var b=Button.new(); b.text=text; b.custom_minimum_size=Vector2(280,34); b.focus_mode=Control.FOCUS_ALL; b.pressed.connect(cb); root_box.add_child(b)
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
		GameState.new_game(names,[color_pick,(color_pick+1)%3,(color_pick+2)%3],["easy","normal","hard"][difficulty.selected]); runner.run("opening"))
	_button("戻る",show_title)
func show_school() -> void:
	_clear(); _setup_field_map(false); GameState.data.location="school"; _label("魔法学院",26); _label("教室・寮・森の入口へ進めます")
	_button("教室 — 授業を受ける",func():
		if GameState.data.flags.get("ch01.fire_learned",false): _say_once("アルベルト","ファイアの練習を続けよう。")
		else:
			for p in GameState.data.party: p.spells.append("spell.fire_1")
			runner.run("lesson"))
	_button("寮 — 休む",func(): GameState.heal_party(); _toast("全員が回復しました"))
	_button("寮 — 手動セーブ",show_save_slots)
	_button("森の入口",func(): SceneRouter.go("forest"))
	_button("NPC: 図書係",func(): _say_once("図書係",DataDB.text("npc.librarian")))
	_button("NPC: 森の門番",func(): _say_once("門番",DataDB.text("npc.guard")))
	_button("NPC: 寮の生徒",func(): _say_once("寮生",DataDB.text("npc.student")))
	_button("ショップ / 掲示板 / 研究室 — 準備中",func(): _toast("この施設は準備中です。"))
	_button("試験を受ける",func():
		if GameState.data.flags.get("ch01.forest.boss_cleared",false): runner.run("exam")
		else: _toast("森の主を倒してから受験できます。"))
	_button("メニュー",show_menu)
func show_forest() -> void:
	_clear(); _setup_field_map(true); GameState.data.location="forest"; _label("学院の森",26); _label("草むらを進み、奥の森の主を目指そう")
	_button("森を歩く（ランダム遭遇）",func():
		forest_steps+=1; var list=DataDB.files.get("maps/encounters.json",{}).get("forest",[]); var id=list.pick_random(); _start_battle([id],{}))
	_button("奥へ — 森の主",func():
		if not GameState.data.flags.get("ch01.fire_learned",false): _toast("先に教室で授業を受けよう")
		elif GameState.data.flags.get("ch01.forest.boss_cleared",false): _toast("森は静けさを取り戻した")
		else: runner.run("boss"))
	_button("帰還の羽を使う",func():
		if GameState.data.inventory.get("item.return_feather",0)>0: GameState.data.inventory["item.return_feather"]-=1; SceneRouter.go("school")
		else: _toast("帰還の羽がありません"))
	_button("学院へ戻る",func(): SceneRouter.go("school")); _button("メニュー",show_menu)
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
	if dialogue_box: dialogue_box.queue_free()
	dialogue_box=PanelContainer.new(); dialogue_box.anchor_left=.08; dialogue_box.anchor_right=.92; dialogue_box.anchor_top=.7; dialogue_box.anchor_bottom=.98; ui_layer.add_child(dialogue_box)
	var v=VBoxContainer.new(); dialogue_box.add_child(v); var l=Label.new(); l.text=speaker; v.add_child(l); var body=Label.new(); body.text=text; body.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; v.add_child(body); var b=Button.new(); b.text="送り"; b.pressed.connect(func(): dialogue_box.queue_free(); dialogue_box=null; runner.advance()); v.add_child(b)
func _show_choice(prompt: String, options: Array) -> void:
	if dialogue_box: dialogue_box.queue_free()
	dialogue_box=PanelContainer.new(); dialogue_box.anchor_left=.12; dialogue_box.anchor_right=.88; dialogue_box.anchor_top=.3; dialogue_box.anchor_bottom=.8; ui_layer.add_child(dialogue_box)
	var v=VBoxContainer.new(); dialogue_box.add_child(v); var title=Label.new(); title.text=prompt; v.add_child(title)
	for i in range(options.size()):
		var choice_index=i; var option: Dictionary=options[i]; var button=Button.new(); button.text=str(option.get("text", "選ぶ")); button.pressed.connect(func(): dialogue_box.queue_free(); dialogue_box=null; runner.choose(choice_index)); v.add_child(button)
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
	_add_battle_display(enemies)
	_button("攻撃",func(): _battle_action("attack")); _button("ファイア",func(): _battle_action("spell")); _button("ヒール",func(): _battle_action("heal")); _button("薬草",func(): _battle_action("item")); _button("パワーアップ",func(): _battle_action("buff")); _button("防御",func(): _battle_action("defend")); _button("逃げる",func(): _battle_action("flee") if battle_flee_allowed else _toast("この戦闘からは逃げられない"))
func _battle_action(kind: String) -> void:
	if battle_core == null: return
	AudioManager.sfx("attack")
	if kind=="flee":
		if randf()<.65: runner.battle_done(); SceneRouter.go("forest"); return
		_toast("逃げられなかった"); return
	var all_events=[]
	var id=battle_names[battle_actor_cursor%battle_names.size()]; battle_actor_cursor+=1
	var cmd={"type":"attack","target_id":str(battle_core.enemies[0].id),"power":12}
	if kind=="spell": cmd={"type":"attack","target_id":str(battle_core.enemies[0].id),"power":18,"element":"fire"}
	elif kind=="heal": cmd={"type":"heal","target_id":str(battle_core.party[0].id),"power":16}
	elif kind=="item":
		if GameState.data.inventory.get("item.herb",0)<1: _toast("薬草がありません"); return
		GameState.data.inventory["item.herb"]-=1; cmd={"type":"heal","target_id":str(battle_core.party[0].id),"power":20}
	elif kind=="defend": cmd={"type":"defend"}
	elif kind=="buff": cmd={"type":"buff_attack","multiplier":1.5}
	all_events.append_array(battle_core.submit_command(id,cmd))
	for i in range(GameState.data.party.size()):
		var updated=battle_core.party[i]; GameState.data.party[i].hp=updated.hp; GameState.data.party[i].mp=updated.mp
	for event in all_events:
		if event.type=="victory": battle_win=true
		if event.type=="defeat_party": _game_over(); return
	if battle_win: _battle_victory(); return
	_clear(); _label("戦闘中",24); _label("敵の反撃を受けた。味方HP: %d / %d / %d" % [GameState.data.party[0].hp,GameState.data.party[1].hp,GameState.data.party[2].hp]); _button("続ける",func(): _start_battle_from_existing())
func _enemy_texture_path(enemy_id: String) -> String:
	var images={"enemy.moss_slime":"enemy_moss_slime.png","enemy.forest_wolf":"enemy_forest_wolf.png","enemy.thorn_bird":"enemy_thorn_bird.png","enemy.root_sprite":"enemy_root_sprite.png","enemy.mushroomling":"enemy_mushroomling.png","enemy.rock_beetle":"enemy_rock_beetle.png","enemy.forest_lord":"enemy_forest_lord.png","enemy.teacher_elena":"npc_elena.png"}
	return "res://assets/sprites/ai/%s" % images.get(enemy_id, "enemy_moss_slime.png")

func _add_battle_display(enemies: Array) -> void:
	var enemy_row=HBoxContainer.new(); enemy_row.alignment=BoxContainer.ALIGNMENT_CENTER; root_box.add_child(enemy_row)
	for enemy in enemies:
		var stack=VBoxContainer.new(); stack.alignment=BoxContainer.ALIGNMENT_CENTER
		var center=CenterContainer.new(); center.add_child(stack); enemy_row.add_child(center)
		var texture_rect=TextureRect.new(); texture_rect.texture=load(_enemy_texture_path(str(enemy.id))); texture_rect.custom_minimum_size=Vector2(120 if str(enemy.id)!="enemy.forest_lord" else 170,120 if str(enemy.id)!="enemy.forest_lord" else 170); texture_rect.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED; stack.add_child(texture_rect)
		var name_label=Label.new(); name_label.text="%s  HP %d" % [enemy.name,enemy.hp]; name_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; stack.add_child(name_label)
	var party_row=HBoxContainer.new(); party_row.alignment=BoxContainer.ALIGNMENT_CENTER; root_box.add_child(party_row)
	for path in ["hero_alice.png","hero_ben.png","hero_chloe.png"]:
		var hero=TextureRect.new(); hero.texture=load("res://assets/sprites/ai/%s" % path); hero.custom_minimum_size=Vector2(48,64); hero.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED; party_row.add_child(hero)

func _start_battle_from_existing() -> void:
	_clear(); _label("戦闘",24); _add_battle_display(battle_core.enemies); _button("攻撃",func(): _battle_action("attack")); _button("ファイア",func(): _battle_action("spell")); _button("ヒール",func(): _battle_action("heal")); _button("薬草",func(): _battle_action("item")); _button("パワーアップ",func(): _battle_action("buff")); _button("防御",func(): _battle_action("defend")); _button("逃げる",func(): _battle_action("flee") if battle_flee_allowed else _toast("逃走不可"))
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

func _run_route_test() -> void:
	GameState.new_game(["アリス","ベン","クロエ"],[0,1,2],"normal")
	runner.run("opening")
	var opening_ok=SceneRouter.current_mode=="school"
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
