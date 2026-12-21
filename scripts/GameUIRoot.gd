extends CanvasLayer

signal build_tower_requested(kind: StringName)
signal camera_rotate_requested(yaw_delta: float, pitch_delta: float)
signal camera_zoom_requested(distance_delta: float)

const GAME_TITLE_TEXTURE: Texture2D = preload("res://assets/ui/VeraoXNeve_Titulo.jpeg")

@onready var main_menu: Control = $MainMenu
@onready var ingame_hud: Control = $InGameHUD
@onready var settings_menu: Control = $SettingsMenu
@onready var game_over: Control = $GameOver
@onready var popup_modal: Control = $PopupModal
@onready var dialogue_ui: Control = $DialogueUI

var _notification_stack: VBoxContainer
var _camera_controls: Control
var _camera_drag_button: Button
var _camera_drag_active: bool = false
var _camera_drag_last_pos: Vector2 = Vector2.ZERO
var _is_round_complete: bool = false
var _pending_popup_action: StringName = ""
var _pending_dialogue_action: StringName = ""
var _round_buttons: Array[Button] = []
var _help_button: Button
var _menu_title: TextureRect

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	GameManager.resources_changed.connect(_on_resources_changed)
	GameManager.countdown_changed.connect(_on_countdown_changed)
	GameManager.horde_changed.connect(_on_horde_changed)
	GameManager.round_complete.connect(_on_round_complete)
	GameManager.state_changed.connect(_on_state_changed)
	GameManager.ended.connect(_on_ended)

	_wire_main_menu()
	_wire_ingame_hud()
	_wire_settings_menu()
	_wire_game_over()
	_wire_popup_modal()
	_wire_dialogue_ui()
	_create_menu_title()
	_create_round_selector()
	_create_help_button()
	_create_camera_controls()
	_create_notification_stack()

	popup_modal.visible = false
	dialogue_ui.visible = false
	_on_resources_changed(GameManager.coins, GameManager.lives)
	_on_countdown_changed(GameManager.time_to_dec_24)
	_sync_visibility_with_state()
	get_viewport().size_changed.connect(_layout_menu_title)

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.pressed and not key_ev.echo and (key_ev.keycode == KEY_0 or key_ev.keycode == KEY_KP_0):
			GameManager.add_coins(99999)
			show_notification("Dinheiro infinito ativado! (+99999)")

func _wire_main_menu() -> void:
	var play_btn: BaseButton = main_menu.get_node_or_null("CenterContainer/PanelContainer/MarginContainer/VBoxContainer/CustomButton")
	var credits_btn: BaseButton = main_menu.get_node_or_null("CenterContainer/PanelContainer/MarginContainer/VBoxContainer/CustomButton2")
	var quit_btn: BaseButton = main_menu.get_node_or_null("CenterContainer/PanelContainer/MarginContainer/VBoxContainer/CustomButton3")

	if play_btn:
		play_btn.pressed.connect(func() -> void:
			AudioManager.mark_interaction()
			main_menu.visible = false
			ingame_hud.visible = true
			_pending_popup_action = "start_intro_dialogue"
			show_popup("VÉSPERA DE NATAL", "É noite de véspera de natal. Família reunida e muito calor no fim de ano. Mas uma estranha brisa gelada surge…")
		)
	if credits_btn:
		credits_btn.pressed.connect(func() -> void:
			AudioManager.mark_interaction()
			show_popup("CRÉDITOS", "Lacaios do Dia 24 — Game Jam 2026\n\nProteja a praia da Rainha Gélida!\nUse os botões na parte inferior para construir torres e enviar aliados.")
		)
	if quit_btn:
		quit_btn.pressed.connect(func() -> void:
			if not OS.has_feature("web"):
				get_tree().quit()
		)

