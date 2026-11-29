#!/usr/bin/env python3
"""Generate godot/data/maps/annex.json: the outdoor areas and the annex (別館) of slice 3.13.

Source: ~/workspace/mahou-academy-design/design.md (sections 2-1, 2-5, 2-6, 3-1, 3-2).
Grid glyphs (same as honkan): # wall, . floor, : rug, = stairs, D link cell (door or stairs),
@ arrival, T B S P W M solid furniture (one art per glyph), C decor (walkable).
Visual-only art on walkable floor (the magic circles, the duel circle) goes in `decor`.
Links to the main building and to the legacy areas (dorm, tower, cave, forest) are written in
godot/scripts/modes/field_map.gd LEGACY_LINKS and MAPS, not here.
Run from the repo root: python3 tools/gen_annex.py
"""
import json
from pathlib import Path

OUT = Path(__file__).resolve().parents[1] / 'godot' / 'data' / 'maps' / 'annex.json'

AREAS = []


def grid(w, h, fill='.'):
    return [[fill] * w for _ in range(h)]


def rect(g, x0, y0, x1, y1, ch):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            g[y][x] = ch


def cells(g, pts, ch='D'):
    for x, y in pts:
        g[y][x] = ch


def area(id_, name, look, g, furn, decor=(), places=(), npcs=(), spawn=(1, 1)):
    h = len(g)
    w = len(g[0])
    AREAS.append({'id': id_, 'name': name, 'look': look, 'grid': g, 'size': [w, h], 'furn': furn,
                  'decor': list(decor), 'places': [list(p) for p in places], 'npcs': [list(n) for n in npcs],
                  'spawn': list(spawn), 'links': []})


def find(id_):
    return next(a for a in AREAS if a['id'] == id_)


def link(a, cells_a, b, cells_b, arr_a, arr_b):
    """Stepping on a's cells puts you in b at arr_b; stepping on b's cells puts you in a at arr_a."""
    find(a)['links'].append({'cells': [list(c) for c in cells_a], 'to': b, 'arrive': list(arr_b)})
    find(b)['links'].append({'cells': [list(c) for c in cells_b], 'to': a, 'arrive': list(arr_a)})


# ---- 前庭 out_front (41x41, design 2-1 and 3-2 No.1, 3, 5, 6) --------------------------------
def front():
    g = grid(41, 41)
    rect(g, 0, 0, 40, 6, '#')                 # the lobby's facade (north) and its wall line
    rect(g, 0, 7, 0, 40, '#')                 # west edge
    rect(g, 40, 7, 40, 40, '#')               # east edge
    rect(g, 0, 40, 40, 40, '#')               # south edge (gate door below)
    rect(g, 27, 12, 39, 18, '#')              # 星見の塔 (the tower block; its door faces south)
    cells(g, [(19, 6), (20, 6), (21, 6)])     # 大扉 to the lobby (design No.3)
    cells(g, [(19, 40), (20, 40), (21, 40)])  # 正門 to the gate (No.1)
    cells(g, [(0, 30)])                       # 小道 to the west garden (No.6)
    cells(g, [(33, 18)])                      # 星見の塔 (No.5), linked from field_map.gd
    cells(g, [(40, 10), (40, 20)])            # temporary: cave and forest until 東庭 exists (see report)
    cells(g, [(0, 9)])                        # the dorm (legacy, 「前庭の西」 in the story text), cross-file
    rect(g, 7, 21, 10, 23, 'B')               # 泉 (left)
    rect(g, 30, 21, 33, 23, 'B')              # 泉 (right, mirrored)
    area('out_front', '前庭', 'front', g, {'B': '石の浴槽'}, spawn=(20, 20))


