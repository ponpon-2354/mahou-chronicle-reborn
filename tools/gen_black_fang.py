#!/usr/bin/env python3
"""Slice 3.41: the black-fanged great wolf (128x108), built on the forest wolf: smoothed to 2x, darkened,
then given a spiked mane, horns, red eyes, long fangs, claws, glowing scars and a dark aura."""
from pathlib import Path
from PIL import Image, ImageDraw

ART = Path(__file__).resolve().parents[1] / 'godot' / 'assets' / 'battle_sfc' / 'enemies'
INK = (12, 8, 18, 255)

def scale2x(im):  # EPX: doubles pixel art without the blocky steps
    w, h = im.size
    src = im.load()
    out = Image.new('RGBA', (w * 2, h * 2))
    dst = out.load()
    get = lambda x, y: src[min(max(x, 0), w - 1), min(max(y, 0), h - 1)]
    for y in range(h):
        for x in range(w):
            p, a, b, c, d = get(x, y), get(x, y - 1), get(x + 1, y), get(x - 1, y), get(x, y + 1)
            dst[2*x, 2*y] = a if c == a and c != d and a != b else p
            dst[2*x+1, 2*y] = b if a == b and a != c and b != d else p
            dst[2*x, 2*y+1] = c if d == c and d != b and c != a else p
            dst[2*x+1, 2*y+1] = d if b == d and b != a and d != c else p
    return out

# the forest wolf's colours -> the great wolf's
SWAP = {(20,16,28): INK[:3], (69,63,78): (40,30,52), (103,96,106): (62,46,74), (141,133,132): (96,74,108),
    (42,38,52): (26,18,36), (185,175,160): (150,132,150), (236,226,200): (228,214,200), (94,20,32): (110,8,20),
    (138,58,72): (150,22,36), (138,84,16): (140,10,10), (242,184,32): (255,48,24), (255,242,160): (255,190,120)}

wolf = scale2x(Image.open(ART / 'enemy_forest_wolf.png').convert('RGBA'))  # 112x96
px = wolf.load()
for y in range(wolf.height):
    for x in range(wolf.width):
        r, g, b, a = px[x, y]
        if a: px[x, y] = SWAP.get((r, g, b), (r, g, b)) + (a,)

W, H, OX, OY = 128, 108, 8, 12
out = Image.new('RGBA', (W, H))
d = ImageDraw.Draw(out)
def spike(points, fill, light=None):
    d.polygon(points, fill=fill, outline=INK)
    if light: d.line([points[0], points[1]], fill=light)
# the mane behind the head and shoulders, and a heavier tail
for base_a, tip, base_b in [((20,52),(2,30),(34,42)), ((26,42),(12,14),(42,32)), ((38,34),(32,2),(52,28)),
        ((52,28),(56,6),(64,26)), ((76,28),(94,2),(88,32)), ((86,36),(112,16),(96,46)), ((96,50),(126,36),(102,64)),
        ((14,62),(0,52),(24,48)), ((104,62),(127,58),(106,78))]:
    spike([base_a, tip, base_b], (34, 22, 46, 255), (120, 40, 70, 255))
out.alpha_composite(wolf, (OX, OY))
d = ImageDraw.Draw(out)
# horns
spike([(42,32),(24,16),(22,2),(32,14),(50,28)], (150,128,120,255), (236,220,200,255))
spike([(86,32),(104,16),(106,2),(96,14),(78,28)], (150,128,120,255), (236,220,200,255))
# a third eye and brows
d.polygon([(64,36),(68,42),(64,48),(60,42)], fill=(255,48,24,255), outline=INK)
d.point((63,40), fill=(255,230,180,255)); d.point((64,40), fill=(255,230,180,255))
d.line([(40,46),(56,52)], fill=INK, width=2); d.line([(88,46),(72,52)], fill=INK, width=2)
# long fangs over the jaw
for x, y, length in [(54,74,14), (74,74,14), (59,75,7), (69,75,7)]:
    d.polygon([(x-2,y),(x+2,y),(x,y+length)], fill=(240,232,214,255), outline=INK)
# claws
for paw in (18, 29, 40, 78, 89, 100):
    d.polygon([(paw,101),(paw+6,101),(paw+2,107)], fill=(222,206,190,255), outline=INK)
# glowing scars on the shoulders
for a, b in [((24,70),(34,86)), ((30,66),(40,80)), ((36,64),(44,74)), ((104,70),(94,88)), ((98,66),(90,80))]:
    d.line([a, b], fill=(120,10,24,255), width=3); d.line([a, b], fill=(255,82,40,255), width=1)
# aura: two dithered rings around the whole body
for colour, step in (((150,30,90,255), 1), ((92,24,110,255), 2)):
    src = out.copy().load(); px = out.load()
    for y in range(H):
        for x in range(W):
            if src[x, y][3]: continue
            near = any(0 <= x+i < W and 0 <= y+j < H and src[x+i, y+j][3] for i, j in ((1,0),(-1,0),(0,1),(0,-1)))
            if near and (step == 1 or (x + y) % 2 == 0): px[x, y] = colour
out.save(ART / 'enemy_black_fang.png')
big = Image.new('RGBA', (W*5, H*5), (90,110,90,255))
big.alpha_composite(out.resize((W*5, H*5), 0))
big.save('/tmp/s341/fang.png')
