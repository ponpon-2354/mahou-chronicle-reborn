extends Node
var files: Dictionary = {}
var records: Dictionary = {}
func _ready() -> void:
	_scan("res://data")
func _scan(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null: return
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		var full := path.path_join(entry)
		if dir.current_is_dir():
			if not entry.begins_with("."): _scan(full)
		elif entry.ends_with(".json"):
			var parsed = JSON.parse_string(FileAccess.get_file_as_string(full))
			if parsed != null:
				files[full.trim_prefix("res://data/")] = parsed
				if parsed is Array:
					for row in parsed:
						if row is Dictionary and row.has("id"): records[str(row.id)] = row
		entry = dir.get_next()
	dir.list_dir_end()
func get_record(id: String) -> Dictionary: return records.get(id, {})
# Slice 3.41: once the forest is quiet again, a line with a "resolved." twin in ja.json is told that way instead.
func text(key: String) -> String:
	var table: Dictionary = files.get("text/ja.json", {})
	var state := get_node_or_null("/root/GameState")
	if state != null and state.data.flags.get("ch01.forest_resolved", false) and table.has("resolved." + key): key = "resolved." + key
	return str(table.get(key, key))
