extends Node
const Campus = preload("res://scripts/core/campus.gd")
const Electives = preload("res://scripts/core/electives.gd")
signal say(speaker: String, text: String)
signal choice_requested(prompt: String, options: Array)
signal battle_requested(enemies: Array, win_condition: Dictionary)
signal finished(event_id: String)
signal level_up_requested(reports: Array)
signal goto_requested(area: String, spawn: Vector2i)
signal sleep_requested
signal together_requested
signal stage_clear_requested
signal caption_requested(text: String, seconds: float)
signal days_requested(days: int)
signal fade_requested(to: String, seconds: float)
signal bgm_requested(track: String)
signal actor_enter_requested(actor: String, from: Vector2i, to: Vector2i, face: String, leaves: bool)
signal gather_requested(spec: Dictionary)
signal arena_entrance_requested(who: String)
signal stage_requested(id: String, override: Dictionary)
signal fx_requested(kind: String, from: String, to: String, power: float)
signal movie_requested(src: String, failsafe: float, fallback_fx: String)
var active := false
var commands: Array = []
var cursor := 0
var waiting := false
var current_event := ""
# Slice 3.28: the spell picked in an elective classroom, and whether this event taught it.
var elective_spell := ""
var elective_learned := false
# Route test: waits and fades finish at once (R2).
var instant := false
func run(event_id: String) -> void:
	var raw = DataDB.files.get("events/%s.json" % event_id, [])
	GameState.data.scene_together=false
	commands = raw.duplicate(true) if raw is Array else []; cursor=0; current_event=event_id; elective_spell=""; elective_learned=false; waiting=false; active=true; EventBus.event_started.emit(event_id); _next()
func advance() -> void:
	if waiting: waiting=false; _next()
func battle_done() -> void: waiting=false; _next()
# goto_area / sleep / actor_enter / gather: main calls this when its animation has finished.
func async_done() -> void: waiting=false; _next()
func cancel() -> void:
	commands=[]; cursor=0; waiting=false; active=false
	if GameState.data!=null: GameState.data.scene_together=false
func choose(index: int) -> void:
	if not waiting: return
	var command: Dictionary = commands[cursor-1]
	var options: Array = command.get("options", [])
	if index < 0 or index >= options.size(): return
	var branch: Array = options[index].get("commands", [])
	for j in range(branch.size()): commands.insert(cursor+j, branch[j])
	waiting=false; _next()
