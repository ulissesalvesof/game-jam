class_name Projectile3D
extends Node3D

const WORLD_SCALE: float = 0.05

var target: Enemy3D
var damage: float = 12.0
var speed: float = 520.0
var slow_factor: float = 1.0
var slow_duration: float = 0.0
var knockback: float = 0.0
var has_hit: bool = false
var projectile_color: Color = Color(1.0, 0.82, 0.2)

func setup(projectile_target: Enemy3D, projectile_damage: float, projectile_speed: float,
		projectile_slow: float = 1.0, projectile_slow_duration: float = 0.0,
		projectile_knockback: float = 0.0, color: Color = Color(1.0, 0.82, 0.2)) -> void:
	target = projectile_target
	damage = projectile_damage
	speed = projectile_speed
	slow_factor = projectile_slow
	slow_duration = projectile_slow_duration
	knockback = projectile_knockback
	projectile_color = color

func _ready() -> void:
	var visual: MeshInstance3D = MeshInstance3D.new()
	visual.name = "Visual"
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = 0.22
	mesh.height = 0.44
	visual.mesh = mesh
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = projectile_color
	material.emission_enabled = true
	material.emission = projectile_color
	visual.material_override = material
	add_child(visual)

func _physics_process(delta: float) -> void:
	if has_hit or GameManager.state != GameManager.RunState.PLAYING:
		return
	if not is_instance_valid(target) or target.is_queued_for_deletion():
		queue_free()
		return
	var target_position: Vector3 = target.global_position + Vector3(0.0, 1.0, 0.0)
	var direction: Vector3 = target_position - global_position
	if direction.length() <= speed * WORLD_SCALE * delta + 0.35:
		_apply_hit()
		return
	global_position += direction.normalized() * speed * WORLD_SCALE * delta

func _apply_hit() -> void:
	if has_hit:
		return
	if not is_instance_valid(target) or target.dead or target.is_queued_for_deletion():
		queue_free()
		return
	has_hit = true
	var final_damage: float = damage
	var melted: bool = slow_duration <= 0.0 and target.slow_time > 0.0
	if melted:
		final_damage *= 1.25
	target.take_damage(final_damage, knockback, slow_factor, slow_duration)
	if melted:
		target._spawn_floating_text("Derreteu!", Color(1.0, 0.58, 0.15), 28, 0.7, 1.8)
	queue_free()
