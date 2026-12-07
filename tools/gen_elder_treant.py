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
LARM = tube('bark', (46, 56), (18, 54), (14, 82), 8.5, 5)
RARM = tube('bark', (82, 56), (110, 54), (114, 82), 8.5, 5)
for hx, hy, side in [(14, 82, -1), (114, 82, 1)]:
    for dx, dy in [(-9, 16), (-4, 22), (2, 23), (7, 18)]:
        tube('bark', (hx, hy), (hx + dx * side * 0.4, hy + dy * 0.6), (hx + dx * side, hy + dy), 3.6, 0.8)
    blob('bark', hx, hy + 4, 6, rough=0.1, ry=5)
    # thumb twig
    tube('bark', (hx, hy - 2), (hx + 8 * side, hy + 2), (hx + 11 * side, hy + 8), 2.0, 0.9)
# trunk body: wide shoulders, slight twist, flaring base
TRUNK = poly('bark', [(44, 28), (84, 28), (90, 44), (88, 60), (84, 74), (88, 90), (96, 104), (84, 108),
                      (64, 106), (44, 108), (32, 104), (40, 90), (44, 74), (40, 60), (38, 44)])
# front roots / feet
for p0, p1, p2, r0 in [((48, 102), (40, 114), (30, 123), 5.5), ((60, 104), (58, 114), (54, 123), 5),
                       ((70, 104), (74, 114), (78, 123), 5), ((80, 102), (90, 114), (100, 123), 5.5)]:
    tube('bark', p0, p1, p2, r0, 1.8)
# front crown: the leafy 'hair' over the head and shoulders
for cx, cy, r in [(22, 44, 11), (106, 44, 11), (36, 34, 13), (92, 34, 13), (52, 24, 13), (76, 24, 13),
                  (64, 30, 12), (30, 52, 8), (98, 52, 8)]:
    blob('leaf', cx, cy, r)
# brow ridges (heavy, over the eyes) and the knot of the nose
BROWL = poly('bark', [(44, 50), (50, 46), (60, 49), (62, 55), (56, 54), (46, 55)])
BROWR = poly('bark', [(84, 50), (78, 46), (68, 49), (66, 55), (72, 54), (82, 55)])
NOSE = poly('bark', [(61, 54), (67, 54), (69, 66), (66, 70), (60, 70), (58, 66)])
# eye hollows and the mouth hollow
EYEL = blob('hole', 52, 58, 5, rough=0.05, ry=3)
EYER = blob('hole', 76, 58, 5, rough=0.05, ry=3)
MOUTH = poly('hole', [(50, 76), (56, 73), (64, 75), (72, 73), (78, 76), (75, 84), (64, 87), (53, 84)])
# moss beard hanging from the lips, and moss on shoulders, arms and roots
blob('lichen', 64, 86, 14, rough=0.1, ry=4)
x0 = 50
while x0 <= 78:
    ln = 8 + rng.randint(0, 8) + int(14 * (1 - abs(x0 - 64) / 15))
    sway = rng.choice((-3, -2, 2, 3))
    tube('lichen', (x0, 85), (x0 + sway, 85 + ln * 0.5), (x0 + (x0 - 64) * 0.15, 85 + ln), 2.3, 0.6)
    x0 += rng.choice((2, 3, 3, 4))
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
        g = (x + 3.2 * math.sin(y * 0.16 + x * 0.05) + y * 0.18) % 7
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

# glowing eyes: hot core in the hollow, amber ring, a faint glow on the brow and cheeks around them
for ex in (52, 76):
    ey = 58
    for dx in range(-3, 4):
        px[ex + dx, ey] = (250, 200, 60, 255)
    for dx in range(-2, 3):
        px[ex + dx, ey - 1] = (232, 150, 36, 255)
        px[ex + dx, ey + 1] = (200, 110, 28, 255)
    for dx in (-1, 0, 1):
        px[ex + dx, ey] = (255, 246, 190, 255)
    px[ex, ey] = (255, 255, 240, 255)
    for gx, gy in [(-5, 3), (-4, 4), (4, 4), (5, 3), (-6, 1), (6, 1)]:
        r, g, b, a = px[ex + gx, ey + gy]
        if a and (r, g, b) != INK:
            px[ex + gx, ey + gy] = (min(255, r + 50), min(255, g + 32), b, 255)
# splintered wooden teeth in the mouth
for tx, top in [(54, True), (59, True), (64, True), (69, True), (74, True), (57, False), (66, False), (71, False)]:
    if top:
        px[tx, 76] = PAL['bark'][3] + (255,)
        px[tx, 77] = PAL['bark'][2] + (255,)
    else:
        px[tx, 84] = PAL['bark'][2] + (255,)
        px[tx, 83] = PAL['bark'][1] + (255,)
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
