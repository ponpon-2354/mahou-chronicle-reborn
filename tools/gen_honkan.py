#!/usr/bin/env python3
"""Generate godot/data/maps/honkan.json: the main academy building (本館) of slice 3.12.

Source: ~/workspace/mahou-academy-design/design.md (sections 2-2, 2-3, 3-1, 3-2).
Grid glyphs: # wall, . floor, : rug, = stairs, D link cell (door/stairs), @ arrival,
T B S P W M solid furniture (one art per run), C decor (walkable).
Run from the repo root: python3 tools/gen_honkan.py
"""
import json
from pathlib import Path

TEACHERS = [t['name'] for t in json.loads((Path(__file__).resolve().parents[1] / 'godot' / 'data' / 'npc' / 'teachers.json').read_text(encoding='utf-8'))]
OUT = Path(__file__).resolve().parents[1] / 'godot' / 'data' / 'maps' / 'honkan.json'

# ---- source ASCII (design.md 2-2 / 2-3, extracted to tools/honkan_ascii.txt) --------------
def load_ascii():
    blocks, cur = {}, None
    for line in (Path(__file__).resolve().parent / 'honkan_ascii.txt').read_text(encoding='utf-8').split('\n'):
        if line.startswith('[') and line.endswith(']'):
            cur = line[1:-1]; blocks[cur] = []
        elif cur and line:
            blocks[cur].append(line)
    return blocks

ASCII = load_ascii()
LOBBY, CLS, M2HALL, HM, DM, LAB = (ASCII[k] for k in ('LOBBY', 'CLS', 'M2HALL', 'HM', 'DM', 'LAB'))

def pad(rows, w, h):
    rows = [r.ljust(w, '#')[:w] for r in rows]
    while len(rows) < h:
        rows.append('#' * w)
    return [list(r) for r in rows[:h]]

def corridor(doors_north, west_d=False, east_d=False):
    """75x11 corridor: row 0 and row 10 walls, row 1 wall with doors, rows 2-9 floor."""
    g = [['#'] * 75 for _ in range(11)]
    for y in range(2, 10):
        for x in range(1, 74):
            g[y][x] = '.'
    for x in doors_north:
        g[1][x] = 'D'
    if west_d: g[6][0] = 'D'
    if east_d: g[6][74] = 'D'
    return g

def lab_grid():
    return pad(LAB, 9, 9)

def build_grid(src, w, h):
    return pad(src, w, h)

def set_rect(g, x0, y0, x1, y1, ch):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            g[y][x] = ch

def north_hall():
    g = [['#'] * 31 for _ in range(13)]
    for y in range(2, 12):
        for x in range(1, 30):
            g[y][x] = '.'
    g[6][0] = 'D'; g[6][30] = 'D'          # infirmary (west), council (east)
    g[10][15] = 'D'; g[10][14] = '='; g[10][16] = '='  # basement stairs (legacy basement)
    g[12][5] = 'D'; g[12][25] = 'D'         # to the lobby
    g[1][14] = g[1][15] = g[1][16] = 'D'    # 裏大扉 to the校庭 (slice 3.13, cross-file: field_map.gd LEGACY_LINKS)
    set_rect(g, 2, 2, 4, 2, 'B'); set_rect(g, 26, 2, 28, 2, 'B')
    set_rect(g, 9, 6, 11, 6, 'S'); set_rect(g, 19, 6, 21, 6, 'S')
    return g

def infirmary():
    g = [['#'] * 17 for _ in range(13)]
    for y in range(1, 12):
        for x in range(1, 16):
            g[y][x] = '.'
    g[6][16] = 'D'
    for y in (3, 8):
        for x0 in (2, 7, 12):
            set_rect(g, x0, y, x0 + 2, y, 'T')
    set_rect(g, 5, 1, 6, 1, 'B')  # between two beds: a bed covers anything behind it
    return g

