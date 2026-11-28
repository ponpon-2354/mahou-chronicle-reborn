extends Node2D
signal interacted(kind: String, id: String)
signal encounter
signal transition_requested(area: String, spawn: Vector2i)

const CASTLE = preload("res://assets/tiles_castle_sfc.png")
const ACADEMY = preload("res://assets/tiles_academy_sfc.png")
const FOREST = preload("res://assets/tiles_forest_sfc.png")
const WALKS = [preload("res://assets/sprites/sfc/hero_walk_sfc.png"), preload("res://assets/sprites/sfc/companion_m_walk_sfc.png"), preload("res://assets/sprites/sfc/companion_f_walk_sfc.png")]
const NPCS = {"headmaster": preload("res://assets/sprites/sfc/npc_headmaster_sfc.png"), "elena": preload("res://assets/sprites/sfc/npc_elena_sfc.png"), "teacher_mira": preload("res://assets/sprites/sfc/npc_teacher_mira_sfc.png"), "student_m": preload("res://assets/sprites/sfc/npc_student_m_sfc.png"), "student_f": preload("res://assets/sprites/sfc/npc_student_f_sfc.png")}
const OBJECTS = {"bed": preload("res://assets/objects/bed.png"), "bookshelf": preload("res://assets/objects/bookshelf.png"), "desk": preload("res://assets/objects/desk.png"), "counter": preload("res://assets/objects/counter.png"), "pillar": preload("res://assets/objects/pillar.png"), "candelabra": preload("res://assets/objects/candelabra.png"), "banner": preload("res://assets/objects/banner.png"), "table": preload("res://assets/objects/table.png"), "blackboard": preload("res://assets/objects/blackboard.png"), "stove": preload("res://assets/objects/stove.png"), "lectern": preload("res://assets/objects/lectern.png"), "chest": preload("res://assets/objects/chest.png"), "rock": preload("res://assets/objects/rock.png")}
const GOLEM = preload("res://assets/sprites/ai/enemy_forest_lord.png") # placeholder art for enemy.exam_construct
const GOLEM_CELL := Vector2i(24,18)
# Training cave: everything outside these floor rects is dark wall (one winding path + small rooms + deepest hall).
const CAVE_FLOOR: Array[Rect2i] = [
	Rect2i(1,14,6,1), Rect2i(5,11,5,5), Rect2i(7,5,2,6), Rect2i(7,3,6,2), Rect2i(12,2,5,5),
	Rect2i(15,7,2,7), Rect2i(17,13,2,1), Rect2i(18,11,4,5), Rect2i(20,8,2,3), Rect2i(22,8,2,1), Rect2i(21,2,6,6)]
