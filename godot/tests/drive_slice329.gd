extends "res://tests/drive_slice327.gd"
# Slice 3.29: every chapter 1 spell shows its own look in a real battle, and the equipment window.
#   xvfb-run -a godot --path godot res://tests/drive_slice329.tscn [-- --shots=/some/existing/dir]

const SpellFx = preload("res://scripts/ui/spell_fx.gd")
# [spell, effect parts (slice 3.42: as in the lessons), targets seen at once, caster]
const CASTS := [
	["spell.fire_1", "fireball+burst", 1, 0],
	["spell.aqua", "waterball+burst", 1, 0],
	["spell.ice_needle", "iceball+burst", 1, 0],
	["spell.wind_bird", "windblade+burst", 1, 0],
	["spell.thunder", "thunder", 1, 0],
	["spell.heal", "heal", 1, 1],
	["spell.heal_circle", "ring", 1, 1],
	["spell.mana_share", "mana", 1, 0],
	["spell.boost", "aura+shape", 1, 1],
	["spell.multi_boost", "aura+shape", 3, 1],
	["spell.shield", "aura+shape", 1, 0],
	["spell.foresight", "aura+shape", 3, 0],
	["spell.protect", "aura+shape", 3, 1],
	["spell.soften", "aura+shape", 1, 0],
	["spell.mirage", "aura+shape", 1, 0],
	["spell.slow", "aura+shape", 1, 2],
	["spell.power_down", "aura+shape", 1, 2],
	["spell.armor_break", "aura+shape", 1, 2]]

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	await _equipment()
	await _all_casts()
	await _no_change_and_items()
	print("Slice 3.29 drive done: ", failures, " failure(s)")
	get_tree().quit(1 if failures > 0 else 0)

func _equipment() -> void:
	_party_of_three(_before())
	await _field("out_front")
	main.show_menu()
	await _wait(0.3)
	main.field_command.show_equipment()
	await _wait(0.3)
	var lines: Array = main.dialogue_box.find_children("*", "Label", true, false).map(func(l): return l.text)
	_check("equipment: all three carry the student staff and robe", lines.count("  武器：学生の杖") == 3 and lines.count("  防具：学生のローブ") == 3)
	await _shot("equipment")
	main.field_command.close()
	await _wait(0.3)

func _fx() -> Array:
	return main.battle_stage.get_children().filter(func(n): return n.get_script() == SpellFx and not n.is_queued_for_deletion())

func _fresh_battle() -> void:
	_party_of_three(_before())
	for p in GameState.data.party: p.hp = 500; p.max_hp = 999; p.mp = 500; p.max_mp = 999
	await _field("cave")
	main._start_battle(["enemy.elder_treant", "enemy.elder_treant"], {})
	await _wait(0.6)

# Casts through the battle screen's own command path, as the member whose turn it is made to be.
func _give(caster: int, id: String) -> void:
	main.battle_round_events.clear(); main.battle_held_hp.clear(); main.battle_impact = Callable()
	for p in main.battle_core.party + main.battle_core.enemies: p.hp = 500
	for p in main.battle_core.party: p.mp = 500
	main.battle_turn_actor = "student.%d" % caster
	var command: Dictionary = main.Battle.spell_command(DataDB.get_record(id))
	var aim: String = main.Battle.aim_of(command)
	if aim == "ally": command.target_id = "student.%d" % ((caster + 1) % 3)
	elif aim == "single": command.target_id = str(main.battle_core.enemies[0].id)
	main._submit_battle_command(command)

func _all_casts() -> void:
	await _fresh_battle()
	var looks := {}
	for c in CASTS:
		# a clean battle, so every stat spell changes something and no earlier effect is left over
		await _fresh_battle()
		_give(c[3], c[0])
		var wanted: PackedStringArray = c[1].split("+")
		var seconds: float = SpellFx.SECONDS[wanted[0]] if wanted[0] not in ["fireball", "waterball", "iceball", "windblade", "thunder", "mana"] else main.BATTLE_FIREBALL_SECONDS
		await _wait(seconds * 0.42)
		var fx := _fx()
		var made: Array = fx.map(func(n): return n.kind)
		_check("%s: %d x %s %s" % [c[0], c[2], c[1], made], made.size() == c[2] * wanted.size() and Array(wanted).all(func(k): return made.count(k) == c[2]))
		if wanted[0] == "aura" and not fx.is_empty():
			var lowers: bool = DataDB.get_record(c[0]).element == "debuff"
			_check("%s: its own colours, %s" % [c[0], "sinking" if lowers else "rising"], fx[0].look == SpellFx.SPELL_AURAS.get(c[0]) and (fx[0].power < 0.0) == lowers)
			looks[str(fx[0].look)] = true
		await _shot("fx_%s" % c[0].trim_prefix("spell."))
		if c[0] in ["spell.fire_1", "spell.aqua", "spell.wind_bird", "spell.mana_share"]:
			await _wait(main.BATTLE_FIREBALL_SECONDS * 0.4)
			await _shot("fx_%s_hit" % c[0].trim_prefix("spell."))
			_check("%s: the blow has landed" % c[0], not main.battle_impact.is_valid())
		# the cast is over before the next line of the round (1.2 s each)
		await _wait(1.2 - seconds * 0.42)
	_check("the ten stat spells look different from each other", looks.size() == 10)
	var longest: float = [SpellFx.SECONDS.aura, SpellFx.SECONDS.heal, main.BATTLE_SHAPE_SECONDS, main.BATTLE_FIREBALL_SECONDS * SpellFx.IMPACT + main.BATTLE_BLOW_TAIL].max()
	_check("no effect outlasts a line of the round (%.2f s)" % longest, longest <= 1.2)

func _no_change_and_items() -> void:
	await _fresh_battle()
	_give(1, "spell.protect")
	await _wait(1.5)
	_give(1, "spell.protect")
	await _wait(0.3)
	var pops: Array = main.battle_stage.get_children().filter(func(n): return str(n.name).contains("ModPop") and not n.is_queued_for_deletion())
	_check("a cast that changes nothing is still seen, without arrows", _fx().size() == 6 and pops.is_empty())
	await _wait(1.5)
	main.battle_round_events.clear()
	main.battle_turn_actor = "student.0"
	main._submit_battle_command({"type": "item", "target_id": "student.1", "power": 12, "element": "heal"})
	await _wait(0.3)
	_check("a herb is no spell: no cast effect", _fx().is_empty())