def council():
    g = [['#'] * 15 for _ in range(11)]
    for y in range(1, 10):
        for x in range(1, 14):
            g[y][x] = '.'
    g[5][0] = 'D'
    set_rect(g, 3, 5, 9, 5, 'T')
    for x in (3, 5, 7, 9):
        g[4][x] = 'S'; g[6][x] = 'S'
    set_rect(g, 12, 8, 13, 8, 'B')
    return g

def meeting():
    g = [['#'] * 15 for _ in range(13)]
    for y in range(2, 12):
        for x in range(1, 14):
            g[y][x] = '.'
    g[12][7] = 'D'
    set_rect(g, 6, 5, 8, 7, 'T')
    for (x, y) in [(5, 6), (9, 6), (7, 4), (7, 8)]: g[y][x] = 'S'
    return g

def hall_main():
    g = [['#'] * 31 for _ in range(27)]
    for y in range(2, 26):
        for x in range(1, 30):
            g[y][x] = '.'
    set_rect(g, 9, 2, 21, 7, ':')
    g[3][14] = 'T'
    for y in (10, 12, 14, 16, 18):
        set_rect(g, 1, y, 6, y, 'S'); set_rect(g, 24, y, 29, y, 'S')
    g[20][30] = 'D'
    return g

def lib_main():
    g = [['#'] * 41 for _ in range(31)]
    for y in range(1, 30):
        for x in range(1, 40):
            g[y][x] = '.'
    g[24][0] = 'D'
    for y in (7, 10, 13, 16, 19, 22, 25, 28):
        set_rect(g, 2, y, 15, y, 'B')
    for y in (8, 14, 20, 26):
        set_rect(g, 21, y, 24, y, 'T'); set_rect(g, 27, y, 30, y, 'T')
        g[y][20] = 'S'; g[y][31] = 'S'
    set_rect(g, 33, 28, 37, 28, 'T')
    g[4][36] = 'D'; g[4][35] = '='; g[4][37] = '='
    return g

def lib_upper():
    g = [['#'] * 41 for _ in range(15)]
    for y in range(1, 14):
        for x in range(1, 40):
            g[y][x] = '.'
    set_rect(g, 2, 1, 18, 1, 'B'); set_rect(g, 19, 1, 21, 1, 'W'); set_rect(g, 22, 1, 38, 1, 'B')
    for y in (5, 9):
        for x0 in (4, 10, 16, 22, 28, 34):
            set_rect(g, x0, y, x0 + 1, y, 'T')
    g[12][36] = 'D'
    return g

def corridor_w(west_end_d, east_end_d, doors):
    return corridor(doors, west_d=west_end_d, east_d=east_end_d)

# ---- areas -------------------------------------------------------------------------------
# furn: glyph -> art name ("T3" for a 3-wide run of T). art names exist in interior39 atlases.
AREAS = []

def open_wall_row(g):
    """Wall-mounted things (W: boards, windows, shields) hang on the wall (row 1), so the floor below them is open."""
    for x, ch in enumerate(g[2]):
        if ch == 'W': g[2][x] = '.'

def area(id_, name, look, grid, furn, places=None, npcs=None, spawn=None, decor=()):
    h = len(grid); w = len(grid[0])
    for row in grid: assert len(row) == w, (id_, len(row), w)
    AREAS.append({'id': id_, 'name': name, 'look': look, 'grid': grid, 'furn': furn,
                  'places': places or [], 'npcs': npcs or [], 'spawn': spawn, 'size': [w, h], 'links': [], 'decor': list(decor)})

LOOK_FURN_LOBBY = {'B': '掲示板 大', 'T': '長机 二人用', 'S': '長椅子 赤', 'P': '柱 大理石'}
area('m1_lobby', '本館1F大ロビー', 'lobby', build_grid(LOBBY, 31, 25), LOOK_FURN_LOBBY,
     places=[[3, 21, 'board', 'quest_board'], [4, 21, 'board', 'quest_board'], [5, 21, 'board', 'quest_board']], spawn=[15, 23])

