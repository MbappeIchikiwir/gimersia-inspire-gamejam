extends Node
class_name AnimationHandler

var player : Player

signal action_finished
signal frame_changed(frame: int)

var is_dead := false
@export var body: AnimatedSprite3D

var on_action := false

func _ready() -> void:
	body.frame_changed.connect(_on_frame_changed)
	body.animation_finished.connect(_on_animation_finished)
	
func initialize(owner: Player) -> void:
	player = owner
	player.health_component.hurt.connect(hurt)
	player.health_component.died.connect(_on_player_died)

func hurt() -> void:
	player.sfx_handler.play_sfx(
			preload("res://assets/Sound/Player/hurt.ogg"),
			-3.0
		)
	player.health_bar.update_health(player.health, player.health_component.max_health)
	body_anim_play("hurt", true)

func _on_player_died() -> void:
	body_anim_play("dead", true)
	is_dead = true

func body_anim_play(animation_name: String, is_action = false) -> void:
	if is_dead:
		return
	on_action = is_action
	body.play(animation_name)

func _on_frame_changed() -> void:
	frame_changed.emit(body.frame)
	
	if (body.animation == "walk" or body.animation == "run"):
		if body.frame == 3 or body.frame == 10:
			player.sfx_handler.play_sfx(
				preload("res://assets/Sound/Player/step.wav"),
				-20.0, 0.7
			)

func _on_animation_finished() -> void:
	if not on_action || body.animation == "dead":
		return

	body.play("idle")
	on_action = false
	action_finished.emit()
