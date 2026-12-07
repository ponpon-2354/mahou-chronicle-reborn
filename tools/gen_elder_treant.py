#!/usr/bin/env python3
"""The old treant of the forest (128x124), redrawn as an SFC-style sprite.

Every shape is painted into a *part map* first (one id per shape, later ids in front). Each part then gets
3-4 step shading from its own outline (light from the upper left: lit rim, mid body, two shadow steps),
bark parts get twisted grooves, leaf clumps get leaf speckles, and the whole figure gets a dark ink outline.
Same output on every run (fixed seed).
"""
import math
import random
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ART = Path(__file__).resolve().parents[1] / 'godot' / 'assets' / 'battle_sfc' / 'enemies'
W, H = 128, 124
INK = (24, 14, 12)
# tone 0 = deepest shadow ... tone 4 = lit rim
PAL = {
    'bark': [(50, 30, 22), (82, 52, 34), (116, 78, 46), (150, 108, 62), (190, 148, 90)],
    'barkd': [(40, 24, 20), (64, 40, 28), (92, 62, 40), (120, 86, 52), (152, 114, 70)],  # arms/roots behind
    'leaf': [(18, 48, 34), (30, 78, 42), (52, 112, 48), (90, 150, 56), (156, 194, 80)],
    'leafd': [(14, 36, 30), (22, 58, 38), (36, 84, 44), (60, 112, 50), (96, 140, 60)],  # rear crown
    'lichen': [(56, 72, 52), (92, 112, 74), (132, 150, 100), (172, 186, 136), (212, 220, 178)],
    'moss': [(52, 84, 40), (82, 116, 46), (116, 150, 58), (156, 184, 76), (200, 214, 120)],
    'hole': [(16, 8, 8), (30, 16, 12), (44, 24, 16), (58, 34, 22), (70, 42, 26)],
    'cap': [(120, 46, 22), (176, 78, 30), (222, 124, 48), (246, 170, 80), (255, 214, 140)],
    'stem': [(140, 120, 96), (180, 162, 132), (214, 200, 170), (236, 226, 200), (250, 244, 226)],
}
rng = random.Random(359)

parts = Image.new('I', (W, H), 0)
pd = ImageDraw.Draw(parts)
MAT = [None]          # MAT[id] = material name


def new_part(mat):
    MAT.append(mat)
    return len(MAT) - 1


def bez(p0, p1, p2, t):
    a = (1 - t) ** 2
    b = 2 * (1 - t) * t
    c = t * t
    return (a * p0[0] + b * p1[0] + c * p2[0], a * p0[1] + b * p1[1] + c * p2[1])


def tube(mat, p0, p1, p2, r0, r1, pid=None):
    """A bent limb: circles stamped along a quadratic curve, thick at p0 and thin at p2."""
    pid = pid or new_part(mat)
    n = 40
    for i in range(n + 1):
        t = i / n
        x, y = bez(p0, p1, p2, t)
        r = r0 + (r1 - r0) * t
        if r < 0.9:
            pd.point((round(x), round(y)), fill=pid)
        else:
            pd.ellipse([x - r, y - r, x + r, y + r], fill=pid)
    return pid


def blob(mat, cx, cy, r, rough=0.14, ry=None):
    """A ragged round clump."""
    pid = new_part(mat)
    ry = ry or r
    pts = []
    for k in range(28):
        a = k / 28 * math.tau
        f = 1 + rough * (rng.random() * 2 - 1)
        pts.append((cx + math.cos(a) * r * f, cy + math.sin(a) * ry * f))
    pd.polygon(pts, fill=pid)
    return pid


def poly(mat, pts):
    pid = new_part(mat)
    pd.polygon(pts, fill=pid)
    return pid


# ---------------------------------------------------------------- shapes, back to front
# rear crown (darker, sits behind everything)
for cx, cy, r in [(30, 28, 15), (98, 28, 15), (64, 19, 15), (46, 17, 12), (82, 17, 12), (16, 42, 10), (112, 42, 10)]:
    blob('leafd', cx, cy, r)