corr_w_doors = [7, 22, 37, 52, 67]
area('m1_west', '本館1F西廊下', 'corridor', corridor_w(True, True, corr_w_doors), {'S': '長椅子 木'}, spawn=[37, 6])
area('m1_east', '本館1F東廊下', 'corridor', corridor_w(True, True, corr_w_doors), {'S': '長椅子 木'}, spawn=[37, 6])
area('m1_north', '本館1F北ホール', 'north', north_hall(), {'B': '箪笥 樫', 'S': '長椅子 木', 'T': '丸卓 食事'}, spawn=[15, 9])
area('infirmary', '医務室', 'infirmary', infirmary(), {'T': '医務寝台 白', 'B': '薬棚 白木'},
     places=[[x, y, 'infirmary', 'bed'] for y in (3, 8) for x0 in (2, 7, 12) for x in (x0, x0 + 1, x0 + 2)], spawn=[15, 6])
area('council', '学生自治会室', 'council', council(), {'T': '長机 二人用', 'S': '椅子 奥向き', 'B': '本棚 低'}, spawn=[1, 5])
area('hall_main', '講堂', 'hall_main', hall_main(), {'S': '長椅子 木', 'T': '教卓 書見台'},
     spawn=[15, 9])  # headmaster / vice are only here for the ceremony (data/npc/scripted.json)
area('lib_main', '図書室', 'library', lib_main(), {'B': '本棚 低', 'T': '閲覧机 灯', 'S': '丸椅子'}, spawn=[1, 24])
area('lib_upper', '図書室・上段回廊', 'lib_upper', lib_upper(), {'B': '本棚 幅広', 'T': '閲覧机 巻物', 'W': '巻物の大棚'}, spawn=[36, 11])

CLS_MARKS = {
    'cls_01': ('燭台 三灯',), 'cls_02': ('薬瓶台車',), 'cls_03': ('梟の止まり木',),
    'cls_04': ('台座の水晶',), 'cls_05': ('銅の蒸留塔',), 'cls_06': ('大釜 緑',),
    'cls_07': ('天球儀',), 'cls_08': ('姿見',), 'cls_09': ('標本筒 青',),
    'cls_10': ('巻物ラック',),
}
CLS_NAMES = {'cls_01': '元素魔法', 'cls_02': '治癒術', 'cls_03': '召喚契約', 'cls_04': '結界防護', 'cls_05': '変成錬金',
             'cls_06': '魔法薬', 'cls_07': '占星予知', 'cls_08': '幻影精神', 'cls_09': '魔導具工学', 'cls_10': '古代魔法史'}
for i in range(1, 11):
    cid = f'cls_{i:02d}'
    g = pad(CLS, 15, 13)
    mark_art = CLS_MARKS[cid][0]
    g[3][1] = 'M'; g[3][13] = 'M'
    places = []
    if cid == 'cls_01':
        places = [[6, 4, 'classroom', 'lesson'], [7, 4, 'classroom', 'lesson'], [8, 4, 'classroom', 'lesson']]
    open_wall_row(g)
    furn = {'T': '生徒机', 'T3': '教師机', 'B': '本棚 細', 'S': '椅子 奥向き', 'M': mark_art}
    area(cid, f'教室（{CLS_NAMES[cid]}）', 'classroom', g, furn, places=places,
         npcs=[], spawn=[7, 11], decor=[('黒板 大 星陣', 4, 1, 7, 1)])

m2w = corridor(list(range(5, 75, 7))[:10], west_d=False, east_d=True)
m2e = corridor(list(range(5, 75, 7))[:10], west_d=True, east_d=False)
area('m2_west', '本館2F西研究廊下', 'corridor', m2w, {}, spawn=[37, 6])
area('m2_east', '本館2F東研究廊下', 'corridor', m2e, {}, spawn=[37, 6])
hm_g = pad(HM, 21, 19)
open_wall_row(hm_g)
for y in (12, 14):  # one statue on each side: only its own cell is solid
    for x in (2, 18): hm_g[y][x] = '.'
