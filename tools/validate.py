#!/usr/bin/env python3
"""Validate project data using only the Python standard library."""
import json, re, sys
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]; DATA=ROOT/'godot'/'data'
ERRORS=[]; WARNINGS=[]; used_flags=set(); ids={k:{} for k in ('enemy','spell','quest','item')}
def err(where,msg): ERRORS.append(f'ERROR {where}: {msg}')
def warn(where,msg): WARNINGS.append(f'WARNING {where}: {msg}')
def load(path):
    try: return json.loads(path.read_text(encoding='utf-8'))
    except Exception as e: err(path.relative_to(ROOT),f'JSON parse error: {e}'); return None
def matches(v,s):
    if 'enum' in s and v not in s['enum']: return False
    t=s.get('type')
    if isinstance(t,list): return any(matches(v,dict(s,type=x)) for x in t)
    if t=='object':
        if not isinstance(v,dict): return False
        if any(k not in v for k in s.get('required',[])): return False
        if s.get('additionalProperties') is False and any(k not in s.get('properties',{}) for k in v): return False
        return all(matches(v[k],sub) for k,sub in s.get('properties',{}).items() if k in v) and all(matches(x,s['additionalProperties']) for k,x in v.items() if k not in s.get('properties',{}) and isinstance(s.get('additionalProperties'),dict))
    if t=='array': return isinstance(v,list) and (not s.get('uniqueItems') or len(set(map(json.dumps,v)))==len(v)) and all(matches(x,s['items']) for x in v)
    if t=='string': return isinstance(v,str) and len(v)>=s.get('minLength',0) and (not s.get('pattern') or re.fullmatch(s['pattern'],v) is not None)
    if t=='boolean': return isinstance(v,bool)
    if t=='number': return isinstance(v,(int,float)) and not isinstance(v,bool) and v>=s.get('minimum',float('-inf'))
    return True
for cat in ids:
    schema=load(DATA/'_schema'/f'{cat}.schema.json')
    if not schema: continue
    folder={'enemy':'enemies','spell':'spells','quest':'quests','item':'items'}[cat]
    for path in sorted((DATA/folder).glob('**/*.json')):
        records=load(path)
        if not isinstance(records,list): err(path.relative_to(ROOT),'expected an array of records'); continue
        for i,rec in enumerate(records):
            loc=f'{path.relative_to(ROOT)}[{i}]'
            if not matches(rec,schema): err(loc,'does not match schema (required keys, types, ranges, or values)')
            if isinstance(rec,dict):
                ident=rec.get('id')
                if isinstance(ident,str):
                    if ident in ids[cat]: err(loc,f'duplicate id {ident} (also {ids[cat][ident]})')
                    else: ids[cat][ident]=loc
                if cat=='quest':
                    def seek(v):
                        if isinstance(v,dict):
                            for k,x in v.items():
                                if k in ('flag','flag_id') and isinstance(x,str): used_flags.add(x)
                                if k=='flags' and isinstance(x,list): used_flags.update(y for y in x if isinstance(y,str))
                                seek(x)
                        elif isinstance(v,list):
                            for x in v: seek(x)
                    seek(rec.get('requirements',{}))
flagsdoc=load(DATA/'flags.json')
registered=set(flagsdoc.get('flags',[])) if isinstance(flagsdoc,dict) and isinstance(flagsdoc.get('flags'),list) else set()
if not isinstance(flagsdoc,dict) or not matches(flagsdoc,load(DATA/'_schema/flags.schema.json')): err('data/flags.json','does not match flags schema')
text=load(DATA/'text'/'ja.json') or {}
for key in text:
    if key.startswith('resolved.') and key[len('resolved.'):] not in text: err('data/text/ja.json', f'{key} replaces no line')
def scan_event(v,where):
    if isinstance(v,dict):
        if v.get('op')=='flag': used_flags.add(v.get('id'))
        if v.get('op') in ('say','caption') and v.get('text_key') not in text: err(where,f"unknown text_key {v.get('text_key')}")
        for x in v.values(): scan_event(x,where)
    elif isinstance(v,list):
        for x in v: scan_event(x,where)
