extends Node
# Slice 3.41: the story fight on the way back from the exam golem. It runs on the ordinary battle screen but by its
# own order, so it cannot be lost: the great wolf strikes first (everyone is left with 1 HP), the party has one
# command each (no running away), then the vice-principal steps in and ends it with Hellfire. The wolf is never
# asked for a turn of its own (main._request_battle_turn hands every turn to next_turn()).
# Slice 3.67: before those commands Gareth, an older student on patrol, steps in with Heal Circle and then Fira,
# which never beats the wolf. He is scripted and stays until the end.
const Battle = preload("res://scripts/core/battle_core.gd")
const SpellFx = preload("res://scripts/ui/spell_fx.gd")
const IntroMovie = preload("res://scripts/ui/intro_movie.gd")
const ELENA_WALK = preload("res://assets/sprites/sfc/npc_elena_walk_sfc.png")
const GARETH_WALK = preload("res://assets/sprites/sfc/npc_student_m2_walk_sfc.png")
const GARETH_UNHOODED = preload("res://assets/sprites/sfc/npc_gareth_unhooded_battle_back.png")
const GARETH_UNHOODED_SIZE := Vector2(80, 80) # the 64x64 back at 1.25x: as tall as he stood with the hood up
const GARETH := {"id": "guest.gareth", "name": "ガレス", "level": 14, "hp": 120, "mp": 60, "magic": 40, "defense": 20, "speed": 60, "spells": ["spell.heal_circle", "spell.fire_2"]}
const GARETH_FEET := Vector2(330, 176) # in front of the party, right of the wolf
const ELENA := {"id": "guest.elena", "name": "エレナ", "level": 60, "hp": 999, "mp": 999, "magic": 99, "defense": 99, "speed": 99, "spells": ["spell.hellfire"]}
const HELLFIRE_SECONDS := 2.6
const ELENA_FEET := Vector2(150, 176) # in front of the party, left of the wolf

signal said

var main: Node
var active := false
var turns: Array[String] = [] # the party members who still have their command
var elena_node: TextureRect
var gareth_node: TextureRect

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
	SpellFx.shake(stage, 5.0, 8)
	AudioManager.sfx("hit")
	for event in core.crush_party(str(core.enemies[0].id)):
		main._show_blow(event, DataDB.text("rescue.crushed"))
	_keep()
	await _wait(1.0)
	if _gone(stage, token): return
	await _say("", "rescue.crushed")
	if _gone(stage, token): return
	await _gareth_turn(stage, token)
	if _gone(stage, token): return
	for member in core.party: turns.append(str(member.id))
	next_turn()

func _gareth_turn(stage: Control, token: int) -> void:
	var core = main.battle_core
	core.add_guest(GARETH)
	gareth_node = _add_guest_sprite(stage, "GuestGareth", GARETH_WALK, GARETH_FEET, 190.0)
	await _wait(0.6)
	if _gone(stage, token): return
	await _say("ガレス", "rescue.gareth_in")
	if _gone(stage, token): return
	main._battle_message("ガレスの ヒールサークル！")
	var hand := gareth_node.position + Vector2(gareth_node.size.x / 2.0, 20.0)
	for event in _cast_heal_circle():
		var node: Control = main._battle_actor_node(str(event.target_id))
		main._battle_cast_fx(SpellFx.cast_of("spell.heal_circle"), hand, node.position + node.size / 2.0)
		main._show_blow(event, "3人の 傷が いえていく！")
	_keep()
	await _wait(1.6)
	if _gone(stage, token): return
	var wolf: Dictionary = core.enemies[0]
	var wolf_node: Control = main.battle_enemy_nodes[0]
	var held := int(wolf.hp)
	var events: Array = _cast_fira()
	main.battle_held_hp[str(wolf.id)] = held # until the fire lands
	main._battle_message("ガレスの ファイラ！")
	_drop_hood(stage)
	main._battle_cast_fx(SpellFx.cast_of("spell.fire_2"), hand, wolf_node.position + wolf_node.size / 2.0)
	await _wait(main.BATTLE_FIREBALL_SECONDS * SpellFx.IMPACT)
	if _gone(stage, token): return
	main._battle_hit_feel(SpellFx.hit_se_of("spell.fire_2"))
	for event in events:
		main._show_blow(event, "ガレスの ファイラ！ %sに %dの ダメージ！！" % [wolf.name, event.amount])
	await _wait(1.4)
	if _gone(stage, token): return
	await _say("ガレス", "rescue.gareth_after")

# Slice 3.70: as Fira leaves his hand a gust takes the hood. Shown only, never told.
func _drop_hood(stage: Control) -> void:
	var feet := gareth_node.position + Vector2(gareth_node.size.x / 2.0, gareth_node.size.y)
	gareth_node.texture = GARETH_UNHOODED
	gareth_node.size = GARETH_UNHOODED_SIZE
	gareth_node.position = feet - Vector2(GARETH_UNHOODED_SIZE.x / 2.0, GARETH_UNHOODED_SIZE.y)
	for i in range(5):
		var streak := ColorRect.new()
		streak.color = Color(0.9, 1.0, 0.96, 0.8)
		streak.size = Vector2(22 - i % 2 * 8, 2)
		streak.mouse_filter = Control.MOUSE_FILTER_IGNORE
		streak.position = gareth_node.position + Vector2(-26.0 + i % 3 * 8.0, 6.0 + i * 8.0)
		stage.add_child(streak)
		var tween := streak.create_tween().set_parallel()
		tween.tween_property(streak, "position:x", streak.position.x + 90.0, 0.45)
		tween.tween_property(streak, "modulate:a", 0.0, 0.45)
		tween.chain().tween_callback(streak.queue_free)