dm_g = pad(DM, 15, 13)
open_wall_row(dm_g)
area('hm_room', '校長室', 'principal', hm_g, {'B': '高本棚 赤褐', 'T': '校長の重厚机', 'C': '玉座風の椅子', 'S': '像 賢者', 'P': '柱 大理石'},
     places=[[x, 6, 'npc', 'headmaster'] for x in range(8, 13)], npcs=[['headmaster', [10, 4]]], spawn=[10, 17], decor=[('薔薇窓', 8, 1, 2, 1), ('薔薇窓', 11, 1, 2, 1)])
area('dm_room', '副校長室', 'vice', dm_g, {'B': '本棚 細', 'T': '副校長の机', 'C': '椅子 奥向き', 'S': '椅子 奥向き'},
     places=[[x, 5, 'npc', 'elena'] for x in range(5, 10)], spawn=[7, 11], decor=[('飾り盾と剣', 6, 1, 3, 1)])
m2_g = pad(M2HALL, 31, 17)
set_rect(m2_g, 26, 14, 28, 14, 'M')            # mock device on the right-hand bench
area('m2_hall', '本館2F階段ホール', 'stair_hall', m2_g,
     {'B': '高本棚 樫', 'W': '窓とカーテン 白', 'P': '柱 大理石', 'S': '椅子 奥向き', 'C': '椅子 奥向き', 'M': '実技の的 人形'},
     places=[[x, 14, 'lab', 'mock_device'] for x in (26, 27, 28)], spawn=[15, 15])
for i in range(20):
    lid = f'lab_{i + 1:02d}'
    area(lid, f'研究室（T{i + 1:02d} {TEACHERS[i]}）', 'lab', lab_grid(), {'B': '本棚 細', 'C': '椅子 奥向き', 'T': '地球儀', 'T3': '教師机', 'S': '丸椅子'}, spawn=[4, 7])

# Fix up the meeting room (grid built above) and register it.
area('meeting', '教員会議室', 'meeting', meeting(), {'T': '丸卓 食事', 'S': '丸椅子'}, spawn=[7, 11],
     decor=[('世界地図', 3, 1, 3, 1), ('星図', 9, 1, 3, 1)])

# ---- links (design 3-2): (area_a, cells_a, area_b, cells_b, arrive_a, arrive_b) ------------
LINKS = []
def link(a, ca, b, cb, arr_a, arr_b):
    LINKS.append((a, ca, b, cb, arr_a, arr_b))

link('m1_lobby', [(0, 15)], 'm1_west', [(74, 6)], (1, 15), (73, 6))
link('m1_lobby', [(30, 15)], 'm1_east', [(0, 6)], (29, 15), (1, 6))
link('m1_lobby', [(5, 1)], 'm1_north', [(5, 12)], (5, 2), (5, 11))
link('m1_lobby', [(25, 1)], 'm1_north', [(25, 12)], (25, 2), (25, 11))
link('m1_lobby', [(14, 4), (15, 4), (16, 4)], 'm2_hall', [(14, 16), (15, 16), (16, 16)], (15, 5), (15, 15))
link('m1_west', [(0, 6)], 'hall_main', [(30, 20)], (1, 6), (29, 20))
for x, cid in zip(corr_w_doors, ['cls_01', 'cls_02', 'cls_03', 'cls_04', 'cls_05']):
    link('m1_west', [(x, 1)], cid, [(7, 12)], (x, 2), (7, 11))
for x, cid in zip(corr_w_doors, ['cls_06', 'cls_07', 'cls_08', 'cls_09', 'cls_10']):
    link('m1_east', [(x, 1)], cid, [(7, 12)], (x, 2), (7, 11))
