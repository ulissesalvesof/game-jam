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