func _create_round_selector() -> void:
	var menu_items: VBoxContainer = main_menu.get_node_or_null("CenterContainer/PanelContainer/MarginContainer/VBoxContainer") as VBoxContainer
	if menu_items == null:
		return
	var selector: HBoxContainer = HBoxContainer.new()
	selector.name = "RoundSelector"
	selector.alignment = BoxContainer.ALIGNMENT_CENTER
	selector.add_theme_constant_override("separation", 6)
	var label: Label = Label.new()
	label.text = "FASE"
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	selector.add_child(label)
	for round_number: int in range(1, GameManager.ROUND_COUNT + 1):
		var button: Button = Button.new()
		button.name = "RoundButton%d" % round_number
		button.custom_minimum_size = Vector2(38.0, 38.0)
		button.toggle_mode = true
		button.text = str(round_number)
		button.tooltip_text = "Rodada %d: %s" % [round_number, str(GameManager.get_round_theme(round_number)["name"])]
		button.disabled = round_number > GameManager.unlocked_round
		button.button_pressed = round_number == GameManager.selected_round
		button.pressed.connect(_on_round_selected.bind(round_number))
		selector.add_child(button)
		_round_buttons.append(button)
	menu_items.add_child(selector)
	menu_items.move_child(selector, 2)

func _create_menu_title() -> void:
	_menu_title = TextureRect.new()
	_menu_title.name = "GameTitle"
	_menu_title.texture = GAME_TITLE_TEXTURE
	_menu_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_title.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_menu_title.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_menu_title.z_index = 1
	main_menu.add_child(_menu_title)
	_layout_menu_title()

func _layout_menu_title() -> void:
	if _menu_title == null:
		return
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	var title_width: float = minf(viewport_size.x * 0.48, 650.0)
	var title_height: float = title_width * 0.5
	var margin_right: float = maxf(18.0, viewport_size.x * 0.025)
	var margin_top: float = maxf(18.0, viewport_size.y * 0.025)
	_menu_title.position = Vector2(viewport_size.x - title_width - margin_right, margin_top)
	_menu_title.size = Vector2(title_width, title_height)

func _on_round_selected(round_number: int) -> void:
	if round_number > GameManager.unlocked_round:
		return
	AudioManager.mark_interaction()
	GameManager.selected_round = round_number
	for index: int in range(_round_buttons.size()):
		_round_buttons[index].button_pressed = index + 1 == round_number

func _refresh_round_selector() -> void:
	for index: int in range(_round_buttons.size()):
		_round_buttons[index].disabled = index + 1 > GameManager.unlocked_round
		_round_buttons[index].button_pressed = index + 1 == GameManager.selected_round

func _create_help_button() -> void:
	_help_button = Button.new()
	_help_button.name = "HelpButton"
	_help_button.text = "Ajuda"
	_help_button.tooltip_text = "Ver instruções da rodada"
	_help_button.position = Vector2(1080.0, 20.0)
	_help_button.size = Vector2(82.0, 48.0)
	_help_button.focus_mode = Control.FOCUS_NONE
	_help_button.pressed.connect(_on_help_pressed)
	ingame_hud.add_child(_help_button)

func _on_help_pressed() -> void:
	AudioManager.mark_interaction()
	if GameManager.state == GameManager.RunState.PLAYING:
		GameManager.toggle_pause()
	_pending_popup_action = "close_help"
	var theme: Dictionary = GameManager.get_round_theme(GameManager.current_round)
	var instructions: String = "Proteja a base, envie aliados pelas pistas e posicione torres nos marcadores. Use a roda do mouse para controlar o zoom da câmera."
	if GameManager.current_round == GameManager.ROUND_COUNT:
		instructions += "\nDerrote a Rainha Gélida para vencer esta rodada."
	show_popup("AJUDA - RODADA %d" % GameManager.current_round, "Horda %d/%d\nTema: %s\n\n%s" % [GameManager.current_horde, GameManager.HORDE_COUNT, str(theme["name"]), instructions])

