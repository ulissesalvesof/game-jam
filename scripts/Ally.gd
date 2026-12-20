class_name Ally
extends Node2D

signal defeated(ally: Ally)

@export var max_health: float = 80.0
@export var move_speed: float = 52.0
@export var attack_damage: float = 24.0
@export var attack_cooldown: float = 0.8
@export var attack_range: float = 38.0
@export var reward_cost: int = 0

var lane_index: int = 0
var health: float = 80.0
var attack_left: float = 0.0
var dead: bool = false
var ally_type: StringName = "guard"

@onready var body: Sprite2D = get_node("Body") as Sprite2D
@onready var placeholder: Polygon2D = get_node("Placeholder") as Polygon2D
@onready var health_bar: ProgressBar = get_node("HealthBar") as ProgressBar

func configure(kind: StringName, lane: int) -> void:
	ally_type = kind
	lane_index = lane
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
	health_bar.max_value = max_health
	health_bar.value = health
	add_to_group("allies")
	placeholder.visible = body.texture == null
	_update_look()

func set_model_texture(texture: Texture2D) -> void:
	body.texture = texture
	placeholder.visible = texture == null

func _physics_process(delta: float) -> void:
	if dead or GameManager.state != GameManager.RunState.PLAYING:
		return
	attack_left = maxf(0.0, attack_left - delta)
	var target: Enemy = _find_target()
	if target == null:
		global_position.x = minf(1160.0, global_position.x + move_speed * delta)
		return
	if global_position.distance_to(target.global_position) > attack_range:
		global_position.x = minf(target.global_position.x - attack_range, global_position.x + move_speed * delta)
	elif attack_left <= 0.0:
		target.take_damage(attack_damage)
		attack_left = attack_cooldown

func _find_target() -> Enemy:
	var best: Enemy = null
	var best_distance: float = INF
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		var enemy: Enemy = node as Enemy
		if enemy == null or enemy.dead or enemy.is_queued_for_deletion() or enemy.lane_index != lane_index:
			continue
		if enemy.global_position.x < global_position.x - attack_range:
			continue
		var distance: float = absf(enemy.global_position.x - global_position.x)
		if distance < best_distance:
			best = enemy
			best_distance = distance
	return best

func take_damage(amount: float) -> void:
	if dead or is_queued_for_deletion():
		return
	health = maxf(0.0, health - amount)
	health_bar.value = health
	body.modulate = Color(1.0, 0.3, 0.3)
	var tween: Tween = create_tween()
	tween.tween_property(body, "modulate", Color.WHITE, 0.12)
	if health <= 0.0:
		dead = true
		defeated.emit(self)
		queue_free()

func _update_look() -> void:
	if ally_type == "surfer":
		body.modulate = Color(1.0, 0.72, 0.4)
		placeholder.color = Color(1.0, 0.62, 0.22)
		body.rotation = -0.12
	else:
		body.modulate = Color(1.0, 0.9, 0.62)
		placeholder.color = Color(0.95, 0.82, 0.28)
