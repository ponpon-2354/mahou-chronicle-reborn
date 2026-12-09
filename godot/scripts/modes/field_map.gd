extends Node2D
signal interacted(kind: String, id: String)
signal encounter
signal transition_requested(area: String, spawn: Vector2i)
# Emitted when a step (not a transition) has finished; main checks the story triggers here.
signal moved

const CASTLE = preload("res://assets/tiles_castle_sfc.png")
const ACADEMY = preload("res://assets/tiles_academy_sfc.png")
const ARENA_ART = preload("res://assets/arena/arena_field.png") # painted by tools/gen_arena.py (slice 3.57)
const INTERIOR = preload("res://assets/tiles_interior_sfc.png")
# Slice 3.15: outdoor areas, the forest and the cave are painted from the exterior atlases. Only the
# drawing differs: solids, doors, places and NPCs are still computed here.
const PassView = preload("res://scripts/modes/pass_view.gd")
const FlightScene = preload("res://scripts/modes/flight_scene.gd")
const ExteriorAreas = preload("res://scripts/modes/exterior_areas.gd")
const ForestLayout = preload("res://scripts/modes/forest_layout.gd")
const TrekObstacles = preload("res://scripts/modes/trek_obstacles.gd")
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
	"basement": {"floor":"地下石 苔", "wall":"壁 地下の岩壁", "rug":"", "window":"", "banner":"旗 赤褐 炎", "windows":[], "rugs":[], "deco":[["松明",2],["松明",13]]},
	# 屋内訓練場 (slice 3.14). Outdoor areas do not use this table (exterior_areas.gd).
	"yard": {"floor":"土間", "wall":"壁 乱石積み", "rug":"", "window":"", "banner":"", "windows":[], "banners":[], "rugs":[], "deco":[]},
	# Slice 3.12 main building (本館). Grid maps take their look from honkan.json; "stairs" is the stair part.
	"lobby": {"floor":"大判石板 茶", "wall":"壁 大石積み 茶", "rug":"王宮の赤", "window":"窓とカーテン 青", "banner":"旗 赤 星", "stairs":"大理石階段", "windows":[3,8,22,27], "banners":[13,17], "deco":[["壁掛け織物 城",11],["肖像 白髭の学長",19]]},
	"corridor": {"floor":"木床 明", "wall":"壁 漆喰＋腰板", "rug":"", "window":"窓とカーテン 白", "banner":"旗 青 月", "windows":[5,18,31,44,57,70], "banners":[], "deco":[["風景画 山と湖",12],["風景画 麦畑",38],["風景画 森の小道",62]]},
	"classroom": {"floor":"石畳 灰", "wall":"壁 漆喰＋腰板", "rug":"夜空の青", "window":"窓とカーテン 青", "banner":"旗 青 月", "windows":[3,11], "banners":[7], "deco":[["肖像 帽子の学者",1]]},
	"hall_main": {"floor":"大判石板 灰", "wall":"壁 大石積み 灰", "rug":"王宮の赤", "window":"窓とカーテン 赤", "banner":"旗 赤 星", "windows":[3,10,20,27], "banners":[13,17], "deco":[["壁掛け織物 城",6],["壁掛け織物 魔法陣",23]]},
	"library": {"floor":"木床 赤褐", "wall":"壁 羽目板 明", "rug":"生成り草花", "window":"窓とカーテン 緑", "banner":"旗 緑 大樹", "stairs":"大理石階段", "windows":[4,12,20,28,36], "banners":[], "deco":[["肖像 黒髪の魔女",8]]},
	"lib_upper": {"floor":"木床 暗", "wall":"壁 羽目板 暗", "rug":"生成り草花", "window":"窓とカーテン 緑", "banner":"旗 緑 大樹", "windows":[6,18,30], "banners":[], "deco":[["壁棚 本",12]]},
	"north": {"floor":"石畳 茶", "wall":"壁 赤レンガ", "rug":"", "window":"角窓 昼", "banner":"旗 緑 大樹", "stairs":"石階段 上り", "windows":[4,26], "banners":[15], "deco":[]},
	"infirmary": {"floor":"大理石 白", "wall":"壁 漆喰 生成り", "rug":"", "window":"角窓 昼", "banner":"旗 白 本", "windows":[4,11], "banners":[], "deco":[["植物図",7]]},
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
	"tower": ["宝箱","本棚 細"],
	"basement": ["柱 暗木","柱 石","旗 赤褐 炎","木箱 林檎","木箱 芋","樽","大桶","横倒し酒樽","木箱 空","大桶","銭函"],
}
const WALKS = [preload("res://assets/sprites/sfc/hero_walk_sfc.png"), preload("res://assets/sprites/sfc/companion_m_walk_sfc.png"), preload("res://assets/sprites/sfc/companion_f_walk_sfc.png")]
const NPCS = {"teacher_m": preload("res://assets/sprites/sfc/npc_teacher_m_sfc.png"), "teacher_f": preload("res://assets/sprites/sfc/npc_teacher_f_sfc.png"), "headmaster": preload("res://assets/sprites/sfc/npc_headmaster_sfc.png"), "elena": preload("res://assets/sprites/sfc/npc_elena_sfc.png"), "teacher_mira": preload("res://assets/sprites/sfc/npc_teacher_mira_sfc.png"), "student_m": preload("res://assets/sprites/sfc/npc_student_m_sfc.png"), "student_f": preload("res://assets/sprites/sfc/npc_student_f_sfc.png"), "student_m2": preload("res://assets/sprites/sfc/npc_student_m2_sfc.png"), "student_f2": preload("res://assets/sprites/sfc/npc_student_f2_sfc.png"), "shopkeeper": preload("res://assets/sprites/sfc/npc_shopkeeper_sfc.png")}
const NPC_WALKS = {"teacher_m": preload("res://assets/sprites/sfc/npc_teacher_m_walk_sfc.png"), "teacher_f": preload("res://assets/sprites/sfc/npc_teacher_f_walk_sfc.png"), "headmaster": preload("res://assets/sprites/sfc/npc_headmaster_walk_sfc.png"), "elena": preload("res://assets/sprites/sfc/npc_elena_walk_sfc.png"), "teacher_mira": preload("res://assets/sprites/sfc/npc_teacher_mira_walk_sfc.png"), "student_m": preload("res://assets/sprites/sfc/npc_student_m_walk_sfc.png"), "student_f": preload("res://assets/sprites/sfc/npc_student_f_walk_sfc.png"), "student_m2": preload("res://assets/sprites/sfc/npc_student_m2_walk_sfc.png"), "gareth_unhooded": preload("res://assets/sprites/sfc/npc_gareth_unhooded_walk_sfc.png"), "student_f2": preload("res://assets/sprites/sfc/npc_student_f2_walk_sfc.png"), "shopkeeper": preload("res://assets/sprites/sfc/npc_shopkeeper_walk_sfc.png"), "madou_kikai": preload("res://assets/sprites/sfc/npc_madou_kikai_walk_sfc.png"), "student_luke": preload("res://assets/sprites/sfc/npc_student_luke_walk_sfc.png"), "student_m3": preload("res://assets/sprites/sfc/npc_student_m3_walk_sfc.png"), "student_f3": preload("res://assets/sprites/sfc/npc_student_f3_walk_sfc.png")}
# One sheet cell per frame (3 columns of steps x 4 rows of directions). Every figure stands on the bottom row of
# its cell; the art is wider than a tile and overlaps the neighbours (drawing only: cells and collision are 1 tile).
const CHAR_CELL := Vector2i(24,36)
const PARTY_CELL := Vector2i(32,43) # slice 3.90: the party trio uses Chiba-drawn 32x43 sheets
const NPC_CELL := {"headmaster": Vector2i(32,43), "student_m": Vector2i(32,43), "student_f": Vector2i(32,43), "student_m2": Vector2i(32,43), "student_f2": Vector2i(32,43), "student_luke": Vector2i(32,43), "student_m3": Vector2i(32,43), "student_f3": Vector2i(32,43), "teacher_m": Vector2i(32,43), "teacher_f": Vector2i(32,43), "teacher_mira": Vector2i(32,43), "elena": Vector2i(32,43), "gareth_unhooded": Vector2i(32,43)} # all other characters are CHAR_CELL
const CHEST := Vector2(0, -15) # from the feet; spell effects start and end here
const OBJECTS = {"desk": preload("res://assets/objects/desk.png"), "counter": preload("res://assets/objects/counter.png"), "pillar": preload("res://assets/objects/pillar.png"), "candelabra": preload("res://assets/objects/candelabra.png"), "banner": preload("res://assets/objects/banner.png"), "blackboard": preload("res://assets/objects/blackboard.png"), "bed_dq": preload("res://assets/objects/bed_dq.png"), "dresser": preload("res://assets/objects/dresser.png"), "mirror_stand": preload("res://assets/objects/mirror_stand.png"), "bookshelf_tall": preload("res://assets/objects/bookshelf_tall.png"), "chair": preload("res://assets/objects/chair.png"), "sink": preload("res://assets/objects/sink.png"), "jar": preload("res://assets/objects/jar.png"), "barrel": preload("res://assets/objects/barrel.png"), "crate": preload("res://assets/objects/crate.png"), "plant_pot": preload("res://assets/objects/plant_pot.png"), "table_set": preload("res://assets/objects/table_set.png"), "stove": preload("res://assets/objects/stove.png"), "lectern": preload("res://assets/objects/lectern.png"), "chest": preload("res://assets/objects/chest.png"), "rock": preload("res://assets/objects/rock.png"), "quest_board": preload("res://assets/objects/quest_board.png"), "mock_device": preload("res://assets/objects/mock_device.png")}
const GOLEM = preload("res://assets/sprites/ai/enemy_exam_construct_field.png") # the battle art, made small (slice 3.39)
const GOLEM_CELL := Vector2i(15,8) # in forest_heart (slice 3.40)
const BLACK_FANG = preload("res://assets/battle_sfc/enemies/enemy_black_fang.png") # the battle art, half size (slice 3.69b)
# Training cave (slice 3.19): three floors, laid out in cave_layout.gd.
const CaveLayout = preload("res://scripts/modes/cave_layout.gd")
const TILE := 16
# Chance of a battle every 6th step in the cave. 0.15 until slice 3.21: the three-floor cave of 3.19 made the
# round trip about 7.4 random battles, 0.10 makes it about 5.
const CAVE_ENCOUNTER_RATE := 0.10
# Slice 3.40: the forest is a long walk to the golem now (it was one open field at 0.25). 0.10 makes it about 2.5
# random battles on the way in, and the golem is still won after them (tests/sim_slice340.gd).
const FOREST_ENCOUNTER_RATE := 0.10
const FACE_ROWS := {"down":0, "left":1, "right":2, "up":3}
const SpellFx = preload("res://scripts/ui/spell_fx.gd")
# Doors between the grid maps (honkan.json, annex.json) and the legacy areas, written in both directions.
const LEGACY_LINKS := {
	"m1_lobby": {Vector2i(14,24): ["out_front", Vector2i(20,7)], Vector2i(15,24): ["out_front", Vector2i(20,7)], Vector2i(16,24): ["out_front", Vector2i(20,7)]},
	"m1_north": {Vector2i(15,10): ["basement", Vector2i(1,2)], Vector2i(14,1): ["out_yard", Vector2i(30,43)], Vector2i(15,1): ["out_yard", Vector2i(30,43)], Vector2i(16,1): ["out_yard", Vector2i(30,43)]},
	# 前庭: the lobby door, the tower (design No.5), and the cave door on the east edge (no place in the design yet).
	"out_front": {Vector2i(19,6): ["m1_lobby", Vector2i(15,23)], Vector2i(20,6): ["m1_lobby", Vector2i(15,23)], Vector2i(21,6): ["m1_lobby", Vector2i(15,23)],
		Vector2i(33,18): ["tower", Vector2i(6,11)], Vector2i(40,10): ["cave", Vector2i(1,26)]},
	# 校庭: the 裏大扉 to the north hall.
	"out_yard": {Vector2i(29,44): ["m1_north", Vector2i(15,2)], Vector2i(30,44): ["m1_north", Vector2i(15,2)], Vector2i(31,44): ["m1_north", Vector2i(15,2)],
		Vector2i(44,0): ["arena", Vector2i(14,12)], Vector2i(45,0): ["arena", Vector2i(14,12)], Vector2i(46,0): ["arena", Vector2i(14,12)]},
}
# Mock-battle arena: only the round floor is walkable. The look is one picture (ARENA_ART).
const ARENA_CENTER := Vector2(14.5,8.0)
const ARENA_FLOOR_RADIUS := 5.6
const VIEW_TILES := Vector2i(30, 16)
const MAPS := {
	"tower": {"size":Vector2i(16,13),"floor":19,"spawn":Vector2i(2,10),"transitions":{Vector2i(6,12):["out_front",Vector2i(33,19)]},"objects":[["chest",Vector2i(12,8),"chest","tower_chest"],["bookshelf_tall",Vector2i(3,1)]]},
	"basement": {"size":Vector2i(20,13),"floor":11,"spawn":Vector2i(2,2),"transitions":{Vector2i(0,2):["m1_north",Vector2i(15,9)]},"objects":[["pillar",Vector2i(5,4)],["pillar",Vector2i(14,4)],["banner",Vector2i(9,-1)],["crate",Vector2i(4,1)],["crate",Vector2i(5,1)],["barrel",Vector2i(7,1)],["jar",Vector2i(12,1)],["barrel",Vector2i(1,11)],["crate",Vector2i(2,11)],["jar",Vector2i(17,11)],["crate",Vector2i(18,11)]]},
	"arena": {"size":Vector2i(30,17),"floor":0,"spawn":Vector2i(14,11),"transitions":{Vector2i(14,13):["out_yard",Vector2i(45,1)]},"objects":[]},
	"forest": {"size":Vector2i(48,36),"floor":0,"spawn":Vector2i(24,34),"transitions":{Vector2i(24,35):["out_east",Vector2i(39,28)],Vector2i(24,0):["forest_deep",Vector2i(20,28)]},"objects":[]},
	"forest_deep": {"size":Vector2i(40,30),"floor":0,"spawn":Vector2i(20,28),"transitions":{Vector2i(20,29):["forest",Vector2i(24,1)],Vector2i(20,0):["forest_heart",Vector2i(15,22)]},"objects":[]},
	"forest_heart": {"size":Vector2i(30,24),"floor":0,"spawn":Vector2i(15,22),"transitions":{Vector2i(15,23):["forest_deep",Vector2i(20,1)]},"objects":[]},
	"trek_heart": {"size":Vector2i(36,28),"floor":0,"spawn":Vector2i(18,26),"transitions":{Vector2i(18,27):["trek_deep",Vector2i(22,1)]},"objects":[]},
	"trek_deep": {"size":Vector2i(44,32),"floor":0,"spawn":Vector2i(22,1),"transitions":{Vector2i(22,0):["trek_heart",Vector2i(18,26)],Vector2i(22,31):["trek_forest",Vector2i(24,1)]},"objects":[]},
	"trek_forest": {"size":Vector2i(48,36),"floor":0,"spawn":Vector2i(24,1),"transitions":{Vector2i(24,0):["trek_deep",Vector2i(22,30)],Vector2i(24,35):["forest_stream",Vector2i(24,1)]},"objects":[]},
	"forest_stream": {"size":Vector2i(48,36),"floor":0,"spawn":Vector2i(24,1),"transitions":{Vector2i(24,0):["trek_forest",Vector2i(24,34)],Vector2i(24,35):["forest_pass",Vector2i(24,1)]},"objects":[]},
	"forest_pass": {"size":Vector2i(48,36),"floor":0,"spawn":Vector2i(24,1),"transitions":{Vector2i(24,0):["forest_stream",Vector2i(24,34)]},"objects":[]},
	"cave": {"size":Vector2i(48,32),"floor":1,"spawn":Vector2i(1,26),"transitions":{Vector2i(0,26):["out_front",Vector2i(39,10)],Vector2i(41,2):["cave_b2",Vector2i(7,21)]},"objects":[["rock",Vector2i(12,23)],["rock",Vector2i(5,12)],["rock",Vector2i(8,5)],["rock",Vector2i(23,9)],["rock",Vector2i(28,13)],["rock",Vector2i(24,26)],["rock",Vector2i(29,23)],["rock",Vector2i(38,7)],["rock",Vector2i(43,6)],["rock",Vector2i(37,22)]]},
	"cave_b2": {"size":Vector2i(42,28),"floor":1,"spawn":Vector2i(7,21),"transitions":{Vector2i(5,20):["cave",Vector2i(43,3)],Vector2i(36,4):["cave_b3",Vector2i(6,19)]},"objects":[["rock",Vector2i(4,10)],["rock",Vector2i(17,15)],["rock",Vector2i(27,8)],["rock",Vector2i(23,24)],["rock",Vector2i(19,22)],["rock",Vector2i(37,8)],["rock",Vector2i(36,22)]]},
	"cave_b3": {"size":Vector2i(34,24),"floor":1,"spawn":Vector2i(6,19),"transitions":{Vector2i(4,18):["cave_b2",Vector2i(34,5)]},"objects":[["rock",Vector2i(11,10)],["rock",Vector2i(19,19)],["rock",Vector2i(24,15)],["rock",Vector2i(20,6)],["rock",Vector2i(28,6)]]}
}
var area_id := "out_front"
var look_id := "out_front" # INTERIORS key for the current area (honkan areas name their look in the data)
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
var _art_rects: Array[Rect2] = [] # what already stands against the north wall (pixels)
var npc_sprites: Array = [] # {sprite, cell} for idle stepping
# main sets this: area id -> placements for the students and ambient talk [kind, cell, art, tint] (ambient_talk.gd).
var npc_provider: Callable
var idle_clock := 0.0
var idle_step := -1
# Event staging (data/stages/*.json): named points for effects, and a camera held still above the talk window.
var stage_points: Dictionary = {}
var stage_camera_y := -1.0
# Event conversations (slice 3.21). The cast is the party plus event_actors plus the people who have spoken.
var event_running: Callable # main returns true while an event owns the map
var event_actors: Dictionary = {} # actor id -> {sprite, to (resting position), gone}
var cast_npcs: Array[Sprite2D] = []
var cast_points: Array[Vector2] = [] # other things the camera must keep above the talk window
var focus_id := "" # everyone looks at this one (the guide of the tour)
var fixed_facing := false # the scene sets every facing itself
var last_speaker: Sprite2D
var talk_partner: Sprite2D # the person the player is talking to outside events
const SPEAKERS := {"赤いスカーフの少年": "companion_m", "月の飾りの少女": "companion_f", "ミラ先生": "teacher_mira", "エレナ": "elena", "アルベルト": "headmaster",
	"丸顔の新入生": "student_m", "丸顔の生徒": "student_m", "店主": "shopkeeper", "すりむいた生徒": "student_m2", "おしゃべりな新入生": "student_f", "負けん気の強い生徒": "roy", "小声の生徒": "neri"}