func _wire_ingame_hud() -> void:
	var btn1: BaseButton = ingame_hud.get_node_or_null("BottomBar/HBoxContainer/ButtonSelectAliado")
	var btn2: BaseButton = ingame_hud.get_node_or_null("BottomBar/HBoxContainer/ButtonSelectAliado1")
	var btn3: BaseButton = ingame_hud.get_node_or_null("BottomBar/HBoxContainer/ButtonSelectAliado2")
	var btn4: BaseButton = ingame_hud.get_node_or_null("BottomBar/HBoxContainer/ButtonSelectAliado3")
	var config_btn: BaseButton = ingame_hud.get_node_or_null("Configuracao")

	_setup_unit_button(btn1, "guard", "80", "Aliado Padrão (80)", "res://GameJam2026-modelos/Modelos/BaseAliado.fbx")
	_setup_unit_button(btn2, "surfer", "100", "Atirador (100)", "res://GameJam2026-modelos/Modelos/Atirador.glb")
	_setup_unit_button(btn3, "fan", "90", "Ventilador de Praia (90)", "res://assets/models/props/Ventilador.glb")
	_setup_unit_button(btn4, "solar", "120", "Refletor Solar (120)", "res://GameJam2026-modelos/Modelos/TorreNormal-colonly.glb")

	if config_btn:
		config_btn.pressed.connect(func() -> void:
			AudioManager.mark_interaction()
			GameManager.toggle_pause()
		)

func _setup_unit_button(btn: BaseButton, kind: StringName, cost_text: String, tip: String, model_path: String = "") -> void:
	if btn == null:
		return
	btn.tooltip_text = tip
	var cost_label: Label = btn.get_node_or_null("VALOR DE USO")
	if cost_label:
		cost_label.text = cost_text
	if model_path != "" and ResourceLoader.exists(model_path):
		var old_icon: Node = btn.get_node_or_null("IconPreview")
		if old_icon:
			old_icon.queue_free()
		var sv_container: SubViewportContainer = SubViewportContainer.new()
		sv_container.name = "IconPreview"
		sv_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sv_container.stretch = true
		sv_container.anchor_left = 0.08
		sv_container.anchor_top = 0.04
		sv_container.anchor_right = 0.92
		sv_container.anchor_bottom = 0.74
		btn.add_child(sv_container)
		if cost_label:
			btn.move_child(sv_container, 0)

		var sv: SubViewport = SubViewport.new()
		sv.transparent_bg = true
		sv.own_world_3d = true
		sv.size = Vector2i(128, 128)
		sv.render_target_update_mode = SubViewport.UPDATE_ONCE
		sv_container.add_child(sv)

		var light: DirectionalLight3D = DirectionalLight3D.new()
		light.rotation_degrees = Vector3(-40.0, 35.0, 0.0)
		light.light_energy = 1.4
		sv.add_child(light)

		var env_node: WorldEnvironment = WorldEnvironment.new()
		var env: Environment = Environment.new()
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.9, 0.95, 1.0)
		env.ambient_light_energy = 0.9
		env_node.environment = env
		sv.add_child(env_node)

		var holder: Node3D = Node3D.new()
		sv.add_child(holder)
		var packed: PackedScene = load(model_path) as PackedScene
		if packed != null:
			Model3DUtils.attach_normalized_model(holder, packed, 1.8, "icon")

		var cam: Camera3D = Camera3D.new()
		cam.fov = 38.0
		cam.position = Vector3(1.15, 1.35, 2.2)
		sv.add_child(cam)
		cam.look_at(Vector3(0.0, 0.85, 0.0), Vector3.UP)
		cam.current = true
	btn.pressed.connect(func() -> void:
		AudioManager.mark_interaction()
		build_tower_requested.emit(kind)
	)

