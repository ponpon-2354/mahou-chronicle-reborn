extends "res://tests/drive_slice329.gd"
# Slice 3.42: the battle draws a spell with the same parts as its lesson; the number still comes with the blow.
#   xvfb-run -a godot --path godot res://tests/drive_slice342.tscn [-- --shots=/some/existing/dir]

# [spell, caster, seconds after the cast at which it is photographed]
const SHOTS := [
	["spell.fire_1", 0, 0.62], ["spell.fire_2", 0, 0.62], ["spell.aqua", 0, 0.62], ["spell.ice_needle", 0, 0.62], ["spell.wind_bird", 0, 0.62],
	["spell.thunder", 0, 0.68], ["spell.heal", 1, 0.5], ["spell.heal_circle", 1, 0.5], ["spell.shield", 0, 0.5], ["spell.protect", 1, 0.5],
	["spell.boost", 1, 0.5], ["spell.multi_boost", 1, 0.5], ["spell.foresight", 0, 0.5], ["spell.mirage", 0, 0.5], ["spell.slow", 2, 0.5],
	["spell.power_down", 2, 0.5], ["spell.soften", 0, 0.65], ["spell.armor_break", 2, 0.5]]

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	_check("build id", main.BUILD_ID == "slice342-battlefx-20261202")
	_same_as_lessons()
	await _blow_and_number()
	await _pictures()
	print("Slice 3.42 drive done: ", failures, " failure(s)")
	get_tree().quit(1 if failures > 0 else 0)

# Every elective lesson plays exactly the parts the battle looks up for its spell.
func _same_as_lessons() -> void:
	var seen := 0
	for field in Electives.FIELDS:
		var lessons: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/events/elective_%s.json" % field))[0].lessons
		for spell in lessons:
			seen += 1
			var kinds: Array = lessons[spell].filter(func(o): return o.op == "fx").map(func(o): return o.kind)
			_check("%s: lesson and battle use %s" % [spell, SpellFx.cast_of(spell)], kinds.has(SpellFx.cast_of(spell)))
	_check("all elective lessons compared (%d)" % seen, seen == Electives.SPELLS.size())
	_check("an enemy's fire looks like Fire", SpellFx.cast_of("", "fire") == SpellFx.cast_of("spell.fire_1"))

# The number comes when the burst begins, the stage jolts, and it is back in place afterwards.
func _blow_and_number() -> void:
	for spell in ["spell.fire_1", "spell.thunder"]:
		await _fresh_battle()
		_give(0, spell)
		var kind := "burst" if spell == "spell.fire_1" else "thunder"
		var at := -1.0
		var early := false
		var jolt := 0.0
		for i in range(300):
			await get_tree().process_frame
			var found := _fx().filter(func(n): return n.kind == kind)
			var pop: bool = main.battle_stage.get_children().any(func(n): return str(n.name).contains("DamagePop"))
			if at < 0.0 and pop:
				at = found[0].progress if not found.is_empty() else 1.0
				await _shot("impact_%s" % spell.trim_prefix("spell."))
			if not pop and not found.is_empty() and found[0].progress > SpellFx.IMPACT + 0.1: early = true
			jolt = maxf(jolt, main.battle_stage.position.length())
			if at >= 0.0 and i > 0 and found.is_empty(): break
		_check("%s: the number comes with the blow (%s at %.2f)" % [spell, kind, at], at >= SpellFx.IMPACT - 0.05 and at <= SpellFx.IMPACT + 0.1 and not early)
		_check("%s: the stage jolts (%.1f px)" % [spell, jolt], jolt > 0.5)
		await _wait(0.4)
		_check("%s: the stage is back in place" % spell, main.battle_stage.position.is_equal_approx(Vector2.ZERO))

func _pictures() -> void:
	for c in SHOTS:
		await _fresh_battle()
		_give(c[1], c[0])
		await _wait(c[2])
		var wanted: Array = SpellFx.parts(SpellFx.cast_of(c[0])).map(func(p): return p[0])
		var made: Array = _fx().map(func(n): return n.kind)
		# the travelling part may be over by the time of the picture; what follows the blow must still be there
		_check("%s: %s on screen %s" % [c[0], wanted.back(), made], made.has(wanted.back()))
		await _shot("battle_%s" % c[0].trim_prefix("spell."))
		await _wait(1.2)
