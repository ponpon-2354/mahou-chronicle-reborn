extends Node2D

const FONT = preload("res://fonts/DotGothic16-Regular.ttf")
const BGM = preload("res://assets/placeholder_bgm.wav")
const HERO = preload("res://assets/characters.png")
const ENEMY = preload("res://assets/enemies.png")
const TILE = preload("res://assets/tiles.png")
const DPAD_RECTS := {
 "up": Rect2(48, 96, 44, 44),
 "left": Rect2(4, 140, 44, 44),
 "right": Rect2(92, 140, 44, 44),
 "down": Rect2(48, 184, 44, 44),
}
const DPAD_GLYPHS := {"up": "↑", "left": "←", "right": "→", "down": "↓"}
var screen := "title"
var overlay := ""
var battle_turn := 0
var battle_hp := [100, 80]
var rng := RandomNumberGenerator.new()
var npcs: Array[Vector2] = []
var dpad_touches: Dictionary = {}
var dialog: AcceptDialog
var export_edit: TextEdit
var bgm_player: AudioStreamPlayer
var name_edit: LineEdit
var portrait := ""
var stress := false
var stress_count := 0
var stress_elapsed := 0.0
var toast := ""
var toast_time := 0.0
var buttons: Array[Button] = []
var shake := 0.0
var orientation_prompt: Label
var field_layers: Array[TileMapLayer] = []
var battle_log: Array[String] = []

func _ready() -> void:
 rng.randomize()
 for i in range(20): npcs.append(Vector2(rng.randi_range(40,440), rng.randi_range(55,235)))
 bgm_player = AudioStreamPlayer.new(); bgm_player.stream = BGM; bgm_player.volume_db = -13; add_child(bgm_player)
 for layer_name in ["GroundTiles", "ElevationTiles", "DecorationTiles"]:
  var layer := TileMapLayer.new(); layer.name = layer_name; add_child(layer); field_layers.append(layer)
 orientation_prompt = Label.new(); orientation_prompt.add_theme_font_override("font",FONT); orientation_prompt.text="横向きにしてください\nホーム画面に追加すると全画面で遊べます"; orientation_prompt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); orientation_prompt.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; orientation_prompt.vertical_alignment=VERTICAL_ALIGNMENT_CENTER; orientation_prompt.add_theme_font_size_override("font_size",20); orientation_prompt.visible=false; add_child(orientation_prompt)
 show_title()

func clear_ui() -> void:
 for child in get_children():
  if child is Control and child != orientation_prompt: child.queue_free()
 buttons.clear(); export_edit=null; name_edit=null
 dpad_touches.clear()

func make_button(label: String, pos: Vector2, size: Vector2, action: Callable) -> Button:
 var b:=Button.new(); b.text=label; b.position=pos; b.size=size; b.focus_mode=Control.FOCUS_ALL; b.add_theme_font_override("font",FONT); b.add_theme_font_size_override("font_size",12); b.pressed.connect(action); add_child(b); buttons.append(b); return b

func make_label(text: String, pos: Vector2, size: Vector2, font_size := 14) -> Label:
 var l:=Label.new(); l.text=text; l.position=pos; l.size=size; l.mouse_filter=Control.MOUSE_FILTER_IGNORE; l.add_theme_font_override("font",FONT); l.add_theme_font_size_override("font_size",font_size); add_child(l); return l

func show_title() -> void:
 screen="title"; overlay=""; clear_ui(); queue_redraw()
 make_label("魔法学校クロニクル",Vector2(0,28),Vector2(480,38),22).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 make_button("はじめから",Vector2(160,82),Vector2(160,30),start_new)
 make_button("つづきから",Vector2(160,118),Vector2(160,30),continue_game)
 make_button("セーブ書き出し / 読み込み",Vector2(135,154),Vector2(210,30),open_transfer)
 make_button("耐久テスト",Vector2(160,190),Vector2(160,30),start_stress)
 make_label("これは動作テスト版です。本編の絵は別途制作します\niPhoneでは「共有→ホーム画面に追加」で全画面になります",Vector2(18,226),Vector2(444,38),10).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 make_button("フルスクリーン",Vector2(340,8),Vector2(132,36),request_fullscreen)
 make_label("Phase 0 検証ビルド",Vector2(8,8),Vector2(180,18),10)

func request_fullscreen() -> void:
 DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
 show_toast("iPhoneでは効きません。共有→ホーム画面に追加で全画面になります")