# ---- 正門前 out_gate (31x21) and 守衛所 guard (11x9) ----------------------------------------
def gate():
    g = grid(31, 21)
    rect(g, 0, 0, 30, 0, '#')
    rect(g, 0, 20, 30, 20, '#')               # south: 校外は未実装
    rect(g, 0, 1, 0, 20, '#')
    rect(g, 30, 1, 30, 20, '#')
    rect(g, 22, 4, 30, 8, '#')                # 守衛所の建物
    cells(g, [(14, 0), (15, 0), (16, 0)])     # to the front (No.1)
    cells(g, [(24, 8)])                       # to the guard house (No.2)
    area('out_gate', '正門前', 'gate', g, {}, decor=[('鉄の両開き', 14, 0, 3, 1)], spawn=(15, 10))


def guard():
    g = grid(11, 9)
    rect(g, 0, 0, 10, 0, '#')
    rect(g, 0, 1, 0, 8, '#')
    rect(g, 10, 1, 10, 8, '#')
    rect(g, 0, 8, 10, 8, '#')
    cells(g, [(5, 8)])
    area('guard', '守衛所', 'council', g, {'T': '貸出カウンター', 'S': '椅子 奥向き'},
         spawn=(5, 5))


# ---- 校庭 out_yard (61x45, design 2-6 and 3-2 No.13, 57, 58, 59) -----------------------------
def yard():
    g = grid(61, 45)
    rect(g, 0, 0, 60, 0, '#')
    rect(g, 0, 44, 60, 44, '#')
    rect(g, 0, 1, 0, 43, '#')
    rect(g, 60, 1, 60, 43, '#')
    cells(g, [(29, 44), (30, 44), (31, 44)])  # 裏大扉 to the north hall (cross-file, field_map.gd)
    cells(g, [(0, 22)])                       # 小道 to the west garden (No.57)
    # 火・風の射場 (4-22, 4-17): barrier stone behind the targets, six targets
    rect(g, 5, 4, 19, 4, 'W')
    for x in (7, 12, 17):
        g[8][x] = 'M'
        g[11][x] = 'T'
    # 水・土の操作場 (38-56, 4-17): shallow tank and movable rocks
    rect(g, 38, 6, 47, 8, 'B')
    for x, y in ((42, 12), (46, 14), (50, 12)):
        g[y][x] = 'P'
    # 中央決闘円 (24-36, 15-29): floor pattern, walkable; four corner pillars
    for x, y in ((24, 15), (36, 15), (24, 29), (36, 29)):
        g[y][x] = 'P'
    # 観覧段 (42-56, 27-38): four tiers, drawn as benches
    rect(g, 42, 27, 56, 30, 'S')
    decor = [
        ('丸石敷き 灰', 24, 15, 13, 15),
        ('床の魔法陣 紫', 4, 27, 6, 5), ('床の魔法陣 青', 12, 27, 6, 5), ('床の魔法陣 紫', 7, 34, 7, 5),
    ]
    area('out_yard', '校庭', 'yard', g,
         {'W': '壁 石レンガ 灰', 'M': '実技の的 円', 'T': '実技の的 人形', 'B': '石の浴槽', 'P': '柱 灰石', 'S': '長椅子 木'},
         decor=decor, spawn=(30, 21))


# ---- 西庭 out_west (41x41, design 2-5 西庭 and 3-2 No.6, 57, 60, 61) -------------------------
def west():
    g = grid(41, 41)
    rect(g, 0, 0, 40, 13, '#')                # 別館の建物（北）
    rect(g, 0, 14, 40, 14, '#')
    rect(g, 0, 15, 0, 40, '#')
    rect(g, 40, 15, 40, 40, '#')
    rect(g, 0, 40, 40, 40, '#')
    cells(g, [(13, 14), (14, 14), (15, 14)])  # 大扉 to the 食堂 (No.60)
    cells(g, [(40, 16)])                      # to the 校庭 (No.57)
    cells(g, [(20, 40)])                      # to the 前庭 (No.6)
    rect(g, 26, 22, 36, 28, '#')              # 魔導工房の建物
    cells(g, [(31, 28)])                      # 扉 to the workshop (No.61)
    furn = {'T': '丸卓 食事', 'S': '丸椅子', 'B': '観葉 円錐樹'}
    area('out_west', '西庭', 'west', g, furn,
         spawn=(20, 30))
    w = find('out_west')
    for x in (5, 9, 31, 35):
        w['grid'][18][x] = 'T'
    for x in (5, 9, 31, 35):
        w['grid'][17][x] = 'S'
        w['grid'][19][x] = 'S'
    w['grid'][34][3] = 'B'
    w['grid'][34][37] = 'B'


