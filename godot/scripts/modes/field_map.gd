extends Node2D
signal interacted(kind: String, id: String)
signal encounter
signal transition_requested(area: String, spawn: Vector2i)
# Emitted when a step (not a transition) has finished; main checks the story triggers here.
signal moved

const CASTLE = preload("res://assets/tiles_castle_sfc.png")
const ACADEMY = preload("res://assets/tiles_academy_sfc.png")
const FOREST = preload("res://assets/tiles_forest_sfc.png")
const INTERIOR = preload("res://assets/tiles_interior_sfc.png")
# Interior areas are *drawn* from the slice 3.9 atlases (res://assets/interior39, parts looked up by
# name through InteriorArt). Collision still comes from the castle tile index computed in _build_map,
# and furniture solids keep the footprint of the old object PNGs, so changing the look never changes
# where you can walk. Wall zone = 3 rows above the map (y -3..-1) plus the base row y=0.
# floor / wall / rug / window / banner: part names. windows and banners: x cells on the north wall.
# deco: [part, x] wall hangings (not solid). marble: floor2 inlay drawn with the marble part.
const INTERIORS := {
	"dining": {"floor":"石畳 茶", "wall":"壁 赤レンガ", "rug":"生成り草花", "window":"窓とカーテン 緑", "banner":"旗 緑 大樹", "windows":[4,9,14], "rugs":[Rect2i(7,2,4,5),Rect2i(7,9,4,5)], "deco":[["旗 赤 星",1],["壁掛け織物 牡鹿",19]]},
	"dorm": {"floor":"木床 明", "wall":"壁 壁紙 緑ダマスク", "rug":"夜空の青", "window":"角窓 昼", "banner":"旗 赤 星", "windows":[2,10,14,22], "rugs":[Rect2i(4,3,4,2),Rect2i(11,3,4,2),Rect2i(9,8,6,4)], "deco":[["肖像 金髪の令嬢",6],["旗 青 月",18]]},
	"shop": {"floor":"木床 赤褐", "wall":"壁 木骨漆喰", "rug":"", "window":"角窓 昼", "banner":"旗 青 月", "windows":[3,15], "rugs":[], "deco":[]},
	"tower": {"floor":"石畳 灰", "wall":"壁 大石積み 灰", "rug":"", "window":"アーチ窓 昼", "banner":"旗 紫 杖", "windows":[5,10], "rugs":[], "deco":[]},
	"basement": {"floor":"地下石 苔", "wall":"壁 地下の岩壁", "rug":"", "window":"", "banner":"旗 赤褐 炎", "windows":[], "rugs":[], "deco":[["松明",3],["松明",17]]},
	# Slice 3.12 main building (本館). Grid maps take their look from honkan.json; "stairs" is the stair part.
	"lobby": {"floor":"大判石板 茶", "wall":"壁 大石積み 茶", "rug":"王宮の赤", "window":"窓とカーテン 青", "banner":"旗 赤 星", "stairs":"大理石階段", "windows":[3,8,22,27], "banners":[13,17], "deco":[["壁掛け織物 城",11],["肖像 白髭の学長",19]]},
	"corridor": {"floor":"木床 明", "wall":"壁 漆喰＋腰板", "rug":"", "window":"窓とカーテン 白", "banner":"旗 青 月", "windows":[5,18,31,44,57,70], "banners":[], "deco":[["風景画 山と湖",12],["風景画 麦畑",38],["風景画 森の小道",62]]},
	"classroom": {"floor":"石畳 灰", "wall":"壁 漆喰＋腰板", "rug":"夜空の青", "window":"窓とカーテン 青", "banner":"旗 青 月", "windows":[3,11], "banners":[7], "deco":[["肖像 帽子の学者",1]]},
	"hall_main": {"floor":"大判石板 灰", "wall":"壁 大石積み 灰", "rug":"王宮の赤", "window":"窓とカーテン 赤", "banner":"旗 赤 星", "windows":[3,10,20,27], "banners":[13,17], "deco":[["壁掛け織物 城",6],["壁掛け織物 魔法陣",23]]},
	"library": {"floor":"木床 赤褐", "wall":"壁 羽目板 明", "rug":"生成り草花", "window":"窓とカーテン 緑", "banner":"旗 緑 大樹", "stairs":"大理石階段", "windows":[4,12,20,28,36], "banners":[], "deco":[["肖像 黒髪の魔女",8]]},
	"lib_upper": {"floor":"木床 暗", "wall":"壁 羽目板 暗", "rug":"生成り草花", "window":"窓とカーテン 緑", "banner":"旗 緑 大樹", "windows":[6,18,30], "banners":[], "deco":[["壁棚 本",12]]},
	"north": {"floor":"石畳 茶", "wall":"壁 赤レンガ", "rug":"", "window":"角窓 昼", "banner":"旗 緑 大樹", "stairs":"石階段 上り", "windows":[4,26], "banners":[15], "deco":[]},
	"infirmary": {"floor":"大理石 白", "wall":"壁 漆喰 生成り", "rug":"", "window":"角窓 昼", "banner":"旗 白 本", "windows":[4,11], "banners":[], "deco":[["薔薇",7]]},
	"council": {"floor":"木床 縦板", "wall":"壁 木骨漆喰", "rug":"", "window":"角窓 昼", "banner":"旗 青緑 雫", "windows":[4,10], "banners":[], "deco":[["風景画 静物",7]]},
	"meeting": {"floor":"木床 暗", "wall":"壁 鏡板 暗", "rug":"夜空の青", "window":"窓とカーテン 紫 夜", "banner":"旗 黒 梟", "windows":[3,11], "banners":[], "deco":[]},
	"stair_hall": {"floor":"木床 暗", "wall":"壁 羽目板 暗", "rug":"王宮の赤", "window":"窓とカーテン 白", "banner":"旗 黒 梟", "windows":[2,10,18,26], "banners":[], "deco":[["肖像 白髭の学長",6],["肖像 赤毛の騎士",14],["肖像 黒髪の魔女",22]]},
	"principal": {"floor":"寄木 暗", "wall":"壁 大理石 白", "rug":"王宮の赤", "window":"ステンドグラス 賢者", "banner":"旗 金 太陽", "windows":[4,16], "banners":[10], "deco":[["肖像 白髭の学長",10]]},
	"vice": {"floor":"木床 暗", "wall":"壁 鏡板 暗", "rug":"夜空の青", "window":"窓とカーテン 紫 夜", "banner":"旗 黒 梟", "windows":[3,11], "banners":[], "deco":[["肖像 小 老婦人",7]]},
	"lab": {"floor":"木床 明", "wall":"壁 漆喰 生成り", "rug":"", "window":"角窓 昼", "banner":"旗 白 本", "windows":[4], "banners":[], "deco":[]},
}
# Interior furniture art, one part name per entry of MAPS[area].objects (same order). A leading "*"
# crops a wider part to the footprint width (used for bookshelf rows so they read as one wall).
const INTERIOR_FURN := {
	"dining": ["調理かまど","流し台","樽","長食卓 樫","椅子 右向き","椅子 左向き","長食卓 赤褐","椅子 右向き","椅子 左向き","配膳カウンター","樽 葡萄酒","木箱 芋"],
	"dorm": ["寝台 赤","寝台 青","寝台 緑","寝台 紫","箪笥 樫","姿見","寮の小本棚","寮机 樫","椅子 右向き","椅子 左向き","観葉 花木","観葉 細葉"],
	"shop": ["角カウンター","旗 青 月","旗 紫 杖","木箱 林檎","木箱 芋","樽 水","樽 葡萄酒","木箱 空","観葉 丸刈り","観葉 細葉"],
	"tower": ["宝箱","*高本棚 混在"],
	"basement": ["柱 暗木","柱 石","旗 赤褐 炎","木箱 林檎","木箱 芋","樽","大桶","横倒し酒樽","木箱 空","大桶","銭函"],
}
const WALKS = [preload("res://assets/sprites/sfc/hero_walk_sfc.png"), preload("res://assets/sprites/sfc/companion_m_walk_sfc.png"), preload("res://assets/sprites/sfc/companion_f_walk_sfc.png")]
const NPCS = {"headmaster": preload("res://assets/sprites/sfc/npc_headmaster_sfc.png"), "elena": preload("res://assets/sprites/sfc/npc_elena_sfc.png"), "teacher_mira": preload("res://assets/sprites/sfc/npc_teacher_mira_sfc.png"), "student_m": preload("res://assets/sprites/sfc/npc_student_m_sfc.png"), "student_f": preload("res://assets/sprites/sfc/npc_student_f_sfc.png"), "student_m2": preload("res://assets/sprites/sfc/npc_student_m2_sfc.png"), "student_f2": preload("res://assets/sprites/sfc/npc_student_f2_sfc.png"), "shopkeeper": preload("res://assets/sprites/sfc/npc_shopkeeper_sfc.png")}
const NPC_WALKS = {"headmaster": preload("res://assets/sprites/sfc/npc_headmaster_walk_sfc.png"), "elena": preload("res://assets/sprites/sfc/npc_elena_walk_sfc.png"), "teacher_mira": preload("res://assets/sprites/sfc/npc_teacher_mira_walk_sfc.png"), "student_m": preload("res://assets/sprites/sfc/npc_student_m_walk_sfc.png"), "student_f": preload("res://assets/sprites/sfc/npc_student_f_walk_sfc.png"), "student_m2": preload("res://assets/sprites/sfc/npc_student_m2_walk_sfc.png"), "student_f2": preload("res://assets/sprites/sfc/npc_student_f2_walk_sfc.png"), "shopkeeper": preload("res://assets/sprites/sfc/npc_shopkeeper_walk_sfc.png")}
const NPC_CELL := {"headmaster": Vector2i(20,28)} # all other NPCs are 16x24
const OBJECTS = {"desk": preload("res://assets/objects/desk.png"), "counter": preload("res://assets/objects/counter.png"), "pillar": preload("res://assets/objects/pillar.png"), "candelabra": preload("res://assets/objects/candelabra.png"), "banner": preload("res://assets/objects/banner.png"), "blackboard": preload("res://assets/objects/blackboard.png"), "bed_dq": preload("res://assets/objects/bed_dq.png"), "dresser": preload("res://assets/objects/dresser.png"), "mirror_stand": preload("res://assets/objects/mirror_stand.png"), "bookshelf_tall": preload("res://assets/objects/bookshelf_tall.png"), "chair": preload("res://assets/objects/chair.png"), "sink": preload("res://assets/objects/sink.png"), "jar": preload("res://assets/objects/jar.png"), "barrel": preload("res://assets/objects/barrel.png"), "crate": preload("res://assets/objects/crate.png"), "plant_pot": preload("res://assets/objects/plant_pot.png"), "table_set": preload("res://assets/objects/table_set.png"), "stove": preload("res://assets/objects/stove.png"), "lectern": preload("res://assets/objects/lectern.png"), "chest": preload("res://assets/objects/chest.png"), "rock": preload("res://assets/objects/rock.png"), "quest_board": preload("res://assets/objects/quest_board.png"), "mock_device": preload("res://assets/objects/mock_device.png")}
const GOLEM = preload("res://assets/sprites/ai/enemy_forest_lord.png") # placeholder art for enemy.exam_construct
const GOLEM_CELL := Vector2i(24,18)
# Training cave: everything outside these floor rects is dark wall (one winding path + small rooms + deepest hall).
const CAVE_FLOOR: Array[Rect2i] = [
	Rect2i(1,14,6,1), Rect2i(5,11,5,5), Rect2i(7,5,2,6), Rect2i(7,3,6,2), Rect2i(12,2,5,5),
	Rect2i(15,7,2,7), Rect2i(17,13,2,1), Rect2i(18,11,4,5), Rect2i(20,8,2,3), Rect2i(22,8,2,1), Rect2i(21,2,6,6)]
