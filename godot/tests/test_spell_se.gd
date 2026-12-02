extends SceneTree
# Slice 3.51: which sound an attack spell's blow makes. Runs with --script (no scene, no display).

const SpellFxScript = preload("res://scripts/ui/spell_fx.gd")
const AudioManagerScript = preload("res://scripts/autoload/audio_manager.gd")
var failures := 0

func _initialize() -> void:
	_run()

func _check(label: String, ok: bool) -> void:
	print(("PASS: " if ok else "FAIL: ") + label)
	if not ok: failures += 1

func _run() -> void:
	var expected := {
		"spell.fire_1": "fire", "spell.fire_2": "fire", "spell.hellfire": "fire", "spell.aqua": "aqua",
		"spell.ice_needle": "ice", "spell.wind_bird": "wind", "spell.thunder": "thunder"}
	_check("the attack spells map to their element's sound", SpellFxScript.SPELL_HIT_SE == expected)
	for spell in ["spell.heal", "spell.heal_high", "spell.heal_circle", "spell.mana_share", "spell.shield", "spell.boost", "spell.slow", "spell.cheer"]:
		_check("%s keeps the common sounds (no spell sound)" % spell, SpellFxScript.hit_se_of(spell) == "")
	for spell in expected:
		var se: String = SpellFxScript.hit_se_of(spell)
		_check("%s plays %s when it lands" % [spell, se], se == expected[spell])
		if SpellFxScript.CASTS.has(spell): # Hellfire is cast in the rescue battle only, with its own blow there
			var effect: String = SpellFxScript.cast_of(spell)
			_check("%s blows on the target (burst or thunder), so its sound lands with it" % spell, effect.contains("burst") or effect.begins_with("thunder"))
	_check("there are five spell sounds, one per element", AudioManagerScript.SPELL_HIT.size() == 5)
	for se in ["fire", "aqua", "ice", "wind", "thunder"]:
		var stream = AudioManagerScript.SPELL_HIT.get(se)
		_check("%s sound is an OGG with a real length" % se, stream is AudioStreamOggVorbis and stream.get_length() > 0.5)
	_check("an enemy's fire (no spell id) plays the fire sound", SpellFxScript.hit_se_of("", "fire") == "fire")
	_check("an enemy's ice (no spell id) plays the ice sound", SpellFxScript.hit_se_of("", "ice") == "ice")
	_check("a spell id wins over the element", SpellFxScript.hit_se_of("spell.aqua", "fire") == "aqua")
	_check("a physical blow has no spell sound", SpellFxScript.hit_se_of("", "physical") == "")
	_check("a blow with no element has no spell sound", SpellFxScript.hit_se_of("", "") == "")
	_check("every spell sound id is a spell in the data", _all_known_spells(expected.keys()))
	var audio = AudioManagerScript.new()
	audio.play_spell_hit("wind")
	audio.play_spell_hit("thunder")
	_check("AudioManager records the last spell sound asked for", audio.last_spell_hit == "thunder" and audio.spell_hit_count == 2)
	audio.free()
	print("Spell sound test done: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)

func _all_known_spells(ids: Array) -> bool:
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/spells/basics.json"))
	var known := {}
	var rows: Array = data if data is Array else data.values()
	for row in rows:
		if row is Dictionary and row.has("id"): known[str(row.id)] = true
	for id in ids:
		if not known.has(id): return false
	return true
