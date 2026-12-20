extends Node2D

const ENEMY_SCENE: PackedScene = preload("res://scenes/Enemy.tscn")
const TOWER_SCENE: PackedScene = preload("res://scenes/Tower.tscn")
const ALLY_SCENE: PackedScene = preload("res://scenes/Ally.tscn")

@onready var enemy_path: Path2D = get_node("EnemyPath") as Path2D
@onready var enemies_root: Node = get_node("Enemies") as Node
@onready var towers_root: Node = get_node("Towers") as Node
@onready var allies_root: Node = get_node("Allies") as Node
@onready var projectiles_root: Node = get_node("Projectiles") as Node
@onready var spawn_timer: Timer = get_node("SpawnTimer") as Timer
@onready var preview: Polygon2D = get_node("BuildPreview") as Polygon2D
@onready var slots_root: Node2D = get_node("TowerSlots") as Node2D
@onready var model_renderer: ModelSpriteRenderer = get_node("ModelSpriteRenderer") as ModelSpriteRenderer

var build_kind: StringName = ""
var slot_occupied: Dictionary = {}
var tower_slots: Dictionary = {}
var lane_paths: Array[Path2D] = []
var lane_y_positions: Array[float] = [165.0, 255.0, 345.0, 435.0, 525.0]
var spawn_count: int = 0
var ally_deploy_cooldown: float = 0.0

var fan_data: TowerData
var solar_data: TowerData

func _ready() -> void:
	_create_tower_data()
	_create_lane_paths()
	_create_lane_visuals()
	spawn_timer.timeout.connect(_on_spawn_timer)
	GameManager.round_started.connect(_on_round_started)
	GameManager.state_changed.connect(_on_game_state_changed)
	_create_slots()
	preview.visible = false
	if GameManager.state == GameManager.RunState.PLAYING:
		_on_round_started()

func _create_lane_paths() -> void:
	for lane_index: int in range(lane_y_positions.size()):
		var lane_path: Path2D = Path2D.new()
		lane_path.name = "LanePath%d" % lane_index
		var curve: Curve2D = Curve2D.new()
		curve.add_point(Vector2(1260.0, lane_y_positions[lane_index]))
		curve.add_point(Vector2(70.0, lane_y_positions[lane_index]))
		lane_path.curve = curve
		enemy_path.add_child(lane_path)
		lane_paths.append(lane_path)

func _create_lane_visuals() -> void:
	var background: Polygon2D = get_node("Background") as Polygon2D
	for lane_index: int in range(lane_y_positions.size()):
		var row: Polygon2D = Polygon2D.new()
		var y: float = lane_y_positions[lane_index]
		row.name = "PaperLane%d" % lane_index
		row.polygon = PackedVector2Array([
			Vector2(72, y - 36), Vector2(1205, y - 36),
			Vector2(1205, y + 36), Vector2(72, y + 36)
		])
		row.color = Color(0.13, 0.58, 0.49, 0.65) if lane_index % 2 == 0 else Color(0.18, 0.64, 0.52, 0.65)
		background.add_child(row)

func _process(_delta: float) -> void:
	if GameManager.state == GameManager.RunState.PLAYING:
		ally_deploy_cooldown = maxf(0.0, ally_deploy_cooldown - _delta)
		var progress: float = 1.0 - (GameManager.time_to_dec_24 / GameManager.countdown_total)
		var interval: float = lerpf(4.0, 2.0, clampf(progress, 0.0, 1.0))
		if spawn_timer.wait_time != interval:
			spawn_timer.wait_time = interval

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and build_kind != "":
		_update_build_preview(get_global_mouse_position())
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if GameManager.state != GameManager.RunState.PLAYING:
			return
		if build_kind == "guard" or build_kind == "surfer":
			_try_deploy_ally(get_global_mouse_position())
		else:
			_try_place_tower(get_global_mouse_position())