func _wire_settings_menu() -> void:
	var master_slider: HSlider = settings_menu.get_node_or_null("CenterContainer/PanelContainer/MarginContainer/VBoxContainer/MasterVolumeRow/MasterSlider")
	var fullscreen_check: CheckButton = settings_menu.get_node_or_null("CenterContainer/PanelContainer/MarginContainer/VBoxContainer/FullscreenCheck")
	var back_btn: BaseButton = settings_menu.get_node_or_null("CenterContainer/PanelContainer/MarginContainer/VBoxContainer/BackButton")

	if master_slider:
		master_slider.value_changed.connect(func(val: float) -> void:
			var bus_idx: int = AudioServer.get_bus_index("Master")
			if bus_idx >= 0:
				AudioServer.set_bus_mute(bus_idx, val <= 0.01)
				AudioServer.set_bus_volume_db(bus_idx, linear_to_db(maxf(0.001, val / 100.0)))
		)
	if fullscreen_check:
		fullscreen_check.button_pressed = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		fullscreen_check.toggled.connect(func(toggled_on: bool) -> void:
			DisplayServer.window_set_mode(
				DisplayServer.WINDOW_MODE_FULLSCREEN if toggled_on else DisplayServer.WINDOW_MODE_WINDOWED
			)
		)
	if back_btn:
		back_btn.pressed.connect(func() -> void:
			AudioManager.mark_interaction()
			if GameManager.state == GameManager.RunState.PAUSED:
				GameManager.toggle_pause()
			else:
				settings_menu.visible = false
		)
	var menu_btn: BaseButton = settings_menu.get_node_or_null("CenterContainer/PanelContainer/MarginContainer/VBoxContainer/MainMenuButton")
	if menu_btn:
		menu_btn.pressed.connect(func() -> void:
			AudioManager.mark_interaction()
			GameManager.return_to_menu()
		)

func _wire_game_over() -> void:
	var retry_btn: BaseButton = game_over.get_node_or_null("CenterContainer/PanelContainer/MarginContainer/VBoxContainer/CustomButton")
	var menu_btn: BaseButton = game_over.get_node_or_null("CenterContainer/PanelContainer/MarginContainer/VBoxContainer/CustomButton2")

	if retry_btn:
		retry_btn.pressed.connect(func() -> void:
			AudioManager.mark_interaction()
			if _is_round_complete and GameManager.current_round < GameManager.ROUND_COUNT:
				var next_phase: int = GameManager.current_round + 1
				game_over.visible = false
				_pending_dialogue_action = "next_round"
				dialogue_ui.call("start_phase_dialogue", next_phase)
			else:
				GameManager.restart_game()
		)
	if menu_btn:
		menu_btn.pressed.connect(func() -> void:
			AudioManager.mark_interaction()
			GameManager.return_to_menu()
		)

func _wire_dialogue_ui() -> void:
	if dialogue_ui.has_signal("dialogue_finished"):
		dialogue_ui.connect("dialogue_finished", func() -> void:
			var action: StringName = _pending_dialogue_action
			_pending_dialogue_action = ""
			if action == "next_round":
				GameManager.next_round()
			else:
				GameManager.start_game()
		)

func _wire_popup_modal() -> void:
	var close_btn: BaseButton = popup_modal.get_node_or_null("CenterContainer/PanelContainer/MarginContainer/VBoxContainer/CloseButton")
	if close_btn:
		close_btn.pressed.connect(func() -> void:
			AudioManager.mark_interaction()
			popup_modal.visible = false
			var action: StringName = _pending_popup_action
			_pending_popup_action = ""
			if action == "start_intro_dialogue":
				_pending_dialogue_action = "start_game"
				dialogue_ui.call("start_phase_dialogue", GameManager.selected_round)
			elif action == "show_victory_screen":
				game_over.visible = true
			elif action == "close_help" and GameManager.state == GameManager.RunState.PAUSED:
				GameManager.toggle_pause()
		)

func show_popup(title_text: String, body_text: String) -> void:
	var title_lbl: Label = popup_modal.get_node_or_null("CenterContainer/PanelContainer/MarginContainer/VBoxContainer/TITULO/TitleLabel")
	var body_lbl: Label = popup_modal.get_node_or_null("CenterContainer/PanelContainer/MarginContainer/VBoxContainer/TEXTO/BodyLabel")
	if title_lbl:
		title_lbl.text = title_text
	if body_lbl:
		body_lbl.text = body_text
	popup_modal.visible = true

