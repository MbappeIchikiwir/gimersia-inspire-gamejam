extends CharacterBody3D
class_name Kucing
## Kucing pembantu player.
## - Ada musuh di radius  -> kejar & serang (hitbox AreaAttack mengikuti arah hadap).
## - Tidak ada musuh      -> cari Lahan terdekat, lalu berkeliling di sekitarnya.

enum State { ORBIT, CHASE, ATTACK }

@export_group("Movement")
@export var chase_speed: float = 5.0
@export var orbit_speed: float = 2.0            # kecepatan jalan saat idle keliling lahan

@export_group("Detection")
@export var detect_radius: float = 6.0          # radius kucing melihat musuh
@export var enemy_group: StringName = &"enemy"
@export var lahan_group: StringName = &"targetable_plants"

@export_group("Attack")
@export var damage: float = 5.0
@export var attack_range: float = 1.2           # jarak mulai menyerang (ke pusat musuh)
@export var attack_cooldown: float = 1.0
@export var attack_hit_delay: float = 0.25      # jeda dari mulai animasi sampai damage kena
@export var attack_duration: float = 0.5
@export var hitbox_offset: float = 0.6          # jarak pusat hitbox di depan kucing
@export var hitbox_size: Vector3 = Vector3(1.2, 1.0, 1.4)   # X = lebar, Y = tinggi, Z = panjang ke depan
@export var hitbox_height: float = 0.3          # tinggi pusat hitbox dari kaki kucing
@export_flags_3d_physics var enemy_collision_mask: int = 2   # layer tempat musuh berada (tikus/ulat = layer 2)

@export_group("Orbit")
@export var orbit_radius: float = 2.0           # jarak keliling dari pusat lahan
@export var orbit_angular_speed: float = 0.8    # radian per detik
@export var orbit_clockwise: bool = true

@export_group("Debug")
@export var show_debug: bool = true             # tampilkan lingkaran radius (matikan sebelum rilis)

@onready var sprite: AnimatedSprite3D = get_node_or_null("Visual/AnimatedSprite3D")
@onready var attack_area: Area3D = get_node_or_null("AreaAttack")

var state: State = State.ORBIT
var _enemy: Node3D = null
var _lahan: Node3D = null
var _orbit_angle: float = 0.0
var _attack_cd: float = 0.0
var _attacking: bool = false
var _scan_timer: float = 0.0
var _lahan_timer: float = 0.0

var _facing_dir: Vector3 = Vector3.RIGHT
var _area_y: float = 0.0

var _dbg_detect: MeshInstance3D
var _dbg_attack: MeshInstance3D
var _dbg_orbit: MeshInstance3D


func _ready() -> void:
	add_to_group("kucing")
	_setup_attack_area()
	_setup_debug()


func _setup_attack_area() -> void:
	if attack_area == null:
		push_warning("Kucing: node AreaAttack tidak ditemukan.")
		return

	# Tinggi, ukuran, dan offset shape dikontrol penuh dari script (lewat hitbox_height / hitbox_size),
	# jadi posisi sisa dari scene hasil salinan musuh tidak berpengaruh.
	_area_y = hitbox_height

	var cs: CollisionShape3D = null
	if attack_area.get_child_count() > 0:
		cs = attack_area.get_child(0) as CollisionShape3D

	if cs == null:
		push_warning("Kucing: AreaAttack tidak punya CollisionShape3D.")
	else:
		var box := BoxShape3D.new()
		box.size = hitbox_size
		cs.shape = box
		cs.position = Vector3.ZERO
		cs.disabled = false

	# Area ini hanya untuk mendeteksi musuh: tidak perlu berada di layer manapun.
	attack_area.collision_layer = 0
	attack_area.collision_mask = enemy_collision_mask
	attack_area.monitoring = true
	attack_area.monitorable = false

	_update_attack_area()


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta

	_attack_cd = maxf(_attack_cd - delta, 0.0)

	# Cari musuh tiap 0.25 detik (hemat performa)
	_scan_timer -= delta
	if _scan_timer <= 0.0:
		_scan_timer = 0.25
		_enemy = _find_nearest_enemy()

	# Cari lahan terdekat tiap 1 detik, atau kalau lahan lama sudah tidak valid
	_lahan_timer -= delta
	if _lahan_timer <= 0.0 or not _is_lahan_valid(_lahan):
		_lahan_timer = 1.0
		_lahan = _find_nearest_lahan()

	if _attacking:
		_stop_horizontal()
	elif _enemy != null:
		if _flat_distance_to(_enemy) <= attack_range:
			state = State.ATTACK
			_stop_horizontal()
			_face_towards(_enemy.global_position)
			_update_attack_area()   # pastikan hitbox sudah menghadap musuh sebelum menyerang
			_try_attack()
		else:
			state = State.CHASE
			_move_toward_point(_enemy.global_position, chase_speed)
	else:
		state = State.ORBIT
		_do_orbit(delta)

	# Hitbox dikunci saat menyerang supaya tidak bergeser di tengah ayunan.
	if not _attacking:
		_update_attack_area()

	move_and_slide()
	_update_animation()
	_update_debug()


