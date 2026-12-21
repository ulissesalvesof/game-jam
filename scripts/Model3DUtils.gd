class_name Model3DUtils
extends RefCounted

const COLORMAP: Texture2D = preload("res://assets/models/Textures/colormap.png")

static func attach_normalized_model(parent: Node3D, packed_scene: PackedScene, target_height: float,
		model_role: StringName = "neutral") -> Node3D:
	var visual_root: Node3D = Node3D.new()
	visual_root.name = "Model"
	parent.add_child(visual_root)
	visual_root.add_child(packed_scene.instantiate())

	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(visual_root, meshes)
	_apply_missing_texture_fallbacks(meshes)
	var bounds: AABB = _get_bounds(visual_root, meshes)
	if bounds.size.y > 0.001:
		var model_scale: float = target_height / bounds.size.y
		var center: Vector3 = bounds.get_center()
		visual_root.scale = Vector3.ONE * model_scale
		visual_root.position = Vector3(-center.x, -bounds.position.y, -center.z) * model_scale
	_play_default_animation(visual_root)
	return visual_root

static func _apply_missing_texture_fallbacks(meshes: Array[MeshInstance3D]) -> void:
	for mesh_instance: MeshInstance3D in meshes:
		if mesh_instance.mesh == null:
			continue
		if _has_valid_texture(mesh_instance):
			continue
		var fallback: StandardMaterial3D = StandardMaterial3D.new()
		fallback.albedo_texture = COLORMAP
		fallback.albedo_color = Color.WHITE
		fallback.roughness = 0.82
		fallback.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		mesh_instance.material_override = fallback

static func _has_valid_texture(mesh_instance: MeshInstance3D) -> bool:
	var surface_count: int = mesh_instance.mesh.get_surface_count()
	for i: int in range(surface_count):
		var mat: Material = mesh_instance.get_active_material(i)
		if mat is BaseMaterial3D and (mat as BaseMaterial3D).albedo_texture != null:
			return true
		if mat is ShaderMaterial:
			return true
	return false

static func _get_bounds(root: Node3D, meshes: Array[MeshInstance3D]) -> AABB:
	var bounds: AABB = AABB()
	var has_bounds: bool = false
	var inverse_root: Transform3D = root.global_transform.affine_inverse()
	for mesh_instance: MeshInstance3D in meshes:
		if mesh_instance.mesh == null:
			continue
		var mesh_bounds: AABB = mesh_instance.mesh.get_aabb()
		var mesh_end: Vector3 = mesh_bounds.position + mesh_bounds.size
		var mesh_transform: Transform3D = inverse_root * mesh_instance.global_transform
		for x: float in [mesh_bounds.position.x, mesh_end.x]:
			for y: float in [mesh_bounds.position.y, mesh_end.y]:
				for z: float in [mesh_bounds.position.z, mesh_end.z]:
					var point: Vector3 = mesh_transform * Vector3(x, y, z)
					if has_bounds:
						bounds = bounds.expand(point)
					else:
						bounds = AABB(point, Vector3.ZERO)
						has_bounds = true
	return bounds

static func _collect_meshes(node: Node, result: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		result.append(node as MeshInstance3D)
	for child: Node in node.get_children():
		_collect_meshes(child, result)

static func _play_default_animation(node: Node) -> void:
	if node is AnimationPlayer:
		var player: AnimationPlayer = node as AnimationPlayer
		var animations: PackedStringArray = player.get_animation_list()
		if not animations.is_empty():
			player.play(animations[0])
	for child: Node in node.get_children():
		_play_default_animation(child)
