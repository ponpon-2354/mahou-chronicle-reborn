extends Node

var failures := 0

func _ready() -> void:
	call_deferred("_run")

func _check(label: String, passed: bool) -> void:
	print(("PASS: " if passed else "FAIL: ") + label)
	if not passed:
		failures += 1

func _run() -> void:
	var main=load("res://scenes/Main.tscn").instantiate()
	get_tree().root.add_child(main)
	await get_tree().process_frame
	GameState.new_game(["アリス","ベン","クロエ"],[0,1,2],"normal")
	for member in GameState.data.party:
		member.joined=true
	GameState.data.location="forest"
	DataDB.records["test.drive_enemy"]={
		"id":"test.drive_enemy",
		"name":"試験用スライム",
		"hp":100,
		"mp":0,
		"attack":1,
		"defense":0,
		"mdef":0,
		"speed":1,
		"exp":0,
		"resistances":{},
		"is_enemy":true
	}
	main._start_battle(["test.drive_enemy"],{})
	await get_tree().process_frame
	_check("Main creates battle stage and first command menu",is_instance_valid(main.battle_stage) and not main.battle_turn_actor.is_empty())
	var actors:Array=[]
	for _turn in range(3):
		var actor_id=str(main.battle_turn_actor)
		actors.append(actor_id)
		var attack_button=_find_button(main,"こうげき")
		_check("attack command is available for %s" % actor_id,attack_button!=null)
		if attack_button==null:
			break
		attack_button.pressed.emit()
		if _turn<2:
			var previous=actor_id
			for _frame in range(120):
				await get_tree().create_timer(0.1).timeout
				if main.battle_turn_actor!=previous and main.battle_round_events.is_empty():
					break
	var completed_round=false
	for _frame in range(120):
		await get_tree().create_timer(0.1).timeout
		if main.battle_turn_actor=="student.0" and main.battle_round_events.is_empty():
			completed_round=true
			break
	_check("three sequential party commands complete a round and redisplay commands",actors==["student.0","student.1","student.2"] and completed_round and _find_button(main,"こうげき")!=null)
	main.free()
	get_tree().quit(1 if failures>0 else 0)

func _find_button(node: Node, label: String) -> Button:
	if node is Button and node.text==label:
		return node
	for child in node.get_children():
		var found=_find_button(child,label)
		if found!=null:
			return found
	return null
