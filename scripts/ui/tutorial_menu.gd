extends Control


func _ready() -> void:
	hide()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_tutorial"):
		# Abaikan input Ctrl jika game sedang di-pause oleh menu lain (seperti PauseMenu)
		if not visible and get_tree().paused:
			return
		
		if visible:
			tutup_tutorial()
		else:
			buka_tutorial()


func buka_tutorial() -> void:
	show()
	get_tree().paused = true


func tutup_tutorial() -> void:
	hide()
	get_tree().paused = false