link('m1_east', [(74, 6)], 'lib_main', [(0, 24)], (73, 6), (1, 24))
link('m1_north', [(0, 6)], 'infirmary', [(16, 6)], (1, 6), (15, 6))
link('m1_north', [(30, 6)], 'council', [(0, 5)], (29, 6), (1, 5))
link('lib_main', [(36, 4)], 'lib_upper', [(36, 12)], (36, 5), (36, 11))
link('m2_hall', [(14, 1), (15, 1), (16, 1)], 'hm_room', [(9, 18), (10, 18), (11, 18)], (15, 2), (10, 17))
link('m2_hall', [(5, 1)], 'dm_room', [(7, 12)], (5, 2), (7, 11))
link('m2_hall', [(25, 1)], 'meeting', [(7, 12)], (25, 2), (7, 11))
link('m2_hall', [(0, 8)], 'm2_west', [(74, 6)], (1, 8), (73, 6))
link('m2_hall', [(30, 8)], 'm2_east', [(0, 6)], (29, 8), (1, 6))
for i, x in enumerate(range(5, 75, 7)):
    if i < 10:
        link('m2_west', [(x, 1)], f'lab_{i + 1:02d}', [(4, 8)], (x, 2), (4, 7))
        link('m2_east', [(x, 1)], f'lab_{i + 11:02d}', [(4, 8)], (x, 2), (4, 7))

# Links to legacy areas (courtyard, dining, tower, basement) are written in field_map.gd MAPS:
# lobby (15,24) <-> courtyard (18,0); north hall stairs (15,10) <-> basement (legacy, 段階5 b1 not built).

by_id = {a['id']: a for a in AREAS}
for a, ca, b, cb, arr_a, arr_b in LINKS:
    by_id[a]['links'].append({'cells': [list(c) for c in ca], 'to': b, 'arrive': list(arr_b)})
    by_id[b]['links'].append({'cells': [list(c) for c in cb], 'to': a, 'arrive': list(arr_a)})

def runs(grid, glyph):
    """Connected same-glyph blocks, as [x, y, w, h] boxes (horizontal runs of one row each, merged vertically when identical)."""
    h = len(grid); w = len(grid[0]); seen = set(); out = []
    for y in range(h):
        for x in range(w):
            if grid[y][x] != glyph or (x, y) in seen: continue
            x1 = x
            while x1 + 1 < w and grid[y][x1 + 1] == glyph and (x1 + 1, y) not in seen: x1 += 1
            y1 = y
            while y1 + 1 < h and all(grid[y1 + 1][xx] == glyph and (xx, y1 + 1) not in seen for xx in range(x, x1 + 1)): y1 += 1
            for yy in range(y, y1 + 1):
                for xx in range(x, x1 + 1): seen.add((xx, yy))
            out.append([x, y, x1 - x + 1, y1 - y + 1])
    return out

def export(a):
    grid = [''.join(r) for r in a['grid']]
    objects = []
    for glyph, art in a['furn'].items():
        if glyph in ('T3',): continue
        for (x, y, w, h) in runs(a['grid'], glyph):
            name = art
            if glyph == 'T' and w == 3 and 'T3' in a['furn']:
                name = a['furn']['T3']
            objects.append({'art': name, 'at': [x, y], 'w': w, 'h': h})
    for art, x, y, w, h in a['decor']: objects.append({'art': art, 'at': [x, y], 'w': w, 'h': h})
    # Rugs and stairs are drawn by the look, so they are not listed here.
    return {'id': a['id'], 'name': a['name'], 'look': a['look'], 'size': a['size'], 'grid': grid,
            'spawn': a['spawn'] if a['spawn'] else [1, 1], 'links': a['links'], 'objects': objects,
            'places': a['places'], 'npcs': a['npcs']}

records = [export(a) for a in AREAS]
OUT.write_text(json.dumps(records, ensure_ascii=False, indent=1) + '\n', encoding='utf-8')
print(f'wrote {len(records)} areas to {OUT}')