const CAVE_WATER: Array[Rect2i] = [Rect2i(12,2,2,2), Rect2i(5,15,3,1), Rect2i(25,5,2,3), Rect2i(21,2,1,2)]
const TILE := 16
# Honkan doors that lead to legacy areas (the outdoor courtyard and the old basement).
const LEGACY_LINKS := {
	"m1_lobby": {Vector2i(14,24): ["courtyard", Vector2i(18,1)], Vector2i(15,24): ["courtyard", Vector2i(18,1)], Vector2i(16,24): ["courtyard", Vector2i(18,1)]},
	"m1_north": {Vector2i(15,10): ["basement", Vector2i(1,2)]},
}
# Mock-battle arena: round stone floor, a wall, then rings of spectator seats on open ground.
const ARENA_CENTER := Vector2(14.5,8.0)
const ARENA_FLOOR_RADIUS := 5.6
const ARENA_WALL_RADIUS := 6.6
const ARENA_STANDS_RADIUS := 8.7
const VIEW_TILES := Vector2i(30, 16)
const MAPS := {
	"courtyard": {"size": Vector2i(36,20), "floor":0, "spawn":Vector2i(18,17), "transitions": {Vector2i(18,0):["m1_lobby",Vector2i(15,23)],Vector2i(0,14):["dining",Vector2i(1,8)],Vector2i(31,0):["tower",Vector2i(1,10)], Vector2i(0,9):["dorm",Vector2i(21,7)], Vector2i(35,9):["shop",Vector2i(2,7)], Vector2i(23,0):["forest",Vector2i(24,34)], Vector2i(35,5):["cave",Vector2i(1,14)]}, "objects":[["rock",Vector2i(35,4)],["rock",Vector2i(35,6)]], "npcs":[]},
	"dining": {"size":Vector2i(24,15),"floor":12,"spawn":Vector2i(2,8),"transitions":{Vector2i(0,8):["courtyard",Vector2i(1,14)]},"objects":[["stove",Vector2i(17,1)],["sink",Vector2i(18,1)],["jar",Vector2i(19,1)],["table_set",Vector2i(8,4)],["chair",Vector2i(7,4)],["chair",Vector2i(10,4)],["table_set",Vector2i(8,11)],["chair",Vector2i(7,11)],["chair",Vector2i(10,11)],["counter",Vector2i(18,9)],["barrel",Vector2i(22,1)],["crate",Vector2i(22,13)]],"npcs":[]},
	"dorm": {"size":Vector2i(24,15),"floor":12,"spawn":Vector2i(21,7),"transitions":{Vector2i(23,7):["courtyard",Vector2i(2,9)]},"objects":[["bed_dq",Vector2i(4,1),"dorm","dorm"],["bed_dq",Vector2i(6,1),"dorm","dorm"],["bed_dq",Vector2i(11,1),"dorm","dorm"],["bed_dq",Vector2i(13,1),"dorm","dorm"],["dresser",Vector2i(8,1)],["mirror_stand",Vector2i(9,1)],["bookshelf_tall",Vector2i(16,1)],["table_set",Vector2i(11,9)],["chair",Vector2i(10,9)],["chair",Vector2i(13,9)],["plant_pot",Vector2i(1,13)],["plant_pot",Vector2i(22,13)]]},
	"shop": {"size":Vector2i(20,13),"floor":12,"spawn":Vector2i(2,7),"transitions":{Vector2i(0,7):["courtyard",Vector2i(33,9)]},"objects":[["counter",Vector2i(8,2),"shop","shop"],["banner",Vector2i(5,-1)],["banner",Vector2i(12,-1)],["crate",Vector2i(1,1)],["crate",Vector2i(2,1)],["barrel",Vector2i(17,1)],["barrel",Vector2i(18,1)],["crate",Vector2i(18,11)],["plant_pot",Vector2i(1,11)],["plant_pot",Vector2i(17,11)]],"npcs":[["shopkeeper",Vector2i(9,1)]]},
	"tower": {"size":Vector2i(16,13),"floor":19,"spawn":Vector2i(2,10),"transitions":{Vector2i(0,10):["courtyard",Vector2i(31,1)]},"objects":[["chest",Vector2i(12,8),"chest","tower_chest"],["bookshelf_tall",Vector2i(3,1)]]},
	"basement": {"size":Vector2i(20,13),"floor":11,"spawn":Vector2i(2,2),"transitions":{Vector2i(0,2):["m1_north",Vector2i(15,9)]},"objects":[["pillar",Vector2i(5,4)],["pillar",Vector2i(14,4)],["banner",Vector2i(9,3)],["crate",Vector2i(4,1)],["crate",Vector2i(5,1)],["barrel",Vector2i(7,1)],["jar",Vector2i(12,1)],["barrel",Vector2i(1,11)],["crate",Vector2i(2,11)],["jar",Vector2i(17,11)],["crate",Vector2i(18,11)]]},
	"arena": {"size":Vector2i(30,17),"floor":0,"spawn":Vector2i(14,11),"transitions":{},"objects":[]},
	"forest": {"size":Vector2i(48,36),"floor":0,"spawn":Vector2i(24,34),"transitions":{Vector2i(24,35):["courtyard",Vector2i(23,1)]},"objects":[]},
	"cave": {"size":Vector2i(28,18),"floor":1,"spawn":Vector2i(1,14),"transitions":{Vector2i(0,14):["courtyard",Vector2i(34,5)]},"objects":[["rock",Vector2i(8,12)],["rock",Vector2i(5,11)],["rock",Vector2i(16,5)],["rock",Vector2i(12,6)],["rock",Vector2i(20,14)],["rock",Vector2i(18,11)],["rock",Vector2i(26,2)],["rock",Vector2i(22,6)]]}
}
var area_id := "courtyard"
var look_id := "courtyard" # INTERIORS key for the current area (honkan areas name their look in the data)
var _table: Dictionary = {}
var _gs: Node
var party_sprites: Array = []
func _game_state() -> Node:
	if _gs == null: _gs = get_node_or_null("/root/GameState")
	return _gs
