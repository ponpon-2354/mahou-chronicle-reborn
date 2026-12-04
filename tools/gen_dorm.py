#!/usr/bin/env python3
"""Generate godot/data/maps/annex.json and godot/data/maps/dorm.json (slice 3.14).

Source: ~/workspace/mahou-academy-design/design.md, sections 2-7 (東庭), 2-8 (寮エリア) and 3-2 (the
connection table). The outdoor and annex areas come from tools/gen_annex.py (imported here, so the links
that cross into the dorm area are written in the same pass). Run from the repo root:

    python3 tools/gen_dorm.py

Grid glyphs: # wall, . floor, : rug, = stairs, D link cell, @ arrival, solid furniture T B S P W M H a b c.
Each area's FURN dict gives one furniture art per solid glyph; decor is drawn as listed.

Known gaps (docs/slice314-report.md): 3〜6F of 第1寮 (d1_up is the 3F scene only; its up stairs are closed),
the gender check of the baths, the door name plates, and the night-only warden door are not in the data.
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import gen_annex as G  # noqa: E402  (shared helpers: AREAS, area, link, find, export, write)

MAPS = Path(__file__).resolve().parents[1] / 'godot' / 'data' / 'maps'
DORM_IDS = []


def mk(id_, name, look, rows, furn, decor=(), spawn=(1, 1)):
    """Add an area from text rows. A W on the first two rows or the last row is a wall decor, so it becomes wall."""
    g = [list(r) for r in rows]
    last = len(g) - 1
    for y, row in enumerate(g):
        for x, ch in enumerate(row):
            if ch == 'W' and y in (0, 1, last):
                row[x] = '#'
    G.area(id_, name, look, g, furn, decor=list(decor), spawn=list(spawn))
    DORM_IDS.append(id_)
    return G.find(id_)


# ---- room templates (design 2-8-4, 11x9) ------------------------------------------------------
ROOM_N = [  # 北型: door at the bottom (5,8), arrival (5,7)
    '###########', '#####W#####', '#HTT.a.TTH#', '#H.......H#', '#B.:::::.B#',
    '#H.b:::c.H#', '#H.:::::.H#', '#B...@...B#', '#####D#####']
ROOM_S = [  # 南型: door at the top (5,1), arrival (5,2)
    '###########', '#####D#####', '#B...@...B#', '#H.:::::.H#', '#H.b:::c.H#',
    '#B.:::::.B#', '#H.......H#', '#HTT.a.TTH#', '###########']
BED_COLORS = ['寝台 赤', '寝台 青', '寝台 緑', '寝台 紫']

# Small items a/b/c per room (design 2-8-4). Arts exist in furniture.json or the interior tileset.
ROOM_ITEMS = {
    201: ('地図筒棚', '旅行鞄 赤褐', '旅行鞄 青'), 202: ('本の山 高', '木箱 空', '皿'),
    203: ('花瓶 白 黄花', '旅行鞄 赤褐', '木箱 空'), 204: ('杖立て', '樽', '箒立て'), 205: ('本の山 高', '油ランプ', '本の山 中'), 206: ('竪琴', '大桶', '本の山 低'),
    208: ('写真立て', '花瓶 緑 青花', '書類'), 209: ('惑星儀 小', '木箱', '鳥籠 卓上'),
    210: ('穀物袋 開', '学生鞄', '地球儀'), 211: ('将棋盤風の遊戯盤', '木箱', '書類'),
    212: ('鉢植え 小 葉', '乳鉢', '薬瓶台車'), 213: ('書類', '木箱 空', '箒立て'),
    214: ('傘立て', '旅行鞄 青', '杖掛け'), 215: ('毛糸玉', '書類', '布の棚'),
    216: ('天球儀', '望遠鏡', '果物籠'), 217: ('本の山 中', '筆立て', '書類'),
    218: ('本の山 低', '呼び鈴', '書類'), 219: ('画架', '旅行鞄 青', '木箱'),
    220: ('ティーセット', '丸椅子', '皿'), 221: ('花瓶 白 黄花', '姿見', '本の山 低'),
    222: ('本の山 中', '学生鞄', '目覚まし時計'), 223: ('穀物袋 開', '羽ペンと手紙', '書類'),
    224: ('料理の皿', '小麦袋', '魔導書'), 225: ('巻物の束', '湯呑みと受皿', '鉢植え 小 茂み'),
    226: ('手燭', '水晶玉 紫', '本の山 低'), 227: ('木箱 空', '実技の的 水晶', '木箱 林檎'),
}


def room_furn(bed, a, b, c):
    return {'H': bed, 'T': '寮机 樫', 'B': '箪笥 樫', 'S': '椅子 奥向き', 'a': a, 'b': b, 'c': c}


def room_rows(kind, num):
    """Room rows for the standard room 'kind' (N/S) with the 3 special layouts (203, 207, 228)."""
    if num == 203:  # 主人公の部屋（北型の専用図）
        return ['###########', '#####W#####', '#HTT.a.TTH#', '#H.......H#', '#B.:::::.B#',
                '#H.:::::.H#', '#H.:::::.H#', '#B.b.@.c.B#', '#####D#####']
    if num == 207:  # 空室・予備寝具置場（専用図）
        return ['###########', '#####W#####', '#.BB...HH.#', '#......HH.#', '#.........#',
                '#.BB...TT.#', '#.BB...TT.#', '#....@....#', '#####D#####']
    if num == 228:  # 空室・鍵付き（専用図）
        return ['###########', '#####D#####', '#....@....#', '#H.......H#', '#H.......H#',
                '#.........#', '#H.......H#', '#H.BB.TT.H#', '###########']
    return list(ROOM_N if kind == 'N' else ROOM_S)


def room(num, kind, decor_art='窓とカーテン 青'):
    """One of the 28 rooms of 第1寮2F. Bed colour follows the room number."""
    rows = room_rows(kind, num)
    if num in (207, 228):
        furn = {'H': BED_COLORS[num % 4], 'B': '箪笥 樫', 'T': '寮机 樫'}
    else:
        a, b, c = ROOM_ITEMS[num]
        furn = room_furn(BED_COLORS[num % 4], a, b, c)
    decor = [(decor_art, 4, 1, 3, 1)] if kind == 'N' and num != 228 else []
    return rows, furn, decor


def room_name(num):
    return f'第1寮 {num}号室'


def lounge_1f(name, decor, furn_extra=None):
    """31x19 談話室. Stairs up at (15,2)〜(15,3); the 寮エリア door at (15,18), arrival (15,17)."""
    g = [['#'] * 31 for _ in range(19)]
    for y in range(3, 18):
        for x in range(1, 30):
            g[y][x] = '.'
    g[2][14], g[2][15], g[2][16] = '=', 'D', '='
    g[3][14], g[3][15], g[3][16] = '=', '@', '='
    g[17][15] = '@'
    g[18][15] = 'D'
    for y in (8, 9, 10):
        for x in range(8, 23):
            g[y][x] = ':'
    for x in range(3, 6):
        g[6][x] = 'S'
    for x in range(25, 28):
        g[6][x] = 'S'
    for x in range(11, 20):
        g[13][x] = 'T'
    for x in range(2, 5):
        g[15][x] = 'B'
    for x in range(26, 29):
        g[15][x] = 'B'
    for x in range(9, 13):  # clear of the way in from the door (15,18)
        g[16][x] = 'T'
    furn = {'S': '長椅子 赤', 'T': '長食卓 樫', 'B': '本棚 幅広'}
    furn.update(furn_extra or {})
    return mk(name, f'第{name[1]}寮1F 談話室', 'dorm', [''.join(r) for r in g], furn, decor=decor, spawn=(15, 17))


def stair_hall_2f():
    """31x17 第1寮2F 階段ホール (design 2-8-3). The 'W' cells on row 1 are the board and the clock."""
    return [
        '###############################',
        '#####D###WWW#######WW####D#####',
        '#....@.......#=D=#.......@....#',
        '#............#=@=#............#',
        '#.............:::.............#',
        '#.............:::.............#',
        '#.............:::.............#',
        '#.............:::.............#',
        'D@............:::............@D',
        '#.............:::.............#',
        '#.............:::.............#',
        '#..SS.........:::......TT.....#',
        '#.....T.......:::..........S..#',
        '#..SS.........:::......SS.....#',
        '#............#=@=#............#',
        '#............#=D=#............#',
        '###############################',
    ]


def corridor_2m_2w(north, south):
    """47x9 first-floor-2 corridor (design 2-8-3). north/south: [(door_x, room)]. Stairs at one end, wash at the other."""
    rows = [['#'] * 47 for _ in range(9)]
    for x in range(1, 46):
        rows[2][x] = '.'
        rows[3][x] = '.'
        rows[6][x] = '.'
        rows[7][x] = '.'
    rows[5][1] = rows[5][45] = '.'
    for x in range(2, 45):
        rows[4][x] = ':'
        rows[5][x] = ':'
    rows[4][0], rows[4][1], rows[4][45], rows[4][46] = 'D', '@', '@', 'D'
    for x, _ in north:
        rows[1][x] = 'D'
        rows[2][x] = '@'
    for x, _ in south:
        rows[8][x] = 'D'
        rows[7][x] = '@'
    return [''.join(r) for r in rows]


def dorm_2f_corridor():
    """31x11 第2〜6寮 2F廊下: 男子室 door at x=5, 女子室 at x=25, stairs (15,9) with arrival (15,8)."""
    g = [['#'] * 31 for _ in range(11)]
    for y in range(2, 9):
        for x in range(1, 30):
            g[y][x] = '.'
    g[1][5] = 'D'
    g[1][25] = 'D'
    g[2][5] = '@'
    g[2][25] = '@'
    g[8][15] = '@'
    g[9][15] = 'D'
    for y in (4, 5, 6):
        for x in range(8, 23):
            g[y][x] = ':'
    for x in (2, 3):
        g[7][x] = 'S'
        g[7][28 - x + 1] = 'S'
    return [''.join(r) for r in g]


def build_dorm(n):
    """第2〜6寮: 1F談話室, 2F廊下, 男子室 (rm), 女子室 (rw). Only these four are walkable (design 2-8-6)."""
    lounge_1f(f'd{n}_f1', [('掲示板 大', 9, 1, 3, 1)])
    mk(f'd{n}_f2', f'第{n}寮2F 廊下', 'dorm', dorm_2f_corridor(), {'S': '長椅子 木', 'B': '本棚 低'}, spawn=(15, 8))
    for sex, rid in (('男子', f'd{n}_rm'), ('女子', f'd{n}_rw')):
        mk(rid, f'第{n}寮 {sex}室', 'dorm', ROOM_N, room_furn(BED_COLORS[n % 4], '本の山 低', '木箱', '木箱'),
           decor=[('窓とカーテン 青', 4, 1, 3, 1)], spawn=(5, 7))


def build_dorm1():
    """第1寮 (41 areas): 1F, 2F stair hall, two corridors, 28 rooms, wash/wc/bath, warden, study, d1_up (3F)."""
    lounge_1f('d1_f1', [('暖炉 石', 19, 1, 4, 1), ('掲示板 大', 4, 1, 3, 1), ('世界地図', 24, 1, 3, 1)])
    mk('d1_f2', '第1寮2F 階段ホール', 'stair_hall', stair_hall_2f(),
       {'S': '長椅子 赤', 'S1': '足置き 赤', 'T': '丸卓 食事', 'T1': '飾り卓 花瓶'}, decor=[('掲示板 大', 9, 1, 3, 1), ('丸時計', 19, 1, 2, 1)], spawn=(15, 14))
    male_n = [(41, 201), (35, 202), (29, 203), (23, 204), (17, 205), (11, 206), (5, 207)]
    male_s = [(41, 208), (35, 209), (29, 210), (23, 211), (17, 212), (11, 213), (5, 214)]
    fem_n = [(5, 215), (11, 216), (17, 217), (23, 218), (29, 219), (35, 220), (41, 221)]
    fem_s = [(5, 222), (11, 223), (17, 224), (23, 225), (29, 226), (35, 227), (41, 228)]
    mk('d1_2m', '第1寮2F 男子廊下', 'dorm', corridor_2m_2w(male_n, male_s), {'S': '長椅子 木'}, spawn=(29, 2))
    mk('d1_2w', '第1寮2F 女子廊下', 'dorm', corridor_2m_2w(fem_n, fem_s), {'S': '長椅子 木'}, spawn=(29, 2))
    for x, num in male_n + fem_n:
        rows, furn, decor = room(num, 'N')
        mk(f'd1_{num}', room_name(num), 'dorm', rows, furn, decor=decor, spawn=(5, 7))
    for x, num in male_s + fem_s:
        rows, furn, decor = room(num, 'S')
        mk(f'd1_{num}', room_name(num), 'dorm', rows, furn, decor=decor, spawn=(5, 2))
    wash_m = ['###############', '##D#WWWWWWW#D##', '#.@.TTTTTTT.@.#', '#.............#', '#.............#',
              '#............@D', '#.............#', '#.............#', '#...TT...BB...#', '#.............#', '###############']
    wash_w = ['###############', '##D#WWWWWWW#D##', '#.@.TTTTTTT.@.#', '#.............#', '#.............#',
              'D@............#', '#.............#', '#.............#', '#...TT...BB...#', '#.............#', '###############']
    wc = ['#########', '#########', '#S.S.S.S#', '#.......#', '#.......#', '#TT...TT#', '#.......#', '#...@...#', '####D####']
    bath = ['###########', '###########', '#S#S#S#S#S#', '#.#.#.#.#.#', '#.........#', '#.........#',
            '#B.......B#', '#....@....#', '#####D#####']
    warden = ['###########', '###########', '#BB....HH.#', '#B.....HH.#', '#...C.....#', '#..TTT....#',
              '#S......S.#', '#....@....#', '#####D#####']
    study = ['###############', '###############', '#BBB.......BBB#', '#.............#', '#.TTT.....TTT.#',
             '#.SSS.....SSS.#', '#.....:::.....#', '#.TT..:::..TT.#', '#.SS..:::..SS.#', '#......@......#', '#######D#######']
    up = ['###############', '#####WWWWW#####', '#.............#', '#.............#', '#' + '.' * 11 + '###',
          '#' + '.' * 12 + '##', '#.............#', '#.............#', '#......@......#', '#######D#######']
    mk('d1_2m_wash', '第1寮2F男子洗面所', 'corridor', wash_m, {'T': '洗面台', 'B': '洗濯物干し'}, decor=[('楕円鏡', x, 1, 1, 1) for x in (5, 9)], spawn=(2, 2))
    mk('d1_2w_wash', '第1寮2F女子洗面所', 'corridor', wash_w, {'T': '洗面台', 'B': '洗濯物干し'}, decor=[('楕円鏡', x, 1, 1, 1) for x in (5, 9)], spawn=(2, 2))
    mk('d1_2m_wc', '第1寮2F男子便所', 'corridor', wc, {'S': '丸椅子', 'T': '洗面台'}, spawn=(4, 7))
    mk('d1_2w_wc', '第1寮2F女子便所', 'corridor', wc, {'S': '丸椅子', 'T': '洗面台'}, spawn=(4, 7))
    mk('d1_2m_bath', '第1寮2F男子湯浴み室', 'corridor', bath, {'B': '湯桶', 'S': '脱衣かご'}, spawn=(5, 7))
    mk('d1_2w_bath', '第1寮2F女子湯浴み室', 'corridor', bath, {'B': '湯桶', 'S': '脱衣かご'}, spawn=(5, 7))
    mk('d1_2warden', '第1寮 寮監室', 'dorm', warden,
       {'B': '箪笥 樫', 'H': '寝台 緑', 'T': '教師机', 'S': '椅子 奥向き'}, spawn=(5, 7))
    mk('d1_2study', '第1寮2F自習談話室', 'dorm', study,
       {'B': '本棚 細', 'T': '寮机 樫', 'S': '椅子 奥向き'}, decor=[('掲示板 大', 5, 1, 5, 1)], spawn=(7, 9))
    mk('d1_up', '第1寮 上階の踊り場（3階）', 'stair_hall', up, {'W': '窓とカーテン 白'}, spawn=(7, 8))
    # 203 is the hero's room: its left-top bed (1,2)-(1,3) is the sleeping place (design 2-8-5), see mark_beds
    hero = G.find('d1_203')
    hero['places'] = [[1, 2, 'dorm', 'dorm'], [1, 3, 'dorm', 'dorm']]
    hero['art_at'] = {(1, 2): '寝台 黄'}  # the only yellow bed of the school


def mark_beds():
    """Every other bed answers when examined, so the hero's bed cannot be mistaken for one (slice 3.18)."""
    for a in G.AREAS:
        if a['id'] not in DORM_IDS or a['look'] != 'dorm':
            continue
        taken = {tuple(p[:2]) for p in a['places']}
        for y, row in enumerate(a['grid']):
            for x, ch in enumerate(row):
                if ch == 'H' and (x, y) not in taken:
                    a['places'].append([x, y, 'sign', 'sign.bed203' if a['id'] == 'd1_203' else 'sign.bed'])


