extends SceneTree

const BattleCoreScript = preload("res://scripts/core/battle_core.gd")
const GameStateScript = preload("res://scripts/core/game_state.gd")
const SaveManagerScript = preload("res://scripts/core/save_manager.gd")
const AudioManagerScript = preload("res://scripts/autoload/audio_manager.gd")
var failures := 0

func _initialize() -> void:
	_run()

func _check(label: String, passed: bool) -> void:
	print(("PASS: " if passed else "FAIL: ") + label)
	if not passed: failures += 1

func _run() -> void:
	_check("BattleCore turn order uses descending speed", _turn_order_is_speed_ordered())
	_check("BattleCore resolves one actor immediately", _action_resolves_immediately())
	_check("BattleCore defense spends MP and uses mdef", _defend_reduces_damage())
	_check("BattleCore restores MP from an item", _item_restores_mp())
	_check("BattleCore teacher uses stronger spell below half HP", _teacher_uses_stronger_spell())
	var manager = SaveManagerScript.new()
	var state = GameStateScript.new()
	state.playtime = 42.5
	state.flags = {"quest.ch01.sub01.done": true}
	state.inventory = {"item.herb": 3}
	state.party = [{"id":"student.one", "level":2, "exp":15, "hp":18, "mp":7, "spells":["spell.fire_1"]}]
	state.location = "ch01.forest"
	state.year = 1
	state.difficulty = "normal"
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
	_check("BGM: forest and cave are dungeon, school grounds are academy", AudioManagerScript.area_track("forest") == "dungeon" and AudioManagerScript.area_track("cave") == "dungeon" and AudioManagerScript.area_track("hall") == "academy" and AudioManagerScript.area_track("arena") == "academy")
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
	var forest_lord = AudioManagerScript.battle_track([traits_by_id.get("enemy.forest_lord", [])])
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
	return core.enemies[0].hp == 20 and events.size() == 1 and events[0].type == "damage"

func _defend_reduces_damage() -> bool:
	var party = [{"id":"p1", "hp":30, "max_hp":30, "mp":4, "mdef":4, "attack":1, "defense":0, "speed":2, "is_enemy":false}]
	var enemies = [{"id":"e1", "hp":100, "max_hp":100, "attack":10, "defense":0, "speed":3, "is_enemy":true}]
	var core = BattleCoreScript.new()
	core.setup(party, enemies, 77)
	var defend = core.act("p1", {"type":"defend"})
	var events = core.act("e1", {})
	for event in events:
		if event.type == "damage" and event.actor_id == "e1":
			if defend[0].type != "defend" or core.party[0].mp != 2 or event.amount != 6:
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
