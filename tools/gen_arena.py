#!/usr/bin/env python3
"""Slice 3.63a: paints the whole arena field (30x17 tiles) as one picture, a stone coliseum after the
Dragon Quest IV tournament: raised flagstone stage, terraces packed with a painted crowd, the headmaster's /
judges' box in the north and two great gates. Only the look: walkable cells are computed in field_map.gd.
Slice 3.63b: the arena battle background (bg_arena) is painted below with the same stone, colours and crowd."""
import math
import random
from pathlib import Path
from PIL import Image, ImageDraw

W, H = 480, 272
CX, CY = 240, 136          # ARENA_CENTER (14.5, 8) in pixels
OUT = Path(__file__).resolve().parent.parent / "godot/assets/arena/arena_field.png"

INK = (46, 34, 40)
# stone from light to dark
STONE = [(222, 212, 190), (196, 184, 162), (166, 152, 136), (128, 114, 108), (88, 76, 82)]
PAVE = [(218, 208, 188), (206, 195, 174), (194, 182, 162)]
SAND = [(190, 158, 112), (172, 140, 100), (140, 112, 86)]
BLUE = [(78, 108, 190), (48, 70, 148), (30, 42, 96)]
GOLD = [(255, 226, 122), (222, 172, 60), (146, 104, 40)]
RED = [(188, 70, 70), (146, 44, 54), (98, 30, 44)]
WOOD = [(168, 112, 66), (134, 86, 52), (96, 60, 42)]
IRON = [(150, 150, 166), (92, 90, 108)]

rng = random.Random(363)
img = Image.new("RGB", (W, H))
d = ImageDraw.Draw(img)


def octagon(hx, hy, cx_, cy_, dy=0):
    """Vertices of the eight-sided ring: half width hx, half height hy, top edge cx_, side edge cy_."""
    pts = [(-cx_, -hy), (cx_, -hy), (hx, -cy_), (hx, cy_), (cx_, hy), (-cx_, hy), (-hx, cy_), (-hx, -cy_)]
    return [(CX + x, CY + y + dy) for x, y in pts]


STAGE = (106, 99, 44, 41)   # every walkable cell (centre distance < 5.6 tiles) is on this top face
WALL = octagon(121, 111, 52, 49)  # inner edge of the stands


def edges(poly):
    """Outward unit normal and offset of each edge of a convex polygon (clockwise on screen)."""
    out = []
    for (x0, y0), (x1, y1) in zip(poly, poly[1:] + poly[:1]):
        ln = math.hypot(x1 - x0, y1 - y0)
        nx, ny = (y1 - y0) / ln, -(x1 - x0) / ln
        out.append((nx, ny, nx * x0 + ny * y0))
    return out


E = edges(WALL)


def ring(dist):
    """WALL pushed outward by dist."""
    pts = []
    for (a, b, c), (e, f, g) in zip(E[-1:] + E[:-1], E):
        det = a * f - b * e
        c2, g2 = c + dist, g + dist
        pts.append(((c2 * f - b * g2) / det, (a * g2 - c2 * e) / det))
    return pts


def star(x, y, r, fill, points=5, inner=0.45, outline=None):
    pts = []
    for i in range(points * 2):
        a = -math.pi / 2 + i * math.pi / points
        k = r if i % 2 == 0 else r * inner
        pts.append((x + k * math.cos(a), y + k * math.sin(a)))
    d.polygon(pts, fill=fill, outline=outline)


# --- terraces and outer wall, per pixel --------------------------------------------------------
TIER, TIERS = 12, 9
STANDS = TIER * TIERS
px = img.load()
for y in range(H):
    for x in range(W):
        r = max(a * (x + 0.5) + b * (y + 0.5) - c for a, b, c in E)
        if r < STANDS:
            t = r % TIER
            c = STONE[4] if t < 2 else STONE[1] if t < 4 else STONE[3] if rng.random() < 0.06 else STONE[2]
        elif r < STANDS + 5:
            c = INK if r < STANDS + 1 else STONE[0] if r < STANDS + 3 else STONE[3]
        else:  # outer wall of the coliseum: dressed blocks
            row = y // 8
            joint = y % 8 == 0 or (x + row % 2 * 8) % 16 == 0
            c = STONE[4] if joint else STONE[2] if rng.random() > 0.1 else STONE[3]
        px[x, y] = c

