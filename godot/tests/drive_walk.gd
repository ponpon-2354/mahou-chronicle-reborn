extends Node
# Slice 472: test_walk, converted to a scene test. As a --script test it could not
# even compile (field_map.gd names the AudioManager autoload); in a scene the
# autoloads exist. The checks are the ones the script version carried.
#   xvfb-run -a godot --path godot res://tests/drive_walk.tscn

const MapScript = preload("res://scripts/modes/field_map.gd")
var map: Node2D
var failures := 0
var GS: Node
var transition_area := ""
var transition_spawn := Vector2i.ZERO
var lesson_fired := false

func _ready() -> void:
	_run()

func _check(label: String, ok: bool) -> void:
	print(("PASS: " if ok else "FAIL: ") + label)
	if not ok: failures += 1

func _run() -> void:
	GS = GameState
	GS.new_game(["アリス","ベン","クロエ"])
	map=MapScript.new(); add_child(map); map.transition_requested.connect(_capture_transition)
	map.setup("out_front")
	await get_tree().process_frame
	var camera=map.camera
	_check("unjoined companions are not drawn at start",map.followers.is_empty())
	var before=camera.position
	await _walk_to(Vector2i(20,20),Vector2i(21,20))
	_check("camera follows the leader while walking", camera.position.distance_to(before)>1.0)
	_check("camera clamps to map edges", camera.position.y <= map.map_size.y*16-135 and camera.position.x >= 240)

	var old_camera=camera
	map.setup("out_front"); await get_tree().process_frame
	_check("map setup replaces camera reference immediately",not is_instance_valid(old_camera) and is_instance_valid(map.camera))
	camera=map.camera
	var camera_before=camera.position
	await _walk_to(Vector2i(20,20),Vector2i(21,20))
	_check("camera follows after repeated map setup",camera.position.distance_to(camera_before)>1.0)
	for member in GS.data.party: member.joined=true
	map.setup("out_front"); await get_tree().process_frame
	_check("joined companions are drawn",map.followers.size()==2)
	var ok_hall=await _enter_transition(Vector2i(20,6),"m1_lobby")
	_check("front -> lobby transition by walking onto door",ok_hall)
	var ok_west=await _enter_transition(Vector2i(0,15),"m1_west")
	_check("lobby -> west corridor by walking onto the passage",ok_west)
	var ok_class=await _enter_transition(Vector2i(7,1),"cls_01")
	_check("west corridor -> classroom cls_01 by walking onto the door",ok_class)
	var classroom_reached=await _walk_to(map.cell,Vector2i(7,5))
	var lesson_cb=func(kind:String,id:String):
		if kind=="classroom" and id=="lesson": lesson_fired=true
	map.interacted.connect(lesson_cb)
	if classroom_reached:
		map.facing=Vector2i.UP; map.interact()
	_check("Mira can be reached and emits the lesson trigger",classroom_reached and lesson_fired)

	map.setup("m1_lobby",Vector2i(15,14)); await get_tree().process_frame
	_check("lobby -> 2F stair hall by walking onto stairs",await _enter_transition(Vector2i(15,4),"m2_hall"))
	map.setup("out_front"); await get_tree().process_frame
	_check("front -> 東庭 transition by walking onto the east path",await _enter_transition(Vector2i(40,30),"out_east"))
	_check("東庭 arrival is (20,39)",map.cell==Vector2i(20,39))
	_check("東庭 -> forest transition by walking onto the 裏門",await _enter_transition(Vector2i(40,28),"forest"))
	_check("forest -> 東庭 return by walking onto exit",await _enter_transition(Vector2i(24,35),"out_east") and map.cell==Vector2i(39,28))
	# --- training cave: connection, BFS reachability and a real walk to the deepest hall and back
	map.setup("out_front",Vector2i(39,10)); await get_tree().process_frame
	_check("front -> cave transition by walking onto the east gate",await _enter_transition(Vector2i(40,10),"cave"))
	_check("cave arrival is the entrance (1,26)",map.cell==Vector2i(1,26))
	GS.data.flags["ch01.practical_briefed"]=true
	for floor_spec in [["cave",Vector2i(1,26),Vector2i(41,2)],["cave_b2",Vector2i(7,21),Vector2i(36,4)],["cave_b3",Vector2i(6,19),Vector2i(24,5)]]:
		map.setup(floor_spec[0],floor_spec[1]); await get_tree().process_frame
		var reached:=_reach(map.cell)
		var unreached:=0
		for y in range(map.map_size.y):
			for x in range(map.map_size.x):
				if not map.solids.has(Vector2i(x,y)) and not reached.has(Vector2i(x,y)): unreached+=1
		print(floor_spec[0]," walkable=",reached.size()," unreached=",unreached)
		_check("%s BFS: every walkable cell is reachable from the way in" % floor_spec[0],unreached==0 and reached.has(floor_spec[2]))
	_check("cave BFS: Mira waits on B3 and the cell in front of her (24,5) is open",not map.solids.has(Vector2i(24,5)) and map.places.get(Vector2i(24,4),[])==["cave_teacher","mira"])
	map.setup("cave",Vector2i(1,26)); await get_tree().process_frame
	_check("cave: walk B1 and go down to B2",await _enter_transition(Vector2i(41,2),"cave_b2") and map.cell==Vector2i(7,21))
	_check("cave: walk B2 and go down to B3",await _enter_transition(Vector2i(36,4),"cave_b3") and map.cell==Vector2i(6,19))
	_check("cave: walk from the stairs to Mira",await _walk_to(map.cell,Vector2i(24,5)))
	_check("cave: walk back up to B2",await _enter_transition(Vector2i(4,18),"cave_b2") and map.cell==Vector2i(34,5))
	_check("cave: walk back up to B1",await _enter_transition(Vector2i(5,20),"cave") and map.cell==Vector2i(43,3))
	_check("cave: walk back and exit to the front",await _enter_transition(Vector2i(0,26),"out_front") and map.cell==Vector2i(39,10))
	GS.data.flags.erase("ch01.practical_briefed")
	for route in [
		["out_front",Vector2i(8,19),Vector2i(8,18),"chapel"],
		["chapel",Vector2i(8,19),Vector2i(8,20),"out_front"],
		["out_yard",Vector2i(30,1),Vector2i(30,0),"out_dorm"],
		["out_dorm",Vector2i(12,41),Vector2i(12,40),"d1_f1"],
		["d1_f1",Vector2i(15,3),Vector2i(15,2),"d1_f2"],
		["d1_f2",Vector2i(15,14),Vector2i(15,15),"d1_f1"],
		["d1_f1",Vector2i(15,16),Vector2i(15,18),"out_dorm"],
		["d1_f2",Vector2i(1,8),Vector2i(0,8),"d1_2m"],
		["d1_2m",Vector2i(45,4),Vector2i(46,4),"d1_f2"],
		["d1_2m",Vector2i(29,2),Vector2i(29,1),"d1_203"],
		["out_east",Vector2i(9,15),Vector2i(9,14),"greenhouse"],
		["greenhouse",Vector2i(10,15),Vector2i(10,16),"out_east"],
		["out_east",Vector2i(28,15),Vector2i(28,14),"train"],
		["train",Vector2i(15,23),Vector2i(15,24),"out_east"],
		["out_east",Vector2i(9,29),Vector2i(9,30),"beast"],
		["beast",Vector2i(10,11),Vector2i(10,12),"out_east"],
		["out_east",Vector2i(1,16),Vector2i(0,16),"out_yard"],
		["out_yard",Vector2i(59,22),Vector2i(60,22),"out_east"],
		["out_east",Vector2i(20,39),Vector2i(20,40),"out_front"],
		["an1_dining",Vector2i(37,5),Vector2i(37,4),"an2_shop"],
		["an2_shop",Vector2i(31,17),Vector2i(31,18),"an1_dining"],
		["out_west",Vector2i(14,15),Vector2i(14,14),"an1_dining"],
		["an1_dining",Vector2i(20,23),Vector2i(20,24),"out_west"],
		["an1_dining",Vector2i(8,2),Vector2i(8,1),"an_kitchen"],
		["an_kitchen",Vector2i(8,9),Vector2i(8,10),"an1_dining"],
		["out_west",Vector2i(31,29),Vector2i(31,28),"workshop"],
		["workshop",Vector2i(8,11),Vector2i(8,12),"out_west"],
		["out_front",Vector2i(20,9),Vector2i(20,6),"m1_lobby"],
		["m1_lobby",Vector2i(15,23),Vector2i(15,24),"out_front"],
		["m1_north",Vector2i(15,3),Vector2i(15,1),"out_yard"],
		["out_yard",Vector2i(30,43),Vector2i(30,44),"m1_north"],
		["m1_north",Vector2i(15,9),Vector2i(15,10),"basement"],
		["basement",Vector2i(1,2),Vector2i(0,2),"m1_north"],
		["out_front",Vector2i(33,19),Vector2i(33,18),"tower"],
		["tower",Vector2i(6,11),Vector2i(6,12),"out_front"],
		["out_yard",Vector2i(1,22),Vector2i(0,22),"out_west"],
		["out_west",Vector2i(39,16),Vector2i(40,16),"out_yard"],
		["out_west",Vector2i(20,39),Vector2i(20,40),"out_front"],
		["out_front",Vector2i(1,30),Vector2i(0,30),"out_west"],
		["out_front",Vector2i(20,38),Vector2i(20,40),"out_gate"],
		["out_gate",Vector2i(15,1),Vector2i(15,0),"out_front"],
		["out_gate",Vector2i(24,9),Vector2i(24,8),"guard"],
		["guard",Vector2i(5,7),Vector2i(5,8),"out_gate"],
		["cls_01",Vector2i(7,11),Vector2i(7,12),"m1_west"],
		["out_yard",Vector2i(45,1),Vector2i(45,0),"arena"],
		["arena",Vector2i(14,12),Vector2i(14,13),"out_yard"],
		["m2_hall",Vector2i(15,15),Vector2i(15,16),"m1_lobby"]
	]:
		map.setup(route[0],route[1]); await get_tree().process_frame
		var passed=await _enter_transition(route[2],route[3])
		_check("%s -> %s transition is walkable" % [route[0],route[3]],passed)
	var main=load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	GS.new_game(["アリス","ベン","クロエ"])
	for guard in [["cave","ch01.practical_briefed",Vector2i(39,10),"right",Vector2i(40,10),"out_front"],["forest","ch01.exam_announced",Vector2i(39,28),"right",Vector2i(40,28),"out_east"]]:
		# the other story flags must not open this gate
		GS.data.flags={"ch01.tour_done":true,"ch01.cave_done":true} if guard[0]=="forest" else {"ch01.tour_done":true,"ch01.lesson_done":true}
		main._clear(); main._setup_field_map(guard[5],guard[2]); await get_tree().process_frame; await get_tree().process_frame
		main.field_map.move_dir(guard[3]); await get_tree().create_timer(0.3).timeout
		_check("%s entry is blocked before %s" % [guard[0],guard[1]],main.field_map.area_id==guard[5] and main.field_map.cell==guard[2] and not main.field_map.pending_transition and main.dialogue_box!=null)
		if main.dialogue_box: main.dialogue_box.free(); main.dialogue_box=null
		GS.data.flags[guard[1]]=true
		if guard[0]=="cave": GS.data.flags["ch01.lesson2_done"]=true # slice 3.22: the healing lesson comes first
		main.field_map.move_dir(guard[3]); await get_tree().create_timer(1.2).timeout
		_check("%s entry opens with %s" % [guard[0],guard[1]],main.field_map.area_id==guard[0])
	main.free()
	print("Walk test: %d failure(s)." % failures)
	get_tree().quit(1 if failures>0 else 0)

