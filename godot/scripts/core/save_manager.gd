extends RefCounted
class_name CoreSaveManager

const GameStateScript = preload("res://scripts/core/game_state.gd")
const SLOT_NAMES := ["save_manual_1", "save_manual_2", "save_manual_3", "save_manual_4", "save_manual_5", "save_manual_6", "save_manual_7", "save_manual_8", "save_manual_9", "save_manual_10", "save_auto"]
const CURRENT_VERSION := 1

func save_game(slot: String, state: CoreGameState) -> bool:
	if not SLOT_NAMES.has(slot) or not GameStateScript.validate_dict(state.to_dict()): return false
	var file = FileAccess.open("user://" + slot + ".json", FileAccess.WRITE)
	if file == null: return false
	file.store_string(JSON.stringify(state.to_dict()))
	file.flush()
	return file.get_error() == OK

func load_game(slot: String) -> CoreGameState:
	if not SLOT_NAMES.has(slot): return null
	var path = "user://" + slot + ".json"
	if not FileAccess.file_exists(path): return null
	var file = FileAccess.open(path, FileAccess.READ)
	if file == null: return null
	var parsed = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary: return null
	var migrated = _migrate(parsed)
	if migrated.is_empty() or not GameStateScript.validate_dict(migrated): return null
	var state = GameStateScript.new()
	if not state.from_dict(migrated): return null
	return state

func export_string(state: CoreGameState) -> String:
	if not GameStateScript.validate_dict(state.to_dict()): return ""
	var raw = JSON.stringify(state.to_dict()).to_utf8_buffer()
	return Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_DEFLATE))

func import_string(slot: String, encoded: String) -> bool:
	if not SLOT_NAMES.has(slot) or encoded.is_empty(): return false
	var base64_check = RegEx.new()
	base64_check.compile("^[A-Za-z0-9+/]*={0,2}$")
	if encoded.length() % 4 != 0 or base64_check.search(encoded) == null: return false
	var packed = Marshalls.base64_to_raw(encoded)
	if packed.is_empty(): return false
	var raw = packed.decompress_dynamic(16777216, FileAccess.COMPRESSION_DEFLATE)
	if raw.is_empty(): return false
	var parsed = JSON.parse_string(raw.get_string_from_utf8())
	if not parsed is Dictionary: return false
	var migrated = _migrate(parsed)
	if migrated.is_empty() or not GameStateScript.validate_dict(migrated): return false
	var state = GameStateScript.new()
	if not state.from_dict(migrated): return false
	return save_game(slot, state)

func _migrate(data: Dictionary) -> Dictionary:
	var version = int(data.get("save_version", -1))
	if version == CURRENT_VERSION: return data.duplicate(true)
	if version < 0: return {}
	# A save from another version keeps its data: relabel it and let the structural
	# validation below decide whether it is usable, instead of discarding it.
	var migrated = data.duplicate(true)
	migrated["save_version"] = CURRENT_VERSION
	return migrated
