#!/usr/bin/env python3
"""Slice 3.57: paints the whole arena field (30x17 tiles) as one picture.
Palette and motifs follow battle_sfc/backgrounds/bg_arena.png (sand ring, stone arches, blue banners
with gold stars). Only the look: walkable cells are still computed in field_map.gd."""
import math
import random
from pathlib import Path
from PIL import Image, ImageDraw

W, H = 480, 272
CX, CY = 240, 136          # ARENA_CENTER (14.5, 8) in pixels
SAND_R, CURB_R = 97, 109   # walkable cells (centre distance < 5.6 tiles) stay inside the curb
OUT = Path(__file__).resolve().parent.parent / "godot/assets/arena/arena_field.png"

INK = (46, 34, 40)
STONE = [(214, 190, 150), (196, 170, 132), (170, 144, 114), (134, 110, 94), (96, 78, 76)]
SAND = [(226, 194, 136), (216, 182, 124), (202, 166, 110), (180, 144, 96)]
BLUE = [(78, 108, 190), (48, 70, 148), (30, 42, 96)]
GOLD = [(255, 226, 122), (222, 172, 60), (146, 104, 40)]
RED = [(188, 70, 70), (146, 44, 54), (98, 30, 44)]

rng = random.Random(357)
img = Image.new("RGB", (W, H))
px = img.load()
d = ImageDraw.Draw(img)


def polar(r, a):
    return (CX + r * math.cos(a), CY + r * math.sin(a))