func start_new() -> void:
 screen="name"; clear_ui(); queue_redraw(); make_label("主人公の名前",Vector2(0,52),Vector2(480,24),18).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 name_edit=LineEdit.new(); name_edit.position=Vector2(120,94); name_edit.size=Vector2(240,32); name_edit.placeholder_text="未入力ならアリス"; name_edit.add_theme_font_override("font",FONT); name_edit.text=Game.player_name; add_child(name_edit)
 make_button("決定",Vector2(190,145),Vector2(100,32),enter_field)

func enter_field() -> void:
 if name_edit and not name_edit.text.strip_edges().is_empty(): Game.player_name=name_edit.text.strip_edges()
 screen="field"; overlay=""; clear_ui(); play_bgm(); queue_redraw()
 make_button("メニュー",Vector2(392,8),Vector2(80,36),open_menu)
 make_button("フルスクリーン",Vector2(8,8),Vector2(116,36),request_fullscreen)
 make_button("戦闘",Vector2(388,188),Vector2(84,38),start_battle)
 make_label("十字キーで移動 ／ 戦闘：戦闘テスト　メニュー：セーブ・状態確認",Vector2(140,226),Vector2(332,18),9)
 show_toast("左下の十字キーで移動できます。右下の戦闘ボタンで戦闘テスト")

func _input(event: InputEvent) -> void:
 if screen != "field" or overlay != "": return
 if event is InputEventScreenTouch:
  var touch := event as InputEventScreenTouch
  _handle_dpad_point(touch.index, touch.position, touch.pressed)
 elif event is InputEventScreenDrag:
  var drag := event as InputEventScreenDrag
  _handle_dpad_point(drag.index, drag.position, true)
 elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
  _handle_dpad_point(-1, event.position, event.pressed)
 elif event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
  _handle_dpad_point(-1, event.position, true)

func _handle_dpad_point(index: int, event_position: Vector2, active: bool) -> void:
 var point := get_canvas_transform().affine_inverse() * event_position
 var direction := ""
 for candidate in DPAD_RECTS:
  if DPAD_RECTS[candidate].has_point(point):
   direction = candidate
   break
 var was_dpad := dpad_touches.has(index)
 if active and direction != "":
  dpad_touches[index] = direction
  if not was_dpad: play_bgm()
 elif was_dpad:
  dpad_touches.erase(index)
 if direction != "" or was_dpad:
  get_viewport().set_input_as_handled()

func play_bgm() -> void:
 if not bgm_player.playing: bgm_player.play()

func continue_game() -> void:
 if not Game.load_game(): show_toast("セーブデータがありません")
 else: enter_field()

func open_menu() -> void:
 overlay="menu"; clear_ui(); queue_redraw()
 make_label("メニュー",Vector2(0,28),Vector2(480,28),18).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 make_label("名前：%s   HP %d / 100   MP %d / 40   時間 %.0f秒" % [Game.player_name,Game.hp,Game.mp,Game.play_seconds],Vector2(70,74),Vector2(360,24),12)
 make_button("セーブ",Vector2(88,122),Vector2(92,30),save_current)
 make_button("タイトルへ",Vector2(194,122),Vector2(92,30),show_title)
 make_button("戻る",Vector2(300,122),Vector2(92,30),close_overlay)

func close_overlay() -> void:
 overlay=""; enter_field()

func save_current() -> void:
 if Game.save_game(): show_toast("保存しました")

func open_transfer() -> void:
 overlay="transfer"; clear_ui(); queue_redraw()
 make_label("セーブ文字列の書き出し / 読み込み",Vector2(0,28),Vector2(480,26),17).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 export_edit=TextEdit.new(); export_edit.position=Vector2(45,72); export_edit.size=Vector2(390,100); export_edit.add_theme_font_override("font",FONT); export_edit.text=Game.export_save(); add_child(export_edit)
 make_button("コピー",Vector2(90,188),Vector2(90,30),copy_transfer)
 make_button("貼り付け",Vector2(195,188),Vector2(90,30),paste_transfer)
 make_button("保存して戻る",Vector2(300,188),Vector2(100,30),save_transfer_return)
 make_button("タイトル",Vector2(195,226),Vector2(90,28),show_title)

func copy_transfer() -> void:
 if export_edit: DisplayServer.clipboard_set(export_edit.text); show_toast("コピーしました")

func paste_transfer() -> void:
 if export_edit: export_edit.text=DisplayServer.clipboard_get()

func save_transfer_return() -> void:
 if export_edit and Game.import_save(export_edit.text): Game.save_game(); show_title(); show_toast("読み込みました")
 elif export_edit: show_toast("文字列を確認してください")

