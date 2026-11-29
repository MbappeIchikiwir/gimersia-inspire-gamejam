extends Control


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	hide()


func _unhandled_input(event: InputEvent) -> void:
	# Tekan tombol Esc (ui_cancel) untuk buka/tutup menu pause
	if event.is_action_pressed("ui_cancel"):
		if get_tree().paused:
			tutup_pause()
		else:
			buka_pause()


func buka_pause() -> void:
	show()
	get_tree().paused = true


func tutup_pause() -> void:
	hide()
	get_tree().paused = false


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass


func _on_continue_pause_pressed() -> void:
	await get_tree().create_timer(0.1).timeout
	tutup_pause()


func _on_main_menu_pressed() -> void:
	await get_tree().create_timer(0.1).timeout
	# Kembalikan status pause ke false sebelum pindah ke Main Menu
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")
