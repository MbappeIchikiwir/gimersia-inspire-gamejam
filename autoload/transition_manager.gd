
extends CanvasLayer

var overlay: ColorRect
var is_transitioning := false

@export var fade_duration := 0.5

func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS

	overlay = ColorRect.new()
	overlay.color = Color.BLACK
	overlay.color.a = 0.0
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE

	overlay.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	add_child(overlay)


func fade_out() -> void:
	await _fade(1.0)


func fade_in() -> void:
	await _fade(0.0)


func _fade(target_alpha: float) -> void:
	var tween := create_tween()

	tween.tween_property(
		overlay,
		"color:a",
		target_alpha,
		fade_duration
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	await tween.finished


func change_scene(scene_path: String) -> void:
	if is_transitioning:
		return

	is_transitioning = true

	await fade_out()

	var error := get_tree().change_scene_to_file(scene_path)

	if error != OK:
		push_error("Gagal mengganti scene: " + scene_path)
		await fade_in()
		is_transitioning = false
		return

	await get_tree().process_frame
	await fade_in()

	is_transitioning = false


func run_with_fade(action: Callable) -> void:
	if is_transitioning:
		return

	is_transitioning = true

	await fade_out()

	action.call()

	await get_tree().process_frame
	await fade_in()

	is_transitioning = false
