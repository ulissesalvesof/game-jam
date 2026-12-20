class_name ModelSpriteRenderer
extends Node

const ENEMY_MODEL: PackedScene = preload("res://assets/models/BaseEnemy.fbx")
const ALLY_MODEL: PackedScene = preload("res://assets/models/BaseAliado.fbx")

const VIEW_SIZE: Vector2i = Vector2i(160, 192)

var enemy_viewport: SubViewport
var ally_viewport: SubViewport

func _ready() -> void:
	enemy_viewport = _create_model_view(ENEMY_MODEL, "EnemyRender")
	ally_viewport = _create_model_view(ALLY_MODEL, "AllyRender")

func get_enemy_texture() -> Texture2D:
	return enemy_viewport.get_texture() if enemy_viewport != null else null

func get_ally_texture() -> Texture2D:
	return ally_viewport.get_texture() if ally_viewport != null else null

func _create_model_view(model_scene: PackedScene, view_name: StringName) -> SubViewport:
	var viewport: SubViewport = SubViewport.new()
	viewport.name = view_name
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)

	var environment: Environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.0, 0.0, 0.0, 0.0)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(1.0, 0.91, 0.76)
	environment.ambient_light_energy = 1.0
	var world_environment: WorldEnvironment = WorldEnvironment.new()
	world_environment.environment = environment
	viewport.add_child(world_environment)

	var key_light: DirectionalLight3D = DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-32.0, -28.0, 0.0)
	key_light.light_energy = 1.5
	viewport.add_child(key_light)

	var model_root: Node3D = Node3D.new()
	model_root.name = "ModelRoot"
	viewport.add_child(model_root)
	var model: Node = model_scene.instantiate()
	model_root.add_child(model)

	var camera: Camera3D = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.current = true
	viewport.add_child(camera)
	_fit_camera(camera, model_root)
	_play_default_animation(model_root)
	return viewport

func _fit_camera(camera: Camera3D, model_root: Node3D) -> void:
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(model_root, meshes)
	if meshes.is_empty():
		camera.position = Vector3(0.0, 1.0, 4.0)
		camera.look_at(Vector3.ZERO, Vector3.UP)
		camera.size = 2.5
		return

	var first_mesh: MeshInstance3D = meshes[0]
	if first_mesh.mesh == null:
		camera.position = Vector3(0.0, 1.0, 4.0)
		camera.look_at(Vector3.ZERO, Vector3.UP)
		camera.size = 2.5
		return

	var bounds: AABB = _get_world_bounds(first_mesh)
	for index: int in range(1, meshes.size()):
		var mesh_instance: MeshInstance3D = meshes[index]
		if mesh_instance.mesh != null:
			bounds = bounds.merge(_get_world_bounds(mesh_instance))

	var center: Vector3 = bounds.get_center()
	var width: float = maxf(bounds.size.x, 0.1)
	var height: float = maxf(bounds.size.y, 0.1)
	var depth: float = maxf(bounds.size.z, 0.1)
	var vertical_fov: float = maxf(height, width * float(VIEW_SIZE.y) / float(VIEW_SIZE.x)) * 1.25
	camera.size = vertical_fov
	camera.position = center + Vector3(0.0, 0.0, depth + vertical_fov * 2.0)
	camera.look_at(center, Vector3.UP)

func _get_world_bounds(mesh_instance: MeshInstance3D) -> AABB:
	var local_bounds: AABB = mesh_instance.mesh.get_aabb()
	var local_end: Vector3 = local_bounds.position + local_bounds.size
	var transformed_bounds: AABB = AABB()
	var first_point: bool = true
	for x: float in [local_bounds.position.x, local_end.x]:
		for y: float in [local_bounds.position.y, local_end.y]:
			for z: float in [local_bounds.position.z, local_end.z]:
				var world_point: Vector3 = mesh_instance.global_transform * Vector3(x, y, z)
				if first_point:
					transformed_bounds = AABB(world_point, Vector3.ZERO)
					first_point = false
				else:
					transformed_bounds = transformed_bounds.expand(world_point)
	return transformed_bounds

func _collect_meshes(node: Node, result: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		result.append(node as MeshInstance3D)
	for child: Node in node.get_children():
		_collect_meshes(child, result)

func _play_default_animation(node: Node) -> void:
	if node is AnimationPlayer:
		var player: AnimationPlayer = node as AnimationPlayer
		var animations: PackedStringArray = player.get_animation_list()
		if not animations.is_empty():
			player.play(animations[0])
	for child: Node in node.get_children():
		_play_default_animation(child)
