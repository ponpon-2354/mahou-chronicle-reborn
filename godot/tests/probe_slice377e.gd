extends SceneTree
# Slice 3.77 probe: the weakness tiers land as Chiba's table says (rates on the damage events, immunity deals 0).
const Battle = preload("res://scripts/core/battle_core.gd")
var failures := 0

func _json(path: String) -> Array:
	var f := FileAccess.open("res://data/" + path, FileAccess.READ)
	return JSON.parse_string(f.get_as_text())

func _check(label: String, ok: bool) -> void:
	print(("PASS: " if ok else "FAIL: ") + label)
	if not ok: failures += 1

func _hit(spell_id: String, enemy_id: String, spells: Dictionary, enemies: Dictionary) -> Dictionary:
	var hero := {"id": "student.0", "name": "テスト", "hp": 200, "max_hp": 200, "mp": 200, "max_mp": 200,
		"attack": 12, "defense": 4, "mdef": 4, "magic": 30, "speed": 99, "level": 10, "is_enemy": false, "spells": []}
	var foe: Dictionary = enemies[enemy_id].duplicate(true)
	foe["is_enemy"] = true
	foe["speed"] = 1
	var core = Battle.new()
	core.setup([hero], [foe], 42, {"type": "all_enemies_defeated"})
	core.start_round()
	var command: Dictionary = Battle.spell_command(spells[spell_id])
	command["target_id"] = enemy_id
	for e in core.act("student.0", command):
		if e.get("type") == "damage": return e
	return {}

func _initialize() -> void:
	var spells := {}
	for s in _json("spells/basics.json"): spells[s.id] = s
	var enemies := {}
	for e in _json("enemies/ch01.json"): enemies[e.id] = e
	var ev := _hit("spell.aqua", "enemy.root_sprite", spells, enemies)
	_check("aqua vs root sprite: immune (rate 0, amount 0)", float(ev.get("rate", -1)) == 0.0 and int(ev.get("amount", -1)) == 0)
	ev = _hit("spell.fire_1", "enemy.root_sprite", spells, enemies)
	_check("fire vs root sprite: big weakness (rate 1.5)", float(ev.get("rate", -1)) == 1.5 and int(ev.get("amount", 0)) > 20)
	ev = _hit("spell.thunder", "enemy.moss_slime", spells, enemies)
	_check("thunder vs moss slime: weakness (rate 1.25)", float(ev.get("rate", -1)) == 1.25)
	ev = _hit("spell.aqua", "enemy.exam_construct_term", spells, enemies)
	_check("aqua vs golem: weakness (rate 1.25)", float(ev.get("rate", -1)) == 1.25)
	ev = _hit("spell.wind_bird", "enemy.thorn_bird", spells, enemies)
	_check("wind vs thorn bird: big weakness (rate 1.5)", float(ev.get("rate", -1)) == 1.5)
	ev = _hit("spell.aqua", "enemy.rock_beetle", spells, enemies)
	_check("aqua vs rock beetle: weakness (rate 1.25)", float(ev.get("rate", -1)) == 1.25)
	print("Probe done: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
