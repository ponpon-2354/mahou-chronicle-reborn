extends Node
signal mode_requested(mode: String, payload: Dictionary)
var current_mode := "title"
func go(mode: String, payload: Dictionary = {}) -> void:
	current_mode=mode; mode_requested.emit(mode,payload)
