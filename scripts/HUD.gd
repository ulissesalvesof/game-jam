extends CanvasLayer

signal build_tower_requested(kind: StringName)
signal camera_rotate_requested(yaw_delta: float, pitch_delta: float)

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
var round_buttons: Array[Button] = []
var next_round_button: Button
var camera_controls: Control
var camera_drag_button: Button
var camera_drag_active: bool = false
var camera_drag_last_position: Vector2 = Vector2.ZERO
var notification_stack: VBoxContainer
var boss_bar_container: PanelContainer
var boss_health_bar: ProgressBar
var boss_name_label: Label
var help_button: Button
var help_panel: Panel
var help_title_label: Label
var help_text_label: Label
var help_was_playing: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameManager.resources_changed.connect(_on_resources_changed)
	GameManager.countdown_changed.connect(_on_countdown_changed)
	GameManager.horde_changed.connect(_on_horde_changed)
	GameManager.round_complete.connect(_on_round_complete)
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
	_create_round_menu()
	_create_next_round_button()
	_create_camera_controls()
	_create_boss_bar()
	_create_notification_stack()
	_create_help()
	fan_button.text = "Ventilador 100 (60s)"
	fan_button.tooltip_text = "Empurra e desacelera inimigos. Dura 60s."
	solar_button.text = "Refletor 125 (45s)"
	solar_button.tooltip_text = "Dano alto (+25% em alvos lentos). Dura 45s."

func _create_help() -> void:
	var top_bar: Panel = get_node("TopBar") as Panel
	help_button = Button.new()
	help_button.name = "HelpButton"
	help_button.text = "Ajuda"
	help_button.position = Vector2(960.0, 6.0)
	help_button.size = Vector2(74.0, 34.0)
	help_button.tooltip_text = "Mostrar ajuda da rodada atual e pausar o jogo"
	top_bar.add_child(help_button)
	help_button.pressed.connect(_open_help)

	help_panel = Panel.new()
	help_panel.name = "HelpPanel"
	help_panel.visible = false
	help_panel.anchor_left = 0.5
	help_panel.anchor_top = 0.5
	help_panel.anchor_right = 0.5
	help_panel.anchor_bottom = 0.5
	help_panel.offset_left = -230.0
	help_panel.offset_top = -170.0
	help_panel.offset_right = 230.0
	help_panel.offset_bottom = 170.0
	add_child(help_panel)

	help_title_label = Label.new()
	help_title_label.text = "Ajuda da fase"
	help_title_label.anchor_right = 1.0
	help_title_label.offset_left = 20.0
	help_title_label.offset_top = 18.0
	help_title_label.offset_right = -20.0
	help_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help_title_label.add_theme_font_size_override("font_size", 22)
	help_panel.add_child(help_title_label)

	help_text_label = Label.new()
	help_text_label.anchor_left = 0.08
	help_text_label.anchor_top = 0.18
	help_text_label.anchor_right = 0.92
	help_text_label.anchor_bottom = 0.78
	help_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help_text_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	help_text_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help_panel.add_child(help_text_label)

	var close_button: Button = Button.new()
	close_button.text = "Fechar e voltar"
	close_button.anchor_left = 0.5
	close_button.anchor_top = 1.0
	close_button.anchor_right = 0.5
	close_button.anchor_bottom = 1.0
	close_button.offset_left = -90.0
	close_button.offset_top = -58.0
	close_button.offset_right = 90.0
	close_button.offset_bottom = -18.0
	close_button.pressed.connect(_close_help)
	help_panel.add_child(close_button)

