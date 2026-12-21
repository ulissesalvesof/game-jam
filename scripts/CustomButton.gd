extends TextureButton

@export var normal_text_color: Color = Color(0.18, 0.14, 0.10, 1.0)
@export var hover_text_color: Color = Color(1.0, 1.0, 1.0, 1.0)
@export var hover_scale: Vector2 = Vector2(1.06, 1.06)
@export var anim_duration: float = 0.12

@onready var label: Label = get_node_or_null("Label")

var _tween: Tween

func _ready() -> void:
	if label != null:
		label.add_theme_color_override("font_color", normal_text_color)
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)

func _on_mouse_entered() -> void:
	pivot_offset = size / 2.0
	if label != null:
		label.add_theme_color_override("font_color", hover_text_color)
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "scale", hover_scale, anim_duration)

func _on_mouse_exited() -> void:
	pivot_offset = size / 2.0
	if label != null:
		label.add_theme_color_override("font_color", normal_text_color)
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "scale", Vector2.ONE, anim_duration)
