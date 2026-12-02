#!/usr/bin/env python3
"""Slice 3.33: builds the per-spell elective lessons from the drafts in ~/workspace/mahou-story-design/lesson-drafts/.
Writes text keys lesson.<draft>.<n> into godot/data/text/ja.json and a "lessons" table (spell id -> commands) into
each godot/data/events/elective_<field>.json. Re-running replaces the earlier output. The draft wording is kept; only
the length (a say is two lines of the talk window at most) and the stage directions (-> fx + a narrator line) change."""
import json, re, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DRAFTS = Path.home() / 'workspace/mahou-story-design/lesson-drafts'
EV = ROOT / 'godot/data/events'
TEXT = ROOT / 'godot/data/text/ja.json'
MAXC = 34  # characters of one say, after the speaker

# draft -> (spell id, field, targets of the hero's cast, effect parts, power, teacher demo effect, mid-lesson target)
# effect parts are "effect" or "effect:look" joined with "+" (see SpellFx / FieldMap.play_fx)
SPELLS = {
 'fire': ('spell.fire_1', 'element', 'doll', 'fireball+burst:fire', 1.5, 'doll_s1'),
 'aqua': ('spell.aqua', 'element', 'doll', 'waterball+burst:aqua', 1.5, 'doll_s1'),
 'ice': ('spell.ice_needle', 'element', 'doll', 'iceball+burst:ice', 1.5, 'doll_s1'),
 'wind': ('spell.wind_bird', 'element', 'doll', 'windblade+burst:wind', 1.4, 'doll_s1'),
 'thunder': ('spell.thunder', 'element', 'doll+doll_s1+doll_s2', 'thunder:thunder', 1.3, None),
 'heal_circle': ('spell.heal_circle', 'healing', 's1+s2+s3', 'ring:heal_circle', 1.2, None),
 'shield': ('spell.shield', 'barrier', 's1', 'aura:spell.shield+shape:spell.shield', 1.4, None),
 'multi_shield': ('spell.protect', 'barrier', 'hero+s1+s2', 'aura:spell.protect+shape:spell.protect', 1.2, None),
 'boost': ('spell.boost', 'craft', 's1', 'aura:spell.boost+shape:spell.boost', 1.4, None),
 'multi_boost': ('spell.multi_boost', 'craft', 'hero+s1+s2', 'aura:spell.multi_boost+shape:spell.multi_boost', 1.2, None),
 'haste': ('spell.foresight', 'stars', 'hero+s1+s2', 'aura:spell.foresight+shape:spell.foresight', 1.2, None),
 'haze': ('spell.mirage', 'illusion', 'doll', 'aura:spell.mirage+shape:spell.mirage', -1.5, None),
 'slow': ('spell.slow', 'illusion', 'doll', 'aura:spell.slow+shape:spell.slow', -1.5, None),
 'down': ('spell.power_down', 'illusion', 'doll', 'aura:spell.power_down+shape:spell.power_down', -1.5, None),
 'weaken': ('spell.soften', 'alchemy', 'doll', 'aura:spell.soften+shape:spell.soften', -1.5, None),
 'resist_down': ('spell.armor_break', 'alchemy', 'doll', 'aura:spell.armor_break+shape:spell.armor_break', -1.5, None),
 'mana_share': ('spell.mana_share', 'potion', 's1', 'mana', 1.4, None)}
TEACHER = {'element': 'イリス先生', 'healing': 'ポーラ先生', 'barrier': 'ダリア先生', 'alchemy': 'フェリクス先生',
           'potion': 'ハンナ先生', 'stars': 'ノルン先生', 'illusion': 'エミール先生', 'craft': 'ガンツ先生'}
DOLLS = [{"id": "doll", "art": "実技の的 人形", "cell": [3, 5]}, {"id": "doll_s1", "art": "実技の的 人形", "cell": [5, 5]}]

def chunks(text):
    parts = re.findall(r'[^。！？]+[。！？]?[」』）]?', text)
    out, cur = [], ''
    for p in parts:
        if cur and len(cur) + len(p) > MAXC: out.append(cur); cur = ''
        while len(p) > MAXC + 8:  # a long sentence: break at a comma
            cut = max(p.rfind('、', 0, MAXC + 4), p.rfind('，', 0, MAXC + 4))
            if cut < 8: break
            out.append(cur + p[:cut + 1]); cur = ''; p = p[cut + 1:]
        cur += p
    if cur: out.append(cur)
    return out

