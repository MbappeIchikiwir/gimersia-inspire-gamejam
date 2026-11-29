extends Enemy
class_name EnemyUlat

@export var area_offset: float = 0.0

@onready var attack_area: Area3D = $AreaAttack

var _facing_dir: Vector3 = Vector3.RIGHT
var _area_y: float
var _in_range: Dictionary = {}   # instance_id -> Lahan


func _on_ready() -> void:
	var shape_node: Node3D = attack_area.get_child(0)
	_area_y = shape_node.position.y
	shape_node.position = Vector3.ZERO
	attack_area.position.y = _area_y


	max_health = 10.0
	reset_health()
	move_speed = 4.5
	damage = 1.0
	sight_radius = 3.0
	lose_sight_delay = 0.5
	attack_cooldown = 2.0
	attack_hit_delay = 0.25
	attack_duration = 0.5

	aggro_on_player = false   # abaikan player, hanya incar lahan

	attack_area.body_entered.connect(_on_attack_entered)
	attack_area.area_entered.connect(_on_attack_entered)
	attack_area.body_exited.connect(_on_attack_exited)
	attack_area.area_exited.connect(_on_attack_exited)


func _physics_process(delta: float) -> void:
	_update_attack_area()
	super(delta)
	
func _update_attack_area() -> void:
	if is_dead or attacking:
		return

	var offset: float = area_offset
	if target != null:
		var dir: Vector3 = target.global_position - global_position
		dir.y = 0.0
		var dist: float = dir.length()
		if dist > 0.05:
			_facing_dir = dir.normalized()
			offset = minf(area_offset, dist)   # jangan melewati target

	attack_area.position = Vector3(_facing_dir.x * offset, _area_y, _facing_dir.z * offset)
#
#func _update_attack_area() -> void:
	#if is_dead or attacking:
		#return
	#if target != null:
		#var dir: Vector3 = target.global_position - global_position
		#dir.y = 0.0
		#if dir.length() > 0.05:
			#_facing_dir = dir.normalized()
	#attack_area.position = Vector3(_facing_dir.x * area_offset, _area_y, _facing_dir.z * area_offset)


# ---------- Deteksi: hanya Lahan ----------

func _resolve_hit_target(node: Node) -> Lahan:
	var n: Node = node
	while n != null:
		if n is Lahan:
			return n as Lahan
		n = n.get_parent()
	return null


func _on_attack_entered(node: Node) -> void:
	var t: Lahan = _resolve_hit_target(node)
	if t != null:
		_in_range[t.get_instance_id()] = t


func _on_attack_exited(node: Node) -> void:
	var t: Lahan = _resolve_hit_target(node)
	if t != null:
		_in_range.erase(t.get_instance_id())


func _is_target_in_range() -> bool:
	for id in _in_range.keys():
		if not is_instance_valid(_in_range[id]):
			_in_range.erase(id)
	if target is Lahan:
		return _in_range.has(target.get_instance_id())
	return false


func _perform_attack() -> void:
	for id in _in_range.keys():
		var t: Lahan = _in_range[id]
		if is_instance_valid(t) and not t.is_dead:
			t.health_component.take_damage(damage)
