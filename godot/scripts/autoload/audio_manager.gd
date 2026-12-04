extends Node
# BGM tracks (SFC-style, all looping). Keys are the track names used by play_track().
const TRACKS := {
	"title": preload("res://assets/bgm/bgm_title.ogg"),
	"academy": preload("res://assets/bgm/bgm_academy.ogg"),
	"dungeon": preload("res://assets/bgm/bgm_dungeon.ogg"),
	"battle": preload("res://assets/bgm/bgm_battle.ogg"),
	"boss": preload("res://assets/bgm/bgm_boss.ogg"),
	"arena": preload("res://assets/bgm/bgm_arena.ogg"), # slice 3.74: the tournament arena's own festival fanfare
	"sleep": preload("res://assets/bgm/bgm_sleep.ogg"), # slice 3.32: the lullaby on the way to the next day (plays once)
}
# Level-up jingle (slice 3.25, tools/gen_levelup_jingle.py). It has its own player and plays over the BGM.
const LEVEL_UP_JINGLE := preload("res://assets/sfx/sfx_levelup.ogg")
# Slice 3.51: the hit sound of each attack element (tools/gen_spell_se.py). The key is the element name, see SpellFx.SPELL_HIT_SE.
const SPELL_HIT := {
	"fire": preload("res://assets/sfx/se_spell_fire.ogg"), "aqua": preload("res://assets/sfx/se_spell_aqua.ogg"),
	"ice": preload("res://assets/sfx/se_spell_ice.ogg"), "wind": preload("res://assets/sfx/se_spell_wind.ogg"),
	"thunder": preload("res://assets/sfx/se_spell_thunder.ogg")}
var player: AudioStreamPlayer
var jingle_player: AudioStreamPlayer
# Times the jingle was asked for. Counted even when no player exists (headless).
var jingle_count := 0
# The last spell hit sound asked for and how many were asked for. Kept even when no player exists (headless).
var last_spell_hit := ""
var spell_hit_count := 0
# Name of the track that was last requested. Kept even when no player exists (headless), so the choice can be checked.
var current_track := ""

func _ready() -> void:
	for key in TRACKS: TRACKS[key].loop = key != "sleep"
	if DisplayServer.get_name()=="headless": return
	player = AudioStreamPlayer.new(); add_child(player); player.volume_db=-20
	jingle_player = AudioStreamPlayer.new(); add_child(jingle_player); jingle_player.stream=LEVEL_UP_JINGLE; jingle_player.volume_db=-14

# Starts the track, or does nothing when it is already the current one (no restart on the same track).
func play_track(track: String) -> void:
	assert(TRACKS.has(track), "unknown BGM track: %s" % track)
	if track == current_track: return
	current_track = track
	if player == null: return
	player.stream = TRACKS[track]
	player.play()

# The lullaby fades out and the given track takes over at the full volume again (waking up).
func wake_to(track: String) -> void:
	if player != null and player.playing:
		var tween := create_tween(); tween.tween_property(player, "volume_db", -60.0, 0.7)
		await tween.finished
	if player != null: player.volume_db = -20
	play_track(track)

func play_level_up() -> void:
	jingle_count += 1
	if jingle_player != null: jingle_player.play()

# The blow of an attack spell lands with its element's sound (slice 3.51). Plays over the BGM, like the jingle.
func play_spell_hit(kind: String) -> void:
	assert(SPELL_HIT.has(kind), "unknown spell hit sound: %s" % kind)
	last_spell_hit = kind
	spell_hit_count += 1
	if DisplayServer.get_name()=="headless": return
	var one_shot := AudioStreamPlayer.new(); one_shot.stream = SPELL_HIT[kind]; one_shot.volume_db = -6
	add_child(one_shot); one_shot.finished.connect(one_shot.queue_free); one_shot.play()

func stop_bgm() -> void:
	current_track = ""
	if player != null: player.stop()

# Field music for an area: forest and cave are dungeons, the arena has its own track (slice 3.74),
# everything else on the academy grounds.
static func area_track(area: String) -> String:
	if area == "arena": return "arena"
	return "dungeon" if area in ["forest","forest_deep","forest_heart","trek_heart","trek_deep","trek_forest","forest_stream","forest_pass","cave","cave_b2","cave_b3"] else "academy"

# Battle music: a boss, a teacher (mock or year-end exam) or an exam construct uses the boss track.
# enemy_traits holds one traits array per enemy.
static func battle_track(enemy_traits: Array) -> String:
	for traits in enemy_traits:
		if traits is Array and (traits.has("boss") or traits.has("teacher") or traits.has("trial")): return "boss"
	return "battle"

# A tournament match is fought to the arena's own music (slice 3.74); every other battle defers to battle_track.
static func battle_track_for(enemy_traits: Array, condition: Dictionary) -> String:
	if str(condition.get("type", "")) == "tournament": return "arena"
	return battle_track(enemy_traits)

func sfx(kind: String = "confirm") -> void:
	if DisplayServer.get_name()=="headless": return
	var wav=AudioStreamWAV.new(); wav.format=AudioStreamWAV.FORMAT_16_BITS; wav.mix_rate=22050; wav.stereo=false
	var frequency=740.0 if kind=="attack" else 520.0; var samples=PackedByteArray()
	var length=1800
	if kind=="warp": length=11000 # slice 3.34: the transfer device, a bright rising sweep
	if kind=="hit": frequency=140.0; length=3200 # slice 3.33: the blow of a lesson spell, low and short
	if kind=="airship": length=30000; frequency=62.0 # slice 3.44: the propellers, a low pulsing drone
	for i in range(length):
		if kind=="airship": frequency=62.0+24.0*absf(sin(float(i)/900.0))
		if kind=="warp": frequency=300.0+900.0*pow(float(i)/length,1.6)
		var value=int(5000.0*(1.0-float(i)/length)*(1.0 if fmod(float(i)*frequency/22050.0,1.0)<0.5 else -1.0)); samples.append(value & 255); samples.append((value >> 8) & 255)
	wav.data=samples
	var one_shot=AudioStreamPlayer.new(); one_shot.stream=wav; add_child(one_shot); one_shot.finished.connect(one_shot.queue_free); one_shot.play()
func _exit_tree() -> void:
	if player != null:
		player.stop(); player.stream=null; player.queue_free(); player=null
	if jingle_player != null:
		jingle_player.stop(); jingle_player.stream=null; jingle_player.queue_free(); jingle_player=null
