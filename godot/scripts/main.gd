extends Control
const Runner = preload("res://scripts/core/event_runner.gd")
const Battle = preload("res://scripts/core/battle_core.gd")
const DQWindow = preload("res://scripts/ui/dq_window.gd")
const FacilityMenu = preload("res://scripts/ui/facility_menu.gd")
const FieldCommand = preload("res://scripts/ui/field_command.gd")
const QuestLog = preload("res://scripts/core/quest_log.gd")
const Campus = preload("res://scripts/core/campus.gd")
const Story = preload("res://scripts/core/story.gd")
const AmbientTalk = preload("res://scripts/ui/ambient_talk.gd")
const SpellFx = preload("res://scripts/ui/spell_fx.gd")
const Electives = preload("res://scripts/core/electives.gd")
const Gear = preload("res://scripts/core/gear.gd")
const FreePeriod = preload("res://scripts/core/free_period.gd")
const LevelUp = preload("res://scripts/core/level_up.gd")
const Encounter = preload("res://scripts/core/encounter.gd")
const ForestLayout = preload("res://scripts/modes/forest_layout.gd")
const BUILD_ID = "review4-fixes-20261210"
const RescueBattle = preload("res://scripts/ui/rescue_battle.gd")
const BattleTransition = preload("res://scripts/ui/battle_transition.gd")
const StatusIcon = preload("res://scripts/ui/status_icon.gd")
var root_box: VBoxContainer
var mode_layer: Control
var ui_layer: CanvasLayer
var system_layer: CanvasLayer
var runner: Node
var dialogue_box: PanelContainer
var dialogue_body: Label
var dialogue_full_text := ""
var dialogue_visible_chars := 0.0
# Pages of the current line (long lines are split to fit the window) and the page being shown.
var dialogue_pages: Array[String] = []
var dialogue_page := 0
var _dialogue_tap_frame := -1
# Conversation window: top edge at 58% of the 480x270 screen, text width and height that fit 3 lines.
const DIALOGUE_TOP := .58
const DIALOGUE_TEXT_WIDTH := 418.0
const DIALOGUE_TEXT_HEIGHT := 72.0
var battle_core
var rescue: Node # the story fight on the way back from the golem (slice 3.41)
# True while the screen is closing into a battle or changing out of one (slice 3.21).
var battle_changing := false
var battle_transition: CanvasLayer
var _transition_token := 0
# The screen follows the blows, not the rules: HP a target still shows until its blow lands, and that blow.
var battle_held_hp: Dictionary = {}
var battle_impact: Callable
var battle_impact_left := 0.0
var battle_cast_spell := "" # the spell of the action being shown ("" for blows, items and enemies)
const BATTLE_FIREBALL_SECONDS := 0.7
const BATTLE_AURA_STRENGTH := 1.8
const BATTLE_HEAL_STRENGTH := 1.8
const BATTLE_CAST_STRENGTH := 1.6
const BATTLE_BLOW_TAIL := 0.5 # how long the burst and the afterglow stay once the blow has landed
const BATTLE_SHAPE_SECONDS := 1.1 # shorter than in a lesson: over before the next line of the round
var battle_names: Array[String] = []
var battle_win := false
var battle_flee_allowed := false
# Slice 3.47: the fight of the tournament (win condition type "tournament"): a loss is not game over, it ends the match.
var battle_tournament := false
var battle_trek := false # slices 3.59b2/c: a story fight on the way home (the swarm, the elder treant)
var battle_year_end_exam := false
var battle_actor_cursor := 0
var forest_steps := 0
var sleeping := false
# True until the first tap on the title screen (web only).
var audio_gate := OS.has_feature("web")
var route_test := false
var route_failures := 0
var route_visited: Array[String] = []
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
var battle_enemy_name_labels: Array = [] # slice 4.30: the enemy's name, coloured by its HP (DQ-late style)
var battle_enemy_name_pos: Array = [] # slice 4.31: where each name sits, so the status icon can join it
var battle_enemy_feet: Array = [] # slice 4.32: each enemy's ground line, for laying the group out again
var battle_enemy_name_w: Array = []
var battle_enemy_shadows: Array = []
var battle_status_labels: Array = []
var battle_hp_bars: Array = []
var battle_mp_bars: Array = []
var battle_party_icons: Array = [] # one row in each status window (slice 3.55)
var battle_enemy_icons: Array = [] # one grid under each enemy's name
var battle_message_label: Label
var battle_log_panel: PanelContainer
var battle_stage: Control
var battle_rain: CPUParticles2D
var battle_markers: Array[Label] = []
var battle_actor_id := ""
var battle_turn_actor := ""
var battle_pending_command: Dictionary = {}
var battle_round_events: Array = []
var battle_fled := false
var battle_return_area := "out_front"
var battle_return_cell := Vector2i(18,17)
var facility: Node
var field_command: Node
# NPC-to-NPC talk (ambient_talk.gd), the conversation-window queue for it, and chapter 1 triggers.
var ambient: Node
var talk_queue: Array = []
var talk_done: Callable
var fade_curtain: ColorRect
var trigger_list: Array = []
# One class a visit: the classroom whose elective event has run (taken or turned down) does not start it again until
# the player leaves the room (not saved). elective_attended is set when a class was taken there: the desk is closed too.
var elective_declined := ""
var elective_attended := ""
# Battle layout (480x270, slice 3.10): status windows in a row across the top, enemies centred
# on the stage with their feet on BATTLE_GROUND_Y, party backs standing just above the command
# window, and below BATTLE_BOTTOM_Y the command window (left) and the log window (right).
# Enemy art is drawn at native size (pixel art), so positions are feet-based, not scaled.
const BATTLE_GROUND_Y := 148
const BATTLE_ENEMY_TOP_Y := 72.0 # no enemy picture may reach above this: the party windows sit at y 4..50, and down to y 69 while they hold status icons
const BATTLE_ENEMY_CENTER_X := 240.0
const BATTLE_ENEMY_SPACING := 80.0
const BATTLE_FLYING_LIFT := 8
const BATTLE_NAME_Y := 150
const BATTLE_PARTY_SIZE := Vector2(48,72) # the 24x36 back picture at a whole 2x
const BATTLE_PARTY_FEET_Y := 216
const BATTLE_PARTY_TOP := BATTLE_PARTY_FEET_Y - 72
const BATTLE_PARTY_CENTER_X := 232.0
const BATTLE_PARTY_SPACING := 127.0
const BATTLE_STATUS_RECT_Y := 4
const BATTLE_STATUS_RECT_SIZE := Vector2(146, 46)
const BATTLE_STATUS_SPACING := 159
const BATTLE_WINDOW_ALPHA := 0.72
const BATTLE_BOTTOM_Y := 220
const BATTLE_COMMAND_RECT := Rect2(8,BATTLE_BOTTOM_Y,464,46)
const BATTLE_LOG_RECT := Rect2(8,BATTLE_BOTTOM_Y,464,46)
# The spell list alone grows upward from the command window: three columns, up to this many rows in sight.
const BATTLE_SPELL_COLUMNS := 3
const BATTLE_SPELL_ROWS := 3
# The screen tint of a blow by element (others: the water blue).
const BATTLE_TINTS := {"fire":Color(1.0,0.25,0.12,0.22),"water":Color(0.2,0.5,1.0,0.22),"ice":Color(0.65,0.92,1.0,0.26),"wind":Color(0.45,1.0,0.55,0.2),"thunder":Color(1.0,0.95,0.35,0.26)}
const BATTLE_STAT_NAMES := {"attack":"こうげきりょく","defense":"しゅびりょく","mdef":"まほうぼうぎょ","speed":"すばやさ","magic":"まりょく"}
const BATTLE_FLYING_ENEMIES := ["enemy.thorn_bird"]
const BATTLE_ART_DIR := "res://assets/battle_sfc/"
func _ready() -> void:
	var jp_font = load("res://fonts/DotGothic16-Regular.ttf")
	if jp_font != null:
		ThemeDB.fallback_font = jp_font
		ThemeDB.fallback_font_size = 16
		theme = load("res://fonts/theme.tres")
	SaveManager.position_provider=hero_position
	mode_layer=$ModeLayer; ui_layer=$UILayer; system_layer=$SystemLayer
	SceneRouter.mode_requested.connect(_on_mode); runner=Runner.new(); add_child(runner); runner.say.connect(_show_say); runner.choice_requested.connect(_show_choice); runner.battle_requested.connect(_enter_battle); runner.finished.connect(_on_event_finished)
	runner.goto_requested.connect(_on_goto_requested); runner.sleep_requested.connect(_on_sleep_requested); runner.actor_enter_requested.connect(_on_actor_enter_requested)
	runner.gather_requested.connect(_on_gather_requested)
	runner.arena_entrance_requested.connect(_on_arena_entrance_requested)
	runner.together_requested.connect(func(): if is_instance_valid(field_map): field_map.rebuild_party())
	runner.caption_requested.connect(_on_caption_requested); runner.days_requested.connect(_on_days_requested)
	runner.fade_requested.connect(_on_fade_requested); runner.stage_clear_requested.connect(_on_stage_clear_requested); runner.bgm_requested.connect(_on_bgm_requested)
	runner.stage_requested.connect(_on_stage_requested); runner.fx_requested.connect(_on_fx_requested); runner.movie_requested.connect(_on_movie_requested)
	runner.level_up_requested.connect(func(reports: Array): show_level_ups(reports,runner.async_done))
	ambient=AmbientTalk.new(); ambient.main=self; add_child(ambient)
	facility=FacilityMenu.new(); facility.main=self; add_child(facility)
	field_command=FieldCommand.new(); field_command.main=self; add_child(field_command)
	battle_transition=BattleTransition.new(); add_child(battle_transition)
	rescue=RescueBattle.new(); rescue.main=self; add_child(rescue)
	show_title()
	route_test=OS.get_cmdline_user_args().has("--route-test")
	runner.instant=route_test
	if route_test: call_deferred("_run_route_test")
func _clear() -> void:
	field_controls.clear()
	for c in mode_layer.get_children(): c.queue_free()
	for c in system_layer.get_children(): c.queue_free()
	for c in ui_layer.get_children(): if c != dialogue_box: c.queue_free()
	field_map=null
	battle_stage=null
	battle_rain=null
	battle_message_label=null
	battle_log_panel=null
	var scroll=ScrollContainer.new(); scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED; ui_layer.add_child(scroll)
	root_box=VBoxContainer.new(); root_box.size_flags_horizontal=Control.SIZE_EXPAND_FILL; root_box.size_flags_vertical=Control.SIZE_EXPAND_FILL; root_box.add_theme_constant_override("separation",5); root_box.alignment=BoxContainer.ALIGNMENT_CENTER; scroll.add_child(root_box)
func _setup_field_map(area: Variant, spawn: Vector2i = Vector2i(-1,-1)) -> void:
	field_controls.clear(); elective_declined=""; elective_attended=""; autosave_clock=0.0
	var MapScript=load("res://scripts/modes/field_map.gd"); field_map=MapScript.new(); field_map.z_index=-1; field_map.blocker=_field_blocked; field_map.interacted.connect(_on_field_interaction); field_map.encounter.connect(_on_field_encounter); field_map.transition_requested.connect(_on_field_transition); field_map.moved.connect(_check_triggers); field_map.npc_provider=Callable(ambient,"plan"); field_map.event_running=_event_running; mode_layer.add_child(field_map); field_map.setup(area,spawn); AudioManager.play_track(AudioManager.area_track(str(area))) # in the tree first: setup reads GameState
	for spec in [["上","up",Vector2(42,168)],["左","left",Vector2(8,202)],["右","right",Vector2(76,202)],["下","down",Vector2(42,236)]]:
		var b=Button.new(); b.text=spec[0]; b.position=spec[2]; b.size=Vector2(40,30); b.focus_mode=Control.FOCUS_NONE; DQWindow.apply(b); b.button_down.connect(func(): if is_instance_valid(field_map): field_map.press_direction(spec[1])); b.button_up.connect(func(): if is_instance_valid(field_map) and field_map.held_direction==spec[1]: field_map.held_direction=""); system_layer.add_child(b); field_controls.append(b)
	var a=Button.new(); a.text="話す"; a.position=Vector2(414,218); a.size=Vector2(54,42); a.focus_mode=Control.FOCUS_NONE; DQWindow.apply(a); a.pressed.connect(func(): if is_instance_valid(field_map): field_map.interact()); system_layer.add_child(a); field_controls.append(a)
	var command=Button.new(); command.text="コマンド"; command.position=Vector2(2,2); command.size=Vector2(64,22); command.focus_mode=Control.FOCUS_NONE; DQWindow.apply(command); command.pressed.connect(func(): if can_open_command(): show_menu()); system_layer.add_child(command); field_controls.append(command)
	place_label=Label.new(); place_label.name="PlaceLabel"; place_label.position=Vector2(124,252); place_label.size=Vector2(280,16); place_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; place_label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	place_label.add_theme_font_size_override("font_size",10); place_label.add_theme_color_override("font_outline_color",Color.BLACK); place_label.add_theme_constant_override("outline_size",4); system_layer.add_child(place_label); field_controls.append(place_label)
	_show_place(str(field_map.area_id))

# Where you are: the name at the bottom edge at all times, plus a band for a few seconds on entering an area
# (not when the same area is rebuilt after an event or a battle).
var place_label: Label
var place_banner: PanelContainer
var place_shown := ""
func _show_place(area: String) -> void:
	if is_instance_valid(place_label): place_label.text="現在地：%s" % Campus.area_name(area)
	if area==place_shown or route_test: return
	place_shown=area
	if is_instance_valid(objective_banner): objective_banner.hide()
	if is_instance_valid(place_banner): place_banner.queue_free()
	place_banner=DQWindow.box(ui_layer,Rect2(),0.85); place_banner.name="PlaceBanner"; place_banner.mouse_filter=Control.MOUSE_FILTER_IGNORE
	place_banner.anchor_left=.5; place_banner.anchor_right=.5; place_banner.grow_horizontal=Control.GROW_DIRECTION_BOTH; place_banner.offset_top=56
	var title:=Label.new(); title.text=Campus.area_name(area); title.mouse_filter=Control.MOUSE_FILTER_IGNORE; place_banner.add_child(title)
	var tween:=place_banner.create_tween(); tween.tween_interval(2.4); tween.tween_property(place_banner,"modulate:a",0.0,0.4); tween.tween_callback(place_banner.queue_free)

func _event_running() -> bool: return runner.active

func _restore_controls() -> void:
	# Controls come back only when no event, sleep or conversation window is open (R7).
	if runner.active or sleeping or dialogue_box != null or battle_changing: return
	if is_instance_valid(field_map): field_map.reset_spacing()
	for control in field_controls: control.show()

func _field_blocked() -> bool:
	return runner.active or sleeping or battle_changing or dialogue_box != null

func _on_event_finished(event_id: String) -> void:
	ambient.cooldown=AmbientTalk.COOLDOWN_SECONDS
	if event_id=="opening_arrival":
		# The arrival event ended under a black fade: cut to the hall, lift the curtain, begin the ceremony.
		fade_curtain=null
		_clear(); ambient.reset(); _setup_field_map("hall_main",Vector2i(15,9))
		var dark:=_make_curtain(); dark.modulate.a=1.0
		var lift:=create_tween(); lift.bind_node(dark); lift.tween_property(dark,"modulate:a",0.0,0.8); lift.tween_callback(dark.queue_free)
		runner.run("opening")
		return
	if event_id=="opening":
		runner.run("tour")
		return
	# Tour ends with the dorm talk (R5): the event that follows is started here, not by a trigger.
	if event_id=="tour":
		if is_instance_valid(field_map): field_map.setup(field_map.area_id,field_map.cell) # the guide has left
		runner.run("m1_meet_dorm")
		return
	if event_id.begins_with("tournament_round") and GameState.data.flags.get("ch01.tournament_done",false):
		await _fade_to("out_front",Vector2i(20,7))
		_announce_objective()
		return
	if event_id=="exam_year1" and GameState.data.flags.get("ch01.year_end_exam_passed",false):
		runner.run("year1_end")
		return
	# Slice 3.59d: after the talk in the infirmary Mira announces the year-end exam.
	if event_id=="bond_end":
		runner.run("bond_exam_notice")
		return
	if event_id=="year1_end":
		SceneRouter.go("chapter1_end")
		return
	# After an elective event, whatever came of it, the room is quiet. The free-period announcement (in the element
	# classroom) counts the same way, so the element class is not offered right on top of it.
	if is_instance_valid(field_map) and (event_id=="free_start" or event_id.begins_with("elective_")):
		elective_declined=field_map.area_id
		if runner.elective_learned: elective_attended=field_map.area_id
	# Rebuild the map so NPCs, followers and the golem match the new story state.
	if is_instance_valid(field_map): field_map.setup(field_map.area_id,field_map.cell)
	_restore_controls()
	_announce_objective()

