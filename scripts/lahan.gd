extends Area3D
class_name Lahan

@export var save_id := 0
@export var health_bar_height := 2.8

@onready var health_component: HealthComponent = $HealthComponent
@onready var plant: Node3D = $Plant

@export_group("Plant Growth")
@export var growth_textures: Array[Texture2D] = []
@export var dead_textures: Array[Texture2D] = []


var heal_timer: Timer
var plant_mesh: MeshInstance3D
var health_bar: ProgressBar

var current_growth_stage := 0
var is_dead := false

func _ready() -> void:
	add_to_group("saveable_plants")
	add_to_group("targetable_plants")

	health_component.died.connect(_on_lahan_died)
	health_component.health_changed.connect(_update_health_bar)
	plant_mesh = $Plant/Plane_057

	create_heal_timer()
	_create_health_bar()


func _create_health_bar() -> void:
	var viewport := SubViewport.new()
	viewport.name = "HealthBarViewport"
	viewport.size = Vector2i(128, 16)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)

	health_bar = ProgressBar.new()
	health_bar.name = "HealthBar"
	health_bar.min_value = 0.0
	health_bar.max_value = health_component.max_health
	health_bar.value = health_component.current_health
	health_bar.show_percentage = false
	health_bar.position = Vector2.ZERO
	health_bar.size = Vector2(128, 16)

	var background := StyleBoxFlat.new()
	background.bg_color = Color(0.12, 0.12, 0.12, 0.9)
	background.set_corner_radius_all(4)
	health_bar.add_theme_stylebox_override("background", background)

	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.25, 0.8, 0.3, 1.0)
	fill.set_corner_radius_all(4)
	health_bar.add_theme_stylebox_override("fill", fill)

	viewport.add_child(health_bar)

	var health_bar_sprite := Sprite3D.new()
	health_bar_sprite.name = "HealthBarSprite"
	health_bar_sprite.texture = viewport.get_texture()
	health_bar_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	health_bar_sprite.pixel_size = 0.0125
	health_bar_sprite.position = Vector3(0.0, health_bar_height, 0.0)
	add_child(health_bar_sprite)


func _update_health_bar(current_health: float, max_health: float) -> void:
	if health_bar == null:
		return

	health_bar.max_value = max_health
	health_bar.value = current_health


func apply_growth_stage(stage: int) -> void:
	if growth_textures.is_empty() or is_dead:
		return

	if plant_mesh == null:
		push_warning("Lahan: Plant Mesh belum diatur.")
		return

	if plant_mesh.mesh == null:
		push_warning("Lahan: Mesh tanaman belum diatur.")
		return
	current_growth_stage = clampi(stage, 0, growth_textures.size() - 1)

	var texture = growth_textures[current_growth_stage]

	for surface in range(plant_mesh.mesh.get_surface_count()):
		var material = plant_mesh.get_active_material(surface)

		if material is ShaderMaterial:
			var new_material = material.duplicate() as ShaderMaterial

			new_material.set_shader_parameter("albedo_texture", texture)

			plant_mesh.set_surface_override_material(surface, new_material)


func get_save_data() -> Dictionary:
	return {
		"health": health_component.current_health,
		"max_health": health_component.max_health
	}


func apply_save_data(data: Dictionary) -> void:
	health_component.max_health = float(data.get("max_health", health_component.max_health))
	health_component.current_health = clamp(
		float(data.get("health", health_component.current_health)),
		0.0,
		health_component.max_health
	)
	_update_health_bar(
		health_component.current_health,
		health_component.max_health
	)


func _on_lahan_died() -> void:
	if is_dead:
		return

	is_dead = true

	var texture = dead_textures[current_growth_stage]

	for surface in range(plant_mesh.mesh.get_surface_count()):
		var material = plant_mesh.get_active_material(surface)

		if material is ShaderMaterial:
			var new_material = material.duplicate() as ShaderMaterial

			new_material.set_shader_parameter("albedo_texture", texture)

			plant_mesh.set_surface_override_material(surface, new_material)

	remove_from_group("targetable_plants")
	GameFlowUI.on_plant_died()
	
func create_heal_timer() -> void:
	heal_timer = Timer.new()
	heal_timer.wait_time = 1.0
	heal_timer.timeout.connect(_on_heal_timer_timeout)
	add_child(heal_timer)

func set_preparation_phase(active: bool) -> void:
	if active and not is_dead:
		heal_timer.start()
	else:
		heal_timer.stop()


func _on_heal_timer_timeout() -> void:
	health_component.heal(1.0)
