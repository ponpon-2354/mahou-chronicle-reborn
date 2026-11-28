extends Node2D
const TILE_TEXTURE = preload("res://assets/tiles.png")
const HERO_TEXTURE = preload("res://assets/characters.png")
var layer: TileMapLayer
var player: Sprite2D
var forest := false

func setup(is_forest: bool) -> void:
	forest=is_forest
	var tileset=TileSet.new(); tileset.tile_size=Vector2i(16,16)
	var atlas=TileSetAtlasSource.new(); atlas.texture=TILE_TEXTURE; atlas.texture_region_size=Vector2i(16,16)
	for x in range(4): atlas.create_tile(Vector2i(x,0))
	tileset.add_source(atlas,0)
	layer=TileMapLayer.new(); layer.tile_set=tileset; add_child(layer)
	for y in range(16):
		for x in range(30):
			var cell=Vector2i(x,y); var tile=0
			if is_forest:
				tile=1 if (x+y)%7==0 else 0
				if x<2 or x>27 or y<1 or y>14: tile=2
			else:
				tile=2 if (x in range(16,26) and y in range(3,9)) else 0
			layer.set_cell(cell,0,Vector2i(tile,0))
	if not is_forest:
		for cell in [Vector2i(6,6),Vector2i(12,6),Vector2i(20,6),Vector2i(25,6)]: layer.set_cell(cell,0,Vector2i(3,0))
	player=Sprite2D.new(); player.texture=HERO_TEXTURE; player.region_enabled=true; player.region_rect=Rect2(0,0,16,16); player.position=Vector2(240,160); add_child(player)
	for i in range(3):
		var npc=Sprite2D.new(); npc.texture=HERO_TEXTURE; npc.region_enabled=true; npc.region_rect=Rect2((i+1)*16,0,16,16); npc.position=Vector2(100+i*110,125); add_child(npc)
	set_process(true)

func move_dir(direction: String) -> void:
	var step=Vector2.ZERO
	match direction:
		"up": step.y=-16
		"down": step.y=16
		"left": step.x=-16
		"right": step.x=16
	player.position=(player.position+step).clamp(Vector2(16,16),Vector2(464,240))

func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("ui_up"): move_dir("up")
	if Input.is_action_just_pressed("ui_down"): move_dir("down")
	if Input.is_action_just_pressed("ui_left"): move_dir("left")
	if Input.is_action_just_pressed("ui_right"): move_dir("right")
