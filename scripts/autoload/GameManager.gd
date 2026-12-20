extends Node

signal state_changed(next_state: StringName)
signal resources_changed(coins: int, lives: int)
signal countdown_changed(seconds_left: float)
signal ended(victory: bool)
signal round_started

enum RunState { MENU, PLAYING, PAUSED, VICTORY, DEFEAT }

const STARTING_COINS: int = 180
const STARTING_LIVES: int = 20
const PASSIVE_INCOME_AMOUNT: int = 12
const PASSIVE_INCOME_INTERVAL: float = 5.0

var state: RunState = RunState.MENU
var coins: int = STARTING_COINS
var lives: int = STARTING_LIVES
var time_to_dec_24: float = 180.0
var muted: bool = false
var countdown_total: float = 180.0
var income_elapsed: float = 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _process(delta: float) -> void:
	if state == RunState.PLAYING:
		time_to_dec_24 = maxf(0.0, time_to_dec_24 - delta)
		countdown_changed.emit(time_to_dec_24)
		if time_to_dec_24 <= 0.0:
			if lives > 0:
				win()
			else:
				lose()
			return
		income_elapsed += delta
		while income_elapsed >= PASSIVE_INCOME_INTERVAL:
			income_elapsed -= PASSIVE_INCOME_INTERVAL
			add_coins(PASSIVE_INCOME_AMOUNT)

func start_game() -> void:
	_begin_round()

func restart_game() -> void:
	_begin_round()

func _begin_round() -> void:
	_reset_run_resources()
	state = RunState.PLAYING
	get_tree().paused = false
	resources_changed.emit(coins, lives)
	countdown_changed.emit(time_to_dec_24)
	round_started.emit()
	state_changed.emit("playing")

func return_to_menu() -> void:
	_reset_run_resources()
	state = RunState.MENU
	get_tree().paused = false
	resources_changed.emit(coins, lives)
	countdown_changed.emit(time_to_dec_24)
	state_changed.emit("menu")

func _reset_run_resources() -> void:
	coins = STARTING_COINS
	lives = STARTING_LIVES
	time_to_dec_24 = countdown_total
	income_elapsed = 0.0

func toggle_pause() -> void:
	if state == RunState.PLAYING:
		state = RunState.PAUSED
		get_tree().paused = true
		state_changed.emit("paused")
	elif state == RunState.PAUSED:
		state = RunState.PLAYING
		get_tree().paused = false
		state_changed.emit("playing")

func toggle_mute() -> void:
	muted = !muted
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), muted)
	state_changed.emit("mute")

func add_coins(amount: int) -> void:
	coins = max(0, coins + amount)
	resources_changed.emit(coins, lives)

func spend_coins(amount: int) -> bool:
	if coins < amount:
		return false
	coins -= amount
	resources_changed.emit(coins, lives)
	return true

func lose_life(amount: int = 1) -> void:
	lives = max(0, lives - amount)
	resources_changed.emit(coins, lives)
	if lives <= 0:
		lose()

func win() -> void:
	if state == RunState.PLAYING:
		state = RunState.VICTORY
		get_tree().paused = true
		ended.emit(true)
		state_changed.emit("victory")

func lose() -> void:
	if state == RunState.PLAYING:
		state = RunState.DEFEAT
		get_tree().paused = true
		ended.emit(false)
		state_changed.emit("defeat")
