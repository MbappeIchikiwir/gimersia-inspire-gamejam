extends Node3D
class_name EnemySpawner

signal enemy_spawned(enemy: Enemy)

const MAX_TRIES: int = 10   # percobaan cari titik valid sebelum menyerah

@export var entries: Array[SpawnEntry] = []
@export var max_total: int = 10
@export var spawn_interval: float = 3.0
@export var auto_start: bool = true
## Node tempat musuh dimasukkan. Kosong = parent dari spawner.
@export var container: Node

@export_group("Jarak dari lahan")
@export var min_lahan_distance: float = 8.0
@export var max_lahan_distance: float = 20.0   # harus > min_lahan_distance
## Tampilkan cincin area spawn (antara min dan max) di sekitar tiap lahan saat game jalan.
@export var show_debug_area: bool = true

var _counts: Dictionary = {}   # SpawnEntry -> jumlah hidup
var _total: int = 0
var _timer: Timer
var _lahan: Array[Node3D] = []
var _rings: Dictionary = {}   # lahan -> MeshInstance3D (debug)


func _ready() -> void:
	if max_lahan_distance <= min_lahan_distance:
		push_error("EnemySpawner: max_lahan_distance harus lebih besar dari min_lahan_distance.")
		return

	# Daftar lahan dibuat sekali, lalu dijaga lewat signal (tanpa scan berulang).
	_scan_lahan(get_tree().root)
	get_tree().node_added.connect(_on_node_added)

	_timer = Timer.new()
	_timer.wait_time = spawn_interval
	_timer.timeout.connect(spawn_one)
	add_child(_timer)
	if auto_start:
		_timer.start()


func start() -> void:
	if _timer: _timer.start()


func stop() -> void:
	if _timer: _timer.stop()


func spawn_one() -> void:
	if _total >= max_total:
		return

	var entry: SpawnEntry = _pick_entry()
	if entry == null:
		return

	var pos: Variant = _pick_position()
	if pos == null:
		return

	var enemy := entry.scene.instantiate() as Enemy
	if enemy == null:
		push_warning("EnemySpawner: scene bukan turunan Enemy.")
		return

	(container if container != null else get_parent()).add_child(enemy)
	enemy.global_position = pos

	_counts[entry] = _counts.get(entry, 0) + 1
	_total += 1
	enemy.tree_exiting.connect(_on_enemy_removed.bind(entry), CONNECT_ONE_SHOT)
	enemy_spawned.emit(enemy)


func _on_enemy_removed(entry: SpawnEntry) -> void:
	_counts[entry] = maxi(_counts.get(entry, 0) - 1, 0)
	_total = maxi(_total - 1, 0)


# Pilih acak dari jenis yang belum penuh.
func _pick_entry() -> SpawnEntry:
	var open: Array[SpawnEntry] = []
	for e in entries:
		if e != null and e.scene != null and _counts.get(e, 0) < e.max_alive:
			open.append(e)
	return open.pick_random() if not open.is_empty() else null


# Pilih satu lahan acak, ambil titik acak di cincin min..max di sekelilingnya,
# lalu pastikan tidak terlalu dekat dengan lahan lain. null = gagal.
func _pick_position() -> Variant:
	if _lahan.is_empty():
		return null
	var min_sq: float = min_lahan_distance * min_lahan_distance
	var max_sq: float = max_lahan_distance * max_lahan_distance
	for i in MAX_TRIES:
		var base: Node3D = _lahan.pick_random()
		var r: float = sqrt(lerpf(min_sq, max_sq, randf()))   # sebaran merata
		var a: float = randf() * TAU
		var p: Vector3 = base.global_position + Vector3(cos(a) * r, 0.0, sin(a) * r)
		if _far_from_all_lahan(p, min_sq):
			return p
	return null


func _far_from_all_lahan(p: Vector3, min_sq: float) -> bool:
	for l in _lahan:
		if p.distance_squared_to(l.global_position) < min_sq:
			return false
	return true


# ---------- Daftar lahan ----------

func _scan_lahan(node: Node) -> void:
	if node is Lahan:
		_register_lahan(node)
	for child in node.get_children():
		_scan_lahan(child)


func _on_node_added(node: Node) -> void:
	if node is Lahan:
		_register_lahan(node)


func _register_lahan(node: Node3D) -> void:
	if _lahan.has(node):
		return
	_lahan.append(node)
	node.tree_exiting.connect(_unregister_lahan.bind(node), CONNECT_ONE_SHOT)
	if show_debug_area:
		_add_debug_ring(node)


func _unregister_lahan(node: Node3D) -> void:
	_lahan.erase(node)
	if _rings.has(node):
		_rings[node].queue_free()
		_rings.erase(node)


# ---------- Debug: cincin area spawn ----------

# Torus yang dipipihkan = cincin datar dengan tepi dalam min, tepi luar max.
func _add_debug_ring(lahan: Node3D) -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = min_lahan_distance
	torus.outer_radius = max_lahan_distance

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.3, 0.2, 0.35)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	torus.material = mat

	var ring := MeshInstance3D.new()
	ring.mesh = torus
	ring.top_level = true   # tidak ikut skala/rotasi lahan, ukuran tetap sesuai angka
	ring.scale = Vector3(1.0, 0.02, 1.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	_rings[lahan] = ring
	_place_ring.call_deferred(lahan)   # tunggu posisi lahan final


func _place_ring(lahan: Node3D) -> void:
	if is_instance_valid(lahan) and _rings.has(lahan):
		_rings[lahan].global_position = lahan.global_position + Vector3(0.0, 0.05, 0.0)
