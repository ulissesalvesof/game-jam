class_name GameWorld3D
extends Node3D

const ENEMY_SCENE: PackedScene = preload("res://scenes/Enemy3D.tscn")
const TOWER_SCENE: PackedScene = preload("res://scenes/Tower3D.tscn")
const ALLY_SCENE: PackedScene = preload("res://scenes/Ally3D.tscn")
const WORLD_SCALE: float = 0.05
const LANE_Z: Array[float] = [-10.0, -5.0, 0.0, 5.0, 10.0]
const SLOT_X: Array[float] = [-18.0, -10.0, -2.0, 6.0, 14.0]
const SPAWN_X: float = 30.0
const ALLY_START_X: float = -26.0

@onready var game_camera: Camera3D = get_node("Camera3D") as Camera3D
@onready var lanes_root: Node3D = get_node("Lanes") as Node3D
@onready var slots_root: Node3D = get_node("TowerSlots") as Node3D
@onready var enemies_root: Node3D = get_node("Enemies") as Node3D
@onready var towers_root: Node3D = get_node("Towers") as Node3D
@onready var allies_root: Node3D = get_node("Allies") as Node3D
@onready var projectiles_root: Node3D = get_node("Projectiles") as Node3D
@onready var spawn_timer: Timer = get_node("SpawnTimer") as Timer

var build_kind: StringName = ""
var slot_occupied: Dictionary = {}
var tower_slots: Dictionary = {}
var spawn_count: int = 0
var ally_deploy_cooldown: float = 0.0
var build_preview: MeshInstance3D
var fan_data: TowerData
var solar_data: TowerData

func _ready() -> void:
	_create_camera_environment()
	_create_tower_data()
	_create_board()
	_create_slots()
	_create_preview()
	spawn_timer.timeout.connect(_on_spawn_timer)
	GameManager.round_started.connect(_on_round_started)
	GameManager.state_changed.connect(_on_game_state_changed)
	get_viewport().size_changed.connect(_resize_camera)
	if GameManager.state == GameManager.RunState.PLAYING:
		_on_round_started()

func _process(delta: float) -> void:
	if GameManager.state != GameManager.RunState.PLAYING:
		return
	ally_deploy_cooldown = maxf(0.0, ally_deploy_cooldown - delta)
	var progress: float = 1.0 - GameManager.time_to_dec_24 / GameManager.countdown_total
	var interval: float = lerpf(4.0, 2.0, clampf(progress, 0.0, 1.0))
	if spawn_timer.wait_time != interval:
		spawn_timer.wait_time = interval

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and build_kind != "":
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		_update_build_preview(motion.position)
	elif event is InputEventMouseButton and event.pressed:
		var mouse_event: InputEventMouseButton = event as InputEventMouseButton
		var ground_position: Variant = _screen_to_ground(mouse_event.position)
		if ground_position == null:
			return
		var world_position: Vector3 = ground_position
		if mouse_event.button_index == MOUSE_BUTTON_RIGHT and build_kind != "":
			set_build_kind("")
			return
		if mouse_event.button_index != MOUSE_BUTTON_LEFT and mouse_event.button_index != MOUSE_BUTTON_RIGHT:
			return
		if GameManager.state != GameManager.RunState.PLAYING:
			return
		if build_kind == "guard" or build_kind == "surfer":
			if mouse_event.button_index == MOUSE_BUTTON_LEFT:
				_try_deploy_ally(world_position)
		elif build_kind != "":
			if mouse_event.button_index == MOUSE_BUTTON_LEFT:
				_try_place_tower(world_position)
		else:
			_handle_tower_click(world_position, mouse_event.button_index)

func _create_camera_environment() -> void:
	game_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	game_camera.position = Vector3(38.0, 30.0, 48.0)
	game_camera.look_at(Vector3(0.0, 1.0, 0.0), Vector3.UP)
	game_camera.current = true
	_resize_camera()

	var environment: Environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.08, 0.42, 0.4)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.78, 0.9, 0.85)
	environment.ambient_light_energy = 0.8
	var world_environment: WorldEnvironment = WorldEnvironment.new()
	world_environment.environment = environment
	add_child(world_environment)

	var sunlight: DirectionalLight3D = DirectionalLight3D.new()
	sunlight.rotation_degrees = Vector3(-48.0, -28.0, 0.0)
	sunlight.light_color = Color(1.0, 0.88, 0.68)
	sunlight.light_energy = 1.3
	sunlight.shadow_enabled = true
	add_child(sunlight)

