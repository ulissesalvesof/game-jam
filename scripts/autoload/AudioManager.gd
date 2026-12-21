extends Node

var player_pool: Array[AudioStreamPlayer] = []
var pool_index: int = 0
var audio_ready_after_interaction: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in range(8):
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.name = "SfxPlayer%d" % i
		player.bus = "Master"
		add_child(player)
		player_pool.append(player)

func mark_interaction() -> void:
	audio_ready_after_interaction = true

func play_sfx(stream: AudioStream, volume_db: float = 0.0) -> void:
	if stream == null or not audio_ready_after_interaction:
		return
	var player: AudioStreamPlayer = player_pool[pool_index]
	pool_index = (pool_index + 1) % player_pool.size()
	player.stop()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = randf_range(0.92, 1.08)
	player.play()

func play_tone(freq: float, duration: float = 0.1, volume_db: float = -10.0) -> void:
	if not audio_ready_after_interaction:
		return
	var sample_rate: int = 22050
	var sample_count: int = maxi(1, int(float(sample_rate) * duration))
	var data: PackedByteArray = PackedByteArray()
	data.resize(sample_count * 2)
	for i: int in range(sample_count):
		var t: float = float(i) / float(sample_rate)
		var env: float = 1.0 - (float(i) / float(sample_count))
		var sample: int = clampi(int(sin(TAU * freq * t) * env * 12000.0), -32768, 32767)
		data[i * 2] = sample & 255
		data[i * 2 + 1] = (sample >> 8) & 255
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false
	stream.data = data
	play_sfx(stream, volume_db)