# What to do next, shown for a few seconds whenever an event changes it (slice 3.16). The same text stays
# available in the command window and on the map.
var objective_banner: PanelContainer
var objective_announced := ""
func _announce_objective() -> void:
	if route_test or not is_instance_valid(field_map): return
	var flags: Dictionary=GameState.data.flags
	var text: String=Campus.objective(flags,int(GameState.data.day),GameState.data.quests,GameState.data.party).text
	# In the free period the progress follows on a second line, so a step forward shows even when the next objective
	# stays the same.
	var progress: String="\n"+FreePeriod.summary(flags,GameState.data.quests) if FreePeriod.active(flags) else ""
	if text+progress==objective_announced: return
	objective_announced=text+progress
	hide_banners()
	objective_banner=DQWindow.box(ui_layer,Rect2(),0.9); objective_banner.name="ObjectiveBanner"; objective_banner.mouse_filter=Control.MOUSE_FILTER_IGNORE
	objective_banner.anchor_left=.02; objective_banner.anchor_right=.98; objective_banner.offset_top=30
	var label:=Label.new(); label.text="次の目的：%s%s" % [text,progress]; label.autowrap_mode=TextServer.AUTOWRAP_ARBITRARY; label.add_theme_font_size_override("font_size",11); label.mouse_filter=Control.MOUSE_FILTER_IGNORE; objective_banner.add_child(label)
	var tween:=objective_banner.create_tween(); tween.tween_interval(6.0); tween.tween_property(objective_banner,"modulate:a",0.0,0.4); tween.tween_callback(objective_banner.queue_free)

# The top banners give way to any window.
func hide_banners() -> void:
	if is_instance_valid(place_banner): place_banner.hide()
	if is_instance_valid(objective_banner): objective_banner.hide()

# Every cave floor is saved as "cave" (loading starts at the B1 entrance), so the save format is unchanged.
func _location_for(area: String) -> String:
	if area.begins_with("cave"): return "cave"
	return "forest" if ForestLayout.is_forest(area) else "school"

func _on_field_transition(area: String, spawn: Vector2i) -> void:
	if field_transitioning: return
	var guard_key:=""
	if area=="forest" and not GameState.data.flags.get("ch01.exam_announced",false): guard_key="guard.forest"
	if area=="cave" and not GameState.data.flags.get("ch01.practical_briefed",false): guard_key="guard.cave"
	elif area=="cave" and Campus.healing_lesson_due(GameState.data.flags): guard_key="guard.cave_heal"
	# The arena opens on foot only once the year-end exam has been announced (review r2 #22).
	if area=="arena" and not GameState.data.flags.get("ch01.year_end_notice_done",false): guard_key="guard.arena"
	# 第1寮2F: the girls' wing opens after the practical briefing (design 2-8-5, No.71); room 210 after the lesson (No.107).
	if area=="d1_2w" and field_map.area_id=="d1_f2" and not GameState.data.flags.get("ch01.practical_briefed",false): guard_key="guard.girls"
	if area=="d1_210" and not GameState.data.flags.get("ch01.lesson_done",false): guard_key="guard.room210"
	if area=="d1_228": guard_key="guard.room228" # the room opens with a later chapter's quest (design 3-2 No.125)
	if guard_key!="":
		field_map.cell-=field_map.facing; field_map.history.pop_front(); field_map.complete_transition(); _say_once("",DataDB.text(guard_key)); return
	var from_area: String = field_map.area_id
	# Slice 3.41: the forest cannot be left before the story on the way back has happened (a save loaded at the
	# entrance is one step from the edge, short of the trigger).
	if from_area=="forest" and area=="out_east" and _rescue_due():
		field_map.cell-=field_map.facing; field_map.history.pop_front(); field_map.complete_transition(); runner.run("forest_return"); return
	await _fade_to(area,spawn)
	if from_area=="cave" and area=="out_front" and GameState.data.flags.get("ch01.cave_done",false) and not GameState.data.flags.get("ch01.cave_return_talked",false):
		runner.run("cave_return")
	_check_triggers()

func _make_curtain() -> ColorRect:
	var curtain=ColorRect.new(); curtain.color=Color.BLACK; curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); curtain.modulate.a=0; ui_layer.add_child(curtain)
	return curtain

func _fade_to(area: String, spawn: Vector2i, transfer := false) -> void:
	# Review r5 #3: the screen can be cleared (title, a new scene, test teardown) while a fade is
	# waiting, which left field_map Nil here. Bail out quietly instead of erroring.
	if not is_instance_valid(field_map): return
	field_transitioning=true
	for control in field_controls: control.hide()
	var curtain=_make_curtain()
	var fade=create_tween(); fade.tween_property(curtain,"modulate:a",1.0,0.25); await get_tree().create_timer(0.3).timeout
	if not is_instance_valid(field_map):
		if is_instance_valid(curtain): curtain.queue_free()
		field_transitioning=false; return
	field_map.setup(area,spawn)
	if transfer:
		field_map.facing=Vector2i.UP # arrives looking at the device; the party trails out behind
		field_map.play_transfer_fx(spawn,false)
	if area!=elective_declined: elective_declined=""; elective_attended=""
	AudioManager.play_track(AudioManager.area_track(area))
	field_map.pending_transition=true
	_show_place(area)
	GameState.data.location=_location_for(area)
	var in_tween=create_tween(); in_tween.tween_property(curtain,"modulate:a",0.0,0.25); await get_tree().create_timer(0.3).timeout
	if is_instance_valid(curtain): curtain.queue_free()
	if not is_instance_valid(field_map): field_transitioning=false; return
	field_map.complete_transition(); field_transitioning=false
	_restore_controls()
	# slice462 (R15): entering a dungeon floor autosaves, so a wipe deep inside does not send the player
	# back to the last manual save. Campus and town transitions never trigger it.
	if _location_for(area) != "school" and not route_test:
		if SaveManager.save_slot("save_auto"): _note("記録した")
	# slice450: arriving at a survey quest's target area completes it.
	if not route_test:
		for message in QuestLog.record_area(GameState.data, area, FacilityMenu.all_quests()):
			_note(message)

# Slice 3.34: the transfer devices. Usable only while the field is free (no event, talk, command window, walk or
# transition); the list shows the other five places and "やめる".
func _show_transfer_menu() -> void:
	if route_test or field_transitioning or field_map.walking or field_map.pending_transition or field_command.is_open() or not can_open_command() or _field_blocked(): return
	hide_banners()
	for control in field_controls: control.hide()
	var here: String=field_map.area_id
	dialogue_box=DQWindow.box(ui_layer); dialogue_box.name="TransferMenu"; dialogue_box.anchor_left=.2; dialogue_box.anchor_right=.8; dialogue_box.anchor_top=.1; dialogue_box.anchor_bottom=.9
	var v=VBoxContainer.new(); dialogue_box.add_child(v); var title=Label.new(); title.text="転移魔法装置　どこへ行く？"; v.add_child(title)
	for area in field_map.TRANSFER_AREAS:
		if area==here: continue
		var button=Button.new(); button.name="Go_"+area; button.text=field_map.TRANSFER_NAMES[area]; DQWindow.apply(button)
		button.pressed.connect(func(): _close_transfer_menu(); _transfer_to(area)); v.add_child(button)
	var cancel=Button.new(); cancel.name="Go_cancel"; cancel.text="やめる"; DQWindow.apply(cancel)
	cancel.pressed.connect(func(): _close_transfer_menu(); _restore_controls()); v.add_child(cancel)

func _close_transfer_menu() -> void:
	if dialogue_box: dialogue_box.queue_free(); dialogue_box=null

func _transfer_to(area: String) -> void:
	if field_transitioning or not is_instance_valid(field_map) or not field_map.TRANSFER_CELLS.has(area): return
	field_transitioning=true # nothing else may start while the party is in the light
	field_map.pending_transition=true
	AudioManager.sfx("warp")
	for control in field_controls: control.hide()
	await field_map.play_transfer_fx(field_map.cell,true).finished
	field_transitioning=false
	await _fade_to(area,field_map.transfer_arrival(area),true)
	_check_triggers()

func _on_goto_requested(area: String, spawn: Vector2i) -> void:
	if route_test:
		route_visited.append(area)
		if is_instance_valid(field_map): field_map.setup(area,spawn)
		GameState.data.location=_location_for(area)
	else:
		await _fade_to(area,spawn)
	runner.async_done()

# Slice 3.44: weeks pass off screen (the holidays): the days count on and everyone is rested.
func _on_days_requested(days: int) -> void:
	_advance_day(days)
	runner.async_done()

# Slice 3.44: a line in the middle of the dark screen (the curtain of a fade). It takes no input and goes by itself.
func _on_caption_requested(text: String, seconds: float) -> void:
	if not route_test:
		# A caption that raises its own curtain (no fade-to-black before it in the script) must also
		# lower it again, or the screen stays black after the event (tournament loss path, 2026-12-04).
		var own_curtain := not is_instance_valid(fade_curtain)
		if own_curtain: fade_curtain=_make_curtain(); fade_curtain.modulate.a=1.0
		hide_banners()
		var label:=Label.new(); label.name="Caption"; label.text=text; label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER; label.mouse_filter=Control.MOUSE_FILTER_IGNORE
		fade_curtain.add_child(label)
		await get_tree().create_timer(seconds).timeout
		if is_instance_valid(label): label.queue_free()
		if own_curtain and is_instance_valid(fade_curtain):
			var curtain: ColorRect=fade_curtain
			var tween:=create_tween(); tween.tween_property(curtain,"modulate:a",0.0,0.5)
			await get_tree().create_timer(0.55).timeout
			if is_instance_valid(curtain): curtain.queue_free()
			if fade_curtain==curtain: fade_curtain=null
	runner.async_done()

func _advance_day(days := 1) -> void:
	GameState.data.day+=days
	GameState.heal_party()
	if is_instance_valid(field_map): field_map.setup(field_map.area_id,field_map.cell)

const SLEEP_DARK_SECONDS := 6.5
func _on_sleep_requested() -> void:
	if route_test:
		_advance_day()
	else:
		sleeping=true
		for control in field_controls: control.hide()
		var curtain=_make_curtain()
		var fade=create_tween(); fade.tween_property(curtain,"modulate:a",1.0,0.5); AudioManager.play_track("sleep"); await get_tree().create_timer(0.8).timeout
		_advance_day()
		await get_tree().create_timer(SLEEP_DARK_SECONDS).timeout # the lullaby plays in the dark
		AudioManager.wake_to(AudioManager.area_track(str(field_map.area_id))) # the music of the area again, with the morning
		var in_tween=create_tween(); in_tween.tween_property(curtain,"modulate:a",0.0,0.5); await get_tree().create_timer(0.55).timeout
		curtain.queue_free(); sleeping=false
		_restore_controls()
	runner.async_done()

func _on_actor_enter_requested(actor: String, from: Vector2i, to: Vector2i, face: String, leaves: bool) -> void:
	if not route_test: await field_map.spawn_actor(actor,from,to,face,leaves).finished
	runner.async_done()

# The party walks to its places for a scene. One frame first: after a new map or a battle the party sprites and
# the stage are set up deferred.
func _on_gather_requested(spec: Dictionary) -> void:
	if not route_test:
		for control in field_controls: control.hide()
		await get_tree().process_frame
		if is_instance_valid(field_map):
			var walk: Tween=field_map.gather(spec)
			if walk!=null: await walk.finished
	runner.async_done()

func _on_arena_entrance_requested(who: String) -> void:
	if not route_test and is_instance_valid(field_map): await field_map.arena_entrance(who).finished
	runner.async_done()

# Deferred: on a new map the party sprites are built deferred too, and they must exist first.
func _on_stage_requested(id: String, override: Dictionary) -> void:
	if is_instance_valid(field_map): field_map.apply_stage.call_deferred(field_map.merged_stage(DataDB.files.get("stages/%s.json" % id,{}),override))

func _on_fx_requested(kind: String, from: String, to: String, power: float) -> void:
	if not route_test and is_instance_valid(field_map): await field_map.play_fx(kind,from,to,power).finished
	runner.async_done()

# Slice 4.25: a fullscreen sidecar movie inside an event (the airship crash). On the web the picture plays with
# its own sound; anywhere else (or if it cannot start) the fallback fx runs, so the scene never stalls.
func _on_movie_requested(src: String, failsafe: float, fallback_fx: String) -> void:
	var shown := false
	var IntroMovie = preload("res://scripts/ui/intro_movie.gd")
	if not route_test and IntroMovie.available():
		var track := AudioManager.current_track
		AudioManager.stop_bgm()
		var movie: Node = IntroMovie.new(); add_child(movie)
		shown = await movie.play_sidecar(src, failsafe)
		movie.queue_free()
		if not shown and track != "": AudioManager.play_track(track)
	if not shown and not route_test and fallback_fx != "" and is_instance_valid(field_map): await field_map.play_fx(fallback_fx,"hero","",1.0).finished
	runner.async_done()

func _on_field_interaction(kind: String, id: String) -> void:
	var flags: Dictionary = GameState.data.flags
	match kind:
		"classroom":
			var event:=_mira_event()
			if event!="": runner.run(event)
			elif field_map.npc_sprites.any(func(e): return e.kind=="teacher_mira"): _talk_mira() # an empty desk says nothing
		"cave_teacher":
			if not flags.get("ch01.cave_done",false): runner.run("cave_done")
			else: _say_once("ミラ先生",DataDB.text("cave.waiting"))
		"transfer": _show_transfer_menu()
		"airship": # slice 3.44: the gate of the large airship
			if flags.get("ch01.second_term",false): _say_once("",DataDB.text("port.moored"))
			elif flags.get("ch01.term1_done",false): runner.run("departure")
			else: _say_once("",DataDB.text("port.closed"))
		"dorm": runner.run("sleep") # the same event every night: choice, dark, the next day, autosave
		"sign": _say_once("",Campus.sign_text(id,GameState.data.party))
		"infirmary": GameState.heal_party(); _say_once("","ベッドで休んだ。全員の体力と魔力が回復した。")
		"exit": _on_field_transition(id,Vector2i(24,34) if id=="forest" else Vector2i(20,20))
		"chest": _say_once("","（からっぽ）")
		"npc" when id=="sealed_door": _say_once("","扉は封印されている。")
		"boss":
			if flags.get("ch01.exam.passed",false): pass
			elif not flags.get("ch01.exam_announced",false): _say_once("",DataDB.text("exam.sleeping"))
			else: runner.run("exam")
		"board": facility.show_quest_board()
		# Slice 3.47: the device in the second-floor hall starts the tournament once the second term is ready.
		"lab":
			if tournament_waiting(): runner.run("tournament_select")
			else: _say_once("","今は 動いていないようだ。")
		"shop": facility.show_shop()
		"npc":
			var names={"freshman_m":"新入生","freshman_f":"新入生"}
			if id=="npc.madou6" and flags.get("ch01.bond_crashed",false) and not flags.get("ch01.bond_done",false): _say_once("魔導機械六号",DataDB.text("bond.six_stop"))
			# Slice 3.59d: broken in the crash, it is under repair in the guard room until the second year.
			elif id=="npc.madou6" and flags.get("ch01.bond_crashed",false) and GameState.data.year<2: start_talk([{"speaker":"","text":DataDB.text("bond.six_repair")},{"speaker":"魔導機械六号","text":DataDB.text("bond.six_stop")}],Callable())
			elif id.begins_with("npc."): _talk_student(id)
			elif id=="companion_m": _say_once("",DataDB.text("companion.m1.before"))
			elif id=="elena" or id=="headmaster": _talk_fixed(id)
			elif id=="teacher_mira": _talk_mira()
			elif id.begins_with("freshman"): _say_once(names[id],DataDB.text("npc."+id))

# The classroom scene that is due ("" = none). They start by themselves (triggers); the desk starts them too.
func _mira_event() -> String:
	var flags: Dictionary=GameState.data.flags
	if int(GameState.data.day)<2: return ""
	if not flags.get("ch01.lesson_done",false): return "lesson"
	if not flags.get("ch01.practical_briefed",false): return "practical_brief"
	# In the free period the element classroom's desk offers its elective (even after it was turned down).
	if Electives.open(flags): return "" if elective_attended=="cls_01" else "elective_element"
	if flags.get("ch01.cave_done",false) and not flags.get("ch01.exam_announced",false): return "free_start"
	if flags.get("ch01.exam.passed",false) and not flags.get("ch01.report_done",false): return "report"
	return ""

# Slice 3.47: the tournament is announced when the second term is ready and it has not begun.
func tournament_waiting() -> bool:
	var flags: Dictionary=GameState.data.flags
	return flags.get("ch01.term2_ready",false) and not flags.get("ch01.tm_selected",false) and not flags.get("ch01.tournament_done",false)