# arches in the outer wall, in the four corners
for sx in (-1, 1):
    for top in (3, 233):
        for off in (212, 232):
            x = CX + sx * off
            d.rectangle([x - 7, top + 6, x + 6, top + 30], fill=INK)
            d.pieslice([x - 7, top, x + 6, top + 13], 180, 360, fill=INK)
            d.arc([x - 9, top - 2, x + 8, top + 15], 180, 360, fill=STONE[0], width=2)
            for xx in (x - 9, x + 7):
                d.rectangle([xx, top + 6, xx + 1, top + 30], fill=STONE[0])

# --- the crowd ---------------------------------------------------------------------------------
ROBES = [(92, 104, 158), (156, 78, 80), (92, 134, 100), (130, 98, 138), (172, 134, 82), (112, 106, 118), (190, 180, 168)]
HAIR = [(98, 66, 48), (58, 48, 58), (186, 144, 74), (140, 74, 52), (170, 166, 170)]
SKIN = [(226, 182, 144), (202, 154, 118), (240, 200, 164)]


def spectator(x, y):
    """One seated spectator, about 8x11 px; (x, y) is the middle of the lap."""
    robe, hair = rng.choice(ROBES), rng.choice(HAIR)
    dark = tuple(v * 2 // 3 for v in robe)
    y += rng.choice((0, 0, 1))
    d.rectangle([x - 4, y - 2, x + 3, y + 3], fill=robe, outline=INK)
    d.line([(x - 3, y + 2), (x + 2, y + 2)], fill=dark)
    d.rectangle([x - 3, y - 7, x + 2, y - 2], fill=rng.choice(SKIN), outline=INK)
    d.rectangle([x - 2, y - 7, x + 1, y - 6], fill=hair)
    if y > CY:  # the lower stands are seen from behind: mostly hair
        d.rectangle([x - 2, y - 6, x + 1, y - 3], fill=hair)
    else:
        d.point((x - 1, y - 4), fill=INK)
        d.point((x + 1, y - 4), fill=INK)
    n = rng.random()
    if n < 0.09:    # pointed hat
        d.polygon([(x - 4, y - 6), (x + 3, y - 6), (x, y - 11)], fill=dark, outline=INK)
    elif n < 0.18:  # cheering, both arms up
        for ax in (x - 5, x + 4):
            d.line([(ax, y - 1), (ax, y - 6)], fill=robe)
            d.point((ax, y - 7), fill=SKIN[0])


seats = []
for tier in range(TIERS):
    pts = ring(tier * TIER + 7)
    carry = tier * 4.5
    for (x0, y0), (x1, y1) in zip(pts, pts[1:] + pts[:1]):
        ln = math.hypot(x1 - x0, y1 - y0)
        s = carry % 9
        while s < ln - 3:
            seats.append((round(x0 + (x1 - x0) * s / ln), round(y0 + (y1 - y0) * s / ln)))
            s += 9
        carry = s - ln


def near_segment(p, a, b, dist):
    vx, vy = b[0] - a[0], b[1] - a[1]
    t = max(0.0, min(1.0, ((p[0] - a[0]) * vx + (p[1] - a[1]) * vy) / (vx * vx + vy * vy)))
    return math.hypot(p[0] - a[0] - t * vx, p[1] - a[1] - t * vy) < dist


# stairs that cut the stands into blocks, running out from the corners of the inner wall
AISLES = list(zip(WALL, ring(STANDS)))
for a, b in AISLES:
    ln = math.hypot(b[0] - a[0], b[1] - a[1])
    ux, uy = (b[0] - a[0]) / ln, (b[1] - a[1]) / ln
    d.line([a, b], fill=STONE[3], width=11)
    for s in range(0, int(ln), 4):
        x, y = a[0] + ux * s, a[1] + uy * s
        d.line([(x + uy * 5, y - ux * 5), (x - uy * 5, y + ux * 5)], fill=STONE[0], width=2)

for x, y in sorted(seats, key=lambda p: (p[1], p[0])):
    if -5 < x < W + 5 and -3 < y < H + 9 and rng.random() > 0.04 \
            and not any(near_segment((x, y), a, b, 9) for a, b in AISLES):
        spectator(x, y)

# --- ground inside the wall, and the wall itself -----------------------------------------------
d.polygon(WALL, fill=SAND[1])
for _ in range(2600):
    x, y = rng.randrange(CX - 120, CX + 121), rng.randrange(CY - 110, CY + 111)
    if max(a * x + b * y - c for a, b, c in E) < -3:
        d.point((x, y), fill=rng.choice((SAND[0], SAND[2])))
for off, col, width in ((3, INK, 1), (1, STONE[0], 3), (-1, STONE[1], 2), (-3, STONE[4], 2)):
    pts = ring(off)
    d.line(pts + pts[:1], fill=col, width=width)
for x, y in WALL:  # posts at the corners
    d.rectangle([x - 4, y - 6, x + 3, y + 3], fill=STONE[1], outline=INK)
    d.rectangle([x - 5, y - 8, x + 4, y - 6], fill=STONE[0], outline=INK)

# --- the raised stage --------------------------------------------------------------------------
RISE = 9
d.polygon(octagon(*STAGE, dy=RISE + 3), fill=SAND[2])        # shadow on the ground
top = octagon(*STAGE)
low = octagon(*STAGE, dy=RISE)
for i in (2, 3, 4, 5, 6):  # front and side faces, seen from the south
    j = (i + 1) % 8
    d.polygon([top[i], top[j], low[j], low[i]], fill=STONE[3] if i == 4 else STONE[4], outline=INK)
(x0, y0), (x1, _) = top[5], top[4]
for x in range(int(x0) + 2, int(x1), 11):  # blocks of the front face
    d.line([(x, y0 + 3), (x, y0 + RISE - 1)], fill=STONE[4])
d.line([(x0, y0 + 2), (x1, y0 + 2)], fill=STONE[1])

pave = Image.new("RGB", (W, H), STONE[2])  # flagstones, clipped to the top face
p = ImageDraw.Draw(pave)
for row, y in enumerate(range(CY - 104, CY + 104, 16)):
    for x in range(CX - 120 + (row % 2) * 12, CX + 120, 24):
        p.rectangle([x, y, x + 22, y + 14], fill=rng.choice(PAVE))
        p.line([(x, y), (x + 22, y)], fill=STONE[0])
        p.line([(x, y), (x, y + 14)], fill=STONE[0])
        if rng.random() < 0.12:  # a crack
            sx, sy = x + rng.randrange(4, 16), y + rng.randrange(3, 9)
            p.line([(sx, sy), (sx + 3, sy + 2), (sx + 5, sy + 5)], fill=STONE[2])
mask = Image.new("L", (W, H), 0)
ImageDraw.Draw(mask).polygon(top, fill=255)
img.paste(pave, (0, 0), mask)
d.line(top + top[:1], fill=INK, width=1)
for inset, col in ((2, STONE[0]), (6, GOLD[1]), (7, GOLD[2])):  # rim and gold inlay
    pts = octagon(STAGE[0] - inset, STAGE[1] - inset, STAGE[2] - inset // 2, STAGE[3] - inset // 2)
    d.line(pts + pts[:1], fill=col)
for r, col in ((52, STONE[3]), (49, STONE[0]), (30, STONE[3])):  # school emblem
    d.ellipse([CX - r, CY - r, CX + r - 1, CY + r - 1], outline=col, width=2)
star(CX, CY, 28, STONE[2], 8, 0.42, STONE[3])
star(CX, CY, 17, GOLD[1], 5, 0.45, GOLD[2])
for i in range(8):
    a = (i + 0.5) * math.pi / 4
    star(CX + 41 * math.cos(a), CY + 41 * math.sin(a), 5, STONE[2], 4, 0.35)
for side in (-1, 1):  # starting lines
    d.rectangle([CX - 14, CY + side * 66 - 1, CX + 13, CY + side * 66], fill=BLUE[1])

# front steps up to the stage (south)
for i in range(3):
    y = CY + STAGE[1] + i * 4
    d.rectangle([CX - 20 - i * 2, y, CX + 19 + i * 2, y + 3], fill=STONE[1], outline=INK)
    d.line([(CX - 19 - i * 2, y + 1), (CX + 18 + i * 2, y + 1)], fill=STONE[0])


# --- the great gates (west and east) -----------------------------------------------------------
def gate(side):
    gx = CX + side * 192
    # red carpet from the gate to the stage
    x0, x1 = sorted([gx, CX + side * (STAGE[0] - 1)])
    d.rectangle([x0, CY - 15, x1, CY + 20], fill=STONE[4])
    d.rectangle([x0, CY - 11, x1, CY + 16], fill=RED[1])
    for yy in (CY - 10, CY + 14):
        d.rectangle([x0, yy, x1, yy + 1], fill=GOLD[1])
    r0, r1 = sorted([gx, CX + side * 121])
    for yy in (CY - 18, CY + 18):  # side rails through the stands
        d.rectangle([r0, yy, r1, yy + 4], fill=STONE[1], outline=INK)
    # gate house with two towers
    d.rectangle([gx - 38, CY - 52, gx + 37, CY + 40], fill=STONE[2], outline=INK)
    for row, yy in enumerate(range(CY - 52, CY + 40, 9)):
        d.line([(gx - 37, yy), (gx + 36, yy)], fill=STONE[3])
        for xx in range(gx - 37 + row % 2 * 8, gx + 37, 16):
            d.line([(xx, yy), (xx, min(yy + 9, CY + 39))], fill=STONE[3])
    for tx in (gx - 38, gx + 24):  # towers
        d.rectangle([tx, CY - 66, tx + 13, CY + 42], fill=STONE[1], outline=INK)
        d.line([(tx + 2, CY - 64), (tx + 2, CY + 40)], fill=STONE[0], width=2)
        for xx in (tx, tx + 9):
            d.rectangle([xx, CY - 71, xx + 4, CY - 66], fill=STONE[0], outline=INK)
        d.rectangle([tx + 3, CY - 48, tx + 10, CY - 22], fill=BLUE[1], outline=INK)
        d.polygon([(tx + 3, CY - 22), (tx + 10, CY - 22), (tx + 7, CY - 17)], fill=BLUE[1], outline=INK)
        star(tx + 7, CY - 36, 4, GOLD[0])
    for xx in range(gx - 23, gx + 20, 12):  # crenels
        d.rectangle([xx, CY - 59, xx + 7, CY - 52], fill=STONE[0], outline=INK)
    # arch of dressed stones, then the double door
    d.pieslice([gx - 24, CY - 46, gx + 23, CY + 1], 180, 360, fill=STONE[0], outline=INK)
    d.rectangle([gx - 24, CY - 23, gx + 23, CY + 40], fill=STONE[0], outline=INK)
    for i in range(1, 7):
        a = math.pi + i * math.pi / 7
        d.line([(gx + 19 * math.cos(a), CY - 23 + 19 * math.sin(a)),
                (gx + 23 * math.cos(a), CY - 23 + 23 * math.sin(a))], fill=STONE[3])
    d.pieslice([gx - 19, CY - 41, gx + 18, CY - 4], 180, 360, fill=WOOD[1], outline=INK)
    d.rectangle([gx - 19, CY - 23, gx + 18, CY + 38], fill=WOOD[1])
    for xx in range(gx - 19, gx + 19, 6):  # planks
        h = int(math.sqrt(max(0, 18 ** 2 - (xx - gx) ** 2)))
        d.line([(xx, CY - 23 - h), (xx, CY + 38)], fill=WOOD[2])
        d.line([(xx + 1, CY - 23 - h), (xx + 1, CY + 38)], fill=WOOD[0])
    for yy in (CY - 22, CY + 2, CY + 28):  # iron bands with studs
        d.rectangle([gx - 19, yy, gx + 18, yy + 4], fill=IRON[1], outline=INK)
        for xx in range(gx - 16, gx + 18, 6):
            d.point((xx, yy + 2), fill=IRON[0])
    d.rectangle([gx - 1, CY - 41, gx, CY + 38], fill=INK)  # seam
    for xx in (gx - 6, gx + 5):  # ring handles
        d.ellipse([xx - 3, CY + 10, xx + 2, CY + 16], outline=GOLD[0])
    d.polygon([(gx - 8, CY - 58), (gx + 7, CY - 58), (gx + 7, CY - 47), (gx, CY - 40), (gx - 8, CY - 47)],
              fill=BLUE[1], outline=GOLD[1])  # crest over the keystone
    star(gx, CY - 51, 5, GOLD[0])
    d.rectangle([gx - 28, CY + 39, gx + 27, CY + 43], fill=STONE[0], outline=INK)  # threshold


gate(-1)
gate(1)


# --- headmaster's / judges' box (north) --------------------------------------------------------
def judge_box():
    d.rectangle([164, 0, 315, 37], fill=STONE[3], outline=INK)
    d.rectangle([170, 8, 309, 28], fill=RED[2])
    for x in range(176, 306, 12):  # folds of the back curtain
        d.line([(x, 12), (x, 27)], fill=RED[1], width=3)
    # high-backed chair of the headmaster, empty, with the crest
    d.rectangle([229, 11, 250, 31], fill=GOLD[2], outline=INK)
    d.rectangle([232, 14, 247, 29], fill=BLUE[1], outline=GOLD[0])
    d.polygon([(229, 11), (239, 7), (250, 11)], fill=GOLD[1], outline=INK)
    star(240, 20, 5, GOLD[0])
    for x, hair in ((190, HAIR[4]), (211, HAIR[1]), (269, HAIR[0]), (290, HAIR[4])):  # painted judges
        d.rectangle([x - 7, 22, x + 6, 31], fill=BLUE[2], outline=INK)
        d.rectangle([x - 4, 14, x + 3, 22], fill=SKIN[0], outline=INK)
        d.rectangle([x - 4, 13, x + 3, 16], fill=hair)
        d.point((x - 2, 18), fill=INK)
        d.point((x + 1, 18), fill=INK)
        d.line([(x - 1, 23), (x - 1, 30)], fill=GOLD[1])
        if hair == HAIR[4]:  # white beard
            d.polygon([(x - 3, 20), (x + 2, 20), (x, 26)], fill=(232, 230, 228))
    # balcony front with the school crest
    d.rectangle([160, 29, 319, 33], fill=STONE[0], outline=INK)
    d.rectangle([164, 34, 315, 40], fill=STONE[1], outline=INK)
    for x in range(170, 312, 10):
        d.rectangle([x, 35, x + 3, 39], fill=STONE[3])
    d.polygon([(224, 30), (255, 30), (255, 38), (240, 46), (224, 38)], fill=BLUE[1], outline=GOLD[0])
    star(240, 36, 6, GOLD[0], outline=GOLD[2])
    # canopy
    for i, x in enumerate(range(160, 320, 16)):
        col = BLUE[1] if i % 2 == 0 else BLUE[0]
        d.rectangle([x, 0, x + 15, 6], fill=col)
        d.pieslice([x, 1, x + 15, 11], 0, 180, fill=col)
        d.arc([x, 1, x + 15, 11], 0, 180, fill=GOLD[1])
        d.point((x + 7, 12), fill=GOLD[0])
    d.line([(160, 1), (319, 1)], fill=GOLD[1], width=2)
    for x in (165, 311):  # gilded posts
        d.rectangle([x, 6, x + 3, 33], fill=GOLD[1], outline=GOLD[2])


judge_box()


# --- banners -----------------------------------------------------------------------------------
def hanging(x, y):
    """Banner; (x, y) is the top centre."""
    d.rectangle([x - 9, y - 2, x + 8, y - 1], fill=GOLD[1])
    d.polygon([(x - 7, y), (x + 6, y), (x + 6, y + 24), (x, y + 19), (x - 7, y + 24)], fill=BLUE[1], outline=INK)
    d.line([(x - 5, y + 1), (x - 5, y + 20)], fill=BLUE[0])
    d.line([(x - 6, y + 1), (x + 5, y + 1)], fill=GOLD[1])
    star(x, y + 9, 5, GOLD[0])


for x in (150, 329):
    hanging(x, 4)
for x in (88, 391):
    hanging(x, 34)
    hanging(x, 212)

OUT.parent.mkdir(parents=True, exist_ok=True)
img.save(OUT)
print("wrote", OUT)


# --- slice 3.63b: battle background, the same coliseum seen from the stage -----------------------
BW, BH = 480, 270
BG_OUT = OUT.parent.parent / "battle_sfc/backgrounds/bg_arena.png"
img = Image.new("RGB", (BW, BH))
d = ImageDraw.Draw(img)   # spectator(), star() and hanging() draw through this global

# sky and clouds
for y in range(30):
    d.line([(0, y), (BW, y)], fill=(70 + y * 3, 118 + y * 3, 190 + y * 2))
for x, y in ((58, 9), (178, 6), (322, 11), (432, 7)):
    for dx, dy, r in ((-9, 2, 5), (0, 0, 8), (10, 2, 6)):
        d.ellipse([x + dx - r, y + dy - r // 2, x + dx + r, y + dy + r // 2 + 1], fill=(238, 240, 246))

# top of the outer wall: crenels and arches
d.rectangle([0, 18, BW, 43], fill=STONE[2])
d.line([(0, 18), (BW, 18)], fill=STONE[0], width=2)
for x in range(2, BW, 24):
    d.rectangle([x, 13, x + 11, 18], fill=STONE[1], outline=INK)
for x in range(8, BW, 24):
    d.pieslice([x, 22, x + 13, 35], 180, 360, fill=INK)
    d.rectangle([x, 29, x + 13, 40], fill=INK)
    d.arc([x - 2, 20, x + 15, 37], 180, 360, fill=STONE[0], width=2)

# terraces packed with the crowd, cut by stairs
for tier in range(5):
    y = 42 + tier * 13
    d.rectangle([0, y, BW, y + 12], fill=STONE[2])
    d.rectangle([0, y + 10, BW, y + 11], fill=STONE[1])
    d.line([(0, y + 12), (BW, y + 12)], fill=STONE[4])
    for x in range(3 + tier % 2 * 4, BW + 4, 9):
        if rng.random() > 0.04:
            spectator(x, y + 8)
for x in (132, 348):
    d.rectangle([x - 8, 42, x + 7, 107], fill=STONE[3])
    for y in range(42, 108, 5):
        d.line([(x - 7, y), (x + 6, y)], fill=STONE[0], width=2)

# headmaster's / judges' box: the field picture's box itself, behind the opponent
box = Image.open(OUT).crop((156, 0, 324, 47))
img.paste(box, (156, 40))
d.rectangle([156, 87, 323, 107], fill=STONE[2], outline=INK)
for x in (168, 306):
    d.rectangle([x, 88, x + 5, 107], fill=STONE[1], outline=INK)

# wall around the ground
d.rectangle([0, 106, BW, 130], fill=STONE[2])
d.rectangle([0, 105, BW, 108], fill=STONE[0], outline=INK)
for row, y in enumerate(range(109, 130, 7)):
    d.line([(0, y), (BW, y)], fill=STONE[3])
    for x in range(row % 2 * 9, BW, 18):
        d.line([(x, y), (x, y + 6)], fill=STONE[3])
for x in (168, 312):
    hanging(x, 109)


def battle_gate(gx):
    """Great gate: towers, arch and double door; (gx, 130) is the middle of the threshold."""
    d.rectangle([gx - 34, 56, gx + 33, 130], fill=STONE[2], outline=INK)
    for y in range(64, 130, 9):
        d.line([(gx - 33, y), (gx + 32, y)], fill=STONE[3])
    for tx in (gx - 38, gx + 25):
        d.rectangle([tx, 48, tx + 12, 130], fill=STONE[1], outline=INK)
        d.line([(tx + 2, 50), (tx + 2, 129)], fill=STONE[0], width=2)
        for x in (tx, tx + 8):
            d.rectangle([x, 43, x + 4, 48], fill=STONE[0], outline=INK)
        d.rectangle([tx + 3, 60, tx + 9, 86], fill=BLUE[1], outline=INK)
        star(tx + 6, 71, 3, GOLD[0])
    for x in range(gx - 22, gx + 20, 12):
        d.rectangle([x, 50, x + 7, 56], fill=STONE[0], outline=INK)
    d.pieslice([gx - 23, 66, gx + 22, 112], 180, 360, fill=STONE[0], outline=INK)
    d.rectangle([gx - 23, 89, gx + 22, 130], fill=STONE[0], outline=INK)
    d.pieslice([gx - 18, 71, gx + 17, 107], 180, 360, fill=WOOD[1], outline=INK)
    d.rectangle([gx - 18, 89, gx + 17, 130], fill=WOOD[1])
    for x in range(gx - 18, gx + 18, 6):
        h = int(math.sqrt(max(0, 17 ** 2 - (x - gx) ** 2)))
        d.line([(x, 89 - h), (x, 130)], fill=WOOD[2])
        d.line([(x + 1, 89 - h), (x + 1, 130)], fill=WOOD[0])
    for y in (90, 114):
        d.rectangle([gx - 18, y, gx + 17, y + 4], fill=IRON[1], outline=INK)
        for x in range(gx - 15, gx + 17, 6):
            d.point((x, y + 2), fill=IRON[0])
    d.line([(gx, 72), (gx, 130)], fill=INK, width=2)
    for x in (gx - 6, gx + 6):
        d.ellipse([x - 3, 101, x + 2, 107], outline=GOLD[0])
    d.polygon([(gx - 8, 53), (gx + 7, 53), (gx + 7, 64), (gx, 71), (gx - 8, 64)], fill=BLUE[1], outline=GOLD[1])
    star(gx, 60, 5, GOLD[0])


battle_gate(62)
battle_gate(418)

# sand ground
d.rectangle([0, 131, BW, BH], fill=SAND[1])
d.rectangle([0, 131, BW, 133], fill=SAND[2])
for _ in range(2400):
    d.point((rng.randrange(BW), rng.randrange(134, BH)), fill=rng.choice((SAND[0], SAND[2])))

# the raised flagstone stage in perspective, emblem in the middle
top = [(112, 138), (368, 138), (452, 166), (500, 280), (-20, 280), (28, 166)]
d.polygon([(x, y + 6) for x, y in top], fill=SAND[2])
pave = Image.new("RGB", (BW, BH), PAVE[1])
p = ImageDraw.Draw(pave)
y, h = 138, 7
while y < BH:
    for i in range(-12, 12):  # joints run towards a vanishing point behind the box
        x0, x1 = (240 + (i + (y // 3 % 2) * 0.5) * 34 * (v - 70) / 100 for v in (y, y + h))
        w0, w1 = (34 * (v - 70) / 100 for v in (y, y + h))
        p.polygon([(x0, y), (x0 + w0, y), (x1 + w1, y + h), (x1, y + h)], fill=rng.choice(PAVE))
        p.line([(x0, y), (x1, y + h)], fill=STONE[2])
    p.line([(0, y), (BW, y)], fill=STONE[2])
    y, h = y + h, h + 3
mask = Image.new("L", (BW, BH), 0)
ImageDraw.Draw(mask).polygon(top, fill=255)
img.paste(pave, (0, 0), mask)
d.line(top + top[:1], fill=INK)
for dy, col in ((2, STONE[0]), (5, GOLD[1])):
    d.line([(28 + dy, 166 + dy // 2), (112 + dy, 138 + dy), (368 - dy, 138 + dy), (452 - dy, 166 + dy // 2)], fill=col)
for rx, ry, col in ((150, 45, STONE[3]), (143, 42, STONE[0]), (88, 25, STONE[3])):
    d.ellipse([240 - rx, 188 - ry, 240 + rx, 188 + ry], outline=col, width=2)
pts = []
for i in range(10):
    a, k = -math.pi / 2 + i * math.pi / 5, 1 if i % 2 == 0 else 0.45
    pts.append((240 + 66 * k * math.cos(a), 188 + 20 * k * math.sin(a)))
d.polygon(pts, fill=GOLD[1], outline=GOLD[2])

img.save(BG_OUT)
print("wrote", BG_OUT)
