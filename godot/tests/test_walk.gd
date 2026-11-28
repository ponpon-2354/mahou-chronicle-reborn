extends SceneTree

const MapScript = preload("res://scripts/modes/field_map.gd")
var map: Node2D
var failures := 0
var transition_area := ""
var transition_spawn := Vector2i.ZERO
var lesson_fired := false

func _initialize() -> void:
	_run()

func _check(label: String, ok: bool) -> void:
	print(("PASS: " if ok else "FAIL: ") + label)
	if not ok: failures += 1

func _run() -> void:
	map=MapScript.new(); root.add_child(map); map.transition_requested.connect(_capture_transition)
	map.setup("courtyard")
	await process_frame
	var camera=map.get_node("Camera2D") as Camera2D
	var before=camera.position
	await _walk_to(Vector2i(18,17),Vector2i(18,16))
	_check("camera follows the leader while walking", camera.position.distance_to(before)>1.0)
	_check("camera clamps to map edges", camera.position.y <= map.map_size.y*16-135 and camera.position.x >= 240)

	map.setup("courtyard"); await process_frame
	var ok_hall=await _enter_transition(Vector2i(18,1),"hall")
	_check("courtyard -> hall transition by walking onto door",ok_hall)
	var ok_class=await _enter_transition(Vector2i(2,8),"classroom")
	_check("hall -> classroom transition by walking onto door",ok_class)
	var classroom_reached=await _walk_to(map.cell,Vector2i(12,5))
	var lesson_cb=func(kind:String,id:String):
		if kind=="classroom" and id=="lesson": lesson_fired=true
	map.interacted.connect(lesson_cb)
	if classroom_reached:
		map.facing=Vector2i.UP; map.interact()
	_check("Elena can be reached and emits the lesson trigger",classroom_reached and lesson_fired)

	map.setup("hall",Vector2i(15,14)); await process_frame
	_check("hall -> floor2 transition by walking onto stairs",await _enter_transition(Vector2i(15,1),"floor2"))
	map.setup("courtyard"); await process_frame
	map.cell=Vector2i(25,4); map.leader.position=map._pos(map.cell)
	_check("courtyard -> forest transition by walking onto gate",await _enter_transition(Vector2i(23,1),"forest"))
	_check("forest -> courtyard return by walking onto exit",await _enter_transition(Vector2i(24,34),"courtyard"))
	for route in [
		["courtyard",Vector2i(3,9),Vector2i(2,9),"dorm"],
		["dorm",Vector2i(21,7),Vector2i(22,7),"courtyard"],
		["courtyard",Vector2i(32,9),Vector2i(33,9),"shop"],
		["shop",Vector2i(2,7),Vector2i(1,7),"courtyard"],
		["hall",Vector2i(26,8),Vector2i(27,8),"dining"],
		["dining",Vector2i(2,8),Vector2i(1,8),"hall"],
		["hall",Vector2i(15,14),Vector2i(15,15),"courtyard"],
		["hall",Vector2i(26,14),Vector2i(27,14),"basement"],
		["basement",Vector2i(2,2),Vector2i(1,2),"hall"],
		["floor2",Vector2i(26,8),Vector2i(27,8),"tower"],
		["tower",Vector2i(2,10),Vector2i(1,10),"floor2"],
		["classroom",Vector2i(21,7),Vector2i(22,7),"hall"],
		["floor2",Vector2i(15,14),Vector2i(15,15),"hall"]
	]:
		map.setup(route[0],route[1]); await process_frame
		var passed=await _enter_transition(route[2],route[3])
		_check("%s -> %s transition is walkable" % [route[0],route[3]],passed)
	print("Walk test: %d failure(s)." % failures)
	quit(1 if failures>0 else 0)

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
		await create_timer(0.18).timeout
	return map.cell==goal

func _enter_transition(target:Vector2i, expected:String) -> bool:
	transition_area=""
	var reachable=await _walk_to(map.cell,target)
	var activated=reachable and map.pending_transition and transition_area==expected
	if activated:
		map.setup(transition_area,transition_spawn); map.complete_transition(); await process_frame
	return activated and map.area_id==expected