func start_battle() -> void:
 if screen!="field": return
 screen="battle"; overlay=""; battle_turn=0; battle_hp=[100,80]; clear_ui(); queue_redraw()
 battle_log.clear()
 make_label("模擬戦",Vector2(0,8),Vector2(480,28),18).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 make_label("味方 3人  vs  敵 2体",Vector2(0,38),Vector2(480,20),12).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 make_button("攻撃",Vector2(22,224),Vector2(78,38),func(): battle_action("攻撃"))
 make_button("魔法",Vector2(112,224),Vector2(78,38),func(): battle_action("魔法"))
 make_button("アイテム",Vector2(202,224),Vector2(78,38),func(): battle_action("アイテム"))
 make_button("防御",Vector2(292,224),Vector2(78,38),func(): battle_action("防御"))
 make_button("逃げる",Vector2(382,224),Vector2(78,38),func(): finish_battle("逃げ切った"))

func battle_action(command: String) -> void:
 if screen!="battle": return
 battle_turn+=1; var damage:=rng.randi_range(13,24) + (4 if command=="魔法" else 0); battle_hp[0]=max(0,battle_hp[0]-damage)
 shake=0.18; queue_redraw(); play_effect(command=="攻撃")
 if battle_hp[0]<=0: finish_battle("勝利！")
 elif battle_turn>=5: finish_battle("戦闘終了")
 else: add_battle_log("%s！ 敵に%dダメージ" % [command,damage])

func add_battle_log(message: String) -> void:
 battle_log.append(message)
 while battle_log.size() > 3: battle_log.pop_front()
 queue_redraw()

func finish_battle(result: String) -> void:
 if screen!="battle": return
 Game.hp=max(1,Game.hp-6); screen="field"; clear_ui(); queue_redraw(); enter_field(); show_toast(result)
 if stress:
  stress_count+=1

func play_effect(attack: bool) -> void:
 var p:=AudioStreamPlayer.new(); add_child(p); p.stream=make_tone(attack); p.finished.connect(p.queue_free); p.play()

func make_tone(attack: bool) -> AudioStreamWAV:
 var wav:=AudioStreamWAV.new(); wav.format=AudioStreamWAV.FORMAT_16_BITS; wav.mix_rate=22050; wav.stereo=false
 var bytes:=PackedByteArray(); var freq:=740.0 if attack else 520.0
 for i in range(3000):
  var phase=float(i)*freq/22050.0; var amp=int(6500.0*(1.0-float(i)/3000.0)*(1.0 if fmod(phase,1.0)<0.5 else -1.0)); bytes.append(amp&255); bytes.append((amp>>8)&255)
 wav.data=bytes; return wav

func start_stress() -> void:
 stress=true; stress_count=0; stress_elapsed=0; enter_field(); call_deferred("stress_step")

func stress_step() -> void:
 if not stress: return
 if stress_count>=200:
  stress=false; show_title(); show_toast("耐久テスト完了: 200回 / %.1f秒" % stress_elapsed); return
 if screen=="field": start_battle()
 if screen=="battle":
  battle_turn=5; finish_battle("自動終了")
 call_deferred("stress_step")

func show_toast(message: String) -> void:
 toast=message; toast_time=1.8; queue_redraw()

func _process(delta: float) -> void:
 if screen=="field" and overlay=="":
  var direction:=Vector2.ZERO
  if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A): direction.x-=1
  if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D): direction.x+=1
  if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W): direction.y-=1
  if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S): direction.y+=1
  for pressed_direction in dpad_touches.values():
   if pressed_direction == "left": direction.x-=1
   if pressed_direction == "right": direction.x+=1
   if pressed_direction == "up": direction.y-=1
   if pressed_direction == "down": direction.y+=1
  if direction.length()>0: Game.player_pos=(Game.player_pos+direction.normalized()*100*delta).clamp(Vector2(24,50),Vector2(456,218))
  for i in range(npcs.size()):
   if rng.randf()<delta*0.25: npcs[i]=(npcs[i]+Vector2(rng.randf_range(-12,12),rng.randf_range(-8,8))).clamp(Vector2(24,50),Vector2(456,218))
 if stress: stress_elapsed+=delta
 if toast_time>0: toast_time-=delta; if toast_time<=0: toast=""
 if shake>0: shake=max(0,shake-delta); queue_redraw()
 var vp=get_viewport_rect().size; orientation_prompt.visible=vp.x<vp.y
 if Input.is_action_just_pressed("ui_cancel") and screen=="field": if overlay!="": close_overlay()
 queue_redraw()

