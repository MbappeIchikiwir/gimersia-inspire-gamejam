
extends ProgressBar
class_name PlayerHealthBarUI


func update_health(current_health: float, max_health: float) -> void:
	max_value = max_health
	value = current_health

	var fill := StyleBoxFlat.new()

	if current_health <= max_health * 0.3:
		fill.bg_color = Color.RED
	elif current_health <= max_health * 0.6:
		fill.bg_color = Color.YELLOW
	else:
		fill.bg_color = Color.GREEN

	add_theme_stylebox_override("fill", fill)