var forest := false
var map_size := Vector2i(36,20)
var cell := Vector2i(18,17)
var facing := Vector2i.DOWN
var leader: Sprite2D
var followers: Array[Sprite2D] = []
var history: Array[Vector2i] = []
var solids: Dictionary = {}
var places: Dictionary = {}
var transitions: Dictionary = {}
var elapsed := 0.0
var pending_elapsed := 0.0
var steps := 0
var walking := false
var pending_transition := false
var camera: Camera2D
var held_direction := ""
var queued_direction := ""
var blocker: Callable # main returns true while an event/dialogue owns the player
var npc_sprites: Array = [] # {sprite, cell} for idle stepping
# main sets this: area id -> placements for the students and ambient talk [kind, cell, art, tint] (ambient_talk.gd).
var npc_provider: Callable
var idle_clock := 0.0
var idle_step := -1


# Legacy MAPS plus every area in data/maps/honkan.json (grid maps, slice 3.12).
func _ensure_table() -> void:
	if not _table.is_empty(): return
	_table = MAPS.duplicate(true)
	# Read directly: the DataDB autoload is not reachable from a map that is set up before the tree is ready.
	var records = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/honkan.json"))
	for rec in records:
		_table[str(rec.id)] = _grid_spec(rec)

func _grid_spec(rec: Dictionary) -> Dictionary:
	var transitions := {}
	for link in rec.links:
		for cell in link.cells: transitions[Vector2i(int(cell[0]), int(cell[1]))] = [str(link.to), Vector2i(int(link.arrive[0]), int(link.arrive[1]))]
	for key in LEGACY_LINKS.get(str(rec.id), {}): transitions[key] = LEGACY_LINKS[str(rec.id)][key]
	var npcs: Array = []
	for n in rec.npcs: npcs.append([str(n[0]), Vector2i(int(n[1][0]), int(n[1][1]))])
	return {"size": Vector2i(int(rec.size[0]), int(rec.size[1])), "spawn": Vector2i(int(rec.spawn[0]), int(rec.spawn[1])), "transitions": transitions,
		"grid": rec.grid, "objects": rec.objects, "places": rec.places, "npcs": npcs, "look": str(rec.look), "name": str(rec.name)}

