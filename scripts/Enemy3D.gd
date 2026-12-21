class_name Enemy3D
extends Node3D

signal reached_port(enemy: Enemy3D)
signal killed(enemy: Enemy3D)
signal boss_phase_triggered(boss: Enemy3D)

const ENEMY_MODEL: PackedScene = preload("res://assets/models/characters/BaseEnemy.fbx")
const SNOWMAN_MODEL: PackedScene = preload("res://GameJam2026-modelos/Modelos/BonecoDeNeve.glb")
const SNOWMAN_HAT_MODEL: PackedScene = preload("res://GameJam2026-modelos/Modelos/BonecoDeNeveCartola.glb")
const SNOWMAN_SCARF_MODEL: PackedScene = preload("res://GameJam2026-modelos/Modelos/BonecoDeNeveCartolaCachecol.glb")
const SNOWMAN_RUNNER_MODEL: PackedScene = preload("res://GameJam2026-modelos/Modelos/BonecoDeNeveCorredor.glb")
const QUEEN_MODEL: PackedScene = preload("res://GameJam2026-modelos/Modelos/Rainha.glb")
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
var model_base_scale: Vector3 = Vector3.ONE
var hit_tween: Tween
var enemy_variant: StringName = "snowman"
var boss_phase_done: bool = false
var slow_indicator: MeshInstance3D
var runner_wheel: Node3D

func _ready() -> void:
	health = max_health
	add_to_group("enemies")
	var model: PackedScene = SNOWMAN_MODEL
	if enemy_type == "boss":
		model = QUEEN_MODEL
	elif enemy_type == "tank":
		model = SNOWMAN_SCARF_MODEL if enemy_variant == "scarf" else SNOWMAN_HAT_MODEL
	elif enemy_variant == "runner":
		model = SNOWMAN_RUNNER_MODEL
	elif enemy_variant == "snowman":
		model = SNOWMAN_MODEL
	visual_root = Model3DUtils.attach_normalized_model(self, model, 4.1 if enemy_type != "boss" else 5.8, "enemy")
	_visuals_face_camera()
	model_base_position = visual_root.position
	if enemy_type == "tank":
		visual_root.scale *= 1.16
	model_base_scale = visual_root.scale
	_create_health_bar()
	_create_slow_indicator()
	_update_health_bar()
	if enemy_variant == "runner":
		runner_wheel = visual_root.find_child("Cylinder.008", true, false) as Node3D
		if runner_wheel == null:
			runner_wheel = visual_root.find_child("Cylinder_008", true, false) as Node3D

func _visuals_face_camera() -> void:
	if visual_root == null:
		return
	# De frente para a lane (-X)
	visual_root.rotation = Vector3(0.0, -PI * 0.5, 0.0)

func _physics_process(delta: float) -> void:
	if dead or is_queued_for_deletion() or GameManager.state != GameManager.RunState.PLAYING:
		return
	if slow_time > 0.0:
		slow_time -= delta
	else:
		slow_factor = 1.0
	if slow_indicator != null:
		slow_indicator.visible = slow_time > 0.0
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
	if runner_wheel != null:
		runner_wheel.rotate_z(delta * 10.0 * slow_factor)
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
	AudioManager.play_tone(320.0, 0.05, -16.0)
	_spawn_floating_text("-%d" % maxi(1, int(round(amount))), Color(0.7, 0.92, 1.0) if new_slow_factor < 1.0 else Color(1.0, 0.95, 0.78), 26, 0.5)
	if enemy_type == "boss" and not boss_phase_done and health > 0.0 and health <= max_health * 0.5:
		boss_phase_done = true
		boss_phase_triggered.emit(self)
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
		AudioManager.play_tone(780.0, 0.09, -12.0)
		_spawn_floating_text("+%d" % reward, Color(1.0, 0.86, 0.25), 34, 0.85, 1.8)
		killed.emit(self)
		GameManager.add_coins(reward)
	queue_free()

func _spawn_floating_text(text: String, color: Color, font_size: int = 28, duration: float = 0.65, rise_height: float = 1.2) -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	var label: Label3D = Label3D.new()
	label.text = text
	label.font_size = font_size
	label.pixel_size = 0.028
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.modulate = color
	label.outline_size = 6
	label.outline_modulate = Color(0.06, 0.08, 0.1, 0.9)
	parent_node.add_child(label)
	label.global_position = global_position + Vector3(randf_range(-0.35, 0.35), 2.9, randf_range(-0.2, 0.2))
	var tween: Tween = label.create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "global_position:y", label.global_position.y + rise_height, duration)
	tween.tween_property(label, "modulate:a", 0.0, duration).set_delay(duration * 0.3)
	tween.chain().tween_callback(label.queue_free)

func _create_slow_indicator() -> void:
	slow_indicator = MeshInstance3D.new()
	slow_indicator.name = "SlowIndicator"
	var ring: TorusMesh = TorusMesh.new()
	ring.inner_radius = 0.72
	ring.outer_radius = 0.96
	slow_indicator.mesh = ring
	slow_indicator.position = Vector3(0.0, 0.14, 0.0)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.45, 0.85, 1.0, 0.75)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	slow_indicator.material_override = mat
	slow_indicator.visible = false
	add_child(slow_indicator)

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
	if hit_tween != null and hit_tween.is_valid():
		hit_tween.kill()
	visual_root.scale = model_base_scale * 1.12
	hit_tween = create_tween()
	hit_tween.tween_property(visual_root, "scale", model_base_scale, 0.11)