# Legacy MAPS plus every grid area in data/maps/honkan.json (slice 3.12), annex.json (3.13) and dorm.json (3.14).
func _ensure_table() -> void:
	if not _table.is_empty(): return
	_table = MAPS.duplicate(true)
	# Read directly: the DataDB autoload is not reachable from a map that is set up before the tree is ready.
	for path in ["res://data/maps/honkan.json", "res://data/maps/annex.json", "res://data/maps/dorm.json"]:
		var records = JSON.parse_string(FileAccess.get_file_as_string(path))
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

func setup(area: Variant = "out_front", spawn: Vector2i = Vector2i(-1,-1)) -> void:
	y_sort_enabled = true
	_ensure_table()
	if area is bool: area_id = "forest" if area else "out_front"
	else: area_id = str(area)
	if not _table.has(area_id): area_id = "out_front"
	forest = ForestLayout.is_forest(area_id)
	var spec: Dictionary = _table[area_id]
	look_id = str(spec.get("look", area_id))
	map_size = spec.size
	cell = spec.spawn if spawn.x < 0 else spawn
	position = Vector2.ZERO
	for child in get_children(): remove_child(child); child.free()
	leader=null; camera=null; followers.clear(); history.clear(); party_sprites.clear(); npc_sprites.clear(); solids.clear(); places.clear(); transitions.clear(); pending_transition=false; walking=false; held_direction=""; queued_direction=""
	stage_points.clear(); stage_camera_y=-1.0
	event_actors.clear(); cast_npcs.clear(); cast_points.clear(); focus_id=""; fixed_facing=false; last_speaker=null; talk_partner=null
	# Nothing may show outside the map: trees and hedges of the outdoor edges lean over it, and a view that is
	# wider or taller than the map would show them in the black border (slice 3.18).
	RenderingServer.canvas_item_set_custom_rect(get_canvas_item(), true, Rect2(0, _view_top(), map_size.x*TILE, map_size.y*TILE-_view_top()))
	RenderingServer.canvas_item_set_clip(get_canvas_item(), true)
	_build_map()
	_add_transfer_device()
	var gs=_game_state()
	if forest and gs!=null: TrekObstacles.apply(self,area_id,gs.data.flags)
	if cell.x<0 or cell.y<0 or cell.x>=map_size.x or cell.y>=map_size.y or solids.has(cell): cell=spec.spawn
	space_pairs()
	call_deferred("_build_party_sprites")
	camera = Camera2D.new(); camera.name="Camera2D"; camera.position_smoothing_enabled=false; camera.limit_left=0; camera.limit_top=_view_top(); camera.limit_right=map_size.x*TILE; camera.limit_bottom=map_size.y*TILE; camera.position=_camera_target(_pos(cell)); add_child(camera); camera.call_deferred("make_current")
	set_process(true)

# Slice 3.34: the transfer devices. One flat magic circle per area on a walkable cell (no collision of its own);
# the party arrives on the cell south of it. Order and names are the order of the destination list.
const TRANSFER_AREAS := ["out_front", "out_west", "out_east", "out_yard", "out_dorm", "m1_lobby"]
const TRANSFER_NAMES := {"out_front": "前庭", "out_west": "西庭", "out_east": "東庭", "out_yard": "校庭", "out_dorm": "寮エリア", "m1_lobby": "本館大ロビー"}
const TRANSFER_CELLS := {"out_front": Vector2i(26,21), "out_west": Vector2i(14,33), "out_east": Vector2i(30,33), "out_yard": Vector2i(40,18), "out_dorm": Vector2i(32,43), "m1_lobby": Vector2i(10,17)}
static func transfer_arrival(area: String) -> Vector2i: return TRANSFER_CELLS[area] + Vector2i.DOWN
static var _transfer_tex: ImageTexture