func _open_help() -> void:
	AudioManager.mark_interaction()
	help_was_playing = GameManager.state == GameManager.RunState.PLAYING
	if help_was_playing:
		GameManager.toggle_pause()
		pause_panel.visible = false
	help_panel.visible = true
	var theme: Dictionary = GameManager.get_round_theme(GameManager.current_round)
	var observation: String = "Observação: proteja a base, use aliados nas pistas e posicione torres nos marcadores."
	if GameManager.current_round == 5:
		observation = "Observação: a rodada 5 só termina ao derrotar a Rainha. Inimigos comuns têm vida levemente maior."
	help_title_label.text = "Ajuda - Rodada %d" % GameManager.current_round
	help_text_label.text = "Horda atual: %d/5\nTema: %s\n%s" % [GameManager.current_horde, str(theme["name"]), observation]
	show_notification("Ajuda: Rodada %d - Horda %d/5" % [GameManager.current_round, GameManager.current_horde])

func _close_help() -> void:
	help_panel.visible = false
	if help_was_playing:
		GameManager.toggle_pause()
		help_was_playing = false
	else:
		pause_panel.visible = GameManager.state == GameManager.RunState.PAUSED

func _process(_delta: float) -> void:
	if boss_bar_container == null:
		return
	var active_boss: Enemy3D = null
	if GameManager.state == GameManager.RunState.PLAYING or GameManager.state == GameManager.RunState.PAUSED:
		for node: Node in get_tree().get_nodes_in_group("enemies"):
			var enemy: Enemy3D = node as Enemy3D
			if enemy != null and not enemy.dead and not enemy.is_queued_for_deletion() and enemy.enemy_type == "boss":
				active_boss = enemy
				break
	if active_boss != null:
		boss_bar_container.visible = true
		boss_health_bar.max_value = maxf(active_boss.max_health, 1.0)
		boss_health_bar.value = clampf(active_boss.health, 0.0, active_boss.max_health)
		boss_name_label.text = "Rainha Gelida  %d / %d" % [ceili(active_boss.health), ceili(active_boss.max_health)]
	else:
		boss_bar_container.visible = false

func _create_boss_bar() -> void:
	boss_bar_container = PanelContainer.new()
	boss_bar_container.name = "BossBar"
	boss_bar_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_bar_container.anchor_left = 0.5
	boss_bar_container.anchor_right = 0.5
	boss_bar_container.offset_left = -220.0
	boss_bar_container.offset_top = 60.0
	boss_bar_container.offset_right = 220.0
	boss_bar_container.offset_bottom = 94.0
	boss_bar_container.visible = false
	boss_bar_container.add_theme_stylebox_override("panel", _make_camera_button_style(Color(0.28, 0.04, 0.14, 0.88), Color(1.0, 0.35, 0.55, 0.85)))
	var margin: MarginContainer = MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 3)
	margin.add_theme_constant_override("margin_bottom", 4)
	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 2)
	boss_name_label = Label.new()
	boss_name_label.text = "Rainha Gelida"
	boss_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_name_label.add_theme_font_size_override("font_size", 11)
	boss_name_label.modulate = Color(1.0, 0.88, 0.92)
	boss_health_bar = ProgressBar.new()
	boss_health_bar.show_percentage = false
	boss_health_bar.custom_minimum_size = Vector2(0.0, 10.0)
	boss_health_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill: StyleBoxFlat = StyleBoxFlat.new()
	fill.bg_color = Color(0.95, 0.22, 0.45)
	fill.set_corner_radius_all(4)
	var bg: StyleBoxFlat = StyleBoxFlat.new()
	bg.bg_color = Color(0.12, 0.04, 0.08, 0.9)
	bg.set_corner_radius_all(4)
	boss_health_bar.add_theme_stylebox_override("fill", fill)
	boss_health_bar.add_theme_stylebox_override("background", bg)
	vbox.add_child(boss_name_label)
	vbox.add_child(boss_health_bar)
	margin.add_child(vbox)
	boss_bar_container.add_child(margin)
	add_child(boss_bar_container)

func _create_notification_stack() -> void:
	notification_stack = VBoxContainer.new()
	notification_stack.name = "NotificationStack"
	notification_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	notification_stack.anchor_left = 0.5
	notification_stack.anchor_right = 0.5
	notification_stack.offset_left = -260.0
	notification_stack.offset_top = 100.0
	notification_stack.offset_right = 260.0
	notification_stack.offset_bottom = 290.0
	notification_stack.add_theme_constant_override("separation", 6)
	add_child(notification_stack)