func _resize_camera() -> void:
	if game_camera == null:
		return
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	if viewport_size.y <= 0.0:
		return
	var aspect: float = viewport_size.x / viewport_size.y
	game_camera.size = maxf(48.0, 68.0 / maxf(aspect, 0.1))

func _create_board() -> void:
	_add_box(lanes_root, "TropicalSand", Vector3(66.0, 0.7, 30.0),
		Vector3(0.0, -0.38, 0.0), Color(0.83, 0.67, 0.39))
	for lane_index: int in range(LANE_Z.size()):
		var color: Color = Color(0.13, 0.5, 0.42) if lane_index % 2 == 0 else Color(0.17, 0.57, 0.46)
		_add_box(lanes_root, "Lane%d" % lane_index, Vector3(62.0, 0.24, 3.6),
			Vector3(0.0, 0.12, LANE_Z[lane_index]), color)
	_add_box(lanes_root, "BaseGate", Vector3(1.2, 1.8, 24.0),
		Vector3(-30.8, 0.9, 0.0), Color(0.44, 0.25, 0.12))
	_add_box(lanes_root, "SpawnMarker", Vector3(0.7, 0.4, 24.0),
		Vector3(30.2, 0.25, 0.0), Color(0.8, 0.92, 0.98))
	for x_position: float in [-28.0, 28.0]:
		for z_position: float in [-13.0, 13.0]:
			_add_palm_tree(Vector3(x_position, 0.0, z_position))

func _add_palm_tree(tree_position: Vector3) -> void:
	var tree: Node3D = Node3D.new()
	tree.name = "PalmTree"
	tree.position = tree_position
	lanes_root.add_child(tree)
	var trunk: MeshInstance3D = MeshInstance3D.new()
	var trunk_mesh: CylinderMesh = CylinderMesh.new()
	trunk_mesh.top_radius = 0.14
	trunk_mesh.bottom_radius = 0.3
	trunk_mesh.height = 3.4
	trunk.mesh = trunk_mesh
	trunk.position.y = 1.7
	trunk.rotation.z = -0.07
	trunk.material_override = _make_material(Color(0.47, 0.27, 0.14))
	tree.add_child(trunk)
	var crown: Node3D = Node3D.new()
	crown.position.y = 3.25
	tree.add_child(crown)
	for leaf_index: int in range(6):
		var leaf: MeshInstance3D = MeshInstance3D.new()
		var leaf_mesh: BoxMesh = BoxMesh.new()
		leaf_mesh.size = Vector3(2.5, 0.12, 0.48)
		leaf.mesh = leaf_mesh
		leaf.position = Vector3(0.82, -0.12, 0.0)
		leaf.rotation.y = TAU * float(leaf_index) / 6.0
		leaf.rotation.z = 0.18
		leaf.material_override = _make_material(Color(0.1, 0.43, 0.25))
		crown.add_child(leaf)

func _create_slots() -> void:
	for lane_index: int in range(LANE_Z.size()):
		for slot_index: int in range(SLOT_X.size()):
			var slot_id: int = lane_index * SLOT_X.size() + slot_index
			var marker: MeshInstance3D = MeshInstance3D.new()
			marker.name = "Slot%d" % slot_id
			var mesh: CylinderMesh = CylinderMesh.new()
			mesh.top_radius = 0.72
			mesh.bottom_radius = 0.72
			mesh.height = 0.09
			marker.mesh = mesh
			marker.position = Vector3(SLOT_X[slot_index], 0.285, LANE_Z[lane_index])
			marker.material_override = _make_material(Color(0.95, 0.79, 0.4, 0.72), true)
			slots_root.add_child(marker)

