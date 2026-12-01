#!/usr/bin/env python3
"""Slice 3.31 / 3.32: install the approved 24x36 character art (headmaster 30x42) into the game.

Sources (only read): art-trial out/dq7arm (slice 3.32: all 13 sheets regenerated with the arm swing;
3.31 used out/dq7trial for the 3 leads and Elena and out/dq7cast for the 9 others: set FOLDER_* to go back).
Walk sheets and front pictures are copied byte for byte. The battle backs are cut from the leads'
sheets (back row, standing column); nothing is redrawn. The right row of each sheet is used as
drawn: it is not a mirror of the left row (the staff stays in the right hand).
Replaces tools/gen_battle_backs.py (slice 3.24, old proportions).
Usage: python3 -B tools/install_chara_sprites.py [path/to/mahou-art-trial]
"""
import shutil, sys
from pathlib import Path
from PIL import Image
trial = Path(sys.argv[1] if len(sys.argv) > 1 else Path.home() / 'workspace' / 'mahou-art-trial').resolve()
out = Path(__file__).resolve().parents[1] / 'godot' / 'assets' / 'sprites' / 'sfc'
LEADS = ['hero', 'companion_m', 'companion_f']
CAST = ['headmaster', 'teacher_mira', 'teacher_m', 'teacher_f',
        'student_m', 'student_m2', 'student_f', 'student_f2', 'shopkeeper']
SOURCES = {n: ('dq7arm', n) for n in LEADS + ['npc_elena']}
SOURCES.update({f'npc_{n}': ('dq7arm', f'npc_{n}') for n in CAST})
count = 0
for name, (folder, source) in SOURCES.items():
    src = trial / 'out' / folder
    shutil.copyfile(src / f'{source}_walk.png', out / f'{name}_walk_sfc.png')
    # NPCs: npc_x_sfc.png is the still front picture. Leads: _front_sfc and _battle_sfc.
    for target in ([f'{name}_front_sfc.png', f'{name}_battle_sfc.png'] if name in LEADS else [f'{name}_sfc.png']):
        shutil.copyfile(src / f'{source}_front.png', out / target)
        count += 1
    count += 1
for name in LEADS:
    sheet = Image.open(trial / 'out' / 'dq7arm' / f'{name}_walk.png').convert('RGBA')
    w, h = sheet.width // 3, sheet.height // 4
    sheet.crop((w, 3 * h, 2 * w, 4 * h)).save(out / f'{name}_battle_back.png')
    count += 1
print('installed', count, 'files')
