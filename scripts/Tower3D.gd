class_name Tower3D
extends Node3D

const PROJECTILE_SCENE: PackedScene = preload("res://scenes/Projectile3D.tscn")
const WORLD_SCALE: float = 0.05

signal tower_clicked(tower: Tower3D)
signal tower_sold(tower: Tower3D)

@export var tower_data: TowerData

var level: int = 1
var cooldown_left: float = 0.0
var spent_cost: int = 0
var tower_kind: StringName = "solar"
var body_visual: Node3D
var range_preview: MeshInstance3D
var projectile_color: Color = Color(1.0, 0.72, 0.15)

func _ready() -> void:
	add_to_group("towers")
	spent_cost = tower_data.cost if tower_data != null else 100
	_create_visuals()
	_update_visual()

func configure(data: TowerData, kind: StringName) -> void:
	tower_data = data
	tower_kind = kind
	spent_cost = data.cost

func _physics_process(delta: float) -> void:
	if GameManager.state != GameManager.RunState.PLAYING or tower_data == null:
		return
	cooldown_left = maxf(0.0, cooldown_left - delta)
	if cooldown_left > 0.0:
		return
	var target: Enemy3D = _find_target()
	if target == null:
		return
	body_visual.look_at(Vector3(target.global_position.x, body_visual.global_position.y, target.global_position.z), Vector3.UP)
	_fire(target)
	cooldown_left = tower_data.cooldown / (1.0 + (level - 1) * 0.25)

func _find_target() -> Enemy3D:
	var best: Enemy3D
	var best_progress: float = -1.0
	var range_world: float = tower_data.range_radius * WORLD_SCALE * (1.0 + (level - 1) * 0.12)
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		var enemy: Enemy3D = node as Enemy3D
		if enemy == null or enemy.dead or enemy.is_queued_for_deletion():
			continue
		var planar_distance: float = Vector2(enemy.global_position.x, enemy.global_position.z).distance_to(
			Vector2(global_position.x, global_position.z))
		if planar_distance <= range_world and enemy.progress > best_progress:
			best = enemy
			best_progress = enemy.progress
	return best

func _fire(target: Enemy3D) -> void:
	var world: Node = get_parent().get_parent()
	var projectiles_root: Node3D = world.get_node("Projectiles") as Node3D
	var projectile: Projectile3D = PROJECTILE_SCENE.instantiate() as Projectile3D
	projectile.setup(target, tower_data.damage * (1.0 + (level - 1) * 0.35),
		tower_data.projectile_speed, tower_data.slow_factor,
		tower_data.slow_duration, tower_data.knockback, projectile_color)
	projectiles_root.add_child(projectile)
	projectile.global_position = global_position + Vector3(0.0, 1.4, 0.0)

func handle_click(button_index: int) -> void:
	if button_index == MOUSE_BUTTON_LEFT:
		tower_clicked.emit(self)
		try_upgrade()
	elif button_index == MOUSE_BUTTON_RIGHT:
		sell()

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

func _create_visuals() -> void:
	var base: MeshInstance3D = MeshInstance3D.new()
	base.name = "TowerBase"
	var base_mesh: CylinderMesh = CylinderMesh.new()
	base_mesh.top_radius = 1.05
	base_mesh.bottom_radius = 1.25
	base_mesh.height = 0.45
	base.mesh = base_mesh
	base.position.y = 0.23
	base.material_override = _make_material(Color(0.35, 0.22, 0.12))
	add_child(base)

	body_visual = Node3D.new()
	body_visual.name = "BodyVisual"
	body_visual.position.y = 0.45
	add_child(body_visual)
	var body: MeshInstance3D = MeshInstance3D.new()
	var body_mesh: CylinderMesh = CylinderMesh.new()
	body_mesh.top_radius = 0.52
	body_mesh.bottom_radius = 0.72
	body_mesh.height = 1.15
	body.mesh = body_mesh
	body.position.y = 0.55
	body_visual.add_child(body)
	var head: MeshInstance3D = MeshInstance3D.new()
	var head_mesh: BoxMesh = BoxMesh.new()
	head_mesh.size = Vector3(1.55, 0.32, 0.9)
	head.mesh = head_mesh
	head.position = Vector3(0.0, 1.1, -0.35)
	body_visual.add_child(head)
	var lamp: MeshInstance3D = MeshInstance3D.new()
	var lamp_mesh: SphereMesh = SphereMesh.new()
	lamp_mesh.radius = 0.3
	lamp_mesh.height = 0.6
	lamp.mesh = lamp_mesh
	lamp.position = Vector3(0.0, 1.2, -0.75)
	body_visual.add_child(lamp)

	range_preview = MeshInstance3D.new()
	range_preview.name = "RangePreview"
	var ring: TorusMesh = TorusMesh.new()
	ring.inner_radius = 0.94
	ring.outer_radius = 1.0
	range_preview.mesh = ring
	range_preview.position.y = 0.07
	range_preview.visible = false
	add_child(range_preview)

func _update_visual() -> void:
	if tower_data == null or range_preview == null:
		return
	var is_fan: bool = tower_kind == "fan"
	var color: Color = Color(0.12, 0.78, 0.88) if is_fan else Color(1.0, 0.68, 0.12)
	projectile_color = color
	var body_material: StandardMaterial3D = _make_material(color)
	for child: Node in body_visual.get_children():
		if child is MeshInstance3D:
			(child as MeshInstance3D).material_override = body_material
	var range: float = tower_data.range_radius * WORLD_SCALE * (1.0 + (level - 1) * 0.12)
	var ring: TorusMesh = range_preview.mesh as TorusMesh
	ring.inner_radius = maxf(0.1, range - 0.08)
	ring.outer_radius = range
	range_preview.material_override = _make_material(Color(color.r, color.g, color.b, 0.28), true)
	range_preview.visible = true
	var body_scale: float = 1.0 + (level - 1) * 0.1
	body_visual.scale = Vector3.ONE * body_scale

func _make_material(color: Color, transparent: bool = false) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.78
	if transparent:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material