func _sync_visibility_with_state() -> void:
	var st: GameManager.RunState = GameManager.state
	main_menu.visible = st == GameManager.RunState.MENU
	ingame_hud.visible = st == GameManager.RunState.PLAYING or st == GameManager.RunState.PAUSED
	settings_menu.visible = st == GameManager.RunState.PAUSED
	game_over.visible = st == GameManager.RunState.VICTORY or st == GameManager.RunState.DEFEAT or st == GameManager.RunState.ROUND_COMPLETE
	if _camera_controls:
		_camera_controls.visible = st == GameManager.RunState.PLAYING
		if not _camera_controls.visible:
			_camera_drag_active = false
	if _help_button:
		_help_button.visible = st == GameManager.RunState.PLAYING or st == GameManager.RunState.PAUSED
	if st == GameManager.RunState.MENU:
		_refresh_round_selector()

func _on_state_changed(next_state: StringName) -> void:
	_is_round_complete = next_state == "round_complete"
	_sync_visibility_with_state()
	if next_state == "round_complete":
		_update_end_screen("RODADA %d CONCLUÍDA!" % GameManager.current_round, "Próxima Rodada")

func _on_round_complete(_round_number: int) -> void:
	pass

func _on_ended(victory: bool) -> void:
	_is_round_complete = false
	_sync_visibility_with_state()
	var title: String = "CELEBRAÇÃO PROTEGIDA!" if victory else "A PRAIA CAIU..."
	_update_end_screen(title, "Jogar Novamente")
	if victory:
		game_over.visible = false
		_pending_popup_action = "show_victory_screen"
		show_popup("NATAL SALVO!", "Vocês derrotaram a rainha gélida e salvaram o natal!!!")

func _update_end_screen(title_text: String, btn_text: String) -> void:
	var title_lbl: Label = game_over.get_node_or_null("CenterContainer/PanelContainer/MarginContainer/VBoxContainer/TextureButton/Label")
	var score_lbl: Label = game_over.get_node_or_null("CenterContainer/PanelContainer/MarginContainer/VBoxContainer/ScoreLabel")
	var wave_lbl: Label = game_over.get_node_or_null("CenterContainer/PanelContainer/MarginContainer/VBoxContainer/WaveLabel")
	var retry_lbl: Label = game_over.get_node_or_null("CenterContainer/PanelContainer/MarginContainer/VBoxContainer/CustomButton/Label")
	if title_lbl:
		title_lbl.text = title_text
	if score_lbl:
		score_lbl.text = "Moedas: %d  |  Base: %d" % [GameManager.coins, GameManager.lives]
	if wave_lbl:
		wave_lbl.text = "Rodada %d - Horda %d/%d" % [GameManager.current_round, GameManager.current_horde, GameManager.HORDE_COUNT]
	if retry_lbl:
		retry_lbl.text = btn_text

func _on_resources_changed(coins: int, lives: int) -> void:
	var coin_lbl: Label = ingame_hud.get_node_or_null("Control/TextureRect2/Label")
	if coin_lbl:
		coin_lbl.text = str(coins)
	var gold_lbl: Label = ingame_hud.get_node_or_null("TopBar/PanelContainer/HBoxContainer/GoldLabel")
	if gold_lbl:
		gold_lbl.text = "Ouro: %d" % coins
	var life_lbl: Label = ingame_hud.get_node_or_null("TopBar/PanelContainer/HBoxContainer/LifeLabel")
	if life_lbl:
		life_lbl.text = "Base: %d" % lives

func _on_countdown_changed(seconds_left: float) -> void:
	var whole: int = ceili(seconds_left)
	var minutes: int = whole / 60
	var seconds: int = whole % 60
	var timer_lbl: Label = ingame_hud.get_node_or_null("TopBar/PanelContainer/HBoxContainer/TimerLabel")
	if timer_lbl:
		timer_lbl.text = "%02d:%02d" % [minutes, seconds]
	var wave_lbl: Label = ingame_hud.get_node_or_null("TopBar/PanelContainer/HBoxContainer/WaveLabel")
	if wave_lbl:
		wave_lbl.text = "Rodada %d - Horda %d/%d" % [GameManager.current_round, GameManager.current_horde, GameManager.HORDE_COUNT]

