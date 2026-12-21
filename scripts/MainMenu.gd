extends Control

@onready var background: ColorRect = $Background
@onready var play_button: Button = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/PlayButton
@onready var settings_button: Button = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/SettingsButton
@onready var quit_button: Button = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/QuitButton

@export var default_bg_color: Color = Color(0.11, 0.13, 0.18, 1.0)
@export var play_hover_color: Color = Color(0.12, 0.25, 0.22, 1.0)
@export var settings_hover_color: Color = Color(0.16, 0.18, 0.28, 1.0)
@export var quit_hover_color: Color = Color(0.26, 0.12, 0.14, 1.0)

var _tween: Tween

func _ready() -> void:
	background.color = default_bg_color
	play_button.mouse_entered.connect(_on_hover.bind(play_hover_color))
	play_button.mouse_exited.connect(_on_hover.bind(default_bg_color))
	settings_button.mouse_entered.connect(_on_hover.bind(settings_hover_color))
	settings_button.mouse_exited.connect(_on_hover.bind(default_bg_color))
	quit_button.mouse_entered.connect(_on_hover.bind(quit_hover_color))
	quit_button.mouse_exited.connect(_on_hover.bind(default_bg_color))

func _on_hover(target_color: Color) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(background, "color", target_color, 0.25)
