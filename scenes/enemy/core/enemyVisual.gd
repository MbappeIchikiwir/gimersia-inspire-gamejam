extends RefCounted
class_name EnemyVisual
## Komponen tampilan: animasi dan arah hadap sprite.

const FACING_DEADZONE: float = 0.1

var facing_left: bool = false
var is_hurting: bool = false

var _enemy: Enemy
var _sprite: AnimatedSprite3D
var _dying: bool = false
var _hurt_token: int = 0


func _init(enemy: Enemy, sprite: AnimatedSprite3D) -> void:
	_enemy = enemy
	_sprite = sprite


func play_anim(anim_name: String) -> void:
	if _dying or is_hurting:
		return   # hurt / dead tidak boleh ditimpa walk, idle, attack
	if _sprite and _sprite.sprite_frames.has_animation(anim_name) and _sprite.animation != anim_name:
		_sprite.play(anim_name)


# Animasi kena hit. max_time membatasi lama stagger supaya musuh tidak "beku" terlalu lama.
func play_hurt(max_time: float = 0.4) -> void:
	if _sprite == null or _dying or is_hurting:
		return
	if not _sprite.sprite_frames.has_animation("hurt"):
		return

	is_hurting = true
	_hurt_token += 1
	var token: int = _hurt_token

	_sprite.play("hurt")

	var frames: SpriteFrames = _sprite.sprite_frames
	var length: float = float(frames.get_frame_count("hurt")) / maxf(frames.get_animation_speed("hurt"), 1.0)

	await _enemy.get_tree().create_timer(minf(length, max_time)).timeout
	if token == _hurt_token:
		is_hurting = false


# Menunggu animasi "dead" selesai (kalau ada). Pakai: await visual.play_death()
func play_death() -> void:
	_dying = true
	is_hurting = false
	_hurt_token += 1   # batalkan timer hurt yang masih jalan

	if _sprite and _sprite.sprite_frames.has_animation("dead"):
		_sprite.play("dead")
		await _sprite.animation_finished


func face_target(target: Node3D) -> void:
	if target == null:
		return
	var dx: float = target.global_position.x - _enemy.global_position.x
	if abs(dx) > FACING_DEADZONE:
		set_facing(dx < 0.0)


func set_facing(left: bool) -> void:
	if left == facing_left:
		return
	facing_left = left
	_sprite.flip_h = left   # kalau sprite terbalik, ganti jadi: _sprite.flip_h = not left
	_enemy._on_facing_changed(left)
