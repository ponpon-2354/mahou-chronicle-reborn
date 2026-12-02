extends "res://tests/drive_slice326.gd"
# Slice 3.37: at the assembly the companions below level 6 come back at level 6; nobody is lowered.
#   DISPLAY=:98 godot --path godot res://tests/drive_slice337.tscn [-- --shots=/some/existing/dir]

const STATS := ["level", "exp", "max_hp", "max_mp", "attack", "defense", "mdef", "magic", "speed"]
const BEN_SPELLS := ["spell.fire_1", "spell.heal", "spell.armor_break"]
const CHLOE_SPELLS := ["spell.fire_1", "spell.mirage"]

# Every level-up window that was on screen, once each.
var told: Array[String] = []

func _process(_delta: float) -> void:
	if main != null and main.dialogue_box != null and main.dialogue_full_text.contains("あがった") and not told.has(main.dialogue_full_text):
		told.append(main.dialogue_full_text)

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	Engine.time_scale = 3.0
	await _behind()
	await _ahead()
	print("Slice 3.37 drive done: ", failures, " failure(s)")
	get_tree().quit(1 if failures > 0 else 0)

func _stats(p: Dictionary) -> Array:
	return STATS.map(func(k): return GameState.State.magic_of(p) if k == "magic" else int(p[k]))

# What ordinary experience makes of the three, from level 1 to `level`.
func _grown(level: int) -> Array:
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	for l in range(1, level): GameState.grant_exp(l * 20)
	return GameState.data.party.map(func(p): return _stats(p))

# Everything for the assembly is done; the party is set by `prepare`, then the assembly is played through.
func _assemble(label: String, prepare: Callable) -> Array:
	var flags := _taken(OLD)
	for f in ["ch01.ben_ev1", "ch01.ben_ev2", "ch01.chloe_ev1", "ch01.chloe_ev2"]: flags[f] = true
	_party_of_three(flags)
	GameState.data.quests = {}
	for id in ["quest.ch01.sub02", "quest.ch01.sub03", "quest.ch01.sub04"]: GameState.data.quests[id] = {"state": "reported", "count": int(DataDB.get_record(id).target_count)}
	prepare.call()
	GameState.data.party[1].spells = BEN_SPELLS.duplicate()
	GameState.data.party[2].spells = CHLOE_SPELLS.duplicate()
	var before: Array = GameState.data.party.duplicate(true)
	told.clear()
	await _field("m1_lobby", Vector2i(15, 17))
	main._check_triggers()
	_check("%s: the assembly starts" % label, main.runner.active and main.runner.current_event == "assembly")
	await _play("assembly_" + label)
	await _wait(0.6)
	_check("%s: the assembly ends, three together" % label, not main.runner.active and GameState.data.flags.get("ch01.exam_announced", false))
	_counts(label + ", after", 3)
	_check("%s: the hero is unchanged" % label, GameState.data.party[0] == before[0])
	# Slice 3.41: Ben also comes back knowing Wind.
	_check("%s: the companions keep their spells, Ben with Wind %s" % [label, GameState.data.party[1].spells], GameState.data.party[1].spells == BEN_SPELLS + ["spell.wind_bird"] and GameState.data.party[2].spells == CHLOE_SPELLS)
	return before

func _full(p: Dictionary) -> bool:
	return int(p.hp) == int(p.max_hp) and int(p.mp) == int(p.max_mp)

func _behind() -> void:
	var want := _grown(6)
	# Ben never grew and has fallen; Chloe is at level 3 with some experience. The hero is far ahead.
	await _assemble("behind", func():
		GameState.data.party[2] = _at_level(2, 3, 25)
		GameState.data.party[1].hp = 0
		GameState.data.party[0] = _at_level(0, 8, 7))
	var party: Array = GameState.data.party
	for i in [1, 2]:
		_check("behind: %s is level 6 with the stats of ordinary growth %s / %s" % [party[i].name, _stats(party[i]), want[i]], _stats(party[i]) == want[i])
		_check("behind: %s is fully restored" % party[i].name, _full(party[i]))
	_check("behind: both level ups are told %s" % [told], told.size() == 2 and told[0].contains("ベンは レベル6に あがった！") and told[1].contains("クロエは レベル6に あがった！"))
	var saved = SaveManager.core.load_game("save_auto")
	_check("behind: the autosave has Ben with Wind", saved != null and saved.party[1].spells.has("spell.wind_bird"))
	# a save from past the assembly, made before 3.41, gets it on loading
	var old: Dictionary = GameState.data.to_dict()
	old.party[1].spells = BEN_SPELLS.duplicate()
	var loaded = GameState.State.new()
	loaded.from_dict(old)
	_check("behind: an older save past the assembly gets Wind, once", loaded.party[1].spells == BEN_SPELLS + ["spell.wind_bird"])
	_check("behind: the autosave has them at level 6", saved != null and int(saved.party[1].level) == 6 and int(saved.party[2].level) == 6)

# A member of a new game, grown by ordinary experience to `level` with `rest` over.
func _at_level(index: int, level: int, rest: int) -> Dictionary:
	var kept = GameState.data
	GameState.new_game(["アリス", "ベン", "クロエ"], [0, 1, 2], "normal")
	for l in range(1, level): GameState.grant_exp(l * 20)
	GameState.grant_exp(rest)
	var member: Dictionary = GameState.data.party[index].duplicate(true)
	GameState.data = kept
	member.joined = true
	return member

func _ahead() -> void:
	# Ben is already past level 6 and hurt, Chloe is exactly at it: neither is touched.
	var before := await _assemble("ahead", func():
		GameState.data.party[1] = _at_level(1, 7, 30)
		GameState.data.party[2] = _at_level(2, 6, 11)
		GameState.data.party[1].hp = 5
		GameState.data.party[2].mp = 2)
	for i in [1, 2]:
		var p: Dictionary = GameState.data.party[i]
		_check("ahead: %s stays at level %d, nothing changed" % [p.name, p.level], _stats(p) == _stats(before[i]) and p.hp == before[i].hp and p.mp == before[i].mp)
	_check("ahead: no level up is told %s" % [told], told.is_empty())