func show_notification(text: String, is_alert: bool = false) -> void:
	if notification_stack == null:
		return
	var panel: PanelContainer = PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var bg: Color = Color(0.42, 0.06, 0.18, 0.88) if is_alert else Color(0.05, 0.2, 0.2, 0.84)
	var border: Color = Color(1.0, 0.35, 0.55, 0.9) if is_alert else Color(0.95, 0.85, 0.45, 0.7)
	panel.add_theme_stylebox_override("panel", _make_camera_button_style(bg, border))
	var label: Label = Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 15 if is_alert else 13)
	label.modulate = Color(1.0, 0.9, 0.92) if is_alert else Color(1.0, 0.96, 0.72)
	var margin: MarginContainer = MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 5)
	margin.add_theme_constant_override("margin_bottom", 5)
	margin.add_child(label)
	panel.add_child(margin)
	notification_stack.add_child(panel)
	var hold_time: float = 4.2 if is_alert else 3.2
	var tween: Tween = panel.create_tween()
	tween.tween_interval(hold_time)
	tween.tween_property(panel, "modulate:a", 0.0, 0.6)
	tween.tween_callback(panel.queue_free)

func _create_camera_controls() -> void:
	camera_controls = Control.new()
	camera_controls.name = "CameraControls"
	camera_controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	camera_controls.anchor_left = 1.0
	camera_controls.anchor_top = 1.0
	camera_controls.anchor_right = 1.0
	camera_controls.anchor_bottom = 1.0
	camera_controls.offset_left = -160.0
	camera_controls.offset_top = -96.0
	camera_controls.offset_right = -32.0
	camera_controls.offset_bottom = -8.0
	camera_controls.visible = GameManager.state == GameManager.RunState.PLAYING
	add_child(camera_controls)

	var hint: Label = Label.new()
	hint.name = "CameraHint"
	hint.text = "Arraste p/ girar"
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 11)
	hint.modulate = Color(1.0, 1.0, 1.0, 0.85)
	hint.anchor_right = 1.0
	hint.offset_bottom = 18.0
	camera_controls.add_child(hint)

	camera_drag_button = Button.new()
	camera_drag_button.name = "CameraDragButton"
	camera_drag_button.text = "Câmera"
	camera_drag_button.tooltip_text = "Arraste para girar a câmera"
	camera_drag_button.focus_mode = Control.FOCUS_NONE
	camera_drag_button.mouse_default_cursor_shape = Control.CURSOR_MOVE
	camera_drag_button.add_theme_font_size_override("font_size", 13)
	camera_drag_button.add_theme_stylebox_override("normal", _make_camera_button_style(Color(0.06, 0.22, 0.23, 0.78), Color(0.55, 0.85, 0.8, 0.45)))
	camera_drag_button.add_theme_stylebox_override("hover", _make_camera_button_style(Color(0.1, 0.34, 0.34, 0.9), Color(0.75, 0.95, 0.9, 0.75)))
	camera_drag_button.add_theme_stylebox_override("pressed", _make_camera_button_style(Color(0.14, 0.42, 0.41, 0.95), Color(0.95, 0.9, 0.6, 0.9)))
	camera_drag_button.anchor_right = 1.0
	camera_drag_button.offset_top = 31.0
	camera_drag_button.offset_bottom = 75.0
	camera_drag_button.gui_input.connect(_on_camera_drag_input)
	camera_controls.add_child(camera_drag_button)

func _make_camera_button_style(bg_color: Color, border_color: Color) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = bg_color
	style.border_color = border_color
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	return style

