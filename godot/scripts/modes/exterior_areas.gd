extends RefCounted
# Slice 3.15: the look of the eight outdoor / dungeon areas, painted with ExteriorCanvas.
# Cell numbers here follow the grids in data/maps (annex.json, dorm.json) and field_map.gd. Rule of
# thumb: tall things only stand on solid cells; walkable cells get flat art (paving, grass, flowers).

const Canvas = preload("res://scripts/modes/exterior_canvas.gd")
const Art = preload("res://scripts/core/exterior_art.gd")
const CaveLayout = preload("res://scripts/modes/cave_layout.gd")
const ForestLayout = preload("res://scripts/modes/forest_layout.gd")
const AirshipArt = preload("res://scripts/core/airship_art.gd")
const AREAS := ["out_front", "out_gate", "out_yard", "out_west", "out_east", "out_dorm", "out_port", "forest", "forest_deep", "forest_heart", "trek_heart", "trek_deep", "trek_forest", "forest_stream", "forest_pass", "cave", "cave_b2", "cave_b3"]

const PAVE_EDGE := "境 石畳 縁石"
const PAVE := "石畳 中庭の角石"
const OUTLINE := Color(35.0/255.0, 28.0/255.0, 38.0/255.0)
const RIDGE := Color(216.0/255.0, 200.0/255.0, 170.0/255.0)
const CURB := Color(173.0/255.0, 154.0/255.0, 130.0/255.0)
const SIDE_SHADE := Color(0.08, 0.05, 0.14, 0.38)

static func handles(area: String) -> bool:
	return area in AREAS

# solids: the map's collision cells (read only). reserved: cells that hold doors, people or things.
static func paint(map: Node2D, area: String, spec: Dictionary, size: Vector2i, solids: Dictionary) -> void:
	var cv := Canvas.new(map, size)
	var reserved := {}
	for c in spec.transitions: reserved[c] = true
	for p in spec.get("places", []): reserved[Vector2i(int(p[0]), int(p[1]))] = true
	match area:
		"out_front": _front(cv, reserved, solids)
		"out_gate": _gate(cv, reserved, solids)
		"out_yard": _yard(cv, reserved, solids)
		"out_west": _west(cv, reserved, solids)
		"out_east": _east(cv, reserved, solids)
		"out_dorm": _dorm(cv, reserved, solids)
		"out_port": _port(cv)
		"forest", "forest_deep", "forest_heart", "trek_heart", "trek_deep", "trek_forest", "forest_stream", "forest_pass": _forest(cv, area, spec, reserved, solids)
		"cave", "cave_b2", "cave_b3": _cave(cv, area, spec, solids)
	cv.finish()

# Stable per-cell noise, so a rebuilt map looks the same every time.
static func _hash(x: int, y: int, seed := 0) -> int:
	var n := (x * 374761393 + y * 668265263 + seed * 982451653) & 0x7fffffff
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7fffffff
	return n ^ (n >> 16)

static func _R(x: int, y: int, w: int, h: int) -> Rect2i:
	return Rect2i(x, y, w, h)

# ---- shared outdoor pieces ----
static func _pave(cv: Canvas, list: Array) -> Dictionary:
	var mask := Canvas.rects(list)
	cv.terrain(PAVE_EDGE, mask, PAVE)
	return mask

# Flat flower beds: a 32x32 bed part repeated inside a thin stone curb (as in the courtyard mock-up).
# The colour follows the bed's place, so neighbours differ.
static func _flowerbeds(cv: Canvas, list: Array) -> Dictionary:
	var kinds := ["花壇 桃と白", "花壇 黄", "花壇 青と紫", "花壇 赤と橙", "花壇 寄せ植え"]
	var all := {}
	for r: Rect2i in list:
		all.merge(Canvas.rects([r]))
		var art := Art.image(kinds[posmod(r.position.x / 3 + r.position.y / 2, kinds.size())])
		var area := Rect2i(r.position * 16 + Vector2i(1, 2), r.size * 16 - Vector2i(2, 4))
		for y in range(area.position.y, area.end.y, 32):
			for x in range(area.position.x, area.end.x, 32):
				cv.ground.blend_rect(art, Rect2i(0, 0, mini(32, area.end.x - x), mini(32, area.end.y - y)), Vector2i(x, y))
		cv.rect(area.position.x, area.position.y, area.size.x, 2, RIDGE)
		cv.rect(area.position.x, area.end.y - 3, area.size.x, 2, CURB)
		cv.rect(area.position.x, area.position.y, 2, area.size.y, RIDGE)
		cv.rect(area.end.x - 2, area.position.y, 2, area.size.y, CURB)
		cv.rect(area.position.x, area.end.y - 1, area.size.x, 1, OUTLINE)
	return all

# Flat tufts and flower clumps on open grass.
static func _meadow(cv: Canvas, used: Array, reserved: Dictionary, solids: Dictionary) -> void:
	var flowers := ["花むら 白", "花むら 黄", "花むら 桃", "花むら 青", "花むら 紫"]
	for y in range(cv.rows):
		for x in range(cv.cols):
			var c := Vector2i(x, y)
			if solids.has(c) or reserved.has(c) or used.any(func(m: Dictionary): return m.has(c)): continue
			var k := _hash(x, y) % 100
			if k < 8: cv.decal("草むら 短", x * 16 + 8, y * 16 + 14)
			elif k < 11: cv.decal("草むら 長", x * 16 + 8, y * 16 + 15)
			elif k < 14: cv.decal(flowers[_hash(x, y, 1) % flowers.size()], x * 16 + 8, y * 16 + 15)