# --- terraces, outer wall and sand, per pixel --------------------------------------------------
TIER, TIERS = 17, 4
STANDS_R = CURB_R + TIER * TIERS  # 177
for y in range(H):
    for x in range(W):
        dx, dy = x + 0.5 - CX, y + 0.5 - CY
        r, a = math.hypot(dx, dy), math.atan2(dy, dx)
        if r < SAND_R:
            n = rng.random()
            c = SAND[0] if n < 0.12 else SAND[2] if n > 0.9 else SAND[1]
            if r > SAND_R - 4:
                c = SAND[3]  # shadow under the curb
        elif r < CURB_R:
            t = r - SAND_R
            joint = (a * CURB_R) % 14 < 1
            if t < 1 or t >= CURB_R - SAND_R - 1:
                c = INK
            elif t < 3 or t >= 9:
                c = GOLD[1] if t < 3 else GOLD[2]
            else:
                c = STONE[3] if joint else STONE[0] if t < 6 else STONE[1]
        elif r < STANDS_R:
            tier = int((r - CURB_R) // TIER)
            t = (r - CURB_R) - tier * TIER
            joint = (a * r + tier * 9) % 18 < 1
            if t < 2:
                c = STONE[4]          # riser shadow
            elif t < 4:
                c = STONE[0]          # lit edge of the step
            else:
                c = STONE[3] if joint else STONE[1 + tier % 2]
                if rng.random() < 0.05:
                    c = STONE[3]
        elif r < STANDS_R + 5:
            c = INK if r < STANDS_R + 1 else STONE[0] if r < STANDS_R + 3 else STONE[3]
        else:  # outer wall in the corners: dressed blocks
            row = y // 8
            joint = y % 8 == 0 or (x + row % 2 * 8) % 16 == 0
            c = STONE[4] if joint else STONE[2] if rng.random() > 0.08 else STONE[3]
        px[x, y] = c

# seated crowd on the terraces: small and muted, so the real NPCs still stand out
ROBES = [(70, 80, 128), (118, 62, 70), (74, 104, 80), (104, 80, 122), (84, 74, 90)]
HAIR = [(92, 62, 46), (58, 48, 56), (166, 124, 66), (128, 70, 52)]
for tier in range(TIERS):
    r = CURB_R + tier * TIER + 10
    count = int(2 * math.pi * r / 11)
    for i in range(count):
        a = (i + tier * 0.5) * 2 * math.pi / count
        x, y = (int(v) for v in polar(r, a))
        if rng.random() < 0.3 or not (-4 < x < W + 4 and -4 < y < H + 4):
            continue  # empty seat
        robe, hair = rng.choice(ROBES), rng.choice(HAIR)
        d.rectangle([x - 3, y, x + 3, y + 4], fill=robe, outline=INK)
        d.rectangle([x - 2, y - 4, x + 2, y], fill=(222, 176, 138))
        d.rectangle([x - 2, y - 5, x + 2, y - 3], fill=hair)

# stair aisles that cut the terraces into blocks
for deg in (45, 135, 225, 315):
    a = math.radians(deg)
    for r in range(CURB_R, STANDS_R, 4):
        nx, ny = -math.sin(a) * 8, math.cos(a) * 8
        x, y = polar(r, a)
        d.line([(x - nx, y - ny), (x + nx, y + ny)], fill=STONE[0], width=2)
        x, y = polar(r + 2, a)
        d.line([(x - nx, y - ny), (x + nx, y + ny)], fill=STONE[4], width=1)


def star(x, y, r, fill, points=5, inner=0.45, outline=None):
    pts = []
    for i in range(points * 2):
        a = -math.pi / 2 + i * math.pi / points
        k = r if i % 2 == 0 else r * inner
        pts.append((x + k * math.cos(a), y + k * math.sin(a)))
    d.polygon(pts, fill=fill, outline=outline)


# --- ring pattern: school emblem on the sand ---------------------------------------------------
def circle(r, fill, width=1):
    d.ellipse([CX - r, CY - r, CX + r - 1, CY + r - 1], outline=fill, width=width)


circle(82, SAND[3], 2)
circle(76, (244, 220, 166), 1)
circle(46, SAND[3], 2)
circle(40, (244, 220, 166), 1)
for i in range(24):  # rune ticks between the two rings
    a = i * math.pi / 12
    x, y = polar(61, a)
    if i % 3 == 0:
        star(x, y, 5, SAND[3], 4, 0.35)
    else:
        d.rectangle([x - 1, y - 1, x, y], fill=SAND[3])
star(CX, CY, 38, SAND[2], 8, 0.42, SAND[3])
star(CX, CY, 20, (236, 208, 150), 5, 0.45, SAND[3])
for side in (-1, 1):  # starting lines
    d.rectangle([CX - 14, CY + side * 52 - 1, CX + 13, CY + side * 52], fill=(244, 230, 190))


# --- entrances (west / east): carpet, steps and an arched door ---------------------------------
def entrance(side):
    inner = CX + side * (CURB_R - 1)
    outer = CX + side * 205
    x0, x1 = sorted([inner, outer])
    d.rectangle([x0, CY - 18, x1, CY + 17], fill=STONE[4])
    d.rectangle([x0, CY - 15, x1, CY + 14], fill=STONE[2])
    d.rectangle([x0, CY - 10, x1, CY + 9], fill=RED[1])
    for yy in (CY - 10, CY + 8):
        d.rectangle([x0, yy, x1, yy + 1], fill=GOLD[1])
    for yy in (CY - 18, CY + 14):  # side rails
        d.rectangle([x0, yy, x1, yy + 3], fill=STONE[0], outline=INK)
    # gate house at the far end
    gx = CX + side * 214
    d.rectangle([gx - 22, CY - 40, gx + 21, CY + 26], fill=STONE[1], outline=INK)
    for yy in range(CY - 32, CY + 26, 8):
        d.line([(gx - 21, yy), (gx + 20, yy)], fill=STONE[3])
    for xx in range(gx - 22, gx + 20, 11):  # crenels
        d.rectangle([xx, CY - 46, xx + 6, CY - 40], fill=STONE[0], outline=INK)
    d.pieslice([gx - 15, CY - 26, gx + 14, CY + 3], 180, 360, fill=INK, outline=STONE[0])
    d.rectangle([gx - 15, CY - 12, gx + 14, CY + 25], fill=INK)
    d.line([(gx - 16, CY - 12), (gx - 16, CY + 25)], fill=STONE[0], width=2)
    d.line([(gx + 15, CY - 12), (gx + 15, CY + 25)], fill=STONE[0], width=2)
    for xx in range(gx - 10, gx + 14, 6):  # portcullis, raised
        d.line([(xx, CY - 22), (xx, CY - 4)], fill=(108, 108, 124))
        d.point((xx, CY - 3), fill=(170, 170, 186))
    d.line([(gx - 13, CY - 14), (gx + 12, CY - 14)], fill=(108, 108, 124))
    star(gx, CY - 33, 6, GOLD[0], outline=GOLD[2])


entrance(-1)
entrance(1)


# --- judge's box (north) -----------------------------------------------------------------------
def judge_box():
    d.rectangle([214, 0, 265, 31], fill=STONE[3], outline=INK)
    d.rectangle([218, 8, 261, 26], fill=BLUE[2])
    for x in range(214, 266, 13):  # scalloped canopy
        col = BLUE[1] if (x - 214) // 13 % 2 == 0 else BLUE[0]
        d.rectangle([x, 0, x + 12, 7], fill=col)
        d.pieslice([x, 2, x + 12, 12], 0, 180, fill=col)
        d.arc([x, 2, x + 12, 12], 0, 180, fill=GOLD[1])
    d.rectangle([232, 12, 247, 24], fill=RED[2], outline=GOLD[1])  # chair back
    d.rectangle([222, 20, 257, 31], fill=STONE[0], outline=INK)   # desk
    d.rectangle([224, 22, 255, 29], fill=BLUE[1], outline=GOLD[1])
    star(240, 26, 4, GOLD[0])
    for x in (215, 262):  # posts
        d.rectangle([x, 6, x + 2, 31], fill=GOLD[1])


judge_box()


# --- banners -----------------------------------------------------------------------------------
def pennant(x, y):
    """Flag on a gold pole; (x, y) is the foot of the pole."""
    d.ellipse([x - 5, y - 3, x + 6, y + 2], fill=STONE[4])
    d.rectangle([x, y - 34, x + 1, y - 1], fill=GOLD[1])
    d.ellipse([x - 1, y - 37, x + 2, y - 34], fill=GOLD[0])
    d.polygon([(x + 2, y - 33), (x + 22, y - 31), (x + 16, y - 26), (x + 22, y - 20), (x + 2, y - 18)],
              fill=BLUE[1], outline=INK)
    d.line([(x + 3, y - 31), (x + 17, y - 30)], fill=BLUE[0])
    star(x + 9, y - 25, 5, GOLD[0])


def hanging(x, y):
    """Wall banner; (x, y) is the top centre."""
    d.rectangle([x - 9, y - 2, x + 8, y - 1], fill=GOLD[1])
    d.polygon([(x - 7, y), (x + 6, y), (x + 6, y + 22), (x, y + 17), (x - 7, y + 22)], fill=BLUE[1], outline=INK)
    d.line([(x - 5, y + 1), (x - 5, y + 18)], fill=BLUE[0])
    d.line([(x - 6, y + 1), (x + 5, y + 1)], fill=GOLD[1])
    star(x, y + 8, 5, GOLD[0])


for x, y in ((102, 52), (356, 52), (108, 258), (350, 258)):
    pennant(x, y)
for x, y in ((92, 62), (388, 62), (92, 196), (388, 196), (62, 8), (418, 8), (62, 240), (418, 240)):
    hanging(x, y)

OUT.parent.mkdir(parents=True, exist_ok=True)
img.save(OUT)
print("wrote", OUT)