func _next() -> void:
	while cursor < commands.size():
		var cmd: Dictionary = commands[cursor]; cursor+=1
		match str(cmd.get("op", "")):
			"say":
				var key:=str(cmd.get("text_key",""))
				# Slice 3.46: the second term counts its own two classes.
				if key=="elective.count" and GameState.data.flags.get("ch01.second_term",false): key="elective.count_term2"
				var line=DataDB.text(key)
				var speaker=str(cmd.get("speaker",""))
				for i in range(GameState.data.party.size()):
					var placeholder="{m%d}" % i
					line=line.replace(placeholder,str(GameState.data.party[i].name))
					speaker=speaker.replace(placeholder,str(GameState.data.party[i].name))
				line=line.replace("{day}",str(GameState.data.day)).replace("{goal}",str(Campus.objective(GameState.data.flags,int(GameState.data.day),GameState.data.quests,GameState.data.party).text))
				line=line.replace("{electives}",str(Electives.taken(GameState.data.flags)))
				if elective_spell!="":
					var record: Dictionary=DataDB.get_record(elective_spell)
					line=line.replace("{spell}",str(record.name)).replace("{spell_desc}",DataDB.text(str(record.description_key)))
				waiting=true; say.emit(speaker,line); return
			"flag":
				GameState.data.flags[str(cmd.id)]=cmd.get("value",true); EventBus.flag_changed.emit(str(cmd.id),cmd.get("value",true))
			"advance_year":
				# Slice 4.54 (R18): the school year moves on (never backwards).
				GameState.data.year = maxi(GameState.data.year, int(cmd.get("to", GameState.data.year + 1)))
			"give":
				if cmd.has("item"): GameState.data.inventory[str(cmd.item)]=int(GameState.data.inventory.get(str(cmd.item),0))+int(cmd.get("count",1))
				if cmd.has("gold"): GameState.data.gold += int(cmd.gold)
				if cmd.has("gear"): GameState.data.gear[str(cmd.gear)]=int(GameState.data.gear.get(str(cmd.gear),0))+int(cmd.get("count",1))
				if cmd.has("exp"):
					var reports: Array=GameState.grant_exp(int(cmd.exp))
					if not reports.is_empty(): waiting=true; level_up_requested.emit(reports); return
			"rejoin":
				var reports: Array=GameState.raise_companions(int(cmd.level))
				if not reports.is_empty(): waiting=true; level_up_requested.emit(reports); return
			"raise_hero":
				var target := int(cmd.get("level", 0))
				if cmd.has("add_levels"):
					var hero_level := 0
					if GameState.data.party.size() > 0: hero_level = int(GameState.data.party[0].level)
					target = hero_level + int(cmd.add_levels)
				var reports: Array=GameState.raise_hero(target)
				if not reports.is_empty(): waiting=true; level_up_requested.emit(reports); return
			"raise_party":
				var party_reports: Array=GameState.raise_party_add(int(cmd.get("add_levels", 0)))
				if not party_reports.is_empty(): waiting=true; level_up_requested.emit(party_reports); return
			"join":
				var index:=int(cmd.get("member",0))
				if index>0 and index<GameState.data.party.size():
					GameState.data.party[index]["joined"]=true
					_learn(index,cmd.get("spells",[]))
			"learn":
				_learn(int(cmd.get("member",0)),cmd.get("spells",[]))
				Electives.sync_companions(GameState.data.party)
			"autosave": SaveManager.save_slot("save_auto")
			"heal_party": GameState.heal_party()
			"elective_choice":
				var steps: Array=_elective_steps(cmd)
				for j in range(steps.size()): commands.insert(cursor+j,steps[j])
			"elective_pick": elective_spell=str(cmd.spell)
			"elective_learn":
				_learn(0,[elective_spell])
				Electives.sync_companions(GameState.data.party)
				elective_learned=true
				if GameState.data.flags.get("ch01.second_term",false):
					_set_flag(Electives.TERM2_FLAGS[mini(Electives.taken(GameState.data.flags),Electives.TERM2_FLAGS.size()-1)])
					if Electives.taken(GameState.data.flags)>=Electives.TERM2_FLAGS.size(): _set_flag(Electives.READY_FLAG)
				else: _set_flag(Electives.flag_of(elective_spell))
			"elective_notice":
				var keys: Array=Electives.notices(GameState.data.flags)
				for j in range(keys.size()): commands.insert(cursor+j,{"op":"say","speaker":"","text_key":keys[j]})
			"companion_notice":
				var key: String=Electives.follow_up(str(cmd.get("who","")),GameState.data.flags)
				if key!="": commands.insert(cursor,{"op":"say","speaker":"","text_key":key})
			"goto_area":
				var at: Array=cmd.get("spawn",[0,0])
				waiting=true; goto_requested.emit(str(cmd.get("area","out_front")),Vector2i(int(at[0]),int(at[1]))); return
			"sleep": waiting=true; sleep_requested.emit(); return
			# Slice 3.46: the companions are part of this scene even while the hero goes alone (until the event ends).
			"together": GameState.data.scene_together=true; together_requested.emit()
			# Slice 3.44: a card on the dark screen, and time passing (several days at once).
			"caption": waiting=true; caption_requested.emit(DataDB.text(str(cmd.get("text_key",""))),float(cmd.get("seconds",2.5))); return
			"advance_days": waiting=true; days_requested.emit(int(cmd.get("days",1))); return
			"actor_enter":
				var from: Array=cmd.get("from",[0,0]); var to: Array=cmd.get("to",[0,0])
				waiting=true; actor_enter_requested.emit(str(cmd.get("actor","")),Vector2i(int(from[0]),int(from[1])),Vector2i(int(to[0]),int(to[1])),str(cmd.get("face","")),bool(cmd.get("exit",false))); return
			"gather": waiting=true; gather_requested.emit(cmd); return
			# Slice 3.64: a tournament opponent comes in through the arena gate.
			"arena_entrance": waiting=true; arena_entrance_requested.emit(str(cmd.get("who",""))); return
			"stage": stage_requested.emit(str(cmd.get("id","")),cmd)
			# Slice 3.69d: under a black fade, the crowd leaves before the field is seen again (the scene is over from here).
			"clear_stage": GameState.data.scene_together=false; stage_clear_requested.emit()
			"fx": waiting=true; fx_requested.emit(str(cmd.get("kind","")),str(cmd.get("from","hero")),str(cmd.get("to","")),float(cmd.get("power",1.0))); return
			"movie": waiting=true; movie_requested.emit(str(cmd.get("src","")),float(cmd.get("failsafe",16.0)),str(cmd.get("fallback_fx",""))); return
			"battle": waiting=true; battle_requested.emit(cmd.get("enemies",[]),cmd.get("win_condition",{})); return
			"move": SceneRouter.go(str(cmd.get("target","school")))
			"wait":
				if not instant:
					waiting=true; get_tree().create_timer(float(cmd.get("seconds",0.2))).timeout.connect(advance); return
			"fade":
				waiting=true; fade_requested.emit(str(cmd.get("to","clear")),float(cmd.get("seconds",0.5))); return
			"bgm": bgm_requested.emit(str(cmd.get("track","")))
			"choice":
				var options: Array = cmd.get("options", [])
				waiting=true; choice_requested.emit(str(cmd.get("prompt", "どうしますか？")).replace("{m0}",str(GameState.data.party[0].name)).replace("{left}",str(Electives.limit(GameState.data.flags)-Electives.taken(GameState.data.flags))),options); return
			"if":
				var cond: Dictionary = cmd.get("condition", {})
				var actual = GameState.data.flags.get(str(cond.get("flag", "")), false)
				# {"member": i, "spell": id}: whether that member knows the spell.
				if cond.has("spell"): actual = GameState.data.party[int(cond.get("member", 0))].spells.has(str(cond.spell))
				var branch: Array = cmd.get("then", []) if actual == cond.get("equals", true) else cmd.get("else", [])
				for j in range(branch.size()): commands.insert(cursor + j, branch[j])
	active=false
	GameState.data.scene_together=false
	EventBus.event_finished.emit(current_event)
	finished.emit(current_event)