# antler branches poking out of the crown
for p0, p1, p2, r0 in [((48, 26), (30, 16), (12, 4), 3.2), ((80, 26), (98, 16), (116, 4), 3.2),
                       ((30, 16), (28, 8), (32, 1), 2.0), ((98, 16), (100, 8), (96, 1), 2.0),
                       ((20, 9), (12, 10), (5, 14), 1.6), ((108, 9), (116, 10), (123, 14), 1.6),
                       ((58, 18), (52, 8), (50, 1), 2.0), ((70, 18), (76, 8), (78, 1), 2.0)]:
    tube('barkd', p0, p1, p2, r0, 0.8)
# roots behind the trunk
for p0, p1, p2, r0 in [((52, 100), (40, 112), (24, 121), 5), ((76, 100), (90, 112), (106, 121), 5)]:
    tube('barkd', p0, p1, p2, r0, 1.5)
# arms: shoulder -> elbow -> twig hand
LARM = tube('bark', (46, 56), (16, 50), (10, 76), 8.5, 5.5)
RARM = tube('bark', (82, 56), (112, 50), (118, 76), 8.5, 5.5)
for hx, hy, side in [(10, 76, -1), (118, 76, 1)]:
    for dx, dy in [(-11, 20), (-5, 27), (2, 28), (8, 22)]:
        tube('bark', (hx, hy), (hx + dx * side * 0.4, hy + dy * 0.6), (hx + dx * side, hy + dy), 4.2, 0.7)
    blob('bark', hx, hy + 4, 7, rough=0.1, ry=5)
    # thumb twig
    tube('bark', (hx, hy - 2), (hx + 9 * side, hy + 2), (hx + 13 * side, hy + 9), 2.2, 0.8)
# trunk body: wide shoulders, slight twist, flaring base
TRUNK = poly('bark', [(44, 28), (84, 28), (90, 44), (88, 60), (84, 74), (88, 90), (96, 104), (84, 108),
                      (64, 106), (44, 108), (32, 104), (40, 90), (44, 74), (40, 60), (38, 44)])
# front roots / feet
for p0, p1, p2, r0 in [((48, 102), (40, 114), (30, 123), 5.5), ((60, 104), (58, 114), (54, 123), 5),
                       ((70, 104), (74, 114), (78, 123), 5), ((80, 102), (90, 114), (100, 123), 5.5),
                       ((44, 100), (28, 110), (14, 118), 4.5), ((84, 100), (100, 110), (114, 118), 4.5)]:
    tube('bark', p0, p1, p2, r0, 1.8)
# front crown: the leafy 'hair' over the head and shoulders
for cx, cy, r in [(22, 44, 11), (106, 44, 11), (36, 34, 13), (92, 34, 13), (52, 24, 13), (76, 24, 13),
                  (64, 30, 12), (30, 52, 8), (98, 52, 8)]:
    blob('leaf', cx, cy, r)
# brow ridges (heavy, over the eyes) and the knot of the nose
BROWL = poly('bark', [(42, 47), (50, 45), (61, 51), (62, 57), (55, 55), (44, 54)])
BROWR = poly('bark', [(86, 47), (78, 45), (67, 51), (66, 57), (73, 55), (84, 54)])
NOSE = poly('bark', [(61, 54), (67, 54), (69, 66), (66, 70), (60, 70), (58, 66)])
# eye hollows and the mouth hollow
EYEL = blob('hole', 52, 58, 5, rough=0.05, ry=3)
EYER = blob('hole', 76, 58, 5, rough=0.05, ry=3)
MOUTH = poly('hole', [(46, 75), (54, 72), (62, 74), (68, 72), (76, 74), (82, 76), (79, 85), (70, 88), (60, 86), (50, 85)])
# root whiskers under the chin (the friendly lichen beard of the first version is gone)
for wx in (54, 64, 74):
    tube('barkd', (wx, 86), (wx - 1, 92), (wx - 2, 97), 1.6, 0.5)
