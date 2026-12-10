extends SceneTree

const BattleCoreScript = preload("res://scripts/core/battle_core.gd")
const GameStateScript = preload("res://scripts/core/game_state.gd")
const SaveManagerScript = preload("res://scripts/core/save_manager.gd")
const AudioManagerScript = preload("res://scripts/autoload/audio_manager.gd")
const ElectivesScript = preload("res://scripts/core/electives.gd")
var failures := 0

func _initialize() -> void:
	_run()

func _check(label: String, passed: bool) -> void:
	print(("PASS: " if passed else "FAIL: ") + label)
	if not passed: failures += 1

func _run() -> void:
	_check("BattleCore turn order uses descending speed", _turn_order_is_speed_ordered())
	_check("BattleCore resolves one actor immediately", _action_resolves_immediately())
	_check("BattleCore defense is free and cuts damage to 0.8x", _defend_reduces_damage())
	_check("BattleCore restores MP from an item", _item_restores_mp())
	_check("BattleCore teacher uses stronger spell below half HP", _teacher_uses_stronger_spell())
	_spell_checks()
	_companion_sync_checks()
	var manager = SaveManagerScript.new()
	var state = GameStateScript.new()
	state.playtime = 42.5
	state.flags = {"quest.ch01.sub01.done": true}
	state.inventory = {"item.herb": 3}
	state.party = [{"id":"student.one", "level":2, "exp":15, "hp":18, "mp":7, "spells":["spell.fire_1"],
		"equipment":{"staff":"equip.staff_student", "robe":"equip.robe_student", "accessory":""}}] # every member has these since slice 3.46
	state.location = "ch01.forest"
	state.year = 1
	var save_ok = manager.save_game("save_manual_1", state)
	var loaded = manager.load_game("save_manual_1")
	_check("SaveManager save then load matches GameState", save_ok and loaded != null and loaded.to_dict() == state.to_dict())
	var export_value = manager.export_string(state)
	var import_ok = manager.import_string("save_manual_2", export_value)
	var imported = manager.load_game("save_manual_2")
	_check("SaveManager valid compressed import", import_ok and imported != null and imported.to_dict() == state.to_dict())
	var before = manager.load_game("save_manual_1")
	var corrupt_ok = manager.import_string("save_manual_1", "not valid base64 or compressed json")
	var after = manager.load_game("save_manual_1")
	_check("SaveManager corrupt import rejected without changing existing save", not corrupt_ok and before != null and after != null and before.to_dict() == after.to_dict())
	var empty_state = GameStateScript.new()
	var empty_export = manager.export_string(empty_state)
	_check("SaveManager empty party state cannot be exported or imported", empty_export == "" and not manager.import_string("save_manual_3", empty_export))
	_check("BGM: forest and cave are dungeon, school grounds are academy", AudioManagerScript.area_track("forest") == "dungeon" and AudioManagerScript.area_track("cave") == "dungeon" and AudioManagerScript.area_track("hall") == "academy" and AudioManagerScript.area_track("cls_01") == "academy")
	_check("BGM: the arena has its own track, on the field and in tournament battles", AudioManagerScript.area_track("arena") == "arena" and AudioManagerScript.battle_track_for([["beast"]], {"type": "tournament"}) == "arena" and AudioManagerScript.battle_track_for([["teacher"]], {"type": "enemy_hp_ratio"}) == "boss" and AudioManagerScript.battle_track_for([["beast"]], {}) == "battle")
	_check("BGM: boss, teacher and trial enemies use the boss track", AudioManagerScript.battle_track([["boss","guardian"]]) == "boss" and AudioManagerScript.battle_track([["teacher","trial"]]) == "boss" and AudioManagerScript.battle_track([["beast"],["construct","boss"]]) == "boss")
	_check("BGM: ordinary enemies use the battle track", AudioManagerScript.battle_track([["beast","pack"],["slime","slow"]]) == "battle" and AudioManagerScript.battle_track([]) == "battle")
	_check("BGM: traits of real ch01 enemies pick the right track", _real_enemy_tracks_are_right())
	_check("BGM: same track is not restarted, a new track switches", _same_track_is_not_restarted())
	_check("BGM: all five tracks import as looping OGG streams", _bgm_tracks_load_looping())
	quit(1 if failures > 0 else 0)