func _create_preview() -> void:
	build_preview = MeshInstance3D.new()
	build_preview.name = "BuildPreview"
	var ring: TorusMesh = TorusMesh.new()
	ring.inner_radius = 0.92
	ring.outer_radius = 1.0
	build_preview.mesh = ring
	build_preview.position.y = 0.34
	build_preview.visible = false
	build_preview.material_override = _make_material(Color(0.25, 1.0, 0.42, 0.7), true)
	add_child(build_preview)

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

func _add_box(parent: Node3D, node_name: StringName, size: Vector3,
		position: Vector3, color: Color) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = node_name
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	instance.mesh = mesh
	instance.position = position
	instance.material_override = _make_material(color)
	parent.add_child(instance)
	return instance

func _make_material(color: Color, transparent: bool = false) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.95
	if transparent:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material

func _screen_to_ground(screen_position: Vector2) -> Variant:
	var ray_origin: Vector3 = game_camera.project_ray_origin(screen_position)
	var ray_direction: Vector3 = game_camera.project_ray_normal(screen_position)
	return Plane(Vector3.UP, 0.0).intersects_ray(ray_origin, ray_direction)

func _update_build_preview(screen_position: Vector2) -> void:
	var ground_position: Variant = _screen_to_ground(screen_position)
	if ground_position == null:
		build_preview.visible = false
		return
	var point: Vector3 = ground_position
	build_preview.visible = true
	var valid: bool = false
	if build_kind == "guard" or build_kind == "surfer":
		var lane_index: int = _lane_from_z(point.z)
		if lane_index >= 0:
			build_preview.global_position = Vector3(ALLY_START_X, 0.34, LANE_Z[lane_index])
			var cost: int = 80 if build_kind == "guard" else 110
			valid = GameManager.coins >= cost and ally_deploy_cooldown <= 0.0
	else:
		var slot_id: int = _nearest_slot(point)
		if slot_id >= 0:
			build_preview.global_position = _slot_position(slot_id) + Vector3(0.0, 0.08, 0.0)
			var cost: int = fan_data.cost if build_kind == "fan" else solar_data.cost
			valid = GameManager.coins >= cost
	var material: StandardMaterial3D = build_preview.material_override as StandardMaterial3D
	material.albedo_color = Color(0.25, 1.0, 0.42, 0.7) if valid else Color(1.0, 0.24, 0.18, 0.7)
	var ring: TorusMesh = build_preview.mesh as TorusMesh
	var range_radius: float = (fan_data.range_radius if build_kind == "fan" else solar_data.range_radius) * WORLD_SCALE
	ring.inner_radius = maxf(0.85, range_radius - 0.1) if build_kind != "guard" and build_kind != "surfer" else 0.92
	ring.outer_radius = range_radius if build_kind != "guard" and build_kind != "surfer" else 1.0

func _lane_from_z(z_position: float) -> int:
	var nearest_lane: int = -1
	var nearest_distance: float = 2.25
	for lane_index: int in range(LANE_Z.size()):
		var distance: float = absf(z_position - LANE_Z[lane_index])
		if distance < nearest_distance:
			nearest_lane = lane_index
			nearest_distance = distance
	return nearest_lane

func _nearest_slot(world_position: Vector3) -> int:
	var nearest_id: int = -1
	var nearest_distance: float = 1.5
	for lane_index: int in range(LANE_Z.size()):
		for slot_index: int in range(SLOT_X.size()):
			var slot_id: int = lane_index * SLOT_X.size() + slot_index
			if slot_occupied.get(slot_id, false):
				continue
			var distance: float = Vector2(SLOT_X[slot_index] - world_position.x,
				LANE_Z[lane_index] - world_position.z).length()
			if distance <= nearest_distance:
				nearest_id = slot_id
				nearest_distance = distance
	return nearest_id

func _slot_position(slot_id: int) -> Vector3:
	var lane_index: int = slot_id / SLOT_X.size()
	var slot_index: int = slot_id % SLOT_X.size()
	return Vector3(SLOT_X[slot_index], 0.285, LANE_Z[lane_index])

func set_build_kind(kind: StringName) -> void:
	if GameManager.state != GameManager.RunState.PLAYING:
		return
	build_kind = kind
	build_preview.visible = kind != ""
	if kind == "":
		return
	_update_build_preview(get_viewport().get_mouse_position())

