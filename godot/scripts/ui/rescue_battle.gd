extends Node
# Slice 3.41: the story fight on the way back from the exam golem. It runs on the ordinary battle screen but by its
# own order, so it cannot be lost: the great wolf strikes first (everyone is left with 1 HP), the party has one
# command each (no running away), then the vice-principal steps in and ends it with Hellfire. The wolf is never
# asked for a turn of its own (main._request_battle_turn hands every turn to next_turn()).
const Battle = preload("res://scripts/core/battle_core.gd")
const SpellFx = preload("res://scripts/ui/spell_fx.gd")
const ELENA_WALK = preload("res://assets/sprites/sfc/npc_elena_walk_sfc.png")
const ELENA := {"id": "guest.elena", "name": "エレナ", "level": 60, "hp": 999, "mp": 999, "magic": 99, "defense": 99, "speed": 99, "spells": ["spell.hellfire"]}
const HELLFIRE_SECONDS := 2.6
const ELENA_FEET := Vector2(150, 176) # in front of the party, left of the wolf

signal said

var main: Node
var active := false
var turns: Array[String] = [] # the party members who still have their command
var elena_node: TextureRect

func begin() -> void:
	active = true
	turns.clear()
	var stage: Control = main.battle_stage
	var token: int = main._transition_token
	var core = main.battle_core
	main._battle_message(DataDB.text("rescue.appear"))
	await _wait(1.2)
	if _gone(stage, token): return
	await _say("{m1}", "rescue.appear_m1")
	await _say("{m2}", "rescue.appear_m2")
	if _gone(stage, token): return
	# the wolf lunges before anyone can move
	var wolf: Control = main.battle_enemy_nodes[0]
	var home := wolf.position
	var lunge := wolf.create_tween()
	lunge.tween_property(wolf, "position", home + Vector2(0, 28), 0.15)
	lunge.tween_property(wolf, "position", home, 0.25)
	for node in main.battle_party_nodes:
		var middle: Vector2 = node.position + node.size / 2.0
		SpellFx.play(stage, "claw", middle, middle, 1.3)
	_shake(stage)
	AudioManager.sfx("hit")
	for event in core.crush_party(str(core.enemies[0].id)):
		main._show_blow(event, DataDB.text("rescue.crushed"))
	_keep()
	await _wait(1.0)
	if _gone(stage, token): return
	await _say("", "rescue.crushed")
	if _gone(stage, token): return
	for member in core.party: turns.append(str(member.id))
	next_turn()

func next_turn() -> void:
	if turns.is_empty():
		_arrival(); return
	var id: String = turns.pop_front()
	main.battle_turn_actor = id
	for i in range(main.battle_names.size()):
		if main.battle_names[i] == id: main.battle_actor_cursor = i
	main._show_battle_commands()

func _arrival() -> void:
	var stage: Control = main.battle_stage
	var token: int = main._transition_token
	var core = main.battle_core
	main.battle_turn_actor = ""
	main._clear_battle_menu()
	for marker in main.battle_markers: marker.visible = false
	core.add_guest(ELENA)
	_add_elena(stage)
	await _wait(0.6)
	if _gone(stage, token): return
	await _say("エレナ", "rescue.elena_in")
	await _say("エレナ", "rescue.elena_cast")
	if _gone(stage, token): return
	var wolf: Dictionary = core.enemies[0]
	var wolf_node: Control = main.battle_enemy_nodes[0]
	var held := int(wolf.hp)
	var events: Array = _cast_hellfire()
	main.battle_held_hp[str(wolf.id)] = held # it stands until the fire lands
	main._battle_message("エレナの ヘルファイア！")
	var hand := elena_node.position + Vector2(elena_node.size.x / 2.0, 20.0)
	SpellFx.play(stage, "hellfire", hand, wolf_node.position + wolf_node.size / 2.0, 1.0, HELLFIRE_SECONDS)
	await _wait(HELLFIRE_SECONDS * SpellFx.IMPACT)
	if _gone(stage, token): return
	AudioManager.sfx("hit")
	_shake(stage, 9.0, 14)
	for event in events:
		if event.type == "damage": main._show_blow(event, "エレナの ヘルファイア！ %sに %dの ダメージ！！" % [wolf.name, event.amount])
	await _wait(HELLFIRE_SECONDS * (1.0 - SpellFx.IMPACT) + 0.2)
	if _gone(stage, token): return
	main._battle_message("%sは 灰に なった！" % wolf.name)
	await _wait(1.4)
	if _gone(stage, token): return
	active = false
	main._leave_battle(main._back_to_story if main.runner.waiting else main._restore_battle_field)

func _cast_hellfire() -> Array:
	var command := Battle.spell_command(DataDB.get_record("spell.hellfire"))
	command.target_id = str(main.battle_core.enemies[0].id)
	return main.battle_core.act(ELENA.id, command)

# The route test has no screen: the same rules in one go.
func resolve_at_once() -> void:
	main.battle_core.crush_party(str(main.battle_core.enemies[0].id))
	main.battle_core.add_guest(ELENA)
	_cast_hellfire()
	_keep()
	if int(main.battle_core.enemies[0].hp) > 0: main.route_failures += 1

func _add_elena(stage: Control) -> void:
	var back := AtlasTexture.new()
	back.atlas = ELENA_WALK
	back.region = Rect2(24, 3 * 36, 24, 36) # standing, seen from behind
	elena_node = TextureRect.new()
	elena_node.name = "GuestElena"
	elena_node.texture = back
	elena_node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	elena_node.size = Vector2(48, 72)
	elena_node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	elena_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var goal := ELENA_FEET - Vector2(24, 72)
	elena_node.position = goal + Vector2(-190, 0)
	stage.add_child(elena_node)
	elena_node.create_tween().tween_property(elena_node, "position", goal, 0.45)

# The party's HP and MP go to the save as they stand.
func _keep() -> void:
	for fighter in main.battle_core.party:
		for member in GameState.data.party:
			if str(member.id) == str(fighter.id): member.hp = fighter.hp; member.mp = fighter.mp

func _shake(stage: Control, strength := 5.0, count := 8) -> void:
	var tween := stage.create_tween()
	for i in range(count): tween.tween_property(stage, "position", Vector2(randf_range(-1.0, 1.0), randf_range(-0.7, 0.7)) * strength * (1.0 - float(i) / count), 0.04)
	tween.tween_property(stage, "position", Vector2.ZERO, 0.04)

# A line in the conversation window, tapped through; returns when it has been read.
func _say(speaker: String, key: String) -> void:
	for i in range(GameState.data.party.size()): speaker = speaker.replace("{m%d}" % i, str(GameState.data.party[i].name))
	main.start_talk([{"speaker": speaker, "text": DataDB.text(key)}], func(): said.emit())
	await said

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

# The battle was left from outside (back to the title): nothing more happens.
func _gone(stage: Control, token: int) -> bool:
	return not active or token != main._transition_token or not is_instance_valid(stage) or main.battle_stage != stage
