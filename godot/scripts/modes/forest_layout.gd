extends RefCounted
# Slice 3.40: the academy forest, three areas in a row. The entrance keeps the old area id "forest" (guard, save
# location, quests, ambient people, the way to the 東庭); "forest_deep" and "forest_heart" (the exam golem) are new.
# Cells outside "floor" are trees. field_map.gd builds the collision from floor / water; exterior_areas.gd paints.
# The areas are linked by one cell in the north / south edge; the way back from the golem is the way in, southwards.

const AREAS := ["forest", "forest_deep", "forest_heart"]
# Slice 3.59b1: walked only on the way home after the crash, south of the entrance area (see field_map.gd).
# Slice 3.77d: the first three legs of the trek are their own areas now (trek_heart / trek_deep / trek_forest);
# the term-time forest above is no longer reused for the walk home.
const TREK_AREAS := ["trek_heart", "trek_deep", "trek_forest", "forest_stream", "forest_pass"]

const FLOORS := {
	# 入口: the entrance glade, one trail to the central clearing, two ways round to the north.
	"forest": {
		"floor": [
			Rect2i(23,29,3,6), Rect2i(20,28,10,6), # from the 裏門, entrance glade
			Rect2i(23,21,3,7), # the only trail north
			Rect2i(19,15,11,6), # central clearing
			Rect2i(12,18,7,2), Rect2i(6,20,9,6), # west: pond glade
			Rect2i(8,11,2,9), Rect2i(5,5,8,6), Rect2i(13,6,10,2), # west way north
			Rect2i(30,17,7,2), Rect2i(36,13,8,7), # east glade
			Rect2i(39,5,2,8), Rect2i(24,5,15,2), # east way north
			Rect2i(23,1,2,6)], # to the deep forest
		"water": [Rect2i(7,23,3,2)],
		"path_to": Vector2i(24,0),
		"light": [Rect2i(21,29,8,4), Rect2i(20,16,9,4), Rect2i(37,14,6,5), Rect2i(6,6,6,4), Rect2i(10,21,4,4)],
		"leaves": [Rect2i(36,13,3,3), Rect2i(5,5,3,3), Rect2i(26,31,4,3)],
		"landmarks": [["苔岩 大", Vector2i(18,27)], ["紋様の立石 光", Vector2i(22,3)], ["苔の切り株", Vector2i(44,16)]],
	},
	# 奥: two ways round to the meeting of the trails, then one narrow neck to the deepest part.
	"forest_deep": {
		"floor": [
			Rect2i(19,24,3,5), Rect2i(14,20,12,5), # from the entrance, lower glade
			Rect2i(7,21,7,2), Rect2i(3,15,7,6), Rect2i(5,8,2,7), Rect2i(5,6,12,2), # west way
			Rect2i(3,21,2,4), Rect2i(3,25,7,3), # dead end: mushroom hollow
			Rect2i(26,21,8,2), Rect2i(31,15,6,6), Rect2i(33,9,2,6), Rect2i(25,9,9,2), # east way, spring
			Rect2i(16,6,10,7), # where the ways meet
			Rect2i(19,1,2,5)], # the neck
		"water": [Rect2i(33,17,2,2)],
		"path_to": Vector2i(20,0),
		"light": [Rect2i(16,21,8,3), Rect2i(18,8,6,4)],
		"leaves": [Rect2i(3,15,7,6), Rect2i(3,25,7,3), Rect2i(16,6,3,7), Rect2i(31,19,6,2)],
		"landmarks": [["大樹 深緑", Vector2i(13,12)], ["苔岩 大", Vector2i(28,14)], ["苔の枯れ木", Vector2i(11,26)], ["紋様の立石", Vector2i(18,3)], ["紋様の立石", Vector2i(21,3)]],
	},
	# 最奥: a short trail, a side hollow, and the round clearing of the exam golem.
	"forest_heart": {
		"floor": [
			Rect2i(14,13,3,10), # from the deep forest
			Rect2i(5,16,9,3), Rect2i(4,13,4,3), # dead end: side hollow
			Rect2i(9,5,13,8), Rect2i(11,4,9,1)], # the golem's clearing
		"water": [],
		"path_to": Vector2i(15,9),
		"light": [Rect2i(11,6,9,6)],
		"leaves": [Rect2i(4,13,4,3), Rect2i(5,16,4,3)],
		"landmarks": [["紋様の立石 光", Vector2i(10,3)], ["紋様の立石 光", Vector2i(20,3)], ["紋様の立石", Vector2i(8,8)], ["紋様の立石", Vector2i(22,8)], ["苔岩 大", Vector2i(12,15)]],
	},
	# 不時着地点（3.77d）: a wide clearing where the small ship came down, a rise to the north, the trail south.
	"trek_heart": {
		"floor": [
			Rect2i(16,2,5,4), # the north rise
			Rect2i(11,6,15,9), Rect2i(26,9,5,4), # the landing clearing and its east pocket
			Rect2i(17,15,3,6), # the only trail south
			Rect2i(5,17,7,4), Rect2i(12,18,2,4), # west hollow and its link
			Rect2i(13,21,11,4), # south glade
			Rect2i(17,25,2,3)], # to the deep trek forest
		"water": [Rect2i(6,18,3,2)],
		"path_to": Vector2i(18,27),
		"light": [Rect2i(13,7,10,5), Rect2i(14,21,8,3)],
		"leaves": [Rect2i(5,17,4,3)],
		"landmarks": [["苔岩 大", Vector2i(24,13)], ["苔の切り株", Vector2i(12,7)]],
	},
	# 深部（3.77d）: two ways round a dark middle, a mushroom hollow to the east, one neck south.
	"trek_deep": {
		"floor": [
			Rect2i(17,1,11,5), # from the landing, north glade
			Rect2i(9,4,9,2), Rect2i(5,5,6,7), Rect2i(6,11,2,5), Rect2i(4,15,10,4), # west way
			Rect2i(13,17,10,2), # middle link
			Rect2i(22,13,11,5), Rect2i(29,8,3,6), Rect2i(24,6,9,2), # east rise and the spring
			Rect2i(20,18,3,6), Rect2i(16,23,13,5), # down to the south glade
			Rect2i(28,24,4,2), Rect2i(32,23,8,4), # dead end: mushroom hollow
			Rect2i(21,28,2,4)], # the neck
		"water": [Rect2i(30,10,2,2)],
		"path_to": Vector2i(22,31),
		"light": [Rect2i(18,2,8,3), Rect2i(18,24,9,3)],
		"leaves": [Rect2i(4,15,5,3), Rect2i(33,24,5,2)],
		"landmarks": [["苔岩 大", Vector2i(26,15)], ["紋様の立石", Vector2i(21,3)], ["苔の枯れ木", Vector2i(36,25)]],
	},
	# 踏破路（3.77d）: a broad middle clearing, one narrow trail south where the fallen tree lies, then the stream.
	"trek_forest": {
		"floor": [
			Rect2i(18,1,13,5), # from the deep trek forest, north glade
			Rect2i(10,4,9,2), Rect2i(5,5,7,8), Rect2i(7,12,2,5), Rect2i(4,16,10,4), Rect2i(13,17,5,2), # west way
			Rect2i(17,13,14,7), # central clearing
			Rect2i(30,15,8,2), Rect2i(36,11,6,6), Rect2i(37,7,3,4), Rect2i(31,5,10,2), # east way
			Rect2i(23,20,3,8), # the only trail south, the fallen tree lies across it
			Rect2i(18,27,13,5), # south glade
			Rect2i(23,32,2,4)], # to the stream
		"water": [Rect2i(6,17,3,2)],
		"path_to": Vector2i(24,35),
		"light": [Rect2i(19,2,10,3), Rect2i(19,14,10,4), Rect2i(19,28,9,3)],
		"leaves": [Rect2i(4,16,5,3), Rect2i(36,12,4,3)],
		"landmarks": [["大樹 深緑", Vector2i(20,15)], ["苔岩 大", Vector2i(40,12)], ["苔の切り株", Vector2i(8,17)]],
	},
	# 沢（3.59b1）: entered from the north, two long ways round to the middle glade, one neck south.
	"forest_stream": {
		"floor": [
			Rect2i(23,0,2,5), Rect2i(17,4,14,6), # from the entrance area, upper glade
			Rect2i(8,6,9,2), Rect2i(3,4,8,10), Rect2i(5,14,3,4), Rect2i(3,18,12,7), # west way
			Rect2i(31,6,6,2), Rect2i(36,4,9,11), Rect2i(40,15,3,4), Rect2i(33,19,12,6), # east way
			Rect2i(15,21,4,2), Rect2i(28,21,5,2), Rect2i(18,16,11,10), # middle glade
			Rect2i(23,26,2,4), # the neck
			Rect2i(16,29,16,5), Rect2i(23,34,2,2), # lower glade, to the pass
			Rect2i(6,25,2,4), Rect2i(3,28,11,6), # dead end: south-west hollow
			Rect2i(40,25,2,4), Rect2i(34,28,11,6)], # dead end: south-east hollow
		"water": [Rect2i(19,26,4,3), Rect2i(25,26,4,3)],
		"path_to": Vector2i(24,35),
		"light": [Rect2i(19,5,10,4), Rect2i(20,18,7,5), Rect2i(19,30,10,3)],
		"leaves": [Rect2i(3,28,5,4), Rect2i(38,4,6,4), Rect2i(34,30,5,3)],
		"landmarks": [["大樹 深緑", Vector2i(14,13)], ["苔岩 大", Vector2i(33,14)], ["苔の枯れ木", Vector2i(12,27)], ["苔の切り株", Vector2i(31,27)]],
	},
	# 峠道（3.59b1）: ledges that turn back and forth, then the glade before the boss and the boss's clearing.
	"forest_pass": {
		"floor": [
			Rect2i(23,0,2,5), Rect2i(18,4,12,5), # from the stream
			Rect2i(10,5,8,3), Rect2i(3,3,8,10), Rect2i(5,13,29,3), # west way, first ledge
			Rect2i(30,5,7,3), Rect2i(36,3,9,10), Rect2i(38,13,5,4), Rect2i(32,13,6,3), # east way
			Rect2i(35,16,4,4), Rect2i(6,19,38,3), # second ledge
			Rect2i(4,19,9,8), Rect2i(8,26,11,3), # west way down
			Rect2i(34,22,10,6), Rect2i(29,26,6,3), # east way down
			Rect2i(18,24,12,5), # glade before the boss
			Rect2i(23,29,2,2), Rect2i(15,31,18,4), # the neck, the boss's clearing
			Rect2i(3,29,9,5), Rect2i(9,28,2,1), # dead end: west shelf
			Rect2i(37,28,2,2), Rect2i(35,30,10,4)], # dead end: east shelf
		"water": [],
		"path_to": Vector2i(24,32),
		"light": [Rect2i(20,5,8,3), Rect2i(20,25,8,3), Rect2i(18,31,12,3)],
		"leaves": [Rect2i(3,3,4,4), Rect2i(40,9,5,4), Rect2i(4,30,5,3)],
		"landmarks": [["苔岩 大", Vector2i(15,11)], ["苔岩 大", Vector2i(27,18)], ["苔の枯れ木", Vector2i(30,11)], ["紋様の立石", Vector2i(21,30)], ["紋様の立石", Vector2i(27,30)]],
	},
}

static func is_forest(area: String) -> bool:
	return AREAS.has(area) or TREK_AREAS.has(area)
