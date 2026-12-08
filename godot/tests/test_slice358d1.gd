extends SceneTree
# Slice 3.58d1: opponent AI patterns and enemy items. Run with --headless --script.
const Battle = preload("res://scripts/core/battle_core.gd")
var failures := 0

func _check(label: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failures += 1

func _json(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func _fight(foe: Dictionary) -> RefCounted:
	var core = Battle.new()
	var hero := {"id": "hero", "hp": 99, "mp": 0, "attack": 10, "defense": 5, "speed": 1, "level": 1, "is_enemy": false}
	foe.merge({"is_enemy": true, "max_hp": foe.hp}, true)
	core.setup([hero], [foe], 1)
	return core

func _init() -> void:
	var spells := {}
	for spell in _json("res://data/spells/basics.json"): spells[spell.id] = spell
	var foes := {}
	for foe in _json("res://data/enemies/tournament.json"): foes[foe.id] = foe
	var full: Array = [spells["spell.heal"], spells["spell.shield"], spells["spell.slow"], spells["spell.fire_1"]]

	var striker: Dictionary = foes["enemy.tm_rikka"].duplicate(true)
	striker.ai = "attack_only" # Rikka herself fights spell-first now; this pins the pattern itself
	striker.book = full
	var core = _fight(striker)
	core.enemies[0].hp = 1
	_check("attack_only only ever strikes", core.enemy_command(core.enemies[0]).type == "attack")

	var toma: Dictionary = foes["enemy.tm_toma"].duplicate(true)
	toma.book = full
	core = _fight(toma)
	core.enemies[0].hp = 1
	var first: Dictionary = core.enemy_command(core.enemies[0])
	_check("debuff lowers first, no heal or buff", first.spell_id == "spell.slow")
	core.act(str(core.enemies[0].id), {})
	_check("debuff is not stacked", core.enemy_command(core.enemies[0]).spell_id == "spell.fire_1")

	var roy: Dictionary = foes["enemy.tm_roy"].duplicate(true)
	roy.book = [spells["spell.fire_2"]]
	core = _fight(roy)
	var actor: Dictionary = core.enemies[0]
	_check("no item at full HP", core.enemy_command(actor).type == "spell")
	for use in range(1):
		actor.hp = 10
		var events: Array = core.act(str(actor.id), {})
		_check("item use %d heals 25" % (use + 1), events[0].type == "heal" and events[0].action == "item" and actor.hp == 35)
	actor.hp = 10
	_check("no item after the count is used up", core.enemy_command(actor).type == "spell" and actor.items[0].count == 0)
	_check("the record keeps its items", foes["enemy.tm_roy"].items[0].count == 1)

	var source := {"id": "ben", "hp": 40, "max_hp": 40, "mp": 9, "max_mp": 9, "level": 1, "spells": []}
	var copy: Dictionary = Battle.member_copy(foes["enemy.tm_ben"], source)
	_check("member copy is smart without items", copy.smart and copy.ai == "smart" and copy.items.is_empty())
	print("Slice 3.58d1 test done: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
