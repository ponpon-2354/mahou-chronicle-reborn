#!/usr/bin/env python3
"""Slice 3.24: copy the approved new-proportion character art into the game, byte for byte.

Sources (only read): art-trial out/trial25c (3 leads) and out/cast12 (10 cast members).
The right row of each sheet is used as drawn: it is not a mirror of the left row (the staff stays
in the right hand). Replaces tools/gen_teacher_sprites.py (slice 3.17, old proportions).
Usage: python3 -B tools/install_chara_sprites.py [path/to/mahou-art-trial]
"""
import shutil, sys
from pathlib import Path
trial = Path(sys.argv[1] if len(sys.argv) > 1 else Path.home() / 'workspace' / 'mahou-art-trial').resolve()
out = Path(__file__).resolve().parents[1] / 'godot' / 'assets' / 'sprites' / 'sfc'
LEADS = ['hero', 'companion_m', 'companion_f']
CAST = ['headmaster', 'elena', 'teacher_mira', 'teacher_m', 'teacher_f',
        'student_m', 'student_m2', 'student_f', 'student_f2', 'shopkeeper']
PAIRS = [(f'trial25c/{n}_{k}.png', f'{n}_{k}_sfc.png') for n in LEADS for k in ('walk', 'front')]
PAIRS += [(f'cast12/npc_{n}{k}.png', f'npc_{n}{k}_sfc.png') for n in CAST for k in ('_walk', '')]
for source, name in PAIRS:
    shutil.copyfile(trial / 'out' / source, out / name)
print('installed', len(PAIRS), 'files')