func _talk_mira() -> void:
	# Slice 3.47: in the arena the judge runs the matches.
	var flags: Dictionary=GameState.data.flags
	if flags.get("ch01.tm_selected",false) and not flags.get("ch01.tournament_done",false) and is_instance_valid(field_map) and field_map.area_id=="arena":
		for round_number in range(1,7):
			var round_flag := "ch01.tm_round%d_done" % round_number
			if not flags.get(round_flag,false):
				runner.run("tournament_round%d" % round_number)
				return
		return
	if flags.get("ch01.bond_done",false) and not flags.get("ch01.year1_done",false) and is_instance_valid(field_map) and field_map.area_id=="arena":
		runner.run("exam_year1")
		return
	if ambient.talk_to("teacher_mira"): return
	if int(GameState.data.day)<2: _say_once("ミラ先生",DataDB.text("lesson.before"))
	elif flags.get("ch01.second_term",false):
		# Slice 3.60: her own line is for the way to the tournament (phase A). Slice 3.65: after that her
		# individual lines of the phase, then the phase pool.
		var phase := Story.term2_phase(flags)
		_say_once("ミラ先生",DataDB.text("term2.mira" if phase=="A" else _term2_key("mira",phase,"teacher")))
	elif flags.get("ch01.report_done",false): _say_once("ミラ先生",DataDB.text("clear.mira"))
	elif flags.get("ch01.exam_announced",false) and not flags.get("ch01.exam.passed",false): _say_once("ミラ先生",DataDB.text("exam.remind"))
	elif FreePeriod.active(flags): _say_once("ミラ先生",DataDB.text("free.mira"))

# Students: a scene they take part in comes first (window), otherwise the next personal line of their stage.
func _talk_student(id: String) -> void:
	if ambient.talk_to(id): return
	var key: String = _npc_line_key(id)
	_say_once(Story.speaker_name(id), DataDB.text(key) if not key.is_empty() else "……")

# Before the second term: the NPC's own line of the first-term stage. From the second term on: see _term2_key.
func _npc_line_key(id: String) -> String:
	var flags: Dictionary = GameState.data.flags
	var phase := Story.term2_phase(flags)
	if phase == "": return ambient.personal_key(id, Story.stage(flags))
	var kind := "teacher" if Story.is_teacher(id) else ("upper" if Story.student_grade(id) >= 2 else "student")
	return _term2_key(id.trim_prefix("npc."), phase, kind)

# Slice 3.65: the NPC's individual lines of the phase (npc2.<id>.<phase>.<n>); without any, the generic pool
# of slice 3.60 (term2pool, lines from ~/workspace/mahou-story-design/npc-dialogue-drafts-term2.md).
func _term2_key(short_id: String, phase: String, kind: String) -> String:
	var key: String = ambient.personal_key("npc2." + short_id, phase)
	return key if key != "" else ambient.personal_key("term2pool." + kind, phase)

func _talk_fixed(id: String) -> void:
	if ambient.talk_to(id): return
	var speaker := "エレナ" if id=="elena" else "アルベルト"
	var phase := Story.term2_phase(GameState.data.flags)
	var key: String = _term2_key(id, phase, "teacher") if phase != "" else "npc.%s.%s.1" % [id, Story.stage(GameState.data.flags)]
	_say_once(speaker, DataDB.text(key))

# A scene in the conversation window: lines go one tap at a time, then on_done runs (ambient.md 3-2).
func start_talk(lines: Array, on_done: Callable) -> void:
	talk_queue=lines.duplicate(); talk_done=on_done
	_next_talk_line()

func _next_talk_line() -> void:
	if talk_queue.is_empty():
		var done: Callable=talk_done; talk_done=Callable()
		if done.is_valid(): done.call()
		return
	var line: Dictionary=talk_queue.pop_front()
	_show_say(str(line.speaker), str(line.text))

# Level ups (slice 3.25): the jingle, then one conversation window for each member who went up, tapped through
# like any other line. on_done runs after the last one, or at once when nobody went up.
func show_level_ups(reports: Array, on_done: Callable) -> void:
	if route_test or reports.is_empty():
		on_done.call(); return
	AudioManager.play_level_up()
	start_talk(reports.map(func(r): return {"speaker":"","text":LevelUp.message(r)}),on_done)

# The same conditions as the trigger "forest_return" in data/triggers/ch01.json.
func _rescue_due() -> bool:
	var flags: Dictionary=GameState.data.flags
	return bool(flags.get("ch01.exam.passed",false)) and not flags.get("ch01.forest_resolved",false) and not flags.get("ch01.report_done",false)

# Chapter 1 triggers (R1): checked after a step or an area entry. Not while an event or a window is open.
func _check_triggers() -> void:
	if route_test or not is_instance_valid(field_map) or runner.active or dialogue_box != null or sleeping or battle_changing or field_transitioning: return
	var event:=_due_trigger()
	if not event.is_empty(): runner.run(event)

# The event of the first trigger that applies where the player is now ("" = none).
func _due_trigger() -> String:
	if trigger_list.is_empty(): trigger_list=DataDB.files.get("triggers/ch01.json",[])
	var flags: Dictionary=GameState.data.flags
	var day:=int(GameState.data.day)
	var here: Vector2i=field_map.cell
	# The one scene with no place of its own (slice 3.23d): the call to the assembly, wherever the last goal of the
	# free period was met. It comes before the triggers of the place.
	if FreePeriod.ready(flags,GameState.data.quests): return "assembly"
	for t in trigger_list:
		if str(t.area)!=field_map.area_id: continue
		if t.has("rect"):
			var r: Array=t.rect
			if here.x<int(r[0]) or here.x>=int(r[0])+int(r[2]) or here.y<int(r[1]) or here.y>=int(r[1])+int(r[3]): continue
		if int(t.get("min_day",1))>day or int(t.get("max_day",999))<day: continue
		if t.has("min_electives") or t.has("max_electives"):
			var taken:=Electives.count(flags)
			if taken<int(t.get("min_electives",0)) or taken>int(t.get("max_electives",99)): continue
		if str(t.event).begins_with("elective_") and elective_declined==field_map.area_id: continue
		var ok:=true
		for f in t.get("require_flags",[]):
			if not flags.get(str(f),false): ok=false
		for f in t.get("forbid_flags",[]):
			if flags.get(str(f),false): ok=false
		if ok: return str(t.event)
	return ""

# Fade op (design O1): a curtain that stays until a fade to clear finishes.
func _on_fade_requested(to: String, seconds: float) -> void:
	if route_test:
		runner.async_done(); return
	if not is_instance_valid(fade_curtain): fade_curtain=_make_curtain()
	var curtain: ColorRect=fade_curtain
	var tween:=create_tween(); tween.tween_property(curtain,"modulate:a",1.0 if to=="black" else 0.0,seconds)
	tween.finished.connect(func():
		if to!="black" and is_instance_valid(curtain): curtain.queue_free(); fade_curtain=null
		runner.async_done())

# Rebuilding the map drops the staged crowd (the same rebuild the end of an event does).
func _on_stage_clear_requested() -> void:
	if is_instance_valid(field_map): field_map.setup(field_map.area_id,field_map.cell)

# BGM op (design O2): an empty track stops the music; the area track comes back on the next map.
func _on_bgm_requested(track: String) -> void:
	if track.is_empty(): AudioManager.stop_bgm()
	else: AudioManager.play_track(track)

func _on_field_encounter() -> void:
	# A story step wins over a random enemy: the battle would rebuild the map before the step ends, and the
	# trigger cell would be left behind unchecked (the cave events must happen in order).
	if not _due_trigger().is_empty(): return
	var list=DataDB.files.get("maps/encounters.json",{}).get(field_map.area_id,[])
	var rng:=RandomNumberGenerator.new(); rng.randomize()
	var ids: Array=Encounter.roll(list,_encounter_group(field_map.area_id),rng)
	if not ids.is_empty(): _enter_battle(ids,{})

func _encounter_group(area: String) -> Dictionary:
	return DataDB.files.get("maps/encounter_groups.json",{}).get(area,{})

func _label(text: String, size := 16) -> Label:
	var l=Label.new(); l.text=text; l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; l.add_theme_font_size_override("font_size",size); root_box.add_child(l); return l
func _button(text: String, cb: Callable) -> Button:
	var b=Button.new(); b.text=text; b.custom_minimum_size=Vector2(280,34); b.focus_mode=Control.FOCUS_ALL; DQWindow.apply(b); b.pressed.connect(cb); root_box.add_child(b)
	if root_box.get_child_count()==1: b.grab_focus()
	return b
func _on_mode(mode: String, _payload: Dictionary) -> void:
	if mode == "school": show_school()
	elif mode == "forest": show_forest()
	elif mode == "cave": show_cave()
	elif mode == "chapter1_end": show_chapter_end()
func show_title() -> void:
	runner.cancel(); rescue.active=false; talk_queue.clear(); talk_done=Callable(); sleeping=false; place_shown=""; objective_announced=""
	_transition_token+=1; battle_changing=false
	if is_instance_valid(battle_transition): battle_transition.cancel()
	if dialogue_box: dialogue_box.queue_free(); dialogue_box=null
	AudioManager.play_track("title")
	_clear(); _label("魔法学校クロニクル",28); _label("ビルド %s" % BUILD_ID,10)
	# A browser plays nothing before the first tap. Without this step that tap is already a menu choice, so the
	# title music could never be heard on the title menu.
	if audio_gate:
		_button("タップしてはじめる",func(): audio_gate=false; show_title())
		return
	_button("はじめから",show_create); _button("つづきから",show_load); _button("セーブ書き出し / 読み込み",show_transfer)
func show_create() -> void:
	# Review r2 #20: only the hero's name is the player's to choose; the companions' names are fixed.
	_clear(); _label("主人公を作成",24)
	_label("主人公の名前を決めてください（8文字まで）。仲間（ベンとクロエ）の名前は変えられません。",12)
	var row=HBoxContainer.new(); row.alignment=BoxContainer.ALIGNMENT_CENTER; root_box.add_child(row); var label=Label.new(); label.text="主人公 名前"; row.add_child(label); var edit=LineEdit.new(); edit.text="アリス"; edit.max_length=8; edit.custom_minimum_size.x=190; row.add_child(edit) # r5 #20: longer names overflow the battle status windows; old saves keep their name as-is
	_label("仲間　ベン",14)
	_label("仲間　クロエ",14)
	_button("入学式へ",func():
		var hero_name=edit.text.strip_edges().left(8) if not edit.text.strip_edges().is_empty() else "アリス"
		GameState.new_game([hero_name,"ベン","クロエ"])
		if route_test:
			_clear(); ambient.reset(); _setup_field_map("hall_main",Vector2i(15,9)); runner.run("opening")
		else: _run_prologue())
	_button("戻る",show_title)
# Slice 4.04: a new game opens with a caption on black (the airship's sound starts under it), the arrival movie, and
# the welcome at the port; then a dark cut to the entrance ceremony. A failed or missing movie only skips the picture.
var prologue_running := false
func _run_prologue() -> void:
	if prologue_running: return
	prologue_running=true
	AudioManager.stop_bgm(); _clear()
	var curtain:=_make_curtain(); curtain.modulate.a=1.0; fade_curtain=curtain
	var label:=Label.new(); label.text=DataDB.text("prologue.caption"); label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER; label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size",20); label.add_theme_color_override("font_color",Color.WHITE); curtain.add_child(label)
	var movie: Node=preload("res://scripts/ui/intro_movie.gd").new(); add_child(movie)
	movie.start_audio()
	await get_tree().create_timer(3.0).timeout
	await movie.play_video()
	movie.cleanup(); movie.queue_free()
	_clear(); ambient.reset(); _setup_field_map("out_port",Vector2i(52,12))
	curtain=_make_curtain(); curtain.modulate.a=1.0; fade_curtain=curtain
	var tween:=create_tween(); tween.bind_node(curtain); tween.tween_property(curtain,"modulate:a",0.0,0.8); tween.tween_callback(curtain.queue_free)
	prologue_running=false
	runner.run("opening_arrival")

func show_school() -> void:
	_clear(); _setup_field_map("out_front"); GameState.data.location="school"
func show_forest() -> void:
	_clear(); _setup_field_map("forest"); GameState.data.location="forest"
func show_cave() -> void:
	_clear(); _setup_field_map("cave"); GameState.data.location="cave"
func show_load() -> void:
	_clear(); _label("つづきから",23)
	var load_slots: Array = []
	for i in 10: load_slots.append("save_manual_%d" % (i + 1))
	load_slots.append("save_auto")
	for slot in load_slots:
		var b=_button(SaveManager.slot_text(slot,"オートセーブ" if slot=="save_auto" else "スロット%d" % int(slot.trim_prefix("save_manual_"))),func(): resume_slot(slot))
		b.custom_minimum_size.y=50
	_button("タイトルへ",show_title)
# Loads a slot and returns to the saved place: the area and cell it was saved at (an old save has none: the
# usual spawn of the area its location names). A bad cell is made safe by the map's setup.
func resume_slot(slot: String) -> void:
	ambient.reset()
	if not SaveManager.load_slot(slot): _toast("このスロットにデータがありません"); return
	var d = GameState.data
	if d.area=="": SceneRouter.go(d.location if d.location in ["forest","cave","school"] else "school"); return
	_clear(); _setup_field_map(d.area,Vector2i(d.cell[0],d.cell[1]))
	field_map.facing={"down":Vector2i.DOWN,"left":Vector2i.LEFT,"right":Vector2i.RIGHT,"up":Vector2i.UP}.get(d.facing,Vector2i.DOWN)
	d.location=_location_for(field_map.area_id)
	SceneRouter.current_mode=d.location
# Slice 3.32: a phone that overheats can drop the game, so the field saves itself every AUTOSAVE_SECONDS of play.
# Not during a battle, an event, a talk, a menu or a transition: it waits for the next moment the field is free.
var AUTOSAVE_SECONDS := 300.0 # a var so a test can shorten it
var autosave_clock := 0.0
func _tick_autosave(delta: float) -> void:
	if route_test or not is_instance_valid(field_map) or not field_map.is_inside_tree(): autosave_clock=0.0; return
	autosave_clock+=delta
	if autosave_clock<AUTOSAVE_SECONDS or not autosave_ready(): return
	autosave_clock=0.0
	if SaveManager.save_slot("save_auto"): _note("記録した")
func autosave_ready() -> bool:
	if not can_open_command() or field_command.is_open() or field_map.walking or field_map.pending_transition or not _field_blocked_free(): return false
	return not field_controls.is_empty() and field_controls[0].visible
func _field_blocked_free() -> bool: return not _field_blocked()
# A small note in the corner that does not take input and fades by itself.
func _note(text: String) -> void:
	var label=Label.new(); label.name="AutosaveNote"; label.text=text; label.position=Vector2(396,4); label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size",10); label.add_theme_color_override("font_outline_color",Color.BLACK); label.add_theme_constant_override("outline_size",4)
	system_layer.add_child(label)
	var tween=label.create_tween(); tween.tween_interval(1.2); tween.tween_property(label,"modulate:a",0.0,0.5); tween.tween_callback(label.queue_free)
func hero_position() -> Dictionary:
	if not is_instance_valid(field_map) or not is_instance_valid(field_map.leader) or field_map.pending_transition: return {}
	var names={Vector2i.DOWN:"down",Vector2i.LEFT:"left",Vector2i.RIGHT:"right",Vector2i.UP:"up"}
	return {"area":field_map.area_id,"cell":field_map.cell,"facing":names.get(field_map.facing,"down")}
func show_transfer() -> void:
	_clear(); _label("セーブ文字列",22); var edit=TextEdit.new(); edit.custom_minimum_size=Vector2(400,110); edit.placeholder_text="ここにセーブ文字列を貼り付けてください"; root_box.add_child(edit)
	_label("「書き出し」で今の記録の文字列を出します。「読み込み」は、貼り付けた文字列をスロット1に保存して読み込みます。",12)
	_button("書き出し",func(): edit.text=SaveManager.export_string())
	_button("読み込み",func(): ambient.reset(); _toast("読み込みました" if SaveManager.import_string("save_manual_1",edit.text.strip_edges()) and SaveManager.load_slot("save_manual_1") else "文字列を確認してください"))
	_button("タイトルへ",show_title)
func show_menu() -> void:
	field_command.show_root()