static func _transfer_texture() -> ImageTexture:
	if _transfer_tex != null: return _transfer_tex
	var w := 40; var h := 24
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		for x in range(w):
			var dx := (x + 0.5 - w / 2.0) / (w / 2.0); var dy := (y + 0.5 - h / 2.0) / (h / 2.0)
			var r := sqrt(dx * dx + dy * dy)
			var col := Color(0, 0, 0, 0)
			if r <= 1.0:
				col = Color(0.3, 0.15, 0.65, 0.8) # the floor of the circle
				if r > 0.88: col = Color(0.1, 0.05, 0.25, 1.0) # outline
				elif r > 0.68: col = Color(0.6, 0.95, 1.0, 1.0) # outer ring (thick)
				elif r > 0.58: col = Color(0.14, 0.1, 0.3, 1.0)
				elif r > 0.4: col = Color(0.9, 0.7, 1.0, 1.0) # inner ring
				elif r < 0.2: col = Color(1.0, 1.0, 0.85, 1.0) # core
				# rune ticks between the rings
				var angle := fposmod(atan2(dy, dx), TAU / 8.0)
				if r > 0.4 and r <= 0.68 and angle < 0.12: col = Color(1.0, 0.95, 0.6, 1.0)
			img.set_pixel(x, y, col)
	_transfer_tex = ImageTexture.create_from_image(img)
	return _transfer_tex

func _add_transfer_device() -> void:
	if not TRANSFER_CELLS.has(area_id): return
	var at: Vector2i = TRANSFER_CELLS[area_id]
	places[at] = ["transfer", area_id]
	var dev := Sprite2D.new(); dev.name = "TransferDevice"; dev.texture = _transfer_texture()
	dev.position = Vector2(at.x * TILE + 8, at.y * TILE + 6) # flat on the floor; y-sort puts the party in front of it
	# Interior floors are tiles at z -2 and the exterior ground is one y-sorted layer far back at z 0, so the circle
	# sits just above the floor in both (slice 3.35: at z -1 over an exterior it was hidden under the ground).
	dev.z_index = 0 if ExteriorAreas.handles(area_id) else -1
	add_child(dev)
	if is_inside_tree():
		var pulse := dev.create_tween().set_loops()
		pulse.tween_property(dev, "modulate", Color(1.3, 1.3, 1.4), 0.8); pulse.tween_property(dev, "modulate", Color(0.9, 0.9, 1.0), 0.8)

# The column of light and the sparkles of a transfer, at a cell. going_out: the party fades into it; otherwise it
# fades away from the arrived party. Returns the tween; the effect frees itself.
func play_transfer_fx(at: Vector2i, going_out: bool) -> Tween:
	var fx := Node2D.new(); fx.name = "TransferFx"; fx.z_index = 200; fx.position = _pos(at); add_child(fx)
	var column := Polygon2D.new()
	column.polygon = PackedVector2Array([Vector2(-9, 0), Vector2(9, 0), Vector2(9, -90), Vector2(-9, -90)])
	column.vertex_colors = PackedColorArray([Color(0.7, 0.95, 1.0, 0.9), Color(0.7, 0.95, 1.0, 0.9), Color(0.7, 0.95, 1.0, 0.0), Color(0.7, 0.95, 1.0, 0.0)])
	var mat := CanvasItemMaterial.new(); mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD; column.material = mat
	column.scale = Vector2(0.1, 0.1) if going_out else Vector2(1.0, 1.0)
	column.modulate.a = 0.0 if going_out else 1.0
	fx.add_child(column)
	var tween := create_tween().set_parallel(true)
	if going_out:
		tween.tween_property(column, "scale", Vector2(1.0, 1.0), 0.35)
		tween.tween_property(column, "modulate:a", 1.0, 0.35)
		for sprite in party_sprites: if is_instance_valid(sprite): tween.tween_property(sprite, "modulate:a", 0.0, 0.5).set_delay(0.2)
	else:
		tween.tween_property(column, "scale:x", 0.1, 0.6).set_delay(0.15)
		tween.tween_property(column, "modulate:a", 0.0, 0.6).set_delay(0.15)
	var rng := RandomNumberGenerator.new(); rng.seed = at.x * 131 + at.y
	for i in range(10):
		var spark := ColorRect.new(); spark.size = Vector2(2, 2); spark.color = Color(1.0, 0.97, 0.7) if i % 2 == 0 else Color(0.7, 0.95, 1.0)
		spark.position = Vector2(rng.randf_range(-10, 8), rng.randf_range(-14, 0)); fx.add_child(spark)
		var delay := rng.randf_range(0.0, 0.35)
		tween.tween_property(spark, "position:y", spark.position.y - rng.randf_range(30, 70), 0.55).set_delay(delay)
		tween.tween_property(spark, "modulate:a", 0.0, 0.25).set_delay(delay + 0.3)
	tween.chain().tween_callback(fx.queue_free)
	return tween

# Slice 3.46: who walks along has changed on this map (a scene brings the companions in).
func rebuild_party() -> void:
	_build_party_sprites()

func _build_party_sprites() -> void:
	for s in party_sprites: if is_instance_valid(s): s.free()
	party_sprites.clear(); followers.clear(); history.clear(); leader=null
	var gs=_game_state()
	if gs==null: return
	var count := 0
	for i in range(3):
		if not gs.data.is_present(i): continue
		var sprite := Sprite2D.new(); sprite.texture=WALKS[i]; sprite.region_enabled=true; sprite.region_rect=Rect2(PARTY_CELL.x,PARTY_CELL.y,PARTY_CELL.x,PARTY_CELL.y); sprite.offset=_feet_offset(PARTY_CELL); sprite.position=_pos(cell); add_child(sprite)
		party_sprites.append(sprite)
		if i == 0: leader=sprite
		else: followers.append(sprite)
		count += 1
	# The trail behind the leader, one cell per entry; where a cell is a wall or a doorway the trail shares the cell.
	history.append(cell)
	for k in range(int(ceil(FOLLOW_GAP * maxi(count - 1, 0))) + 2):
		var ahead: Vector2i = history.back()
		history.append(ahead - facing if _is_open(ahead - facing) else ahead)
	for i in range(followers.size()): followers[i].position = _trail_pos(i)
	if leader: move_child(leader,-1) # drawn on top when someone shares the cell

# Where follower i stands: FOLLOW_GAP*(i+1) cells back along the path the leader walked (history[0] = leader's cell).
func _trail_pos(i: int) -> Vector2:
	var t := FOLLOW_GAP * (i + 1)
	var lo := int(floor(t))
	var last := history.size() - 1
	return _pos(history[mini(lo, last)]).lerp(_pos(history[mini(lo + 1, last)]), t - lo)

func _is_open(c: Vector2i) -> bool:
	return c.x>=0 and c.y>=0 and c.x<map_size.x and c.y<map_size.y and not solids.has(c) and not (_table[area_id].transitions as Dictionary).has(c)

func _build_map() -> void:
	var spec: Dictionary=_table[area_id]
	var exterior: bool = ExteriorAreas.handles(area_id)
	if spec.has("grid"):
		if exterior: _build_exterior_grid_map(spec)
		else: _build_grid_map(spec)
		return
	for y in range(map_size.y):
		for x in range(map_size.x):
			var c:=Vector2i(x,y); var tile_index=int(spec.floor)
			if forest:
				tile_index=6
				for rect in ForestLayout.FLOORS[area_id].floor:
					if rect.has_point(c): tile_index=0
				for rect in ForestLayout.FLOORS[area_id].water:
					if rect.has_point(c): tile_index=12
			elif x==0 or y==0 or x==map_size.x-1 or y==map_size.y-1: tile_index=2
			if area_id=="basement" and Vector2i(x,y)==Vector2i(0,2): tile_index=6
			if CaveLayout.is_cave(area_id):
				tile_index=2
				for rect in CaveLayout.FLOORS[area_id].floor:
					if rect.has_point(c): tile_index=1
				for rect in CaveLayout.FLOORS[area_id].water:
					if rect.has_point(c): tile_index=13
			if (spec.transitions as Dictionary).has(c):
				var destination:=str(spec.transitions[c][0])
				if area_id=="basement" and destination=="m1_north": tile_index=6
				elif area_id=="tower" and destination=="out_front": tile_index=23
				else: tile_index=5
				if destination=="cave" or CaveLayout.is_cave(area_id): tile_index=23
			if area_id=="arena": tile_index=0 if Vector2(c).distance_to(ARENA_CENTER)<ARENA_FLOOR_RADIUS else 2
			# Doors and stairs of the tower and the basement use the interior atlas too (slice 3.16);
			# only the sealed door (castle 21) keeps its castle artwork.
			if not exterior:
				if INTERIORS.has(area_id) and (spec.transitions as Dictionary).has(c):
					_legacy_link(c, str(spec.transitions[c][0]))
				elif INTERIORS.has(area_id) and tile_index!=21:
					_interior_tile(c,tile_index)
				elif area_id!="arena":
					_add_tile(CASTLE,tile_index,c)
			var blocked=tile_index in [6,12] if forest else tile_index in [2,3,4,13,15,16,20,21]
			if blocked and not (spec.transitions as Dictionary).has(c): solids[c]=true
	if area_id=="arena": _build_arena_art()
	_art_rects.clear()
	if INTERIORS.has(look_id): _build_north_wall()
	for key in spec.transitions: transitions[key]=spec.transitions[key]
	# Slice 3.77d: the trek has its own areas now, so the entrance area no longer needs a crash-time detour.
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
		if exterior: obj.free() # the cave rocks are drawn by exterior_areas.gd
		else: add_child(obj)
		# Wall hangings (objects on row -1) hang from the wall base; everything else stands on its footprint.
		var base_row:=at.y+footprint.y
		if INTERIORS.has(area_id) and at.y<0: base_row=at.y+1
		if not exterior:
			obj.position=Vector2((at.x+float(footprint.x)/2.0)*TILE, base_row*TILE)
			obj.offset=Vector2(0,-shown.y/2.0)
		if kind!="banner":
			for oy in range(footprint.y):
				for ox in range(footprint.x): solids[at+Vector2i(ox,oy)]=true
		if entry.size()>2:
			for oy in range(footprint.y):
				for ox in range(footprint.x): places[at+Vector2i(ox,oy)]=[str(entry[2]),str(entry[3])]
	if exterior: ExteriorAreas.paint(self, area_id, spec, map_size, solids)
	for entry in _npcs_for(spec): _add_npc(str(entry[0]),entry[1],str(entry[2]) if entry.size()>2 else "",entry[3] if entry.size()>3 else Color.WHITE,str(entry[4]) if entry.size()>4 else "")
	if area_id=="forest_heart":
		if not _flag("ch01.exam.passed"): _add_golem()
	if area_id=="basement":
		places[Vector2i(17,0)]=["npc","sealed_door"]
		_wall_art("鉄扉", 17*TILE+8, TILE, 36.0)

# Tower: a door in the south wall. Basement: the stone stairs up to the north hall.
func _legacy_link(c: Vector2i, destination: String) -> void:
	_part_tile(INTERIORS[area_id].floor, Vector2i(posmod(c.x,4), posmod(c.y,4)), c)
	if destination == "m1_north": _part_tile("石階段 上り", Vector2i(0,1), c)
	else: _edge_door(c)