# Slice 3.28: what happens in an elective classroom. {"field", "lesson"}: with something to learn, the list of its
# spells, then the question about the one picked, then the lesson. Otherwise one line from the teacher.
func _elective_steps(cmd: Dictionary) -> Array:
	var field:=str(cmd.get("field",""))
	var info: Array=Electives.FIELDS[field]
	var full: bool=Electives.taken(GameState.data.flags)>=Electives.limit(GameState.data.flags)
	var open: Array=Electives.available(field,GameState.data.flags,GameState.data.party[0].spells)
	if full or open.is_empty():
		return [{"op":"say","speaker":info[2],"text_key":"elective.%s.%s" % [field,"full" if full else "empty"]}]
	var options: Array=[]
	for id in open:
		var spell: Dictionary=DataDB.get_record(id)
		var confirm:={"op":"choice","prompt":"覚える呪文：%s　MP%d\n%s\nこの授業を受けますか？（残り{left}）" % [spell.name,int(spell.mp_cost),DataDB.text(str(spell.description_key))],"options":[
			{"text":"受ける","commands":[{"op":"elective_pick","spell":id}]+cmd.get("lessons",{}).get(id,cmd.get("lesson",[])).duplicate(true)},
			{"text":"もどる","commands":[cmd]}]}
		options.append({"text":"%s　MP%d" % [spell.name,int(spell.mp_cost)],"commands":[confirm]})
	options.append({"text":"やめる","commands":[]})
	return [{"op":"choice","prompt":"%s：どの授業を受けますか？（残り{left}）" % info[3],"options":options}]
func _set_flag(flag: String) -> void:
	GameState.data.flags[flag]=true; EventBus.flag_changed.emit(flag,true)
func _learn(index: int, spells: Array) -> void:
	if index<0 or index>=GameState.data.party.size(): return
	var known: Array=GameState.data.party[index].spells
	for spell_id in spells:
		if not known.has(str(spell_id)): known.append(str(spell_id))
