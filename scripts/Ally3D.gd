class_name Ally3D
extends Node3D

signal defeated(ally: Ally3D)

const ALLY_MODEL: PackedScene = preload("res://assets/models/characters/BaseAliado.fbx")
const GENERATOR_WARRIOR_MODEL: PackedScene = preload("res://GameJam2026-modelos/Modelos/GeradorGuerreiro.glb")
const WORLD_SCALE: float = 0.05

@export var max_health: float = 80.0
@export var move_speed: float = 52.0
@export var attack_damage: float = 24.0
@export var attack_cooldown: float = 0.8
@export var attack_range: float = 38.0
@export var reward_cost: int = 0

var lane_index: int = 0
var lane_z: float = 0.0
var health: float = 80.0
var attack_left: float = 0.0
var dead: bool = false
var ally_type: StringName = "guard"
var visual_root: Node3D
var health_fill: MeshInstance3D
var movement_time: float = 0.0
var model_base_position: Vector3 = Vector3.ZERO
var frozen_time: float = 0.0
var ice_block: MeshInstance3D

func configure(kind: StringName, lane: int, lane_position_z: float) -> void:
	ally_type = kind
	lane_index = lane
	lane_z = lane_position_z
	if kind == "surfer":
		max_health = 48.0
		move_speed = 78.0
		attack_damage = 12.0
		attack_cooldown = 0.42
		attack_range = 62.0
		reward_cost = 110
	else:
		max_health = 100.0
		move_speed = 48.0
		attack_damage = 30.0
		attack_cooldown = 0.9
		attack_range = 40.0
		reward_cost = 80

func _ready() -> void:
	health = max_health
	add_to_group("allies")
	var model: PackedScene = GENERATOR_WARRIOR_MODEL if ally_type == "guard" else ALLY_MODEL
	visual_root = Model3DUtils.attach_normalized_model(self, model, 4.2, "ally")
	_visuals_face_camera()
	model_base_position = visual_root.position
	_create_base_marker()
	_create_health_bar()
	_update_health_bar()

func _visuals_face_camera() -> void:
	if visual_root == null:
		return
	var camera_position: Vector3 = get_viewport().get_camera_3d().global_position
	visual_root.look_at(Vector3(camera_position.x, visual_root.global_position.y, camera_position.z), Vector3.UP)
	visual_root.rotate_y(PI)
	visual_root.rotate_y(deg_to_rad(-90.0))
	visual_root.rotate_y(PI)

func _physics_process(delta: float) -> void:
	if dead or GameManager.state != GameManager.RunState.PLAYING:
		return
	if frozen_time > 0.0:
		frozen_time = maxf(0.0, frozen_time - delta)
		if ice_block != null:
			ice_block.visible = frozen_time > 0.0
		return
	attack_left = maxf(0.0, attack_left - delta)
	var target: Enemy3D = _find_target()
	if target == null:
		global_position.x = minf(28.0, global_position.x + move_speed * WORLD_SCALE * delta)
		if global_position.x >= 28.0:
			dead = true
			defeated.emit(self)
			queue_free()
			return
		_update_movement_animation(delta, true)
		return
	if global_position.distance_to(target.global_position) > attack_range * WORLD_SCALE:
		global_position.x = minf(target.global_position.x - attack_range * WORLD_SCALE,
			global_position.x + move_speed * WORLD_SCALE * delta)
		_update_movement_animation(delta, true)
	elif attack_left <= 0.0:
		target.take_damage(attack_damage)
		attack_left = attack_cooldown
		_update_movement_animation(delta, false)
	else:
		_update_movement_animation(delta, false)

func _update_movement_animation(delta: float, moving: bool) -> void:
	if visual_root == null:
		return
	if moving:
		movement_time += delta * (move_speed / 12.0)
	else:
		movement_time = move_thick(movement_time, 0.0, delta * 8.0)
	var stride: float = sin(movement_time) if moving else 0.0
	visual_root.position = model_base_position + Vector3(0.0, absf(stride) * 0.10, 0.0)
	visual_root.rotation.z = stride * 0.035

func move_thick(value: float, target: float, amount: float) -> float:
	if value < target:
		return minf(value + amount, target)
	if value > target:
		return maxf(value - amount, target)
	return target

func _find_target() -> Enemy3D:
	var best: Enemy3D
	var best_distance: float = INF
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		var enemy: Enemy3D = node as Enemy3D
		if enemy == null or enemy.dead or enemy.is_queued_for_deletion() or enemy.lane_index != lane_index:
			continue
		if enemy.global_position.x < global_position.x - attack_range * WORLD_SCALE:
			continue
		var distance: float = global_position.distance_to(enemy.global_position)
		if distance < best_distance:
			best = enemy
			best_distance = distance
	return best

func freeze(duration: float) -> void:
	if dead:
		return
	frozen_time = maxf(frozen_time, duration)
	if ice_block == null:
		ice_block = MeshInstance3D.new()
		ice_block.name = "IceBlock"
		var mesh: BoxMesh = BoxMesh.new()
		mesh.size = Vector3(1.8, 3.2, 1.8)
		ice_block.mesh = mesh
		ice_block.position = Vector3(0.0, 1.6, 0.0)
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_color = Color(0.55, 0.88, 1.0, 0.55)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ice_block.material_override = mat
		add_child(ice_block)
	ice_block.visible = true

func take_damage(amount: float) -> void:
	if dead or is_queued_for_deletion():
		return
	health = maxf(0.0, health - amount)
	_update_health_bar()
	if health <= 0.0:
		dead = true
		defeated.emit(self)
		queue_free()

func _create_base_marker() -> void:
	var marker: MeshInstance3D = MeshInstance3D.new()
	marker.name = "TeamMarker"
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = 0.75
	mesh.bottom_radius = 0.75
	mesh.height = 0.08
	marker.mesh = mesh
	marker.position.y = 0.04
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = Color(1.0, 0.54, 0.18) if ally_type == "surfer" else Color(1.0, 0.82, 0.24)
	marker.material_override = material
	add_child(marker)

func _create_health_bar() -> void:
	var bar_root: Node3D = Node3D.new()
	bar_root.name = "HealthBar"
	bar_root.position = Vector3(0.0, 2.85, 0.0)
	add_child(bar_root)
	var background: MeshInstance3D = _make_bar_segment(Color(0.12, 0.08, 0.12), Vector3(1.35, 0.12, 0.08))
	bar_root.add_child(background)
	health_fill = _make_bar_segment(Color(0.25, 0.9, 0.38), Vector3(1.25, 0.09, 0.1))
	health_fill.position.z = -0.01
	bar_root.add_child(health_fill)

func _make_bar_segment(color: Color, size: Vector3) -> MeshInstance3D:
	var segment: MeshInstance3D = MeshInstance3D.new()
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	segment.mesh = mesh
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	segment.material_override = material
	return segment

func _update_health_bar() -> void:
	if health_fill == null:
		return
	var ratio: float = clampf(health / maxf(max_health, 0.001), 0.0, 1.0)
	var mesh: BoxMesh = health_fill.mesh as BoxMesh
	mesh.size.x = 1.25 * ratio
	health_fill.position.x = -0.625 * (1.0 - ratio)
	var material: StandardMaterial3D = health_fill.material_override as StandardMaterial3D
	material.albedo_color = Color(0.25, 0.9, 0.38).lerp(Color(1.0, 0.25, 0.18), 1.0 - ratio)