func _real_enemy_tracks_are_right() -> bool:
	var file = FileAccess.open("res://data/enemies/ch01.json", FileAccess.READ)
	if file == null: return false
	var enemies: Array = JSON.parse_string(file.get_as_text())
	var traits_by_id := {}
	for enemy in enemies: traits_by_id[enemy.id] = enemy.get("traits", [])
	var forest_lord = AudioManagerScript.battle_track([traits_by_id.get("enemy.elder_treant", [])])
	var golem = AudioManagerScript.battle_track([traits_by_id.get("enemy.exam_construct", [])])
	var elena = AudioManagerScript.battle_track([traits_by_id.get("enemy.teacher_elena", [])])
	var mira = AudioManagerScript.battle_track([traits_by_id.get("enemy.teacher_mira", [])])
	var wolf = AudioManagerScript.battle_track([traits_by_id.get("enemy.forest_wolf", [])])
	return forest_lord == "boss" and golem == "boss" and elena == "boss" and mira == "boss" and wolf == "battle"

func _same_track_is_not_restarted() -> bool:
	var manager = AudioManagerScript.new()
	manager.play_track("academy")
	var first = manager.current_track
	manager.play_track("academy")
	var same = first == "academy" and manager.current_track == "academy"
	manager.play_track("dungeon")
	var switched = manager.current_track == "dungeon"
	manager.stop_bgm()
	var stopped = manager.current_track == ""
	manager.free()
	return same and switched and stopped

func _bgm_tracks_load_looping() -> bool:
	for track_name in ["title", "academy", "dungeon", "battle", "boss"]:
		var stream = load("res://assets/bgm/bgm_%s.ogg" % track_name)
		if not (stream is AudioStreamOggVorbis) or not stream.loop:
			return false
	return true

func _turn_order_is_speed_ordered() -> bool:
	var party = [
		{"id":"p1", "hp":30, "max_hp":30, "speed":8, "is_enemy":false},
		{"id":"p2", "hp":30, "max_hp":30, "speed":4, "is_enemy":false}
	]
	var core = BattleCoreScript.new()
	core.setup(party, [{"id":"e1", "hp":30, "max_hp":30, "speed":2, "is_enemy":true}], 12345)
	return core.next_actor_id() == "p1" and core.next_actor_id() == "p2" and core.next_actor_id() == "e1"

func _action_resolves_immediately() -> bool:
	var core = BattleCoreScript.new()
	core.setup([{"id":"p1", "hp":30, "max_hp":30, "attack":10, "speed":8, "is_enemy":false}],
		[{"id":"e1", "hp":30, "max_hp":30, "defense":0, "speed":1, "is_enemy":true}], 12345)
	var events = core.act("p1", {"type":"attack", "target_id":"e1", "power":10})
	return core.enemies[0].hp == 26 and events.size() == 1 and events[0].type == "damage"

func _defend_reduces_damage() -> bool:
	var party = [{"id":"p1", "hp":30, "max_hp":30, "mp":4, "mdef":4, "attack":1, "defense":0, "speed":2, "is_enemy":false}]
	var enemies = [{"id":"e1", "hp":100, "max_hp":100, "attack":10, "defense":0, "speed":3, "is_enemy":true}]
	var core = BattleCoreScript.new()
	core.setup(party, enemies, 77)
	var defend = core.act("p1", {"type":"defend"})
	var events = core.act("e1", {})
	for event in events:
		if event.type == "damage" and event.actor_id == "e1":
			if defend[0].type != "defend" or core.party[0].mp != 4 or event.amount != 8:
				return false
			core.start_round()
			var enemy_id=core.next_actor_id()
			core.act(enemy_id,{})
			var player_id=core.next_actor_id()
			core.act(player_id,{"type":"attack","target_id":"e1","power":1})
			core.start_round()
			enemy_id=core.next_actor_id()
			for next_event in core.act(enemy_id,{}):
				if next_event.type=="damage" and next_event.actor_id=="e1":
					return next_event.amount==10
	return false