func _reach(start: Vector2i) -> Dictionary:
	var seen:={start:true}
	var queue:Array[Vector2i]=[start]
	while not queue.is_empty():
		var here:Vector2i=queue.pop_back()
		for direction in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
			var next:Vector2i=here+direction
			if next.x<0 or next.y<0 or next.x>=map.map_size.x or next.y>=map.map_size.y or map.solids.has(next) or seen.has(next): continue
			seen[next]=true; queue.append(next)
	return seen

func _capture_transition(area:String, spawn:Vector2i) -> void:
	transition_area=area; transition_spawn=spawn

func _walk_to(start:Vector2i, goal:Vector2i) -> bool:
	var queue:Array[Vector2i]=[start]
	var previous:Dictionary={start:Vector2i(-999,-999)}
	var dirs=[Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]
	while not queue.is_empty():
		var here:Vector2i=queue.pop_front()
		if here==goal: break
		for direction in dirs:
			var next=here+direction
			if next.x<0 or next.y<0 or next.x>=map.map_size.x or next.y>=map.map_size.y or map.solids.has(next) or previous.has(next): continue
			previous[next]=here; queue.append(next)
	if not previous.has(goal): return false
	var path:Array[Vector2i]=[]; var at=goal
	while at!=start: path.push_front(at); at=previous[at]
	for next in path:
		var delta=next-map.cell
		map.move_dir("up" if delta==Vector2i.UP else "down" if delta==Vector2i.DOWN else "left" if delta==Vector2i.LEFT else "right")
		for _wait in range(100):
			await get_tree().create_timer(0.02).timeout
			if not map.walking or map.pending_transition: break
	return map.cell==goal

func _enter_transition(target:Vector2i, expected:String) -> bool:
	transition_area=""
	var reachable=await _walk_to(map.cell,target)
	var activated=reachable and map.pending_transition and transition_area==expected
	if activated:
		map.setup(transition_area,transition_spawn); map.complete_transition(); await get_tree().process_frame
	return activated and map.area_id==expected