const CAVE_WATER: Array[Rect2i] = [Rect2i(12,2,2,2), Rect2i(5,15,3,1), Rect2i(25,5,2,3), Rect2i(21,2,1,2)]
const TILE := 16
const VIEW_TILES := Vector2i(30, 16)
const MAPS := {
	"courtyard": {"size": Vector2i(36,20), "floor":0, "spawn":Vector2i(18,17), "transitions": {Vector2i(18,0):["hall",Vector2i(15,15)], Vector2i(0,9):["dorm",Vector2i(21,7)], Vector2i(35,9):["shop",Vector2i(2,7)], Vector2i(23,0):["forest",Vector2i(24,34)], Vector2i(35,5):["cave",Vector2i(1,14)]}, "objects":[["rock",Vector2i(35,4)],["rock",Vector2i(35,6)]], "npcs":[["student_m",Vector2i(12,11)],["student_f",Vector2i(25,12)]]},
	"hall": {"size":Vector2i(30,17), "floor":0, "spawn":Vector2i(15,14), "transitions": {Vector2i(15,16):["courtyard",Vector2i(18,2)], Vector2i(0,8):["classroom",Vector2i(21,7)], Vector2i(29,8):["dining",Vector2i(2,8)], Vector2i(15,1):["floor2",Vector2i(15,15)], Vector2i(27,14):["basement",Vector2i(2,2)]}, "objects":[["pillar",Vector2i(5,4)],["pillar",Vector2i(24,4)],["pillar",Vector2i(5,9)],["pillar",Vector2i(24,9)],["pillar",Vector2i(8,4)],["pillar",Vector2i(21,4)],["candelabra",Vector2i(8,8)],["candelabra",Vector2i(21,8)],["candelabra",Vector2i(8,12)],["candelabra",Vector2i(21,12)],["banner",Vector2i(13,2)],["lectern",Vector2i(14,3)]], "npcs":[["headmaster",Vector2i(15,4)],["elena",Vector2i(17,4)]]},
	"classroom": {"size":Vector2i(24,15),"floor":12,"spawn":Vector2i(21,7),"transitions":{Vector2i(23,7):["hall",Vector2i(2,8)]},"objects":[["blackboard",Vector2i(10,2)],["desk",Vector2i(5,6)],["desk",Vector2i(11,6)],["desk",Vector2i(17,6)],["desk",Vector2i(5,9)],["desk",Vector2i(11,9)],["desk",Vector2i(17,9)]],"npcs":[["student_f",Vector2i(19,7)]]},
	"dining": {"size":Vector2i(24,15),"floor":12,"spawn":Vector2i(2,8),"transitions":{Vector2i(0,8):["hall",Vector2i(27,8)]},"objects":[["table",Vector2i(5,5)],["table",Vector2i(12,5)],["table",Vector2i(5,10)],["table",Vector2i(12,10)],["stove",Vector2i(19,3)],["counter",Vector2i(18,9)]],"npcs":[["student_f",Vector2i(18,10)]]},
	"dorm": {"size":Vector2i(24,15),"floor":12,"spawn":Vector2i(21,7),"transitions":{Vector2i(23,7):["courtyard",Vector2i(2,9)]},"objects":[["bed",Vector2i(4,4),"dorm","dorm"],["bed",Vector2i(10,4),"dorm","dorm"],["bed",Vector2i(16,4),"dorm","dorm"],["bookshelf",Vector2i(3,9)]]},
	"shop": {"size":Vector2i(20,13),"floor":12,"spawn":Vector2i(2,7),"transitions":{Vector2i(0,7):["courtyard",Vector2i(33,9)]},"objects":[["counter",Vector2i(8,5),"shop","shop"]],"npcs":[["student_m",Vector2i(9,4)]]},
	"floor2": {"size":Vector2i(30,17),"floor":0,"spawn":Vector2i(15,15),"transitions":{Vector2i(15,16):["hall",Vector2i(15,2)],Vector2i(29,8):["tower",Vector2i(1,10)]},"objects":[["bookshelf",Vector2i(3,3)],["bookshelf",Vector2i(5,3)],["bookshelf",Vector2i(7,3)],["bookshelf",Vector2i(3,7)],["bookshelf",Vector2i(5,7)],["bookshelf",Vector2i(7,7)],["desk",Vector2i(20,6)],["lectern",Vector2i(22,5)],["banner",Vector2i(21,10)],["pillar",Vector2i(15,5)]],"npcs":[["headmaster",Vector2i(23,7)]]},
	"tower": {"size":Vector2i(16,13),"floor":19,"spawn":Vector2i(2,10),"transitions":{Vector2i(0,10):["floor2",Vector2i(27,8)]},"objects":[["chest",Vector2i(12,8),"chest","tower_chest"]]},
	"basement": {"size":Vector2i(20,13),"floor":11,"spawn":Vector2i(2,2),"transitions":{Vector2i(0,2):["hall",Vector2i(26,13)]},"objects":[["pillar",Vector2i(5,4)],["pillar",Vector2i(14,4)],["banner",Vector2i(9,3)]]},
	"forest": {"size":Vector2i(48,36),"floor":0,"spawn":Vector2i(24,34),"transitions":{Vector2i(24,35):["courtyard",Vector2i(23,1)]},"objects":[]},
	"cave": {"size":Vector2i(28,18),"floor":1,"spawn":Vector2i(1,14),"transitions":{Vector2i(0,14):["courtyard",Vector2i(34,5)]},"objects":[["rock",Vector2i(8,12)],["rock",Vector2i(5,11)],["rock",Vector2i(16,5)],["rock",Vector2i(12,6)],["rock",Vector2i(20,14)],["rock",Vector2i(18,11)],["rock",Vector2i(26,2)],["rock",Vector2i(22,6)]]}
}
var area_id := "courtyard"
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


