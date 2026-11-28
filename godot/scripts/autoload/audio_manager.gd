extends Node
const BGM = preload("res://assets/placeholder_bgm.wav")
var player: AudioStreamPlayer
func _ready() -> void:
	if DisplayServer.get_name()=="headless": return
	player = AudioStreamPlayer.new(); add_child(player)
	var stream: AudioStreamWAV=BGM.duplicate()
	stream.loop_mode=AudioStreamWAV.LOOP_FORWARD; stream.loop_end=stream.data.size()/2
	player.stream=stream; player.volume_db=-20
func play_bgm() -> void:
	if player != null and not player.playing: player.play()
func stop_bgm() -> void:
	if player != null: player.stop()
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