func _show_say(speaker: String, text: String) -> void:
	if route_test: runner.advance(); return
	ambient.stop(); hide_banners()
	if is_instance_valid(field_map):
		if runner.active: field_map.on_speaker(speaker)
		else: field_map.apply_talk_spacing()
	for control in field_controls: control.hide()
	if dialogue_box: dialogue_box.queue_free()
	dialogue_box=DQWindow.box(ui_layer); dialogue_box.anchor_left=.04; dialogue_box.anchor_right=.96; dialogue_box.anchor_top=DIALOGUE_TOP; dialogue_box.anchor_bottom=.98
	dialogue_box.grow_vertical=Control.GROW_DIRECTION_BEGIN # three lines are taller than the anchors: grow up, not off the screen
	dialogue_box.mouse_filter=Control.MOUSE_FILTER_STOP
	dialogue_box.gui_input.connect(_on_dialogue_gui_input)
	var full:=("＊「%s」" % text) if speaker.is_empty() else "%s「%s」" % [speaker,text]
	var v=VBoxContainer.new(); v.mouse_filter=Control.MOUSE_FILTER_IGNORE; dialogue_box.add_child(v); dialogue_body=Label.new(); dialogue_body.mouse_filter=Control.MOUSE_FILTER_IGNORE; dialogue_body.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; dialogue_body.size_flags_vertical=Control.SIZE_EXPAND_FILL; v.add_child(dialogue_body)
	# Long lines are split into pages that fit the window; each page is shown like a short line.
	dialogue_pages=_paginate(full, dialogue_body.get_theme_font("font"), dialogue_body.get_theme_font_size("font_size"), DIALOGUE_TEXT_WIDTH, DIALOGUE_TEXT_HEIGHT)
	var row=HBoxContainer.new(); row.mouse_filter=Control.MOUSE_FILTER_IGNORE; row.alignment=BoxContainer.ALIGNMENT_END; v.add_child(row)
	var b=Button.new(); b.text="▼"; b.custom_minimum_size=Vector2(32,20); b.focus_mode=Control.FOCUS_NONE; DQWindow.apply(b); b.pressed.connect(_dialogue_tap); row.add_child(b)
	_set_dialogue_page(0)

# Tap on the window (or ▼): finish typing first; the next tap turns the page or sends the line.
# Only one advance per tap: a second event in the same frame (touch + emulated mouse) is ignored.
func _dialogue_tap() -> void:
	if dialogue_box == null or dialogue_body == null: return
	if Engine.get_process_frames() == _dialogue_tap_frame: return
	_dialogue_tap_frame=Engine.get_process_frames()
	if dialogue_visible_chars < dialogue_full_text.length():
		dialogue_visible_chars=dialogue_full_text.length(); dialogue_body.text=dialogue_full_text
	elif dialogue_page+1 < dialogue_pages.size():
		_set_dialogue_page(dialogue_page+1)
	else:
		dialogue_box.queue_free(); dialogue_box=null
		_restore_controls()
		if not talk_queue.is_empty() or talk_done.is_valid(): _next_talk_line()
		else: runner.advance()

func _on_dialogue_gui_input(event: InputEvent) -> void:
	var pressed: bool = (event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT) or (event is InputEventScreenTouch and event.pressed)
	if pressed:
		get_viewport().set_input_as_handled()
		_dialogue_tap()

func _set_dialogue_page(index: int) -> void:
	dialogue_page=index
	dialogue_full_text=dialogue_pages[index]; dialogue_visible_chars=0.0; dialogue_body.text=""

# Greedy split by measured height. The page text is kept as a whole string per page.
func _paginate(text: String, font: Font, font_size: int, width: float, max_height: float) -> Array[String]:
	var pages: Array[String] = []
	var page := ""
	for ch in text:
		var candidate := page + ch
		if page != "" and font.get_multiline_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, width, font_size).y > max_height:
			pages.append(page); page = ch
		else:
			page = candidate
	if page != "" or pages.is_empty(): pages.append(page)
	return pages

func _process(delta: float) -> void:
	battle_anim_clock += delta
	_tick_autosave(delta)
	if is_instance_valid(ambient): ambient.update(delta)
	if battle_core != null and is_instance_valid(battle_stage) and is_instance_valid(battle_message_label):
		if battle_impact.is_valid():
			battle_impact_left-=delta
			if battle_impact_left<=0.0: _land_blow()
		for i in range(battle_party_nodes.size()):
			var actor = battle_core.party[i]
			battle_party_nodes[i].modulate = Color(0.55,0.55,0.55) if _shown_hp(actor) <= 0 else Color(0.58,0.78,1.0) if float(actor.get("guard_rate",0.0))>0.0 else Color.WHITE
			var marker=battle_markers[i] if i<battle_markers.size() else null
			if marker: marker.position.y=BATTLE_PARTY_TOP-14+sin(battle_anim_clock*5.0)*2.0
		for i in range(battle_enemy_nodes.size()):
			var actor = battle_core.enemies[i]
			battle_enemy_nodes[i].visible = _shown_hp(actor) > 0
			if i < battle_enemy_shadows.size(): battle_enemy_shadows[i].visible = _shown_hp(actor) > 0
			if i < battle_enemy_name_labels.size():
				var ehp:=_shown_hp(actor)
				var alive:=ehp>0
				var nl: Label=battle_enemy_name_labels[i]
				nl.visible=alive
				if alive:
					var frac:=float(ehp)/maxf(1.0,float(actor.max_hp))
					nl.add_theme_color_override("font_color",Color(1,0.3,0.25) if frac<0.2 else (Color(1,0.9,0.3) if frac<0.5 else Color.WHITE))
				var grid: GridContainer=battle_enemy_icons[i]
				var n_icons:=grid.get_child_count()
				grid.visible=alive and n_icons>0
				if n_icons>0:
					var show:=int(battle_anim_clock/1.5)%n_icons
					for j in range(n_icons): grid.get_child(j).visible=(j==show)
		for i in range(battle_status_labels.size()):
			var p = battle_core.party[i]
			var hp:=_shown_hp(p)
			battle_status_labels[i].text = _battle_status_text(p)
			battle_status_labels[i].add_theme_color_override("font_color", Color.YELLOW if float(hp)/maxf(1.0,float(p.max_hp)) <= .25 else Color.WHITE)
			battle_hp_bars[i].value=100.0*float(hp)/maxf(1.0,float(p.max_hp)); battle_mp_bars[i].value=100.0*float(p.mp)/maxf(1.0,float(p.max_mp))
		if not battle_round_events.is_empty():
			battle_event_timer += delta
			var interval := 1.2
			if battle_event_index < battle_round_events.size():
				var current = battle_round_events[battle_event_index]
				# Leaf Dance's blows follow each other quickly: the storm is one moment, not three.
				if str(current.get("type", "")) == "damage" and str(current.get("move", "")) == "葉の舞": interval = 0.45
			if battle_event_timer >= interval:
				battle_event_timer = 0
				battle_event_index += 1
				_play_next_battle_event()
	if dialogue_box != null and dialogue_body != null and dialogue_visible_chars < dialogue_full_text.length():
		dialogue_visible_chars=minf(float(dialogue_full_text.length()),dialogue_visible_chars+delta*30.0)
		dialogue_body.text=dialogue_full_text.substr(0,int(dialogue_visible_chars))
func _show_choice(prompt: String, options: Array) -> void:
	if route_test:
		runner.choose(0)
		return
	hide_banners()
	for control in field_controls: control.hide()
	if dialogue_box: dialogue_box.queue_free()
	dialogue_box=DQWindow.box(ui_layer); dialogue_box.anchor_left=.12; dialogue_box.anchor_right=.88; dialogue_box.anchor_top=.3 if options.size()<=3 else .08; dialogue_box.anchor_bottom=.8 # a long list (the element classes) starts higher
	var v=VBoxContainer.new(); dialogue_box.add_child(v); var title=Label.new(); title.text=prompt; v.add_child(title)
	for i in range(options.size()):
		var choice_index=i; var option: Dictionary=options[i]; var button=Button.new(); button.text=str(option.get("text", "選ぶ")); DQWindow.apply(button); button.pressed.connect(func(): dialogue_box.queue_free(); dialogue_box=null; runner.choose(choice_index)); v.add_child(button)
func _say_once(speaker: String, text: String) -> void: _show_say(speaker,text)
func _toast(message: String) -> void:
	var d=AcceptDialog.new(); d.dialog_text=message; system_layer.add_child(d); d.popup_centered()
# Every battle that starts on screen goes through here: the field closes, then the battle opens.
func _enter_battle(enemy_ids: Array, condition: Dictionary) -> void:
	if route_test:
		_start_battle(enemy_ids,condition); return
	if battle_changing: return
	battle_changing=true
	_transition_token+=1
	var token:=_transition_token
	for control in field_controls: control.hide()
	hide_banners(); ambient.stop()
	var traits: Array=enemy_ids.map(func(id): return DataDB.get_record(str(id)).get("traits",[]))
	AudioManager.play_track(AudioManager.battle_track_for(traits, condition))
	await battle_transition.swirl_out()
	if token!=_transition_token: return
	battle_changing=false
	battle_transition.fade_in()
	_start_battle(enemy_ids,condition)

# Leaving a battle (or one of its screens): through black, `switch` builds the next screen.
func _leave_battle(switch: Callable) -> void:
	if route_test:
		switch.call(); return
	if battle_changing: return
	battle_changing=true
	_transition_token+=1
	var token:=_transition_token
	await battle_transition.fade_out()
	if token!=_transition_token: return
	battle_changing=false
	battle_transition.fade_in()
	switch.call()
	_restore_controls()

# Slice 3.47: a tournament opponent who is one of the party (Ben, Chloe) fights as that person is now: the same status,
# equipment and spells (BattleCore.member_copy).
func _member_enemy(record: Dictionary) -> Dictionary:
	var index:=int(record.member)
	var source: Dictionary = GameState.data.party[index] if index>=0 and index<GameState.data.party.size() else record
	return Battle.member_copy(record,source)

func _spell_records(ids: Array) -> Array:
	var out: Array=[]
	for spell_id in ids:
		var record: Dictionary=DataDB.get_record(str(spell_id))
		if not record.is_empty(): out.append(record.duplicate(true))
	return out

func _start_battle(enemy_ids: Array, condition: Dictionary) -> void:
	battle_return_area=field_map.area_id if is_instance_valid(field_map) else (GameState.data.location if GameState.data.location in ["forest","cave"] else "out_front")
	battle_return_cell=field_map.cell if is_instance_valid(field_map) else Vector2i(24,34) if battle_return_area=="forest" else Vector2i(20,20)
	_clear()
	battle_win=false
	battle_fled=false
	battle_flee_allowed=condition.is_empty()
	battle_tournament=str(condition.get("type",""))=="tournament"
	battle_year_end_exam=bool(condition.get("year_end_exam",false))
	battle_trek=str(condition.get("type",""))=="trek"
	rescue.active=false
	battle_actor_cursor=0
	battle_turn_actor=""
	battle_round_events.clear()
	battle_held_hp.clear(); battle_impact=Callable()
	battle_event_index=0
	battle_event_timer=0.0
	battle_names.clear()
	var party:Array=[]
	for i in range(GameState.data.party.size()):
		if not GameState.data.is_present(i): continue
		var p: Dictionary=GameState.data.party[i]
		var actor=p.duplicate(true)
		actor.is_enemy=false
		party.append(actor)
		battle_names.append(str(p.id))
	# A hero who fell in the last battle of three can still be down when left on their own. With nobody standing the
	# battle would be lost before the first command.
	if not party.is_empty() and party.all(func(member): return int(member.hp)<=0): party[0].hp=1
	var enemies:Array=[]
	for id in enemy_ids:
		var record=DataDB.get_record(str(id))
		if record.is_empty():
			continue
		var actor=_member_enemy(record) if record.has("member") else record.duplicate(true)
		actor.id=str(id)
		# the enemies of an area's encounter list are as strong as that place makes them (slice 3.40)
		if (condition.is_empty() or battle_trek) and not record.has("member") and str(id) in DataDB.files.get("maps/encounters.json",{}).get(battle_return_area,[]):
			Encounter.strengthen(actor,_encounter_group(battle_return_area))
		actor.max_hp=actor.hp
		actor.is_enemy=true
		# Slice 3.47: a smart enemy casts from the spells it knows, by what is useful (battle_core `_smart_command`).
		if bool(actor.get("smart",false)) or str(actor.get("ai",""))=="boss":
			actor["book"]=_spell_records(actor.get("spells",[]))
		# Slice 4.32: a summoner carries the record of what it calls (the rules never read data files).
		if str(actor.get("summons",""))!="":
			actor["summon_record"]=DataDB.get_record(str(actor.summons))
		enemies.append(actor)
	if enemies.is_empty():
		push_error("Battle requested without any valid enemies.")
		runner.battle_done()
		return
	var enemy_traits:Array=[]
	for enemy in enemies: enemy_traits.append(enemy.get("traits",[]))
	AudioManager.play_track(AudioManager.battle_track_for(enemy_traits, condition))
	battle_core=Battle.new()
	battle_core.setup(party,enemies,Time.get_ticks_msec(),condition)
	var story_fight:=str(condition.get("type",""))=="rescue"
	if route_test and story_fight:
		rescue.resolve_at_once()
		_restore_battle_field()
		runner.battle_done()
		return
	if route_test:
		var won=false
		for _action_index in range(120):
			var actor_id=battle_core.next_actor_id()
			if actor_id.is_empty():
				battle_core.start_round()
				actor_id=battle_core.next_actor_id()
			if actor_id.is_empty():
				break
			var actor=battle_core._find(actor_id)
			var command={"type":"attack","target_id":str(battle_core.enemies[0].id),"power":35,"element":"fire"}
			var events=battle_core.act(actor_id,command) if not actor.get("is_enemy",false) else battle_core.act(actor_id,{})
			for event in events:
				if event.type=="victory":
					won=true
				elif event.type=="defeat_party":
					break
			if won or battle_core.party.all(func(member): return member.hp<=0):
				break
		if won: battle_core.finish()
		for i in range(battle_core.party.size()):
			GameState.data.party[i].hp=battle_core.party[i].hp
			GameState.data.party[i].mp=battle_core.party[i].mp
		if not won:
			route_failures+=1
		else:
			GameState.grant_exp(_battle_exp())
			_record_quest_kills()
		_restore_battle_field()
		runner.battle_done()
		return
	_add_battle_display(enemies)
	if story_fight: rescue.begin()
	else: _request_battle_turn()

func _battle_action(kind: String) -> void:
	if battle_core==null or battle_turn_actor.is_empty():
		return
	match kind:
		"attack":
			_submit_battle_command({"type":"attack","target_id":"","power":int(_battle_actor(battle_turn_actor).get("attack",12))})
		"spell":
			_show_spell_categories()
		"defend":
			_submit_battle_command({"type":"defend"})
		"item":
			_show_item_menu()
		"flee":
			if battle_flee_allowed:
				_submit_battle_command({"type":"flee"})

func _submit_battle_command(cmd: Dictionary) -> void:
	if battle_core==null or battle_turn_actor.is_empty():
		return
	# Who can be picked follows the command's target (a spell's `target`), not its element.
	var aim:=Battle.aim_of(cmd)
	var requires_target:=not str(cmd.get("type","")) in ["defend","flee"] and aim in ["single","ally"]
	var candidates:Array=battle_core.party if aim=="ally" else battle_core.enemies
	var living:Array=[]
	for target in candidates:
		if int(target.hp)>0 and not (_shares_mp(cmd) and str(target.id)==battle_turn_actor):
			living.append(target)
	if requires_target and living.is_empty():
		return
	if requires_target and living.size()>1 and str(cmd.get("target_id","")).is_empty():
		battle_pending_command=cmd.duplicate(true)
		_show_target_menu(living)
		return
	if requires_target and str(cmd.get("target_id","")).is_empty():
		cmd["target_id"]=str(living[0].id)
	_clear_battle_menu()
	_play_action(battle_turn_actor,cmd)

# The rules resolve the whole action at once; a target keeps showing its old HP until the blow lands on screen.
func _play_action(actor_id: String, command: Dictionary) -> void:
	var before:={}
	for fighter in battle_core.party+battle_core.enemies: before[str(fighter.id)]=int(fighter.hp)
	battle_cast_spell=str(command.get("spell_id",""))
	battle_round_events=battle_core.act(actor_id,command)
	battle_held_hp.clear()
	for event in battle_round_events:
		if event.type in ["damage","heal","poison_damage"]: battle_held_hp[str(event.target_id)]=before[str(event.target_id)]
	battle_event_index=0
	battle_event_timer=0
	_play_next_battle_event()

func _shown_hp(fighter: Dictionary) -> int:
	return int(battle_held_hp.get(str(fighter.id),fighter.hp))

# The blow on screen lands now (also called early when a tap skips ahead).
func _land_blow() -> void:
	if not battle_impact.is_valid(): return
	var blow:=battle_impact
	battle_impact=Callable()
	blow.call()

func _show_target_menu(targets: Array) -> void:
	_clear_battle_menu()
	# Slice 419: the companions stand in one row of three, so the third never needs a scroll;
	# the window grows upward when a list still needs a second row (four foes).
	var columns:=2
	if not targets.is_empty() and not bool(targets[0].get("is_enemy",false)): columns=mini(3,targets.size())
	# Slice 443: the "もどる" button takes a cell too.
	var rows:=clampi(ceili((targets.size()+1)/float(columns)),1,BATTLE_SPELL_ROWS)
	var height:=maxf(BATTLE_COMMAND_RECT.size.y,rows*28.0+10.0)
	var rect:=Rect2(BATTLE_COMMAND_RECT.position.x,BATTLE_COMMAND_RECT.end.y-height,BATTLE_COMMAND_RECT.size.x,height)
	var list=_battle_menu_grid(columns,rect,0.94 if rows>1 else BATTLE_WINDOW_ALPHA)
	for index in range(targets.size()):
		var target=targets[index]
		var button=_battle_button(str(target.get("name",target.id)),func():
			battle_pending_command["target_id"]=str(target.id)
			_submit_battle_command(battle_pending_command)
		)
		list.add_child(button)
	# Slice 443: backing out returns to the command list; nothing was spent (a pending item goes back into the bag).
	list.add_child(_battle_button("もどる",func():
		var item_id:=str(battle_pending_command.get("item_id",""))
		if not item_id.is_empty(): GameState.data.inventory[item_id]=int(GameState.data.inventory.get(item_id,0))+1
		battle_pending_command={}
		_show_battle_commands()
	))

