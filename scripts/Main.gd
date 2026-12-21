extends Node

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var hud: Node = get_node_or_null("HUD")
	var world: Node = get_node_or_null("GameWorld")
	if hud != null and world != null:
		hud.build_tower_requested.connect(world._on_hud_build_requested)
		hud.camera_rotate_requested.connect(world.rotate_camera)
		world.banner_requested.connect(hud.show_notification)

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		GameManager.toggle_pause()
	elif event.is_action_pressed("mute"):
		GameManager.toggle_mute()