# Grid maps (slice 3.12). Glyphs: # wall, D link (door or stairs), = stairs, : rug, @ arrival, . floor,
# T B S P W M solid furniture (art comes from the object list), C walkable decor. See tools/gen_honkan.py.
const SOLID_GLYPHS := "TBSPWMHabc"
func _build_grid_map(spec: Dictionary) -> void:
	var look: Dictionary = INTERIORS[look_id]
	var rugs := {}
	var stairs := {}
	for y in range(map_size.y):
		for x in range(map_size.x):
			var c := Vector2i(x,y)
			if _rug_at(spec.grid, c): rugs[c] = true
			elif _glyph(spec.grid, c) == "=" or (_glyph(spec.grid, c) == "@" and _glyph(spec.grid, c+Vector2i.LEFT) == "=" and _glyph(spec.grid, c+Vector2i.RIGHT) == "="): stairs[c] = true
	for y in range(map_size.y):
		for x in range(map_size.x):
			var c := Vector2i(x,y)
			var g := _glyph(spec.grid, c)
			if g == "#":
				_wall_cell(c, look)
				solids[c] = true
				continue
			# The floor goes under everything: rugs and furniture have see-through corners.
			_part_tile(look.floor, Vector2i(posmod(x,4), posmod(y,4)), c)
			if SOLID_GLYPHS.contains(g): solids[c] = true
	for c in rugs: _rug_cell(c, rugs, look.rug)
	for c in stairs: _stair_cell(c, stairs, str(look.get("stairs", "木階段")))
	for key in spec.transitions: transitions[key] = spec.transitions[key]
	_art_rects.clear()
	for p in spec.places: places[Vector2i(int(p[0]), int(p[1]))] = [str(p[2]), str(p[3])]
	_build_doors(spec, look)
	for obj in spec.objects: _draw_art(str(obj.art), Vector2i(int(obj.at[0]), int(obj.at[1])), int(obj.w), int(obj.h))
	_build_north_wall()
	if area_id == "d1_203": _add_bed_marker(Vector2i(1,2))
	for entry in _npcs_for(spec): _add_npc(str(entry[0]), entry[1], str(entry[2]) if entry.size() > 2 else "", entry[3] if entry.size() > 3 else Color.WHITE, str(entry[4]) if entry.size() > 4 else "")

func _glyph(grid: Array, c: Vector2i) -> String:
	return str(grid[c.y])[c.x] if c.y >= 0 and c.y < grid.size() and c.x >= 0 and c.x < str(grid[c.y]).length() else "#"

# A rug runs on under arrival cells and furniture that stand inside it, so it keeps its shape.
func _rug_at(grid: Array, c: Vector2i) -> bool:
	var g := _glyph(grid, c)
	if g == ":": return true
	if not "@TBSPCMabc".contains(g): return false
	return (_glyph(grid, c+Vector2i.LEFT) == ":" and _glyph(grid, c+Vector2i.RIGHT) == ":") or (_glyph(grid, c+Vector2i.UP) == ":" and _glyph(grid, c+Vector2i.DOWN) == ":")

# Side and south walls repeat one row of the wall art. Panelled walls have a seam in that row, which read as a
# comb of broken tiles, so they use a plain wall there.
const SIDE_WALLS := {"壁 漆喰＋腰板": "壁 漆喰 生成り", "壁 木骨漆喰": "壁 漆喰 生成り"}
func _wall_cell(c: Vector2i, look: Dictionary) -> void:
	var side: bool = c.x == 0 or c.x == map_size.x-1 or c.y == map_size.y-1
	if c.y > 0 and side: _part_tile(str(SIDE_WALLS.get(look.wall, look.wall)), Vector2i(posmod(c.x,3),1), c)
	else: _part_tile(look.wall, Vector2i(posmod(c.x,3), 2 if c.y == 0 else 1), c)

# One cell of a flight of stairs: left rail, steps, right rail. Parts are 32 or 48px wide; a column past the
# part would show whatever is next to it on the sheet.
func _stair_cell(c: Vector2i, cells: Dictionary, part_name: String, shade := 1.0) -> void:
	var cols := int(InteriorArt.part(part_name).rect.size.x) / TILE
	var left := cells.has(c+Vector2i.LEFT); var right := cells.has(c+Vector2i.RIGHT)
	var col := 0 if not left else cols-1 if not right else mini(1, cols-1)
	_part_tile(part_name, Vector2i(col, 1), c).modulate = Color(shade, shade, shade)

# True when the link at c is a staircase: "=" beside it here or beside its other end.
func _is_stairs(c: Vector2i) -> bool:
	if _beside_stairs(area_id, c): return true
	var dest := str(transitions[c][0])
	var back: Dictionary = _table.get(dest, {}).get("transitions", {})
	for t in back:
		if str(back[t][0]) == area_id and _beside_stairs(dest, t): return true
	return false

func _beside_stairs(area: String, c: Vector2i) -> bool:
	var grid: Array = _table[area].get("grid", [])
	if grid.is_empty() or ExteriorAreas.handles(area): return false
	for x in [-1,0,1]:
		for y in [-1,0,1]:
			if _glyph(grid, c+Vector2i(x,y)) == "=": return true
	return false

# Link cells (slice 3.18). Before, every link cell was the same 16px door tile, so the top of a staircase looked
# like a row of little doors. Now stairs are steps, a doorway in a north wall is a full-size door, and a
# doorway in a side or south wall keeps the small door. Every room door also gets a name plate (a "sign").
func _build_doors(spec: Dictionary, look: Dictionary) -> void:
	for c: Vector2i in transitions:
		if transitions.has(c+Vector2i.LEFT): continue # drawn with the first cell of its run
		var run := 1
		while transitions.has(c+Vector2i(run,0)): run += 1
		var middle := (float(c.x)+float(run)/2.0)*TILE
		var north: bool = _glyph(spec.grid, c+Vector2i.UP) == "#" and c.y < map_size.y-1 and not c.x in [0, map_size.x-1]
		if _is_stairs(c):
			var cells := {}
			for i in range(run): cells[c+Vector2i(i,0)] = true
			if north and c.y > 1 and c.y < map_size.y-2 and run == 3: # a grand staircase ends in an open archway
				for cell_ in cells: _stair_cell(cell_, cells, str(look.get("stairs", "木階段")))
				_wall_art("アーチ通路", middle, (c.y+1)*TILE, 48.0)
			elif not north and _arrival(c).y > c.y: # a free-standing flight going up, climbed from below
				var part := InteriorArt.part("木階段 手すり付")
				_art_sprite(part.tex, part.rect, Vector2(middle-24.0, (c.y+1)*TILE), Vector2(0,-48))
			else: # steps that go down (or up into the wall): darker at the far end
				var wide := cells.duplicate()
				for side in [c+Vector2i.LEFT, c+Vector2i(run,0)]:
					if _glyph(spec.grid, side) == "=": wide[side] = true
				for cell_ in wide: _stair_cell(cell_, wide, "木階段 手すり付" if wide.size() > 1 else "地下への階段", 0.55 if wide.size() > 1 else 1.4)
			continue
		if north:
			if run >= 3: _wall_art("大アーチ両開き", middle, (c.y+1)*TILE, 48.0)
			else: _wall_art("木の扉", middle, (c.y+1)*TILE, 36.0)
		elif run >= 3:
			var big := InteriorArt.part("両開き扉")
			_art_sprite(big.tex, Rect2(big.rect.position+Vector2(0,20), Vector2(48,16)), Vector2(c.x*TILE, (c.y+1)*TILE), Vector2(0,-16))
		else:
			for i in range(run): _edge_door(c+Vector2i(i,0))
		_add_plate(spec, c, run, middle, north)

# A one-cell door in a side or south wall (slice 3.16): the wooden door of the atlas seen from inside the room, so
# only the lintel and the foot of the frame show. Both jambs are kept and the middle is cut out; nothing is scaled.
func _edge_door(c: Vector2i) -> void:
	var part := InteriorArt.trimmed("木の扉")
	var height := 24.0 if c.x == 0 or c.x == map_size.x-1 else 16.0
	var foot := height - 8.0
	_sliced(part, Rect2(c.x*TILE, (c.y+1)*TILE-height, TILE, height), (c.y+1)*TILE, [[0.0, 8.0], [part.rect.size.y-foot, foot]])

# Where you stand after coming back through the link at c (c itself when the far side has no way back).
func _arrival(c: Vector2i) -> Vector2i:
	var back: Dictionary = _table.get(str(transitions[c][0]), {}).get("transitions", {})
	for t in back:
		if str(back[t][0]) == area_id and Vector2(back[t][1]-c).length() <= 2.0: return back[t][1]
	return c

# Art standing in the wall, centred on x with its bottom at y; remembered so that hangings keep clear of it.
func _wall_art(part_name: String, x: float, y: float, width: float) -> void:
	var part := InteriorArt.trimmed(part_name)
	_art_sprite(part.tex, part.rect, Vector2(x-part.rect.size.x/2.0, y), Vector2(0,-part.rect.size.y))
	_art_rects.append(Rect2(x-width/2.0, y-part.rect.size.y, width, part.rect.size.y))

# Name plate of a room door: on the wall above a north door, beside a south door. Examined from the wall cell
# to the right of the door (the door itself is walked through).
func _add_plate(spec: Dictionary, c: Vector2i, run: int, middle: float, north: bool) -> void:
	var dest := str(transitions[c][0])
	if c.x == 0 or c.x == map_size.x-1: return
	var at := c+Vector2i(run,0)
	if _glyph(spec.grid, at) == "#" and not places.has(at): places[at] = ["sign", dest]
	var number := dest.trim_prefix("d1_") if dest.begins_with("d1_") and dest.trim_prefix("d1_").is_valid_int() else ""
	if _glyph(spec.grid, at) != "#" or not (north or number != ""): return
	var tex := _plate_texture(number)
	var plate := Sprite2D.new(); plate.texture = tex; plate.centered = false; plate.z_index = 1
	var size := tex.get_size()
	plate.position = Vector2(floorf(middle-size.x/2.0), (c.y+1)*TILE-45.0-size.y) if north else Vector2(at.x*TILE, c.y*TILE+3)
	if north: _art_rects.append(Rect2(plate.position, size))
	add_child(plate)

const DIGITS := ["111101101101111","010110010010111","111001111100111","111001111001111","101101111001001","111100111001111","111100111101111","111001001001001","111101111101111","111101111001111"]
static var _plates: Dictionary = {}
# A brass plate with a 3x5 pixel number ("" = two lines of engraving).
static func _plate_texture(number: String) -> Texture2D:
	if _plates.has(number): return _plates[number]
	var img := Image.create(maxi(11, number.length()*4+5), 11, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.14,0.11,0.15)); img.fill_rect(Rect2i(1,1,img.get_width()-2,9), Color(0.93,0.78,0.38))
	var ink := Color(0.2,0.1,0.06)
	if number == "":
		img.fill_rect(Rect2i(3,4,img.get_width()-6,1), ink); img.fill_rect(Rect2i(3,6,img.get_width()-6,1), ink)
	for i in range(number.length()):
		var bits: String = DIGITS[int(number[i])]
		for k in range(15):
			if bits[k] == "1": img.set_pixel(3+i*4+k%3, 3+k/3, ink)
	_plates[number] = ImageTexture.create_from_image(img)
	return _plates[number]

