extends SceneTree
# Slice 4.52 (R6/R7, spec chapter 10-4): in the year-end exam Mira acts twice only by
# chance -- at HP 50% or below, each round is a 50% roll -- and her spells escalate
# as her HP falls: Fire, then Fira, then Thunder joins at 25% or below.
# Run: godot --headless --path godot --script res://tests/drive_slice452.gd
const BattleCoreScript = preload("res://scripts/core/battle_core.gd")
var failures := 0

func _initialize() -> void:
	_run()

func _check(label: String, passed: bool) -> void:
	print(("PASS: " if passed else "FAIL: ") + label)
	if not passed: failures += 1

func _record(path: String, id: String) -> Dictionary:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Array:
		for rec in parsed:
			if rec is Dictionary and str(rec.get("id", "")) == id: return rec
	return {}

func _member(id: String) -> Dictionary:
	return {"id": id, "name": id, "hp": 500, "max_hp": 500, "mp": 50, "max_mp": 50, "attack": 10, "defense": 5, "mdef": 5, "speed": 9, "is_enemy": false, "spells": [], "stages": {}}

func _mira(hp: int) -> Dictionary:
	var rec := _record("res://data/enemies/ch01.json", "enemy.teacher_mira")
	var book: Array = []
	for spell_id in rec.get("spells", []):
		book.append(_record("res://data/spells/basics.json", str(spell_id)))
	var mira := {"id": rec.id, "name": rec.name, "hp": hp, "max_hp": int(rec.hp), "mp": int(rec.mp), "max_mp": int(rec.mp), "attack": int(rec.attack), "defense": int(rec.defense), "mdef": int(rec.mdef), "speed": int(rec.speed), "magic": int(rec.magic), "is_enemy": true, "traits": rec.traits, "smart": true, "book": book, "spell_stages": rec.get("spell_stages", []), "stages": {}}
	return mira

func _turns_of(core, id: String) -> int:
	var n: int = 0
	for entry in core.turn_order:
		if str(entry) == id: n += 1
	return n

func _run() -> void:
	var rec := _record("res://data/enemies/ch01.json", "enemy.teacher_mira")
	_check("data: Mira no longer carries the guaranteed even-round double turn", not rec.has("even_round_actions"))
	_check("data: Mira carries three spell stages", (rec.get("spell_stages", []) as Array).size() == 3)

	# R6: above half HP she never acts twice; at or below half, about half the rounds grant a second turn.
	var condition := {"type": "enemy_hp_ratio", "ratio": 0.2}
	var trials := 400
	var doubles := 0
	for seed_value in range(trials):
		var core = BattleCoreScript.new()
		core.setup([_member("hero0"), _member("hero1"), _member("hero2")], [_mira(200)], seed_value, condition)
		core.enemies[0].hp = 84 # 40% of 210
		core.start_round()
		if _turns_of(core, "enemy.teacher_mira") == 2: doubles += 1
	var rate := float(doubles) / float(trials)
	_check("R6: the second turn at 40%% HP lands near 50%% (measured %.0f%%)" % [rate * 100.0], rate >= 0.38 and rate <= 0.62)
	var above := 0
	for seed_value in range(60):
		var core = BattleCoreScript.new()
		core.setup([_member("hero0"), _member("hero1"), _member("hero2")], [_mira(200)], seed_value, condition)
		core.enemies[0].hp = 168 # 80%
		core.start_round()
		above += _turns_of(core, "enemy.teacher_mira") - 1
	_check("R6: above half HP she never acts twice", above == 0)

	# R7: the spell she reaches for follows her HP share.
	for spec in [[200, "spell.fire_1"], [84, "spell.fire_2"], [40, "spell.thunder"]]:
		var core = BattleCoreScript.new()
		core.setup([_member("hero0"), _member("hero1"), _member("hero2")], [_mira(200)], 7, condition)
		core.enemies[0].hp = int(spec[0])
		var cmd: Dictionary = core.enemy_command(core.enemies[0])
		_check("R7: at HP %d she casts %s" % [int(spec[0]), str(spec[1])], str(cmd.get("spell_id", "")) == str(spec[1]))
	print("Slice 452 drive done: ", failures, " failure(s)")
	quit(1 if failures > 0 else 0)
