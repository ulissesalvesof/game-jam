class_name Enemy
extends PathFollow2D

signal reached_port(enemy: Enemy)
signal killed(enemy: Enemy)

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
var attack_left: float = 0.0

@onready var hitbox: Area2D = get_node("Hitbox") as Area2D
@onready var health_bar: ProgressBar = get_node("HealthBar") as ProgressBar
@onready var body: Sprite2D = get_node("Body") as Sprite2D
@onready var placeholder: Polygon2D = get_node("Placeholder") as Polygon2D

func _ready() -> void:
	health = max_health
	add_to_group("enemies")
	hitbox.add_to_group("enemy_hitboxes")
	health_bar.max_value = max_health
	health_bar.value = health
	placeholder.visible = body.texture == null
	_configure_visual()

func set_model_texture(texture: Texture2D) -> void:
	body.texture = texture
	placeholder.visible = texture == null

func _physics_process(delta: float) -> void:
	if dead or is_queued_for_deletion() or GameManager.state != GameManager.RunState.PLAYING:
		return
	if slow_time > 0.0:
		slow_time -= delta
	else:
		slow_factor = 1.0
	var blocker: Ally = _find_blocker()
	if blocker != null:
		attack_left = maxf(0.0, attack_left - delta)
		if attack_left <= 0.0:
			blocker.take_damage(attack_damage)
			attack_left = attack_cooldown
		return
	progress += move_speed * slow_factor * delta
	if progress_ratio >= 1.0:
		reached_port.emit(self)
		_die(false)

func _find_blocker() -> Ally:
	var nearest: Ally = null
	var nearest_distance: float = 42.0
	for node: Node in get_tree().get_nodes_in_group("allies"):
		var ally: Ally = node as Ally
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
	health_bar.value = health
	if knockback > 0.0:
		progress = maxf(0.0, progress - knockback)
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

func _flash_damage() -> void:
	body.modulate = Color(1.0, 0.25, 0.25)
	var tween: Tween = create_tween()
	tween.tween_property(body, "modulate", Color.WHITE, 0.12)

func _configure_visual() -> void:
	if enemy_type == "tank":
		body.modulate = Color(0.72, 0.88, 1.0)
		body.scale *= 1.25
		placeholder.color = Color(0.38, 0.52, 0.62)
		placeholder.scale = Vector2(1.25, 1.25)
	else:
		body.modulate = Color(0.82, 0.94, 1.0)
		placeholder.color = Color(0.78, 0.88, 1.0)
