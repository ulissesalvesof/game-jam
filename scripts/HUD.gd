extends CanvasLayer

signal build_tower_requested(kind: StringName)

@onready var coins_label: Label = get_node("TopBar/CoinsLabel") as Label
@onready var lives_label: Label = get_node("TopBar/LivesLabel") as Label
@onready var countdown_label: Label = get_node("TopBar/CountdownLabel") as Label
@onready var fan_button: Button = get_node("BuildBar/HBoxContainer/FanButton") as Button
@onready var solar_button: Button = get_node("BuildBar/HBoxContainer/SolarButton") as Button
@onready var pause_button: Button = get_node("TopBar/PauseButton") as Button
@onready var guard_button: Button = get_node("BuildBar/HBoxContainer/GuardButton") as Button
@onready var surfer_button: Button = get_node("BuildBar/HBoxContainer/SurferButton") as Button
@onready var warning_panel: Panel = get_node("WarningPanel") as Panel
@onready var pause_panel: Panel = get_node("PausePanel") as Panel
@onready var end_panel: Panel = get_node("EndPanel") as Panel
@onready var end_label: Label = get_node("EndPanel/EndLabel") as Label

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameManager.resources_changed.connect(_on_resources_changed)
	GameManager.countdown_changed.connect(_on_countdown_changed)
	GameManager.state_changed.connect(_on_state_changed)
	GameManager.ended.connect(_on_ended)
	fan_button.pressed.connect(_on_fan_pressed)
	solar_button.pressed.connect(_on_solar_pressed)
	pause_button.pressed.connect(_on_pause_pressed)
	guard_button.pressed.connect(_on_guard_pressed)
	surfer_button.pressed.connect(_on_surfer_pressed)
	get_node("WarningPanel/StartButton").pressed.connect(_on_start_pressed)
	get_node("PausePanel/ResumeButton").pressed.connect(_on_resume_pressed)
	get_node("PausePanel/RestartButton").pressed.connect(_on_restart_pressed)
	get_node("PausePanel/MenuButton").pressed.connect(_on_menu_pressed)
	get_node("TopBar/MuteButton").pressed.connect(_on_mute_pressed)
	get_node("WarningPanel/ExitButton").pressed.connect(_on_menu_pressed)
	get_node("EndPanel/EndRestartButton").pressed.connect(_on_restart_pressed)
	get_node("EndPanel/EndMenuButton").pressed.connect(_on_menu_pressed)
	_on_resources_changed(GameManager.coins, GameManager.lives)
	_on_countdown_changed(GameManager.time_to_dec_24)
	warning_panel.visible = GameManager.state == GameManager.RunState.MENU
	pause_panel.visible = false
	end_panel.visible = false

func _on_resources_changed(coins: int, lives: int) -> void:
	coins_label.text = "Moedas: %d" % coins
	lives_label.text = "Base: %d" % lives

func _on_countdown_changed(seconds_left: float) -> void:
	var whole: int = ceili(seconds_left)
	var minutes: int = whole / 60
	var seconds: int = whole % 60
	countdown_label.text = "Rumo ao dia 24: %02d:%02d" % [minutes, seconds]

func _on_state_changed(next_state: StringName) -> void:
	pause_panel.visible = next_state == "paused"
	if next_state == "menu":
		warning_panel.visible = true
		end_panel.visible = false
	elif next_state == "playing":
		warning_panel.visible = false
		end_panel.visible = false
	elif next_state == "mute":
		get_node("TopBar/MuteButton").text = "Som: OFF" if GameManager.muted else "Som: ON"

func _on_guard_pressed() -> void:
	AudioManager.mark_interaction()
	build_tower_requested.emit("guard")

func _on_surfer_pressed() -> void:
	AudioManager.mark_interaction()
	build_tower_requested.emit("surfer")

func _on_fan_pressed() -> void:
	AudioManager.mark_interaction()
	build_tower_requested.emit("fan")

func _on_solar_pressed() -> void:
	AudioManager.mark_interaction()
	build_tower_requested.emit("solar")

func _on_pause_pressed() -> void:
	AudioManager.mark_interaction()
	GameManager.toggle_pause()

func _on_start_pressed() -> void:
	AudioManager.mark_interaction()
	warning_panel.visible = false
	GameManager.start_game()

func _on_resume_pressed() -> void:
	AudioManager.mark_interaction()
	GameManager.toggle_pause()

func _on_restart_pressed() -> void:
	AudioManager.mark_interaction()
	GameManager.restart_game()

func _on_menu_pressed() -> void:
	AudioManager.mark_interaction()
	GameManager.return_to_menu()

func _on_mute_pressed() -> void:
	AudioManager.mark_interaction()
	GameManager.toggle_mute()
	get_node("TopBar/MuteButton").text = "Som: OFF" if GameManager.muted else "Som: ON"

func _on_ended(victory: bool) -> void:
	end_panel.visible = true
	end_label.text = "Celebração protegida!" if victory else "A praia caiu..."