func _on_horde_changed(horde: int) -> void:
	var wave_lbl: Label = ingame_hud.get_node_or_null("TopBar/PanelContainer/HBoxContainer/WaveLabel")
	if wave_lbl:
		wave_lbl.text = "Rodada %d - Horda %d/%d" % [GameManager.current_round, horde, GameManager.HORDE_COUNT]

func _create_camera_controls() -> void:
	_camera_controls = Control.new()
	_camera_controls.name = "CameraControls"
	_camera_controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_camera_controls.anchor_left = 0.0
	_camera_controls.anchor_top = 1.0
	_camera_controls.anchor_right = 0.0
	_camera_controls.anchor_bottom = 1.0
	_camera_controls.offset_left = 24.0
	_camera_controls.offset_top = -132.0
	_camera_controls.offset_right = 168.0
	_camera_controls.offset_bottom = -20.0
	add_child(_camera_controls)

	var zoom_button: Button = Button.new()
	zoom_button.name = "CameraZoomButton"
	zoom_button.text = "Zoom manual"
	zoom_button.tooltip_text = "Segure e arraste para cima ou para baixo para ajustar o zoom"
	zoom_button.focus_mode = Control.FOCUS_NONE
	zoom_button.mouse_default_cursor_shape = Control.CURSOR_MOVE
	zoom_button.position = Vector2.ZERO
	zoom_button.size = Vector2(144.0, 48.0)
	zoom_button.gui_input.connect(_on_camera_zoom_input)
	_camera_controls.add_child(zoom_button)

	_camera_drag_button = Button.new()
	_camera_drag_button.text = "Girar Câmera"
	_camera_drag_button.focus_mode = Control.FOCUS_NONE
	_camera_drag_button.mouse_default_cursor_shape = Control.CURSOR_MOVE
	_camera_drag_button.position = Vector2(0.0, 58.0)
	_camera_drag_button.size = Vector2(144.0, 48.0)
	_camera_drag_button.gui_input.connect(_on_camera_drag_input)
	_camera_controls.add_child(_camera_drag_button)

func _on_camera_drag_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		_camera_drag_active = mb.pressed
		_camera_drag_last_pos = mb.position
		_camera_drag_button.accept_event()
	elif event is InputEventMouseMotion and _camera_drag_active:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		var delta_pos: Vector2 = mm.position - _camera_drag_last_pos
		_camera_drag_last_pos = mm.position
		camera_rotate_requested.emit(delta_pos.x * 0.14, delta_pos.y * 0.09)
		_camera_drag_button.accept_event()

func _on_camera_zoom_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		_camera_drag_active = mb.pressed
		_camera_drag_last_pos = mb.position
		(_camera_controls.get_node("CameraZoomButton") as Button).accept_event()
	elif event is InputEventMouseMotion and _camera_drag_active:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		var delta_pos: Vector2 = mm.position - _camera_drag_last_pos
		_camera_drag_last_pos = mm.position
		camera_zoom_requested.emit(delta_pos.y * 0.08)
		(_camera_controls.get_node("CameraZoomButton") as Button).accept_event()

func _create_notification_stack() -> void:
	_notification_stack = VBoxContainer.new()
	_notification_stack.name = "NotificationStack"
	_notification_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notification_stack.anchor_left = 0.5
	_notification_stack.anchor_right = 0.5
	_notification_stack.offset_left = -260.0
	_notification_stack.offset_top = 66.0
	_notification_stack.offset_right = 260.0
	_notification_stack.offset_bottom = 260.0
	add_child(_notification_stack)

func show_notification(text: String, is_alert: bool = false) -> void:
	if _notification_stack == null:
		return
	var panel: PanelContainer = PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var lbl: Label = Label.new()
	lbl.text = text
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.modulate = Color(1.0, 0.75, 0.75) if is_alert else Color(1.0, 0.96, 0.72)
	panel.add_child(lbl)
	_notification_stack.add_child(panel)
	var tween: Tween = panel.create_tween()
	tween.tween_interval(3.5)
	tween.tween_property(panel, "modulate:a", 0.0, 0.5)
	tween.tween_callback(panel.queue_free)
