extends "res://tests/drive_slice323b.gd"
# Slice 3.33: every elective spell has its own lesson. Each one is taken from the classroom list to the end: it plays
# every line, the hero learns the spell, one class is counted. With --shots, the lesson effects are photographed while
# they play (three frames of each).
#   xvfb-run godot --path godot res://tests/drive_slice333.tscn -- [--part=a|b] [--only=thunder,boost] [--shots=/dir]
# part a: the first nine spells, part b: the rest (one run stays under five minutes).
const LESSONS := ["fire", "aqua", "ice", "wind", "thunder", "heal_circle", "shield", "multi_shield", "boost", "multi_boost", "haste", "haze", "slow", "down", "weaken", "resist_down", "mana_share"]
const SPELL_OF := {"fire": "spell.fire_1", "aqua": "spell.aqua", "ice": "spell.ice_needle", "wind": "spell.wind_bird", "thunder": "spell.thunder",
	"heal_circle": "spell.heal_circle", "shield": "spell.shield", "multi_shield": "spell.protect", "boost": "spell.boost", "multi_boost": "spell.multi_boost",
	"haste": "spell.foresight", "haze": "spell.mirage", "slow": "spell.slow", "down": "spell.power_down", "weaken": "spell.soften",
	"resist_down": "spell.armor_break", "mana_share": "spell.mana_share"}
var part := ""
var fx_seen := 0
var fx_prefix := ""

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--part="): part = arg.trim_prefix("--part=")
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	Engine.time_scale = 1.0 if shot_dir != "" else 3.0
	var names: Array = LESSONS
	if only != "": names = only.split(",")
	elif part == "a": names = LESSONS.slice(0, 9)
	elif part == "b": names = LESSONS.slice(9)
	main.runner.fx_requested.connect(_on_fx)
	var one_spell := {}
	for name in names: await _lesson_of(str(name))
	print("Slice 3.33 drive done: ", failures, " failure(s)")
	get_tree().quit(1 if failures > 0 else 0)

func _on_fx(kind: String, from: String, to: String, power: float) -> void:
	if shot_dir == "" or not (kind.contains("+") or kind.contains(":")): return
	fx_seen += 1
	var n := fx_seen
	for i in range(3):
		await _wait(0.5 if i == 0 else 0.3)
		await _shot("%s_fx%d_%d" % [fx_prefix, n, i])

func _lesson_of(name: String) -> void:
	var spell: String = SPELL_OF[name]
	var field: String = Electives.SPELLS[spell][0]
	var known: Array = ["spell.heal"] if spell == "spell.fire_1" else BASE.duplicate()
	var first: String = Electives.SPELLS[spell][2]
	if first != "" and not known.has(first): known.append(first)
	var label := name
	fx_prefix = name; fx_seen = 0
	await _walk_in(field, FREE, known)
	var asked: bool = _asking() and main.runner.current_event == "elective_" + field
	_check("%s: the classroom lists the class" % label, asked and _choices().has(_label_of(spell)))
	DirAccess.remove_absolute("user://save_auto.json")
	if not asked: return
	await _pick(_label_of(spell))
	_button(main.dialogue_box, "受ける").pressed.emit()
	await _wait(0.8)
	var before_count := Electives.count(GameState.data.flags)
	var lines := await _play("l_" + name)
	await _wait(0.5)
	var ops := _lesson(field, spell)
	var want: int = _says(ops).size() + 2
	var fx_ops: int = ops.filter(func(o): return o.op == "fx").size()
	_check("%s: every line was played (%d of %d)" % [label, lines, want], lines == want)
	_check("%s: the lesson has its own effects (%d) and no other teacher speaks" % [label, fx_ops], fx_ops >= 2 and _says(ops).all(func(o): return [Electives.FIELDS[field][2], "{m0}", "生徒", ""].has(str(o.speaker))))
	_check("%s: the spell is learned and one class is counted" % label, GameState.data.party[0].spells.has(spell) and GameState.data.flags.get(Electives.flag_of(spell), false) and Electives.count(GameState.data.flags) == before_count + 1)