func _create_tower_data() -> void:
	fan_data = TowerData.new()
	fan_data.display_name = "Ventilador de Praia"
	fan_data.cost = 100
	fan_data.upgrade_cost = 60
	fan_data.damage = 5.0
	fan_data.cooldown = 1.15
	fan_data.range_radius = 155.0
	fan_data.projectile_speed = 430.0
	fan_data.slow_factor = 0.58
	fan_data.slow_duration = 1.8
	fan_data.knockback = 18.0

	solar_data = TowerData.new()
	solar_data.display_name = "Refletor Solar"
	solar_data.cost = 140
	solar_data.upgrade_cost = 80
	solar_data.damage = 24.0
	solar_data.cooldown = 1.25
	solar_data.range_radius = 210.0
	solar_data.projectile_speed = 620.0

func _create_slots() -> void:
	var positions: Array[Vector2] = []
	for y: float in lane_y_positions:
		for x: float in [370.0, 535.0, 700.0, 865.0, 1030.0]:
			positions.append(Vector2(x, y))
	for i in range(positions.size()):
		var slot: Area2D = Area2D.new()
		slot.name = "Slot%d" % i
		slot.position = positions[i]
		slot.input_pickable = true
		slots_root.add_child(slot)
		var collision: CollisionShape2D = CollisionShape2D.new()
		var shape: CircleShape2D = CircleShape2D.new()
		shape.radius = 27.0
		collision.shape = shape
		slot.add_child(collision)
		var marker: Polygon2D = Polygon2D.new()
		marker.polygon = PackedVector2Array([Vector2(0, -21), Vector2(21, 0), Vector2(0, 21), Vector2(-21, 0)])
		marker.color = Color(1.0, 0.84, 0.55, 0.55)
		slot.add_child(marker)

func _update_build_preview(mouse_position: Vector2) -> void:
	preview.visible = true
	if build_kind == "guard" or build_kind == "surfer":
		var lane: int = _lane_from_y(mouse_position.y)
		preview.global_position = Vector2(165.0, lane_y_positions[lane] if lane >= 0 else mouse_position.y)
		var cost: int = 80 if build_kind == "guard" else 110
		var valid: bool = lane >= 0 and GameManager.coins >= cost and ally_deploy_cooldown <= 0.0
		preview.color = Color(0.2, 1.0, 0.3, 0.45) if valid else Color(1.0, 0.2, 0.2, 0.45)
		return
	var slot: Area2D = _nearest_slot(mouse_position)
	if slot != null:
		preview.global_position = slot.global_position
	var cost: int = fan_data.cost if build_kind == "fan" else solar_data.cost
	var can_place: bool = slot != null and GameManager.coins >= cost
	preview.color = Color(0.2, 1.0, 0.3, 0.45) if can_place else Color(1.0, 0.2, 0.2, 0.45)

func _lane_from_y(y: float) -> int:
	var nearest_lane: int = -1
	var nearest_distance: float = 45.0
	for lane_index: int in range(lane_y_positions.size()):
		var distance: float = absf(y - lane_y_positions[lane_index])
		if distance < nearest_distance:
			nearest_lane = lane_index
			nearest_distance = distance
	return nearest_lane

func _nearest_slot(world_position: Vector2) -> Area2D:
	var nearest: Area2D = null
	var nearest_distance: float = 52.0
	for slot: Node in slots_root.get_children():
		var area: Area2D = slot as Area2D
		if area == null:
			continue
		if slot_occupied.get(area, false):
			continue
		var distance: float = area.global_position.distance_to(world_position)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest = area
	return nearest

func set_build_kind(kind: StringName) -> void:
	if GameManager.state != GameManager.RunState.PLAYING:
		return
	build_kind = kind
	preview.visible = kind != ""
	if kind == "":
		return
	var mouse_position: Vector2 = get_global_mouse_position()
	_update_build_preview(mouse_position)