# Slice 419: じゅもん first asks for a kind; only kinds this member can actually cast are offered.
func _show_spell_categories() -> void:
	_clear_battle_menu()
	var member=_battle_actor(battle_turn_actor)
	var kinds:Array=[]
	for spell_id in member.get("spells",[]):
		var spell=DataDB.get_record(str(spell_id))
		if spell.is_empty() or (battle_core.no_escape and Battle.is_escape({"element":spell.element})):
			continue
		var kind:=Battle.spell_category(spell)
		if not kinds.has(kind): kinds.append(kind)
	var labels={"attack":"攻撃","recover":"回復","buff":"強化","debuff":"弱体化"}
	var ordered:Array=["attack","recover","buff","debuff"].filter(func(k): return kinds.has(k))
	# the kinds and "もどる", rows of 28 in a window with 12 of margins; the bottom edge stays where it is
	var rows:=clampi(ceili((ordered.size()+1)/float(BATTLE_SPELL_COLUMNS)),1,BATTLE_SPELL_ROWS)
	var height:=maxf(BATTLE_COMMAND_RECT.size.y,rows*28.0+10.0)
	var rect:=Rect2(BATTLE_COMMAND_RECT.position.x,BATTLE_COMMAND_RECT.end.y-height,BATTLE_COMMAND_RECT.size.x,height)
	var list=_battle_menu_grid(BATTLE_SPELL_COLUMNS,rect,0.94 if rows>1 else BATTLE_WINDOW_ALPHA)
	if ordered.is_empty():
		var label=Label.new()
		label.text="つかえる じゅもんがない"
		list.add_child(label)
	for kind in ordered:
		var picked:=str(kind)
		list.add_child(_battle_button(str(labels[picked]),func(): _show_spell_menu(picked)))
	list.add_child(_battle_button("もどる",_show_battle_commands))

func _show_spell_menu(category := "") -> void:
	_clear_battle_menu()
	var member=_battle_actor(battle_turn_actor)
	# Slice 419: inside a kind, spells stand in lineage order （ファイア→ファイラ, ヒール→ハイヒール→マルチ・ヒール);
	# an empty category keeps the old all-spells list (older tests open it directly).
	var known:Array=[]
	var learn:=0
	for spell_id in member.get("spells",[]):
		learn+=1
		var spell=DataDB.get_record(str(spell_id))
		if spell.is_empty() or (battle_core.no_escape and Battle.is_escape({"element":spell.element})):
			continue
		if not category.is_empty() and Battle.spell_category(spell)!=category:
			continue
		known.append([Battle.spell_order_index(str(spell_id)),learn,str(spell_id)])
	known.sort_custom(func(a,b): return a[0]<b[0] if a[0]!=b[0] else a[1]<b[1])
	# the spells and "もどる", rows of 28 in a window with 12 of margins; the bottom edge stays where it is
	var rows:=clampi(ceili((known.size()+1)/float(BATTLE_SPELL_COLUMNS)),1,BATTLE_SPELL_ROWS)
	var height:=maxf(BATTLE_COMMAND_RECT.size.y,rows*28.0+10.0)
	var rect:=Rect2(BATTLE_COMMAND_RECT.position.x,BATTLE_COMMAND_RECT.end.y-height,BATTLE_COMMAND_RECT.size.x,height)
	var list=_battle_menu_grid(BATTLE_SPELL_COLUMNS,rect,0.94 if rows>1 else BATTLE_WINDOW_ALPHA)
	for entry in known:
		var spell=DataDB.get_record(str(entry[2]))
		var cost: int=battle_core.effective_spell_cost(member,int(spell.get("mp_cost",0)),str(spell.get("element","")))
		var command:=Battle.spell_command(spell)
		var button=_battle_button("%s MP%d" % [spell.name,cost],func(): _submit_battle_command(command.duplicate(true)))
		# Mana share needs a companion to give to.
		button.disabled=int(member.mp)<cost or (_shares_mp(command) and not battle_core.party.any(func(p): return int(p.hp)>0 and str(p.id)!=battle_turn_actor))
		list.add_child(button)
	if list.get_child_count()==0:
		var label=Label.new()
		label.text="つかえる じゅもんがない"
		list.add_child(label)
	var back:Callable=_show_battle_commands
	if not category.is_empty(): back=_show_spell_categories
	list.add_child(_battle_button("もどる",back))

func _shares_mp(cmd: Dictionary) -> bool:
	return str(cmd.get("type",""))=="spell" and str(cmd.get("element",""))=="restore_mp"

func _show_item_menu() -> void:
	_clear_battle_menu()
	var list=_battle_menu_grid(2)
	for item_id in GameState.data.inventory:
		var count=int(GameState.data.inventory[item_id])
		if count<=0:
			continue
		var record=DataDB.get_record(str(item_id))
		var effect:Dictionary=record.get("effect",{})
		var hp_amount=int(effect.get("heal_hp",0))
		var mp_amount=int(effect.get("heal_mp",0))
		var cures_poison:=bool(effect.get("cure_poison",false))
		if hp_amount<=0 and mp_amount<=0 and not cures_poison:
			continue
		if cures_poison:
			var poisoned_id:=""
			for member in battle_core.party:
				if bool(member.get("poisoned",false)) and int(member.hp)>0: poisoned_id=str(member.id); break
			if poisoned_id=="": continue
			list.add_child(_battle_button("%s ×%d" % [record.get("name",item_id),count],func():
				GameState.data.inventory[item_id]-=1
				_submit_battle_command({"type":"item","target_id":poisoned_id,"element":"cure_poison","item_id":str(item_id)})
			))
			continue
		if battle_core.no_escape and effect.has("return_school"):
			continue
		var button=_battle_button("%s ×%d" % [record.get("name",item_id),count],func():
			GameState.data.inventory[item_id]-=1
			_submit_battle_command({"type":"item","target_id":"","power":hp_amount if hp_amount>0 else mp_amount,"element":"heal" if hp_amount>0 else "restore_mp","item_id":str(item_id)})
		)
		list.add_child(button)
	if list.get_child_count()==0:
		var label=Label.new()
		label.text="どうぐがない"
		list.add_child(label)
	list.add_child(_battle_button("もどる",_show_battle_commands))

func _clear_battle_menu() -> void:
	if is_instance_valid(battle_log_panel): battle_log_panel.visible=true
	for child in mode_layer.get_children():
		if child!=battle_stage:
			mode_layer.remove_child(child)
			child.queue_free() # often called from a button inside this window: it cannot be freed mid-signal

func _battle_message(message: String) -> void:
	if is_instance_valid(battle_message_label): battle_message_label.text=message

# Is this event the first blow of its action in this batch? A double cast starts a new action.
func _is_action_start(index: int, actor_id: String) -> bool:
	var i := index - 1
	while i >= 0:
		var prev = battle_round_events[i]
		var ptype := str(prev.get("type", ""))
		if ptype == "double": return true
		if ptype in ["damage", "heal", "restore_mp"] and str(prev.get("actor_id", "")) == actor_id: return false
		if ptype not in ["damage", "heal", "restore_mp", "defeat"]: return true
		i -= 1
	return true

# A short hop of an actor's picture (summoning, the blessing waking).
func _actor_bounce(actor_id: String, lift: float) -> void:
	var node = _battle_actor_node(actor_id)
	if not is_instance_valid(node): return
	var origin: Vector2 = node.position
	var tween = create_tween()
	tween.tween_property(node, "position:y", origin.y + lift, 0.12)
	tween.tween_property(node, "position:y", origin.y, 0.18)

# The attacker's motion for one action (slice 4.38): a lunge for a plain blow, a stomp for a
# group technique (with the stage shuddering and the move's own weather), a hop for a spell,
# a slow rise for a healing technique.
func _actor_motion(event: Dictionary) -> void:
	var node = _battle_actor_node(str(event.get("actor_id", "")))
	if not is_instance_valid(node): return
	var origin: Vector2 = node.position
	var action := str(event.get("action", ""))
	var move := str(event.get("move", ""))
	if event.type == "heal" and action == "technique":
		var rise = create_tween()
		rise.tween_property(node, "position:y", origin.y - 7.0, 0.16)
		rise.tween_interval(0.22)
		rise.tween_property(node, "position:y", origin.y, 0.2)
		return
	if action == "spell":
		var hop = create_tween()
		hop.tween_property(node, "position:y", origin.y - 4.0, 0.1)
		hop.tween_property(node, "position:y", origin.y, 0.14)
		return
	if action == "attack" and move != "":
		var stomp = create_tween()
		stomp.tween_property(node, "position:y", origin.y - 8.0, 0.09)
		stomp.tween_property(node, "position:y", origin.y + 3.0, 0.09)
		stomp.tween_property(node, "position:y", origin.y, 0.12)
		if is_instance_valid(battle_stage): SpellFx.shake(battle_stage)
		# Leaf Dance's leaves now fly from the treant to each target (_treant_leaf_fx, slice 4.40).
		if move == "じならし":
			_burst_particles(Color(0.72, 0.58, 0.38, 0.85), origin + Vector2(node.size.x / 2.0, node.size.y), Vector2(34, 4), 25.0, 45.0, 36)
		return
	if event.type == "damage" and action == "attack":
		var target_node = _battle_actor_node(str(event.get("target_id", "")))
		if not is_instance_valid(target_node): return
		var dir: Vector2 = (target_node.position + target_node.size / 2.0) - (origin + node.size / 2.0)
		if dir.length() < 1.0: dir = Vector2(0, 10)
		var step: Vector2 = dir.normalized() * 14.0
		var lunge = create_tween()
		lunge.tween_property(node, "position", origin + step, 0.1)
		lunge.tween_property(node, "position", origin, 0.16)

# One burst of falling flecks over the stage (leaves for Leaf Dance, dust for a ground-shake).
func _burst_particles(color: Color, center: Vector2, extents: Vector2, vel_min: float, vel_max: float, count: int) -> void:
	if not is_instance_valid(battle_stage): return
	var flecks := CPUParticles2D.new()
	flecks.amount = count
	flecks.lifetime = 0.9
	flecks.one_shot = true
	flecks.emitting = true
	flecks.position = center
	flecks.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	flecks.emission_rect_extents = extents
	flecks.direction = Vector2(0.3, 1)
	flecks.spread = 25.0
	flecks.gravity = Vector2(0, 30)
	flecks.initial_velocity_min = vel_min
	flecks.initial_velocity_max = vel_max
	flecks.angle_min = -40.0
	flecks.angle_max = 40.0
	flecks.color = color
	flecks.z_index = 5
	var streak := Image.create(2, 6, false, Image.FORMAT_RGBA8)
	streak.fill(Color(1, 1, 1, 0.9))
	flecks.texture = ImageTexture.create_from_image(streak)
	battle_stage.add_child(flecks)
	var sweep = create_tween()
	sweep.tween_interval(1.3)
	sweep.tween_callback(flecks.queue_free)

# Leaf Dance on one target (slice 4.40): a flurry of leaves flies from the treant, then slashes across the target
# and fades. Returns the seconds until the leaves arrive (when the blow lands).
# The indices of one Leaf Dance action's blows in this batch (a defeat may sit between blows).
func _leaf_dance_peers(index: int, event: Dictionary) -> Array:
	var actor_id := str(event.get("actor_id", ""))
	var i := index
	while i > 0:
		var p = battle_round_events[i - 1]
		if str(p.get("type", "")) == "defeat":
			i -= 1
			continue
		if str(p.get("type", "")) == "damage" and str(p.get("move", "")) == "葉の舞" and str(p.get("actor_id", "")) == actor_id:
			i -= 1
			continue
		break
	var out: Array = []
	var j := i
	while j < battle_round_events.size():
		var e = battle_round_events[j]
		if str(e.get("type", "")) == "defeat":
			j += 1
			continue
		if str(e.get("type", "")) == "damage" and str(e.get("move", "")) == "葉の舞" and str(e.get("actor_id", "")) == actor_id:
			out.append(j)
			j += 1
			continue
		break
	return out

