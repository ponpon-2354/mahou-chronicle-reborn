extends Node2D

const FOREST_TEXTURE = preload("res://assets/tiles_forest_ai.png")
const ACADEMY_TEXTURE = preload("res://assets/tiles_academy_ai.png")
const ALICE_WALK = preload("res://assets/sprites/ai/alice_walk.png")
const NPC_ELENA = preload("res://assets/sprites/ai/npc_elena.png")
const NPC_STUDENT_M = preload("res://assets/sprites/ai/npc_student_m.png")
const NPC_STUDENT_F = preload("res://assets/sprites/ai/npc_student_f.png")

var layer: TileMapLayer
var player: Sprite2D
var forest := false
var facing_row := 0
var walk_phase := 0
var cell := Vector2i(7, 4)

func setup(is_forest: bool) -> void:
	forest = is_forest
	var tileset := TileSet.new()
	tileset.tile_size = Vector2i(32, 32)
	var atlas := TileSetAtlasSource.new()
	atlas.texture = FOREST_TEXTURE if forest else ACADEMY_TEXTURE
	atlas.texture_region_size = Vector2i(32, 32)
	for y in range(4):
		for x in range(6): atlas.create_tile(Vector2i(x, y))
	tileset.add_source(atlas, 0)
	layer = TileMapLayer.new()
	layer.tile_set = tileset
	add_child(layer)
	if forest: _paint_forest()
	else: _paint_academy()
	if not forest: _add_npc(NPC_ELENA, Vector2i(3, 2)); _add_npc(NPC_STUDENT_M, Vector2i(11, 5)); _add_npc(NPC_STUDENT_F, Vector2i(4, 5))
	player = Sprite2D.new()
	player.texture = ALICE_WALK
	player.region_enabled = true
	player.region_rect = Rect2(34, 0, 34, 44)
	player.scale = Vector2(0.6, 0.6)
	player.position = _cell_position(cell) + Vector2(0, 2)
	add_child(player)
	set_process(true)

func _set_tile(col: int, row: int, index: int) -> void:
	layer.set_cell(Vector2i(col, row), 0, Vector2i(index % 6, index / 6))

func _paint_forest() -> void:
	for row in range(8):
		for col in range(15):
			var tile := 0
			var roll := posmod(col * 37 + row * 71 + col * row * 13, 100)
			if roll < 12: tile = [1, 2, 3, 21][posmod(col * 3 + row * 5, 4)]
			if col >= 6 and col <= 8 and row >= 3 and row <= 5: tile = 4
			if col == 0 or col == 14 or row == 0 or row == 7: tile = 6 if (col == 0 or col == 14) and (row == 0 or row == 7) or posmod(col + row, 2) == 0 else 7
			_set_tile(col, row, tile)
	_set_tile(7, 2, 15)
	_set_tile(5, 4, 9)
	_set_tile(9, 4, 10)
	_set_tile(7, 6, 17)
	_set_tile(4, 3, 10)
	_set_tile(10, 5, 17)

func _paint_academy() -> void:
	for row in range(8):
		for col in range(15):
			var tile := 0
			if row == 0: tile = 4 if col == 3 or col == 11 else 3
			if row == 7 and col == 7: tile = 5
			if col >= 5 and col <= 9 and row >= 3 and row <= 5: tile = 2
			if row == 1 and col >= 1 and col <= 2: tile = 8
			if row == 1 and col == 6: tile = 12
			if row == 1 and (col == 9 or col == 10): tile = 7
			if row == 1 and col == 13: tile = 15
			if row == 6 and col == 12: tile = 17
			_set_tile(col, row, tile)

func _cell_position(where: Vector2i) -> Vector2:
	return Vector2(where.x * 32 + 16, where.y * 32 + 16)

func _add_npc(texture: Texture2D, at: Vector2i) -> void:
	var npc := Sprite2D.new()
	npc.texture = texture
	npc.scale = Vector2(0.5, 0.5)
	npc.position = _cell_position(at)
	add_child(npc)

func move_dir(direction: String) -> void:
	var step := Vector2i.ZERO
	match direction:
		"up": step.y = -1; facing_row = 3
		"down": step.y = 1; facing_row = 0
		"left": step.x = -1; facing_row = 1
		"right": step.x = 1; facing_row = 2
	cell.x = clampi(cell.x + step.x, 0, 14)
	cell.y = clampi(cell.y + step.y, 0, 7)
	walk_phase = (walk_phase + 1) % 4
	_update_player()

func _update_player() -> void:
	var frame: int = [0, 1, 2, 1][walk_phase] if walk_phase != 0 else 1
	player.region_rect = Rect2(frame * 34, facing_row * 44, 34, 44)
	player.position = _cell_position(cell) + Vector2(0, 2)

func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("ui_up"): move_dir("up")
	if Input.is_action_just_pressed("ui_down"): move_dir("down")
	if Input.is_action_just_pressed("ui_left"): move_dir("left")
	if Input.is_action_just_pressed("ui_right"): move_dir("right")