func setup(area: Variant = "courtyard", spawn: Vector2i = Vector2i(-1,-1)) -> void:
	y_sort_enabled = true
	if area is bool: area_id = "forest" if area else "courtyard"
	else: area_id = str(area)
	if not MAPS.has(area_id): area_id = "courtyard"
	forest = area_id == "forest"
	var spec: Dictionary = MAPS[area_id]
	map_size = spec.size
	cell = spec.spawn if spawn.x < 0 else spawn
	position = Vector2.ZERO
	for child in get_children(): remove_child(child); child.free()
	leader=null; camera=null; followers.clear(); history.clear(); party_sprites.clear(); solids.clear(); places.clear(); transitions.clear(); pending_transition=false; walking=false; held_direction=""; queued_direction=""
	_build_map()
	if cell.x<0 or cell.y<0 or cell.x>=map_size.x or cell.y>=map_size.y or solids.has(cell): cell=spec.spawn
	call_deferred("_build_party_sprites")
	camera = Camera2D.new(); camera.name="Camera2D"; camera.position_smoothing_enabled=false; camera.limit_left=0; camera.limit_top=0; camera.limit_right=map_size.x*TILE; camera.limit_bottom=map_size.y*TILE; camera.position=_camera_target(_pos(cell)); add_child(camera); camera.call_deferred("make_current")
	set_process(true)

func _build_party_sprites() -> void:
	for s in party_sprites: if is_instance_valid(s): s.free()
	party_sprites.clear(); followers.clear(); history.clear(); leader=null
	var gs=_game_state()
	if gs==null: return
	for i in range(3):
		if i >= gs.data.party.size() or not bool(gs.data.party[i].get("joined",i==0)): continue
		var start := cell - Vector2i(0, i)
		var sprite := Sprite2D.new(); sprite.texture=WALKS[i]; sprite.region_enabled=true; sprite.region_rect=Rect2(16,24,16,24); sprite.offset=Vector2(0,-12); sprite.position=_pos(start); add_child(sprite)
		party_sprites.append(sprite)
		if i == 0: leader=sprite
		else: followers.append(sprite)
		history.append(start)

func _build_map() -> void:
	var spec: Dictionary=MAPS[area_id]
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
			if area_id=="hall" and x in range(13,17) and y in range(2,15): tile_index=8 if x==13 else 7 if x in [14,15] else 9
			if area_id=="classroom" and y==1 and x in [4,8,15,19]: tile_index=3
			if area_id=="floor2" and x==15 and y>2 and y<15 and y!=8: tile_index=2
			if area_id=="floor2" and Vector2i(x,y)==Vector2i(29,8): tile_index=23
			if area_id=="hall" and Vector2i(x,y)==Vector2i(15,1): tile_index=6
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
				if (area_id=="hall" and destination=="floor2") or (area_id=="floor2" and destination=="tower") or (area_id=="basement" and destination=="hall"): tile_index=6
				elif (area_id=="hall" and destination=="basement") or (destination in ["floor2","hall"] and area_id in ["tower","basement","floor2"]): tile_index=23
				else: tile_index=5
				if destination=="cave" or area_id=="cave": tile_index=23
			var tile:=Sprite2D.new(); tile.texture=FOREST if forest else CASTLE; tile.region_enabled=true; tile.region_rect=Rect2((tile_index%6)*16,floori(float(tile_index)/6.0)*16,16,16); tile.position=_pos(c)+Vector2(0,-8); add_child(tile)
			if area_id=="cave" and tile_index!=23: tile.modulate=Color(0.72,0.62,0.52) if tile_index==1 else Color(0.6,0.7,0.85) if tile_index==13 else Color(0.5,0.44,0.4)
			var blocked=tile_index in [6,7,8,10,12,22] if forest else tile_index in [2,3,4,13,15,16,20,21]
			if blocked and not (spec.transitions as Dictionary).has(c): solids[c]=true
	for key in spec.transitions: transitions[key]=spec.transitions[key]
	for entry in spec.objects:
		var kind:String=entry[0]; var at:Vector2i=entry[1]; var obj:=Sprite2D.new(); obj.texture=OBJECTS[kind]; obj.position=_pos(at); add_child(obj)
		var footprint:=Vector2i(maxi(1,ceili(float(obj.texture.get_width())/16.0)),maxi(1,ceili(float(obj.texture.get_height())/16.0)))
		obj.position=Vector2((at.x+float(footprint.x)/2.0)*TILE, (at.y+footprint.y)*TILE)
		obj.offset=Vector2(0,-float(obj.texture.get_height())/2.0)
		if kind!="banner":
			for oy in range(footprint.y):
				for ox in range(footprint.x): solids[at+Vector2i(ox,oy)]=true
		if entry.size()>2:
			for oy in range(footprint.y):
				for ox in range(footprint.x): places[at+Vector2i(ox,oy)]=[str(entry[2]),str(entry[3])]
	for entry in _npcs_for(spec): _add_npc(str(entry[0]),entry[1])
	if forest:
		if not _flag("ch01.exam.passed"): _add_golem()
		for rock in [Vector2i(21,17),Vector2i(27,19),Vector2i(22,21),Vector2i(26,16)]: solids[rock]=true
	if area_id=="basement": places[Vector2i(17,2)]=["npc","sealed_door"]