# A gold arrow bobbing over the hero's own bed (room 203).
func _add_bed_marker(at: Vector2i) -> void:
	var img := Image.create(11, 8, false, Image.FORMAT_RGBA8)
	for y in range(7):
		for x in range(11):
			if absi(x-5) <= 5-y: img.set_pixel(x, y, Color(1.0,0.85,0.2))
			elif absi(x-5) == 6-y: img.set_pixel(x, y, Color(0.2,0.1,0.06))
	var mark := Sprite2D.new(); mark.name = "BedMarker"; mark.texture = ImageTexture.create_from_image(img); mark.z_index = 2
	mark.position = Vector2(at.x*TILE+8, at.y*TILE-9); add_child(mark)
	if is_inside_tree():
		var tween := mark.create_tween().set_loops()
		tween.tween_property(mark, "position:y", mark.position.y+3.0, 0.4); tween.tween_property(mark, "position:y", mark.position.y, 0.4)

# Outdoor grid maps: the same collision, links, places and NPCs as _build_grid_map, drawn from the
# exterior atlases. The object list of the data only matters for the old placeholder look.
func _build_exterior_grid_map(spec: Dictionary) -> void:
	for y in range(map_size.y):
		var row: String = spec.grid[y]
		for x in range(map_size.x):
			if row[x] == "#" or SOLID_GLYPHS.contains(row[x]): solids[Vector2i(x,y)] = true
	for key in spec.transitions: transitions[key] = spec.transitions[key]
	for p in spec.places: places[Vector2i(int(p[0]), int(p[1]))] = [str(p[2]), str(p[3])]
	ExteriorAreas.paint(self, area_id, spec, map_size, solids)
	for entry in _npcs_for(spec): _add_npc(str(entry[0]), entry[1], str(entry[2]) if entry.size() > 2 else "", entry[3] if entry.size() > 3 else Color.WHITE, str(entry[4]) if entry.size() > 4 else "")

# Furniture that can be drawn at any width: both ends are kept and the middle is cut out or repeated.
const STRETCH := ["長食卓", "配膳カウンター", "角カウンター", "調理台", "長椅子", "長机", "高本棚", "本棚", "薬品棚", "薬草棚", "薬棚", "陳列棚", "食料棚", "石の浴槽", "脱衣棚", "寮机", "教師机", "生徒机", "箪笥", "閲覧机", "作業台", "巻物の大棚", "校長の重厚机", "副校長の机"]

# Stretching these would repeat the lamp, candles or spout in their middle.
const WHOLE_IF_WIDER := ["閲覧机", "長食卓", "石の浴槽", "副校長の机"]

# Furniture on a w x h block of cells, bottom edge on the bottom row. Art is never cut off at the edge of the
# block (slice 3.18): stretchable art fills the block exactly, other art is repeated only as often as it fits
# whole (evenly spaced, at least once), beds and pillars are shortened in the middle.
func _draw_art(art_name: String, at: Vector2i, w: int, h: int) -> void:
	var part := InteriorArt.trimmed(art_name)
	if part.is_empty():
		push_error("field_map: unknown art '%s'" % art_name)
		return
	var size: Vector2 = part.rect.size
	var run_w := float(w * TILE)
	var left := float(at.x * TILE)
	var bottom := float((at.y + h) * TILE)
	var wall_side: bool = at.x <= 1 or at.x + w >= map_size.x - 1
	if art_name.begins_with("寝台") and w == 1:
		# headboard, pillow, blanket and footboard, each shortened
		_sliced(part, Rect2(left - 2.0, bottom - 40.0, 20.0, 40.0), bottom, [[0.0, 7.0], [14.0, 10.0], [29.0, 17.0], [size.y - 6.0, 6.0]])
	elif art_name.begins_with("柱"):
		_sliced(part, Rect2(left + run_w / 2.0 - size.x / 2.0, bottom - 46.0, size.x, 46.0), bottom)
	elif art_name.begins_with("箪笥") and w == 1:
		_sliced(part, Rect2(left - 2.0, bottom - 26.0, 20.0, 26.0), bottom)
	elif w == 1 and h >= 3 and art_name.begins_with("本棚"): # a row of cases along a side wall
		var stacks := maxi(1, roundi(float(h * TILE) / 56.0))
		for j in range(stacks):
			var foot := bottom - float(h * TILE) * float(stacks - 1 - j) / float(stacks)
			_whole(part, left + run_w / 2.0, foot)
	elif art_name == "角カウンター": # low enough to see who stands behind it
		var parts := maxi(1, roundi(run_w / size.x))
		for i in range(parts): _sliced(part, Rect2(left + run_w * float(i) / float(parts), bottom - 25.0, run_w / float(parts), 25.0), bottom)
	elif run_w > size.x and WHOLE_IF_WIDER.any(func(n): return art_name.begins_with(n)):
		var fit := maxi(1, floori(run_w / size.x))
		for i in range(fit): _whole(part, left + run_w * (float(i) + 0.5) / float(fit), bottom)
	elif STRETCH.any(func(n): return art_name.begins_with(n)) and (w > 1 or not wall_side or size.x <= 20.0) and not (w == 1 and art_name == "本棚 細"):
		var pieces := maxi(1, roundi(run_w / size.x))
		for i in range(pieces):
			var x0 := floorf(run_w * float(i) / float(pieces))
			var x1 := floorf(run_w * float(i + 1) / float(pieces))
			_sliced(part, Rect2(left + x0, bottom - size.y, x1 - x0, size.y), bottom)
	else:
		var copies := maxi(1, floori((run_w + 2.0) / size.x))
		if w == 1: copies = 1
		for i in range(copies): _whole(part, left + run_w * (float(i) + 0.5) / float(copies), bottom)

func _whole(part: Dictionary, middle: float, bottom: float) -> void:
	var size: Vector2 = part.rect.size
	var pos := Vector2(clampf(floorf(middle - size.x / 2.0), 0.0, map_size.x * TILE - size.x), bottom)
	_art_rects.append(Rect2(pos - Vector2(0, size.y), size))
	_art_sprite(part.tex, part.rect, pos, Vector2(0, -size.y))

# Draws a part into `box`: the two ends (left / right, top / bottom) stay, the middle is cut out or repeated.
func _sliced(part: Dictionary, box: Rect2, bottom: float, rows: Array = []) -> void:
	_art_rects.append(box)
	var r: Rect2 = part.rect
	var spans_x := _spans(r.size.x, box.size.x)
	# vertically the top keeps two thirds (a bed's pillow, a pillar's capital)
	var spans_y: Array = rows if not rows.is_empty() else [[0.0, r.size.y]]
	if rows.is_empty() and box.size.y < r.size.y:
		var head := floorf(box.size.y * 0.6)
		spans_y = [[0.0, head], [r.size.y - (box.size.y - head), box.size.y - head]]
	var y := box.position.y
	for sy in spans_y:
		var x := box.position.x
		for sx in spans_x:
			_art_sprite(part.tex, Rect2(r.position + Vector2(sx[0], sy[0]), Vector2(sx[1], sy[1])), Vector2(x, bottom), Vector2(0, y - bottom))
			x += sx[1]
		y += sy[1]

# [source offset, length] pieces that cover `want` pixels from a strip of `have` pixels.
func _spans(have: float, want: float) -> Array:
	var first := floorf(minf(have, want) / 2.0)
	var last := minf(have, want) - first
	var out := [[0.0, first]]
	var gap := want - have
	while gap > 0.0:
		var piece := minf(gap, floorf(have / 2.0))
		out.append([floorf((have - piece) / 2.0), piece])
		gap -= piece
	out.append([have - last, last])
	return out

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

func _build_arena_art() -> void:
	var art:=Sprite2D.new(); art.name="ArenaArt"; art.texture=ARENA_ART; art.centered=false; art.z_index=-2; add_child(art)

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
	tile.position=_pos(c)+Vector2(0,-8); tile.z_index=-2; add_child(tile)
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
	var wanted: Array = [] # [part, cell x] in order of importance
	for entry in look.get("deco",[]): wanted.append([str(entry[0]), int(entry[1])])
	for x in look.get("banners",[]): wanted.append([str(look.banner), int(x)])
	for x in look.windows: wanted.append([str(look.window), int(x)])
	# The table is written for one room size but shared by many rooms: rooms that are wider repeat the pattern,
	# and _wall_hanging drops what a narrower room has no space for.
	var period := 0
	for e in wanted: period = maxi(period, int(e[1]) + 5)
	var repeats := 1 if period == 0 else maxi(1, ceili(float(map_size.x) / float(period)))
	for k in range(repeats):
		for e in wanted: _wall_hanging(e[0], int(e[1]) + k * period)

# A hanging picture or window, bottom on the wall base (row 0 top). It must fit inside the wall and stay clear
# of doors, tall furniture and the other hangings; it may move up to 3 cells, otherwise it is left out.
func _wall_hanging(part_name: String, x: int) -> void:
	if part_name=="": return
	var part:=InteriorArt.trimmed(part_name)
	var size: Vector2 = part.rect.size
	for shift in [0,1,-1,2,-2,3,-3]:
		var box := Rect2(Vector2((x+shift)*TILE, -size.y-4.0), size)
		if box.position.x < 4 or box.end.x > map_size.x*TILE-4: continue
		if _art_rects.any(func(r: Rect2): return r.grow(2.0).intersects(box)): continue
		_art_rects.append(box)
		var hang:=Sprite2D.new(); hang.name="Hanging"; hang.texture=part.tex; hang.region_enabled=true; hang.region_rect=part.rect
		hang.centered=false; hang.position=Vector2(box.position.x, 0); hang.offset=Vector2(0, box.position.y); add_child(hang, true)
		return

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

# People who come and go with the story. In a data file so that tools/validate.py can check their cells.
static var _scripted: Array = []
static func scripted_people() -> Array:
	if _scripted.is_empty(): _scripted = JSON.parse_string(FileAccess.get_file_as_string("res://data/npc/scripted.json"))
	return _scripted

