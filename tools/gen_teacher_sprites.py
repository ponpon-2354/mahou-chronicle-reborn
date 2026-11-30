#!/usr/bin/env python3
"""Slice 3.17: walk sheets for the two generic teachers (male / female, with staff).

Cuts frames from the art-trial generator (cast.sprite) in the same layout as the other NPC walk
sheets (rows down/left/right/up, right = mirrored left). The art-trial project is only read.
Usage: python3 -B tools/gen_teacher_sprites.py [path/to/mahou-art-trial]
"""
import os, sys
from pathlib import Path
trial = Path(sys.argv[1] if len(sys.argv) > 1 else Path.home() / 'workspace' / 'mahou-art-trial').resolve()
out = Path(__file__).resolve().parents[1] / 'godot' / 'assets' / 'sprites' / 'sfc'
sys.path.insert(0, str(trial / 'src'))
os.chdir(trial)
from PIL import Image
import cast
ROWS = [('f', False), ('l', False), ('l', True), ('b', False)]
BOX = (4, 8, 20, 32)
for kind, who in (('teacher_m', 'teacherM'), ('teacher_f', 'teacherF')):
    sheet = Image.new('RGBA', (48, 96))
    for row, (d, flip) in enumerate(ROWS):
        for f in range(3):
            cell = Image.fromarray(cast.sprite(who, d, f).a).crop(BOX)
            if flip: cell = cell.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
            sheet.paste(cell, (f * 16, row * 24))
    # The standing front frame must equal the approved single-frame art.
    approved = Image.open(trial / 'out' / 'game_sheets' / f'npc_{kind}.png').convert('RGBA')
    assert sheet.crop((16, 0, 32, 24)).tobytes() == approved.tobytes(), kind
    sheet.save(out / f'npc_{kind}_walk_sfc.png')
    approved.save(out / f'npc_{kind}_sfc.png')
    print('wrote', kind)
