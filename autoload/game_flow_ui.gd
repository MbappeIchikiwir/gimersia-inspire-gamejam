extends Node

const GAME_SCENE := "res://scenes/percobaan.tscn"
const MAIN_MENU_SCENE := "res://scenes/ui/main_menu.tscn"

var _canvas: CanvasLayer
var _root: Control
var _panel: PanelContainer
var _title: Label
var _message: Label
var _action_button: Button
var _secondary_button: Button
var _game_over := false
var _intro_shown := false
var _boar_warning_shown := false
var _thanks_shown := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()


func register_day_cycle_manager(day_manager: DayCycleManager) -> void:
	if not day_manager.day_changed.is_connected(_on_day_changed):
		day_manager.day_changed.connect(_on_day_changed)
	if not day_manager.final_day_completed.is_connected(_on_final_day_completed):
		day_manager.final_day_completed.connect(_on_final_day_completed)


func _on_day_changed(day: int) -> void:
	if _game_over:
		return

	var day_manager := get_tree().get_first_node_in_group(
		"day_cycle_manager"
	) as DayCycleManager
	if day_manager == null or day_manager.current_config == null:
		return

	if day == 1 and not SaveManager.has_seen_intro_letter():
		_intro_shown = true
		SaveManager.mark_intro_letter_seen()
		_show_message(
			"Surat dari Pemilik Kebun",
			"Untuk penjaga kebun yang baru,\n\nSelamat datang! Tugasmu adalah melindungi tanaman dari serangan ulat dan tikus. Gunakan waktu siang untuk bersiap karena hama akan datang saat malam tiba.\n\nGunakan W, A, S, D untuk bergerak, Shift untuk berlari, Klik Kiri atau K untuk menyerang, Space untuk dash, dan E untuk berinteraksi. Tekan Right Ctrl untuk membuka atau menutup tutorial.\n\nSaat siang, tanaman memulihkan kesehatannya. Kamu juga bisa mengambil telur ayam dengan E untuk memulihkan kesehatan. Jaga kebun ini baik-baik!",
			"Mulai"
		)
	elif day_manager.current_config.is_boss and not SaveManager.final_day_completed and not _boar_warning_shown:
		_boar_warning_shown = true
		_show_message(
			"Surat Peringatan",
			"Untuk penjaga kebun,\n\nAda warga yang melihat seekor babi hutan berkeliaran di sekitar kebun. Ukurannya jauh lebih besar daripada hama yang biasa menyerang.\n\nBabi hutan itu kemungkinan akan menyerang malam ini. Bersiaplah, jaga jarak, dan manfaatkan dash untuk menghindari serangannya. Semoga kebun ini tetap aman!",
			"Mengerti"
		)


func _on_final_day_completed() -> void:
	if _game_over or _thanks_shown:
		return
	_thanks_shown = true
	_show_message(
		"Surat Terima Kasih",
		"Untuk penjaga kebun,\n\nTerima kasih telah menjaga kebun ini dan bertahan menghadapi semua ancaman. Berkat usaha dan keberanianmu, kebun ini akhirnya aman kembali.\n\nKerja kerasmu sangat berarti. Kini, kamu boleh beristirahat. Kebun ini berada di tangan yang tepat.",
		"Terima kasih"
	)


func on_player_died() -> void:
	_show_game_over("Kamu telah kehabisan kesehatan.")


func on_plant_died() -> void:
	if _game_over:
		return

	var plants := get_tree().get_nodes_in_group("saveable_plants")
	if plants.is_empty():
		return

	for plant in plants:
		if not is_instance_valid(plant) or not bool(plant.get("is_dead")):
			return

	_show_game_over("Semua tanaman di kebun telah mati.")


func _show_game_over(reason: String) -> void:
	if _game_over:
		return

	_game_over = true
	_show_message("GAME OVER", reason, "Continue")
	_secondary_button.text = "Main Menu"
	_secondary_button.disabled = false
	_secondary_button.show()
	_action_button.disabled = not SaveManager.has_save()
	get_tree().paused = true


func _build_ui() -> void:
	_canvas = CanvasLayer.new()
	_canvas.name = "GameFlowUI"
	_canvas.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_canvas)

	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.add_child(_root)

	var backdrop := ColorRect.new()
	backdrop.color = Color(0.0, 0.0, 0.0, 0.72)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(backdrop)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(620, 300)
	_panel.size = Vector2(620, 300)
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.position = Vector2(-310, -150)
	_root.add_child(_panel)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 18)
	_panel.add_child(layout)

	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 28)
	layout.add_child(_title)

	_message = Label.new()
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.add_theme_font_size_override("font_size", 18)
	layout.add_child(_message)

	_action_button = Button.new()
	_action_button.custom_minimum_size = Vector2(0, 44)
	_action_button.pressed.connect(_on_action_button_pressed)
	layout.add_child(_action_button)

	_secondary_button = Button.new()
	_secondary_button.custom_minimum_size = Vector2(0, 44)
	_secondary_button.pressed.connect(_on_secondary_button_pressed)
	layout.add_child(_secondary_button)

	_root.hide()


func _show_message(title_text: String, message_text: String, button_text: String) -> void:
	_title.text = title_text
	_message.text = message_text
	_action_button.text = button_text
	_action_button.disabled = false
	_action_button.show()
	_secondary_button.hide()
	_canvas.show()
	_root.show()
	get_tree().paused = true


func _on_action_button_pressed() -> void:
	if _game_over:
		await _continue_from_save()
		return

	_root.hide()
	get_tree().paused = false


func _on_secondary_button_pressed() -> void:
	if _game_over:
		await _return_to_main_menu()


func _continue_from_save() -> void:
	if not SaveManager.prepare_continue():
		_message.text = "Save tidak tersedia atau tidak dapat dibaca."
		_action_button.disabled = true
		return

	get_tree().paused = false
	_reset_flow_state()
	await TransitionManager.change_scene(GAME_SCENE)


func _return_to_main_menu() -> void:
	get_tree().paused = false
	SaveManager.pending_save.clear()
	SaveManager.new_game_requested = false
	_reset_flow_state()
	await TransitionManager.change_scene(MAIN_MENU_SCENE)


func _reset_flow_state() -> void:
	_game_over = false
	_intro_shown = false
	_boar_warning_shown = false
	_thanks_shown = false
	_root.hide()
	_canvas.show()
