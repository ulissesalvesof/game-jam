extends Node

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var hud: Node = get_node_or_null("HUD")
	var world: Node = get_node_or_null("GameWorld")
	if hud != null and world != null:
		hud.build_tower_requested.connect(world._on_hud_build_requested)
		hud.camera_rotate_requested.connect(world.rotate_camera)
		hud.camera_zoom_requested.connect(world.zoom_camera)
		world.banner_requested.connect(hud.show_notification)

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		GameManager.toggle_pause()
	elif event.is_action_pressed("mute"):
		GameManager.toggle_mute()
	elif event is InputEventKey and event.pressed and not event.echo and GameManager.state == GameManager.RunState.PLAYING:
		var world: Node = get_node_or_null("GameWorld")
		if world == null:
			return
		match event.keycode:
			KEY_1:
				AudioManager.mark_interaction()
				world._on_hud_build_requested("guard")
			KEY_2:
				AudioManager.mark_interaction()
				world._on_hud_build_requested("surfer")
			KEY_3:
				AudioManager.mark_interaction()
				world._on_hud_build_requested("fan")
			KEY_4:
				AudioManager.mark_interaction()
				world._on_hud_build_requested("solar")
			KEY_ESCAPE:
				world._on_hud_build_requested("")