for path in sorted((DATA/'events').glob('*.json')): scan_event(load(path),path.relative_to(ROOT))
# Slice 3.28: the elective spells and their flags are a table in electives.gd (the flags are set in code).
ELECTIVES = ROOT/'godot'/'scripts'/'core'/'electives.gd'
for spell, flag, first in re.findall(r'"(spell\.\w+)": \["\w+", "([\w.]+)", "([\w.]*)"\]', ELECTIVES.read_text(encoding='utf-8')):
    used_flags.add(flag)
    for ref in filter(None, (spell, first)):
        if ref not in ids['spell']: err(ELECTIVES.relative_to(ROOT), f'unknown spell {ref}')
# Slice 3.46: flags that only the code sets or reads.
used_flags.update(re.findall(r'"(ch\d\d\.[\w.]+)"', re.search(r'const TERM2_FLAGS.*\nconst READY_FLAG.*', ELECTIVES.read_text(encoding='utf-8')).group(0)))
used_flags.add('ch01.tournament_done')
used_flags.add('ch01.tm_lost')
# Slice 3.11: triggers, ambient scenes and student NPC lines (design R1, R3, R4; ambient.md 4-1).
for path in sorted((DATA/'ambient').glob('*.json')):
    for rec in load(path) or []:
        for line in rec.get('lines', []):
            if line.get('text_key') not in text: err(path.relative_to(ROOT), f"unknown text_key {line.get('text_key')}")
        for m in rec.get('members', []):
            if m.get('role') not in ('host', 'visitor', 'fixed'): err(path.relative_to(ROOT), f"bad role in {rec.get('id')}")
for path in sorted((DATA/'triggers').glob('*.json')):
    for t in load(path) or []:
        if not (DATA/'events'/f"{t.get('event')}.json").exists(): err(path.relative_to(ROOT), f"trigger {t.get('id')} names a missing event {t.get('event')}")
        for f in t.get('require_flags', []) + t.get('forbid_flags', []): used_flags.add(f)
        # Slice 3.23b: the number of electives only means something in the free period.
        bounds = [t[k] for k in ('min_electives', 'max_electives') if k in t]
        if bounds and (any(not isinstance(n, int) or n < 0 for n in bounds) or 'ch01.free_started' not in t.get('require_flags', [])):
            err(path.relative_to(ROOT), f"trigger {t.get('id')}: min/max_electives must be whole numbers and need ch01.free_started")
        if 'rect' in t and not (isinstance(t['rect'], list) and len(t['rect']) == 4): err(path.relative_to(ROOT), f"trigger {t.get('id')} rect must be [x, y, w, h]")
WALKABLE_GLYPHS = set('.:=C@')
for s_row in load(DATA/'npc'/'students.json') or []:
    base = s_row.get('id', '')
    for st in ('s1', 's2', 's3', 's4', 's5'):
        if f'{base}.{st}.1' not in text: err('data/npc/students.json', f'{base} has no line for stage {st}')
# Slice 3.17: teachers (teachers.json) and the students around campus (campus.json) stay in one cell.
seen_ids, seen_cells = set(), set()
grids = {r['id']: r['grid'] for part in ('honkan', 'annex', 'dorm') for r in load(DATA/'maps'/f'{part}.json') or []}
for name in ('teachers', 'campus'):
    where = f'data/npc/{name}.json'
    for row in load(DATA/'npc'/f'{name}.json') or []:
        base, area, (x, y) = row.get('id', ''), row.get('area'), row.get('cell', [-1, -1])
        if base in seen_ids: err(where, f'duplicate id {base}')
        seen_ids.add(base)
        if (area, x, y) in seen_cells: err(where, f'{base} shares a cell with another resident')
        seen_cells.add((area, x, y))
        if area != 'tower':  # the one legacy area with residents has no grid
            g = grids.get(area)
            if g is None: err(where, f'{base} is in unknown area {area}')
            elif not (0 <= y < len(g) and 0 <= x < len(g[y])) or g[y][x] not in WALKABLE_GLYPHS: err(where, f'{base} stands on a non-walkable cell {(x, y)}')
        for st in ('s1', 's2', 's3', 's4', 's5'):
            if f'{base}.{st}.1' not in text: err(where, f'{base} has no line for stage {st}')
