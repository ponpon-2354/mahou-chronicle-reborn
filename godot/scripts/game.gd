extends Node

var player_name := "アリス"
var player_pos := Vector2(240, 160)
var hp := 100
var mp := 40
var play_seconds := 0.0
var save_path := "user://save_manual.json"
var auto_path := "user://save_auto.json"

func _process(delta: float) -> void:
 play_seconds += delta

func payload() -> Dictionary:
 return {"save_version": 1, "player_name": player_name, "x": player_pos.x, "y": player_pos.y, "hp": hp, "mp": mp, "playtime": play_seconds}

func save_game(automatic := false) -> bool:
 var path := auto_path if automatic else save_path
 var file := FileAccess.open(path, FileAccess.WRITE)
 if file == null: return false
 file.store_string(JSON.stringify(payload()))
 return true

func load_game() -> bool:
 var path := save_path if FileAccess.file_exists(save_path) else auto_path
 if not FileAccess.file_exists(path): return false
 var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
 if typeof(parsed) != TYPE_DICTIONARY: return false
 player_name = str(parsed.get("player_name", "アリス")); player_pos = Vector2(float(parsed.get("x",240)), float(parsed.get("y",160)))
 hp = int(parsed.get("hp",100)); mp = int(parsed.get("mp",40)); play_seconds = float(parsed.get("playtime",0))
 return true

func export_save() -> String:
 return Marshalls.raw_to_base64(JSON.stringify(payload()).to_utf8_buffer())

func import_save(encoded: String) -> bool:
 var raw := Marshalls.base64_to_raw(encoded.strip_edges())
 var parsed = JSON.parse_string(raw.get_string_from_utf8())
 if typeof(parsed) != TYPE_DICTIONARY: return false
 player_name = str(parsed.get("player_name", "アリス")); player_pos = Vector2(float(parsed.get("x",240)), float(parsed.get("y",160)))
 hp = int(parsed.get("hp",100)); mp = int(parsed.get("mp",40)); play_seconds = float(parsed.get("playtime",0))
 return true