func _treant_leaf_fx(from: Vector2, to: Vector2) -> float:
	var arrive:=0.38
	var textures:=[load("res://assets/battle_sfc/fx/leaf_a.png"),load("res://assets/battle_sfc/fx/leaf_b.png")]
	for i in range(15):
		# Pixel-art leaf (slice 4.42): Sprite2D is centred, so it spins about its middle like the old polygon.
		var leaf:=Sprite2D.new()
		leaf.texture=textures[randi()%2]
		leaf.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
		var tint:=randf_range(0.88,1.08)
		leaf.modulate=Color(tint*randf_range(0.95,1.0),tint,tint*randf_range(0.9,1.0))
		leaf.position=from+Vector2(randf_range(-14,14),randf_range(-20,10))
		leaf.rotation=randf()*TAU
		leaf.scale=Vector2(-1.0 if randf()<0.5 else 1.0,1.0)
		leaf.z_index=6
		battle_stage.add_child(leaf)
		var lag:=float(i)*0.012
		var gather:=to+Vector2(randf_range(-34,34),randf_range(-44,24))
		var side:=-1.0 if i%2==0 else 1.0
		var tween:=create_tween()
		tween.tween_interval(lag)
		tween.tween_property(leaf,"position",gather,arrive-lag).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(leaf,"rotation",leaf.rotation+side*7.0,arrive-lag)
		tween.tween_property(leaf,"position",gather+Vector2(side*-34.0,randf_range(18,38)),0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.parallel().tween_property(leaf,"rotation",leaf.rotation+side*13.0,0.3)
		tween.parallel().tween_property(leaf,"modulate:a",0.0,0.3).set_delay(0.1)
		tween.tween_callback(leaf.queue_free)
	return arrive

# The treant's plain blow on one target (slice 4.40): a root breaks the ground under the target, arcs up over its
# head (grow), slams down (strike, a small shake), then sinks back (retreat). Returns the seconds to the strike.
func _treant_root_fx(to: Vector2) -> float:
	var grow:=0.28
	var strike:=0.09
	var base:=Vector2(to.x,minf(to.y+34.0,216.0))
	var width_curve:=Curve.new()
	for p in [[0.0,1.0],[0.2,0.8],[0.3,1.0],[0.45,0.62],[0.55,0.78],[0.7,0.42],[0.8,0.52],[1.0,0.2]]: width_curve.add_point(Vector2(p[0],p[1]))
	var dark:=Line2D.new()
	dark.width=13.0
	dark.default_color=Color(0.24,0.14,0.07)
	var light:=Line2D.new()
	light.width=8.0
	light.default_color=Color(0.5,0.32,0.15)
	for line in [dark,light]:
		line.width_curve=width_curve
		line.begin_cap_mode=Line2D.LINE_CAP_ROUND
		line.end_cap_mode=Line2D.LINE_CAP_ROUND
		line.z_index=6
		battle_stage.add_child(line)
	var crack:=Polygon2D.new()
	crack.polygon=PackedVector2Array([Vector2(-16,0),Vector2(-5,-3),Vector2(8,-2),Vector2(18,1),Vector2(6,3),Vector2(-8,3)])
	crack.color=Color(0.2,0.12,0.06)
	crack.position=base
	crack.z_index=5
	battle_stage.add_child(crack)
	# state: head position and how much of the root's foot has sunk (0 = whole, 1 = gone)
	var shape:=func(head: Vector2, sunk: float):
		var control:=Vector2(base.x+30.0,lerpf(base.y,head.y,0.55))
		var points:=PackedVector2Array()
		for k in range(14):
			var s:=lerpf(sunk,1.0,float(k)/13.0)
			points.append(base.lerp(control,s).lerp(control.lerp(head,s),s))
		dark.points=points
		light.points=points
	var raised:=Vector2(to.x-12.0,to.y-58.0)
	var slammed:=Vector2(to.x+2.0,to.y+6.0)
	shape.call(base,0.0)
	var tween:=create_tween()
	tween.tween_method(func(t: float): shape.call(base.lerp(raised,t),0.0),0.0,1.0,grow).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_method(func(t: float): shape.call(raised.lerp(slammed,t),0.0),0.0,1.0,strike).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(func():
		if is_instance_valid(battle_stage): SpellFx.shake(battle_stage,3.0,4))
	tween.tween_interval(0.08)
	tween.tween_method(func(t: float): shape.call(slammed,t*0.97),0.0,1.0,0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(crack,"modulate:a",0.0,0.22)
	tween.tween_callback(func():
		dark.queue_free()
		light.queue_free()
		crack.queue_free())
	return grow+strike

func _play_next_battle_event() -> void:
	_land_blow()
	if battle_event_index>=battle_round_events.size():
		_finish_battle_action()
		return
	var event=battle_round_events[battle_event_index]
	var actor=_battle_actor(str(event.get("actor_id","")))
	var target=_battle_actor(str(event.get("target_id","")))
	var line=""
	# Slice 4.38: every attack and technique gets its attacker's motion, once per action (a
	# group technique's blows share one motion). Chiba: the treant's and the golem's moves all
	# move -- lunges, stomps with the stage shuddering, a rise for Earth Power, a hop for spells.
	if event.type in ["damage","heal","restore_mp"] and _is_action_start(battle_event_index,str(event.get("actor_id",""))):
		_actor_motion(event)
	match event.type:
		"damage":
			var action="じゅもん" if event.get("action","")=="spell" else "こうげき"
			if str(event.get("move",""))!="": action=str(event.move)
			var rate:=float(event.get("rate",1.0))
			if rate<=0.0: line="%sの %s！ %sに 無効だ、ダメージを与えられない！" % [actor.get("name",""),action,target.get("name","")]
			elif rate>=1.5: line="%sの %s！ %sに 大弱点だ、%dの ダメージ！！" % [actor.get("name",""),action,target.get("name",""),event.amount]
			elif rate>1.0: line="%sの %s！ %sに 弱点だ、%dの ダメージ！！" % [actor.get("name",""),action,target.get("name",""),event.amount]
			elif rate<1.0: line="%sの %s！ %sに いまひとつだ、%dの ダメージ！！" % [actor.get("name",""),action,target.get("name",""),event.amount]
			else: line="%sの %s！ %sに %dの ダメージ！！" % [actor.get("name",""),action,target.get("name",""),event.amount]
		"heal":
			line="%sは %sを かいふくした！" % [actor.get("name",""),target.get("name","")]
			if str(event.get("move",""))!="": line="%sの %s！ %sは かいふくした！" % [actor.get("name",""),str(event.move),target.get("name","")]
			if event.get("action","")=="item" and actor.get("is_enemy",false): line=DataDB.text("battle.enemy_item") % actor.get("name","")
		"restore_mp": line="%sは %sの MPを かいふくした！" % [actor.get("name",""),target.get("name","")]
		"defend": line="%sは みを まもっている。" % actor.get("name","")
		"poisoned":
			line="%sは 毒を受けた！" % target.get("name","")
			_refresh_status_icons()
		"poison_damage": line="%sは 毒で %dの ダメージを受けた！" % [target.get("name",""),event.amount]
		"cure_poison":
			line="%sの 毒が 消えた！" % target.get("name","")
			_refresh_status_icons()
		"stage_expire":
			line="%sの %sの こうかが きれた！" % [target.get("name",""),str(BATTLE_STAT_NAMES.get(str(event.get("stat","")),event.get("stat","")))]
			_refresh_status_icons()
		"buff", "debuff":
			line=_mod_line(event)
			_show_mod(event)
			_refresh_status_icons()
		"no_target": line="しかし だれにも つかえない！"
		"flee": battle_fled=true; line="%sは にげだした！" % actor.get("name","")
		"flee_failed": line="%sは にげられなかった！" % actor.get("name","")
		"unavailable": line="MPが たりない！"
		"double": line="じゅもんが もういちど はつどうした！"
		"victory": battle_win=true; line="試合に 勝利した！" if str(battle_core.win_condition.get("type",""))=="tournament" else "まものを たおした！"
		"defeat_party": _party_wiped(); return
		"defeat": line="%sを たおした！" % target.get("name","")
		"summon":
			line="%sは %sを 呼び出した！" % [actor.get("name",""),str(event.get("name",""))]
			_insert_enemy_display(int(event.get("enemy_index",battle_core.enemies.size()-1)),_battle_actor(str(event.get("target_id",""))))
			_actor_bounce(str(event.get("actor_id","")),-6.0)
		"forest_blessing":
			line="森の恵みが 発動した！ 雨が 降り出した！"
			_start_battle_rain()
			_actor_bounce(str(event.get("actor_id","")),-5.0)
			# Chiba (2026-12-08): say what the blessing does, as it wakes, in this form.
			battle_round_events.insert(battle_event_index+1,{"type":"info","text":"・一部の呪文の消費MPが減る"})
			battle_round_events.insert(battle_event_index+1,{"type":"info","text":"・ファイアの威力が弱まる"})
		"info":
			line=str(event.get("text",""))
	if event.type in ["damage","heal","restore_mp"]:
		var blow:=_show_blow.bind(event,line)
		var from_node=_battle_actor_node(str(event.get("actor_id","")))
		var to_node=_battle_actor_node(str(event.get("target_id","")))
		var cast: bool=event.get("action","") in ["spell","technique"] and is_instance_valid(from_node) and is_instance_valid(to_node) and is_instance_valid(battle_stage)
		var effect:=""
		if cast:
			# Slice 3.52: an enemy picks its spell inside the rules, so the blow itself says which one it was.
			var spell_id: String=str(event.get("spell_id",""))
			if spell_id=="": spell_id=battle_cast_spell
			effect=SpellFx.cast_of(spell_id,str(event.get("element","")))
			if event.type=="restore_mp": effect="mana"
			elif event.type=="heal" and effect=="": effect="heal"
		if effect!="": _battle_cast_fx(effect,from_node.position+from_node.size/2.0,to_node.position+to_node.size/2.0)
		# Slice 4.40: the treant's own looks. Leaf Dance cuts with flying leaves; a plain blow is a root
		# bursting from the ground and slamming down. Both land the blow when they reach the target.
		# Slice 4.41 (Chiba): Leaf Dance takes the whole party at once -- the first blow of the dance
		# sends leaves at every target of the action, and the later blows land inside the same storm.
		var treant_fx:=0.0
		if event.type=="damage" and str(event.get("actor_id",""))=="enemy.elder_treant" and is_instance_valid(to_node) and is_instance_valid(from_node) and is_instance_valid(battle_stage):
			if str(event.get("move",""))=="葉の舞":
				var peers := _leaf_dance_peers(battle_event_index, event)
				if not peers.is_empty() and int(peers[0]) == battle_event_index:
					var from_center: Vector2 = from_node.position + from_node.size / 2.0
					for pi in peers:
						var peer_node = _battle_actor_node(str(battle_round_events[pi].get("target_id", "")))
						if is_instance_valid(peer_node): treant_fx = _treant_leaf_fx(from_center, peer_node.position + peer_node.size / 2.0)
				else:
					treant_fx = 0.05 # this target's leaves are already flying; its blow lands in the storm
			elif str(event.get("action",""))=="attack" and str(event.get("move",""))=="": treant_fx=_treant_root_fx(to_node.position+to_node.size/2.0)
		if treant_fx>0.0:
			battle_impact=blow
			battle_impact_left=treant_fx
			_battle_message("%sの こうげき！" % actor.get("name",""))
			battle_event_timer=0
			return
		# Healing shows on the target at once, with its number; what travels (attacks, shared MP) lands when it arrives.
		if effect!="" and event.type!="heal":
			battle_impact=blow
			if event.type=="damage" and (effect.contains("burst") or effect.begins_with("thunder")):
				var hit_se:=SpellFx.hit_se_of(str(event.get("spell_id",battle_cast_spell)),str(event.get("element","")))
				battle_impact=func():
					blow.call()
					_battle_hit_feel(hit_se)
			battle_impact_left=BATTLE_FIREBALL_SECONDS*SpellFx.IMPACT
			_battle_message("%sの じゅもん！" % actor.get("name",""))
		else:
			blow.call()
	elif not line.is_empty():
		_battle_message(line)
	battle_event_timer=0

# The parts of a spell on one target, drawn by the same functions as in the lessons (SpellFx.cast_of).
func _battle_cast_fx(effect: String, from: Vector2, to: Vector2) -> void:
	for part in SpellFx.parts(effect):
		var kind: String=part[0]
		var look: String=part[1]
		match kind:
			"heal": SpellFx.play(battle_stage,kind,to,to,BATTLE_HEAL_STRENGTH)
			"ring": SpellFx.play(battle_stage,kind,from,to,BATTLE_HEAL_STRENGTH,BATTLE_SHAPE_SECONDS,look)
			"burst", "thunder": SpellFx.play(battle_stage,kind,from,to,BATTLE_CAST_STRENGTH,BATTLE_FIREBALL_SECONDS,look,0.0,BATTLE_BLOW_TAIL)
			_: SpellFx.play(battle_stage,kind,from,to,BATTLE_CAST_STRENGTH,BATTLE_FIREBALL_SECONDS,look)

# The hand-feel of an attack spell, with its number: a sound and a jolt of the picture. A spell with its own
# sound (SpellFx.hit_se_of) plays that instead of the common hit.
func _battle_hit_feel(hit_se := "") -> void:
	if hit_se != "": AudioManager.play_spell_hit(hit_se)
	else: AudioManager.sfx("hit")
	if is_instance_valid(battle_stage): SpellFx.shake(battle_stage)

# "who's what went up / down". A spell on the whole party says "みんな".
func _mod_line(event: Dictionary) -> String:
	var actor=_battle_actor(str(event.actor_id))
	var whose:=str(_battle_actor(str(event.target_id)).get("name",""))
	if str(event.aim)=="all_allies": whose="みんな"
	elif str(event.aim)=="all": whose="てきみんな" if not actor.get("is_enemy",false) else "みかたみんな" # slice 3.54: a whole-side debuff
	# A side of one is that person, not "everyone" (the tournament is one on one).
	if str(event.aim) in ["all","all_allies"] and event.get("target_ids",[]).size()==1: whose=str(_battle_actor(str(event.target_id)).get("name",""))
	var resisted: Array = event.get("resisted_ids",[])
	if event.type=="debuff" and not resisted.is_empty() and resisted.size()>=event.get("target_ids",[]).size() and not bool(event.changed): return "%sの じゅもん！ しかし 効かなかった！" % actor.get("name","")
	if not bool(event.changed): return "%sの じゅもん！ しかし これいじょうは かわらない！" % actor.get("name","")
	var stats:="と ".join(event.stats.map(func(stat): return str(BATTLE_STAT_NAMES.get(str(stat),stat))))
	var verb:="さがった" if event.type=="debuff" else "あがった"
	# The log shows one line: no "who cast it" here, or two stats on a long name would be cut off.
	return "%sの %sが %s！" % [whose,stats,verb]

# Raised: a warm aura and a rising ▲ on each target. Lowered: a cool aura and a falling ▼.
func _show_mod(event: Dictionary) -> void:
	if not is_instance_valid(battle_stage): return
	var raised: bool = event.type=="buff"
	var color:=Color(1.0,0.74,0.25) if raised else Color(0.5,0.72,1.0)
	for id in event.target_ids:
		var node=_battle_actor_node(str(id))
		if not is_instance_valid(node): continue
		var middle: Vector2=node.position+node.size/2.0
		var effect:=SpellFx.cast_of(str(event.get("spell_id","")))
		for part in SpellFx.parts(effect if effect!="" else "aura"):
			var seconds:=BATTLE_SHAPE_SECONDS if part[0]=="shape" else -1.0
			SpellFx.play(battle_stage,part[0],middle,middle,BATTLE_AURA_STRENGTH if raised else -BATTLE_AURA_STRENGTH,seconds,part[1])
		# Slice 3.62: a target that got nothing (already at the limit) says 無効 instead of ▲▼, briefly.
		var no_effect: bool = str(id) in event.get("unchanged_ids",[]) or str(id) in event.get("resisted_ids",[])
		if not no_effect and not bool(event.changed): continue # the cast is still seen; the ▲▼ only when something changed
		var pop=Label.new()
		pop.name="NoEffectPop" if no_effect else "ModPop"
		pop.text="無効" if no_effect else ("▲" if raised else "▼")
		pop.position=node.position+Vector2(node.size.x/2.0-(22.0 if no_effect else 8.0),node.size.y*0.35+(6.0 if raised else -10.0)) # on the figure, clear of the status windows
		pop.add_theme_font_size_override("font_size",20)
		pop.add_theme_color_override("font_color",Color(0.9,0.9,0.9) if no_effect else color)
		pop.add_theme_color_override("font_outline_color",Color.BLACK)
		pop.add_theme_constant_override("outline_size",3)
		battle_stage.add_child(pop)
		var pop_seconds:=0.6 if no_effect else 0.8
		var pop_tween=create_tween()
		pop_tween.tween_property(pop,"position:y",pop.position.y+(-16.0 if raised else 16.0),pop_seconds)
		pop_tween.parallel().tween_property(pop,"modulate:a",0.0,pop_seconds).set_ease(Tween.EASE_IN)
		pop_tween.tween_callback(pop.queue_free)

# What the player sees of a blow: the number, the flash, the HP and the line, all at the same moment.
func _show_blow(event: Dictionary, line: String) -> void:
	battle_held_hp.erase(str(event.target_id))
	_hold_for_later_blows(str(event.target_id))
	_battle_message(line)
	var target_node=_battle_actor_node(str(event.get("target_id","")))
	if not is_instance_valid(target_node) or not is_instance_valid(battle_stage): return
	var original_color=target_node.self_modulate
	var flash=create_tween()
	flash.tween_property(target_node,"self_modulate",Color(1.0,0.55,0.45) if event.type=="damage" else Color(0.55,1.0,0.55),0.08)
	flash.tween_property(target_node,"self_modulate",original_color,0.18)
	var pop=Label.new()
	pop.name="DamagePop"
	pop.text=str(event.amount)
	pop.position=target_node.position+Vector2(4,-12)
	pop.add_theme_font_size_override("font_size",20)
	pop.add_theme_color_override("font_color",Color(0.3,1.0,0.4) if event.type!="damage" else Color(1.0,0.68,0.16))
	battle_stage.add_child(pop)
	var pop_tween=create_tween()
	pop_tween.tween_property(pop,"position:y",pop.position.y-18,0.65)
	pop_tween.parallel().tween_property(pop,"modulate:a",0.0,0.65)
	pop_tween.tween_callback(pop.queue_free)
	if event.type=="damage" and str(event.get("element","physical"))!="physical":
		var overlay=ColorRect.new()
		overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		overlay.color=BATTLE_TINTS.get(str(event.element),Color(0.2,0.5,1.0,0.22))
		overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
		battle_stage.add_child(overlay)
		var flash_tween=create_tween()
		flash_tween.tween_property(overlay,"modulate:a",0.0,0.3)
		flash_tween.tween_callback(overlay.queue_free)

# A double cast reaches the same target twice: until the second blow lands it shows the HP between the two.
func _hold_for_later_blows(id: String) -> void:
	var later:=battle_round_events.slice(battle_event_index+1).filter(func(e): return e.type in ["damage","heal"] and str(e.target_id)==id)
	if later.is_empty(): return
	var hp:=int(_battle_actor(id).get("hp",0))
	for e in later: hp+=int(e.amount) if e.type=="damage" else -int(e.amount)
	battle_held_hp[id]=hp

func _battle_actor(id: String) -> Dictionary:
	for actor in battle_core.party+battle_core.enemies+battle_core.guests:
		if str(actor.id)==id: return actor
	return {}

func _battle_actor_node(id: String) -> Control:
	for i in range(battle_core.party.size()):
		if str(battle_core.party[i].id)==id and i<battle_party_nodes.size(): return battle_party_nodes[i]
	for i in range(battle_core.enemies.size()):
		if str(battle_core.enemies[i].id)==id and i<battle_enemy_nodes.size(): return battle_enemy_nodes[i]
	return null

func _finish_battle_action() -> void:
	battle_round_events.clear(); battle_event_index=0; battle_held_hp.clear()
	if battle_win or battle_fled: battle_core.finish()
	if battle_win or battle_fled: _clear_status_icons() # the battle is over
	for i in range(battle_core.party.size()):
		GameState.data.party[i].hp=battle_core.party[i].hp
		GameState.data.party[i].mp=battle_core.party[i].mp
	if battle_fled:
		_leave_battle(_back_to_story if runner.waiting else _restore_battle_field)
		return
	if battle_win: _battle_victory(); return
	if battle_core.party.all(func(p): return p.hp<=0): _party_wiped(); return
	_request_battle_turn()

func _request_battle_turn() -> void:
	if rescue.active: rescue.next_turn(); return # the enemy gets no turn of its own there
	battle_turn_actor=battle_core.next_actor_id()
	if battle_turn_actor.is_empty():
		var opening: Array=battle_core.start_round()
		if not opening.is_empty():
			# Slice 4.32: something was called in at the round's start. Show it before anyone acts.
			battle_round_events=opening; battle_event_index=0; battle_held_hp.clear()
			_play_next_battle_event()
			return
		battle_turn_actor=battle_core.next_actor_id()
	if battle_turn_actor.is_empty(): return
	if bool(_battle_actor(battle_turn_actor).get("is_enemy",false)):
		_play_action(battle_turn_actor,{}); return
	for i in range(battle_names.size()):
		if battle_names[i]==battle_turn_actor: battle_actor_cursor=i
	_show_battle_commands()

# Slice 3.47: tournament opponents. Ben and Chloe are their own front pictures; the students use the student pictures.
const TOURNAMENT_ART := {"enemy.tm_rikka": "npc_student_f_sfc.png", "enemy.tm_toma": "npc_student_m_sfc.png", "enemy.tm_ben": "companion_m_front_sfc.png", "enemy.tm_chloe": "companion_f_front_sfc.png", "enemy.tm_roy": "npc_student_m_sfc.png", "enemy.tm_gareth": "npc_gareth_unhooded_sfc.png", "enemy.tm_luke": "npc_student_luke_sfc.png"}

func _enemy_texture_path(enemy_id: String) -> String:
	if TOURNAMENT_ART.has(enemy_id): return "res://assets/sprites/sfc/"+TOURNAMENT_ART[enemy_id]
	match enemy_id:
		"enemy.teacher_mira": return "res://assets/sprites/sfc/npc_teacher_mira_sfc.png"
		"enemy.teacher_elena": return "res://assets/sprites/sfc/npc_elena_sfc.png"
		"enemy.black_fang": return BATTLE_ART_DIR+"enemies/enemy_black_fang.png"
		"enemy.elder_treant": return BATTLE_ART_DIR+"enemies/enemy_elder_treant.png"
	var images={"enemy.moss_slime":"enemy_moss_slime.png","enemy.forest_wolf":"enemy_forest_wolf.png","enemy.thorn_bird":"enemy_thorn_bird.png","enemy.root_sprite":"enemy_root_sprite.png","enemy.mushroomling":"enemy_mushroomling.png","enemy.rock_beetle":"enemy_rock_beetle.png","enemy.exam_construct":"enemy_exam_construct.png","enemy.exam_construct_term":"enemy_exam_construct.png","enemy.poison_snake":"enemy_poison_snake.png"}
	return BATTLE_ART_DIR+"enemies/"+images.get(enemy_id,"enemy_moss_slime.png")

# Students used to be told apart by a colour tint; slice 3.95 abolished tints with the new character
# art, and students.json no longer carries any. This lookup stayed behind and read the missing key,
# which errored and left Roy's battle picture modulated black. Everyone fights in their true colours.
func _battle_enemy_tint(_enemy_id: String) -> Color:
	return Color.WHITE

# One enemy's shadow, picture, name and icon slot, created without a position: _layout_enemy_display
# puts every enemy where the group layout says, at battle start and again when one is called in
# mid-battle (slice 4.32, the treant's summons). The name is Dragon-Quest-late style (slice 4.30):
# plain text coloured by the HP left in it, gone when the enemy falls.
func _make_enemy_display(stage: Control, enemy: Dictionary) -> Dictionary:
	var enemy_id:=Battle.kind_of(enemy)
	var art:Texture2D=load(_enemy_texture_path(enemy_id)); var scale_factor=_battle_enemy_scale(enemy_id)
	var art_size:Vector2=art.get_size()*scale_factor
	var feet_y:=float(BATTLE_GROUND_Y-(BATTLE_FLYING_LIFT if enemy_id in BATTLE_FLYING_ENEMIES else 0))
	# A tall enemy (the 128px exam golem, the treant) would poke up behind the party status
	# windows and lose its face behind them (Chiba, 2026-12-08): shrink it to fit below them.
	var max_h: float=feet_y-BATTLE_ENEMY_TOP_Y
	if art_size.y>max_h: art_size*=max_h/art_size.y
	var shadow:=ColorRect.new(); shadow.size=Vector2(art_size.x*0.7,4); shadow.color=Color(0,0,0,0.3); shadow.mouse_filter=Control.MOUSE_FILTER_IGNORE; stage.add_child(shadow)
	var texture=TextureRect.new(); texture.modulate=_battle_enemy_tint(enemy_id); texture.texture=art; texture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; texture.stretch_mode=TextureRect.STRETCH_SCALE; texture.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST; texture.size=art_size; stage.add_child(texture)
	var name_label:=Label.new(); name_label.add_theme_font_size_override("font_size",10); name_label.add_theme_color_override("font_color",Color.WHITE); name_label.add_theme_color_override("font_outline_color",Color.BLACK); name_label.add_theme_constant_override("outline_size",4); name_label.text=str(enemy.get("name","")); name_label.size=Vector2(110,14); name_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; name_label.mouse_filter=Control.MOUSE_FILTER_IGNORE; stage.add_child(name_label)
	var tw: float=name_label.get_theme_font("font").get_string_size(name_label.text,HORIZONTAL_ALIGNMENT_LEFT,-1.0,10).x
	var icons:=GridContainer.new(); icons.name="StatusIcons"; icons.mouse_filter=Control.MOUSE_FILTER_IGNORE; icons.columns=1; icons.add_theme_constant_override("h_separation",1); icons.add_theme_constant_override("v_separation",0); stage.add_child(icons)
	return {"shadow":shadow,"texture":texture,"name":name_label,"icons":icons,"feet":feet_y,"tw":tw}

func _append_enemy_display(stage: Control, enemy: Dictionary) -> void:
	var d:=_make_enemy_display(stage,enemy)
	battle_enemy_shadows.append(d.shadow); battle_enemy_nodes.append(d.texture); battle_enemy_name_labels.append(d.name); battle_enemy_icons.append(d.icons); battle_enemy_feet.append(d.feet); battle_enemy_name_w.append(d.tw); battle_enemy_name_pos.append(Vector2.ZERO)

func _insert_enemy_display(index: int, enemy: Dictionary) -> void:
	var d:=_make_enemy_display(battle_stage,enemy)
	battle_enemy_shadows.insert(index,d.shadow); battle_enemy_nodes.insert(index,d.texture); battle_enemy_name_labels.insert(index,d.name); battle_enemy_icons.insert(index,d.icons); battle_enemy_feet.insert(index,d.feet); battle_enemy_name_w.insert(index,d.tw); battle_enemy_name_pos.insert(index,Vector2.ZERO)
	_layout_enemy_display()

# Rain over the battle stage, from the moment the Forest Blessing wakes (slice 4.37). It is a
# child of the stage, so it goes away with the stage when the battle ends.
func _start_battle_rain() -> void:
	if battle_stage == null or (battle_rain != null and is_instance_valid(battle_rain)): return
	var rain_node := CPUParticles2D.new()
	rain_node.amount = 110
	rain_node.lifetime = 0.9
	rain_node.emitting = true
	rain_node.position = Vector2(240, -4)
	rain_node.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	rain_node.emission_rect_extents = Vector2(250, 2)
	rain_node.direction = Vector2(0.25, 1)
	rain_node.spread = 4.0
	rain_node.gravity = Vector2(0, 260)
	rain_node.initial_velocity_min = 190.0
	rain_node.initial_velocity_max = 240.0
	rain_node.scale_amount_min = 0.8
	rain_node.scale_amount_max = 1.2
	rain_node.color = Color(0.75, 0.88, 1.0, 0.7)
	# Without a texture the particles draw nothing: a thin white streak, made here.
	var streak := Image.create(2, 8, false, Image.FORMAT_RGBA8)
	streak.fill(Color(1, 1, 1, 0.9))
	rain_node.texture = ImageTexture.create_from_image(streak)
	rain_node.z_index = 5
	battle_stage.add_child(rain_node)
	battle_rain = rain_node

# Where every enemy stands: centred as a group. The name goes above the head when that space is
# clear of the party windows; a tall enemy's name stands beside its head instead -- down at its
# feet it landed on the target marker over the middle hero (Chiba, slice 4.31).
# A summoner (the elder treant) is the exception: it stays pinned to the centre and the ones it
# calls in stand to its left and right, so calling a companion never shifts the treant itself
# sideways (Chiba, 2026-12-08).
func _layout_enemy_display() -> void:
	var n:=battle_enemy_nodes.size()
	var centers: Array=[]; centers.resize(n)
	var anchor:=-1
	if battle_core!=null:
		for i in range(mini(n,battle_core.enemies.size())):
			if str(battle_core.enemies[i].get("summons",""))!="": anchor=i; break
	if anchor>=0:
		centers[anchor]=BATTLE_ENEMY_CENTER_X
		var cursor: float=BATTLE_ENEMY_CENTER_X
		for i in range(anchor-1,-1,-1):
			cursor-=(battle_enemy_nodes[i+1].size.x+battle_enemy_nodes[i].size.x)/2.0+12.0
			centers[i]=cursor
		cursor=BATTLE_ENEMY_CENTER_X
		for i in range(anchor+1,n):
			cursor+=(battle_enemy_nodes[i-1].size.x+battle_enemy_nodes[i].size.x)/2.0+12.0
			centers[i]=cursor
	else:
		for i in range(n): centers[i]=BATTLE_ENEMY_CENTER_X+(i-(n-1)/2.0)*BATTLE_ENEMY_SPACING
	for i in range(n):
		var texture: TextureRect=battle_enemy_nodes[i]
		var art_size:=texture.size
		var center_x: float=float(centers[i])
		var feet_y: float=float(battle_enemy_feet[i])
		texture.position=Vector2(center_x-art_size.x/2.0,feet_y-art_size.y)
		var shadow: ColorRect=battle_enemy_shadows[i]
		shadow.position=Vector2(center_x-art_size.x*0.35,BATTLE_GROUND_Y-2)
		var top_y: float=feet_y-art_size.y
		var npos: Vector2
		if top_y>=87.0: # the name above the head clears even the tallest party windows (to y 69)
			npos=Vector2(center_x-55,top_y-16)
		else:
			var nx: float=center_x-art_size.x/2.0-114.0
			if nx<4.0: nx=center_x+art_size.x/2.0+4.0
			# A very tall enemy's head reaches into the party windows' band (y 4..69 with status
			# icons): its name stands beside the head but below that band (the treant, slice 4.32).
			npos=Vector2(nx,maxf(top_y+2.0,74.0))
		battle_enemy_name_labels[i].position=npos
		battle_enemy_name_pos[i]=npos
	# Name texts must not land on each other (review r2 #4: a flying enemy's beside-head
	# name can sit on its neighbour's above-head name). A colliding name steps down
	# until its text is clear of every name placed before it.
	var placed: Array[Rect2]=[]
	for i in range(n):
		var tw: float=float(battle_enemy_name_w[i])
		var pos: Vector2=battle_enemy_name_pos[i]
		var rect:=Rect2(pos+Vector2((110.0-tw)/2.0,0),Vector2(tw,14))
		var guard:=0
		while guard<4 and placed.any(func(r: Rect2) -> bool: return r.intersects(rect)):
			pos.y+=16.0; rect.position.y+=16.0; guard+=1
		battle_enemy_name_labels[i].position=pos
		battle_enemy_name_pos[i]=pos
		placed.append(rect)
	_refresh_status_icons()

# Battle background by place. A fight in the arena uses its own backdrop; the exam construct fight
# (in the forest boss zone) is set in the forest; everything else follows the return area.
func _battle_background_path(enemies: Array) -> String:
	if battle_return_area=="arena": return BATTLE_ART_DIR+"backgrounds/bg_arena.png"
	for enemy in enemies:
		if str(enemy.id).begins_with("enemy.exam_construct"): return BATTLE_ART_DIR+"backgrounds/bg_forest.png"
	var by_area={"forest":"bg_forest","forest_deep":"bg_forest","forest_heart":"bg_forest","trek_heart":"bg_forest","trek_deep":"bg_forest","trek_forest":"bg_forest","forest_stream":"bg_forest","forest_pass":"bg_forest","cave":"bg_cave","cave_b2":"bg_cave","cave_b3":"bg_cave","out_front":"bg_courtyard","out_yard":"bg_courtyard","tower":"bg_tower","basement":"bg_underground"}
	return BATTLE_ART_DIR+"backgrounds/%s.png" % by_area.get(battle_return_area,"bg_academy")

# Teacher opponents are the 24x36 front pictures; they are shown at a whole 2x so the pixels stay crisp.
func _battle_enemy_scale(enemy_id: String) -> float:
	return 2.0 if enemy_id.begins_with("enemy.teacher_") or TOURNAMENT_ART.has(enemy_id) else 1.0

func _add_battle_display(enemies: Array) -> void:
	_clear(); battle_party_nodes.clear(); battle_enemy_nodes.clear(); battle_enemy_shadows.clear(); battle_status_labels.clear(); battle_hp_bars.clear(); battle_mp_bars.clear(); battle_party_icons.clear(); battle_enemy_icons.clear(); battle_enemy_name_labels.clear(); battle_enemy_name_pos.clear(); battle_enemy_name_w.clear(); battle_enemy_feet.clear()
	# The menu list that _clear() makes lives on ui_layer, above mode_layer: left visible, it covers the whole
	# screen and takes every tap meant for the battle commands (slice 3.16). The battle never uses it.
	(root_box.get_parent() as Control).hide()
	var stage=Control.new(); battle_stage=stage; battle_markers.clear(); stage.name="BattleStage"; stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); stage.mouse_filter=Control.MOUSE_FILTER_IGNORE; mode_layer.add_child(stage)
	var bg=TextureRect.new(); bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); bg.texture=load(_battle_background_path(enemies)); bg.stretch_mode=TextureRect.STRETCH_SCALE; bg.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST; bg.mouse_filter=Control.MOUSE_FILTER_IGNORE; stage.add_child(bg)
	# Party backs (24x36 at 2x, staff in the right hand), centred under the stage above the command window. Drawn first so the
	# enemies (the targets) stay on top where the two overlap.
	var battle_textures=[preload("res://assets/sprites/sfc/hero_battle_back.png"),preload("res://assets/sprites/sfc/companion_m_battle_back.png"),preload("res://assets/sprites/sfc/companion_f_battle_back.png")]
	var party_count=battle_core.party.size()
	for i in range(party_count):
		var member=TextureRect.new()
		member.texture=battle_textures[min(i,battle_textures.size()-1)]
		var center_x=BATTLE_PARTY_CENTER_X+(i-(party_count-1)/2.0)*BATTLE_PARTY_SPACING
		member.position=Vector2(center_x-BATTLE_PARTY_SIZE.x/2.0,BATTLE_PARTY_TOP)
		member.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		member.size=BATTLE_PARTY_SIZE
		member.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		member.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
		stage.add_child(member)
		battle_party_nodes.append(member)
		var marker=Label.new(); marker.name="ActiveMarker%d" % i; battle_markers.append(marker); marker.text="▼"; marker.position=Vector2(center_x-6,BATTLE_PARTY_TOP-14); marker.add_theme_color_override("font_color",Color.YELLOW); marker.visible=i==battle_actor_cursor; marker.z_index=1; stage.add_child(marker) # over the enemy art: with the taller backs it sits inside a big enemy
	# Enemies: centred as a group, native size, feet on the ground line (flying ones hover above it).
	for enemy in enemies:
		_append_enemy_display(stage,enemy)
	_layout_enemy_display()
	# Status: a row of three half-transparent windows across the top.
	for i in range(battle_core.party.size()):
		var p=battle_core.party[i]
		var panel=DQWindow.box(stage,Rect2(Vector2(8+i*BATTLE_STATUS_SPACING,BATTLE_STATUS_RECT_Y),BATTLE_STATUS_RECT_SIZE),BATTLE_WINDOW_ALPHA)
		panel.add_theme_stylebox_override("panel",_status_style())
		var box=VBoxContainer.new(); box.add_theme_constant_override("separation",1); panel.add_child(box); var info=Label.new(); info.text=_battle_status_text(p); info.add_theme_font_size_override("font_size",10); info.add_theme_constant_override("line_spacing",0); info.clip_text=true; info.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS; info.custom_minimum_size=Vector2(130,24); box.add_child(info); battle_status_labels.append(info)
		var hpbar=ProgressBar.new(); hpbar.custom_minimum_size=Vector2(130,4); hpbar.show_percentage=false; hpbar.value=100.0*float(p.hp)/maxf(1.0,float(p.max_hp)); hpbar.add_theme_stylebox_override("fill",_bar_style(Color(0.15,0.82,0.25))); hpbar.add_theme_stylebox_override("background",_bar_style(Color(0.25,0.25,0.3))); box.add_child(hpbar); battle_hp_bars.append(hpbar)
		var mpbar=ProgressBar.new(); mpbar.custom_minimum_size=Vector2(130,4); mpbar.show_percentage=false; mpbar.value=100.0*float(p.mp)/maxf(1.0,float(p.max_mp)); mpbar.add_theme_stylebox_override("fill",_bar_style(Color(0.2,0.45,1.0))); mpbar.add_theme_stylebox_override("background",_bar_style(Color(0.25,0.25,0.3))); box.add_child(mpbar); battle_mp_bars.append(mpbar)
		var row:=HBoxContainer.new(); row.name="StatusIcons"; row.add_theme_constant_override("separation",1); row.visible=false; box.add_child(row); battle_party_icons.append(row)
	battle_log_panel=DQWindow.box(stage,BATTLE_LOG_RECT,BATTLE_WINDOW_ALPHA)
	battle_message_label=Label.new(); battle_message_label.add_theme_font_size_override("font_size",12); battle_message_label.add_theme_color_override("font_color",Color.WHITE); battle_message_label.autowrap_mode=TextServer.AUTOWRAP_ARBITRARY; battle_message_label.clip_text=true; battle_message_label.custom_minimum_size=Vector2(440,34); battle_message_label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER; battle_log_panel.add_child(battle_message_label)
	_refresh_status_icons()