for cx, cy, r, ry in [(26, 59, 5, 3), (102, 59, 5, 3), (15, 70, 3, 2), (113, 70, 3, 2), (42, 106, 4, 2),
                      (88, 106, 4, 2), (60, 108, 3, 2)]:
    blob('moss', cx, cy, r, rough=0.25, ry=ry)
# a cluster of mushrooms on the left root
for cx, cy, r in [(36, 110, 4), (42, 114, 3)]:
    tube('stem', (cx, cy), (cx, cy + 2), (cx, cy + 4), 1.2, 1.2)
    blob('cap', cx, cy - 1, r, rough=0.05, ry=r * 0.6)

# ---------------------------------------------------------------- shading
P = np.array(parts, dtype=np.int32)
pad = 8
PP = np.pad(P, pad, constant_values=-1)


def shifted(dx, dy):
    return PP[pad + dy:pad + dy + H, pad + dx:pad + dx + W]


# s = steps toward the light (upper left) before leaving the part, t = steps away from it
s = np.full((H, W), 7)
t = np.full((H, W), 7)
for k in range(6, 0, -1):
    s = np.where(shifted(-k, -k) != P, k, s)
    t = np.where(shifted(k, k) != P, k, t)
# also treat straight left / up as lit sides, right / down as shadow sides
for k in (2, 1):
    s = np.where((shifted(-k, 0) != P) | (shifted(0, -k) != P), np.minimum(s, k), s)
    t = np.where((shifted(k, 0) != P) | (shifted(0, k) != P), np.minimum(t, k), t)

tone = np.full((H, W), 2)
tone = np.where(s <= 3, 3, tone)
tone = np.where(t <= 3, 1, tone)
tone = np.where(s <= 1, 4, tone)
tone = np.where(t <= 1, 0, tone)

mat = np.empty((H, W), dtype=object)
for y in range(H):
    for x in range(W):
        mat[y, x] = MAT[P[y, x]] if P[y, x] else None

# bark grooves: twisting vertical cracks (darker line with a lit lip on its left)
for y in range(H):
    for x in range(W):
        m = mat[y, x]
        if m not in ('bark', 'barkd') or tone[y, x] in (0, 4):
            continue
        g = (x + 4.6 * math.sin(y * 0.13 + x * 0.04) + y * 0.18) % 6
        if g < 1:
            tone[y, x] = max(1, tone[y, x] - 1)
        elif g < 2 and tone[y, x] < 3:
            tone[y, x] += 1
# knots on the trunk
for kx, ky in [(46, 86), (82, 66), (74, 94)]:
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            if P[ky + dy, kx + dx] == TRUNK:
                tone[ky + dy, kx + dx] = 0 if (dx, dy) == (0, 0) else (1 if dx + dy > 0 else 3)
# leaf speckles: little leaf flecks, lit ones on the upper half of a clump, dark ones on the lower
for y in range(1, H - 1):
    for x in range(1, W - 1):
        if mat[y, x] in ('leaf', 'leafd') and 1 <= tone[y, x] <= 3 and rng.random() < 0.22:
            if s[y, x] < t[y, x]:
                tone[y, x] = min(4, tone[y, x] + 1)
            else:
                tone[y, x] = max(0, tone[y, x] - 1)
        elif mat[y, x] == 'moss' and 1 <= tone[y, x] <= 3 and rng.random() < 0.18:
            tone[y, x] = tone[y, x] + rng.choice((-1, 1))

img = np.zeros((H, W, 4), dtype=np.uint8)
for y in range(H):
    for x in range(W):
        m = mat[y, x]
        if m:
            img[y, x] = (*PAL[m][tone[y, x]], 255)

# separators: where a part sits behind a part drawn in front, darken its edge
for y in range(H):
    for x in range(W):
        p = P[y, x]
        if not p:
            continue
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            q = PP[pad + y + dy, pad + x + dx]
            if q > p:
                same = MAT[q][:4] == MAT[p][:4]
                img[y, x, :3] = PAL[MAT[p]][0] if same else INK
                break