func _teacher_uses_stronger_spell() -> bool:
	var teacher = {"id":"teacher", "hp":40, "max_hp":100, "mp":30, "speed":6, "attack":9, "traits":["teacher"], "spells":["spell.fire_1","spell.fire_2"], "is_enemy":true}
	var core = BattleCoreScript.new()
	core.setup([{"id":"p1", "hp":100, "max_hp":100, "defense":0, "mdef":4, "speed":10, "is_enemy":false}], [teacher], 77, {"type":"enemy_hp_ratio", "ratio":0.2})
	var command = core.enemy_command(core.enemies[0])
	return command.type == "spell" and command.power == 20 and command.mp_cost == 6

func _item_restores_mp() -> bool:
	var core=BattleCoreScript.new()
	core.setup([{"id":"p1","hp":30,"max_hp":30,"mp":0,"max_mp":10,"speed":8,"is_enemy":false}],
		[{"id":"e1","hp":30,"max_hp":30,"speed":1,"is_enemy":true}],123)
	var events=core.act("p1",{"type":"item","target_id":"p1","element":"restore_mp","power":5})
	return core.party[0].mp==5 and events.size()==1 and events[0].type=="restore_mp"

# ---- slice 3.23a: spells ----

const FieldCommandPath := "res://scripts/ui/field_command.gd"
var _spells := {}

func _records(path: String) -> Array:
	return JSON.parse_string(FileAccess.get_file_as_string(path))

# Lv5 party (magic 14) against one enemy.
func _battle(enemy_extra := {}):
	var party: Array = []
	for i in 3:
		party.append({"id":"p%d" % i, "level":5, "magic":14, "hp":10, "max_hp":100, "mp":52, "max_mp":52, "attack":16, "defense":5, "mdef":6, "speed":10 - i, "is_enemy":false})
	var enemy := {"id":"e1", "hp":500, "max_hp":500, "mp":30, "attack":20, "defense":5, "mdef":3, "speed":5, "is_enemy":true}
	enemy.merge(enemy_extra, true)
	var core = BattleCoreScript.new()
	core.debuff_roll_override = 0.0 # a roll of 0 always lands: these checks measure what a landed debuff does (slice 4.57)
	core.setup(party, [enemy], 323)
	return core

func _cast(core, caster: String, spell_id: String, target := "") -> Array:
	var command: Dictionary = BattleCoreScript.spell_command(_spells[spell_id])
	command.target_id = target
	return core.act(caster, command)

# Damage of one hit on the enemy, which is restored afterwards.
func _hit(core, caster: String, command: Dictionary) -> int:
	var before: int = core.enemies[0].hp
	core.act(caster, command)
	var dealt: int = before - int(core.enemies[0].hp)
	core.enemies[0].hp = before
	return dealt

func _spell_hit(core, spell_id: String) -> int:
	var command: Dictionary = BattleCoreScript.spell_command(_spells[spell_id])
	command.target_id = "e1"
	core.party[0].mp = 52
	return _hit(core, "p0", command)

# Damage the enemy deals to p0 with `command` (the enemy's own choice is bypassed).
func _enemy_hit(core, command: Dictionary) -> int:
	var events: Array = []
	core.party[0].hp = 100
	var full := command.duplicate()
	full.target_id = "p0"
	core._resolve_action(core.enemies[0], full, events)
	return 100 - int(core.party[0].hp)

func _stat(actor: Dictionary, stat: String) -> float:
	return BattleCoreScript.stat_of(actor, stat)

