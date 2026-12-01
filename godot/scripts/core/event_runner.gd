extends Node
const Electives = preload("res://scripts/core/electives.gd")
signal say(speaker: String, text: String)
signal choice_requested(prompt: String, options: Array)
signal battle_requested(enemies: Array, win_condition: Dictionary)
signal finished(event_id: String)
signal level_up_requested(reports: Array)
signal goto_requested(area: String, spawn: Vector2i)
signal sleep_requested
signal fade_requested(to: String, seconds: float)
signal bgm_requested(track: String)
signal actor_enter_requested(actor: String, from: Vector2i, to: Vector2i, face: String, leaves: bool)
signal gather_requested(spec: Dictionary)
signal stage_requested(id: String, override: Dictionary)
signal fx_requested(kind: String, from: String, to: String, power: float)
var active := false
var commands: Array = []
var cursor := 0
var waiting := false
var current_event := ""
# Route test: waits and fades finish at once (R2).
var instant := false
func run(event_id: String) -> void:
	var raw = DataDB.files.get("events/%s.json" % event_id, [])
	commands = raw.duplicate(true) if raw is Array else []; cursor=0; current_event=event_id; waiting=false; active=true; EventBus.event_started.emit(event_id); _next()
func advance() -> void:
	if waiting: waiting=false; _next()
func battle_done() -> void: waiting=false; _next()
# goto_area / sleep / actor_enter / gather: main calls this when its animation has finished.
func async_done() -> void: waiting=false; _next()
func cancel() -> void: commands=[]; cursor=0; waiting=false; active=false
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
				var line=DataDB.text(str(cmd.get("text_key","")))
				var speaker=str(cmd.get("speaker",""))
				for i in range(GameState.data.party.size()):
					var placeholder="{m%d}" % i
					line=line.replace(placeholder,str(GameState.data.party[i].name))
					speaker=speaker.replace(placeholder,str(GameState.data.party[i].name))
				line=line.replace("{electives}",str(Electives.count(GameState.data.flags)))
				waiting=true; say.emit(speaker,line); return
			"flag":
				GameState.data.flags[str(cmd.id)]=cmd.get("value",true); EventBus.flag_changed.emit(str(cmd.id),cmd.get("value",true))
			"give":
				if cmd.has("item"): GameState.data.inventory[str(cmd.item)]=int(GameState.data.inventory.get(str(cmd.item),0))+int(cmd.get("count",1))
				if cmd.has("gold"): GameState.data.gold += int(cmd.gold)
				if cmd.has("exp"):
					var reports: Array=GameState.grant_exp(int(cmd.exp))
					if not reports.is_empty(): waiting=true; level_up_requested.emit(reports); return
			"join":
				var index:=int(cmd.get("member",0))
				if index>0 and index<GameState.data.party.size():
					GameState.data.party[index]["joined"]=true
					_learn(index,cmd.get("spells",[]))
			"learn": _learn(int(cmd.get("member",0)),cmd.get("spells",[]))
			"autosave": SaveManager.save_slot("save_auto")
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
			"actor_enter":
				var from: Array=cmd.get("from",[0,0]); var to: Array=cmd.get("to",[0,0])
				waiting=true; actor_enter_requested.emit(str(cmd.get("actor","")),Vector2i(int(from[0]),int(from[1])),Vector2i(int(to[0]),int(to[1])),str(cmd.get("face","")),bool(cmd.get("exit",false))); return
			"gather": waiting=true; gather_requested.emit(cmd); return
			"stage": stage_requested.emit(str(cmd.get("id","")),cmd)
			"fx": waiting=true; fx_requested.emit(str(cmd.get("kind","")),str(cmd.get("from","hero")),str(cmd.get("to","")),float(cmd.get("power",1.0))); return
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
				waiting=true; choice_requested.emit(str(cmd.get("prompt", "どうしますか？")).replace("{m0}",str(GameState.data.party[0].name)).replace("{left}",str(Electives.LIMIT-Electives.count(GameState.data.flags))),options); return
			"if":
				var cond: Dictionary = cmd.get("condition", {})
				var actual = GameState.data.flags.get(str(cond.get("flag", "")), false)
				# {"member": i, "spell": id}: whether that member knows the spell.
				if cond.has("spell"): actual = GameState.data.party[int(cond.get("member", 0))].spells.has(str(cond.spell))
				var branch: Array = cmd.get("then", []) if actual == cond.get("equals", true) else cmd.get("else", [])
				for j in range(branch.size()): commands.insert(cursor + j, branch[j])
	active=false
	EventBus.event_finished.emit(current_event)
	finished.emit(current_event)
func _learn(index: int, spells: Array) -> void:
	if index<0 or index>=GameState.data.party.size(): return
	var known: Array=GameState.data.party[index].spells
	for spell_id in spells:
		if not known.has(str(spell_id)): known.append(str(spell_id))