# A building front on a block of solid cells: slate roof above, stone wall (one or two storeys) below.
# opts: door = door cell x (bottom row), door_art, window (part, "" for none), storeys,
# gables = centre cell xs (float), towers = centre cell xs (float), glass (greenhouse roof).
static func _building(cv: Canvas, cells: Rect2i, opts: Dictionary) -> void:
	var left := cells.position.x * 16
	var right := cells.end.x * 16
	var top := cells.position.y * 16
	var base := cells.end.y * 16
	var height := base - top
	var width := right - left
	var storeys: int = opts.get("storeys", 1)
	var wall_h := 64 if height >= 96 else maxi(32, height - 32)
	var doors: Array = opts.get("doors", [])
	var door_x: Array = doors.map(func(d: Array): return int(float(d[0]) * 16.0 + 8.0))
	var window: String = opts.get("window", "鎧戸の窓")
	var wall_top := base - wall_h
	cv.run("校舎の壁", left, right, wall_top, wall_h)
	if storeys == 2:
		cv.run("校舎の軒屋根", left, right, wall_top - 24)
		wall_top -= 24 + 56
		cv.run("校舎の壁", left, right, wall_top, 56, true)
	# roof: one eaves strip, then plain slate rows up to the top of the block
	var eaves := wall_top - 32
	var y := eaves
	cv.run("校舎の軒屋根", left, right, maxi(eaves, top), 32 - maxi(0, top - eaves))
	while y > top:
		var h := mini(24, y - top)
		y -= h
		cv.run("校舎の軒屋根", left, right, y, h, true)
	if opts.get("glass", false):
		var pane := Art.image("硝子窓").get_region(Art.image("硝子窓").get_used_rect())
		for gy in range(top + 6, wall_top - 24, 30):
			for gx in range(left + 6, right - 34, 31): cv.stamp(pane, gx, gy)
	cv.rect(left, top, width, 3, RIDGE)
	cv.rect(left, top + 3, width, 1, OUTLINE)
	# deep roofs (not glass): a middle ridge with a row of dormer windows, so they do not read as a flat sheet
	if eaves - top > 96 and not opts.get("glass", false):
		var ridge: int = top + (eaves - top) / 2
		cv.rect(left, ridge, width, 3, RIDGE)
		cv.rect(left, ridge + 3, width, 1, OUTLINE)
		cv.rect(left, ridge + 4, width, 5, SIDE_SHADE)
		for dx in range(left + 40, right - 72, 96):
			cv.part("硝子窓" if window == "" else window, dx + 16, ridge + 30)
			cv.part("玄関の三角屋根", dx, ridge + 8)
	# no window half hidden behind a tower
	var tower_xs: Array = (opts.get("towers", []) + opts.get("fronted", [])).map(func(t): return int(float(t) * 16.0 + 8.0))
	if window != "":
		var rows_y: Array = [base - wall_h + (14 if wall_h >= 64 else 8)]
		if storeys == 2: rows_y.append(wall_top + 14)
		for row in range(rows_y.size()):
			for wx in range(left + 24, right - 40, 48):
				if tower_xs.any(func(t: int): return absi(wx + 16 - t) < 40): continue
				if row == 0 and door_x.any(func(d: int): return absi(wx + 16 - d) < 44): continue
				cv.part(window, wx, rows_y[row])
	for g in opts.get("gables", []):
		cv.part("玄関の三角屋根", int(float(g) * 16.0 + 8.0) - 32, base - wall_h - 28)
	for i in range(doors.size()):
		var art: String = doors[i][1]
		var img := Art.image(art)
		cv.stamp(img, int(door_x[i]) - img.get_width() / 2, base - img.get_height())
	for t in opts.get("towers", []):
		var tx := int(float(t) * 16.0 + 8.0)
		cv.shadow(tx + 6, base - 2, 52, 12)
		var tower := Art.image("塔")
		cv.stamp(tower, tx - 24, base - tower.get_height())
	cv.rect(left, top, 1, height, OUTLINE)
	cv.rect(right - 1, top, 1, height, OUTLINE)
	cv.rect(right - 5, top + 4, 4, height - 4, SIDE_SHADE)
	cv.rect(left, base, width, 4, Color(0.06, 0.09, 0.23, 0.35), cv.deco)

# Hedges along the solid cells of the left and right map edge and of the top / bottom rows.
# `taken` are building blocks that already cover their cells.
static func _edges(cv: Canvas, solids: Dictionary, taken: Array, sides := true, top := true, bottom := true) -> void:
	var free := func(c: Vector2i) -> bool: return solids.has(c) and not taken.any(func(r: Rect2i): return r.has_point(c))
	if sides:
		for x in [0, cv.cols - 1]:
			var start := -1
			for y in range(cv.rows + 1):
				var solid: bool = y < cv.rows and free.call(Vector2i(x, y))
				if solid and start < 0: start = y
				elif not solid and start >= 0:
					cv.vhedge(x * 16, start * 16, maxi(32, (y - start) * 16))
					start = -1
	for row in [0, cv.rows - 1]:
		if (row == 0 and not top) or (row != 0 and not bottom): continue
		var start := -1
		for x in range(cv.cols + 1):
			var solid: bool = x < cv.cols and free.call(Vector2i(x, row))
			if solid and start < 0: start = x
			elif not solid and start >= 0:
				cv.hedge(start * 16, -14 if row == 0 else row * 16 - 4, maxi(32, (x - start) * 16))
				start = -1

# Trees standing in the edge columns, every `step` rows; `skip` rows keep the paths clear.
static func _edge_trees(cv: Canvas, solids: Dictionary, from_row: int, to_row: int, step: int, skip: Array) -> void:
	var kinds := ["広葉樹 緑", "針葉樹 明", "広葉樹 緑 別形", "糸杉 明"]
	for y in range(from_row, to_row + 1, step):
		if skip.any(func(s: int): return absi(s - y) <= 2): continue
		for x in [0, cv.cols - 1]:
			if not solids.has(Vector2i(x, y)): continue
			cv.put(kinds[_hash(x, y, 3) % kinds.size()], x * 16 + (6 if x == 0 else 10), y * 16 + 16, 34)

static func _bushes(cv: Canvas, list: Array) -> void:
	for b in list:
		cv.put(b[0], int(float(b[1]) * 16.0), int(float(b[2]) * 16.0), 26)