func _spell_checks() -> void:
	for record in _records("res://data/spells/basics.json"): _spells[record.id] = record
	var texts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/text/ja.json"))
	_check("spells: 26 records, each with a description text", _spells.size() == 26 and _spells.values().all(func(r): return texts.has(r.description_key)))
	# the table of design section 4: [mp, element, target, mods] (slice 3.66: mods are stage counts)
	var table := {
		"spell.wind_bird":[3,"wind","single",{}], "spell.shield":[4,"buff","ally",{"defense":2}], "spell.barrier":[3,"buff","ally",{"mdef":2}], "spell.multi_barrier":[5,"buff","all_allies",{"mdef":1}], "spell.soften":[4,"debuff","single",{"defense":-2}],
		"spell.mana_share":[8,"restore_mp","ally",{}], "spell.foresight":[5,"buff","all_allies",{"speed":1,"defense":1}], "spell.mirage":[5,"debuff","single",{"attack":-2}],
		"spell.cheer":[4,"buff","ally",{"attack":2}], "spell.protect":[6,"buff","all_allies",{"defense":1}], "spell.heal_high":[8,"heal","ally",{}],
		"spell.heal_circle":[9,"heal","all_allies",{}], "spell.ice_needle":[3,"ice","single",{}], "spell.slow":[3,"debuff","single",{"speed":-2}],
		"spell.power_down":[5,"debuff","single",{"magic":-2}], "spell.armor_break":[4,"debuff","all",{"mdef":-1}],
		"spell.thunder":[5,"thunder","all",{}], "spell.boost":[4,"buff","ally",{"magic":2}], "spell.multi_boost":[4,"buff","all_allies",{"magic":1}]}
	for id in table:
		var row: Array = table[id]
		var r: Dictionary = _spells.get(id, {})
		var mods: Dictionary = r.get("mods", {})
		_check("spell data %s: MP, element, target, mods" % id, int(r.get("mp_cost", -1)) == row[0] and r.get("element") == row[1] and r.get("target") == row[2] and mods.size() == row[3].size() and row[3].keys().all(func(k): return is_equal_approx(float(mods.get(k, 999)), float(row[3][k]))))

	# attack spells grow with magic; damage at Lv5 against the current golem
	var golem := {"defense":5, "mdef":3}
	var core = _battle(golem)
	var lv5 := [_hit(core, "p0", {"type":"attack","target_id":"e1","power":16}), _spell_hit(core, "spell.fire_1"), _spell_hit(core, "spell.aqua"), _spell_hit(core, "spell.wind_bird"), _spell_hit(core, "spell.ice_needle")]
	_check("Lv5 against the golem: attack 4, all basic spells 9 (unified power, review r3 #2) (got %s)" % str(lv5), lv5 == [4, 9, 9, 9, 9])
	core.party[0].magic = 10
	_check("fire at magic 10 is its bare 10 power (10 - mdef 3 = 7)", _spell_hit(core, "spell.fire_1") == 7)
	core.party[0].magic = 5
	_check("magic below the base does not weaken an attack spell", _spell_hit(core, "spell.fire_1") == 7)

	core = _battle(golem)
	var blow := {"type":"attack","target_id":"p0","power":16,"element":"physical"}
	_check("only the party's plain attacks are scaled: an enemy blow of 16 against defense 5 is 11", _enemy_hit(core, blow) == 11)

	# enemy spells are written in enemy_command, without magic keys: unchanged by Q4
	var teacher := {"traits":["teacher"], "spells":["spell.fire_1","spell.fire_2"], "magic":99, "level":50, "defense":0}
	core = _battle(teacher)
	var weak: Dictionary = core.enemy_command(core.enemies[0])
	core.enemies[0].hp = 100
	var strong: Dictionary = core.enemy_command(core.enemies[0])
	_check("enemy spells keep their fixed power (12 and 20, no magic keys), whatever the enemy's magic", weak.power == 12 and strong.power == 20 and not weak.has("magic_coef") and not strong.has("magic_coef") and _enemy_hit(core, weak) == 6 and _enemy_hit(core, strong) == 14)

	# healing
	core = _battle()
	var ranges := {"spell.heal":[24, 32], "spell.heal_high":[51, 64], "spell.heal_circle":[23, 29]}
	for id in ranges:
		var low := 999; var high := 0
		for i in 1500:
			var v := BattleCoreScript.heal_roll(_spells[id], 14, core.rng)
			low = mini(low, v); high = maxi(high, v)
		_check("Lv5 %s heals %s (got %d..%d)" % [id, str(ranges[id]), low, high], [low, high] == ranges[id])
	var events := _cast(core, "p1", "spell.heal_high", "p2")
	_check("heal high: one ally, 8 MP", events.size() == 1 and core.party[2].hp >= 61 and core.party[2].hp <= 74 and core.party[0].hp == 10 and core.party[1].mp == 44)
	var different := false
	var all_in_range := true
	for i in 20:
		core = _battle(); core.rng.seed = i
		events = _cast(core, "p1", "spell.heal_circle")
		var amounts: Array = events.map(func(e): return e.amount)
		if events.size() != 3 or core.party[1].mp != 43 or not amounts.all(func(a): return a >= 23 and a <= 29): all_in_range = false
		elif amounts[0] != amounts[1] or amounts[1] != amounts[2]: different = true
	_check("heal circle: every ally once, 23..29 each, 9 MP once", all_in_range)
	_check("heal circle rolls for each target", different)
	core = _battle(); core.party[2].hp = 0; core.party[0].hp = 99
	events = _cast(core, "p1", "spell.heal_circle")
	_check("heal circle skips the fallen and stops at max HP", events.size() == 2 and core.party[2].hp == 0 and core.party[0].hp == 100)

	# raising and lowering
	core = _battle()
	_cast(core, "p0", "spell.shield", "p1")
	_check("shield: one ally, defense +2 stages (the stat itself does not move) and magic defense untouched", BattleCoreScript.stage_of(core.party[1], "defense") == 2 and _stat(core.party[1], "defense") == 5 and _stat(core.party[1], "mdef") == 6 and _stat(core.party[0], "defense") == 5 and core.party[0].mp == 48)
	_cast(core, "p1", "spell.protect")
	_check("protect (+1 all) adds to shield's stage: p1 +3, the others +1", BattleCoreScript.stage_of(core.party[1], "defense") == 3 and BattleCoreScript.stage_of(core.party[0], "defense") == 1 and BattleCoreScript.stage_of(core.party[2], "defense") == 1 and _stat(core.party[0], "mdef") == 6)
	_cast(core, "p1", "spell.protect")
	_cast(core, "p1", "spell.protect")
	events = _cast(core, "p1", "spell.protect")
	_check("a cast that raises nothing says so (all at +3, still costs MP)", events.size() == 1 and events[0].changed == false and events[0].unchanged_ids.size() == 3 and core.party[1].mp == 28)
	_cast(core, "p0", "spell.shield", "p0")
	_check("shield on a fully raised ally: defense stays at the +3 cap, magic defense stays 6", BattleCoreScript.stage_of(core.party[0], "defense") == 3 and _stat(core.party[0], "defense") == 5 and _stat(core.party[0], "mdef") == 6)
	core = _battle()
	_cast(core, "p0", "spell.barrier", "p1")
	_check("barrier: one ally, magic defense +2 stages (the stat itself does not move), defense untouched", BattleCoreScript.stage_of(core.party[1], "mdef") == 2 and _stat(core.party[1], "mdef") == 6 and _stat(core.party[1], "defense") == 5 and _stat(core.party[0], "mdef") == 6)
	_cast(core, "p0", "spell.multi_barrier")
	_check("multi barrier: all allies magic defense +1 stage; the barrier ally +3", BattleCoreScript.stage_of(core.party[0], "mdef") == 1 and BattleCoreScript.stage_of(core.party[2], "mdef") == 1 and BattleCoreScript.stage_of(core.party[1], "mdef") == 3 and _stat(core.party[0], "defense") == 5)
	core = _battle()
	_cast(core, "p0", "spell.foresight")
	_check("foresight: everyone speed +1 stage (x1.2) and defense +1 stage; the foe is untouched", core.party.all(func(p): return BattleCoreScript.stage_of(p, "defense") == 1 and is_equal_approx(_stat(p, "speed"), float(p.speed) * 1.2)) and _stat(core.enemies[0], "speed") == 5)
	core = _battle({"attack":20})
	var claw := {"type":"attack","power":20,"element":"physical"}
	var flame := {"type":"spell","power":20,"element":"fire","mp_cost":0}
	var base := [_enemy_hit(core, claw), _enemy_hit(core, flame)]
	# Slice 4.57: debuffs can miss now (80% on a monster), so cast until one lands.
	for tries in range(12):
		events = _cast(core, "p0", "spell.mirage")
		if BattleCoreScript.stage_of(core.enemies[0], "attack") != 0: break
	_check("mirage: targets the foe, attack -2 stages (x0.6), weakens its blows but not its spells", events[0].type == "debuff" and events[0].target_id == "e1" and base == [15, 14] and _enemy_hit(core, claw) == 7 and _enemy_hit(core, flame) == 14)
	for tries in range(12):
		_cast(core, "p1", "spell.power_down")
		if BattleCoreScript.stage_of(core.enemies[0], "magic") != 0: break
	_check("power down: magic -2 stages (x0.6: 10 -> 6), the attack stage from mirage untouched", is_equal_approx(_stat(core.enemies[0], "magic"), 6.0) and is_equal_approx(_stat(core.enemies[0], "attack"), 0.6) and _enemy_hit(core, claw) == 7)
	_check("power down also weakens an enemy's fixed-power spell: 20 x 0.6 = 12, minus magic defense 6 = 6 (was 14)", _enemy_hit(core, flame) == 6 and _enemy_hit(core, {"type":"spell","power":20,"element":"fire","mp_cost":0,"is_enemy":false}) == 6)
	for tries in range(12):
		_cast(core, "p0", "spell.mirage")
		if BattleCoreScript.stage_of(core.enemies[0], "attack") == -3: break
	_check("mirage again: attack goes on to -3 (the cap, x0.4)", is_equal_approx(_stat(core.enemies[0], "attack"), 0.4))
	core = _battle()
	_cast(core, "p0", "spell.power_up")
	_check("power up: the caster only, attack +2 stages (x1.4)", is_equal_approx(_stat(core.party[0], "attack"), 1.4) and _stat(core.party[1], "attack") == 1.0 and core.party[0].mp == 48)
	_cast(core, "p1", "spell.cheer", "p0")
	_cast(core, "p1", "spell.cheer", "p2")
	_check("cheer (+2) stacks on power up: p0 capped at +3 (x1.6), another ally +2 (x1.4)", is_equal_approx(_stat(core.party[0], "attack"), 1.6) and is_equal_approx(_stat(core.party[2], "attack"), 1.4))
	_check("attack multiplier leaves attack spells alone (10 + 2 - 3 = 9)", _hit(core, "p2", BattleCoreScript.spell_command(_spells["spell.fire_1"])) == 9)
	core = _battle({"defense":2, "mdef":1})
	_cast(core, "p0", "spell.soften", "e1")
	_check("soften (-2 stages): defense stat stays 2, a blow of 16 takes x1.4 damage (14 x 0.37 x 1.4 = 7)", _stat(core.enemies[0], "defense") == 2 and BattleCoreScript.stage_of(core.enemies[0], "defense") == -2 and _hit(core, "p0", {"type":"attack","target_id":"e1","power":16}) == 7)
	_cast(core, "p2", "spell.armor_break", "e1")
	_check("resist down (-1 stage): magic defense stat stays 1, fire (12 - 1) x 1.2 = 13", _stat(core.enemies[0], "mdef") == 1 and BattleCoreScript.stage_of(core.enemies[0], "mdef") == -1 and _spell_hit(core, "spell.fire_1") == 13)
	core = _battle(golem)
	_cast(core, "p2", "spell.armor_break", "e1")
	_cast(core, "p0", "spell.soften", "e1")
	var broken := [_hit(core, "p0", {"type":"attack","target_id":"e1","power":16}), _spell_hit(core, "spell.ice_needle")]
	_check("resist down lowers magic defense only, weak the defense only (attack 6, ice 11; got %s)" % str(broken), broken == [6, 11] and _stat(core.enemies[0], "defense") == 5 and _stat(core.enemies[0], "mdef") == 3)
	var raise := []
	core._apply_mods(core.enemies[0], [core.enemies[0]], {"element":"buff", "mods":{"defense":1}}, "ally", raise)
	_check("raised and lowered share one counter: defense -2 +1 = -1 (the stat itself does not move)", BattleCoreScript.stage_of(core.enemies[0], "defense") == -1 and _stat(core.enemies[0], "defense") == 5)
	core = _battle({"speed":11})
	var first: Array = core.turn_order.duplicate()
	_cast(core, "p0", "spell.slow", "e1")
	_check("slow: the order of the running round stays", core.turn_order == first and first == ["e1", "p0", "p1", "p2"])
	core.start_round()
	_check("slow: from the next round the foe acts last", core.turn_order == ["p0", "p1", "p2", "e1"])
	var again = BattleCoreScript.new()
	again.setup(core.party, [core.enemies[0]], 1)
	_check("a new battle starts without any change", _stat(again.enemies[0], "speed") == 11)

	# mana share: the caster pays 8, a companion gets at most 8
	core = _battle(); core.party[0].mp = 20; core.party[1].mp = 10; core.party[2].mp = 50
	events = _cast(core, "p0", "spell.mana_share", "p1")
	_check("mana share: -8 for the caster, +8 for the ally", core.party[0].mp == 12 and core.party[1].mp == 18 and events[0].type == "restore_mp")
	_cast(core, "p0", "spell.mana_share", "p0")
	_check("mana share aimed at the caster goes to a companion instead", core.party[0].mp == 4 and core.party[1].mp == 26)
	core.party[0].mp = 8
	_cast(core, "p0", "spell.mana_share", "p2")
	_check("mana share stops at the ally's max MP", core.party[0].mp == 0 and core.party[2].mp == 52)
	core = _battle(); core.party[1].hp = 0; core.party[2].hp = 0
	events = _cast(core, "p0", "spell.mana_share", "p0")
	_check("mana share alone: nothing happens, no MP is spent", events[0].type == "no_target" and core.party[0].mp == 52)
	core = _battle()
	for p in core.party: p.mp = 24
	var never_up := true
	for i in 30:
		var total: int = core.party[0].mp + core.party[1].mp + core.party[2].mp
		_cast(core, "p%d" % (i % 3), "spell.mana_share", "p%d" % ((i * 2) % 3))
		if core.party[0].mp + core.party[1].mp + core.party[2].mp > total: never_up = false
	_check("mana share can never make MP", never_up)
	var item_core = _battle(); item_core.party[0].mp = 0
	item_core.act("p0", {"type":"item","target_id":"p0","power":12,"element":"restore_mp"})
	_check("an MP item still works on its user", item_core.party[0].mp == 12)

	_boost_checks()
	_thunder_checks()
	_old_save_checks()

	var field = load(FieldCommandPath)
	var usable: Array = _spells.keys().filter(func(id): return field.field_usable(_spells[id]))
	usable.sort()
	_check("field: exactly the three healing spells are usable", usable == ["spell.heal", "spell.heal_circle", "spell.heal_high"])