# ---- 別館1F 食堂 an1_dining (41x25, design 2-5) ---------------------------------------------
def dining():
    g = grid(41, 25)
    rect(g, 0, 0, 40, 1, '#')
    rect(g, 0, 2, 0, 24, '#')
    rect(g, 40, 2, 40, 24, '#')
    rect(g, 0, 24, 40, 24, '#')
    cells(g, [(8, 1)])                        # to the kitchen (No.62)
    cells(g, [(19, 24), (20, 24), (21, 24)])  # 大扉 to the west garden (No.60)
    g[4][36] = '='
    g[4][38] = '='
    cells(g, [(37, 4)])                       # stairs to the shop (No.63)
    rect(g, 24, 2, 34, 2, 'B')                # 配膳台
    # 8人机12台: three rows of four, 5 cells each, chairs above and below
    for y in (8, 13, 18):
        for x0 in (3, 12, 21, 30):
            rect(g, x0, y, x0 + 4, y, 'T')
            for x in (x0, x0 + 4):            # chairs at the ends, so the middle of the table row stays open
                g[y - 1][x] = 'S'
                g[y + 1][x] = 'S'
    furn = {'T': '長食卓 樫', 'S': '椅子 奥向き', 'B': '配膳カウンター'}
    area('an1_dining', '別館1F食堂', 'dining', g, furn, spawn=(2, 10))


# ---- 厨房 an_kitchen (17x11, design 2-5) ----------------------------------------------------
def kitchen():
    g = grid(17, 11)
    rect(g, 0, 0, 16, 0, '#')
    rect(g, 0, 10, 16, 10, '#')
    rect(g, 0, 1, 0, 9, '#')
    rect(g, 16, 1, 16, 9, '#')
    cells(g, [(8, 10)])                       # to the dining (No.62)
    rect(g, 2, 1, 4, 1, 'T')                  # 調理台
    g[1][6] = 'M'                             # 大鍋
    rect(g, 12, 1, 15, 1, 'B')                # 食料棚
    rect(g, 10, 5, 14, 5, 'T')
    area('an_kitchen', '厨房', 'dining', g, {'T': '調理台', 'M': '大釜 緑', 'B': '食料棚'}, spawn=(8, 5))


# ---- 別館2F 売店 an2_shop (35x21, design 2-5) ----------------------------------------------
def shop():
    g = grid(35, 21)
    rect(g, 0, 0, 34, 0, '#')
    rect(g, 0, 20, 34, 20, '#')
    rect(g, 0, 1, 0, 19, '#')
    rect(g, 34, 1, 34, 19, '#')
    g[18][30] = '='
    g[18][32] = '='
    cells(g, [(31, 18)])                      # stairs from the dining (No.63)
    rect(g, 12, 2, 17, 2, 'B')                # 会計台（角カウンター）
    rect(g, 2, 4, 8, 4, 'M')                  # 道具・杖
    rect(g, 22, 4, 28, 4, 'P')                # 書籍・文具
    rect(g, 4, 9, 6, 9, 'T')                  # 菓子・季節品
    rect(g, 14, 9, 16, 9, 'T')
    rect(g, 5, 14, 7, 14, 'T')
    rect(g, 25, 14, 27, 14, 'T')
    g[6][33] = 'W'
    g[19][1] = 'W'
    g[19][33] = 'W'
    places = [[x, 2, 'shop', 'shop'] for x in range(12, 18)]
    furn = {'B': '角カウンター', 'M': '陳列棚 杖', 'P': '陳列棚 本', 'T': '木箱 林檎', 'W': '観葉 広葉'}
    area('an2_shop', '別館2F売店', 'shop', g, furn, places=places,
         npcs=[['shopkeeper', [14, 1]]], spawn=(5, 7))


