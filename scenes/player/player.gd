extends CharacterBody3D
class_name Player

@export var max_health: int = 100
var health: int = 100

@onready var health_bar = get_node("../CanvasLayer/GameUI/HealthBar/ProgressBar")
@onready var player_input: PlayerInput = $Components/PlayerInput
@onready var player_locomotion: PlayerLocomotion = $Components/PlayerLocomotion
@onready var anim_player: AnimationHandler = $Components/AnimationHandler
@onready var player_combat: PlayerCombat = $Components/PlayerCombat

@export_group("Movement")
@export var move_speed = 5.0
@export var run_speed = 8.0
@export var acceleration = 18.0
@export var decceleration = 25.0

func _ready() -> void:
	health = max_health
	if health_bar:
		health_bar.max_value = max_health
		health_bar.min_value = 0
		health_bar.update_health(health)

	player_locomotion.start(self)
	player_combat.start(self)

func _physics_process(delta: float) -> void:
	player_locomotion.move(delta)
	player_combat.input_check()
	player_combat.update_hitbox_position()
	move_and_slide()

func take_damage(amount: int) -> void:
	health = max(health - amount, 0)
	print("Current HP: ", health)
	if health_bar:
		health_bar.update_health(health)

func take_damage_percent(percent: float) -> void:
	var dmg: int = maxi(1, int(round(max_health * (percent / 100.0))))
	take_damage(dmg)