# ---- slice 3.27: boost, thunder, old saves ----

func _boost_checks() -> void:
	var core = _battle()
	var before := _spell_hit(core, "spell.fire_1")
	var events := _cast(core, "p1", "spell.boost", "p0")
	var after := _spell_hit(core, "spell.fire_1")
	_check("boost: one ally's magic 14 -> 19.6 (+2 stages, x1.4)", events[0].type == "buff" and events[0].stats == ["magic"] and is_equal_approx(_stat(core.party[0], "magic"), 19.6) and _stat(core.party[1], "magic") == 14 and core.party[1].mp == 48)
	_check("boost raises spell damage (fire %d -> %d, want 9 -> 13: magic 19.6 is read as 19)" % [before, after], [before, after] == [9, 13])
	_check("boost leaves plain attacks and the stored magic alone", _hit(core, "p0", {"type":"attack","target_id":"e1","power":16}) == 4 and core.party[0].magic == 14)
	_cast(core, "p1", "spell.multi_boost")
	_check("multi boost: everyone +1 stage; the stronger goes on to +3 (x1.6 = 22.4), the others x1.2 = 16.8", is_equal_approx(_stat(core.party[0], "magic"), 22.4) and is_equal_approx(_stat(core.party[1], "magic"), 16.8) and is_equal_approx(_stat(core.party[2], "magic"), 16.8))
	var low := 999; var high := 0
	core.party[0].mp = 5000
	for i in 600:
		core.party[1].hp = 1
		var healed: int = _cast(core, "p0", "spell.heal", "p1")[0].amount
		low = mini(low, healed); high = maxi(high, healed)
	_check("boosted magic also raises healing in battle (32..40; got %d..%d)" % [low, high], [low, high] == [32, 40])
	var again = BattleCoreScript.new()
	again.setup(core.party, [core.enemies[0]], 1)
	_check("boost ends with the battle", _stat(again.party[0], "magic") == 14)
	core = _battle()
	core.party[0].erase("magic") # a save from before slice 3.22: magic follows from the level
	_cast(core, "p1", "spell.boost", "p0")
	_check("boost on a member without a magic field: level value 14, +2 stages (x1.4 = 19.6)", is_equal_approx(_stat(core.party[0], "magic"), 19.6))