# ---- 前庭 ----
static func _front(cv: Canvas, reserved: Dictionary, solids: Dictionary) -> void:
	cv.fill("草 基本", cv.everywhere())
	var paved := _pave(cv, [_R(17,7,7,33), _R(19,40,3,1), _R(12,7,17,3), _R(5,19,31,7), _R(0,29,41,3),
		_R(6,26,4,3), _R(31,26,4,3), _R(6,19,3,1), _R(32,19,3,1), _R(23,9,18,2)])
	var beds := _flowerbeds(cv, [_R(3,33,6,4), _R(11,33,5,4), _R(25,33,5,4), _R(32,33,6,4), _R(26,13,1,5),
		_R(2,26,3,2), _R(36,26,3,2), _R(12,26,4,2), _R(25,26,4,2)])
	var lobby := _R(0,0,41,7)
	var chapel := _R(0,11,17,8)
	var star_tower := _R(27,12,13,7)
	# 本館 with the 大扉 (cells 19-21) and four round towers. The 大扉 is its only opening: windows beside it
	# (slice 3.20: the dark arcade arches there looked like two more ways in)
	_building(cv, lobby, {"doors": [[20.0, "正面大扉"]], "window": "", "towers": []})
	for wx in [96, 136, 496, 536]: cv.part("鎧戸の窓", wx, 62)
	for wx in [228, 266, 358, 396]: cv.part("鎧戸の窓", wx, 62)
	cv.part("玄関の三角屋根", 328 - 32, 34)
	for tx in [3, 12, 28, 37]:
		cv.shadow(tx * 16 + 14, 110, 52, 12)
		cv.part("塔", tx * 16 + 8 - 24, 0)
	cv.part("石段 広", 296, 112, cv.deco)
	# 礼拝堂 exterior
	_building(cv, chapel, {"doors": [[7.0, "正面大扉"]], "window": "灯りの窓", "gables": [7.0, 12.5], "towers": [1.5]})
	# 星見の塔: a tall round tower in front of its keep, door at cell (33,18)
	_building(cv, star_tower, {"window": "鎧戸の窓", "fronted": [33.0]})
	cv.part("塔", 33 * 16 + 8 - 24, 19 * 16 - 112)
	cv.part("通用口 扉", 33 * 16 - 8, 19 * 16 - 48)
	# the hedges stop short of the lower gate post of each side path, or they would hide it
	_edges(cv, solids, [lobby, chapel, star_tower, _R(0,31,1,2), _R(40,31,1,2)], true, false, false)
	# south wall: iron fence between stone posts, open at the 正門
	cv.run("鉄柵", 0, 19 * 16, 40 * 16 - 14, 0, false, cv.deco)
	cv.run("鉄柵", 22 * 16, 41 * 16, 40 * 16 - 14, 0, false, cv.deco)
	for px in [18, 22]: cv.put("石の門柱", px * 16 + 8, 41 * 16, 16)
	for fx in [9, 32]: cv.put_anim("噴水", fx * 16, 24 * 16, 70)
	_edge_trees(cv, solids, 22, 39, 4, [30, 33])
	cv.put("広葉樹 緑", 6, 10 * 16, 34)
	# Ways out of the sides (slice 3.20). Stone gate posts, like the 正門's, frame the paths to the 西庭 and the
	# 東庭; mossy rocks (no tree over the opening any more) frame the way to the training cave.
	for x in [0, 40]:
		cv.put("石の門柱", x * 16 + 8, 30 * 16, 16)
		cv.put("石の門柱", x * 16 + 8, 31 * 16 + 30, 16)
	cv.put("苔岩 中", 40 * 16 + 4, 10 * 16, 26)
	cv.put("苔岩 中", 40 * 16 + 4, 11 * 16 + 22, 26)
	_bushes(cv, [["茂み 丸", 1.0, 19.0], ["花の茂み 白", 15.0, 19.0], ["花の茂み 桃", 28.0, 19.0], ["茂み 丸", 39.0, 19.0]])
	for p in [[16, 33], [25, 33], [16, 25], [25, 25]]:
		cv.decal("花むら 黄", p[0] * 16 + 8, p[1] * 16 + 14)
	_meadow(cv, [paved, beds], reserved, solids)

# ---- 正門前 ----
static func _gate(cv: Canvas, reserved: Dictionary, solids: Dictionary) -> void:
	cv.fill("草 基本", cv.everywhere())
	var paved := _pave(cv, [_R(13,0,5,20), _R(18,9,9,3), _R(23,8,3,2)])
	var beds := _flowerbeds(cv, [_R(9,3,3,5), _R(19,3,2,5), _R(9,11,3,4), _R(19,13,2,3), _R(3,16,8,2), _R(20,16,8,2)])
	var house := _R(22,4,9,5)
	_building(cv, house, {"doors": [[24.0, "通用口 扉"]], "window": "硝子窓"})
	_edges(cv, solids, [house], true, false, false)
	cv.run("鉄柵", 0, 13 * 16, -12, 0, false, cv.deco)
	cv.run("鉄柵", 18 * 16, cv.cols * 16, -12, 0, false, cv.deco)
	for px in [13, 17]: cv.put("石の門柱", px * 16 + 8, 18, 16)
	# the outer gate stays shut: the world outside is not built yet
	cv.run("鉄柵", 0, 13 * 16 + 8, 20 * 16 - 14, 0, false, cv.deco)
	cv.run("鉄柵", 17 * 16 + 8, cv.cols * 16, 20 * 16 - 14, 0, false, cv.deco)
	cv.put("鉄の校門", 15 * 16 + 8, 21 * 16)
	_edge_trees(cv, solids, 3, 18, 4, [])
	_bushes(cv, [["茂み 丸", 1.8, 20.0], ["花の茂み 白", 5.0, 20.0], ["花の茂み 桃", 26.0, 20.0], ["茂み 丸", 29.2, 20.0]])
	_meadow(cv, [paved, beds], reserved, solids)

# ---- 校庭 ----
static func _yard(cv: Canvas, reserved: Dictionary, solids: Dictionary) -> void:
	cv.fill("草 基本", cv.everywhere())
	var paved := _pave(cv, [_R(29,0,3,45), _R(0,21,61,3), _R(26,42,9,2)])
	var dirt := Canvas.rects([_R(3,3,19,12), _R(36,4,22,13)])
	cv.terrain("境 土の道", dirt, "土")
	# 中央決闘円: round cobbles inside a stone curb
	var ring := {}
	for y in range(15, 30):
		for x in range(24, 37):
			if Vector2((x - 30) / 6.9, (y - 22) / 7.9).length() <= 1.0: ring[Vector2i(x, y)] = true
	cv.terrain(PAVE_EDGE, ring, "石畳 丸石")
	for m in [["床の紋章陣 紫", 7, 30], ["床の紋章陣 青", 15, 30], ["床の紋章陣 紫", 10, 37]]:
		cv.part(m[0], m[1] * 16 - 32, m[2] * 16 - 24, cv.deco)
	cv.part("床の紋章陣 青", 30 * 16 + 8 - 32, 22 * 16 + 8 - 32, cv.deco)
	# 水・土の操作場: stone-edged practice tank
	cv.water("水辺 石の岸", "水面 池", Canvas.rects([_R(38,6,10,3)]))
	# 観覧段 (solid 42-56 x 27-30): four stone tiers with benches
	cv.fill("石畳 大判", Canvas.rects([_R(42,27,15,4)]))
	for row in range(27, 31):
		cv.run("石段 広", 42 * 16, 57 * 16, row * 16)
		for i in range(5):
			cv.put("石の長椅子" if row % 2 == 1 else "木の長椅子", 42 * 16 + 24 + i * 48, row * 16 + 15)
	# 火・風の射場: barrier stones, then the practice targets (the target art stays: no exterior part)
	cv.run("石の腰壁", 5 * 16, 20 * 16, 5 * 16 - 20, 20, false, cv.deco)
	for x in [7, 12, 17]:
		_target(cv, "実技の的 円", x, 8)
		_target(cv, "実技の的 人形", x, 11)
	for c in [[42, 12], [46, 14], [50, 12]]: cv.put("岩 中" if c[1] == 12 else "苔岩 中", c[0] * 16 + 8, c[1] * 16 + 16, 22)
	for c in [[24, 15], [36, 15], [24, 29], [36, 29]]: cv.put("遺跡の柱", c[0] * 16 + 8, c[1] * 16 + 16, 22)
	var beds := _flowerbeds(cv, [_R(24,36,4,4), _R(33,36,4,4), _R(24,4,4,5), _R(33,4,2,5)])
	_edges(cv, solids, [])
	cv.run("石の腰壁", 0, 29 * 16, 45 * 16 - 20, 20, false, cv.deco)
	cv.run("石の腰壁", 32 * 16, 61 * 16, 45 * 16 - 20, 20, false, cv.deco)
	for px in [28, 32]:
		cv.put("石の門柱", px * 16 + 8, 45 * 16, 16)
		cv.put("石の門柱", px * 16 + 8, 18, 16)
	_edge_trees(cv, solids, 4, 40, 5, [22])
	_meadow(cv, [paved, dirt, ring, beds, Canvas.rects([_R(4,27,15,13)])], reserved, solids)