# Slice 3.55: the stat changes of everyone, one icon a stat, from the rules' own stage counters.
func _refresh_status_icons() -> void:
	_clear_status_icons()
	for i in range(mini(battle_core.party.size(),battle_party_icons.size())):
		var row: HBoxContainer=battle_party_icons[i]
		for icon in _status_icons_of(battle_core.party[i]): row.add_child(icon)
		row.visible=row.get_child_count()>0
		_fit_status_window(row) # again: the same number of icons as before raises no resize of its own
	for i in range(mini(battle_core.enemies.size(),battle_enemy_icons.size())):
		var grid: GridContainer=battle_enemy_icons[i]
		var icons:=_status_icons_of(battle_core.enemies[i])
		# Slice 4.30: one icon at a time (the rotation runs in _process), standing beside the enemy on
		# the side away from the screen's centre, level with the enemy's middle.
		grid.columns=1
		for icon in icons: grid.add_child(icon)
		if icons.size()>0:
			var show:=int(battle_anim_clock/1.5)%icons.size()
			for j in range(icons.size()): icons[j].visible=(j==show)
		if i<battle_enemy_nodes.size() and i<battle_enemy_name_pos.size():
			var node: TextureRect=battle_enemy_nodes[i]
			var npos: Vector2=battle_enemy_name_pos[i]
			var tw: float=float(battle_enemy_name_w[i])
			if node.position.y>=68.0:
				# the name is over the head: the icon stands to the right of the name's text
				grid.position=Vector2(npos.x+55.0+tw/2.0+4.0,npos.y-2.0)
			else:
				# a tall enemy, name beside its head: the icon goes under the name
				grid.position=Vector2(npos.x+55.0-StatusIcon.SIZE.x/2.0,npos.y+16.0)
		grid.visible=icons.size()>0 and int(battle_core.enemies[i].hp)>0