def build_outside():
    """out_dorm (65x51), bath_lobby (21x11), bath_m and bath_w (17x13)."""
    g = [['.'] * 65 for _ in range(51)]
    G.rect(g, 0, 0, 64, 0, '#')
    G.rect(g, 0, 50, 64, 50, '#')
    G.rect(g, 0, 1, 0, 49, '#')
    G.rect(g, 64, 1, 64, 49, '#')
    buildings = [(2, 30, 22, 40, 12), (42, 30, 62, 40, 52), (2, 16, 22, 26, 12), (42, 16, 62, 26, 52),
                 (2, 2, 22, 12, 12), (42, 2, 62, 12, 52)]
    for x0, y0, x1, y1, door in buildings:  # 第1〜6寮 (design 2-8-6): door on the south wall
        G.rect(g, x0, y0, x1, y1, '#')
        g[y1][door - 1] = g[y1][door] = g[y1][door + 1] = 'D'  # the double door is drawn 3 cells wide
    G.rect(g, 24, 0, 40, 8, '#')            # 大浴場
    g[8][32] = 'D'
    G.rect(g, 30, 23, 34, 27, 'B')          # 寮広場の噴水
    G.cells(g, [(31, 50), (32, 50), (33, 50)])  # 並木道 to the 校庭 (No.59)
    G.cells(g, [(64, 27), (64, 28), (64, 29)])  # 東の道 to the 飛空艇港 (slice 3.44)
    mk('out_dorm', '寮エリア', 'west', [''.join(r) for r in g], {'B': '石の浴槽'}, spawn=(32, 46))

    lobby = [['#'] * 21 for _ in range(11)]
    for y in range(2, 10):
        for x in range(1, 20):
            lobby[y][x] = '.'
    lobby[1][5] = lobby[1][15] = 'D'
    lobby[2][5] = lobby[2][15] = '@'
    lobby[9][10] = '@'
    lobby[10][10] = 'D'
    for x in range(2, 5):
        lobby[4][x] = 'T'
        lobby[4][x + 14] = 'T'
    for x in range(2, 5):
        lobby[7][x] = 'S'
        lobby[7][x + 14] = 'S'
    mk('bath_lobby', '大浴場・休憩所', 'corridor', [''.join(r) for r in lobby],
       {'T': '配膳カウンター', 'S': '長椅子 木'}, spawn=(10, 9))
    for rid, name in (('bath_m', '大浴場・男湯'), ('bath_w', '大浴場・女湯')):
        b = [['#'] * 17 for _ in range(13)]
        for y in range(1, 12):
            for x in range(1, 16):
                b[y][x] = '.'
        for x in range(2, 15):
            b[3][x] = 'B'
        b[11][8] = '@'
        b[12][8] = 'D'
        for x in range(2, 5):
            b[9][x] = 'S'
        mk(rid, name, 'corridor', [''.join(r) for r in b], {'B': '石の浴槽', 'S': '脱衣棚'}, spawn=(8, 9))