func setup(area: Variant = "courtyard", spawn: Vector2i = Vector2i(-1,-1)) -> void:
	y_sort_enabled = true
	_ensure_table()
	if area is bool: area_id = "forest" if area else "courtyard"
	else: area_id = str(area)
	if not _table.has(area_id): area_id = "courtyard"
	forest = area_id == "forest"
	var spec: Dictionary = _table[area_id]
	look_id = str(spec.get("look", area_id))
	map_size = spec.size
	cell = spec.spawn if spawn.x < 0 else spawn
	position = Vector2.ZERO
	for child in get_children(): remove_child(child); child.free()
	leader=null; camera=null; followers.clear(); history.clear(); party_sprites.clear(); npc_sprites.clear(); solids.clear(); places.clear(); transitions.clear(); pending_transition=false; walking=false; held_direction=""; queued_direction=""
	_build_map()
	if cell.x<0 or cell.y<0 or cell.x>=map_size.x or cell.y>=map_size.y or solids.has(cell): cell=spec.spawn
	call_deferred("_build_party_sprites")
	camera = Camera2D.new(); camera.name="Camera2D"; camera.position_smoothing_enabled=false; camera.limit_left=0; camera.limit_top=_view_top(); camera.limit_right=map_size.x*TILE; camera.limit_bottom=map_size.y*TILE; camera.position=_camera_target(_pos(cell)); add_child(camera); camera.call_deferred("make_current")
	set_process(true)

func _build_party_sprites() -> void:
	for s in party_sprites: if is_instance_valid(s): s.free()
	party_sprites.clear(); followers.clear(); history.clear(); leader=null
	var gs=_game_state()
	if gs==null: return
	for i in range(3):
		if i >= gs.data.party.size() or not bool(gs.data.party[i].get("joined",i==0)): continue
		# One cell behind the previous member; if that is a wall or a doorway, share the cell.
		var start: Vector2i = cell
		if i > 0:
			var ahead: Vector2i = history.back()
			start = ahead - facing if _is_open(ahead - facing) else ahead
		var sprite := Sprite2D.new(); sprite.texture=WALKS[i]; sprite.region_enabled=true; sprite.region_rect=Rect2(16,24,16,24); sprite.offset=Vector2(0,-12); sprite.position=_pos(start); add_child(sprite)
		party_sprites.append(sprite)
		if i == 0: leader=sprite
		else: followers.append(sprite)
		history.append(start)
	if leader: move_child(leader,-1) # drawn on top when someone shares the cell

func _is_open(c: Vector2i) -> bool:
	return c.x>=0 and c.y>=0 and c.x<map_size.x and c.y<map_size.y and not solids.has(c) and not (_table[area_id].transitions as Dictionary).has(c)

