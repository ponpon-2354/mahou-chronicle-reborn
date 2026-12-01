#!/usr/bin/env python3
"""Slice 3.24: party battle back sprites (64x64) in the new proportions, head 12 / torso 6 / legs 6.

Redraws the field back frame (art-trial out/trial25c, row "up") at battle size. All three leads use
the very same picture (the hood hides the hair). The art-trial project is only read: its canvas,
staff knob, grip and palette come from src/battle_backs.py and src/chars25.py.

Figure rows (outline included): head 7-34 (28), torso 35-48 (14), legs 49-62 (14), outline 63.
Usage: python3 -B tools/gen_battle_backs.py [path/to/mahou-art-trial]
"""
import os, sys
from pathlib import Path
trial = Path(sys.argv[1] if len(sys.argv) > 1 else Path.home() / 'workspace' / 'mahou-art-trial').resolve()
out = Path(__file__).resolve().parents[1] / 'godot' / 'assets' / 'sprites' / 'sfc'
sys.path.insert(0, str(trial / 'src'))
os.chdir(trial)
import battle_backs as bb
from chars import BASE
from chars25 import TROUSERS

for key, colour in (('P', TROUSERS['P']), ('p', TROUSERS['p']), ('g', BASE['g'])):
    bb.P[key] = colour
    bb.KEY.append(key)
mask = bb.mask


def staff(c, x=54, top=17, butt=62):
    """Long upright staff beside the body: knob at head height, gold ferrule on the ground."""
    bb.upright_staff(c, x, top, butt)
    c.px('g', (x - 1, butt - 2), (x, butt - 2), (x + 1, butt - 2), (x - 1, butt - 1), (x, butt - 1), (x, butt))


def legs(c):
    for left, right, toe in ((22, 29, -1), (35, 42, 1)):
        c.layer(mask([(left + 1, 47), (right - 1, 47), (right - 1, 56), (left + 1, 56)]), 'P',
                [([(right - 3, 47), (right, 47), (right, 57), (right - 3, 57)], 'p')])
        a, b = (left - 1, right) if toe < 0 else (left, right + 1)
        c.layer(mask([(a + 1, 56), (b - 1, 56), (b, 58), (b, 62), (a, 62), (a, 58)]), 'k',
                [([(a, 61), (b, 61), (b, 62), (a, 62)], 'K')])
        c.layer(mask([(a + 1, 57), (a + 3, 57), (a + 3, 58), (a + 1, 58)]), 'W', line=None)
        c.px('V', (a + 4, 57), (a + 4, 58))


def torso(c):
    c.layer(mask([(23, 33), (40, 33), (43, 37), (42, 44), (44, 50), (38, 51), (31, 50), (25, 51), (19, 50), (21, 44), (20, 37)]), 'R',
            [([(23, 34), (27, 34), (26, 44), (24, 50), (19, 50), (21, 44), (20, 37)], 'F'),
             ([(38, 34), (43, 37), (42, 44), (44, 51), (39, 51), (38, 44)], 'r'),
             ([(19, 49), (44, 49), (44, 51), (19, 51)], 'r')])
    c.path('r', [(28, 38), (28, 43)])
    c.path('r', [(35, 38), (35, 43)])
    # belt: the bottom of the torso
    c.path('O', [(20, 45), (43, 45)])
    c.path('k', [(20, 46), (43, 46)])
    c.path('k', [(20, 47), (43, 47)])
    c.path('O', [(20, 48), (43, 48)])


def arms(c):
    # right arm: out from the shoulder to the grip on the staff, at chest height
    c.layer(mask([(40, 35), (45, 36), (48, 39), (52, 39), (52, 44), (47, 44), (43, 43), (40, 40)]), 'R',
            [([(40, 35), (45, 36), (48, 39), (52, 39), (52, 40), (47, 40), (43, 37), (40, 37)], 'F'),
             ([(43, 43), (47, 43), (52, 42), (52, 45), (47, 44)], 'r')])
    # left arm: down along the side
    c.layer(mask([(23, 35), (19, 36), (16, 40), (15, 46), (20, 46), (21, 42), (24, 39)]), 'F',
            [([(23, 35), (19, 36), (16, 40), (15, 45), (17, 45), (18, 40)], 'B'),
             ([(18, 46), (20, 41), (24, 38), (22, 43), (20, 47)], 'R')])


def hood(c):
    """The head: half of the whole figure, 33px wide like the 14x12 field head. No hair shows."""
    c.layer(mask([(25, 8), (38, 8), (43, 10), (46, 14), (47, 19), (47, 29), (45, 32), (40, 34), (23, 34),
                  (18, 32), (16, 29), (16, 19), (17, 14), (20, 10)]), 'F',
            [([(36, 8), (43, 10), (46, 14), (47, 19), (47, 29), (45, 32), (40, 34), (30, 34), (35, 28), (37, 18)], 'R'),
             ([(45, 16), (47, 19), (47, 29), (45, 32), (40, 34), (43, 28), (45, 22)], 'r'),
             ([(26, 10), (32, 10), (26, 12), (21, 16), (19, 23), (18, 22), (19, 15)], 'B'),
             ([(16, 30), (23, 32), (40, 32), (47, 30), (47, 35), (16, 35)], 'r')])
    c.path('r', [(30, 17), (30, 33)])
    c.path('B', [(29, 18), (29, 30)])
    c.path('r', [(39, 28), (39, 33)])


def back():
    c = bb.Cv()
    staff(c)
    legs(c)
    torso(c)
    arms(c)
    hood(c)
    c.grid(51, 38, bb.GRIP)
    c.grid(14, 46, bb.HAND_DOWN)
    return c.image()


if __name__ == '__main__':
    image = back()
    box = image.getbbox()
    assert box[1] == 7 and box[3] == 64, box
    for name in ('hero', 'companion_m', 'companion_f'):
        image.save(out / f'{name}_battle_back.png')
    print('wrote 3 identical battle backs, bbox', box)