# Practice targets come from the interior furniture sheet (the exterior atlases have none).
static func _target(cv: Canvas, name: String, x: int, y: int) -> void:
	var part := InteriorArt.part(name)
	var atlas := AtlasTexture.new()
	atlas.atlas = part.tex
	atlas.region = part.rect
	var sprite := Sprite2D.new()
	sprite.texture = atlas
	sprite.centered = false
	sprite.position = Vector2(x * 16 + 8 - int(part.rect.size.x) / 2, y * 16 + 16)
	sprite.offset = Vector2(0, -part.rect.size.y)
	cv.shadow(x * 16 + 10, y * 16 + 14, 18, 6)
	cv.map.add_child(sprite)

# ---- 西庭 ----
static func _west(cv: Canvas, reserved: Dictionary, solids: Dictionary) -> void:
	cv.fill("草 基本", cv.everywhere())
	var paved := _pave(cv, [_R(1,15,40,2), _R(12,15,5,6), _R(19,17,3,24), _R(12,17,10,4), _R(21,29,12,2), _R(30,29,3,1),
		_R(3,17,9,3), _R(29,17,9,3)])
	var beds := _flowerbeds(cv, [_R(3,24,6,4), _R(11,24,5,4), _R(3,30,6,3), _R(11,30,5,3), _R(24,34,5,4), _R(10,35,6,3)])
	var annex := _R(0,0,41,15)
	var workshop := _R(26,22,11,7)
	_building(cv, annex, {"doors": [[14.0, "正面大扉"]], "storeys": 2, "gables": [14.0, 5.0, 23.0, 33.0], "towers": [2.0, 38.0]})
	_building(cv, workshop, {"doors": [[31.0, "通用口 扉"]], "window": "灯りの窓", "gables": [31.0]})
	_edges(cv, solids, [annex, workshop], true, false, true)
	for x in [5, 9, 31, 35]:
		cv.put("日時計", x * 16 + 8, 19 * 16, 22)
		for y in [17, 19]: cv.put("木箱", x * 16 + 8, y * 16 + 15, 14)
	for x in [3, 37]: cv.put("刈込 丸鉢", x * 16 + 8, 35 * 16, 24)
	_edge_trees(cv, solids, 20, 38, 4, [])
	_bushes(cv, [["茂み 丸", 27.0, 29.0], ["花の茂み 白", 35.5, 29.0]])
	_meadow(cv, [paved, beds], reserved, solids)

# ---- 東庭 (温室・屋内訓練場・召喚獣舎) ----
static func _east(cv: Canvas, reserved: Dictionary, solids: Dictionary) -> void:
	cv.fill("草 基本", cv.everywhere())
	var paved := _pave(cv, [_R(21,1,1,15), _R(0,15,40,2), _R(19,15,3,26), _R(9,31,12,2), _R(27,15,3,1), _R(22,28,19,1), _R(22,27,17,1)])
	var sand := Canvas.rects([_R(25,31,13,7)])
	cv.terrain("境 砂", sand, "砂")
	var soil := Canvas.rects([_R(2,36,14,3)])
	cv.terrain("境 土の道", soil, "畑の畝")
	var beds := _flowerbeds(cv, [_R(3,33,5,2), _R(11,33,5,2)])
	var greenhouse := _R(0,0,21,15)
	var training := _R(22,0,19,15)
	var beasts := _R(0,17,21,14)
	_building(cv, greenhouse, {"doors": [[9.0, "通用口 扉"]], "window": "硝子窓", "glass": true, "gables": [9.0]})
	_building(cv, training, {"doors": [[28.0, "正面大扉"]], "storeys": 2, "window": "鎧戸の窓", "gables": [28.0], "towers": [23.5, 38.5]})
	_building(cv, beasts, {"doors": [[9.0, "通用口 扉"]], "window": "灯りの窓", "gables": [4.0, 9.0, 15.0]})
	# the beast house has a timber paddock rail along its front
	cv.run("木柵 横", 0, 7 * 16, 31 * 16 - 18, 20, false, cv.deco)
	cv.run("木柵 横", 12 * 16, 21 * 16, 31 * 16 - 18, 20, false, cv.deco)
	_edges(cv, solids, [greenhouse, training, beasts])
	# the waiting bench row (solid 22-38 x 26)
	for i in range(6): cv.put("木の長椅子", 22 * 16 + 22 + i * 46, 27 * 16, 40)
	for x in [3, 16]: cv.put("刈込 二段鉢", x * 16, 15 * 16, 22)
	_bushes(cv, [["実の茂み 赤", 1.2, 15.0], ["花の茂み 桃", 19.5, 15.0], ["茂み 丸", 1.2, 31.0], ["茂み 小", 19.8, 31.0]])
	_edge_trees(cv, solids, 33, 39, 4, [])
	_meadow(cv, [paved, sand, soil, beds], reserved, solids)

