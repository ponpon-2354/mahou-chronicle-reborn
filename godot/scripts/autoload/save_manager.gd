extends Node
const Campus = preload("res://scripts/core/campus.gd")
const Manager = preload("res://scripts/core/save_manager.gd")
var core = Manager.new()
# Set by main: returns {"area": String, "cell": Vector2i, "facing": String} of the hero, or {} when not on a field.
var position_provider: Callable
# Records where the hero stands and when, so the title can resume at the exact place. Called before every save/export.
func stamp() -> void:
	var d = GameState.data
	if position_provider.is_valid():
		var at: Dictionary = position_provider.call()
		if not at.is_empty():
			d.area = str(at.area); d.cell = [int(at.cell.x), int(at.cell.y)]; d.facing = str(at.facing)
	d.saved_at = Time.get_datetime_string_from_system(false, true).substr(0, 16)
func save_slot(slot: String) -> bool:
	stamp(); return core.save_game(slot, GameState.data)
func load_slot(slot: String) -> bool:
	var state = core.load_game(slot)
	if state == null: return false
	GameState.data = state; return true
# One line of a slot for the load screen: {"empty": true} or the Dragon Quest style summary.
func summary(slot: String) -> Dictionary:
	var state = core.load_game(slot)
	if state == null: return {"empty": true}
	var hero: Dictionary = state.party[0] if not state.party.is_empty() else {}
	return {"empty": false, "name": str(hero.get("name", "")), "level": int(hero.get("level", 1)), "place": place_name(state),
		"playtime": state.playtime, "saved_at": state.saved_at}
func place_name(state) -> String:
	var names := {"school": "魔法学院", "forest": "迷いの森", "cave": "洞窟"}
	if state.area != "": return Campus.area_name(state.area)
	return str(names.get(state.location, state.location))
static func playtime_text(seconds: float) -> String:
	var total := int(seconds)
	return "%d:%02d" % [total / 3600, (total % 3600) / 60]
# The text of a slot button: "title / name Lv / place / play time / recorded at", or that nothing is there.
func slot_text(slot: String, title: String) -> String:
	var info := summary(slot)
	if info.get("empty", false): return "%s\nデータがありません" % title
	return "%s　%s　Lv%d\n%s\nプレイ %s　記録 %s" % [title, info.name, info.level, info.place, playtime_text(info.playtime), info.saved_at if info.saved_at != "" else "なし"]
func export_string() -> String: stamp(); return core.export_string(GameState.data)
func import_string(slot: String, encoded: String) -> bool: return core.import_string(slot, encoded)
