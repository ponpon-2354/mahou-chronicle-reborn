extends SceneTree

const BattleCoreScript = preload("res://scripts/core/battle_core.gd")
const GameStateScript = preload("res://scripts/core/game_state.gd")
const SaveManagerScript = preload("res://scripts/core/save_manager.gd")
var failures := 0

func _initialize() -> void:
	_run()

func _check(label: String, passed: bool) -> void:
	print(("PASS: " if passed else "FAIL: ") + label)
	if not passed: failures += 1

func _run() -> void:
	var first = _battle_events()
	var second = _battle_events()
	_check("BattleCore deterministic event sequence", first == second)
	var has_victory = false
	for event in first:
		if event.type == "victory": has_victory = true
	_check("BattleCore enemy HP threshold victory", has_victory)
	_check("BattleCore defend halves the next incoming hit", _defend_reduces_damage())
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
	quit(1 if failures > 0 else 0)

func _battle_events() -> Array:
	var party = [
		{"id":"p1", "name":"A", "hp":30, "max_hp":30, "mp":5, "attack":6, "defense":2, "speed":10, "resistances":{}, "is_enemy":false},
		{"id":"p2", "name":"B", "hp":30, "max_hp":30, "mp":5, "attack":6, "defense":2, "speed":8, "resistances":{}, "is_enemy":false},
		{"id":"p3", "name":"C", "hp":30, "max_hp":30, "mp":5, "attack":6, "defense":2, "speed":6, "resistances":{}, "is_enemy":false}
	]
	var enemies = [{"id":"e1", "name":"Teacher", "hp":100, "max_hp":100, "mp":5, "attack":2, "defense":0, "speed":1, "resistances":{}, "is_enemy":true}]
	var core = BattleCoreScript.new()
	core.setup(party, enemies, 12345, {"type":"enemy_hp_ratio", "ratio":0.2})
	var result: Array = []
	for i in range(4):
		for actor_id in ["p1", "p2", "p3"]:
			result.append_array(core.submit_command(actor_id, {"type":"attack", "target_id":"e1", "power":22}))
	return result

func _defend_reduces_damage() -> bool:
	var party = [{"id":"p1", "name":"A", "hp":30, "max_hp":30, "attack":1, "defense":0, "speed":1, "is_enemy":false}]
	var enemies = [{"id":"e1", "name":"Enemy", "hp":100, "max_hp":100, "attack":20, "defense":0, "speed":10, "is_enemy":true}]
	var core = BattleCoreScript.new()
	core.setup(party, enemies, 77)
	var events = core.submit_command("p1", {"type":"defend"})
	for event in events:
		if event.type == "damage" and event.actor_id == "e1":
			return event.amount == 10
	return false