func _try_deploy_ally(world_position: Vector2) -> void:
	var lane_index: int = _lane_from_y(world_position.y)
	if lane_index < 0 or ally_deploy_cooldown > 0.0:
		return
	var is_surfer: bool = build_kind == "surfer"
	var cost: int = 110 if is_surfer else 80
	for node: Node in allies_root.get_children():
		var existing: Ally = node as Ally
		if existing != null and existing.lane_index == lane_index and existing.global_position.x < 260.0:
			return
	if not GameManager.spend_coins(cost):
		return
	var ally: Ally = ALLY_SCENE.instantiate() as Ally
	ally.configure("surfer" if is_surfer else "guard", lane_index)
	allies_root.add_child(ally)
	ally.set_model_texture(model_renderer.get_ally_texture())
	ally.global_position = Vector2(155.0, lane_y_positions[lane_index])
	ally_deploy_cooldown = 0.65
	build_kind = ""
	preview.visible = false

func _try_place_tower(world_position: Vector2) -> void:
	if build_kind == "" or GameManager.state != GameManager.RunState.PLAYING:
		return
	var slot: Area2D = _nearest_slot(world_position)
	if slot == null:
		return
	var data: TowerData = fan_data if build_kind == "fan" else solar_data
	if not GameManager.spend_coins(data.cost):
		return
	var tower: Tower = TOWER_SCENE.instantiate() as Tower
	tower.configure(data, build_kind)
	towers_root.add_child(tower)
	tower.global_position = slot.global_position
	slot_occupied[slot] = true
	tower.tower_clicked.connect(_on_tower_clicked)
	tower.tower_sold.connect(_on_tower_sold)
	tower_slots[tower] = slot
	build_kind = ""
	preview.visible = false

func _on_tower_clicked(_tower: Tower) -> void:
	pass

func _on_tower_sold(tower: Tower) -> void:
	var slot: Area2D = tower_slots.get(tower, null) as Area2D
	if slot != null:
		slot_occupied.erase(slot)
	tower_slots.erase(tower)

func _on_spawn_timer() -> void:
	if GameManager.state != GameManager.RunState.PLAYING:
		return
	spawn_count += 1
	var is_tank: bool = spawn_count % 4 == 0
	_spawn_enemy(is_tank, randi_range(0, lane_paths.size() - 1))

func _spawn_enemy(is_tank: bool, lane_index: int) -> void:
	var enemy: Enemy = ENEMY_SCENE.instantiate() as Enemy
	enemy.enemy_type = "tank" if is_tank else "fast"
	var difficulty: float = 1.0 + float(spawn_count / 12) * 0.12
	enemy.max_health = (95.0 if is_tank else 42.0) * difficulty
	enemy.move_speed = (38.0 if is_tank else 66.0) * minf(difficulty, 1.35)
	enemy.reward = 24 if is_tank else 10
	enemy.base_damage = 2 if is_tank else 1
	enemy.lane_index = lane_index
	lane_paths[lane_index].add_child(enemy)
	enemy.set_model_texture(model_renderer.get_enemy_texture())
	enemy.reached_port.connect(_on_enemy_reached_port)

func _on_enemy_reached_port(enemy: Enemy) -> void:
	if enemy == null or enemy.is_queued_for_deletion():
		return
	GameManager.lose_life(enemy.base_damage)

func _on_game_state_changed(next_state: StringName) -> void:
	if next_state == "paused":
		spawn_timer.paused = true
	elif next_state == "playing":
		spawn_timer.paused = false
	elif next_state == "victory" or next_state == "defeat":
		spawn_timer.stop()
	elif next_state == "menu":
		_reset_round()

func _on_round_started() -> void:
	_reset_round()
	spawn_timer.wait_time = 3.5
	spawn_timer.paused = false
	spawn_timer.start()

func _reset_round() -> void:
	spawn_timer.stop()
	for group_name: StringName in [&"enemies", &"allies", &"towers"]:
		for node: Node in get_tree().get_nodes_in_group(group_name):
			if is_instance_valid(node) and not node.is_queued_for_deletion():
				node.queue_free()
	for projectile: Node in projectiles_root.get_children():
		if not projectile.is_queued_for_deletion():
			projectile.queue_free()
	slot_occupied.clear()
	tower_slots.clear()
	spawn_count = 0
	ally_deploy_cooldown = 0.0
	build_kind = ""
	preview.visible = false

func _on_hud_build_requested(kind: StringName) -> void:
	set_build_kind(kind)
