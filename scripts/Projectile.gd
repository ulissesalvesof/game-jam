extends Area2D

var target: Node2D
var damage: float = 12.0
var speed: float = 520.0
var slow_factor: float = 1.0
var slow_duration: float = 0.0
var knockback: float = 0.0
var has_hit: bool = false

@onready var visual: Polygon2D = get_node("Visual") as Polygon2D

func setup(projectile_target: Node2D, projectile_damage: float, projectile_speed: float,
		projectile_slow: float = 1.0, projectile_slow_duration: float = 0.0,
		projectile_knockback: float = 0.0) -> void:
	target = projectile_target
	damage = projectile_damage
	speed = projectile_speed
	slow_factor = projectile_slow
	slow_duration = projectile_slow_duration
	knockback = projectile_knockback

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)

func _physics_process(delta: float) -> void:
	if has_hit or GameManager.state != GameManager.RunState.PLAYING:
		return
	if not is_instance_valid(target) or target.is_queued_for_deletion():
		queue_free()
		return
	var direction: Vector2 = target.global_position - global_position
	if direction.length() <= speed * delta + 8.0:
		_apply_hit(target)
		return
	global_position += direction.normalized() * speed * delta

func _on_body_entered(body: Node) -> void:
	_try_apply_hit(body)

func _on_area_entered(area: Area2D) -> void:
	_try_apply_hit(area)

func _try_apply_hit(node: Node) -> void:
	if has_hit:
		return
	var enemy: Enemy = node as Enemy
	if enemy == null and node.get_parent() is Enemy:
		enemy = node.get_parent() as Enemy
	if enemy != null:
		_apply_hit(enemy)

func _apply_hit(node: Node) -> void:
	if has_hit:
		return
	var enemy: Enemy = node as Enemy
	if enemy == null and node.get_parent() is Enemy:
		enemy = node.get_parent() as Enemy
	if enemy == null or enemy.dead or enemy.is_queued_for_deletion():
		queue_free()
		return
	has_hit = true
	enemy.take_damage(damage, knockback, slow_factor, slow_duration)
	queue_free()
