extends ProgressBar
class_name PlayerHealthUI

func update_health(current_health: float, max: float) -> void:
	value = current_health
	max_value = max

	var fill = StyleBoxFlat.new()

	if current_health > 60:
		fill.bg_color = Color.GREEN
	elif current_health > 30:
		fill.bg_color = Color.YELLOW
	else:
		fill.bg_color = Color.RED

	add_theme_stylebox_override("fill", fill)