func _on_camera_drag_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse_button: InputEventMouseButton = event as InputEventMouseButton
		if mouse_button.button_index != MOUSE_BUTTON_LEFT:
			return
		camera_drag_active = mouse_button.pressed
		camera_drag_last_position = mouse_button.position
		camera_drag_button.accept_event()
	elif event is InputEventMouseMotion and camera_drag_active:
		var mouse_motion: InputEventMouseMotion = event as InputEventMouseMotion
		var movement: Vector2 = mouse_motion.position - camera_drag_last_position
		camera_drag_last_position = mouse_motion.position
		camera_rotate_requested.emit(-movement.x * 0.35, -movement.y * 0.22)
		camera_drag_button.accept_event()

func _create_round_menu() -> void:
	for round_number: int in range(1, GameManager.ROUND_COUNT + 1):
		var button: Button = Button.new()
		button.name = "RoundButton%d" % round_number
		var theme: Dictionary = GameManager.get_round_theme(round_number)
		button.text = "Rodada %d%s" % [round_number, " - Chefe" if round_number == 5 else ""]
		button.tooltip_text = str(theme["name"])
		button.position = Vector2(300.0 + float(round_number - 1) * 136.0, 560.0)
		button.size = Vector2(128.0, 38.0)
		button.disabled = round_number > GameManager.unlocked_round
		button.pressed.connect(_on_round_selected.bind(round_number))
		warning_panel.add_child(button)
		round_buttons.append(button)

func _create_next_round_button() -> void:
	next_round_button = Button.new()
	next_round_button.name = "NextRoundButton"
	next_round_button.text = "Entrar na proxima rodada"
	next_round_button.position = Vector2(110.0, 85.0)
	next_round_button.size = Vector2(200.0, 45.0)
	next_round_button.pressed.connect(_on_next_round_pressed)
	end_panel.add_child(next_round_button)
	next_round_button.visible = false

func _refresh_round_menu() -> void:
	for round_number: int in range(1, GameManager.ROUND_COUNT + 1):
		if round_number - 1 < round_buttons.size():
			round_buttons[round_number - 1].disabled = round_number > GameManager.unlocked_round

func _on_round_selected(round_number: int) -> void:
	AudioManager.mark_interaction()
	GameManager.start_round(round_number)

func _on_next_round_pressed() -> void:
	AudioManager.mark_interaction()
	GameManager.next_round()

func _on_resources_changed(coins: int, lives: int) -> void:
	coins_label.text = "Moedas: %d" % coins
	lives_label.text = "Base: %d" % lives

func _on_countdown_changed(seconds_left: float) -> void:
	if GameManager.current_round == 5 and seconds_left <= 0.0:
		countdown_label.text = "Rodada 5 - Derrote a Rainha!"
		return
	var whole: int = ceili(seconds_left)
	var minutes: int = whole / 60
	var seconds: int = whole % 60
	countdown_label.text = "Rodada %d - Horda %d/5 - %02d:%02d" % [GameManager.current_round, GameManager.current_horde, minutes, seconds]

func _on_horde_changed(horde: int) -> void:
	countdown_label.text = "Rodada %d - Horda %d/5 - %02d:%02d" % [GameManager.current_round, horde, int(GameManager.time_to_dec_24) / 60, int(GameManager.time_to_dec_24) % 60]

func _on_state_changed(next_state: StringName) -> void:
	if next_state != "mute":
		pause_panel.visible = next_state == "paused"
		if camera_controls != null:
			camera_controls.visible = next_state == "playing"
			if not camera_controls.visible:
				camera_drag_active = false
	if next_state == "menu":
		warning_panel.visible = true
		end_panel.visible = false
		_refresh_round_menu()
	elif next_state == "playing":
		warning_panel.visible = false
		end_panel.visible = false
	elif next_state == "round_complete":
		end_panel.visible = true
		end_label.text = "Rodada %d concluida!" % GameManager.current_round
		next_round_button.visible = GameManager.current_round < GameManager.ROUND_COUNT
	elif next_state == "mute":
		get_node("TopBar/MuteButton").text = "Som: OFF" if GameManager.muted else "Som: ON"

func _on_round_complete(_round_number: int) -> void:
	pass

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