# Static NPCs plus the ones that depend on story progress.
var with_people := true # tests turn this off to read the bare collision
func _npcs_for(spec: Dictionary) -> Array:
	if not with_people: return []
	var list: Array = spec.get("npcs",[]).duplicate()
	if npc_provider.is_valid(): list.append_array(npc_provider.call(area_id))
	var gs=_game_state()
	var tournament_active := _flag("ch01.tm_selected") and not _flag("ch01.tournament_done")
	var year_end_exam_active := _flag("ch01.bond_done") and not _flag("ch01.year1_done")
	if area_id=="arena" and (tournament_active or year_end_exam_active):
		# Slice 3.63a: no student sprites on the stands; the crowd is part of the painted picture.
		list.append(["teacher_mira", Vector2i(14,5), "teacher_mira"])
	var day: int = 1 if gs==null else int(gs.data.day)
	var toured := _flag("ch01.tour_done")
	# Slice 3.21: Mira is in a classroom only for a class. Between the lesson and the briefing the class has not
	# ended yet; the other classroom scenes stage her themselves. With no class due she is in the teachers' room.
	var brief_pending := _flag("ch01.lesson_done") and not _flag("ch01.practical_briefed")
	var away := brief_pending or (day>=2 and not _flag("ch01.lesson_done")) or (_flag("ch01.practical_briefed") and not _flag("ch01.cave_done")) \
		or (_flag("ch01.cave_done") and not _flag("ch01.free_started") and not _flag("ch01.exam_announced")) or (_flag("ch01.exam.passed") and not _flag("ch01.report_done"))
	var now := {"day1": day==1, "ceremony": not toured, "after_ceremony": toured, "mira_office": toured and not away, "mira_brief": brief_pending,
		"before_lesson": day>=2 and not _flag("ch01.lesson_done"), "mira_cave": _flag("ch01.practical_briefed") and not _flag("ch01.exam_announced") and not _flag("ch01.free_started"),
		"bond_crash": _flag("ch01.bond_crashed") and not _flag("ch01.bond_done")}
	for p in scripted_people():
		if str(p.area)!=area_id or not bool(now.get(str(p.when),false)): continue
		# "face" is the ceremony line-up (toward the platform); afterwards the same people face front again.
		list.append([str(p.kind), Vector2i(int(p.cell[0]),int(p.cell[1])), str(p.get("art","")), Color.WHITE, "" if toured else str(p.get("face",""))])
	return list

# The sprite is centred, so half its height up puts the bottom of the cell on position: the feet, which y_sort uses.
static func _feet_offset(size: Vector2i) -> Vector2: return Vector2(0, -size.y/2.0)

# art: optional NPCS key that overrides the art for this placement (same kind, different look).
func _actor_sprite(kind: String, art: String = "") -> Sprite2D:
	var sprite:=Sprite2D.new()
	if kind=="black_fang": # one still picture, no walk sheet
		sprite.texture=BLACK_FANG; sprite.scale=Vector2.ONE*0.5; sprite.offset=_feet_offset(Vector2i(BLACK_FANG.get_size()))
	elif kind in ["companion_m","companion_f"]:
		sprite.texture=WALKS[1 if kind=="companion_m" else 2]; sprite.region_enabled=true; sprite.region_rect=Rect2(PARTY_CELL.x,0,PARTY_CELL.x,PARTY_CELL.y); sprite.offset=_feet_offset(PARTY_CELL)
	else:
		var key:=art if art!="" else kind.replace("freshman","student")
		# Slice 3.70: the wind takes Gareth's hood in the wolf fight. "gareth" walks on only after that fight;
		# the Gareth who stands around the school changes with the flag.
		if kind=="gareth" or (kind=="npc.gareth" and _flag("ch01.forest_resolved")): key="gareth_unhooded"
		var cell: Vector2i=NPC_CELL.get(key,CHAR_CELL)
		sprite.texture=NPC_WALKS[key]; sprite.region_enabled=true; sprite.region_rect=Rect2(cell.x,0,cell.x,cell.y)
		sprite.offset=_feet_offset(cell)
	return sprite

func _add_npc(kind: String, at: Vector2i, art: String = "", tint: Color = Color.WHITE, face: String = "") -> void:
	var npc:=_actor_sprite(kind, art); npc.position=_pos(at); npc.modulate=tint; add_child(npc)
	var key:=art if art!="" else kind.replace("freshman","student")
	var entry := {"sprite":npc,"cell":NPC_CELL.get(key,CHAR_CELL),"kind":kind,"at":at,"row":0}
	npc_sprites.append(entry)
	_turn(entry, face if not face.is_empty() else "down")
	if area_id=="cls_01" and kind=="teacher_mira": places[at]=["classroom","lesson"]
	elif CaveLayout.is_cave(area_id) and kind=="teacher_mira": places[at]=["cave_teacher","mira"]
	elif area_id=="an2_shop" and kind=="shopkeeper": places[at]=["shop","shop"]
	else: places[at]=["npc",kind]
	solids[at]=true

func _turn(entry: Dictionary, face: String) -> void:
	entry.row = int(FACE_ROWS.get(face, 0))
	var sprite: Sprite2D = entry.sprite
	sprite.region_rect = Rect2(sprite.region_rect.position.x, entry.row*entry.cell.y, entry.cell.x, entry.cell.y)

static func face_toward(delta: Vector2i) -> String:
	if absi(delta.x) >= absi(delta.y) and delta.x != 0: return "right" if delta.x > 0 else "left"
	return "up" if delta.y < 0 else "down"

# Someone who is talked to turns to the player. Places in front of a desk answer for the person behind it.
func _face_player(target: Vector2i, kind: String, id: String) -> void:
	var who: String = id if kind=="npc" else str({"classroom":"teacher_mira","cave_teacher":"teacher_mira","shop":"shopkeeper"}.get(kind,""))
	var found: Dictionary = {}
	for entry in npc_sprites:
		if entry.at==target: found=entry
	if found.is_empty():
		for entry in npc_sprites:
			if str(entry.kind)==who: found=entry
	if not found.is_empty(): _turn(found, face_toward(cell-(found.at as Vector2i)))

# Event-only walk-in; the map is rebuilt when the event finishes, which removes the actor. An actor who is already
# here walks on from where they stand. Walkers face the way they go; on arrival they take `face`, or turn to the
# hero when it is empty. `leaves`: they walk out of the scene and are gone.
func spawn_actor(kind: String, from: Vector2i, to: Vector2i, face: String = "", leaves := false) -> Tween:
	var known: Dictionary = event_actors.get(kind, {})
	var actor: Sprite2D = known.get("sprite")
	if actor == null:
		actor=_actor_sprite(kind); actor.position=_pos(from); add_child(actor)
	var start := actor.position
	event_actors[kind] = {"sprite": actor, "to": _pos(to), "gone": leaves}
	# Slice 3.69c: while Gareth is in the scene, the Gareth on patrol nearby is not shown (he is back when he leaves).
	for entry in npc_sprites:
		if str(entry.kind) == "npc."+kind: (entry.sprite as Sprite2D).visible = leaves
	var tween:=create_tween()
	_walk_sprite(tween, actor, [start, _pos(to)], 0.15)
	tween.tween_callback(func():
		if leaves: actor.hide()
		elif not face.is_empty(): _set_row(actor, int(FACE_ROWS[face]))
		elif is_instance_valid(leader): _look_at(actor, leader.position))
	return tween

# Slice 3.64: the opponent of a tournament match comes out of the east gate of the arena (painted in ARENA_ART,
# doorway x 413..451, y 96..175) and walks along the red carpet to face the hero. `who` is a students.json id or a
# companion. The doors are drawn open over the picture while they come out, and close behind them.
const ARENA_GATE_PIXEL := Vector2(432, 144)
const ARENA_FOE_CELL := Vector2i(16, 8)
func arena_entrance(who: String) -> Tween:
	var kind := who
	var art := ""
	var tint := Color.WHITE
	for s in JSON.parse_string(FileAccess.get_file_as_string("res://data/npc/students.json")):
		if str(s.id) == who:
			art = str(s.art)
			var t: Array = s.get("tint", [1.0, 1.0, 1.0])
			tint = Color(float(t[0]), float(t[1]), float(t[2]))
	var doorway := _open_gate()
	var actor := _actor_sprite(kind, art)
	actor.position = ARENA_GATE_PIXEL
	actor.modulate = Color(0, 0, 0, 0) # unseen, then a shadow in the doorway, then in the light
	add_child(actor)
	_set_row(actor, int(FACE_ROWS["left"]))
	var goal := _pos(ARENA_FOE_CELL)
	event_actors[who] = {"sprite": actor, "to": goal, "gone": false}
	var tween := create_tween()
	tween.tween_property(doorway, "modulate:a", 1.0, 0.4)
	tween.tween_property(actor, "modulate", tint, 0.5)
	_walk_sprite(tween, actor, [ARENA_GATE_PIXEL, goal], 0.18)
	tween.tween_property(doorway, "modulate:a", 0.0, 0.4)
	tween.tween_callback(doorway.queue_free)
	return tween

# The dark passage behind the double door, with the two leaves swung to the sides. Above the arena picture,
# below the people.
func _open_gate() -> Node2D:
	var gate := Node2D.new(); gate.name = "OpenGate"; gate.z_index = -1; gate.modulate.a = 0.0
	var hole := Polygon2D.new(); hole.color = Color("1d1418")
	hole.polygon = PackedVector2Array([Vector2(413,175), Vector2(413,114), Vector2(417,105), Vector2(424,99), Vector2(432,96),
		Vector2(440,99), Vector2(447,105), Vector2(451,114), Vector2(451,175)])
	gate.add_child(hole)
	for x in [413, 446]:
		var leaf := Polygon2D.new(); leaf.color = Color("865434")
		leaf.polygon = PackedVector2Array([Vector2(x,114), Vector2(x+5,108), Vector2(x+5,175), Vector2(x,175)])
		gate.add_child(leaf)
	add_child(gate)
	return gate

# Appends a walk along `points` (pixels) to the tween: each leg is walked facing the way it goes.
func _walk_sprite(tween: Tween, sprite: Sprite2D, points: Array, seconds_per_cell: float) -> void:
	for i in range(1, points.size()):
		var a: Vector2 = points[i-1]; var b: Vector2 = points[i]
		var cells := a.distance_to(b)/float(TILE)
		if cells <= 0.0: continue
		var row := int(FACE_ROWS[face_toward(Vector2i(b-a))])
		tween.tween_method(_walk_step.bind(sprite, a, b, row, cells), 0.0, 1.0, seconds_per_cell*cells)

func _walk_step(t: float, sprite: Sprite2D, a: Vector2, b: Vector2, row: int, cells: float) -> void:
	sprite.position = a.lerp(b, t)
	var size := sprite.region_rect.size
	var frame: int = [1,0,1,2][int(t*cells*2.0)%4] if t < 1.0 else 1
	sprite.set_meta("row", row)
	sprite.region_rect = Rect2(frame*size.x, row*size.y, size.x, size.y)

func _set_row(sprite: Sprite2D, row: int) -> void:
	for entry in npc_sprites:
		if entry.sprite == sprite: entry.row = row
	sprite.set_meta("row", row)
	var size := sprite.region_rect.size
	sprite.region_rect = Rect2(sprite.region_rect.position.x, row*size.y, size.x, size.y)

func _look_at(sprite: Sprite2D, point: Vector2) -> void:
	var delta := Vector2i((point - sprite.position).round())
	if delta != Vector2i.ZERO: _set_row(sprite, int(FACE_ROWS[face_toward(delta)]))

# Shortest walk over open cells; empty when there is none.
func _walk_path(from: Vector2i, goal: Vector2i) -> Array:
	var previous := {from: from}
	var queue: Array = [from]
	while not queue.is_empty():
		var here: Vector2i = queue.pop_front()
		if here == goal:
			var path: Array = [goal]
			while here != from:
				here = previous[here]
				path.push_front(here)
			return path
		for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var n: Vector2i = here + d
			if not previous.has(n) and _is_open(n):
				previous[n] = here
				queue.append(n)
	return []

# Only the corners of a path, so that a straight run is one leg.
func _corners(path: Array) -> Array:
	var out: Array = []
	for i in range(path.size()):
		if i == 0 or i == path.size()-1 or path[i]-path[i-1] != path[i+1]-path[i]: out.append(_pos(path[i]))
	return out