func _build_map() -> void:
	var spec: Dictionary=_table[area_id]
	if spec.has("grid"):
		_build_grid_map(spec)
		return
	for y in range(map_size.y):
		for x in range(map_size.x):
			var c:=Vector2i(x,y); var tile_index=int(spec.floor)
			if forest:
				var hash=(x*17+y*31+x*y*7)%13
				tile_index=0 if hash<8 else 1 if hash<11 else 20
				var on_path=(x==24 and y>=18) or Vector2(x-24,y-18).length()<=3.0
				if on_path: tile_index=4
				if x==0 or y==0 or x==map_size.x-1 or y==map_size.y-1: tile_index=6 if (x+y)%2==0 else 7
				var grove = (x in range(8,11) and y in range(8,11)) or (x in range(36,39) and y in range(11,14)) or (x in range(10,13) and y in range(27,30)) or (x in range(37,40) and y in range(26,29))
				if not on_path and (grove or (x*7+y*11)%53==0): tile_index=6 if (x+y)%2==0 else 7
				if not on_path and not grove and (x*13+y*5)%47==0: tile_index=8
				if x in range(8,11) and y in range(24,26): tile_index=12
				if Vector2i(x,y) in [Vector2i(21,17),Vector2i(27,19),Vector2i(22,21),Vector2i(26,16)]: tile_index=10 if (x+y)%2==0 else 22
			elif x==0 or y==0 or x==map_size.x-1 or y==map_size.y-1: tile_index=2
			if area_id=="courtyard":
				if x in range(16,20) and y in range(2,18): tile_index=22
				if (x in range(3,8) or x in range(27,33)) and y in range(3,8): tile_index=17 if (x+y)%3==0 else 15
				if x in range(6,9) and y in range(12,15): tile_index=17 if (x+y)%2==0 else 15
				if x in range(7,11) and y in range(5,9): tile_index=13
				if x in range(11,15) and y in range(8,10): tile_index=14
				if Vector2i(x,y) in [Vector2i(18,0),Vector2i(0,9),Vector2i(35,9),Vector2i(23,0)]: tile_index=5
			if area_id=="basement" and Vector2i(x,y)==Vector2i(0,2): tile_index=6
			if area_id=="basement" and Vector2i(x,y)==Vector2i(17,2): tile_index=21
			if area_id=="cave":
				tile_index=2
				for rect in CAVE_FLOOR:
					if rect.has_point(c): tile_index=1
				for rect in CAVE_WATER:
					if rect.has_point(c): tile_index=13
			if (spec.transitions as Dictionary).has(c):
				var destination:=str(spec.transitions[c][0])
				if area_id=="basement" and destination=="m1_north": tile_index=6
				elif area_id=="tower" and destination=="courtyard": tile_index=23
				else: tile_index=5
				if destination=="cave" or area_id=="cave": tile_index=23
			if area_id=="arena": tile_index=0 if Vector2(c).distance_to(ARENA_CENTER)<ARENA_FLOOR_RADIUS else 2
			var tile: Sprite2D
			# Doorways and the sealed door (castle 21) keep their castle artwork.
			if INTERIORS.has(area_id) and not (spec.transitions as Dictionary).has(c) and tile_index!=21:
				tile=_interior_tile(c,tile_index)
			elif area_id=="arena":
				tile=_arena_tile(c)
			else:
				tile=_add_tile(FOREST if forest else CASTLE,tile_index,c)
			if area_id=="cave" and tile_index!=23: tile.modulate=Color(0.72,0.62,0.52) if tile_index==1 else Color(0.6,0.7,0.85) if tile_index==13 else Color(0.5,0.44,0.4)
			var blocked=tile_index in [6,7,8,10,12,22] if forest else tile_index in [2,3,4,13,15,16,20,21]
			if blocked and not (spec.transitions as Dictionary).has(c): solids[c]=true
	if INTERIORS.has(look_id): _build_north_wall()
	for key in spec.transitions: transitions[key]=spec.transitions[key]
	for i in range(spec.objects.size()):
		var entry: Array = spec.objects[i]
		var kind:String=entry[0]; var at:Vector2i=entry[1]; var obj:=Sprite2D.new()
		# Footprint (solids) always comes from the old object PNG, so interior art can change size freely.
		var ground_tex: Texture2D=OBJECTS[kind]
		var footprint:=Vector2i(maxi(1,ceili(float(ground_tex.get_width())/16.0)),maxi(1,ceili(float(ground_tex.get_height())/16.0)))
		var shown:=Vector2(ground_tex.get_width(), ground_tex.get_height())
		var art: Dictionary=_furniture_art(i) if INTERIORS.has(area_id) else {}
		if art.is_empty():
			obj.texture=ground_tex
		else:
			var rect: Rect2=art.rect
			var crop_width:=footprint.x*TILE
			if art.crop and rect.size.x>crop_width: rect.position.x+=(rect.size.x-crop_width)/2.0; rect.size.x=crop_width
			obj.texture=art.tex; obj.region_enabled=true; obj.region_rect=rect; shown=rect.size
		add_child(obj)
		# Wall hangings (objects on row -1) hang from the wall base; everything else stands on its footprint.
		var base_row:=at.y+footprint.y
		if INTERIORS.has(area_id) and at.y<0: base_row=at.y+1
		obj.position=Vector2((at.x+float(footprint.x)/2.0)*TILE, base_row*TILE)
		obj.offset=Vector2(0,-shown.y/2.0)
		if kind!="banner":
			for oy in range(footprint.y):
				for ox in range(footprint.x): solids[at+Vector2i(ox,oy)]=true
		if entry.size()>2:
			for oy in range(footprint.y):
				for ox in range(footprint.x): places[at+Vector2i(ox,oy)]=[str(entry[2]),str(entry[3])]
	for entry in _npcs_for(spec): _add_npc(str(entry[0]),entry[1],str(entry[2]) if entry.size()>2 else "",entry[3] if entry.size()>3 else Color.WHITE)
	if forest:
		if not _flag("ch01.exam.passed"): _add_golem()
		for rock in [Vector2i(21,17),Vector2i(27,19),Vector2i(22,21),Vector2i(26,16)]: solids[rock]=true
	if area_id=="basement": places[Vector2i(17,2)]=["npc","sealed_door"]

# Grid maps (slice 3.12). Glyphs: # wall, D link (door or stairs), = stairs, : rug, @ arrival, . floor,
# T B S P W M solid furniture (art comes from the object list), C walkable decor. See tools/gen_honkan.py.
const SOLID_GLYPHS := "TBSPWM"
func _build_grid_map(spec: Dictionary) -> void:
	var look: Dictionary = INTERIORS[look_id]
	var rugs := {}
	for y in range(map_size.y):
		var row: String = spec.grid[y]
		for x in range(map_size.x):
			var c := Vector2i(x,y)
			var g := row[x]
			if g == "D":
				_add_tile(CASTLE, 5, c)
			elif g == "#":
				_part_tile(look.wall, Vector2i(posmod(x,3), 2 if y == 0 else 1), c)
				solids[c] = true
			elif g == "=":
				_part_tile(str(look.get("stairs", "木階段")), Vector2i(posmod(x,3), posmod(y,3)), c)
			else:
				if g == ":": rugs[c] = true
				else: _part_tile(look.floor, Vector2i(posmod(x,4), posmod(y,4)), c)
				if SOLID_GLYPHS.contains(g): solids[c] = true
	for c in rugs: _rug_cell(c, rugs, look.rug)
	_build_north_wall()
	for key in spec.transitions: transitions[key] = spec.transitions[key]
	for obj in spec.objects: _draw_art(str(obj.art), Vector2i(int(obj.at[0]), int(obj.at[1])), int(obj.w), int(obj.h))
	for p in spec.places: places[Vector2i(int(p[0]), int(p[1]))] = [str(p[2]), str(p[3])]
	for entry in _npcs_for(spec): _add_npc(str(entry[0]), entry[1], str(entry[2]) if entry.size() > 2 else "", entry[3] if entry.size() > 3 else Color.WHITE)