def build_port():
    """飛空艇港 (slice 3.44, 84x30 since 3.61): a stone apron over the sky, two gangways for large airships north of it
    and six piers for small ones south of it. The academy's ships use the west berths; the eastern ones are empty,
    for visitors later in the story. Everything not listed is sky or ship (solid)."""
    g = [['#'] * 84 for _ in range(30)]
    G.rect(g, 1, 13, 78, 18, '.')           # the apron
    for x in (19, 59):                      # the gangways: the academy's large ship, and an empty berth
        G.rect(g, x, 11, x + 2, 12, '.')
    for x in (4, 17, 30, 43, 56, 69):       # the piers
        G.rect(g, x, 19, x + 1, 25, '.')
    G.cells(g, [(0, 14), (0, 15), (0, 16)])  # back to the 寮エリア
    for x, y in ((2, 13), (3, 13), (36, 13), (37, 13), (38, 13)):
        g[y][x] = '#'                        # stacked cargo
    places = [(x, 10, 'airship', 'gate') for x in (19, 20, 21)] + [(3, 13, 'sign', 'sign.port')]
    G.rect(g, 30, 14, 36, 17, '#')          # 船着場守衛室 (slice 3.72): the guard house on the east of the apron
    g[17][33] = 'D'
    mk('out_port', '飛空艇港', 'west', [''.join(r) for r in g], {}, spawn=(2, 15))['places'] = [list(p) for p in places]
    room = ['###########'] + ['#.........#'] * 7 + ['#####D#####']
    mk('port_guard', '船着場守衛室', 'council', room, {}, spawn=(5, 7))


