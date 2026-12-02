extends RefCounted
# Slice 3.40: the academy forest, three areas in a row. The entrance keeps the old area id "forest" (guard, save
# location, quests, ambient people, the way to the 東庭); "forest_deep" and "forest_heart" (the exam golem) are new.
# Cells outside "floor" are trees. field_map.gd builds the collision from floor / water; exterior_areas.gd paints.
# The areas are linked by one cell in the north / south edge; the way back from the golem is the way in, southwards.

const AREAS := ["forest", "forest_deep", "forest_heart"]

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
}

static func is_forest(area: String) -> bool:
	return AREAS.has(area)
