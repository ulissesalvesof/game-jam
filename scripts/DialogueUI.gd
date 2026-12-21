extends Control

signal dialogue_finished

@export var dialogos_fase_1: Array[DialogueLine] = []
@export var dialogos_fase_2: Array[DialogueLine] = []
@export var dialogos_fase_3: Array[DialogueLine] = []
@export var dialogos_fase_4: Array[DialogueLine] = []
@export var dialogos_fase_5: Array[DialogueLine] = []

@onready var portrait_rect: TextureRect = $MarginContainer/DialoguePanel/InnerMargin/HBoxContainer/PortraitRect
@onready var speaker_label: Label = $MarginContainer/DialoguePanel/InnerMargin/HBoxContainer/TextVBox/SpeakerLabel
@onready var dialogue_label: Label = $MarginContainer/DialoguePanel/InnerMargin/HBoxContainer/TextVBox/TextureRect/DialogueLabel

var _active_lines: Array[DialogueLine] = []
var _current_index: int = 0
var _active: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func start_dialogue() -> void:
	start_phase_dialogue(1)

func start_phase_dialogue(phase: int) -> void:
	match phase:
		1:
			_active_lines = dialogos_fase_1
		2:
			_active_lines = dialogos_fase_2
		3:
			_active_lines = dialogos_fase_3
		4:
			_active_lines = dialogos_fase_4
		5:
			_active_lines = dialogos_fase_5
		_:
			_active_lines = []

	if _active_lines.is_empty():
		visible = false
		_active = false
		dialogue_finished.emit()
		return
	_current_index = 0
	_active = true
	visible = true
	_show_current_line()

func _show_current_line() -> void:
	var line: DialogueLine = _active_lines[_current_index]
	if line == null:
		_advance()
		return
	if portrait_rect and line.imagem != null:
		portrait_rect.texture = line.imagem
	if speaker_label:
		speaker_label.text = line.nome
	if dialogue_label:
		dialogue_label.text = line.fala

func _input(event: InputEvent) -> void:
	if not _active or not visible:
		return
	var should_advance: bool = false
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			should_advance = true
	elif event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.pressed and not key_ev.echo and (key_ev.keycode == KEY_SPACE or key_ev.keycode == KEY_ENTER or key_ev.keycode == KEY_KP_ENTER):
			should_advance = true
	if should_advance:
		get_viewport().set_input_as_handled()
		_advance()

func _advance() -> void:
	_current_index += 1
	if _current_index >= _active_lines.size():
		_active = false
		visible = false
		dialogue_finished.emit()
	else:
		_show_current_line()