func _try_deploy_ally(world_position: Vector3) -> void:
	var lane_index: int = _lane_from_z(world_position.z)
	if lane_index < 0 or ally_deploy_cooldown > 0.0:
		return
	var is_surfer: bool = build_kind == "surfer"
	var cost: int = 110 if is_surfer else 80
	for node: Node in allies_root.get_children():
		var existing: Ally3D = node as Ally3D
		if existing != null and existing.lane_index == lane_index and existing.global_position.x < -21.0:
			return
	if not GameManager.spend_coins(cost):
		return
	var ally: Ally3D = ALLY_SCENE.instantiate() as Ally3D
	ally.configure("surfer" if is_surfer else "guard", lane_index, LANE_Z[lane_index])
	allies_root.add_child(ally)
	ally.global_position = Vector3(ALLY_START_X, 0.24, LANE_Z[lane_index])
	ally.defeated.connect(_on_ally_defeated)
	ally_deploy_cooldown = 0.65
	set_build_kind("")

func _try_place_tower(world_position: Vector3) -> void:
	if build_kind == "" or GameManager.state != GameManager.RunState.PLAYING:
		return
	var slot_id: int = _nearest_slot(world_position)
	if slot_id < 0:
		return
	var data: TowerData = fan_data if build_kind == "fan" else solar_data
	if not GameManager.spend_coins(data.cost):
		return
	var tower: Tower3D = TOWER_SCENE.instantiate() as Tower3D
	tower.configure(data, build_kind)
	towers_root.add_child(tower)
	tower.global_position = _slot_position(slot_id)
	tower.tower_sold.connect(_on_tower_sold)
	tower_slots[tower] = slot_id
	slot_occupied[slot_id] = true
	set_build_kind("")

func _handle_tower_click(world_position: Vector3, button_index: int) -> void:
	var nearest: Tower3D
	var nearest_distance: float = 1.65
	for node: Node in towers_root.get_children():
		var tower: Tower3D = node as Tower3D
		if tower == null or tower.is_queued_for_deletion():
			continue
		var distance: float = Vector2(tower.global_position.x - world_position.x,
			tower.global_position.z - world_position.z).length()
		if distance <= nearest_distance:
			nearest = tower
			nearest_distance = distance
	if nearest != null:
		nearest.handle_click(button_index)

func _on_tower_sold(tower: Tower3D) -> void:
	var slot_id: int = int(tower_slots.get(tower, -1))
	if slot_id >= 0:
		slot_occupied.erase(slot_id)
	tower_slots.erase(tower)

func _on_ally_defeated(_ally: Ally3D) -> void:
	pass

func _on_spawn_timer() -> void:
	if GameManager.state != GameManager.RunState.PLAYING:
		return
	spawn_count += 1
	var is_tank: bool = spawn_count % 4 == 0
	_spawn_enemy(is_tank, randi_range(0, LANE_Z.size() - 1))

func _spawn_enemy(is_tank: bool, lane_index: int) -> void:
	var enemy: Enemy3D = ENEMY_SCENE.instantiate() as Enemy3D
	enemy.enemy_type = "tank" if is_tank else "fast"
	var difficulty: float = 1.0 + float(spawn_count / 12) * 0.12
	enemy.max_health = (95.0 if is_tank else 42.0) * difficulty
	enemy.move_speed = (38.0 if is_tank else 66.0) * minf(difficulty, 1.35)
	enemy.reward = 24 if is_tank else 10
	enemy.base_damage = 2 if is_tank else 1
	enemy.lane_index = lane_index
	enemy.lane_z = LANE_Z[lane_index]
	enemies_root.add_child(enemy)
	enemy.global_position = Vector3(SPAWN_X, 0.24, LANE_Z[lane_index])
	enemy.reached_port.connect(_on_enemy_reached_port)

func _on_enemy_reached_port(enemy: Enemy3D) -> void:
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
	build_preview.visible = false

func _on_hud_build_requested(kind: StringName) -> void:
	set_build_kind(kind)
