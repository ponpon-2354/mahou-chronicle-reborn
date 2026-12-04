#!/usr/bin/env python3
"""Slice 3.59c: the old treant of the forest (128x124): a wide leaf crown, a trunk with an old face,
a moss beard, two branch arms and spreading roots. Same output on every run (fixed seed)."""
import math
import random
from pathlib import Path
from PIL import Image, ImageDraw

ART = Path(__file__).resolve().parents[1] / 'godot' / 'assets' / 'battle_sfc' / 'enemies'
W, H = 128, 124
INK = (22, 12, 14, 255)
BARK = [(52, 32, 26, 255), (86, 54, 36, 255), (122, 82, 48, 255), (160, 116, 66, 255), (196, 156, 94, 255)]
LEAF = [(20, 50, 36, 255), (34, 82, 44, 255), (58, 118, 50, 255), (98, 156, 58, 255), (164, 196, 82, 255)]
MOSS = [(70, 96, 70, 255), (112, 138, 96, 255), (160, 180, 128, 255), (204, 214, 166, 255)]
GLOW = [(150, 90, 12, 255), (244, 178, 36, 255), (255, 238, 150, 255)]
rng = random.Random(359)
out = Image.new('RGBA', (W, H))
d = ImageDraw.Draw(out)

def clump(cx, cy, r):
    """A ragged tuft of leaves: dark edge underneath, lit upper left, small leaf strokes."""
    def leaf(x, y, tone):
        d.polygon([(x-2, y), (x, y-2), (x+2, y), (x, y+2)], fill=LEAF[tone])
    d.ellipse([cx-r+1, cy-r+1, cx+r-1, cy+r-1], fill=LEAF[1])
    for k in range(r * 2):
        a = 2 * math.pi * k / (r * 2)
        x, y = cx + round(math.cos(a) * (r - 1)), cy + round(math.sin(a) * (r - 1))
        leaf(x, y, 0 if math.sin(a) > 0.2 else 2 if math.cos(a) < 0.3 else 1)
    for _ in range(r * r // 5):
        x, y = cx + rng.randint(-r+2, r-2), cy + rng.randint(-r+2, r-2)
        if (x-cx)**2 + (y-cy)**2 > (r-2)**2: continue
        lit = (x - cx) + (y - cy)
        tone = 4 if lit < -r else 3 if lit < 0 else 2 if lit < r//2 else 0
        d.line([(x, y), (x+1, y)], fill=LEAF[tone])
        d.point((x, y+1), fill=LEAF[max(0, tone-1)])

def limb(points, tone=2):
    """A wooden shape with an outline, a lit left edge and a shaded right edge."""
    mask = Image.new('1', (W, H))
    ImageDraw.Draw(mask).polygon(points, fill=1)
    m = mask.load()
    px = out.load()
    inside = lambda x, y: 0 <= x < W and 0 <= y < H and m[x, y]
    for y in range(H):
        for x in range(W):
            if not m[x, y]: continue
            if not (inside(x-1, y) and inside(x+1, y) and inside(x, y-1) and inside(x, y+1)): px[x, y] = INK
            elif not (inside(x-3, y) and inside(x, y-3)): px[x, y] = BARK[tone+1]
            elif not (inside(x+4, y) and inside(x, y+3)): px[x, y] = BARK[tone-1]
            else: px[x, y] = BARK[tone]
    # grain: broken vertical strokes
    xs, ys = [p[0] for p in points], [p[1] for p in points]
    for _ in range((max(xs)-min(xs)) * (max(ys)-min(ys)) // 55):
        x, y = rng.randint(min(xs), max(xs)), rng.randint(min(ys), max(ys))
        length = rng.randint(2, 6)
        if all(inside(x+i, y+j) for i in (-2, 2) for j in (-1, length+1)):
            for j in range(length):
                px[x, y+j] = BARK[tone-1]
                if j: px[x-1, y+j] = BARK[tone+1]

# the crown behind everything
for cx, cy, r in [(40,20,15),(64,14,14),(88,20,15),(22,30,13),(106,30,13),(50,30,14),(78,30,14),(12,42,10),(116,42,10),(32,40,11),(96,40,11)]:
    clump(cx, cy, r)
edge = out.copy().load(); px = out.load()
for y in range(H):
    for x in range(W):
        if not edge[x, y][3] and any(0 <= x+i < W and 0 <= y+j < H and edge[x+i, y+j][3] for i, j in ((1,0),(-1,0),(0,1),(0,-1))): px[x, y] = INK
# dead branches above the leaves
for line in [[(36,34),(22,18),(20,4)], [(23,19),(9,13),(6,6)], [(92,34),(106,18),(108,3)], [(105,19),(119,14),(123,7)], [(60,22),(56,8),(50,2)], [(58,13),(68,3)]]:
    d.line(line, fill=INK, width=5, joint='curve')
    d.line(line, fill=BARK[3], width=3, joint='curve')
    d.line([(x-1, y) for x, y in line], fill=BARK[4], width=1)
# arms: thick boughs that end in long twig fingers
limb([(40,48),(24,44),(10,52),(4,70),(2,92),(10,100),(20,94),(18,74),(26,64),(42,68)])
limb([(88,48),(104,44),(118,52),(124,70),(126,92),(118,100),(108,94),(110,74),(102,64),(86,68)])
for x, dx in [(4,-2),(9,0),(15,2),(20,3)]:
    limb([(x,90),(x+5,90),(x+4+dx,104),(x+1+dx,114),(x+dx,102)], 2)
    limb([(103+x-4,90),(108+x-4,90),(107+x-4+dx,102),(106+x-4+dx,114),(103+x-4+dx,104)], 2)
# roots
limb([(40,92),(30,104),(18,112),(22,120),(36,114),(48,104),(52,96)], 1)
limb([(88,92),(98,104),(110,112),(106,120),(92,114),(80,104),(76,96)], 1)
limb([(52,98),(46,112),(40,122),(54,122),(60,108),(64,100)], 1)
limb([(76,98),(82,112),(88,122),(74,122),(68,108),(64,100)], 1)
# the trunk
limb([(44,30),(56,24),(72,24),(84,30),(92,48),(88,64),(92,84),(90,100),(76,106),(64,100),(52,106),(38,100),(36,84),(40,64),(36,48)])
# a hollow low in the trunk with the old light of the forest
d.ellipse([56,86,72,101], fill=INK); d.ellipse([59,89,69,99], fill=GLOW[0]); d.ellipse([61,90,67,97], fill=GLOW[1]); d.rectangle([63,92,64,94], fill=GLOW[2])
# the face: a heavy brow, deep eyes, a knot of a nose, a mouth lost in the beard
d.polygon([(42,40),(54,34),(64,41),(74,34),(86,40),(84,48),(72,45),(64,50),(56,45),(44,48)], fill=BARK[3], outline=INK)
d.line([(43,40),(54,35),(63,41)], fill=BARK[4]); d.line([(66,41),(74,35),(85,40)], fill=BARK[4])
for ex in (47, 71):
    d.polygon([(ex,47),(ex+10,47),(ex+9,54),(ex+1,54)], fill=INK)
    d.rectangle([ex+2,49,ex+8,52], fill=GLOW[1]); d.rectangle([ex+4,49,ex+6,51], fill=GLOW[2])
    d.line([(ex+2,52),(ex+8,52)], fill=GLOW[0])
    d.line([(ex,56),(ex+4,58),(ex+10,56)], fill=BARK[0])
d.polygon([(61,48),(67,48),(70,64),(64,70),(58,64)], fill=BARK[3], outline=INK)
d.line([(62,49),(60,64)], fill=BARK[4], width=2); d.line([(68,57),(69,64),(64,68)], fill=BARK[1])
d.polygon([(52,70),(64,73),(76,70),(72,78),(56,78)], fill=INK)
# the beard and brows of moss: one mass under the mouth, combed into hanging locks
def lock(x, y, tip, width):
    d.polygon([(x-width, y), (x+width, y), tip], fill=MOSS[1], outline=INK)
    d.line([(x-width+2, y+1), (tip[0]-1, tip[1]-4)], fill=MOSS[2])
    d.line([(x+width-2, y+1), (tip[0]+1, tip[1]-4)], fill=MOSS[0])
for x, tip in [(46,(38,88)),(82,(90,88)),(52,(46,97)),(76,(82,97)),(59,(55,90)),(69,(73,90))]: lock(x, 72, tip, 5)
lock(64, 76, (64,86), 5)
for sign in (-1, 1):  # moustache and eyebrows
    d.polygon([(64+sign*2,66),(64+sign*14,68),(64+sign*24,82),(64+sign*12,74),(64+sign*3,72)], fill=MOSS[2], outline=INK)
    d.line([(64+sign*4,68),(64+sign*13,70),(64+sign*20,78)], fill=MOSS[3])
    d.polygon([(64+sign*5,45),(64+sign*15,41),(64+sign*24,44),(64+sign*27,58),(64+sign*20,48),(64+sign*14,46)], fill=MOSS[2], outline=INK)
    d.line([(64+sign*7,44),(64+sign*15,43),(64+sign*22,45)], fill=MOSS[3])

# leaf tufts on the shoulders and elbows, over the arms
for cx, cy, r in [(26,46,9),(102,46,9),(14,56,7),(114,56,7),(40,32,9),(88,32,9),(54,24,8),(74,24,8),(64,22,7)]: clump(cx, cy, r)
# hanging vines, moss patches, shelf mushrooms
for x, y, n in [(14,62,22),(30,52,20),(98,52,24),(114,62,18)]:
    for i in range(n):
        d.point((x + (i//4) % 2, y+i), fill=LEAF[2])
        if i % 4 == 2: d.line([(x-1, y+i), (x-2, y+i+1)], fill=LEAF[3])
for x, y in [(42,84),(80,90),(46,60),(8,80),(116,78),(30,110),(96,112),(82,62)]:
    d.line([(x,y),(x+5,y)], fill=LEAF[2]); d.line([(x+1,y-1),(x+3,y-1)], fill=LEAF[3]); d.line([(x+1,y+1),(x+4,y+1)], fill=LEAF[0])
for x, y, w in [(36,76,9),(38,83,6),(86,74,8)]:
    d.chord([x,y-4,x+w,y+4], 180, 360, fill=(214,150,76,255), outline=INK); d.line([(x+2,y-3),(x+w-3,y-3)], fill=(250,214,140,255))
# drifting motes
for x, y in [(4,26),(124,26),(8,40),(121,108),(34,66),(96,70)]:
    d.point((x,y), fill=GLOW[2])
    for dx, dy in ((1,0),(-1,0),(0,1),(0,-1)): d.point((x+dx,y+dy), fill=GLOW[1])
out.save(ART / 'enemy_elder_treant.png')