# ---------- Hitbox mengikuti arah hadap ----------

func _update_attack_area() -> void:
	if attack_area == null:
		return
	attack_area.position = Vector3(
		_facing_dir.x * hitbox_offset,
		_area_y,
		_facing_dir.z * hitbox_offset
	)
	# Putar area supaya sumbu +Z lokal menunjuk ke arah hadap (box memanjang ke depan).
	attack_area.rotation.y = atan2(_facing_dir.x, _facing_dir.z)


# ---------- Mencari target ----------

func _find_nearest_enemy() -> Node3D:
	var best: Node3D = null
	var best_dist: float = detect_radius
	for n in get_tree().get_nodes_in_group(enemy_group):
		var e := n as Node3D
		if e == null or not is_instance_valid(e):
			continue
		if "is_dead" in e and e.is_dead:
			continue
		var d := _flat_distance_to(e)
		if d <= best_dist:
			best_dist = d
			best = e
	return best


func _find_nearest_lahan() -> Node3D:
	var best: Node3D = null
	var best_dist: float = INF
	for n in get_tree().get_nodes_in_group(lahan_group):
		var l := n as Node3D
		if not _is_lahan_valid(l):
			continue
		var d := _flat_distance_to(l)
		if d < best_dist:
			best_dist = d
			best = l
	return best


func _is_lahan_valid(l: Node3D) -> bool:
	if l == null or not is_instance_valid(l):
		return false
	if "is_dead" in l and l.is_dead:
		return false
	return true


# ---------- Serangan ----------

func _try_attack() -> void:
	if _attack_cd > 0.0 or _attacking:
		return
	_attacking = true
	_attack_cd = attack_cooldown
	_play_anim(&"attack")

	await get_tree().create_timer(attack_hit_delay).timeout
	_apply_hit()

	await get_tree().create_timer(maxf(attack_duration - attack_hit_delay, 0.0)).timeout
	_attacking = false


# Beri damage ke semua musuh yang sedang berada di dalam hitbox.
func _apply_hit() -> void:
	if attack_area == null:
		return

	for body in attack_area.get_overlapping_bodies():
		var e := body as Node
		if e == null or not is_instance_valid(e):
			continue
		if not e.is_in_group(enemy_group):
			continue
		if "is_dead" in e and e.is_dead:
			continue
		if e.has_method("take_damage"):
			e.take_damage(damage, global_position)   # posisi kucing = arah dorongan


# ---------- Idle keliling lahan ----------