# ---- 寮エリア ----
static func _dorm(cv: Canvas, reserved: Dictionary, solids: Dictionary) -> void:
	cv.fill("草 基本", cv.everywhere())
	var paved := _pave(cv, [_R(1,13,63,3), _R(1,27,64,3), _R(1,41,63,3), _R(24,13,17,17), _R(30,29,5,22), _R(31,50,3,1),
		_R(31,9,3,4), _R(24,9,17,2), _R(11,13,3,1), _R(51,13,3,1)])
	var beds := _flowerbeds(cv, [_R(25,17,4,5), _R(36,17,4,5), _R(26,45,3,4), _R(36,45,3,4), _R(25,32,4,6), _R(36,32,4,6),
		_R(4,45,8,3), _R(53,45,8,3), _R(15,45,7,3), _R(43,45,7,3)])
	var blocks: Array = []
	# 第1〜6寮: same school stonework, told apart by windows, gables and towers
	var dorms := [
		[_R(2,30,21,11), 12.0, "鎧戸の窓", [12.0], [4.0, 20.0]], [_R(42,30,21,11), 52.0, "硝子窓", [47.0, 52.0, 57.0], []],
		[_R(2,16,21,11), 12.0, "灯りの窓", [7.0, 12.0, 17.0], []], [_R(42,16,21,11), 52.0, "鎧戸の窓", [52.0], [44.0, 60.0]],
		[_R(2,2,21,11), 12.0, "硝子窓", [12.0], [4.0]], [_R(42,2,21,11), 52.0, "灯りの窓", [52.0], [60.0]]]
	for d in dorms:
		blocks.append(d[0])
		_building(cv, d[0], {"doors": [[d[1], "正面大扉"]], "window": d[2], "gables": d[3], "towers": d[4], "storeys": 2})
	var bath := _R(24,0,17,9)
	blocks.append(bath)
	_building(cv, bath, {"doors": [[32.0, "通用口 扉"]], "window": "硝子窓", "gables": [27.0, 32.0, 37.0]})
	_edges(cv, solids, blocks)
	cv.put_anim("噴水", 32 * 16 + 8, 28 * 16, 76)
	for y in [27, 30]: cv.put("石の門柱", 63 * 16 + 8, y * 16 + 6, 16) # the way to the 飛空艇港
	# 並木: the only solid cells along the south walk are the map's south wall
	var kinds := ["広葉樹 緑", "広葉樹 緑 別形", "広葉樹 若葉", "針葉樹 明"]
	var i := 0
	for x in range(2, 64, 4):
		if x >= 28 and x <= 36: continue
		cv.put(kinds[i % kinds.size()], x * 16, 51 * 16 + 20)
		i += 1
	for x in [29, 35]: cv.put("石の門柱", x * 16 + 8, 51 * 16, 16)
	for p in [[27, 43], [37, 43], [27, 49], [37, 49]]: cv.decal("花むら 白", p[0] * 16 + 8, p[1] * 16 + 14)
	_meadow(cv, [paved, beds], reserved, solids)

# ---- 飛空艇港 (slice 3.44) ----
# A stone apron on a cliff above the forest. The large airship floats north of it at the gangway, far too big for the
# screen (slice 3.50: its propellers under the keel hang down to the rail); the three small
# ones lie east of their piers to the south. The large one is named so that the departure can fly it away.
# Slice 3.61: two large berths and six small ones; the eastern berths stay empty.
static func _port(cv: Canvas) -> void:
	_sky(cv)
	# the cliff under the apron
	for x in range(0, cv.cols * 16):
		var depth := 26 + _hash(x / 6, 0, 41) % 9
		for y in range(19 * 16, 19 * 16 + depth):
			var k := _hash(x / 5, y / 4, 42) % 3
			cv.ground.set_pixel(x, y, [Color("6d5f58"), Color("5b4e4d"), Color("7d6d62")][k].darkened(float(y - 19 * 16) / 60.0))
		cv.ground.set_pixel(x, 19 * 16 + depth, OUTLINE)
	var apron := Canvas.rects([_R(0,13,cv.cols,6)])
	cv.fill("石畳 大判", apron)
	_pave(cv, [_R(0,14,cv.cols - 2,3)])
	cv.rect(0, 13 * 16, cv.cols * 16, 3, RIDGE)
	cv.rect(0, 19 * 16 - 4, cv.cols * 16, 4, CURB)
	cv.rect(cv.cols * 16 - 2, 13 * 16, 2, 6 * 16, OUTLINE)
	# Slice 3.72: the guard house where the 6th machine waits between flights.
	_building(cv, _R(30,14,7,4), {"doors": [[33.0, "通用口 扉"]], "window": "硝子窓"})
	# gangway and piers (slice 3.83: the port is wide enough for two great ships and six small ones)
	_planks(cv, _R(51,11,3,2))
	cv.rect(51 * 16, 10 * 16, 3 * 16, 16, Color("a97442")) # up to the boarding door, which the moored hull covers down to y 162
	_planks(cv, _R(149,11,3,2)) # the empty large berth: the gangway ends at a rail over the sky
	for x in [4, 17, 30, 43, 56, 69, 82, 95, 108, 121, 134, 147, 160, 173, 186]: _planks(cv, _R(x,19,2,7))
	# rails along the open edges, broken at the gangway and the piers
	for span in [[0, 51], [54, 149], [152, 200]]: cv.run("木柵 横", span[0] * 16, span[1] * 16, 13 * 16 - 16, 20, false, cv.deco)
	for span in [[0, 4], [6, 17], [19, 30], [32, 43], [45, 56], [58, 69], [71, 82], [84, 95], [97, 108], [110, 121], [123, 134], [136, 147], [149, 160], [162, 173], [175, 186], [188, 200]]: cv.run("木柵 横", span[0] * 16, span[1] * 16, 19 * 16 - 6, 20, false, cv.deco)
	for x in [2, 3, 36, 37, 38]: cv.put("木箱", x * 16 + 8, 14 * 16 - 1, 14)
	cv.run("木柵 横", 149 * 16, 152 * 16, 11 * 16 - 16, 20, false, cv.deco)
	for x in [50, 54, 148, 152]: cv.put("石の門柱", x * 16 + 8, 13 * 16 + 4, 16)
	# Slice 3.83: the great ship hangs lower (hang 70) so her boarding door meets the gangway; at 1,500 wide
	# the door sits higher up the hull, and with the old hang it floated a body's length above the planks.
	_ship(cv, "AirshipLarge", AirshipArt.large_frames(1500, 918), 52 * 16 + 8, 11 * 16, 70)
	# Slice 3.59d: the third small ship was lost in the forest; it is back in the second year (to be made then).
	var gs: Node = cv.map._game_state()
	var lost: bool = gs != null and gs.data.flags.get("ch01.bond_crashed", false) and gs.data.year < 2
	for i in range(2 if lost else 3):
		var left: int = [8, 32, 56][i] * 16 + 4
		# Slice 3.78: the small ships are twice the size they were (a ship for thirty-odd people). They sort at
		# the apron's north edge so people on the apron walk in front of the balloons; the picture itself
		# still hangs over the piers at the old height (bottom = 13*16 + hang = 25*16).
		# Slice 4.26: the ships hang 36px lower than 3.78 left them. Their balloons reached up to the apron's
		# walking rows, so anyone crossing the apron stood inside the balloon's picture and looked as if they
		# were riding on top of it. Lowered, the balloon's top stays below the apron's south edge.
		# Slice 4.29: the sort line moves from the apron's edge to the balloon's equator (the picture does not
		# move: the hang shrinks by the same amount). Chiba's point: a ship floating beside the pier stands
		# IN FRONT of anyone on the pier's far side or at the apron's edge, so the balloon must draw over
		# them; only someone on the near side of the equator line draws over the balloon. Sorting at the
		# apron made every pier walker draw over the whole balloon, feet at its middle -- riding on it.
		_ship(cv, "AirshipSmall%d" % (i + 1), AirshipArt.frames(256, 152, 2), left + 64, 339 + i % 2 * 6, 97)
		# mooring rope from the pier
		cv.rect(left - 5, 23 * 16 + 36, 14, 2, Color("c8b48a"), cv.deco)

