extends Node
# BGM tracks (SFC-style, all looping). Keys are the track names used by play_track().
const TRACKS := {
	"title": preload("res://assets/bgm/bgm_title.ogg"),
	"academy": preload("res://assets/bgm/bgm_academy.ogg"),
	"dungeon": preload("res://assets/bgm/bgm_dungeon.ogg"),
	"battle": preload("res://assets/bgm/bgm_battle.ogg"),
	"boss": preload("res://assets/bgm/bgm_boss.ogg"),
}
var player: AudioStreamPlayer
# Name of the track that was last requested. Kept even when no player exists (headless), so the choice can be checked.
var current_track := ""

func _ready() -> void:
	for stream in TRACKS.values(): stream.loop = true
	if DisplayServer.get_name()=="headless": return
	player = AudioStreamPlayer.new(); add_child(player); player.volume_db=-20

# Starts the track, or does nothing when it is already the current one (no restart on the same track).
func play_track(track: String) -> void:
	assert(TRACKS.has(track), "unknown BGM track: %s" % track)
	if track == current_track: return
	current_track = track
	if player == null: return
	player.stream = TRACKS[track]
	player.play()

func stop_bgm() -> void:
	current_track = ""
	if player != null: player.stop()

# Field music for an area: forest and cave are dungeons, everything else on the academy grounds.
static func area_track(area: String) -> String:
	return "dungeon" if area in ["forest","cave","cave_b2","cave_b3"] else "academy"

# Battle music: a boss, a teacher (mock or year-end exam) or an exam construct uses the boss track.
# enemy_traits holds one traits array per enemy.
static func battle_track(enemy_traits: Array) -> String:
	for traits in enemy_traits:
		if traits is Array and (traits.has("boss") or traits.has("teacher") or traits.has("trial")): return "boss"
	return "battle"

func sfx(kind: String = "confirm") -> void:
	if DisplayServer.get_name()=="headless": return
	var wav=AudioStreamWAV.new(); wav.format=AudioStreamWAV.FORMAT_16_BITS; wav.mix_rate=22050; wav.stereo=false
	var frequency=740.0 if kind=="attack" else 520.0; var samples=PackedByteArray()
	for i in range(1800):
		var value=int(5000.0*(1.0-float(i)/1800.0)*(1.0 if fmod(float(i)*frequency/22050.0,1.0)<0.5 else -1.0)); samples.append(value & 255); samples.append((value >> 8) & 255)
	wav.data=samples
	var one_shot=AudioStreamPlayer.new(); one_shot.stream=wav; add_child(one_shot); one_shot.finished.connect(one_shot.queue_free); one_shot.play()
func _exit_tree() -> void:
	if player != null:
		player.stop(); player.stream=null; player.queue_free(); player=null
