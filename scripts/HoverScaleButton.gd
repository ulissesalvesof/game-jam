extends TextureButton

@export var hover_scale: Vector2 = Vector2(1.08, 1.08)
@export var anim_duration: float = 0.12

var _tween: Tween

func _ready() -> void:
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)

func _on_mouse_entered() -> void:
	pivot_offset = size / 2.0
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "scale", hover_scale, anim_duration)

func _on_mouse_exited() -> void:
	pivot_offset = size / 2.0
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "scale", Vector2.ONE, anim_duration)