# ---- 魔導工房 workshop (17x13, design 2-5 西庭) ---------------------------------------------
def workshop():
    g = grid(17, 13)
    rect(g, 0, 0, 16, 0, '#')
    rect(g, 0, 12, 16, 12, '#')
    rect(g, 0, 1, 0, 11, '#')
    rect(g, 16, 1, 16, 11, '#')
    cells(g, [(8, 12)])                       # to the 西庭 (No.61)
    rect(g, 2, 1, 14, 1, 'B')                 # 薬品棚
    rect(g, 2, 4, 5, 4, 'T')
    rect(g, 10, 4, 13, 4, 'T')
    g[7][7] = 'M'
    g[6][3] = 'S'
    g[6][11] = 'S'
    area('workshop', '魔導工房', 'lab', g, {'B': '薬品棚', 'T': '作業台 調合', 'M': '大釜 紫', 'S': '丸椅子'}, spawn=(8, 10))


front()
gate()
guard()
yard()
west()
dining()
kitchen()
shop()
workshop()

# ---- links inside this file (design 3-2). Cross-file links are in field_map.gd LEGACY_LINKS ----
link('out_front', [(0, 30)], 'out_west', [(20, 40)], (1, 30), (20, 39))                      # No.6
link('out_gate', [(14, 0), (15, 0), (16, 0)], 'out_front', [(19, 40), (20, 40), (21, 40)],
     (15, 1), (20, 39))                                                                       # No.1
link('out_gate', [(24, 8)], 'guard', [(5, 8)], (24, 9), (5, 7))                               # No.2
link('out_yard', [(0, 22)], 'out_west', [(40, 16)], (1, 22), (39, 16))                        # No.57
link('out_west', [(13, 14), (14, 14), (15, 14)], 'an1_dining', [(19, 24), (20, 24), (21, 24)],
     (14, 15), (20, 23))                                                                      # No.60
link('out_west', [(31, 28)], 'workshop', [(8, 12)], (31, 29), (8, 11))                       # No.61
link('an1_dining', [(8, 1)], 'an_kitchen', [(8, 10)], (8, 2), (8, 9))                        # No.62
link('an1_dining', [(37, 4)], 'an2_shop', [(31, 18)], (37, 5), (31, 17))                     # No.63

def runs_of(g, glyph):
    """Connected same-glyph blocks as [x, y, w, h]: horizontal runs, merged downward when identical."""
    h = len(g)
    w = len(g[0])
    seen = set()
    out = []
    for y in range(h):
        for x in range(w):
            if g[y][x] != glyph or (x, y) in seen:
                continue
            x1 = x
            while x1 + 1 < w and g[y][x1 + 1] == glyph and (x1 + 1, y) not in seen:
                x1 += 1
            y1 = y
            while y1 + 1 < h and all(g[y1 + 1][xx] == glyph and (xx, y1 + 1) not in seen for xx in range(x, x1 + 1)):
                y1 += 1
            for yy in range(y, y1 + 1):
                for xx in range(x, x1 + 1):
                    seen.add((xx, yy))
            out.append([x, y, x1 - x + 1, y1 - y + 1])
    return out


def export(a):
    g = a['grid']
    objects = []
    for glyph, art in a['furn'].items():
        for (x, y, w, h) in runs_of(g, glyph):
            objects.append({'art': art, 'at': [x, y], 'w': w, 'h': h})
    for art, x, y, w, h in a['decor']:
        objects.append({'art': art, 'at': [x, y], 'w': w, 'h': h})
    return {'id': a['id'], 'name': a['name'], 'look': a['look'], 'size': a['size'],
            'grid': [''.join(r) for r in g], 'spawn': a['spawn'], 'links': a['links'],
            'objects': objects, 'places': a['places'], 'npcs': a['npcs']}


OUT.write_text(json.dumps([export(a) for a in AREAS], ensure_ascii=False, indent=1) + '\n', encoding='utf-8')
print(f'wrote {len(AREAS)} areas to {OUT}')