# Slice 3.72: the magic machines speak in katakana and kanji only.
for key, value in text.items():
    if re.match(r'npc2?\.madou', key) and re.search('[ぁ-ゖ]', value): err('data/text/ja.json', f'{key} must not use hiragana')
for f in sorted(used_flags-registered): err('data/flags.json',f'used flag is not registered: {f}')
for f in sorted(registered-used_flags): warn('data/flags.json',f'registered flag is unused: {f}')
encounters=load(DATA/'maps/encounters.json') or {}
for path in sorted((DATA/'quests').glob('**/*.json')):
    qlist=load(path)
    if not isinstance(qlist,list): continue
    for i,q in enumerate(qlist):
        if not isinstance(q,dict): continue
        loc=f'{path.relative_to(ROOT)}[{i}]'
        # Completion logic exists for bounty (kills), delivery (holding the item), survey (reaching the area)
        # and gather (holding monster drops; delivery quests were abolished in review r2 #19).
        if q.get('type') not in ('bounty','delivery','survey','gather'): err(loc,f"quest type {q.get('type')} has no completion logic yet")
        target=q.get('target_enemy')
        if target is not None and target not in ids['enemy']: err(loc,f'unknown target_enemy {target}')
        elif target is not None and target not in encounters.get(q.get('location'),[]): err(loc,f"target_enemy {target} never appears in {q.get('location')}")
        count=q.get('target_count')
        if q.get('type')=='bounty' and not (isinstance(count,int) and not isinstance(count,bool) and count>=1): err(loc,'target_count must be an integer >= 1')
        if q.get('type')=='delivery':
            if q.get('deliver_item') not in ids['item']: err(loc,f"unknown deliver_item {q.get('deliver_item')}")
            dc=q.get('deliver_count')
            if not (isinstance(dc,int) and not isinstance(dc,bool) and dc>=1): err(loc,'deliver_count must be an integer >= 1')
        if q.get('type')=='survey' and not q.get('target_area'): err(loc,'survey quest needs a target_area')
        if q.get('type')=='gather':
            if q.get('gather_item') not in ids['item']: err(loc,f"unknown gather_item {q.get('gather_item')}")
            gc=q.get('gather_count')
            if not (isinstance(gc,int) and not isinstance(gc,bool) and gc>=1): err(loc,'gather_count must be an integer >= 1')
        if any(str(f).startswith(str(q.get('id'))) for f in (q.get('requirements') or {}).get('flags',[])): err(loc,'a quest must not require its own flag')
        rewards=q.get('rewards',{})
        for item in rewards.get('items',[]) if isinstance(rewards,dict) else []:
            if isinstance(item,dict) and item.get('id') not in ids['item']: err(loc,f"unknown reward item {item.get('id')}")
