#!/usr/bin/env python3
"""Slice 3.58c: Luke (1st year boy), 24x36 walk sheet and front picture.

Same parts and technique as the other students: the generator of the art-trial project (src/dq7_cast.py, only
read). Luke = the swept hair of boy B, dark green hair and amber eyes, the student robe, the same staff.
Usage: python3 -B tools/gen_luke.py [path/to/mahou-art-trial]
"""
import sys
from pathlib import Path
trial = Path(sys.argv[1] if len(sys.argv) > 1 else Path.home() / 'workspace' / 'mahou-art-trial').resolve()
sys.path.insert(0, str(trial / 'src'))
import dq7_cast as K
from PIL import Image
D = K.D
K.CAST['luke'] = ('ルーク', 'npc_student_luke', {**D.STUDENT, **D.ramp('qQ', 'a86a14 f4c850'),
                                             **D.ramp('1234', '0e2a24 1c4a3c 2e7258 5ca884')}, 'student')
K.HF['luke'], K.HL['luke'] = K.HF['boyB'], K.HL['boyB']
out = Path(__file__).resolve().parents[1] / 'godot' / 'assets' / 'sprites' / 'sfc'
sheet = Image.fromarray(K.sheet("luke").a)
sheet.save(out / 'npc_student_luke_walk_sfc.png')
sheet.crop((D.W, 0, D.W * 2, D.H)).save(out / 'npc_student_luke_sfc.png')
