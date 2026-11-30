extends Node
# Slice 3.18: renders EVERY area whole (not the 480x270 camera view) into its own transparent viewport, with
# PAD cells of margin, and checks the pixels: nothing may be drawn outside the map (plus the 3-row north wall
# of interiors), and the map itself may have no holes. Saves <area>.png to --shots (default /tmp/shots318).
# People are placed for --stage=s1..s5 (default s1). --only=a,b limits the areas.
const PAD := 6
const MapScript = preload("res://scripts/modes/field_map.gd")
const Story = preload("res://scripts/core/story.gd")
const STAGE_FLAGS := ["ch01.tour_done", "ch01.lesson_done", "ch01.cave_done", "ch01.exam_announced", "ch01.exam.passed"]
var shot_dir := "/tmp/shots318"
var failures := 0

func _ready() -> void:
	var stage := 1
	var day := 1
	var only: PackedStringArray = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): shot_dir = arg.trim_prefix("--shots=")
		if arg.begins_with("--stage=s"): stage = int(arg.trim_prefix("--stage=s"))
		if arg.begins_with("--day="): day = int(arg.trim_prefix("--day="))
		if arg.begins_with("--only="): only = arg.trim_prefix("--only=").split(",")
	DirAccess.make_dir_recursive_absolute(shot_dir)
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	for i in range(stage): GameState.data.flags[STAGE_FLAGS[i]] = true
	GameState.data.day = day
	_run.call_deferred(only)

func _run(only: PackedStringArray) -> void:
	var probe = MapScript.new()
	probe._ensure_table()
	var areas: Array = probe._table.keys()
	probe.free()
	var done := 0
	for area in areas:
		if not only.is_empty() and not only.has(str(area)): continue
		await _shoot(str(area))
		done += 1
	print("shot_all: %d areas, %d failure(s)" % [done, failures])
	get_tree().quit(1 if failures > 0 else 0)

func _shoot(area: String) -> void:
	var view := SubViewport.new()
	view.transparent_bg = true
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var map = MapScript.new()
	map.npc_provider = func(a): return Story.plan(a, GameState.data.flags, int(GameState.data.day), {}, "", []).entries
	view.add_child(map)
	map.setup(area)
	var size: Vector2i = map.map_size * 16
	var top: int = -map._view_top()
	var pad := PAD * 16
	view.size = Vector2i(size.x + pad * 2, size.y + top + pad * 2)
	await get_tree().process_frame
	map.set_process(false)
	map.camera.enabled = false
	# Interiors must be clean by themselves: their clip is lifted so it cannot hide a misplaced decoration.
	if not map.ExteriorAreas.handles(area): RenderingServer.canvas_item_set_clip(map.get_canvas_item(), false)
	view.canvas_transform = Transform2D(0.0, Vector2(pad, pad + top))
	for i in range(2): await RenderingServer.frame_post_draw
	var img := view.get_texture().get_image()
	var inside := Rect2i(pad, pad, size.x, size.y + top)
	var out_n := 0
	var out_box := Rect2i()
	var holes := 0
	for y in range(img.get_height()):
		for x in range(img.get_width()):
			var p := Vector2i(x, y)
			var a := img.get_pixelv(p).a
			if inside.has_point(p):
				if a < 0.5: holes += 1
			elif a > 0.02:
				out_box = Rect2i(p, Vector2i.ONE) if out_n == 0 else out_box.merge(Rect2i(p, Vector2i.ONE))
				out_n += 1
	var ok := out_n == 0 and holes == 0
	print("%s: pixels %s (outside=%d at %s, holes=%d)" % ["PASS" if ok else "FAIL", area, out_n, Rect2i(out_box.position - inside.position, out_box.size), holes])
	if not ok: failures += 1
	img.save_png("%s/%s.png" % [shot_dir, area])
	view.queue_free()
	await get_tree().process_frame