func _thunder_checks() -> void:
	var command: Dictionary = BattleCoreScript.spell_command(_spells["spell.thunder"])
	_check("thunder: aimed at all foes", BattleCoreScript.aim_of(command) == "all")
	var core = BattleCoreScript.new()
	var foes: Array = []
	for i in 3: foes.append({"id":"e%d" % i, "hp":500 if i < 2 else 0, "max_hp":500, "attack":1, "defense":0, "mdef":i, "speed":1, "is_enemy":true})
	core.setup([{"id":"p0", "level":5, "magic":14, "hp":50, "max_hp":50, "mp":20, "attack":1, "defense":0, "speed":9, "is_enemy":false}], foes, 1)
	var events: Array = core.act("p0", command)
	var hit: Array = events.filter(func(e): return e.type == "damage")
	_check("thunder: every living foe is hit once, the party is not, 5 MP once", hit.map(func(e): return e.target_id) == ["e0", "e1"]
		and hit.map(func(e): return e.amount) == [10, 9] and core.party[0].hp == 50 and core.party[0].mp == 15)
	for foe in core.enemies: foe.hp = mini(foe.hp, 3)
	events = core.act("p0", command)
	_check("thunder can fell every foe at once: one victory", events.filter(func(e): return e.type == "defeat").size() == 2 and events.filter(func(e): return e.type == "victory").size() == 1)