# outer ink outline
for y in range(H):
    for x in range(W):
        if P[y, x] and any(PP[pad + y + dy, pad + x + dx] <= 0 for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
            img[y, x, :3] = INK

out = Image.fromarray(img, 'RGBA').copy()
px = out.load()

# glowing eyes: hot green core in the hollow, bright ring, a faint green glow around them
for ex in (52, 76):
    ey = 58
    for dx in range(-3, 4):
        px[ex + dx, ey] = (64, 230, 96, 255)
    for dx in range(-2, 3):
        px[ex + dx, ey - 1] = (40, 190, 74, 255)
        px[ex + dx, ey + 1] = (28, 150, 60, 255)
    for dx in (-1, 0, 1):
        px[ex + dx, ey] = (190, 255, 200, 255)
    px[ex, ey] = (240, 255, 240, 255)
    for gx, gy in [(-5, 3), (-4, 4), (4, 4), (5, 3), (-6, 1), (6, 1)]:
        r, g, b, a = px[ex + gx, ey + gy]
        if a and (r, g, b) != INK:
            px[ex + gx, ey + gy] = (r, min(255, g + 46), b, 255)
# splintered wooden fangs in the mouth: uneven, longer, top and bottom
for tx, ln in [(50, 2), (55, 3), (60, 2), (64, 3), (68, 2), (73, 3), (77, 2)]:
    for i in range(ln):
        px[tx, 75 + i] = PAL['bark'][3 - min(i, 1)] + (255,)
for tx, ln in [(53, 2), (58, 3), (63, 2), (70, 2), (75, 3)]:
    for i in range(ln):
        px[tx, 85 - i] = PAL['bark'][2 - min(i, 1)] + (255,)
# glowing green runes carved into the trunk, like the reference picture
RUNE = (96, 255, 140, 255)
def rune(cx, cy, kind):
    if kind == 0:   # forked staff
        for i in range(7): px[cx, cy + i] = RUNE
        for i in range(3): px[cx + i, cy + 1 + i] = RUNE; px[cx - i, cy + 1 + i] = RUNE
    elif kind == 1: # zigzag
        for i in range(3): px[cx + i, cy + i] = RUNE; px[cx + 2 - i, cy + 3 + i] = RUNE
        px[cx, cy + 6] = RUNE
    else:           # diamond with a stem
        for dx, dy in [(0,-2),(1,-1),(2,0),(1,1),(0,2),(-1,1),(-2,0),(-1,-1)]:
            px[cx + dx, cy + dy] = RUNE
        for i in range(1, 4): px[cx, cy + 2 + i] = RUNE
rune(52, 92, 0)
rune(74, 96, 2)
rune(62, 100, 1)
# hanging vines from the crown
for vx, y0, ln in [(24, 54, 22), (38, 46, 12), (90, 46, 12), (104, 54, 22)]:
    for i in range(ln):
        x = vx + round(math.sin(i * 0.5) * 0.8)
        y = y0 + i
        if px[x, y][3] == 0:
            px[x, y] = (*PAL['leaf'][0], 255)
        else:
            px[x, y] = (*PAL['leaf'][3 if i % 3 else 4], 255)
        if i % 4 == 2 and px[x + 1, y][3]:
            px[x + 1, y] = (*PAL['leaf'][2], 255)
# drifting spores around the old one
for sx, sy in [(8, 30), (120, 28), (6, 96), (122, 92), (26, 6), (104, 4)]:
    px[sx, sy] = (255, 236, 150, 255)
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        if px[sx + dx, sy + dy][3] == 0:
            px[sx + dx, sy + dy] = (220, 170, 70, 160)

if __name__ == '__main__':
    out.save(ART / 'enemy_elder_treant.png')
    print('saved', ART / 'enemy_elder_treant.png', out.size)