def build_links():
    """Every link in the dorm file (design 3-2). Links to out_yard and out_east are in gen_annex."""
    L = G.link
    out = 'out_dorm'
    L(out, [(11, 40), (12, 40), (13, 40)], 'd1_f1', [(15, 18)], (12, 41), (15, 17))                 # No.68
    L(out, [(51, 40), (52, 40), (53, 40)], 'd2_f1', [(15, 18)], (52, 41), (15, 17))                 # No.72
    L(out, [(11, 26), (12, 26), (13, 26)], 'd3_f1', [(15, 18)], (12, 27), (15, 17))                 # No.76
    L(out, [(51, 26), (52, 26), (53, 26)], 'd4_f1', [(15, 18)], (52, 27), (15, 17))                 # No.80
    L(out, [(11, 12), (12, 12), (13, 12)], 'd5_f1', [(15, 18)], (12, 13), (15, 17))                 # No.84
    L(out, [(51, 12), (52, 12), (53, 12)], 'd6_f1', [(15, 18)], (52, 13), (15, 17))                 # No.88
    L(out, [(32, 8)], 'bath_lobby', [(10, 10)], (32, 9), (10, 9))               # No.92
    L(out, [(31, 50), (32, 50), (33, 50)], 'out_yard', [(29, 0), (30, 0), (31, 0)], (32, 49), (30, 1))  # No.59
    L(out, [(64, 27), (64, 28), (64, 29)], 'out_port', [(0, 14), (0, 15), (0, 16)], (63, 28), (1, 15))  # slice 3.44
    L('out_port', [(33, 17)], 'port_guard', [(5, 8)], (33, 18), (5, 7))        # slice 3.72
    L('d1_f1', [(15, 2)], 'd1_f2', [(15, 15)], (15, 3), (15, 14))               # No.69
    L('d1_f2', [(0, 8)], 'd1_2m', [(46, 4)], (1, 8), (45, 4))                   # No.70
    L('d1_f2', [(30, 8)], 'd1_2w', [(0, 4)], (29, 8), (1, 4))                   # No.71
    L('d1_f2', [(5, 1)], 'd1_2warden', [(5, 8)], (5, 2), (5, 7))                # No.95
    L('d1_f2', [(25, 1)], 'd1_2study', [(7, 10)], (25, 2), (7, 9))              # No.96
    L('d1_f2', [(15, 2)], 'd1_up', [(7, 9)], (15, 3), (7, 8))                   # No.97
    for x, num in [(41, 201), (35, 202), (29, 203), (23, 204), (17, 205), (11, 206), (5, 207)]:
        L('d1_2m', [(x, 1)], f'd1_{num}', [(5, 8)], (x, 2), (5, 7))             # No.98-104
    for x, num in [(41, 208), (35, 209), (29, 210), (23, 211), (17, 212), (11, 213), (5, 214)]:
        L('d1_2m', [(x, 8)], f'd1_{num}', [(5, 1)], (x, 7), (5, 2))             # No.105-111
    for x, num in [(5, 215), (11, 216), (17, 217), (23, 218), (29, 219), (35, 220), (41, 221)]:
        L('d1_2w', [(x, 1)], f'd1_{num}', [(5, 8)], (x, 2), (5, 7))             # No.112-118
    for x, num in [(5, 222), (11, 223), (17, 224), (23, 225), (29, 226), (35, 227), (41, 228)]:
        L('d1_2w', [(x, 8)], f'd1_{num}', [(5, 1)], (x, 7), (5, 2))             # No.119-125
    L('d1_2m', [(0, 4)], 'd1_2m_wash', [(14, 5)], (1, 4), (13, 5))              # No.126
    L('d1_2w', [(46, 4)], 'd1_2w_wash', [(0, 5)], (45, 4), (1, 5))              # No.127
    L('d1_2m_wash', [(2, 1)], 'd1_2m_wc', [(4, 8)], (2, 2), (4, 7))             # No.128
    L('d1_2m_wash', [(12, 1)], 'd1_2m_bath', [(5, 8)], (12, 2), (5, 7))         # No.129
    L('d1_2w_wash', [(12, 1)], 'd1_2w_wc', [(4, 8)], (12, 2), (4, 7))           # No.130
    L('d1_2w_wash', [(2, 1)], 'd1_2w_bath', [(5, 8)], (2, 2), (5, 7))           # No.131
    for n in range(2, 7):  # No.73-91
        L(f'd{n}_f1', [(15, 2)], f'd{n}_f2', [(15, 9)], (15, 3), (15, 8))
        L(f'd{n}_f2', [(5, 1)], f'd{n}_rm', [(5, 8)], (5, 2), (5, 7))
        L(f'd{n}_f2', [(25, 1)], f'd{n}_rw', [(5, 8)], (25, 2), (5, 7))
    L('bath_lobby', [(5, 1)], 'bath_m', [(8, 12)], (5, 2), (8, 11))             # No.93
    L('bath_lobby', [(15, 1)], 'bath_w', [(8, 12)], (15, 2), (8, 11))           # No.94


def main():
    build_dorm1()
    for n in range(2, 7):
        build_dorm(n)
    build_outside()
    build_port()
    build_links()
    mark_beds()
    dorm_set = set(DORM_IDS)
    annex = [a for a in G.AREAS if a['id'] not in dorm_set]
    dorm = [a for a in G.AREAS if a['id'] in dorm_set]
    G.write(MAPS / 'annex.json', annex)
    G.write(MAPS / 'dorm.json', dorm)
    print(f'annex.json: {len(annex)} areas; dorm.json: {len(dorm)} areas')


if __name__ == '__main__':
    main()
