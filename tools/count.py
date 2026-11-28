#!/usr/bin/env python3
"""Count non-draft records by category."""
import json
from pathlib import Path
DATA=Path(__file__).resolve().parents[1]/'godot'/'data'
for cat in ('enemies','spells','quests','items'):
    total=0
    for p in sorted((DATA/cat).glob('**/*.json')):
        try: rows=json.loads(p.read_text(encoding='utf-8'))
        except Exception as e: print(f'{cat}: unable to read {p.name}: {e}'); continue
        if isinstance(rows,list): total+=sum(1 for row in rows if isinstance(row,dict) and row.get('draft') is not True)
    print(f'{cat}: {total}')