func _draw() -> void:
 if screen=="field": draw_field()
 elif screen=="battle": draw_battle()
 else: draw_rect(Rect2(0,0,480,270),Color("101a2b"))
 if screen=="title":
  var viewport_size := get_viewport_rect().size
  draw_string(FONT,Vector2(8,viewport_size.y-6),"VIEWPORT %dx%d" % [int(viewport_size.x),int(viewport_size.y)],HORIZONTAL_ALIGNMENT_LEFT,-1,10,Color.WHITE)
 if screen=="battle" and shake>0: pass
 draw_string(FONT,Vector2(430,14),"FPS %d" % Engine.get_frames_per_second(),HORIZONTAL_ALIGNMENT_LEFT,-1,10,Color.WHITE)
 if stress: draw_string(FONT,Vector2(8,24),"耐久 %d/200  %.1f秒" % [stress_count,stress_elapsed],HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color.WHITE)
 if toast_time>0: draw_rect(Rect2(40,54,400,28),Color(0.04,0.05,0.08,0.9)); draw_string(FONT,Vector2(52,73),toast,HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color.WHITE)

func draw_field() -> void:
 draw_rect(Rect2(0,0,480,270),Color("477e54"))
 for y in range(0,225,16):
  for x in range(0,480,16): draw_texture_rect_region(TILE,Rect2(x,y,16,16),Rect2(0,0,16,16))
 # elevation layer: raised violet terrace and a traversable stair ramp
 draw_rect(Rect2(256,64,160,80),Color("68639a")); draw_rect(Rect2(272,78,128,48),Color("7973ad"))
 for i in range(5): draw_rect(Rect2(224+i*8,112+i*5,16,5),Color("b99b5f"))
 # decorative layer: school wall, trees, flowers
 draw_rect(Rect2(0,42,480,10),Color("dbcba5")); draw_rect(Rect2(0,52,480,4),Color("574633"))
 for pt in [Vector2(44,82),Vector2(440,188),Vector2(200,90)]:
  draw_circle(pt,10,Color("315c3a")); draw_rect(Rect2(pt.x-3,pt.y+4,6,10),Color("795038"))
 for n in npcs: draw_character(n,1)
 draw_character(Game.player_pos,0)
 for direction in DPAD_RECTS:
  var color := Color(0.35,0.45,0.65,0.75) if dpad_touches.values().has(direction) else Color(0.05,0.06,0.09,0.55)
  var rect: Rect2 = DPAD_RECTS[direction]
  draw_rect(rect,color)
  draw_string(FONT,rect.position+Vector2(13,31),DPAD_GLYPHS[direction],HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color.WHITE)
 draw_rect(Rect2(0,225,480,45),Color(0.06,0.08,0.12,0.95))
 draw_string(FONT,Vector2(12,246),"%s   HP %d  MP %d" % [Game.player_name,Game.hp,Game.mp],HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color.WHITE)

func draw_character(pos: Vector2, index: int) -> void:
 var rect:=Rect2(pos.x-8,pos.y-16,16,16)
 draw_texture_rect_region(HERO,rect,Rect2(index*16,0,16,16))

func draw_battle() -> void:
 draw_rect(Rect2(0,0,480,270),Color("18263b")); draw_rect(Rect2(0,145,480,76),Color("35533f"))
 draw_circle(Vector2(90,148),18,Color("5c984b")); draw_circle(Vector2(390,150),23,Color("a35a65"))
 draw_texture_rect_region(ENEMY,Rect2(342,122,40,40),Rect2(0,0,16,16)); draw_texture_rect_region(ENEMY,Rect2(394,130,32,32),Rect2(16,0,16,16))
 for i in range(3): draw_texture_rect_region(HERO,Rect2(44+i*40,128,24,24),Rect2(i*16,0,16,16))
 draw_string(FONT,Vector2(155,76),"敵 HP %d     手番 %d" % [battle_hp[0],battle_turn+1],HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color.WHITE)
 draw_rect(Rect2(164,91,150,10),Color("793e4a")); draw_rect(Rect2(164,91,150*float(battle_hp[0])/100.0,10),Color("d85d6b"))
 draw_rect(Rect2(28,166,424,48),Color(0.04,0.05,0.08,0.88))
 for i in range(battle_log.size()): draw_string(FONT,Vector2(40,181+i*14),battle_log[i],HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color.WHITE)

func _notification(what: int) -> void:
 if what==NOTIFICATION_WM_CLOSE_REQUEST: Game.save_game(true)