# Followers keep this many cells of the leader's path between them (1.5 = about half a cell of air between two).
const FOLLOW_GAP := 1.5
const GATHER_SECONDS_PER_CELL := 0.1
# The "gather" event op: the hero (and the members who follow) walk to their places for a scene. This moves the
# logical cell too, so the party is still there when the event ends. Returns null when there is nothing to wait for.
# spec: hero [x,y], party [[x,y] for each follower in order], face (everyone, after arriving), talk "fixed"
# (nobody turns by themselves), frame [[x,y], ...] (more cells the camera keeps in view).
func gather(spec: Dictionary, instant := false) -> Tween:
	if str(spec.get("talk", "")) == "fixed": fixed_facing = true
	for p in spec.get("frame", []): cast_points.append(_pos(Vector2i(int(p[0]), int(p[1]))))
	if not is_instance_valid(leader): return null
	var goals: Array[Vector2i] = []
	var hero: Array = spec.get("hero", [cell.x, cell.y])
	goals.append(Vector2i(int(hero[0]), int(hero[1])))
	var places_for: Array = spec.get("party", [])
	for i in range(followers.size()):
		goals.append(Vector2i(int(places_for[i][0]), int(places_for[i][1])) if i < places_for.size() else goals[0])
	var face := str(spec.get("face", ""))
	if not face.is_empty(): facing = {"down":Vector2i.DOWN,"left":Vector2i.LEFT,"right":Vector2i.RIGHT,"up":Vector2i.UP}[face]
	var sprites: Array = [leader] + followers
	var tween: Tween = null
	for i in range(sprites.size()):
		var sprite: Sprite2D = sprites[i]
		var from: Vector2i = cell if i == 0 else Vector2i(roundi((sprite.position.x-8)/TILE), roundi((sprite.position.y-16)/TILE))
		var path := _walk_path(from, goals[i])
		if instant or path.size() < 2:
			sprite.position = _pos(goals[i])
			if not face.is_empty(): _set_row(sprite, int(FACE_ROWS[face]))
			continue
		var walk := create_tween()
		_walk_sprite(walk, sprite, _corners(path), GATHER_SECONDS_PER_CELL)
		if not face.is_empty(): walk.tween_callback(_set_row.bind(sprite, int(FACE_ROWS[face])))
		# main waits for the longest walk
		var length := path.size()
		if tween == null or length > int(tween.get_meta("length")):
			walk.set_meta("length", length); tween = walk
	cell = goals[0]
	history.clear()
	for g in goals: history.append(g)
	return tween

func _speaker_sprite(speaker: String) -> Sprite2D:
	var gs = _game_state()
	var id := str(SPEAKERS.get(speaker, ""))
	var member := -1
	for i in range(gs.data.party.size()):
		if str(gs.data.party[i].name) == speaker: member = i
	if member == 0: return leader
	if member > 0: id = "companion_m" if member == 1 else "companion_f"
	if id.begins_with("companion"):
		var index := 0 if id == "companion_m" else 1
		if index < followers.size() and followers[index].visible and not event_actors.has(id): return followers[index]
	if event_actors.has(id): return event_actors[id].sprite
	if id != "":
		for entry in npc_sprites:
			if str(entry.kind) == id and (entry.sprite as Sprite2D).visible: return entry.sprite
	return null

# Everyone taking part in the scene on this map.
func cast() -> Array[Sprite2D]:
	var out: Array[Sprite2D] = []
	if is_instance_valid(leader): out.append(leader)
	for sprite in followers:
		if sprite.visible: out.append(sprite)
	for id in event_actors:
		if not event_actors[id].gone: out.append(event_actors[id].sprite)
	for sprite in cast_npcs:
		if not out.has(sprite): out.append(sprite)
	return out

# A line of an event is shown. The people talking face each other: everyone looks at the speaker, and the speaker
# looks at whoever spoke before (the hero at first). With a focus, everyone looks at that one instead.
func on_speaker(speaker: String) -> void:
	if stage_camera_y >= 0.0: return # the lesson and the ceremony set seats and facings themselves
	var who: Sprite2D = null if speaker.is_empty() else _speaker_sprite(speaker)
	if who != null:
		for entry in npc_sprites:
			if entry.sprite == who and not cast_npcs.has(who): cast_npcs.append(who)
	if who != null and not fixed_facing and is_instance_valid(leader):
		var focus: Sprite2D = event_actors.get(focus_id, {}).get("sprite")
		if focus != null:
			for sprite in cast():
				if sprite != focus: _look_at(sprite, focus.position)
			_look_at(focus, leader.position if who == focus else who.position)
		else:
			var other: Sprite2D = leader
			if is_instance_valid(last_speaker) and last_speaker != who: other = last_speaker
			if other == who:
				var people := cast()
				people.erase(who)
				if not people.is_empty(): other = people.back()
			for sprite in cast():
				if sprite != who: _look_at(sprite, who.position)
			_look_at(who, other.position)
		last_speaker = who
	spread(cast())

# Half a tile of air between two people who stand on neighbouring cells (drawing only: cells and collision stay).
# In a line of neighbours each one moves by GAP for every person more on one side than on the other: a pair moves
# 4px each, and in a line of three the middle one stays and the two ends move 8px.
const GAP := 4.0
func spread(people: Array) -> void:
	for sprite: Sprite2D in people:
		if not sprite.has_meta("base_offset"): sprite.set_meta("base_offset", sprite.offset)
		var push := Vector2(_in_line(sprite, people, Vector2.LEFT) - _in_line(sprite, people, Vector2.RIGHT),
			_in_line(sprite, people, Vector2.UP) - _in_line(sprite, people, Vector2.DOWN)) * GAP
		sprite.offset = (sprite.get_meta("base_offset") as Vector2) + push

# How many of `people` stand in an unbroken line of neighbouring cells from `sprite` toward `step`.
func _in_line(sprite: Sprite2D, people: Array, step: Vector2) -> int:
	var count := 0
	var at := sprite.position
	while count < people.size():
		var next: Array = people.filter(func(other): return other.position.distance_to(at + step*TILE) < 4.0)
		if next.is_empty(): break
		count += 1
		at += step*TILE
	return count

func apply_talk_spacing() -> void:
	if is_instance_valid(talk_partner) and is_instance_valid(leader): spread([leader, talk_partner])

func reset_spacing() -> void:
	var people: Array = party_sprites + npc_sprites.map(func(e): return e.sprite)
	for sprite in people:
		if is_instance_valid(sprite) and sprite.has_meta("base_offset"): sprite.offset = sprite.get_meta("base_offset")
	space_pairs()

# Background talks (the overheard pairs) keep the same air: two neighbours who are looking at each other.
func space_pairs() -> void:
	var talking: Array = []
	for a in npc_sprites:
		for b in npc_sprites:
			var d: Vector2i = b.at - a.at
			if absi(d.x) + absi(d.y) == 1 and a.row == int(FACE_ROWS[face_toward(d)]) and b.row == int(FACE_ROWS[face_toward(-d)]):
				talking.append(a.sprite)
	spread(talking)

# Camera during an event: the whole cast stays above the conversation window (its top is at 58% of the screen).
func _cast_view() -> Vector2:
	var points: Array[Vector2] = cast_points.duplicate()
	for sprite in cast():
		var rest: Vector2 = sprite.position
		for id in event_actors:
			if event_actors[id].sprite == sprite: rest = event_actors[id].to # where a walker is going, not the way there
		points.append(rest)
	if points.is_empty(): return _camera_target(_pos(cell))
	var low := points[0]; var high := points[0]
	for p in points:
		low = low.min(p); high = high.max(p)
	var half := (Vector2(480,270) if not is_inside_tree() else get_viewport_rect().size)/2.0
	var hero_x := leader.position.x
	var x := clampf((low.x+high.x)/2.0, hero_x-half.x+24.0, hero_x+half.x-24.0)
	x = _camera_target(Vector2(x, 0)).x
	# feet no lower than screen y 148; the group sits around y 90 when there is room
	var y := maxf(maxf((low.y-CHAR_CELL.y+high.y)/2.0+45.0, high.y-13.0), _view_top()+half.y)
	return Vector2(x, y)

# A shared stage with the changes one event makes to it: "actors" and "props" of the stage command are merged
# by id into those of the file (new ids are added). So eight classes need only one stage file.
static func merged_stage(base: Dictionary, override: Dictionary) -> Dictionary:
	var spec := base.duplicate(true)
	for key in ["actors", "props"]:
		if not override.has(key): continue
		var list: Array = spec.get(key, [])
		for change in override[key]:
			var same: Array = list.filter(func(e): return e.id == change.id)
			if same.is_empty(): list.append(change.duplicate(true))
			else: same[0].merge(change, true)
		spec[key] = list
	return spec

# Arranges an event scene (data/stages/<id>.json). Collision and the player's cell do not change; the map is
# rebuilt when the event finishes, which puts everything back.
func apply_stage(spec: Dictionary) -> void:
	if spec.get("hide_people", false):
		for entry in npc_sprites: (entry.sprite as Sprite2D).hide()
		if not spec.get("keep_party", false):
			for sprite in followers: sprite.hide()
	# A fixed stage is applied one frame late: the first line has already spaced the party as if the scene were open
	# (a party of three standing in a column at the door pushes the hero 8px down). Seats take no spacing.
	if spec.has("camera_y"):
		for sprite in party_sprites:
			if sprite.has_meta("base_offset"): sprite.offset = sprite.get_meta("base_offset")
	var hero: Dictionary = spec.get("hero", {})
	if not hero.is_empty() and is_instance_valid(leader):
		facing = {"down":Vector2i.DOWN,"left":Vector2i.LEFT,"right":Vector2i.RIGHT,"up":Vector2i.UP}[str(hero.get("face","down"))]
		_face_sprites()
		if hero.has("cell"):
			var at := Vector2i(int(hero.cell[0]), int(hero.cell[1]))
			leader.position = _pos(at)
			if hero.get("seat", false): _seat(leader, at)
		stage_points["hero"] = leader
	for a in spec.get("actors", []):
		var at := Vector2i(int(a.cell[0]), int(a.cell[1]))
		var art := str(a.art)
		var actor := _actor_sprite(art, "" if art.begins_with("companion") else art)
		actor.name = "Stage_%s" % a.id
		actor.position = _pos(at)
		var tint: Array = a.get("tint", [1, 1, 1])
		actor.modulate = Color(float(tint[0]), float(tint[1]), float(tint[2]))
		add_child(actor)
		var size := actor.region_rect.size
		actor.region_rect = Rect2(size.x, int(FACE_ROWS[str(a.get("face","down"))])*size.y, size.x, size.y)
		actor.set_meta("row", int(FACE_ROWS[str(a.get("face","down"))]))
		if a.get("seat", false): _seat(actor, at)
		stage_points[str(a.id)] = actor
		# Staged people of an open scene take part in it (they turn to the speaker and stay on screen).
		if not spec.has("camera_y"): event_actors[str(a.id)] = {"sprite": actor, "to": actor.position, "gone": false}
	focus_id = str(spec.get("focus", focus_id))
	for p in spec.get("props", []):
		var at := Vector2i(int(p.cell[0]), int(p.cell[1]))
		var part := InteriorArt.trimmed(str(p.art))
		var prop := Sprite2D.new(); prop.name = "Stage_%s" % p.id
		prop.texture = part.tex; prop.region_enabled = true; prop.region_rect = part.rect
		prop.position = _pos(at); prop.offset = Vector2(0, -part.rect.size.y/2.0); add_child(prop)
		stage_points[str(p.id)] = prop
	if spec.has("camera_y") and is_instance_valid(camera):
		stage_camera_y = float(spec.camera_y)
		camera.limit_top = -100000; camera.limit_bottom = 100000