func _clear_status_icons() -> void:
	for holder in battle_party_icons+battle_enemy_icons:
		for icon in holder.get_children():
			holder.remove_child(icon)
			icon.queue_free()
	for row in battle_party_icons:
		row.visible=false
		_fit_status_window(row)

# A status window is taller only while it has icons to hold: it cannot be smaller than what is in it.
# (Until slice 4.39 the frame stayed 46 tall and the icon row spilled out of it, over whatever
# stood below -- the treant's name, in Chiba's screenshot.)
func _fit_status_window(row: Control) -> void:
	var panel := row.get_parent().get_parent() as Control
	var box := row.get_parent() as Control
	var need: float = box.get_combined_minimum_size().y + 6.0 # the style's top and bottom margins
	panel.size = Vector2(BATTLE_STATUS_RECT_SIZE.x, maxf(BATTLE_STATUS_RECT_SIZE.y, need))

func _status_icons_of(actor: Dictionary) -> Array:
	var out: Array=[]
	for stat in BATTLE_STAT_NAMES: # slice 3.66: the number is the stage; a stage of 0 has no icon
		var stage:=Battle.stage_of(actor,stat)
		if stage!=0: out.append(StatusIcon.new(stat,stage>0,str(absi(stage))))
	if bool(actor.get("poisoned", false)): out.append(StatusIcon.new("poison", true, ""))
	return out

# Status windows are shorter than the command windows, so they get tighter margins.
func _status_style() -> StyleBoxFlat:
	var style:=StyleBoxFlat.new()
	style.bg_color=Color(0.063,0.063,0.125,BATTLE_WINDOW_ALPHA)
	style.border_color=Color.WHITE
	style.set_border_width_all(2)
	style.set_corner_radius_all(0)
	style.content_margin_left=6; style.content_margin_right=6; style.content_margin_top=3; style.content_margin_bottom=3
	return style

func _battle_status_text(p: Dictionary) -> String:
	return "%s Lv%d\nHP%d/%d MP%d/%d" % [p.name,p.level,_shown_hp(p),p.max_hp,p.mp,p.max_mp]

# Command buttons and the spell / item / target lists all live in the same lower-left window.
func _battle_menu_grid(columns: int, rect := BATTLE_COMMAND_RECT, alpha := BATTLE_WINDOW_ALPHA) -> GridContainer:
	if is_instance_valid(battle_log_panel): battle_log_panel.visible=false
	var panel=DQWindow.box(mode_layer,rect,alpha)
	var scroll=ScrollContainer.new(); scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED; panel.add_child(scroll)
	var grid=GridContainer.new(); grid.columns=columns; grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL; grid.add_theme_constant_override("h_separation",4); grid.add_theme_constant_override("v_separation",2); scroll.add_child(grid)
	return grid

func _battle_button(text: String, cb: Callable) -> Button:
	var b=Button.new(); b.text=text; b.custom_minimum_size=Vector2(68,26); b.size_flags_horizontal=Control.SIZE_EXPAND_FILL; b.clip_text=true; b.add_theme_font_size_override("font_size",12); DQWindow.apply(b); b.pressed.connect(cb)
	return b

func _bar_style(color: Color) -> StyleBoxFlat:
	var style=StyleBoxFlat.new(); style.bg_color=color; return style

func _show_battle_commands() -> void:
	_clear_battle_menu()
	for i in range(battle_markers.size()): battle_markers[i].visible=i==battle_actor_cursor
	if battle_message_label: battle_message_label.text="%s の ばん" % battle_core.party[battle_actor_cursor].name
	var grid=_battle_menu_grid(5)
	for pair in [["こうげき","attack"],["じゅもん","spell"],["ぼうぎょ","defend"],["どうぐ","item"],["にげる","flee"]]:
		var b=_battle_button(pair[0],func(): _battle_action(pair[1])); b.disabled=(pair[1]=="flee" and not battle_flee_allowed); grid.add_child(b)

func _start_battle_from_existing() -> void:
	_add_battle_display(battle_core.enemies); _request_battle_turn()
func _battle_exp() -> int:
	var xp:=12
	for enemy in battle_core.enemies: xp+=int(enemy.get("exp",0))
	return xp

func _record_quest_kills() -> Array[String]:
	return QuestLog.record_victory(GameState.data,battle_core.enemies,FacilityMenu.all_quests())

func _battle_victory() -> void:
	if battle_year_end_exam:
		_after_victory(0,[])
		return
	# Slice 3.47: a tournament fight gives no experience and no quest kill; the event goes on.
	if battle_tournament:
		_after_victory(0,[])
		return
	var xp:=_battle_exp(); var reports:=GameState.grant_exp(xp)
	var quest_lines:=_record_quest_kills()
	quest_lines += _record_drops()
	_battle_level_ups(reports,_after_victory.bind(xp,quest_lines))

# Gather quests (slice 467): some enemies drop a material when beaten. The roll is
# per enemy, and the line is told with the victory news.
func _record_drops() -> Array[String]:
	var lines: Array[String] = []
	for enemy in battle_core.enemies:
		if int(enemy.get("hp", 0)) > 0: continue
		var item := str(enemy.get("drop_item", ""))
		if item == "" or randf() >= float(enemy.get("drop_chance", 0.0)): continue
		GameState.data.inventory[item] = int(GameState.data.inventory.get(item, 0)) + 1
		lines.append("%sは %s を落とした！" % [str(enemy.get("name", "")), str(DataDB.get_record(item).get("name", item))])
	return lines

# The level ups are told on the battle screen, before it closes. The status windows show the new level and maximum;
# the log and the turn markers give way to the conversation window.
func _battle_level_ups(reports: Array, on_done: Callable) -> void:
	if not route_test and not reports.is_empty():
		for fighter in battle_core.party:
			for member in GameState.data.party:
				if str(member.id)!=str(fighter.id): continue
				for key in ["level","hp","mp","max_hp","max_mp"]: fighter[key]=member[key]
		if is_instance_valid(battle_log_panel): battle_log_panel.hide()
		for marker in battle_markers: marker.hide()
	show_level_ups(reports,on_done)

func _after_victory(xp: int, quest_lines: Array[String]) -> void:
	if runner.waiting:
		_leave_battle(_back_to_story)
		return
	_leave_battle(func():
		_clear(); _label("勝利！ 経験値 %d" % xp,22)
		for line in quest_lines: _label(line,12)
		_button("続ける",_leave_battle.bind(_restore_battle_field)))

# The field comes back first, then the event that asked for the battle goes on.
func _back_to_story() -> void:
	_restore_battle_field()
	runner.battle_done()

func _party_wiped() -> void:
	_clear_status_icons()
	battle_round_events.clear(); battle_event_index=0
	if battle_year_end_exam:
		GameState.data.flags["ch01.year_end_exam_lost"]=true
		_leave_battle(_back_to_story)
		return
	# Slice 3.47: losing a tournament match is not game over. The event learns of it by the flag and goes on.
	if battle_tournament:
		GameState.data.flags["ch01.tm_lost"]=true
		_leave_battle(_back_to_story)
		return
	# Slice 3.59b1: on the way home after the crash a lost fight is not game over; the three come to where they landed.
	# A battle inside an event is left to that event, except the "trek" ones (the swarm, the elder treant): that scene
	# is dropped without its flag, so it happens again on the way back (slices 3.59b2, 3.59c).
	var flags: Dictionary=GameState.data.flags
	if battle_trek: runner.cancel()
	if not runner.active and flags.get("ch01.bond_crashed",false) and not flags.get("ch01.bond_done",false):
		_leave_battle(_wake_at_crash_site)
		return
	_leave_battle(_game_over)

func _wake_at_crash_site() -> void:
	GameState.heal_party()
	for p in GameState.data.party: p["poisoned"]=false
	_clear(); _setup_field_map("trek_heart",Vector2i(18,10)); GameState.data.location="forest"
	_say_once(str(GameState.data.party[1].name),DataDB.text("bond.landed_ben"))

func _restore_battle_field() -> void:
	_clear()
	_setup_field_map(battle_return_area,battle_return_cell) # also switches the BGM back to the area's track
func _game_over() -> void:
	_clear(); _label("ゲームオーバー",26); _label("オートセーブがあればタイトルから再開できます"); _button("タイトルへ",show_title)
func show_chapter_end() -> void:
	var area: String = field_map.area_id if is_instance_valid(field_map) else "out_front"
	var cell: Vector2i = field_map.cell if is_instance_valid(field_map) else Vector2i(-1,-1)
	# Slice 3.52: the same card closes the first term (after the report) and, after the year-end exam, the chapter.
	_clear(); _label(DataDB.text("chapter1.title" if GameState.data.flags.get("ch01.year1_done",false) else "term1.title"),30); _label(DataDB.text("chapter1.subtitle"),14); _label("プレイ時間 %.1f 分" % (GameState.data.playtime/60.0),12)
	_button("学院を歩く",func(): _clear(); _setup_field_map(area,cell); GameState.data.location=_location_for(area); _announce_objective())
func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
		if field_command.is_open(): field_command.close()
		elif can_open_command(): show_menu()

# The top-left entry and ESC open the same command window, only while the field is free.
func can_open_command() -> bool:
	if not is_instance_valid(field_map) or dialogue_box != null or field_transitioning or runner.active or sleeping or battle_changing: return false
	return not (battle_stage != null and is_instance_valid(battle_stage))
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and battle_round_events.size()>0:
		battle_event_timer=0; battle_event_index+=1; _play_next_battle_event(); get_viewport().set_input_as_handled()

func _run_route_test() -> void:
	# Chapter 1 flow, driven through the same handlers the field uses. Dialogue, choices
	# (always option 0), fades and battles resolve synchronously in route_test mode.
	var checks: Array = []
	var flag:=func(id: String) -> bool: return bool(GameState.data.flags.get(id,false))
	var joined:=func() -> int: return GameState.data.party.filter(func(p): return p.joined).size()
	GameState.new_game(["アリス","ベン","クロエ"])
	_clear(); ambient.reset(); _setup_field_map("hall_main",Vector2i(15,9))
	runner.run("opening")
	checks.append(["character creation -> opening: hero alone on day 1",joined.call()==1 and GameState.data.day==1])
	checks.append(["tour visits every spot in order and ends at the dorm (the dorm talk ends there too)",route_visited==["out_front","cls_01","an1_dining","an2_shop","m2_hall","d1_2m","d1_2m"] and flag.call("ch01.tour_done") and field_map.area_id=="d1_2m" and not runner.active])
	_on_field_interaction("dorm","dorm")
	var auto=SaveManager.core.load_game("save_auto")
	checks.append(["sleeping advances to day 2, heals and autosaves",GameState.data.day==2 and auto!=null and auto.day==2])
	_fade_free_move("cls_01",Vector2i(7,11))
	_on_field_interaction("classroom","lesson")
	checks.append(["lesson: male companion joins (party of 2), both learn Fire",flag.call("ch01.lesson_done") and joined.call()==2 and GameState.data.party[0].spells.has("spell.fire_1") and GameState.data.party[1].spells.has("spell.fire_1")])
	_on_field_interaction("classroom","lesson")
	checks.append(["practical briefing: female companion joins (party of 3)",flag.call("ch01.practical_briefed") and joined.call()==3 and GameState.data.party[2].spells.has("spell.fire_1")])
	_fade_free_move("cls_02",Vector2i(7,11))
	var due:=_due_trigger()
	if due!="": runner.run(due)
	checks.append(["healing lesson: all three learn Heal",due=="lesson2" and flag.call("ch01.lesson2_done") and GameState.data.party.all(func(p): return p.spells.count("spell.heal")==1)])
	_fade_free_move("cave_b3",Vector2i(24,5))
	var herbs:=int(GameState.data.inventory.get("item.herb",0))
	_on_field_interaction("cave_teacher","mira")
	auto=SaveManager.core.load_game("save_auto")
	checks.append(["cave goal: 2 herbs, cave_done, autosave",flag.call("ch01.cave_done") and int(GameState.data.inventory["item.herb"])==herbs+2 and auto!=null and bool(auto.flags.get("ch01.cave_done",false))])
	runner.run("cave_return")
	_fade_free_move("cls_01",Vector2i(7,11))
	_on_field_interaction("classroom","lesson")
	checks.append(["free period begins in the classroom",flag.call("ch01.free_started") and not flag.call("ch01.exam_announced")])
	for event in ["elective_element","elective_element","elective_healing","elective_illusion","elective_barrier","elective_alchemy","elective_potion","elective_stars","ev_ben_yard","ev_ben_bath","ev_chloe_green","ev_chloe_shop"]:
		runner.run(event)
	for quest in FacilityMenu.all_quests().filter(func(q): return str(q.id) in ["quest.ch01.sub02","quest.ch01.sub06","quest.ch01.sub07"]):
		QuestLog.accept(GameState.data,quest)
		var kills: Array=[]
		for i in int(quest.target_count): kills.append({"id":quest.target_enemy,"hp":0})
		QuestLog.record_victory(GameState.data,kills,[quest])
		QuestLog.report(GameState.data,quest)
	due=_due_trigger()
	if due!="": runner.run(due)
	checks.append(["all goals met -> assembly in the hall announces the exam",due=="assembly" and field_map.area_id=="hall_main" and flag.call("ch01.exam_announced")])
	_fade_free_move("forest_heart",Vector2i(15,9))
	_on_field_interaction("boss","exam_construct")
	checks.append(["exam battle won against the construct and autosaved",flag.call("ch01.exam.passed") and FileAccess.file_exists("user://save_auto.json")])
	_fade_free_move("forest",Vector2i(24,25))
	due=_due_trigger()
	if due!="": runner.run(due)
	checks.append(["way back: the rescue event resolves the forest",due=="forest_return" and flag.call("ch01.forest_resolved")])
	_fade_free_move("cls_01",Vector2i(7,11))
	_on_field_interaction("classroom","lesson")
	checks.append(["report -> first term card",flag.call("ch01.report_done") and SceneRouter.current_mode=="chapter1_end" and _has_label(root_box,DataDB.text("term1.title"))])
	checks.append(["all route battles won",route_failures==0])
	var failed:=0
	for check in checks:
		print(("PASS: " if check[1] else "FAIL: ")+str(check[0]))
		if not check[1]: failed+=1
	get_tree().quit(1 if failed>0 else 0)

func _fade_free_move(area: String, spawn: Vector2i) -> void:
	field_map.setup(area,spawn); GameState.data.location=_location_for(area)

func _has_label(node: Node, text: String) -> bool:
	for child in node.get_children():
		if child is Label and child.text==text: return true
	return false