# `bottom` is where the ship sorts against people; `hang` pixels of the picture reach below it.
static func _ship(cv: Canvas, node_name: String, textures: Array, cx: int, bottom: int, hang := 0) -> void:
	var size: Vector2 = textures[0].get_size()
	var ship := Sprite2D.new()
	ship.name = node_name
	ship.texture = textures[0]
	ship.centered = false
	ship.position = Vector2(cx - int(size.x) / 2, bottom)
	ship.offset = Vector2(0, hang - size.y)
	cv.map.add_child(ship)
	cv.animator.entries.append([ship, textures])

static func _planks(cv: Canvas, cells: Rect2i) -> void:
	var r := Rect2i(cells.position * 16, cells.size * 16)
	cv.rect(r.position.x - 3, r.position.y, r.size.x + 6, r.size.y, OUTLINE)
	cv.rect(r.position.x - 2, r.position.y, r.size.x + 4, r.size.y, Color("6f4328"))
	for y in range(r.position.y, r.end.y, 8):
		cv.rect(r.position.x, y, r.size.x, 7, Color("b9824c") if (y / 8) % 2 == 0 else Color("a97442"))
		cv.rect(r.position.x, y, r.size.x, 1, Color("d6a468"))
	for y in range(r.position.y, r.end.y, 32):
		for x in [r.position.x - 4, r.end.x - 1]:
			cv.rect(x, y + 8, 5, 12, OUTLINE)
			cv.rect(x + 1, y + 9, 3, 10, Color("8d5a34"))

# Sky, then the forest far below fading into haze toward the horizon (airship-ref.jpg).
static func _sky(cv: Canvas) -> void:
	var w := cv.cols * 16
	var h := cv.rows * 16
	const HORIZON := 72
	for y in range(HORIZON):
		cv.ground.fill_rect(Rect2i(0, y, w, 1), Color("4a90dc").lerp(Color("cdeefa"), floorf(float(y) / HORIZON * 8.0) / 8.0))
	for i in range(w / 50): # as dense on the wider port (slice 3.61) as before
		var cx := _hash(i, 0, 51) % w
		var cy := 8 + _hash(i, 1, 51) % 44
		for p in range(4): cv.ground.fill_rect(Rect2i(cx + p * 11 - 20, cy - (p % 3) * 3, 22, 4 + (p % 2) * 3), Color(0.95, 0.98, 1.0))
	var haze := Color("c4e8ec")
	cv.ground.fill_rect(Rect2i(0, HORIZON, w, h - HORIZON), Color("1f5a3c"))
	# rows of treetops, small and pale far away, larger and darker near the bottom
	var y := HORIZON
	var row := 0
	while y < h + 8:
		var near := clampf(float(y - HORIZON) / 260.0, 0.0, 1.0)
		var r := 3 + int(near * 6.0)
		for x in range(-r + (row % 2) * r, w + r, r * 2):
			var jx := x + _hash(x, row, 52) % 3 - 1
			for dy in range(-r, r + 1):
				var half := int((dy + r) * 0.55) if dy < r - 1 else r / 2
				var py := y + dy
				if py < HORIZON - 4 or py >= h: continue
				var c := Color("2f7a4a") if dy < 0 else Color("23623f")
				c = c.lerp(haze, 1.0 - clampf(near * 1.5, 0.0, 1.0))
				var x0 := maxi(0, jx - half)
				var x1 := mini(w, jx + half + 1)
				if x1 > x0:
					cv.ground.fill_rect(Rect2i(x0, py, x1 - x0, 1), c)
					cv.ground.fill_rect(Rect2i(x0, py, mini(2, x1 - x0), 1), c.lightened(0.15))
		y += maxi(4, r + 1)
		row += 1

# ---- 学院の森 (slice 3.40: three areas, forest_layout.gd) ----
static func _forest(cv: Canvas, area: String, spec: Dictionary, reserved: Dictionary, solids: Dictionary) -> void:
	var data: Dictionary = ForestLayout.FLOORS[area]
	var water := Canvas.rects(data.water)
	var open := Canvas.rects(data.floor)
	for c in spec.transitions: open[c] = true
	var woods := {}
	for c: Vector2i in cv.everywhere():
		if not open.has(c) and not water.has(c): woods[c] = true
	cv.fill("森の草", cv.everywhere())
	cv.fill("森の草 落ち葉", Canvas.rects(data.leaves))
	cv.terrain("境 草", Canvas.rects(data.light), "草 基本")
	cv.fill("森の草 暗", woods)
	cv.terrain("境 森の草", woods)
	cv.terrain("境 土の道", _walked_path(spec, solids, cv, Vector2i(spec.spawn), data.path_to), "土")
	if not water.is_empty():
		cv.water("水辺 土の岸", "水面 池", water)
		var pool: Rect2i = data.water[0]
		cv.decal("蓮の葉 二枚", pool.position.x * 16 + 14, pool.position.y * 16 + 22)
		cv.decal("蓮の花", pool.end.x * 16 - 12, pool.end.y * 16 - 4)
	# walkable ground clutter (all low and flat)
	var clutter := ["草むら 短", "草むら 短", "草むら 短", "草むら 長", "シダ", "シダ 深緑", "花むら 白", "花むら 黄", "花むら 桃", "花むら 青", "小石", "小石 茶"]
	for y in range(cv.rows):
		for x in range(cv.cols):
			var c := Vector2i(x, y)
			if not open.has(c) or solids.has(c) or reserved.has(c) or _hash(x, y, 5) % 100 >= 12: continue
			cv.decal(clutter[_hash(x, y, 6) % clutter.size()], x * 16 + 8 + _hash(x, y, 7) % 5 - 2, y * 16 + 15)
	var marked := {}
	for p in data.landmarks:
		var at: Vector2i = p[1]
		cv.put(p[0], at.x * 16 + 8, at.y * 16 + 16, 30)
		for dx in [-1, 0, 1]: marked[at + Vector2i(dx, 0)] = true
	_woods(cv, woods, open, water, marked)

# The trees around the trails. Rows run north to south, so a nearer tree covers a farther one. Only what stands just
# south of open ground is a y-sorted sprite (low, so it hides little of whoever walks there); everything else is
# painted into the ground image, which keeps the node count small on a phone.
static func _woods(cv: Canvas, woods: Dictionary, open: Dictionary, water: Dictionary, marked: Dictionary) -> void:
	var trees := ["広葉樹 緑", "針葉樹", "広葉樹 深緑", "針葉樹 明", "広葉樹 緑 別形", "大樹 深緑", "白樺", "針葉樹"]
	var bushes := ["茂み 深緑", "茂み 丸", "茂み 深緑", "茂み 丸", "花の茂み 白", "苔の切り株", "実の茂み 赤", "苔岩 中"]
	var clear := func(x: int, y: int) -> bool: return not open.has(Vector2i(x, y)) and not water.has(Vector2i(x, y))
	for y in range(cv.rows):
		for x in range(cv.cols):
			var c := Vector2i(x, y)
			if not woods.has(c) or marked.has(c): continue
			var k := _hash(x, y, 11)
			var cx := x * 16 + 8
			var by := y * 16 + 16
			var bush: String = bushes[k % 4] if k % 13 != 0 else bushes[4 + (k / 13) % 4]
			if open.has(c + Vector2i.UP) or water.has(c + Vector2i.UP):
				cv.put(bush, cx, by + 2)
				continue
			# a tall tree only where its crown covers no open ground
			var room := (x + y / 2) % 2 == 0 and y % 2 == 0
			for dy in [-3, -2, -1]:
				for dx in [-1, 0, 1]:
					if room and not clear.call(x + dx, y + dy): room = false
			cv.decal(bush, cx, by + 1, cv.ground)
			if room: cv.decal(trees[(k / 7) % trees.size()], cx + k % 5 - 2, by + k % 3, cv.ground)

