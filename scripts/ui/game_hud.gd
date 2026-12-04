extends Control

@onready var day_label: Label = $Label
@onready var day_sign: CanvasLayer = $SignDay
@onready var night_sign: CanvasLayer = $SignNight

var day_cycle_manager: DayCycleManager


func _ready() -> void:
	day_cycle_manager = get_tree().get_first_node_in_group(
		"day_cycle_manager"
	) as DayCycleManager

	if day_cycle_manager == null:
		push_error("GameHUD: DayCycleManager tidak ditemukan.")
		return

	day_cycle_manager.day_changed.connect(_on_day_changed)
	day_cycle_manager.phase_changed.connect(_on_phase_changed)

	# Sinkronkan UI jika DayCycleManager sudah memulai hari sebelum HUD siap.
	_on_day_changed(day_cycle_manager.current_day)
	_on_phase_changed(day_cycle_manager.current_phase)


func _on_day_changed(day: int) -> void:
	day_label.text = "Day: %d" % day


func _on_phase_changed(phase: DayCycleManager.Phase) -> void:
	match phase:
		DayCycleManager.Phase.PREPARATION:
			day_sign.visible = true
			night_sign.visible = false

		DayCycleManager.Phase.COMBAT, DayCycleManager.Phase.RESTING:
			day_sign.visible = false
			night_sign.visible = true
