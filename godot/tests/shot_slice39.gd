extends Node
# Slice 3.9 check: new interior art for the 8 interior areas. Saves screenshots to --shots dir
# (default /tmp/shots39), prints PASS/FAIL for part names and per-area furniture list lengths,
# and prints the solid cell count and transition cells per area (compare with the pre-slice dump).

var shot_dir := "/tmp/shots39"
const AREAS := ["hall", "classroom", "dining", "dorm", "shop", "floor2", "tower", "basement"]

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shot_dir = arg.trim_prefix("--shots=")
	DirAccess.make_dir_recursive_absolute(shot_dir)
	call_deferred("_run")

func _run() -> void:
	var main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	for member in GameState.data.party:
		member.joined = true
	GameState.data.day = 2
	var fm_script = load("res://scripts/modes/field_map.gd")
	var consts: Dictionary = fm_script.get_script_constant_map()
	var maps: Dictionary = consts["MAPS"]
	var furn: Dictionary = consts["INTERIOR_FURN"]
	for area in AREAS:
		var spec: Dictionary = maps[area]
		var n: int = spec.objects.size()
		var m: int = furn[area].size()
		print("%s FURN_LIST %s objects=%d parts=%d" % ["PASS" if n == m else "FAIL", area, n, m])
	for area in AREAS:
		var names: Array = furn[area]
		for name in names:
			var raw := str(name).trim_prefix("*")
			if not InteriorArt.has_part(raw):
				print("FAIL part missing: ", area, " ", raw)
		var look: Dictionary = consts["INTERIORS"][area]
		for key in ["floor", "wall", "rug", "window", "banner"]:
			if look.has(key) and str(look[key]) != "" and not InteriorArt.has_part(str(look[key])):
				print("FAIL look part missing: ", area, " ", key, " ", look[key])
	print("PASS part names checked")
	var views := [["hall", Vector2i(15, 7)], ["classroom", Vector2i(21, 7)], ["dorm", Vector2i(5, 8)], ["dining", Vector2i(3, 8)], ["shop", Vector2i(5, 7)], ["floor2", Vector2i(10, 7)], ["basement", Vector2i(2, 2)], ["tower", Vector2i(2, 10)]]
	# Top-of-room views show the north wall (the camera only reaches it near the top edge).
	var top_views := [["hall", Vector2i(16, 2)], ["classroom", Vector2i(14, 2)], ["dining", Vector2i(12, 2)], ["dorm", Vector2i(12, 2)], ["shop", Vector2i(13, 2)], ["floor2", Vector2i(12, 2)], ["tower", Vector2i(8, 2)], ["basement", Vector2i(9, 2)]]
	for view in views + top_views:
		main._clear()
		main._setup_field_map(view[0], view[1])
		main.field_map.facing = Vector2i.RIGHT
		main.field_map.call_deferred("_build_party_sprites")
		await get_tree().create_timer(0.6).timeout
		await RenderingServer.frame_post_draw
		var img = get_viewport().get_texture().get_image()
		var label: String = view[0] + ("_top" if view in top_views else "")
		img.save_png("%s/%s.png" % [shot_dir, label])
		print("SHOT ", label, " cell=", main.field_map.cell, " solids=", main.field_map.solids.size(), " transitions=", main.field_map.transitions.keys())
	get_tree().quit()