# ---- 訓練洞窟 ----
static func _cave(cv: Canvas, area: String, spec: Dictionary, solids: Dictionary) -> void:
	var data: Dictionary = CaveLayout.FLOORS[area]
	var water := Canvas.rects(data.water)
	var open := Canvas.rects(data.floor)
	open.merge(water)
	for c in spec.transitions: open[c] = true
	cv.fill("洞窟の床 茶", cv.everywhere())
	var floor_only := func(list: Array) -> Dictionary:
		var out := {}
		for c: Vector2i in Canvas.rects(list):
			if open.has(c) and not water.has(c): out[c] = true
		return out
	cv.terrain("境 洞窟の暗がり床", floor_only.call(data.dark), "洞窟の床 暗")
	cv.terrain("境 洞窟の踏み道", _walked_path(spec, solids, cv, Vector2i(spec.spawn), data.path_to), "洞窟の床 踏み道")
	cv.terrain("境 洞窟の小石床", floor_only.call(data.pebble), "洞窟の床 茶 小石多")
	cv.terrain("縁 苔の広がり", floor_only.call(data.moss))
	cv.terrain("縁 遺跡の敷石", floor_only.call(data.ruins), "遺跡の敷石")
	# water bodies with their rocky shore
	for r in data.water:
		cv.water("岸 地底の水 茶岩", "地底の水", Canvas.rects([r]))
	# wall faces: a solid cell with open ground within 3 cells below shows the rock face (48px)
	var face := {} # cell -> 1..3 (distance to the floor below)
	var top := {}
	for y in range(cv.rows):
		for x in range(cv.cols):
			var c := Vector2i(x, y)
			if open.has(c): continue
			for k in [1, 2, 3]:
				if open.has(c + Vector2i(0, k)):
					face[c] = k
					break
			if not face.has(c): top[c] = true
	for c: Vector2i in face:
		var art := "岩壁 茶 別形" if (c.x / 4) % 2 == 0 else "岩壁 茶"
		if area == "cave_b3": art = "岩壁 茶 地層"
		elif area == "cave_b2" and c.x >= 12 and c.x <= 29: art = "岩壁 茶 濡れ"
		elif area == "cave_b2" or (c.x >= 4 and c.x <= 12): art = "岩壁 茶 苔"
		var row: int = (3 - int(face[c])) * 16
		cv.ground.blit_rect(Art.image(art), Rect2i(posmod(c.x * 16, 64), row, 16, 16), c * 16)
		for side in [[-1, "左"], [1, "右"]]:
			if open.has(c + Vector2i(int(side[0]), 0)):
				cv.ground.blend_rect(Art.image("岩壁の端の陰 " + str(side[1])), Rect2i(0, row, 16, 16), c * 16)
	cv.terrain("天端の縁 茶", top, "岩の天端 茶")
	# contact shadows on the floor
	for c: Vector2i in open:
		if water.has(c): continue
		if face.has(c + Vector2i.UP):
			cv.rect(c.x * 16, c.y * 16, 16, 3, Color(0.06, 0.04, 0.14, 0.46), cv.deco)
			cv.rect(c.x * 16, c.y * 16 + 3, 16, 4, Color(0.06, 0.04, 0.14, 0.26), cv.deco)
		if c.x > 0 and not open.has(c + Vector2i.LEFT): cv.rect(c.x * 16, c.y * 16, 5, 16, Color(0.06, 0.04, 0.14, 0.3), cv.deco)
	var lights: Array = [] # [x, y, radius, strength, tint]
	_cave_dressing(cv, area, open, water, face, solids, spec, lights)
	_cave_light(cv, area, lights)

# The shortest walk from the entrance to the deepest hall, used for the trodden-path texture.
static func _walked_path(spec: Dictionary, solids: Dictionary, cv: Canvas, from: Vector2i, to: Vector2i) -> Dictionary:
	var previous := {from: from}
	var queue: Array[Vector2i] = [from]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		for d in [Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT]:
			var n: Vector2i = c + d
			if not cv.inside(n) or solids.has(n) or previous.has(n): continue
			previous[n] = c
			queue.append(n)
	var path := {}
	if previous.has(to):
		var at := to
		while at != from:
			path[at] = true
			at = previous[at]
		path[from] = true
	return path

const WARM := Color(1.0, 0.59, 0.24)
const BLUE := Color(0.35, 0.71, 1.0)
const GREEN := Color(0.31, 0.9, 0.63)
const VIOLET := Color(0.71, 0.43, 1.0)

const LIGHT_TINTS := {"warm": WARM, "blue": BLUE, "green": GREEN, "violet": VIOLET, "day": Color(0.86, 0.9, 1.0)}