# Slice 3.12: main building grid maps (data/maps/honkan.json, generated by tools/gen_honkan.py).
# Every D cell must have a link, every link must be reciprocal, and arrival/NPC cells must be walkable.
HONKAN_PATH = DATA / 'maps' / 'honkan.json'
ANNEX_PATH = DATA / 'maps' / 'annex.json'  # slice 3.13/3.14: outdoor, annex, chapel, east garden (tools/gen_dorm.py)
DORM_PATH = DATA / 'maps' / 'dorm.json'  # slice 3.14: 寮エリア and the six dorms (tools/gen_dorm.py)
WALKABLE = set('.:=C@')
SOLID = set('#TBSPWMHabc')  # H bed, a b c small items (slice 3.14)
LEGACY_TARGETS = {'basement', 'tower', 'cave', 'cave_b2', 'cave_b3', 'forest', 'forest_deep', 'forest_heart', 'trek_heart', 'trek_deep', 'trek_forest', 'forest_stream', 'forest_pass', 'arena'}  # legacy areas (field_map.gd MAPS)
LEGACY_DOORS = {('m1_lobby', 14, 24), ('m1_lobby', 15, 24), ('m1_lobby', 16, 24), ('m1_north', 15, 10),
                ('m1_north', 14, 1), ('m1_north', 15, 1), ('m1_north', 16, 1),  # 裏大扉 to out_yard
                ('out_front', 19, 6), ('out_front', 20, 6), ('out_front', 21, 6),  # 大扉 to the lobby
                ('out_front', 33, 18), ('out_front', 40, 10),  # tower, cave
                ('out_yard', 29, 44), ('out_yard', 30, 44), ('out_yard', 31, 44)}  #裏大扉 to m1_north
# Cross-file links (field_map.gd LEGACY_LINKS) are listed above; every other link must be in a record.
honkan = (load(HONKAN_PATH) or []) + (load(ANNEX_PATH) or []) + (load(DORM_PATH) or [])
by_id = {}
for rec in honkan:
    by_id[rec['id']] = rec
ANNEX_IDS = {rec['id'] for rec in load(ANNEX_PATH) or []}
DORM_IDS = {rec['id'] for rec in load(DORM_PATH) or []}
interior_parts = set()
for part_file in ('interior_tileset.json', 'furniture.json'):
    interior_parts.update((load(DATA.parent / 'assets' / 'interior39' / part_file) or {}).keys())
for rec in honkan:
    where = f"data/maps/{'annex' if rec['id'] in ANNEX_IDS else 'dorm' if rec['id'] in DORM_IDS else 'honkan'}.json[{rec['id']}]"
    grid = rec['grid']
    w, h = rec['size']
    if len(grid) != h or any(len(row) != w for row in grid): err(where, 'grid rows do not match size')
    for row in grid:
        for ch in row:
            if ch not in WALKABLE | SOLID | set('D@'): err(where, f'unknown glyph {ch!r}')
    link_cells = {}
    for link in rec['links']:
        for c in link['cells']:
            link_cells[tuple(c)] = link
    for y, row in enumerate(grid):
        for x, ch in enumerate(row):
            if ch == 'D' and (x, y) not in link_cells and (rec['id'], x, y) not in LEGACY_DOORS:
                err(where, f'door glyph at {(x, y)} has no link')
    for (x, y), link in link_cells.items():
        if grid[y][x] != 'D': err(where, f'link cell {(x, y)} is not a D glyph')
        target = link['to']
        if target in LEGACY_TARGETS: continue
        if target not in by_id: err(where, f'link to unknown area {target}'); continue
        tgt = by_id[target]
        ax, ay = link['arrive']
        if not (0 <= ay < len(tgt['grid']) and 0 <= ax < len(tgt['grid'][0])) or tgt['grid'][ay][ax] not in WALKABLE:
            err(where, f'arrival {(ax, ay)} in {target} is not walkable'); continue
        # The far side must link back: a door in target whose arrival cell is next to one of these door cells.
        if not any(l['to'] == rec['id'] and any(abs(l['arrive'][0] - cx) + abs(l['arrive'][1] - cy) == 1 for cx, cy in map(tuple, link['cells'])) for l in tgt['links']):
            err(where, f'link at {(x, y)} to {target} has no reciprocal link')
    for obj in rec['objects']:
        if obj['art'] not in interior_parts: err(where, f"unknown art {obj['art']}")
    for kind, cell in [(n[0], n[1]) for n in rec['npcs']] + [(p[2], (p[0], p[1])) for p in rec['places']]:
        x, y = cell
        # shop counters are solid: the player faces them from the front
        if grid[y][x] not in WALKABLE and grid[y][x] != 'D' and not (kind in ('npc', 'lab', 'infirmary', 'classroom', 'board', 'shop', 'dorm', 'sign', 'airship')):
            err(where, f'{kind} at {cell} is on a non-walkable glyph {grid[y][x]!r}')