# A run of furniture art: tiled along the longer side at natural size, the last tile cut short.
# A single tile narrower than the art is cut from its middle. The bottom edge sits on the run's bottom row.
func _draw_art(art_name: String, at: Vector2i, w: int, h: int) -> void:
	var part := InteriorArt.part(art_name)
	if part.is_empty():
		push_error("field_map: unknown art '%s'" % art_name)
		return
	var rect: Rect2 = part.rect
	var run_w := float(w * TILE)
	var run_h := float(h * TILE)
	var left := float(at.x * TILE)
	var top := float(at.y * TILE)
	if w >= h:
		var tiles := ceili(run_w / rect.size.x)
		for i in range(tiles):
			var width := minf(rect.size.x, run_w - float(i) * rect.size.x)
			var crop := (rect.size.x - width) / 2.0 if tiles == 1 else 0.0
			_art_sprite(part.tex, Rect2(rect.position + Vector2(crop, 0), Vector2(width, rect.size.y)), Vector2(left + float(i) * rect.size.x, top + run_h), Vector2(0, -rect.size.y))
	else:
		var stacks := ceili(run_h / rect.size.y)
		var crop_x := (rect.size.x - run_w) / 2.0 if rect.size.x > run_w else 0.0
		for j in range(stacks):
			var height := minf(rect.size.y, run_h - float(j) * rect.size.y)
			_art_sprite(part.tex, Rect2(rect.position + Vector2(crop_x, 0), Vector2(minf(run_w, rect.size.x), height)), Vector2(left, top + run_h - float(j) * rect.size.y), Vector2(0, -height))

func _art_sprite(tex: Texture2D, region: Rect2, pos: Vector2, offset: Vector2) -> void:
	var sprite := Sprite2D.new()
	sprite.texture = tex; sprite.region_enabled = true; sprite.region_rect = region; sprite.centered = false
	sprite.position = pos; sprite.offset = offset
	add_child(sprite)

# Rug edges: the same 9-slice rule as _rug_tile, over a set of rug cells.
func _rug_cell(c: Vector2i, rugs: Dictionary, part_name: String) -> void:
	var open := func(d: Vector2i) -> bool: return not rugs.has(c+d)
	var col := 1; var row := 1
	if open.call(Vector2i.LEFT) and not open.call(Vector2i.RIGHT): col = 0
	elif open.call(Vector2i.RIGHT) and not open.call(Vector2i.LEFT): col = 2
	if open.call(Vector2i.UP) and not open.call(Vector2i.DOWN): row = 0
	elif open.call(Vector2i.DOWN) and not open.call(Vector2i.UP): row = 2
	_part_tile(part_name, Vector2i(col,row), c)

func _add_tile(atlas: Texture2D, index: int, c: Vector2i) -> Sprite2D:
	var tile:=Sprite2D.new(); tile.texture=atlas; tile.region_enabled=true; tile.region_rect=Rect2((index%6)*16,floori(float(index)/6.0)*16,16,16); tile.position=_pos(c)+Vector2(0,-8); add_child(tile)
	return tile

func _arena_tile(c: Vector2i) -> Sprite2D:
	var radius:=Vector2(c).distance_to(ARENA_CENTER)
	if radius<ARENA_FLOOR_RADIUS:
		var stone:=_add_tile(INTERIOR,5,c); stone.modulate=Color(1.15,1.08,0.95)
		return stone
	if radius<ARENA_WALL_RADIUS: return _add_tile(CASTLE,2,c)
	if radius<ARENA_STANDS_RADIUS:
		var inner:=radius<(ARENA_WALL_RADIUS+ARENA_STANDS_RADIUS)/2.0
		var seat:=_add_tile(INTERIOR,2 if inner else 3,c); seat.modulate=Color(0.8,0.75,0.72) if inner else Color(0.72,0.68,0.66)
		return seat
	return _add_tile(FOREST,0,c)

func _interior_tile(c: Vector2i, castle_index: int) -> Sprite2D:
	var look: Dictionary=INTERIORS[area_id]
	var right:=map_size.x-1
	if c.y==0: return _part_tile(look.wall, Vector2i(posmod(c.x,3),2), c) # base of the wall
	if c.x==0 or c.x==right or c.y==map_size.y-1 or castle_index==2: return _part_tile(look.wall, Vector2i(posmod(c.x,3),1), c) # side / south / partition walls
	for rect in look.rugs:
		if rect.has_point(c): return _rug_tile(c,look.rugs,look.rug)
	if look.has("marble") and look.marble.has_point(c): return _part_tile("大理石 白", Vector2i(posmod(c.x,4),posmod(c.y,4)), c)
	# Floor parts are 64px repeats of 4x4 cells, so sampling by cell modulo 4 keeps the pattern seamless.
	return _part_tile(look.floor, Vector2i(posmod(c.x,4),posmod(c.y,4)), c)

# Draws one 16px cell cut from a named part; sub is the cell index inside the part (parts are cut into 16px cells).
func _part_tile(part_name: String, sub: Vector2i, c: Vector2i) -> Sprite2D:
	var part:=InteriorArt.part(part_name)
	var tile:=Sprite2D.new(); tile.texture=part.tex; tile.region_enabled=true
	tile.region_rect=Rect2(part.rect.position+Vector2(sub.x*TILE,sub.y*TILE),Vector2(TILE,TILE))
	tile.position=_pos(c)+Vector2(0,-8); add_child(tile)
	return tile