func _do_orbit(delta: float) -> void:
	if _lahan == null:
		_stop_horizontal()   # tidak ada lahan sama sekali: diam
		return

	var center := _lahan.global_position
	var point := center + Vector3(cos(_orbit_angle), 0.0, sin(_orbit_angle)) * orbit_radius

	# Sudut baru bertambah kalau kucing sudah dekat titiknya,
	# jadi kalau masih jauh dari lahan, ia berjalan ke lingkaran dulu.
	if _flat_distance_to_point(point) < 0.4:
		var dir := -1.0 if orbit_clockwise else 1.0
		_orbit_angle += dir * orbit_angular_speed * delta * 2.0
	_move_toward_point(point, orbit_speed)


# ---------- Gerak & visual ----------

func _move_toward_point(p: Vector3, speed: float) -> void:
	var dir := p - global_position
	dir.y = 0.0
	if dir.length() > 0.05:
		dir = dir.normalized()
		velocity.x = dir.x * speed
		velocity.z = dir.z * speed
		_face_towards(p)
	else:
		_stop_horizontal()


func _stop_horizontal() -> void:
	velocity.x = 0.0
	velocity.z = 0.0


func _face_towards(p: Vector3) -> void:
	var d := p - global_position
	d.y = 0.0
	if d.length() > 0.05:
		_facing_dir = d.normalized()

	if sprite != null and absf(d.x) > 0.05:
		sprite.flip_h = d.x < 0.0   # kalau sprite aslinya menghadap kiri, balik jadi d.x > 0.0


func _update_animation() -> void:
	if _attacking:
		return
	var moving := Vector2(velocity.x, velocity.z).length() > 0.1
	_play_anim(&"walk" if moving else &"idle")


func _play_anim(anim: StringName) -> void:
	if sprite == null or sprite.sprite_frames == null:
		return
	if not sprite.sprite_frames.has_animation(anim):
		return
	if sprite.animation != anim or not sprite.is_playing():
		sprite.play(anim)


# ---------- Debug: lingkaran radius ----------
# Cyan   = detect_radius (radius kucing melihat musuh)
# Merah  = attack_range  (jarak mulai menyerang)
# Kuning = orbit_radius  (jalur keliling di sekitar lahan)

func _setup_debug() -> void:
	if not show_debug:
		return
	_dbg_detect = _create_debug_circle(Color(0.2, 0.9, 1.0))
	_dbg_attack = _create_debug_circle(Color(1.0, 0.2, 0.2))
	_dbg_orbit = _create_debug_circle(Color(1.0, 0.9, 0.2))


func _update_debug() -> void:
	if not show_debug:
		return
	var lift := Vector3(0.0, 0.05, 0.0)

	if _dbg_detect != null:
		_dbg_detect.global_position = global_position + lift
		_dbg_detect.scale = Vector3(detect_radius, 1.0, detect_radius)

	if _dbg_attack != null:
		_dbg_attack.global_position = global_position + lift
		_dbg_attack.scale = Vector3(attack_range, 1.0, attack_range)

	if _dbg_orbit != null:
		_dbg_orbit.visible = _lahan != null and is_instance_valid(_lahan)
		if _dbg_orbit.visible:
			_dbg_orbit.global_position = _lahan.global_position + lift
			_dbg_orbit.scale = Vector3(orbit_radius, 1.0, orbit_radius)


# Lingkaran berjari-jari 1, lalu diskalakan sesuai radius supaya ikut berubah saat nilai diubah.
func _create_debug_circle(color: Color) -> MeshInstance3D:
	var im := ImmediateMesh.new()
	var segments := 64
	im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for i in segments + 1:
		var a: float = TAU * float(i) / float(segments)
		im.surface_add_vertex(Vector3(cos(a), 0.0, sin(a)))
	im.surface_end()

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.no_depth_test = true   # tetap terlihat walau tertutup tanah/objek

	var mi := MeshInstance3D.new()
	mi.mesh = im
	mi.material_override = mat
	mi.top_level = true        # tidak ikut berputar/terskala bersama kucing
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _flat_distance_to(n: Node3D) -> float:
	return _flat_distance_to_point(n.global_position)


func _flat_distance_to_point(p: Vector3) -> float:
	var d := p - global_position
	d.y = 0.0
	return d.length()
