extends Node

# Slice 3.24 check, kept up to date with the slice 3.31 art (24x36, headmaster 30x42), on the field and in battle.
# Checks the feet line, the sheet frames and the shared battle back, and saves screenshots to
# --shots= (default /tmp/shots324).

const KINDS := ["headmaster", "elena", "teacher_mira", "teacher_m", "teacher_f",
	"student_m", "student_m2", "student_f", "student_f2", "shopkeeper"]
const FACES := ["down", "left", "right", "up"]

var failures := 0
var shot_dir := "/tmp/shots324"
var main: Node

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shot_dir = arg.trim_prefix("--shots=")
	DirAccess.make_dir_recursive_absolute(shot_dir)
	call_deferred("_run")

func _check(label: String, passed: bool) -> void:
	print(("PASS: " if passed else "FAIL: ") + label)
	if not passed:
		failures += 1

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	get_tree().root.add_child(main)
	await get_tree().process_frame
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	for member in GameState.data.party:
		member.joined = true
	await _gallery()
	await _places()
	await _seats()
	await _battles()
	print("FAILURES: %d" % failures)
	get_tree().quit(1 if failures else 0)

func _field(area: String, at: Vector2i) -> Node:
	main._clear()
	main._setup_field_map(area, at)
	await get_tree().create_timer(0.8).timeout
	return main.field_map

# Every kind side by side in the open lobby, once for each of the four directions.
func _gallery() -> void:
	var field = await _field("m1_lobby", Vector2i(15, 17))
	for entry in field.npc_sprites:
		entry.sprite.hide()
	var first: int = field.npc_sprites.size()
	for i in range(KINDS.size()):
		field._add_npc(KINDS[i], Vector2i(11 + (i % 5) * 2, 13 if i < 5 else 15))
	var added: Array = field.npc_sprites.slice(first)
	for i in range(3):
		field.party_sprites[i].position = field._pos(Vector2i(13 + i * 2, 17))
	for entry in added:
		var cell := Vector2i(30, 42) if entry.kind == "headmaster" else Vector2i(24, 36)
		var sprite: Sprite2D = entry.sprite
		_check("%s: sheet is 3x4 cells of %s" % [entry.kind, cell], sprite.texture.get_size() == Vector2(cell.x * 3, cell.y * 4))
		_check("%s: the bottom of the cell is on the feet (position)" % entry.kind, sprite.offset.y + sprite.region_rect.size.y / 2.0 == 0.0)
		_check_frames(str(entry.kind), sprite.texture, cell)
	for i in range(3):
		_check_frames("lead %d" % i, field.party_sprites[i].texture, Vector2i(24, 36))
	main.hide_banners()
	for face in FACES:
		for entry in added:
			field._turn(entry, face)
		for sprite in field.party_sprites:
			field._set_row(sprite, int(field.FACE_ROWS[face]))
		await get_tree().create_timer(0.2).timeout
		await _shot("gallery_" + face)
	# The step frames (columns 0 and 2) while idling.
	for column in [0, 2]:
		field.set_process(false)
		for entry in added:
			entry.sprite.region_rect = Rect2(Vector2(column * entry.cell.x, 0), entry.cell)
		for sprite in field.party_sprites:
			sprite.region_rect = Rect2(column * 24, 0, 24, 36)
		await _shot("gallery_step%d" % column)
	field.set_process(true)

# Every frame ends on the bottom row (feet), and the standing frames use the full height.
func _check_frames(label: String, texture: Texture2D, cell: Vector2i) -> void:
	var image := texture.get_image()
	var ok := true
	for row in range(4):
		for column in range(3):
			var used := image.get_region(Rect2i(Vector2i(column, row) * cell, cell)).get_used_rect()
			ok = ok and used.end.y == cell.y and used.position.y == (0 if column == 1 else 1)
	_check(label + ": feet on the last row, step frames dip 1px", ok)

# Real placements, and the party walking.
func _places() -> void:
	for spec in [["m1_lobby", Vector2i(15, 22), "lobby"], ["out_front", Vector2i(20, 20), "out_front"],
			["an2_shop", Vector2i(5, 7), "shop"]]:
		var field = await _field(spec[0], spec[1])
		await _shot(spec[2])
		if spec[2] == "out_front":
			for direction in ["right", "right", "down"]:
				field.move_dir(direction)
				await get_tree().create_timer(0.2).timeout
			field.move_dir("left")
			await get_tree().create_timer(0.07).timeout
			await _shot("walking")

# The lesson stage seats the hero and the students behind desks.
func _seats() -> void:
	var field = await _field("cls_01", Vector2i(9, 11))
	var spec = JSON.parse_string(FileAccess.get_file_as_string("res://data/stages/lesson.json"))
	field.apply_stage(spec)
	main.hide_banners()
	await get_tree().create_timer(0.6).timeout
	await _shot("seats")

# The three battle backs are one picture, standing on the same ground line as before.
func _battles() -> void:
	var images: Array = []
	for lead in ["hero", "companion_m", "companion_f"]:
		images.append((load("res://assets/sprites/sfc/%s_battle_back.png" % lead) as Texture2D).get_image())
	_check("battle backs: all three are pixel for pixel the same",
		images[0].get_data() == images[1].get_data() and images[0].get_data() == images[2].get_data())
	var used: Rect2i = images[0].get_used_rect()
	_check("battle back: 24x36, feet on the last row, full height", images[0].get_size() == Vector2i(24, 36) and used.end.y == 36 and used.position.y == 0)
	for lead in ["hero", "companion_m", "companion_f"]:
		var sheet: Image = (load("res://assets/sprites/sfc/%s_walk_sfc.png" % lead) as Texture2D).get_image()
		var back: Image = (load("res://assets/sprites/sfc/%s_battle_back.png" % lead) as Texture2D).get_image()
		var row := sheet.get_region(Rect2i(24, 108, 24, 36))
		_check(lead + ": the battle back is the standing back frame of the walk sheet", _same_pixels(row, back))
	for spec in [["forest", Vector2i(24, 34), ["enemy.forest_wolf"], "battle_forest"],
			["forest", Vector2i(24, 34), ["enemy.exam_construct"], "battle_exam"]]:
		await _field(spec[0], spec[1])
		main._start_battle(spec[2], {})
		await get_tree().create_timer(0.5).timeout
		_check(spec[3] + ": three party backs on screen", main.battle_party_nodes.size() == 3)
		await _shot(spec[3])
	# Teacher opponents reuse the field front picture.
	await _field("out_front", Vector2i(20, 20))
	main.mock_return = {"area": "out_front", "cell": Vector2i(20, 20)}
	main._start_battle(["enemy.teacher_mira"], {})
	await get_tree().create_timer(0.5).timeout
	await _shot("battle_mira")
	main.mock_return = {}

# Visible pixels only: the importer rewrites the colour of fully transparent ones.
func _same_pixels(a: Image, b: Image) -> bool:
	if a.get_size() != b.get_size(): return false
	for y in range(a.get_height()):
		for x in range(a.get_width()):
			var p := a.get_pixel(x, y); var q := b.get_pixel(x, y)
			if p.a != q.a or (p.a > 0.0 and p != q): return false
	return true

func _shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [shot_dir, label])
	print("SHOT ", label)