# 9-slice rug from a 48px part: a cell is an edge or corner wherever its neighbour lies outside the rug.
func _rug_tile(c: Vector2i, rects: Array, part_name: String) -> Sprite2D:
	var open := func(d: Vector2i) -> bool: return not rects.any(func(r): return r.has_point(c+d))
	var col:=1; var row:=1
	if open.call(Vector2i.LEFT) and not open.call(Vector2i.RIGHT): col=0
	elif open.call(Vector2i.RIGHT) and not open.call(Vector2i.LEFT): col=2
	if open.call(Vector2i.UP) and not open.call(Vector2i.DOWN): row=0
	elif open.call(Vector2i.DOWN) and not open.call(Vector2i.UP): row=2
	return _part_tile(part_name, Vector2i(col,row), c)

# North wall: three rows (y -3..-1) of the wall part above the map, plus the windows, banners and
# hangings. Everything here is above row 0, so no walkable cell is covered.
func _build_north_wall() -> void:
	var look: Dictionary=INTERIORS[look_id]
	for x in range(map_size.x):
		for row in range(3):
			_part_tile(look.wall, Vector2i(posmod(x,3),row), Vector2i(x,row-3))
	for x in look.windows: _wall_hanging(look.window, x)
	for x in look.get("banners",[]): _wall_hanging(look.banner, x)
	for entry in look.get("deco",[]): _wall_hanging(entry[0], entry[1])

# A hanging picture or window: its left edge on cell x, its bottom on the wall base (row 0 top).
func _wall_hanging(part_name: String, x: int) -> void:
	if part_name=="": return
	var part:=InteriorArt.part(part_name)
	var hang:=Sprite2D.new(); hang.texture=part.tex; hang.region_enabled=true; hang.region_rect=part.rect
	hang.centered=false; hang.position=Vector2(x*TILE, -part.rect.size.y); hang.z_index=1; add_child(hang) # z above the wall tiles (y-sort would hide them)

# Interior furniture art for MAPS[area].objects[index]; empty when the area has no art list.
func _furniture_art(index: int) -> Dictionary:
	var names: Array=INTERIOR_FURN.get(area_id,[])
	if index>=names.size(): return {}
	var raw:=str(names[index]); var part:=InteriorArt.part(raw.trim_prefix("*"))
	if part.is_empty(): push_error("field_map: unknown interior part '%s'" % raw); return {}
	return {"tex": part.tex, "rect": part.rect, "crop": raw.begins_with("*")}

func _flag(id: String) -> bool:
	var gs=_game_state()
	return gs!=null and bool(gs.data.flags.get(id,false))

# Static NPCs plus the ones that depend on story progress.
func _npcs_for(spec: Dictionary) -> Array:
	var list: Array = spec.get("npcs",[]).duplicate()
	if npc_provider.is_valid(): list.append_array(npc_provider.call(area_id))
	var gs=_game_state()
	var day: int = 1 if gs==null else int(gs.data.day)
	if day==1 and area_id=="courtyard":
		for entry in [["freshman_m",Vector2i(13,13)],["freshman_f",Vector2i(14,15)],["freshman_m",Vector2i(26,15),"student_m2"],["freshman_f",Vector2i(30,12),"student_f2"],["freshman_f",Vector2i(13,4)]]: list.append(entry)
	if day==1 and area_id=="hall_main":
		for entry in [["freshman_m",Vector2i(11,11)],["freshman_f",Vector2i(19,11)],["freshman_f",Vector2i(11,6),"student_f2"],["freshman_m",Vector2i(19,7),"student_m2"]]: list.append(entry)
	# Mira leaves the classroom to wait at the bottom of the cave until the practical is done.
	var in_cave_practical := _flag("ch01.practical_briefed") and not _flag("ch01.cave_done")
	if area_id=="cls_01":
		if not in_cave_practical: list.append(["teacher_mira",Vector2i(7,3)])
		if day>=2 and not _flag("ch01.lesson_done"): list.append(["companion_m",Vector2i(13,6)])
	if area_id=="cave" and _flag("ch01.practical_briefed") and not _flag("ch01.exam_announced"):
		list.append(["teacher_mira",Vector2i(24,3)])
	return list

# art: optional NPCS key that overrides the art for this placement (same kind, different look).
func _actor_sprite(kind: String, art: String = "") -> Sprite2D:
	var sprite:=Sprite2D.new()
	if kind in ["companion_m","companion_f"]:
		sprite.texture=WALKS[1 if kind=="companion_m" else 2]; sprite.region_enabled=true; sprite.region_rect=Rect2(16,0,16,24); sprite.offset=Vector2(0,-12)
	else:
		var key:=art if art!="" else kind.replace("freshman","student")
		var cell: Vector2i=NPC_CELL.get(key,Vector2i(16,24))
		sprite.texture=NPC_WALKS[key]; sprite.region_enabled=true; sprite.region_rect=Rect2(cell.x,0,cell.x,cell.y)
		# Feet stay on the same line for every NPC height (standard 16x24 NPCs: feet at +12).
		sprite.offset=Vector2(0,12.0-float(cell.y))
	return sprite

func _add_npc(kind: String, at: Vector2i, art: String = "", tint: Color = Color.WHITE) -> void:
	var npc:=_actor_sprite(kind, art); npc.position=_pos(at); npc.modulate=tint; add_child(npc)
	var key:=art if art!="" else kind.replace("freshman","student")
	npc_sprites.append({"sprite":npc,"cell":NPC_CELL.get(key,Vector2i(16,24))})
	if area_id=="cls_01" and kind=="teacher_mira": places[at]=["classroom","lesson"]
	elif area_id=="cave" and kind=="teacher_mira": places[at]=["cave_teacher","mira"]
	elif area_id=="shop" and kind=="shopkeeper": places[at]=["shop","shop"]
	else: places[at]=["npc",kind]
	solids[at]=true

# Event-only walk-in; the map is rebuilt when the event finishes, which removes the actor.
func spawn_actor(kind: String, from: Vector2i, to: Vector2i) -> Tween:
	var actor:=_actor_sprite(kind); actor.position=_pos(from); add_child(actor)
	var tween:=create_tween(); tween.tween_property(actor,"position",_pos(to),0.15*from.distance_to(to))
	return tween

