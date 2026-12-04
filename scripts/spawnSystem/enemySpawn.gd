extends Node3D
class_name EnemySpawner

signal enemy_spawned(enemy: Enemy)
signal enemy_count_changed(count: int)
signal boss_defeated

@export_group("Enemy")
@export var enemy_scenes: Array[PackedScene] = []
@export var max_total: int = 10

@export_group("Spawn Points")
@export var spawn_points: Array[Node3D] = []
@export var spawn_radius: float = 5.0

@export_group("Spawn Settings")
@export var spawn_interval: float = 3.0
@export var auto_start: bool = false
@export var container: Node

@export_group("Boss")
@export var boss_scene: PackedScene
@export var boss_spawn_point: Node3D
var boss_health_bar: BossHealthBar

var active_boss: BoarBoss
var current_config: DayConfig

var _timer: Timer
var _alive_count: int = 0

var alive_count: int:
	get:
		return _alive_count


func _ready() -> void:
	_timer = Timer.new()
	_timer.wait_time = spawn_interval
	_timer.timeout.connect(spawn_one)
	add_child(_timer)

	if auto_start:
		start()


func start() -> void:
	if _timer.is_stopped():
		_timer.start()


func stop() -> void:
	_timer.stop()


func apply_day_config(config: DayConfig) -> void:
	if config == null:
		return

	current_config = config
	max_total = maxi(config.max_alive_enemies, 1)

	var speed := maxf(config.spawn_rate_speed, 0.01)
	_timer.wait_time = maxf(config.spawn_rate / speed, 0.1)


func pick_enemy_scene() -> PackedScene:
	if enemy_scenes.size() < 2:
		push_warning("EnemySpawner: Dibutuhkan scene ulat dan tikus.")
		return null

	if current_config == null:
		return null

	var worm_weight := maxf(current_config.worm_spawn_weight, 0.0)
	var rat_weight := maxf(current_config.rat_spawn_weight, 0.0)
	var total_weight := worm_weight + rat_weight

	if total_weight <= 0.0:
		return null

	var random_weight := randf() * total_weight
	if random_weight < worm_weight:
		return enemy_scenes[0]

	return enemy_scenes[1]


func spawn_one() -> void:
	if _alive_count >= max_total:
		return

	if enemy_scenes.size() < 2 or spawn_points.is_empty():
		return

	var selected_scene := pick_enemy_scene()
	if selected_scene == null:
		return

	var valid_points: Array[Node3D] = []
	for point in spawn_points:
		if is_instance_valid(point):
			valid_points.append(point)

	if valid_points.is_empty():
		return

	var selected_point: Node3D = valid_points.pick_random()
	var enemy := selected_scene.instantiate() as Enemy
	if enemy == null:
		push_warning("EnemySpawner: Scene bukan turunan Enemy.")
		return

	var angle := randf_range(0.0, TAU)
	var distance := sqrt(randf()) * spawn_radius
	var offset := Vector3(
		cos(angle) * distance,
		0.0,
		sin(angle) * distance
	)

	var parent_node := container if container != null else get_parent()
	parent_node.add_child(enemy)
	enemy.global_position = selected_point.global_position + offset
	_apply_enemy_stats(enemy)

	_alive_count += 1
	enemy.tree_exiting.connect(_on_enemy_removed, CONNECT_ONE_SHOT)
	enemy_spawned.emit(enemy)
	enemy_count_changed.emit(_alive_count)


func _apply_enemy_stats(enemy: Enemy) -> void:
	if current_config == null:
		return

	enemy.max_health *= maxf(current_config.enemy_health_multiplier, 0.1)
	enemy.reset_health()

	enemy.damage *= maxf(current_config.enemy_damage_multiplier, 0.1)

	var aggression := maxf(current_config.enemy_aggressiveness, 0.1)
	enemy.move_speed *= aggression
	enemy.sight_radius *= aggression
	enemy.attack_cooldown = maxf(enemy.attack_cooldown / aggression, 0.1)


func _on_enemy_removed() -> void:
	_alive_count = maxi(_alive_count - 1, 0)
	enemy_count_changed.emit(_alive_count)
	print(_alive_count)


func spawn_boss() -> BoarBoss:
	if boss_scene == null or boss_spawn_point == null:
		push_error("EnemySpawner: Konfigurasi boss belum lengkap.")
		return null

	if is_instance_valid(active_boss):
		return active_boss

	active_boss = boss_scene.instantiate() as BoarBoss
	if active_boss == null:
		push_error("EnemySpawner: Scene bukan BoarBoss.")
		return null

	var parent_node := container if container != null else get_parent()
	parent_node.add_child(active_boss)
	active_boss.global_position = boss_spawn_point.global_position

	if current_config != null:
		active_boss.apply_day_config(current_config)

	active_boss.died.connect(_on_boss_died, CONNECT_ONE_SHOT)

	if is_instance_valid(boss_health_bar):
		boss_health_bar.show_boss(active_boss)

	return active_boss


func _on_boss_died(_boss: Enemy) -> void:
	if is_instance_valid(boss_health_bar):
		boss_health_bar.hide()

	active_boss = null
	boss_defeated.emit()