static func _cave_dressing(cv: Canvas, area: String, open: Dictionary, water: Dictionary, face: Dictionary, solids: Dictionary, spec: Dictionary, lights: Array) -> void:
	var data: Dictionary = CaveLayout.FLOORS[area]
	var used := {} # columns of wall already dressed, so props do not pile up
	var taken := func(c: Vector2i) -> bool:
		return used.keys().any(func(u: Vector2i): return absi(u.x - c.x) <= 1 and absi(u.y - c.y) <= 1)
	# stairs stand in a north wall, 3x3 cells around the link cell; nothing else is dressed there
	for at: Vector2i in data.stairs:
		cv.decal(data.stairs[at], at.x * 16 + 8, at.y * 16 + 16)
		for y in range(-2, 1):
			for x in range(-1, 2): used[at + Vector2i(x, y)] = true
	# waterfalls into a pool (the cell is the left column of the water's top row)
	for at: Vector2i in data.falls:
		cv.put_anim("滝 地底", at.x * 16, at.y * 16)
		used[at + Vector2i(-1, -1)] = true; used[at + Vector2i(0, -1)] = true
	# wall torches on faces with floor right below
	for at: Vector2i in data.torches:
		var c := _nearest_face_foot(face, at, taken)
		if c.x < 0: continue
		used[c] = true
		var x := c.x * 16 + 8
		var y := c.y * 16 + 8
		cv.put_anim("壁の松明", x, y, 0, lights.size() % 3)
		lights.append([x, y - 12, 62, 1.0, WARM])
	# crystals and glowing mushrooms grow from solid cells at the foot of the walls
	for g in data.glows:
		var c := _nearest_solid_foot(open, solids, cv, g[1], taken, Art.trimmed(g[0]).get_height() > 24)
		if c.x < 0: continue
		used[c] = true
		cv.put(g[0], c.x * 16 + 8, c.y * 16 + 16)
		lights.append([c.x * 16 + 8, c.y * 16 + 6, 42, 0.8, LIGHT_TINTS[g[2]]])
	# stalagmites at wall feet, stalactites hanging from the tops of tall faces
	var feet: Array = []
	for c: Vector2i in face:
		if face[c] == 1: feet.append(c)
	feet.sort()
	for c: Vector2i in feet:
		if taken.call(c): continue
		var k := _hash(c.x, c.y, 21) % 10
		if k < 4:
			used[c] = true
			cv.put(["石筍 茶 小", "石筍 茶 小", "石筍 茶 中", "岩 小 茶"][k], c.x * 16 + 8, c.y * 16 + 15)
		elif k < 6 and face.has(c + Vector2i(0, -2)):
			used[c] = true
			cv.decal("鍾乳石 茶 中" if k == 4 else "鍾乳石 茶 小", c.x * 16 + 8, c.y * 16 - 2)
		elif k == 6:
			cv.decal("垂れ蔦" if c.x < 12 else "垂れ苔 短", c.x * 16 + 8, c.y * 16 - 2)
	# dressing on the dark rock tops
	var n := 0
	for y in range(1, cv.rows - 1):
		for x in range(1, cv.cols - 1):
			var c := Vector2i(x, y)
			if open.has(c) or face.has(c) or taken.call(c) or _hash(x, y, 31) % 27 != 0: continue
			# keep these off the cells just under a floor, so nothing tall leans over it
			if open.has(c + Vector2i.UP) or open.has(c + Vector2i(0, -2)): continue
			used[c] = true
			cv.decal(["岩 中 茶", "洞窟の小石 茶", "岩 小 茶", "石筍 茶 群"][n % 4], x * 16 + 8, y * 16 + 16)
			n += 1
	# the rock obstacles keep their cells
	for entry in spec.objects:
		var at: Vector2i = entry[1]
		cv.put("岩 中 茶", at.x * 16 + 8, at.y * 16 + 16, 22)
	# flat litter on the floor
	for d in data.litter:
		var c := Vector2i(d[1], d[2])
		if open.has(c) and not water.has(c): cv.decal(d[0], c.x * 16 + 8, c.y * 16 + 14)
	if data.emblem.x >= 0:
		cv.part("床の紋章陣 青", data.emblem.x * 16 + 8 - 32, data.emblem.y * 16 + 8 - 32, cv.deco)
	# the magic circle, pool glints, stair lamps and the daylight at the entrance
	for l in data.lights: lights.append([l[0], l[1], l[2], l[3], LIGHT_TINTS[l[4]]])

static func _nearest_face_foot(face: Dictionary, at: Vector2i, taken: Callable) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_d := 4.0
	for c: Vector2i in face:
		if face[c] != 1 or taken.call(c): continue
		var d := Vector2(c - at).length()
		if d < best_d or (d == best_d and c < best):
			best = c
			best_d = d
	return best

# A solid cell next to open ground, preferring the one under a floor edge or at a wall foot.
# Tall art must not stand just south of open ground, or it would hide whoever walks there.
static func _nearest_solid_foot(open: Dictionary, solids: Dictionary, cv: Canvas, at: Vector2i, taken: Callable, tall: bool) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_d := 4.0
	for y in range(at.y - 3, at.y + 4):
		for x in range(at.x - 3, at.x + 4):
			var c := Vector2i(x, y)
			if not cv.inside(c) or open.has(c) or not solids.has(c) or taken.call(c): continue
			if tall and (open.has(c + Vector2i.UP) or open.has(c + Vector2i(0, -2))): continue
			if not (open.has(c + Vector2i.DOWN) or open.has(c + Vector2i.LEFT) or open.has(c + Vector2i.RIGHT)): continue
			var d := Vector2(c - at).length()
			if d < best_d:
				best = c
				best_d = d
	return best

static var _light_cache: Dictionary = {} # area id -> ImageTexture

# Darkness with pools of light, plus a soft tint around each source. One texture above the whole map
# (characters included), built once. Values are stepped with a Bayer dither to stay pixel-art like.
static func _cave_light(cv: Canvas, area: String, lights: Array) -> void:
	if not _light_cache.has(area):
		var w := cv.cols * 16
		var h := cv.rows * 16
		var level := PackedFloat32Array(); level.resize(w * h)
		var tint_a := PackedFloat32Array(); tint_a.resize(w * h)
		var tint := PackedColorArray(); tint.resize(w * h)
		for l in lights:
			var lx: int = l[0]
			var ly: int = l[1]
			var radius := float(l[2])
			var reach := int(radius * 1.35) + 1
			for y in range(maxi(0, ly - reach), mini(h, ly + reach)):
				for x in range(maxi(0, lx - reach), mini(w, lx + reach)):
					var d := Vector2(x - lx, (y - ly) * 1.2).length() / radius
					var i := y * w + x
					level[i] = maxf(level[i], clampf(1.35 - d, 0.0, 1.0) * float(l[3]))
					var a := 0.13 if d < 0.28 else 0.08 if d < 0.5 else 0.035 if d < 0.7 else 0.0
					if a > tint_a[i]:
						tint_a[i] = a
						tint[i] = l[4]
		var bayer := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
		var bytes := PackedByteArray(); bytes.resize(w * h * 4)
		var dark := Color(0.047, 0.024, 0.125)
		for y in range(h):
			for x in range(w):
				var i := y * w + x
				var q := floorf(level[i] * 4.0 + float(bayer[(y % 4) * 4 + x % 4]) / 16.0 * 0.6) / 4.0
				var a1 := clampf(0.50 - q * 0.56, 0.0, 1.0)
				var a2 := tint_a[i]
				var a := a2 + a1 * (1.0 - a2)
				var color := dark
				if a > 0.0: color = (tint[i] * a2 + dark * (a1 * (1.0 - a2))) / a
				bytes[i * 4] = int(color.r * 255.0)
				bytes[i * 4 + 1] = int(color.g * 255.0)
				bytes[i * 4 + 2] = int(color.b * 255.0)
				bytes[i * 4 + 3] = int(a * 255.0)
		_light_cache[area] = ImageTexture.create_from_image(Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, bytes))
	var overlay := Sprite2D.new()
	overlay.name = "CaveLight"
	overlay.texture = _light_cache[area]
	overlay.centered = false
	overlay.z_index = 5
	cv.map.add_child(overlay)