func _add_golem() -> void:
	var golem:=Sprite2D.new(); golem.name="ExamGolem"; golem.texture=GOLEM
	golem.scale=Vector2.ONE*(48.0/float(GOLEM.get_width())); golem.offset=Vector2(0,-float(GOLEM.get_height())/2.0); golem.position=_pos(GOLEM_CELL)
	if not _flag("ch01.exam_announced"): golem.modulate=Color(0.45,0.45,0.5)
	add_child(golem)
	places[GOLEM_CELL]=["boss","exam_construct"]; solids[GOLEM_CELL]=true

func _in_boss_zone(c: Vector2i) -> bool:
	return c.distance_to(GOLEM_CELL)<=1.0

func is_blocked() -> bool:
	return blocker.is_valid() and bool(blocker.call())

func _pos(c: Vector2i) -> Vector2: return Vector2(c.x*TILE+8,c.y*TILE+16)
func _view_top() -> int: return -3*TILE if INTERIORS.has(look_id) else 0 # interiors show the 3-row north wall
func _camera_target(world_pos: Vector2) -> Vector2:
	var viewport_size:=Vector2(480,270) if not is_inside_tree() else get_viewport_rect().size
	var half:=viewport_size/2.0
	var max_x:=map_size.x*TILE; var max_y:=map_size.y*TILE; var min_y:=_view_top()
	return Vector2(max_x/2.0 if max_x<=viewport_size.x else clampf(world_pos.x,half.x,max_x-half.x), (min_y+max_y)/2.0 if max_y-min_y<=viewport_size.y else clampf(world_pos.y,min_y+half.y,max_y-half.y))

func move_dir(direction: String) -> void:
	if walking or pending_transition or not is_instance_valid(leader) or is_blocked(): return
	match direction:
		"up": facing=Vector2i.UP
		"down": facing=Vector2i.DOWN
		"left": facing=Vector2i.LEFT
		"right": facing=Vector2i.RIGHT
	_face_sprites()
	var target:=cell+facing
	var cell_out=cell.x<0 or cell.y<0 or cell.x>=map_size.x or cell.y>=map_size.y
	var target_out=target.x<0 or target.y<0 or target.x>=map_size.x or target.y>=map_size.y
	if (target_out and not cell_out) or solids.has(target): return
	cell=target; history.push_front(cell); walking=true; elapsed=0.0; steps+=1
	if transitions.has(cell):
		pending_transition=true; transition_requested.emit(str(transitions[cell][0]),transitions[cell][1]); return
	var entered_boss_zone: bool = forest and places.has(GOLEM_CELL) and _flag("ch01.exam_announced") and _in_boss_zone(cell) and not _in_boss_zone(cell-facing)
	var encounter_rate: float = 0.25 if forest else 0.15 if area_id=="cave" else 0.0
	if not entered_boss_zone and encounter_rate>0.0 and steps%6==0 and randf()<encounter_rate: encounter.emit()
	var tween=create_tween(); tween.tween_property(leader,"position",_pos(cell),0.15)
	for i in range(followers.size()): tween.parallel().tween_property(followers[i],"position",_pos(history[min(i+1,history.size()-1)]),0.15)
	tween.finished.connect(func():
		walking=false
		if entered_boss_zone: interacted.emit("boss","exam_construct")
		moved.emit())

func complete_transition() -> void:
	walking=false; pending_transition=false; pending_elapsed=0.0; held_direction=""; queued_direction=""

func _face_sprites() -> void:
	var row=0 if facing==Vector2i.DOWN else 1 if facing==Vector2i.LEFT else 2 if facing==Vector2i.RIGHT else 3
	for sprite in party_sprites: sprite.region_rect=Rect2(16,row*24,16,24)
func interact() -> void:
	if is_blocked(): return
	var target:=cell+facing
	if places.has(target):
		var place:Array=places[target]; interacted.emit(str(place[0]),str(place[1]))
	elif forest and places.has(GOLEM_CELL) and _in_boss_zone(target): interacted.emit("boss","exam_construct")

func press_direction(d: String) -> void:
	held_direction=d; queued_direction=d

func _input(event: InputEvent) -> void:
	if is_blocked(): return
	for d in ["up","down","left","right"]:
		if event.is_action_pressed("ui_"+d): queued_direction=d

func _process(delta: float) -> void:
	idle_clock+=delta
	var step_idx:=int(idle_clock/0.16)%4
	if step_idx!=idle_step:
		idle_step=step_idx
		var idle_frame: int=[1,0,1,2][step_idx]
		if not walking:
			var prow=0 if facing==Vector2i.DOWN else 1 if facing==Vector2i.LEFT else 2 if facing==Vector2i.RIGHT else 3
			for sprite in party_sprites: if is_instance_valid(sprite): sprite.region_rect=Rect2(idle_frame*16,prow*24,16,24)
		for entry in npc_sprites:
			var ns: Sprite2D=entry.sprite
			if is_instance_valid(ns): ns.region_rect=Rect2(idle_frame*entry.cell.x,0,entry.cell.x,entry.cell.y)
	if is_instance_valid(leader):
		if is_instance_valid(camera): camera.position=_camera_target(leader.position)
	if walking and not pending_transition:
		elapsed+=delta
		if elapsed>0.6: walking=false
		var row=0 if facing==Vector2i.DOWN else 1 if facing==Vector2i.LEFT else 2 if facing==Vector2i.RIGHT else 3
		var frame=[1,0,1,2][int(elapsed/0.075)%4]
		for sprite in [leader]+followers: sprite.region_rect=Rect2(frame*16,row*24,16,24)
	if pending_transition:
		pending_elapsed+=delta
		if pending_elapsed>2.0: complete_transition()
	else: pending_elapsed=0.0
	if is_blocked():
		queued_direction=""
		return
	var direction=held_direction
	if direction.is_empty():
		if Input.is_action_pressed("ui_up"): direction="up"
		elif Input.is_action_pressed("ui_down"): direction="down"
		elif Input.is_action_pressed("ui_left"): direction="left"
		elif Input.is_action_pressed("ui_right"): direction="right"
	if direction.is_empty(): direction=queued_direction
	if not direction.is_empty() and not walking:
		queued_direction=""
		move_dir(direction)
	if Input.is_action_just_pressed("ui_accept"): interact()