func _old_save_checks() -> void:
	var state = GameStateScript.new()
	state.party = [{"id":"student.one", "level":3, "exp":0, "hp":10, "mp":9, "spells":["spell.cheer", "spell.heal_high", "spell.no_such_spell"]}]
	var loaded = GameStateScript.new()
	_check("a save with dropped or unknown spell ids loads and keeps them", loaded.from_dict(JSON.parse_string(JSON.stringify(state.to_dict()))) and loaded.party[0].spells == state.party[0].spells)

# Slice 4.28: companions mirror the hero's elective count, in prerequisite order.
func _companion_sync_checks() -> void:
	var party: Array = [
		{"spells": ["spell.fire_1", "spell.aqua", "spell.thunder"]},
		{"spells": ["spell.heal", "spell.wind_bird"]},
		{"spells": ["spell.heal"]}]
	ElectivesScript.sync_companions(party)
	_check("Companion sync: Ben topped up to the hero's 3", _curriculum_count_of(party[1], 1) == 3)
	_check("Companion sync: Chloe topped up to the hero's 3", _curriculum_count_of(party[2], 2) == 3)
	_check("Companion sync: Ben starts with Shield (Multi-Shield's prerequisite)", party[1].spells.has("spell.shield"))
	ElectivesScript.sync_companions(party)
	_check("Companion sync: a second sync changes nothing", _curriculum_count_of(party[1], 1) == 3 and _curriculum_count_of(party[2], 2) == 3)
	party[0].spells.append("spell.boost")
	ElectivesScript.sync_companions(party)
	_check("Companion sync: one more hero spell tops both up to 4", _curriculum_count_of(party[1], 1) == 4 and _curriculum_count_of(party[2], 2) == 4)
	_check("Companion sync: Ben's Multi-Shield comes only after Shield", party[1].spells.find("spell.protect") > party[1].spells.find("spell.shield"))

# A companion's class spells are the ones on their own list (Ben's Wind, learned at the assembly,
# is a story spell and does not count toward the class total).
func _curriculum_count_of(member: Dictionary, index: int) -> int:
	var n := 0
	for id in ElectivesScript.COMPANION_SPELLS[index]:
		if member.spells.has(id): n += 1
	return n
