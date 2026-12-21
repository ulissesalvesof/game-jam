extends Node

signal state_changed(next_state: StringName)
signal resources_changed(coins: int, lives: int)
signal countdown_changed(seconds_left: float)
signal ended(victory: bool)
signal round_started
signal horde_changed(horde: int)
signal round_complete(round_number: int)

enum RunState { MENU, PLAYING, PAUSED, ROUND_COMPLETE, VICTORY, DEFEAT }

const STARTING_COINS: int = 180
const STARTING_LIVES: int = 20
const PASSIVE_INCOME_AMOUNT: int = 12
const PASSIVE_INCOME_INTERVAL: float = 5.0

var state: RunState = RunState.MENU
var coins: int = STARTING_COINS
var lives: int = STARTING_LIVES
var time_to_dec_24: float = 120.0
var muted: bool = false
var countdown_total: float = 120.0
var income_elapsed: float = 0.0
var current_round: int = 1
var selected_round: int = 1
var unlocked_round: int = 1
var current_horde: int = 1
var queen_income_active: bool = false
var queen_income_fraction: float = 0.0
const ROUND_COUNT: int = 5
const HORDE_COUNT: int = 5
const ROUND_DURATION: float = 120.0
const HORDE_DURATION: float = 24.0

func get_round_theme(round_number: int) -> Dictionary:
	match round_number:
		1:
			return {"name": "Brisa Leve", "interval_mult": 1.0, "speed_mult": 1.0, "hp_mult": 1.0, "tank_every": 4, "runner_chance": 0.33}
		2:
			return {"name": "Rush de Corredores", "interval_mult": 0.88, "speed_mult": 1.15, "hp_mult": 0.95, "tank_every": 5, "runner_chance": 0.65}
		3:
			return {"name": "Frente Fria", "interval_mult": 1.05, "speed_mult": 0.95, "hp_mult": 1.12, "tank_every": 3, "runner_chance": 0.25}
		4:
			return {"name": "Mare Cheia", "interval_mult": 0.82, "speed_mult": 1.08, "hp_mult": 1.08, "tank_every": 3, "runner_chance": 0.5}
		5:
			return {"name": "Rainha Gelida", "interval_mult": 0.92, "speed_mult": 1.05, "hp_mult": 1.08, "tank_every": 4, "runner_chance": 0.4}
		_:
			return {"name": "Brisa Leve", "interval_mult": 1.0, "speed_mult": 1.0, "hp_mult": 1.0, "tank_every": 4, "runner_chance": 0.33}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _process(delta: float) -> void:
	if state == RunState.PLAYING:
		time_to_dec_24 = maxf(0.0, time_to_dec_24 - delta)
		countdown_changed.emit(time_to_dec_24)
		var elapsed: float = ROUND_DURATION - time_to_dec_24
		var next_horde: int = clampi(int(floor(elapsed / HORDE_DURATION)) + 1, 1, HORDE_COUNT)
		if next_horde != current_horde:
			current_horde = next_horde
			horde_changed.emit(current_horde)
		if queen_income_active:
			queen_income_fraction += delta * 10.0
			var queen_coins: int = int(floor(queen_income_fraction))
			if queen_coins > 0:
				queen_income_fraction -= float(queen_coins)
				add_coins(queen_coins)
		if time_to_dec_24 <= 0.0:
			if current_round == 5:
				time_to_dec_24 = 0.0
			else:
				complete_round()
			return
		income_elapsed += delta
		while income_elapsed >= PASSIVE_INCOME_INTERVAL:
			income_elapsed -= PASSIVE_INCOME_INTERVAL
			add_coins(PASSIVE_INCOME_AMOUNT)

func start_game() -> void:
	start_round(selected_round)

func start_round(round_number: int) -> void:
	if round_number < 1 or round_number > unlocked_round:
		return
	selected_round = round_number
	_begin_round(round_number)

func restart_game() -> void:
	_begin_round(selected_round)

func next_round() -> void:
	if selected_round < ROUND_COUNT:
		start_round(selected_round + 1)

func _begin_round(round_number: int) -> void:
	_reset_run_resources()
	current_round = round_number
	selected_round = round_number
	current_horde = 1
	time_to_dec_24 = countdown_total
	state = RunState.PLAYING
	get_tree().paused = false
	resources_changed.emit(coins, lives)
	countdown_changed.emit(time_to_dec_24)
	horde_changed.emit(current_horde)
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
	queen_income_active = false
	queen_income_fraction = 0.0

func start_queen_income() -> void:
	if state == RunState.PLAYING and current_round == ROUND_COUNT:
		queen_income_active = true
		queen_income_fraction = 0.0

func stop_queen_income() -> void:
	queen_income_active = false
	queen_income_fraction = 0.0

func complete_round() -> void:
	if state != RunState.PLAYING:
		return
	if current_round == ROUND_COUNT:
		unlocked_round = maxi(unlocked_round, ROUND_COUNT)
		win()
		return
	state = RunState.ROUND_COMPLETE
	get_tree().paused = true
	unlocked_round = maxi(unlocked_round, current_round + 1)
	round_complete.emit(current_round)
	state_changed.emit("round_complete")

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
		stop_queen_income()
		state = RunState.VICTORY
		get_tree().paused = true
		ended.emit(true)
		state_changed.emit("victory")

func lose() -> void:
	if state == RunState.PLAYING:
		stop_queen_income()
		state = RunState.DEFEAT
		get_tree().paused = true
		ended.emit(false)
		state_changed.emit("defeat")