# Slice 3.18: every person must stand on a walkable cell: students (every stage), ambient scenes, teachers, campus,
# scripted people, map NPCs, event actors (start and end) and event arrivals. The legacy areas without a grid
# (tower, forest, cave floors, basement) are checked against the real collision by tests/drive_audit.gd.
LEGACY_AREAS = LEGACY_TARGETS | {'arena'}
PERSON_GLYPHS = set('.:=C@')
def person(where, area, cell):
    if area in LEGACY_AREAS: return
    rec = by_id.get(area)
    if rec is None: err(where, f'person in unknown area {area}'); return
    x, y = cell
    g = rec['grid']
    if not (0 <= y < len(g) and 0 <= x < len(g[y])) or g[y][x] not in PERSON_GLYPHS:
        err(where, f'person stands on a non-walkable cell {(x, y)} of {area}')
for row in load(DATA/'npc'/'students.json') or []:
    for st, p in row['places'].items(): person(f"npc/students.json {row['id']} {st}", p['area'], p['cell'])
for path in sorted((DATA/'ambient').glob('*.json')):
    for rec in load(path) or []:
        for m in rec.get('members', []): person(f"ambient {rec['id']} {m['who']}", rec['area'], m['cell'])
for name in ('teachers', 'campus', 'scripted'):
    for row in load(DATA/'npc'/f'{name}.json') or []: person(f"npc/{name}.json {row.get('id', row.get('kind'))}", row['area'], row['cell'])
WHENS = {'day1', 'ceremony', 'after_ceremony', 'mira_office', 'mira_brief', 'before_lesson', 'mira_cave', 'bond_crash'}  # the conditions field_map.gd knows
for row in load(DATA/'npc'/'scripted.json') or []:
    if row['when'] not in WHENS: err('npc/scripted.json', f"unknown condition {row['when']}")
for rec in by_id.values():
    for n in rec['npcs']: person(f"maps {rec['id']} {n[0]}", rec['id'], n[1])
# Where each event starts: its trigger's area, or the place it is started from in main.gd.
EVENT_START = {'opening': 'hall_main', 'tour': 'hall_main', 'm1_meet_dorm': 'd1_2m', 'lesson': 'cls_01', 'practical_brief': 'cls_01', 'exam_brief': 'cls_01',
               'assembly': 'hall_main', 'free_start': 'cls_01',
               'report': 'cls_01', 'forest_return': 'forest', 'cave_done': 'cave_b3', 'cave_return': 'out_front', 'exam': 'forest_heart', 'sleep': 'd1_203',
               'departure': 'out_port', 'opening_arrival': 'out_port',
               'tournament_round1': 'arena', 'tournament_round2': 'arena', 'tournament_round3': 'arena',
               'tournament_round4': 'arena', 'tournament_round5': 'arena', 'tournament_round6': 'arena'}
for path in sorted((DATA/'triggers').glob('*.json')):
    for t in load(path) or []: EVENT_START[t['event']] = t['area']
def walk_event(name, ops, area):
    for op in ops:
        if op.get('op') == 'goto_area':
            area = op['area']; person(f'events/{name}.json goto_area', area, op['spawn'])
        elif op.get('op') == 'actor_enter':
            if area is None: err(f'events/{name}.json', 'actor_enter without a known area (add the event to EVENT_START)'); continue
            for key in ('from', 'to'): person(f"events/{name}.json actor {op['actor']} {key}", area, op[key])
        elif op.get('op') == 'gather':
            if area is None: err(f'events/{name}.json', 'gather without a known area (add the event to EVENT_START)'); continue
            for cell in ([op['hero']] if 'hero' in op else []) + op.get('party', []): person(f'events/{name}.json gather', area, cell)
        elif op.get('op') == 'stage':
            stage = load(DATA/'stages'/f"{op['id']}.json") or {}
            if 'camera_y' not in stage:  # open scenes: their people stand on open cells
                for a in stage.get('actors', []): person(f"stages/{op['id']}.json {a['id']}", area, a['cell'])
        for branch in [op.get('then', []), op.get('else', [])] + [o.get('commands', []) for o in op.get('options', [])]: walk_event(name, branch, area)
