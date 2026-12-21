class_name Enemy3D
extends Node3D

signal reached_port(enemy: Enemy3D)
signal killed(enemy: Enemy3D)

const ENEMY_MODEL: PackedScene = preload("res://assets/models/characters/BaseEnemy.fbx")
const WORLD_SCALE: float = 0.05

@export var max_health: float = 40.0
@export var move_speed: float = 62.0
@export var reward: int = 18
@export var base_damage: int = 1
@export var enemy_type: StringName = "fast"
@export var attack_damage: float = 12.0
@export var attack_cooldown: float = 0.9

var health: float = 40.0
var dead: bool = false
var slow_factor: float = 1.0
var slow_time: float = 0.0
var lane_index: int = 0
var lane_z: float = 0.0
var progress: float = 0.0
var attack_left: float = 0.0
var visual_root: Node3D
var health_fill: MeshInstance3D
var movement_time: float = 0.0
var model_base_position: Vector3 = Vector3.ZERO

func _ready() -> void:
	health = max_health
	add_to_group("enemies")
	visual_root = Model3DUtils.attach_normalized_model(self, ENEMY_MODEL, 4.1, "enemy")
	_visuals_face_camera()
	model_base_position = visual_root.position
	if enemy_type == "tank":
		visual_root.scale *= 1.16
	_create_health_bar()
	_update_health_bar()

func _visuals_face_camera() -> void:
	if visual_root == null:
		return
	var camera_position: Vector3 = get_viewport().get_camera_3d().global_position
	visual_root.look_at(Vector3(camera_position.x, visual_root.global_position.y, camera_position.z), Vector3.UP)
	visual_root.rotate_y(PI)
	visual_root.rotate_y(deg_to_rad(-90.0))

func _physics_process(delta: float) -> void:
	if dead or is_queued_for_deletion() or GameManager.state != GameManager.RunState.PLAYING:
		return
	if slow_time > 0.0:
		slow_time -= delta
	else:
		slow_factor = 1.0
	var blocker: Ally3D = _find_blocker()
	if blocker != null:
		_update_movement_animation(delta, false)
		attack_left = maxf(0.0, attack_left - delta)
		if attack_left <= 0.0:
			blocker.take_damage(attack_damage)
			attack_left = attack_cooldown
		return
	progress += move_speed * WORLD_SCALE * slow_factor * delta
	global_position.x = 30.0 - progress
	_update_movement_animation(delta, true)
	if global_position.x <= -30.0:
		reached_port.emit(self)
		_die(false)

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

func _find_blocker() -> Ally3D:
	var nearest: Ally3D
	var nearest_distance: float = 2.1
	for node: Node in get_tree().get_nodes_in_group("allies"):
		var ally: Ally3D = node as Ally3D
		if ally == null or ally.dead or ally.is_queued_for_deletion() or ally.lane_index != lane_index:
			continue
		var horizontal_distance: float = global_position.x - ally.global_position.x
		if horizontal_distance < 0.0:
			continue
		if horizontal_distance <= nearest_distance:
			nearest = ally
			nearest_distance = horizontal_distance
	return nearest

func take_damage(amount: float, knockback: float = 0.0, new_slow_factor: float = 1.0, slow_duration: float = 0.0) -> void:
	if dead or is_queued_for_deletion():
		return
	health = maxf(0.0, health - amount)
	_update_health_bar()
	if knockback > 0.0:
		progress = maxf(0.0, progress - knockback * WORLD_SCALE)
		global_position.x = 30.0 - progress
	if new_slow_factor < 1.0:
		slow_factor = minf(slow_factor, new_slow_factor)
		slow_time = maxf(slow_time, slow_duration)
	_flash_damage()
	if health <= 0.0:
		_die(true)

func apply_slow(factor: float, duration: float) -> void:
	if dead:
		return
	slow_factor = minf(slow_factor, factor)
	slow_time = maxf(slow_time, duration)

func _die(gave_reward: bool) -> void:
	if dead:
		return
	dead = true
	if gave_reward:
		killed.emit(self)
		GameManager.add_coins(reward)
	queue_free()

func _create_health_bar() -> void:
	var bar_root: Node3D = Node3D.new()
	bar_root.name = "HealthBar"
	bar_root.position = Vector3(0.0, 2.7, 0.0)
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

func _flash_damage() -> void:
	if visual_root == null:
		return
	var base_scale: Vector3 = visual_root.scale
	var tween: Tween = create_tween()
	tween.tween_property(visual_root, "scale", base_scale * 1.08, 0.06)
	tween.tween_property(visual_root, "scale", base_scale, 0.09)