func _flag(id: String) -> bool:
	var gs=_game_state()
	return gs!=null and bool(gs.data.flags.get(id,false))

# Static NPCs plus the ones that depend on story progress.
func _npcs_for(spec: Dictionary) -> Array:
	var list: Array = spec.get("npcs",[]).duplicate()
	var gs=_game_state()
	var day: int = 1 if gs==null else int(gs.data.day)
	if day==1 and area_id=="courtyard":
		for entry in [["freshman_m",Vector2i(13,13)],["freshman_f",Vector2i(14,15)],["freshman_m",Vector2i(26,15)],["freshman_f",Vector2i(30,12)],["freshman_f",Vector2i(13,4)]]: list.append(entry)
	if day==1 and area_id=="hall":
		for entry in [["freshman_m",Vector2i(11,11)],["freshman_f",Vector2i(19,11)],["freshman_f",Vector2i(11,6)],["freshman_m",Vector2i(19,7)]]: list.append(entry)
	# Mira leaves the classroom to wait at the bottom of the cave until the practical is done.
	var in_cave_practical := _flag("ch01.practical_briefed") and not _flag("ch01.cave_done")
	if area_id=="classroom":
		if not in_cave_practical: list.append(["teacher_mira",Vector2i(12,4)])
		if day>=2 and not _flag("ch01.lesson_done"): list.append(["companion_m",Vector2i(10,6)])
	if area_id=="cave" and _flag("ch01.practical_briefed") and not _flag("ch01.exam_announced"):
		list.append(["teacher_mira",Vector2i(24,3)])
	return list

func _actor_sprite(kind: String) -> Sprite2D:
	var sprite:=Sprite2D.new()
	if kind in ["companion_m","companion_f"]:
		sprite.texture=WALKS[1 if kind=="companion_m" else 2]; sprite.region_enabled=true; sprite.region_rect=Rect2(16,0,16,24); sprite.offset=Vector2(0,-12)
	else:
		sprite.texture=NPCS[kind.replace("freshman","student")]; sprite.offset=Vector2(0,-float(sprite.texture.get_height())/2.0)
	return sprite

func _add_npc(kind: String, at: Vector2i) -> void:
	var npc:=_actor_sprite(kind); npc.position=_pos(at); add_child(npc)
	if area_id=="classroom" and kind=="teacher_mira": places[at]=["classroom","lesson"]
	elif area_id=="cave" and kind=="teacher_mira": places[at]=["cave_teacher","mira"]
	elif area_id=="shop": places[at]=["shop","shop"]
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
func _camera_target(world_pos: Vector2) -> Vector2:
	var viewport_size:=Vector2(480,270) if not is_inside_tree() else get_viewport_rect().size
	var half:=viewport_size/2.0
	var max_x:=map_size.x*TILE; var max_y:=map_size.y*TILE
	return Vector2(max_x/2.0 if max_x<=viewport_size.x else clampf(world_pos.x,half.x,max_x-half.x), max_y/2.0 if max_y<=viewport_size.y else clampf(world_pos.y,half.y,max_y-half.y))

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
		if entered_boss_zone: interacted.emit("boss","exam_construct"))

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
