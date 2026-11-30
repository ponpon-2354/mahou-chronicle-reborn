extends RefCounted
# Slice 3.19: the training cave, three floors. B1 keeps the old area id "cave" (guard, save location, quests,
# cave_return), B2 and B3 are new. Cells outside "floor" are dark wall. field_map.gd builds the collision from
# floor / water (and the rocks of its MAPS entry); exterior_areas.gd paints from the rest.
# Stairs are one link cell in the north wall of a room: the 48x48 art covers x-1..x+1, y-2..y. Arrivals are
# two cells to the side of the other stair, under solid wall, so a held "up" cannot bounce between floors.

const AREAS := ["cave", "cave_b2", "cave_b3"]

const FLOORS := {
	# B1: entrance, a big loop (north way / south way to the central hall), two dead ends, the way down.
	"cave": {
		"floor": [
			Rect2i(1,26,6,1), # entrance passage (cave_enter)
			Rect2i(7,22,7,6), # entrance hall
			Rect2i(9,14,2,8), Rect2i(4,9,7,5), # north way, north-west room
			Rect2i(4,3,2,6), Rect2i(6,3,5,3), # dead end: bone nook
			Rect2i(11,10,11,2), Rect2i(22,8,8,7), # north way to the central hall
			Rect2i(14,25,9,2), Rect2i(23,22,7,6), Rect2i(26,15,2,7), # south way
			Rect2i(30,10,7,2), Rect2i(35,6,2,4), Rect2i(37,3,8,6), # stair hall
			Rect2i(30,24,8,2), Rect2i(36,18,7,6)], # dead end: pool room
		"water": [Rect2i(7,27,3,1), Rect2i(39,18,4,3)],
		"stairs": {Vector2i(41,2): "下り階段"},
		"path_to": Vector2i(41,2),
		"dark": [Rect2i(1,26,5,1), Rect2i(4,3,2,3), Rect2i(30,24,3,2), Rect2i(9,17,1,3), Rect2i(26,17,2,3)],
		"pebble": [Rect2i(4,11,3,3), Rect2i(14,25,3,2), Rect2i(24,25,4,3), Rect2i(35,6,2,3), Rect2i(22,8,3,2)],
		"moss": [Rect2i(11,25,3,3), Rect2i(36,21,3,3), Rect2i(4,9,3,2), Rect2i(27,13,3,2)],
		"ruins": [],
		"falls": [],
		"torches": [Vector2i(4,24), Vector2i(10,20), Vector2i(8,7), Vector2i(17,8), Vector2i(26,6), Vector2i(25,19), Vector2i(33,8), Vector2i(39,1), Vector2i(43,1), Vector2i(19,23)],
		"glows": [["光きのこ 青 群れ", Vector2i(3,25), "blue"], ["水晶 紫 中", Vector2i(3,9), "violet"], ["光きのこ 緑 群れ", Vector2i(11,3), "green"],
			["水晶 青 中", Vector2i(30,8), "blue"], ["傘広きのこ 緑", Vector2i(13,21), "green"], ["水晶 琥珀 中", Vector2i(22,22), "warm"],
			["水晶 青 大", Vector2i(43,18), "blue"], ["光きのこ 紫 群れ", Vector2i(30,27), "violet"], ["水晶 青 小", Vector2i(45,6), "blue"], ["水晶 紫 小", Vector2i(21,14), "violet"]],
		"litter": [["洞窟の小石 茶", 3, 26], ["骨の散らばり", 7, 4], ["頭蓋骨", 9, 3], ["苔だまり 中", 12, 24], ["骨の山", 24, 12], ["洞窟の小石 茶", 17, 10],
			["苔だまり 点々", 37, 22], ["宝石 青", 38, 19], ["骨の散らばり", 28, 24], ["洞窟の小石 茶", 40, 7], ["苔だまり 点々", 6, 12]],
		"emblem": Vector2i(-1,-1),
		"lights": [[8*16, 27*16+8, 40, 0.5, "green"], [41*16, 19*16+8, 52, 0.55, "green"], [8, 26*16+8, 64, 0.9, "day"], [41*16+8, 2*16, 44, 0.7, "warm"]],
	},
	# B2: a loop around the way up, the spring room (水場, cave_calm) that cannot be avoided, two dead ends.
	"cave_b2": {
		"floor": [
			Rect2i(3,21,8,4), # foot of the stairs
			Rect2i(9,13,2,8), Rect2i(1,11,2,12), Rect2i(3,9,8,4), # loop: two ways to the west room
			Rect2i(11,23,8,2), Rect2i(19,21,6,5), # dead end: mushroom room
			Rect2i(11,10,5,2), # the only mouth of the spring room (cave_calm)
			Rect2i(16,8,12,9), # spring room; walk along its walls
			Rect2i(28,14,6,2), Rect2i(32,10,2,4), Rect2i(31,5,8,5), # to the way down
			Rect2i(32,16,2,4), Rect2i(32,20,6,4)], # dead end: old camp
		"water": [Rect2i(20,10,6,4)],
		"stairs": {Vector2i(5,20): "上り階段", Vector2i(36,4): "下り階段"},
		"path_to": Vector2i(36,4),
		"dark": [Rect2i(1,15,2,4), Rect2i(11,23,4,2), Rect2i(32,16,2,3), Rect2i(9,15,2,3)],
		"pebble": [Rect2i(3,21,3,2), Rect2i(28,14,3,2), Rect2i(32,22,4,2), Rect2i(31,8,3,2)],
		"moss": [Rect2i(16,8,3,3), Rect2i(17,14,4,3), Rect2i(25,15,3,2), Rect2i(22,23,3,3), Rect2i(3,9,3,2)],
		"ruins": [],
		"falls": [Vector2i(23,8)],
		"torches": [Vector2i(9,19), Vector2i(7,7), Vector2i(13,8), Vector2i(18,6), Vector2i(27,6), Vector2i(30,12), Vector2i(32,3), Vector2i(38,3), Vector2i(15,21)],
		"glows": [["光きのこ 緑 群れ", Vector2i(18,20), "green"], ["傘広きのこ 緑", Vector2i(25,26), "green"], ["光きのこ 青 群れ", Vector2i(28,7), "blue"],
			["水晶 青 中", Vector2i(15,13), "blue"], ["水晶 紫 中", Vector2i(2,8), "violet"], ["水晶 青 大", Vector2i(29,17), "blue"],
			["水晶 琥珀 中", Vector2i(38,24), "warm"], ["水晶 紫 小", Vector2i(39,9), "violet"], ["光きのこ 紫 群れ", Vector2i(3,25), "violet"]],
		"litter": [["苔だまり 中", 18, 15], ["苔だまり 点々", 26, 9], ["洞窟の小石 茶", 19, 9], ["骨の散らばり", 34, 22], ["洞窟の小石 茶", 5, 10],
			["苔だまり 点々", 21, 24], ["頭蓋骨", 1, 18], ["洞窟の小石 茶", 33, 6], ["苔だまり 中", 24, 16]],
		"emblem": Vector2i(-1,-1),
		"lights": [[22*16, 12*16, 56, 0.55, "green"], [25*16, 13*16, 48, 0.55, "green"], [5*16+8, 20*16, 44, 0.7, "warm"], [36*16+8, 4*16, 44, 0.7, "warm"]],
	},
	# B3: two ways to the spore room (胞子の間, cave_panic), then up to the deepest hall where Mira waits.
	"cave_b3": {
		"floor": [
			Rect2i(2,19,7,3), # foot of the stairs
			Rect2i(9,19,9,2), # low way
			Rect2i(7,12,2,7), Rect2i(5,9,8,3), Rect2i(13,10,3,2), Rect2i(14,12,2,7), # high way (loop)
			Rect2i(6,6,2,3), Rect2i(6,3,5,3), # dead end: still water
			Rect2i(18,14,8,7), # spore room
			Rect2i(22,8,2,6), # the way up
			Rect2i(19,3,11,5)], # deepest hall
		"water": [Rect2i(9,3,2,2), Rect2i(28,3,2,3), Rect2i(19,3,1,2)],
		"stairs": {Vector2i(4,18): "上り階段"},
		"path_to": Vector2i(24,5),
		"dark": [Rect2i(9,19,4,2), Rect2i(14,14,2,3), Rect2i(6,6,2,2)],
		"pebble": [Rect2i(5,9,3,2), Rect2i(18,18,3,3), Rect2i(23,14,3,2)],
		"moss": [Rect2i(18,14,3,3), Rect2i(23,18,3,3), Rect2i(6,4,3,2)],
		"ruins": [Rect2i(20,3,8,5), Rect2i(22,8,2,2)],
		"falls": [],
		"torches": [Vector2i(7,17), Vector2i(11,8), Vector2i(11,17), Vector2i(21,1), Vector2i(26,1), Vector2i(25,12)],
		"glows": [["光きのこ 紫 群れ", Vector2i(17,13), "violet"], ["大きのこ 紫", Vector2i(26,21), "violet"], ["光きのこ 緑 群れ", Vector2i(26,13), "green"],
			["傘広きのこ 紫", Vector2i(17,17), "violet"], ["水晶 青 中", Vector2i(5,3), "blue"], ["水晶 紫 中", Vector2i(4,10), "violet"],
			["水晶 青 大", Vector2i(30,3), "blue"], ["水晶 青 小", Vector2i(18,7), "blue"]],
		"litter": [["苔だまり 中", 19, 15], ["苔だまり 点々", 24, 19], ["苔だまり 点々", 19, 20], ["骨の山", 8, 5], ["頭蓋骨", 12, 9], ["洞窟の小石 茶", 3, 20], ["宝石 青", 28, 7]],
		"emblem": Vector2i(24,4),
		"lights": [[24*16+8, 4*16+14, 60, 0.8, "blue"], [29*16, 4*16, 46, 0.55, "green"], [10*16, 4*16, 36, 0.5, "green"], [4*16+8, 18*16, 44, 0.7, "warm"]],
	},
}

static func is_cave(area: String) -> bool:
	return AREAS.has(area)

# Set of cells covered by a list of rects.
static func cells(list: Array) -> Dictionary:
	var out := {}
	for r: Rect2i in list:
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x): out[Vector2i(x, y)] = true
	return out