for path in sorted((DATA/'events').glob('*.json')): walk_event(path.stem, load(path) or [], EVENT_START.get(path.stem))
# Solid furniture must be drawn: a solid glyph without an object is an invisible wall. (Outdoor areas are painted by code.)
for rec in honkan:
    if rec['id'].startswith('out_'): continue
    covered = {(x, y) for o in rec['objects'] for x in range(o['at'][0], o['at'][0] + o['w']) for y in range(o['at'][1], o['at'][1] + o['h'])}
    for y, row in enumerate(rec['grid']):
        for x, ch in enumerate(row):
            if ch in SOLID - {'#'} and (x, y) not in covered: err(f"maps {rec['id']}", f'solid {ch!r} at {(x, y)} has no object')

# Slice 4.00: uniform/grade/place consistency (a student must look their grade and live in their grade's dorm).
ART_BAND = {'student_m': (1, 2), 'student_f': (1, 2), 'student_m2': (3, 4), 'student_f2': (3, 4),
            'student_m3': (5, 6), 'student_f3': (5, 6), 'student_luke': (1, 2)}
_students = {}
for _f in ('students', 'campus'):
    for _s in load(DATA / 'npc' / f'{_f}.json') or []:
        _students[_s['id']] = _s
def _check_student(sid, area, where):
    s = _students.get(sid)
    if not s or s.get('grade') is None: return
    g = int(s['grade']); art = str(s.get('art', ''))
    if art in ART_BAND and not (ART_BAND[art][0] <= g <= ART_BAND[art][1]):
        err(where, f'{sid} grade {g} wears {art}')
    if area and len(area) > 1 and area[0] == 'd' and area[1].isdigit() and g != int(area[1]):
        err(where, f'{sid} grade {g} placed in dorm {area}')
for _s in _students.values():
    for _st, _p in (_s.get('places') or {}).items(): _check_student(_s['id'], str(_p.get('area', '')), 'npc places')
    if _s.get('area'): _check_student(_s['id'], str(_s['area']), 'npc residents')
for _path in sorted((DATA / 'ambient').glob('*.json')):
    for _rec in load(_path) or []:
        for _m in _rec.get('members') or []: _check_student('npc.' + str(_m.get('who', '')), str(_rec.get('area', '')), 'ambient scenes')
for _path in sorted((DATA / 'stages').glob('*.json')):
    _d = load(_path) or {}
    for _a in _d.get('actors') or []:
        _s = _students.get('npc.' + str(_a.get('id')))
        if _s and _a.get('art') and _a['art'] != _s.get('art'): err(f'stages/{_path.stem}', f"actor {_a['id']} art {_a['art']} != data art {_s.get('art')}")
        if 'tint' in _a and str(_a.get('art', '')).startswith('student'): err(f'stages/{_path.stem}', f"actor {_a['id']} has a tint")
for _e in load(DATA / 'npc' / 'scripted.json') or []:
    if str(_e.get('kind', '')).startswith('freshman') and _e.get('art') in ('student_m2', 'student_f2', 'student_m3', 'student_f3'):
        err('npc/scripted', f"freshman wears {_e['art']}")
for line in WARNINGS+ERRORS: print(line)
print(f'Validation: {len(ERRORS)} error(s), {len(WARNINGS)} warning(s).')
if ERRORS: sys.exit(1)
print('PASS: all data files are valid.')