# Sitting at the desk to the north: the figure moves up against the desk and a chair back covers the legs.
func _seat(sprite: Sprite2D, at: Vector2i) -> void:
	sprite.position = _pos(at) + Vector2(0, -5)
	var part := InteriorArt.trimmed("椅子 奥向き")
	var shown := minf(14.0, part.rect.size.y)
	var chair := Sprite2D.new(); chair.name = "Chair"; chair.texture = part.tex; chair.region_enabled = true
	chair.region_rect = Rect2(part.rect.position + Vector2(0, part.rect.size.y - shown), Vector2(part.rect.size.x, shown))
	chair.position = _pos(at) + Vector2(0, -3); chair.offset = Vector2(0, -shown/2.0 + 3.0); add_child(chair)

# Chest height of a staged actor, or of the person of that kind on the map; effects start and end there.
func point_of(id: String) -> Vector2:
	if stage_points.has(id): return (stage_points[id] as Node2D).position + CHEST
	if event_actors.has(id): return (event_actors[id].sprite as Sprite2D).position + CHEST # someone who walked in
	for entry in npc_sprites:
		if str(entry.kind)==id: return (entry.sprite as Sprite2D).position + CHEST
	return (leader.position if is_instance_valid(leader) else _pos(cell)) + CHEST

# `to_id` may name several targets joined by "+" (a spell on the whole party): one effect each, at the same time.
func play_fx(effect: String, from_id: String, to_id: String, strength: float) -> Tween:
	if effect == "airship_depart": return _depart_airship()
	if effect == "airship_flight": return _fly_airship()
	if effect == "airship_small_flight": return _fly_airship(true)
	if effect == "airship_small_crash": return _crash_airship()
	if effect == "pass_view": return _show_pass_view()
	if effect == "collapse": return _collapse_party()
	var start := point_of(from_id)
	var tween: Tween
	var longest := 0.0
	# Slice 3.33: a lesson names several parts ("fireball+burst:fire"), each "effect" or "effect:look". The lesson
	# parts are bigger and slower than the battle ones; thunder with a look strikes its targets one after another.
	var targets := to_id.split("+")
	for part in SpellFx.parts(effect):
		var kind: String = part[0]
		var look: String = part[1]
		var lesson := effect.contains("+") or not look.is_empty()
		var seconds := -1.0
		if lesson: seconds = 1.3 if kind in ["fireball", "iceball", "waterball", "windblade", "burst", "thunder", "mana"] else float(SpellFx.SECONDS.get(kind, 0.8)) * 1.15
		for i in range(targets.size()):
			var target := targets[i]
			var goal := point_of(target) if not target.is_empty() else start + Vector2(0, -50)
			var lag := 0.18 * i if kind == "thunder" and lesson else 0.0
			var one := SpellFx.play(self, kind, start, goal, strength, seconds, look, lag)
			if tween == null or seconds + lag >= longest: longest = seconds + lag; tween = one
		if lesson and kind in ["burst", "thunder"]: _lesson_impact(0.84 if kind == "burst" else 0.6, targets.size())
	return tween

# Slice 3.44: the party is aboard (hidden), the view turns to the large airship at the 飛空艇港, and it rises and
# sails off to the east (slice 3.50: too big to shrink away). The map is rebuilt afterwards (the event goes on to
# the dorm), which puts everything back.
func _depart_airship() -> Tween:
	var ship := get_node_or_null("AirshipLarge") as Sprite2D
	var tween := create_tween()
	if ship == null or camera == null:
		tween.tween_interval(0.1)
		return tween
	for sprite in party_sprites: if is_instance_valid(sprite): sprite.hide()
	stage_camera_y = camera.position.y
	camera.limit_top = -100000; camera.limit_bottom = 100000
	tween.tween_property(self, "stage_camera_y", 140.0, 0.8)
	tween.tween_callback(AudioManager.sfx.bind("airship"))
	tween.tween_property(ship, "position:y", ship.position.y - 34.0, 1.2).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(AudioManager.sfx.bind("airship"))
	tween.tween_property(ship, "position", ship.position + Vector2(660, -80), 2.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(ship, "modulate:a", 0.0, 0.6).set_delay(2.2)
	return tween

# Slice 3.50: the port is left behind; the ship crosses the land for a few seconds. The picture stays (and keeps
# moving) under the next line and the fade, until the map is rebuilt.
func _fly_airship(small := false) -> Tween:
	var scene: Node2D = FlightScene.new(small)
	add_child(scene)
	if camera != null:
		camera.force_update_scroll()
		scene.global_position = (camera.get_screen_center_position() - Vector2(FlightScene.VIEW) / 2.0).round()
	AudioManager.sfx("airship")
	var tween := create_tween()
	tween.tween_interval(4.0)
	return tween

# Slice 3.77a: the small ship's flight (the picture already up, or a new one) smokes, heels over and comes down.
func _crash_airship() -> Tween:
	if get_node_or_null("FlightScene") == null: _fly_airship(true).kill()
	get_node("FlightScene").start_crash()
	AudioManager.sfx("airship")
	var tween := create_tween()
	tween.tween_interval(FlightScene.IMPACT_AT)
	tween.tween_callback(AudioManager.sfx.bind("hit"))
	tween.tween_interval(FlightScene.CRASH_SECONDS - FlightScene.IMPACT_AT)
	return tween

# Slice 3.59d: the academy seen from the pass. The picture stays until the map is rebuilt.
func _show_pass_view() -> Tween:
	var scene: Node2D = PassView.new()
	add_child(scene)
	if camera != null:
		camera.force_update_scroll()
		scene.global_position = (camera.get_screen_center_position() - Vector2(PassView.VIEW) / 2.0).round()
	var tween := create_tween()
	tween.tween_interval(1.5)
	return tween

# Slice 3.59d: the party is spent and lies down where it stands (until the map is rebuilt).
func _collapse_party() -> Tween:
	var tween := create_tween()
	tween.tween_interval(0.1)
	for sprite in party_sprites:
		if is_instance_valid(sprite): tween.parallel().tween_property(sprite, "rotation", PI / 2.0, 0.4)
	return tween

# The hand-feel of a lesson blow: the picture jolts when it lands, and a sound goes with it.
func _lesson_impact(delay: float, hits: int) -> void:
	await get_tree().create_timer(delay).timeout
	if not is_inside_tree(): return
	AudioManager.sfx("hit")
	if camera == null: return
	var shake := create_tween()
	for i in range(6): shake.tween_property(camera, "offset", Vector2(randf_range(-3.0, 3.0), randf_range(-2.0, 2.0)) * (1.0 - i / 6.0), 0.04)
	shake.tween_property(camera, "offset", Vector2.ZERO, 0.04)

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
func _view_top() -> int: return -3*TILE if INTERIORS.has(look_id) and not ExteriorAreas.handles(area_id) else 0 # interiors show the 3-row north wall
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
	cell=target; history.push_front(cell); if history.size()>24: history.resize(24)
	walking=true; elapsed=0.0; steps+=1
	if transitions.has(cell):
		pending_transition=true; transition_requested.emit(str(transitions[cell][0]),transitions[cell][1]); return
	var entered_boss_zone: bool = forest and places.has(GOLEM_CELL) and _flag("ch01.exam_announced") and _in_boss_zone(cell) and not _in_boss_zone(cell-facing)
	var encounter_rate: float = FOREST_ENCOUNTER_RATE if forest else CAVE_ENCOUNTER_RATE if CaveLayout.is_cave(area_id) else 0.0
	if not entered_boss_zone and encounter_rate>0.0 and steps%6==0 and randf()<encounter_rate: encounter.emit()
	reset_spacing(); talk_partner=null
	for i in range(followers.size()):
		var newer := int(ceil(FOLLOW_GAP * (i + 1))) - 1
		var ahead: Vector2i = history[min(newer,history.size()-1)]
		var behind: Vector2i = history[min(newer+1,history.size()-1)]
		if ahead != behind: followers[i].set_meta("row", int(FACE_ROWS[face_toward(ahead-behind)]))
	var tween=create_tween(); tween.tween_property(leader,"position",_pos(cell),0.15)
	for i in range(followers.size()): tween.parallel().tween_property(followers[i],"position",_trail_pos(i),0.15)
	tween.finished.connect(func():
		walking=false
		if entered_boss_zone: interacted.emit("boss","exam_construct")
		moved.emit())

func complete_transition() -> void:
	walking=false; pending_transition=false; pending_elapsed=0.0; held_direction=""; queued_direction=""

func _facing_row() -> int:
	return 0 if facing==Vector2i.DOWN else 1 if facing==Vector2i.LEFT else 2 if facing==Vector2i.RIGHT else 3

func _face_sprites() -> void:
	var row=_facing_row()
	for sprite in party_sprites: sprite.set_meta("row", row); sprite.region_rect=Rect2(PARTY_CELL.x,row*PARTY_CELL.y,PARTY_CELL.x,PARTY_CELL.y)

func _row_of(sprite: Sprite2D) -> int:
	return int(sprite.get_meta("row", _facing_row()))
func interact() -> void:
	if is_blocked(): return
	var target:=cell+facing
	if places.has(target):
		var place:Array=places[target]
		talk_partner=null
		for entry in npc_sprites:
			if entry.at==target: talk_partner=entry.sprite
		_face_player(target,str(place[0]),str(place[1])); interacted.emit(str(place[0]),str(place[1]))
	elif forest and places.has(GOLEM_CELL) and _in_boss_zone(target): interacted.emit("boss","exam_construct")
	# Slice 3.36: the transfer circle is walkable, so "話す" while standing on it works too (nothing in front).
	elif places.has(cell) and places[cell][0]=="transfer": interacted.emit("transfer",str(places[cell][1]))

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
			for sprite in party_sprites: if is_instance_valid(sprite): sprite.region_rect=Rect2(idle_frame*PARTY_CELL.x,_row_of(sprite)*PARTY_CELL.y,PARTY_CELL.x,PARTY_CELL.y)
		for entry in npc_sprites:
			var ns: Sprite2D=entry.sprite
			if is_instance_valid(ns): ns.region_rect=Rect2(idle_frame*entry.cell.x,int(entry.row)*entry.cell.y,entry.cell.x,entry.cell.y)
	if is_instance_valid(leader):
		if is_instance_valid(camera):
			var view:=_camera_target(leader.position)
			if stage_camera_y>=0.0: view.y=stage_camera_y
			elif event_running.is_valid() and bool(event_running.call()):
				camera.limit_top=-100000; camera.limit_bottom=100000
				view=camera.position.lerp(_cast_view(), minf(1.0, delta*6.0))
			camera.position=view
	if walking and not pending_transition:
		elapsed+=delta
		if elapsed>0.6: walking=false
		var frame=[1,0,1,2][int(elapsed/0.075)%4]
		for sprite in [leader]+followers: sprite.region_rect=Rect2(frame*PARTY_CELL.x,_row_of(sprite)*PARTY_CELL.y,PARTY_CELL.x,PARTY_CELL.y)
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
