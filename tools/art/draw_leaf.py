"""Draw the SFC-style pixel leaves for the treant's Leaf Dance (slice 4.42).
Usage: python3 tools/art/draw_leaf.py   -> godot/assets/battle_sfc/fx/leaf_{a,b}.png + docs/leaf-preview.png
"""
import math, os
from PIL import Image

W, H = 30, 16
ROOT = os.path.join(os.path.dirname(__file__), "..", "..")

PALETTES = {
    # outline, shadow, body, light, highlight, vein, stem
    "a": [(22, 58, 30), (40, 104, 44), (62, 146, 56), (104, 186, 72), (156, 216, 98), (214, 232, 160), (92, 66, 34)],
    "b": [(44, 78, 26), (88, 136, 40), (128, 176, 52), (170, 208, 74), (212, 232, 118), (244, 244, 190), (110, 80, 38)],
}

X0, X1 = 5, 29          # blade from base (x0) to tip (x1)

def centre(x):          # the blade arcs gently: midrib rises toward the tip
    t = (x - X0) / (X1 - X0)
    return 9.0 - 3.2 * t * t

def half(x, upper):     # asymmetric widths: upper side fuller, lower side slimmer; tip drawn thin and long
    t = (x - X0) / (X1 - X0)
    # lanceolate: rounded shoulder near the base, long straight taper to a needle tip
    shape = math.sin(math.pi * 0.5 * min(1.0, t / 0.36)) ** 1.6 if t < 0.36 else (1.0 - t) / 0.64
    return (6.0 if upper else 4.6) * shape

def draw(pal):
    OUT, SHD, BODY, LIT, HI, VEIN, STEM = pal
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    px = img.load()
    inside = set()
    for x in range(X0, X1 + 1):
        c = centre(x)
        top, bot = c - half(x, True), c + half(x, False)
        for y in range(H):
            if top - 0.5 <= y <= bot + 0.5:
                inside.add((x, y))
    inside.add((X1, round(centre(X1))))           # needle-sharp tip pixel
    # fill: light upper face, body, shadow under the lower edge
    for (x, y) in inside:
        c = centre(x)
        if y < c - 0.5:
            col = LIT
            if c - half(x, True) + 0.5 <= y <= c - half(x, True) + 1.5 and X0 + 3 <= x <= X1 - 6:
                col = HI
        else:
            col = BODY
            if y > c + half(x, False) * 0.55:
                col = SHD
        px[x, y] = col + (255,)
    # outline: any blade pixel touching transparency
    for (x, y) in list(inside):
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            if (x + dx, y + dy) not in inside:
                px[x, y] = OUT + (255,)
                break
    # midrib from stem to near the tip
    for x in range(X0, X1 - 1):
        y = round(centre(x))
        if (x, y) in inside and px[x, y][:3] != OUT:
            px[x, y] = VEIN + (255,)
    # side veins: short diagonals swept toward the tip, alternating up/down
    for i, x in enumerate(range(X0 + 3, X1 - 6, 4)):
        y = round(centre(x))
        for up in (True, False):
            for k in (1, 2, 3):
                p = (x + k + (1 if not up else 0), y - k if up else y + k)
                if p in inside and px[p][:3] != OUT:
                    px[p] = (BODY if up else LIT) + (255,)
    # stem: short stalk out of the base, two pixels thick at the joint
    sy = round(centre(X0))
    for x in range(0, X0 + 1):
        y = sy + (1 if x < 2 else 0)
        px[x, y] = STEM + (255,)
    px[X0, sy] = OUT + (255,)
    px[X0 - 1, sy + 1] = OUT + (255,)
    return img

def main():
    out_dir = os.path.join(ROOT, "godot", "assets", "battle_sfc", "fx")
    os.makedirs(out_dir, exist_ok=True)
    imgs = {}
    for k, pal in PALETTES.items():
        imgs[k] = draw(pal)
        imgs[k].save(os.path.join(out_dir, "leaf_%s.png" % k))
    S = 8
    prev = Image.new("RGBA", (W * S * 2 + S * 6, H * S + S * 4), (40, 36, 52, 255))
    for i, k in enumerate("ab"):
        prev.alpha_composite(imgs[k].resize((W * S, H * S), Image.NEAREST), (S * 2 + i * (W * S + S * 2), S * 2))
    prev.save(os.path.join(ROOT, "docs", "leaf-preview.png"))
    for k, im in imgs.items():
        cols = {p for p in im.getdata() if p[3]}
        print(k, im.size, len(cols), "colours")

main()
