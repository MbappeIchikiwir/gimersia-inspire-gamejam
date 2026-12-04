extends Node
class_name DayCycleManager

signal phase_changed(new_phase: Phase)
signal day_changed(day: int)
signal final_day_completed

enum Phase {
	PREPARATION,
	COMBAT,
	RESTING
}

@export_group("Day Configuration")
@export var day_configs: Array[DayConfig] = []
@export var starting_day: int = 1

@export_group("References")
@export var phase_timer: PhaseTimer
@export var enemy_spawner: EnemySpawner

var current_day: int = 1
var current_phase: Phase = Phase.PREPARATION
var current_config: DayConfig

var _combat_timer_finished: bool = false


func _ready() -> void:
	add_to_group("day_cycle_manager")

	if phase_timer == null or enemy_spawner == null:
		push_error("DayCycleManager: Referensi belum lengkap.")
		return

	phase_timer.phase_finished.connect(_on_phase_finished)
	enemy_spawner.enemy_count_changed.connect(_on_enemy_count_changed)
	enemy_spawner.boss_defeated.connect(_on_boss_defeated)
	GameFlowUI.register_day_cycle_manager(self)

	if SaveManager.has_pending_save():
		return

	start_day(starting_day)


func start_day(day: int, final_preparation: bool = false) -> void:
	var config := _find_day_config(day)

	if config == null:
		push_error("DayConfig untuk hari %d tidak ditemukan." % day)
		return

	current_day = day
	current_config = config
	day_changed.emit(current_day)
	update_plant_growth(current_config)

	if final_preparation:
		_start_final_preparation()
		return

	if current_config.preparation_duration > 0.0:
		_start_preparation()
	else:
		_start_night()


func _find_day_config(day: int) -> DayConfig:
	for config in day_configs:
		if config != null and config.day_number == day:
			return config

	return null


func update_plant_growth(config: DayConfig) -> void:
	if config == null:
		return

	for lahan in get_tree().get_nodes_in_group("saveable_plants"):
		if is_instance_valid(lahan) and lahan.has_method("apply_growth_stage"):
			lahan.apply_growth_stage(config.plant_growth_stage)


func _start_preparation() -> void:
	current_phase = Phase.PREPARATION
	set_lahan_regeneration(true)
	phase_changed.emit(current_phase)
	SoundManager.play_phase(current_phase)

	phase_timer.start_phase(
		PhaseTimer.Phase.PREP,
		current_config.preparation_duration
	)


func _start_night() -> void:
	current_phase = Phase.COMBAT
	set_lahan_regeneration(false)
	_combat_timer_finished = false

	phase_changed.emit(current_phase)
	SoundManager.play_phase(current_phase, current_config.is_boss)

	enemy_spawner.apply_day_config(current_config)
	enemy_spawner.start()

	if current_config.is_boss:
		enemy_spawner.spawn_boss()

	phase_timer.set_enemy_count(enemy_spawner.alive_count)
	phase_timer.start_phase(
		PhaseTimer.Phase.COMBAT,
		current_config.combat_min_duration
	)


func _start_rest() -> void:
	enemy_spawner.stop()
	current_phase = Phase.RESTING
	phase_changed.emit(current_phase)
	phase_timer.set_phase(PhaseTimer.Phase.RESTING)
	print("Hari %d selesai. Pemain dapat beristirahat." % current_day)


func _on_phase_finished(phase: PhaseTimer.Phase) -> void:
	if phase == PhaseTimer.Phase.PREP:
		_start_night()
	elif phase == PhaseTimer.Phase.COMBAT:
		_combat_timer_finished = true
		enemy_spawner.stop()
		_check_rest_condition()


func _on_enemy_count_changed(count: int) -> void:
	print("Musuh tersisa: ", count)
	phase_timer.set_enemy_count(count)

	if current_phase == Phase.COMBAT:
		_check_rest_condition()


func _on_boss_defeated() -> void:
	if current_phase == Phase.COMBAT:
		_check_rest_condition()


func _check_rest_condition() -> void:
	if current_phase != Phase.COMBAT:
		return

	if not _combat_timer_finished:
		return

	if enemy_spawner.alive_count > 0:
		return

	if current_config != null and current_config.is_boss:
		if is_instance_valid(enemy_spawner.active_boss):
			return

	_start_rest()


func request_rest() -> void:
	if current_phase != Phase.RESTING:
		return

	var next_day := current_day + 1
	var next_config := _find_day_config(next_day)
	var is_final_day := next_config == null
	var save_day := current_day if is_final_day else next_day

	if not SaveManager.save_next_day(save_day, is_final_day):
		push_error("Gagal menyimpan progress.")
		return

	if is_final_day:
		final_day_completed.emit()
		_start_final_preparation()
		return

	start_day(next_day)


func set_lahan_regeneration(active: bool) -> void:
	for lahan in get_tree().get_nodes_in_group("saveable_plants"):
		if is_instance_valid(lahan):
			lahan.set_preparation_phase(active)


func _start_final_preparation() -> void:
	current_phase = Phase.PREPARATION
	set_lahan_regeneration(true)
	phase_changed.emit(current_phase)
	SoundManager.play_phase(current_phase)
	phase_timer.set_phase(PhaseTimer.Phase.PREP)
	print("Semua hari telah selesai. Pemain memasuki fase siang permanen.")