def parse(name):
    body = (DRAFTS / f'spell-{name}.md').read_text(encoding='utf-8').split('台詞', 1)[1].split('演出メモ')[0]
    items = []
    for line in body.strip().splitlines():
        line = line.strip()
        if not line: continue
        if line.startswith('（'): items.append(('direction', '', line.strip('（）')))
        elif '：' in line:
            who, said = line.split('：', 1); items.append(('say', who, said))
    return items

def main():
    text = json.loads(TEXT.read_text(encoding='utf-8'))
    keys = {}
    by_field = {}
    for name, (spell, field, targets, parts, power, demo) in SPELLS.items():
        teacher = TEACHER[field]
        ops = []
        n = [0]
        def say(speaker, line):
            n[0] += 1; key = f'elesson.{name}.{n[0]}'; keys[key] = line
            ops.append({"op": "say", "speaker": speaker, "text_key": key})
        first_stage = json.loads((EV / f'elective_{field}.json').read_text(encoding='utf-8'))[0]['lesson'][0]
        stage = json.loads(json.dumps(first_stage))
        if field in ('illusion', 'alchemy') or name in ('shield', 'multi_shield'): stage['props'] = [dict(d) for d in DOLLS]
        if name == 'thunder': stage['props'] = DOLLS + [{"id": "doll_s2", "art": "実技の的 人形", "cell": [7, 5]}]
        ops.append(stage)
        target = 'doll' if field in ('element', 'illusion', 'alchemy') or name in ('shield', 'multi_shield') else {'healing': 'seedling', 'craft': 'rack', 'potion': 'flask_a', 'stars': 'basket'}[field]
        items = parse(name)
        seen_other = False; said = 0
        for kind, who, line in items:
            if kind == 'direction':
                ops.append({"op": "fx", "kind": parts, "from": "hero" if name != 'heal_circle' else 's1', "to": targets, "power": power})
                for c in chunks(line): say("", c)
                continue
            speaker = '{m0}' if who == 'アリス' else ('生徒' if who == '別の生徒' else who)
            if who == '別の生徒' and not seen_other:
                seen_other = True
                ops.append({"op": "fx", "kind": "smoke", "from": "s1", "to": "", "power": 0.8})
            for c in chunks(line): say(speaker, c)
            said += 1
            if demo and said == 2:  # the teacher's own sample, lighter than the hero's
                ops.append({"op": "fx", "kind": parts.split('+')[0] + '+' + parts.split('+')[1], "from": "teacher", "to": demo, "power": 1.0})
        ops += [{"op": "elective_learn"}, {"op": "say", "speaker": "", "text_key": "elective.learned"}, {"op": "say", "speaker": "", "text_key": "elective.spell"},
                {"op": "autosave"}, {"op": "say", "speaker": "", "text_key": "elective.count"}, {"op": "elective_notice"}]
        by_field.setdefault(field, {})[spell] = ops
    for key in [k for k in text if k.startswith('elesson.')]: del text[key]
    # append the new keys as text so the hand layout of ja.json stays
    raw = TEXT.read_text(encoding='utf-8')
    raw = re.sub(r'\n  "elesson\.[^\n]*', '', raw)  # earlier output
    raw = re.sub(r',(\s*)\}\s*$', r'\1}', raw.rstrip()) if False else raw
    body = raw.rstrip()
    assert body.endswith('}')
    body = body[:-1].rstrip().rstrip(',')
    add = ',\n'.join(f'  {json.dumps(k, ensure_ascii=False)}: {json.dumps(v, ensure_ascii=False)}' for k, v in keys.items())
    TEXT.write_text(body + ',\n' + add + '\n}\n', encoding='utf-8')
    for field, table in by_field.items():
        path = EV / f'elective_{field}.json'
        data = json.loads(path.read_text(encoding='utf-8'))
        head = data[0]
        head['lessons'] = table
        lines = ['[', '  {"op": "elective_choice", "field": %s, "lesson": [' % json.dumps(field)]
        lines += ['    ' + json.dumps(o, ensure_ascii=False) + (',' if i < len(head['lesson']) - 1 else '') for i, o in enumerate(head['lesson'])]
        lines.append('  ], "lessons": {')
        items = list(table.items())
        for si, (spell, ops) in enumerate(items):
            lines.append('    %s: [' % json.dumps(spell))
            lines += ['      ' + json.dumps(o, ensure_ascii=False) + (',' if i < len(ops) - 1 else '') for i, o in enumerate(ops)]
            lines.append('    ]' + (',' if si < len(items) - 1 else ''))
        lines.append('  }}')
        lines.append(']')
        path.write_text('\n'.join(lines) + '\n', encoding='utf-8')
    print(len(keys), 'text keys,', sum(len(t) for t in by_field.values()), 'lessons')

main()