# Gareth's two actions, by the ordinary rules. Only the party's share of the circle is returned.
func _cast_heal_circle() -> Array:
	var ids: Array = main.battle_core.party.map(func(p): return str(p.id))
	var events: Array = main.battle_core.act(GARETH.id, Battle.spell_command(DataDB.get_record("spell.heal_circle")))
	return events.filter(func(e): return e.type == "heal" and ids.has(str(e.target_id)))

# The wolf is out of reach of defeat while the fire is worked out: the finishing blow is always Elena's.
func _cast_fira() -> Array:
	var wolf: Dictionary = main.battle_core.enemies[0]
	var held := int(wolf.hp)
	var command := Battle.spell_command(DataDB.get_record("spell.fire_2"))
	command.target_id = str(wolf.id)
	wolf.hp = 999999
	var events: Array = main.battle_core.act(GARETH.id, command).filter(func(e): return e.type == "damage")
	var taken := 999999 - int(wolf.hp)
	wolf.hp = maxi(1, held - taken)
	return events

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
	elena_node = _add_guest_sprite(stage, "GuestElena", ELENA_WALK, ELENA_FEET, -190.0)
	await _wait(0.6)
	if _gone(stage, token): return
	await _say("エレナ", "rescue.elena_gareth")
	await _say("エレナ", "rescue.elena_in")
	await _say("エレナ", "rescue.elena_cast")
	if _gone(stage, token): return
	var wolf: Dictionary = core.enemies[0]
	var wolf_node: Control = main.battle_enemy_nodes[0]
	var held := int(wolf.hp)
	var events: Array = _cast_hellfire()
	main.battle_held_hp[str(wolf.id)] = held # it stands until the fire lands
	# Slice 4.05: on the web, the duel movie IS Elena's Hellfire. Everything up to her lines stays as it was; the
	# picture cuts in right after them. If the movie cannot play, the in-battle effect below runs instead.
	if IntroMovie.available():
		var track := AudioManager.current_track
		AudioManager.stop_bgm()
		var movie: Node = IntroMovie.new()
		add_child(movie)
		var shown: bool = await movie.play_sidecar("elena_duel.mp4", 14.0)
		movie.queue_free()
		if not shown and track != "": AudioManager.play_track(track)
		if shown:
			if _gone(stage, token): return
			main._battle_message("%sは 灰に なった！" % wolf.name)
			await _wait(1.4)
			if _gone(stage, token): return
			active = false
			main._leave_battle(main._back_to_story if main.runner.waiting else main._restore_battle_field)
			return
	main._battle_message("エレナの ヘルファイア！")
	var hand := elena_node.position + Vector2(elena_node.size.x / 2.0, 20.0)
	SpellFx.play(stage, "hellfire", hand, wolf_node.position + wolf_node.size / 2.0, 1.0, HELLFIRE_SECONDS)
	await _wait(HELLFIRE_SECONDS * SpellFx.IMPACT)
	if _gone(stage, token): return
	AudioManager.play_spell_hit(SpellFx.hit_se_of("spell.hellfire")) # slice 3.51: the fire of Hellfire
	SpellFx.shake(stage, 9.0, 14)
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
	main.battle_core.add_guest(GARETH)
	_cast_heal_circle()
	_cast_fira()
	main.battle_core.add_guest(ELENA)
	_cast_hellfire()
	_keep()
	if int(main.battle_core.enemies[0].hp) > 0: main.route_failures += 1

# A guest seen from behind, sliding in from `from_x` pixels to the side.
func _add_guest_sprite(stage: Control, node_name: String, sheet: Texture2D, feet: Vector2, from_x: float) -> TextureRect:
	var back := AtlasTexture.new()
	back.atlas = sheet
	back.region = Rect2(24, 3 * 36, 24, 36) # standing, seen from behind
	var node := TextureRect.new()
	node.name = node_name
	node.texture = back
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.size = Vector2(48, 72)
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var goal := feet - Vector2(24, 72)
	node.position = goal + Vector2(from_x, 0)
	stage.add_child(node)
	# Slice 3.69: farther back is drawn first. Guests stand behind the party's feet line, so they go in just before
	# the party. The wolf is farther back still, but stands clear of both guests.
	stage.move_child(node, main.battle_party_nodes[0].get_index())
	node.create_tween().tween_property(node, "position", goal, 0.45)
	return node

# The party's HP and MP go to the save as they stand.
func _keep() -> void:
	for fighter in main.battle_core.party:
		for member in GameState.data.party:
			if str(member.id) == str(fighter.id): member.hp = fighter.hp; member.mp = fighter.mp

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
