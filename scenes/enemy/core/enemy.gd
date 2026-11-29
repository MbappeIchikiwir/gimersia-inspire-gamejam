extends CharacterBody3D
class_name Enemy
## Orkestrator musuh. Logika detail ada di komponen:
##   EnemyHealth, EnemyVisual, EnemyMovement, EnemyCombat
## Turunan cukup override hook di bagian "Hook" di bawah.

signal died(enemy: Enemy)

@export var max_health: float = 20.0
@export var move_speed: float = 3.0
@export var stop_distance: float = 1.0

@export_group("Vision")
@export var sight_radius: float = 8.0         # radius pengelihatan musuh
@export var lose_sight_delay: float = 0.75    # jeda sebelum menyerah setelah player keluar vision
@export var aggro_on_player: bool = true      # false = abaikan player (khusus lahan)

@export_group("Attack")
@export var damage: float = 10.0
@export var attack_range: float = 1.5        # dipakai deteksi default (jarak angka)
@export var attack_cooldown: float = 1.0
@export var attack_hit_delay: float = 0.3    # jeda dari mulai animasi sampai damage kena
@export var attack_duration: float = 0.5     # total lama state menyerang

@export_group("Visual")
@export var hurt_animation: bool = true
@export var hurt_max_time: float = 0.4

@export_group("Knockback")
@export var knockback_enabled: bool = true
@export var knockback_force: float = 6.0          # kecepatan dorong awal
@export var knockback_duration: float = 0.15      # lama terdorong (detik)
@export_range(0.0, 1.0, 0.05) var knockback_resistance: float = 0.0   # 1.0 = kebal knockback

var _knockback_vel: Vector3 = Vector3.ZERO
var _knockback_time: float = 0.0
var _player_ref: Player = null

@onready var sprite: AnimatedSprite3D = $Visual/AnimatedSprite3D


var target: Node3D

var _health: EnemyHealth
var _visual: EnemyVisual
var _movement: EnemyMovement
var _combat: EnemyCombat

var _targeting: EnemyTargeting

# Properti read-only supaya kode lama (player, UI, dll) tetap bisa baca ini.
var health: float:
	get: return _health.current
var is_dead: bool:
	get: return _health.is_dead
var attacking: bool:
	get: return _combat.attacking
var facing_left: bool:
	get: return _visual.facing_left


func _ready() -> void:
	add_to_group("enemy")

	_health = EnemyHealth.new(max_health)
	_health.depleted.connect(_on_depleted)
	_visual = EnemyVisual.new(self, sprite)
	_movement = EnemyMovement.new(self)
	_combat = EnemyCombat.new(self)

	_targeting = EnemyTargeting.new(self)

	_on_ready()


func _physics_process(delta: float) -> void:
	if is_dead:
		return

	_targeting.update(delta)

	if not is_on_floor():
		velocity += get_gravity() * delta

	_combat.tick(delta)

	if _knockback_time > 0.0:
		_knockback_time -= delta
		var k: float = clampf(_knockback_time / knockback_duration, 0.0, 1.0)   # melambat bertahap
		velocity.x = _knockback_vel.x * k
		velocity.z = _knockback_vel.z * k
	elif _combat.attacking or _visual.is_hurting:
		_movement.stop()
	else:
		_movement.update(delta)
		_combat.try_attack()

	move_and_slide()


# ---------- API publik ----------

func take_damage(amount: float, from_position: Variant = null) -> void:
	if is_dead:
		return
	_health.take_damage(amount)

	if is_dead:
		return

	# Animasi hurt tidak memotong serangan yang sedang berjalan.
	if not attacking and hurt_animation:
		_visual.play_hurt(hurt_max_time)

	# Knockback tetap berlaku walau sedang menyerang.
	if from_position is Vector3:
		apply_knockback(from_position)
	else:
		apply_knockback(_get_default_attacker_position())


func apply_knockback(from_position: Vector3, force: float = -1.0) -> void:
	if not knockback_enabled or is_dead:
		return

	var dir: Vector3 = global_position - from_position
	dir.y = 0.0
	if dir.length() < 0.01:
		dir = Vector3.LEFT if _visual.facing_left else Vector3.RIGHT
	dir = dir.normalized()

	var f: float = (knockback_force if force < 0.0 else force) * (1.0 - knockback_resistance)
	_knockback_vel = dir * f
	_knockback_time = knockback_duration


func _get_default_attacker_position() -> Vector3:
	if target is Player:
		return target.global_position
	if not is_instance_valid(_player_ref):
		_player_ref = get_tree().get_first_node_in_group("player") as Player
		if _player_ref == null:
			_player_ref = _find_player(get_tree().current_scene)
	if _player_ref != null:
		return _player_ref.global_position
	return global_position - (Vector3.LEFT if _visual.facing_left else Vector3.RIGHT)

func die() -> void:
	_health.kill()


func play_anim(anim_name: String) -> void:
	_visual.play_anim(anim_name)


# Isi ulang darah sesuai max_health saat ini. Panggil di _on_ready()
# setelah mengubah max_health.
func reset_health() -> void:
	_health.reset(max_health)


# ---------- Hook: bisa di-override oleh turunan ----------

func _on_ready() -> void:
	pass


# Cara mengecek target dalam jangkauan. Default: jarak angka.
func _is_target_in_range() -> bool:
	if target == null:
		return false
	return global_position.distance_to(target.global_position) <= attack_range


# Isi serangan. Dipanggil saat hit_delay selesai.
func _perform_attack() -> void:
	print("damage ")
	if not is_instance_valid(target):
		return

	var health: HealthComponent = null

	if target is Player:
		health = target.health_component
		target.player_locomotion.apply_knockback(global_position, 5.0)

	elif target is Lahan:
		health = target.health_component

	elif target.has_method("take_damage"):
		target.take_damage(damage)
		return

	if health == null:
		return

	health.take_damage(damage)


func _on_death() -> void:
	pass


# Bisa di-override turunan (misalnya untuk memindahkan AttackArea)
func _on_facing_changed(_left: bool) -> void:
	pass


# ---------- Internal ----------

func _on_depleted() -> void:
	velocity = Vector3.ZERO
	collision_layer = 0
	collision_mask = 0
	_on_death()
	died.emit(self)
	await _visual.play_death()
	queue_free()


func _find_player(node: Node) -> Player:
	if node is Player:
		return node
	for child in node.get_children():
		var found: Player = _find_player(child)
		if found:
			return found
	return null
