class_name Tower
extends Area2D

signal tower_clicked(tower: Tower)
signal tower_sold(tower: Tower)

@export var tower_data: TowerData

var level: int = 1
var cooldown_left: float = 0.0
var spent_cost: int = 0
var tower_kind: StringName = "solar"

@onready var range_shape: CollisionShape2D = get_node("RangeShape") as CollisionShape2D
@onready var body_visual: Polygon2D = get_node("BodyVisual") as Polygon2D
@onready var muzzle: Marker2D = get_node("Muzzle") as Marker2D
@onready var range_preview: Polygon2D = get_node("RangePreview") as Polygon2D

func _ready() -> void:
	input_pickable = true
	add_to_group("towers")
	input_event.connect(_on_input_event)
	mouse_entered.connect(_show_range)
	mouse_exited.connect(_hide_range)
	spent_cost = tower_data.cost if tower_data != null else 100
	_update_visual()
	_hide_range()

func configure(data: TowerData, kind: StringName) -> void:
	tower_data = data
	tower_kind = kind
	spent_cost = data.cost

func _physics_process(delta: float) -> void:
	if GameManager.state != GameManager.RunState.PLAYING:
		return
	cooldown_left = maxf(0.0, cooldown_left - delta)
	if cooldown_left > 0.0:
		return
	var target: Enemy = _find_target()
	if target == null:
		return
	body_visual.look_at(target.global_position)
	_fire(target)
	cooldown_left = tower_data.cooldown / (1.0 + (level - 1) * 0.25)

func _find_target() -> Enemy:
	var best: Enemy = null
	var best_progress: float = -1.0
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		var enemy: Enemy = node as Enemy
		if enemy == null or enemy.dead or enemy.is_queued_for_deletion():
			continue
		if enemy.global_position.distance_to(global_position) <= tower_data.range_radius * (1.0 + (level - 1) * 0.12):
			if enemy.progress > best_progress:
				best = enemy
				best_progress = enemy.progress
	return best

func _fire(target: Enemy) -> void:
	var projectile_scene: PackedScene = load("res://scenes/Projectile.tscn")
	var projectile: Area2D = projectile_scene.instantiate() as Area2D
	get_tree().get_root().get_node("Main/GameWorld/Projectiles").add_child(projectile)
	projectile.global_position = muzzle.global_position
	projectile.call("setup", target, tower_data.damage * (1.0 + (level - 1) * 0.35),
		tower_data.projectile_speed, tower_data.slow_factor,
		tower_data.slow_duration, tower_data.knockback)

func try_upgrade() -> bool:
	if tower_data == null or level >= 3:
		return false
	if not GameManager.spend_coins(tower_data.upgrade_cost):
		return false
	level += 1
	spent_cost += tower_data.upgrade_cost
	_update_visual()
	return true

func sell() -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	GameManager.add_coins(int(spent_cost * tower_data.sell_ratio))
	tower_sold.emit(self)
	queue_free()

func _on_input_event(_viewport: Node, event: InputEvent, _shape_idx: int) -> void:
	if event is InputEventMouseButton and event.pressed:
		var mouse_event: InputEventMouseButton = event as InputEventMouseButton
		if mouse_event.button_index == MOUSE_BUTTON_LEFT:
			tower_clicked.emit(self)
			try_upgrade()
		elif mouse_event.button_index == MOUSE_BUTTON_RIGHT:
			sell()

func _show_range() -> void:
	if range_preview != null:
		range_preview.visible = true

func _hide_range() -> void:
	if range_preview != null:
		range_preview.visible = false

func _update_visual() -> void:
	if tower_data == null:
		return
	var radius: float = tower_data.range_radius * (1.0 + (level - 1) * 0.12)
	range_preview.scale = Vector2.ONE * (radius / 90.0)
	body_visual.color = Color(0.15, 0.75, 0.85) if tower_kind == "fan" else Color(1.0, 0.72, 0.15)
