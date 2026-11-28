extends Node
const Manager = preload("res://scripts/core/save_manager.gd")
var core = Manager.new()
func save_slot(slot: String) -> bool: return core.save_game(slot, GameState.data)
func load_slot(slot: String) -> bool:
	var state = core.load_game(slot)
	if state == null: return false
	GameState.data = state; return true
func export_string() -> String: return core.export_string(GameState.data)
func import_string(slot: String, encoded: String) -> bool: return core.import_string(slot, encoded)
