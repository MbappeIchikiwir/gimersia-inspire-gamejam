
extends Node
class_name SoundHanlder

const PREPARATION_BGM = preload("res://assets/Sound/BGM/Preparation Phase.mp3")
const COMBAT_BGM = preload("res://assets/Sound/BGM/Combat Phase.mp3")
const BOSS_BGM = preload("res://assets/Sound/BGM/Boss Battle.mp3")

var bgm_player: AudioStreamPlayer
var current_bgm: AudioStream

func _ready() -> void:
	bgm_player = AudioStreamPlayer.new()
	bgm_player.name = "BGMPlayer"
	add_child(bgm_player)
	bgm_player.volume_db = -12.0


func play_phase(phase: DayCycleManager.Phase, is_boss: bool = false) -> void:
	var next_bgm: AudioStream

	match phase:
		DayCycleManager.Phase.PREPARATION:
			next_bgm = PREPARATION_BGM

		DayCycleManager.Phase.COMBAT:
			next_bgm = BOSS_BGM if is_boss else COMBAT_BGM

		DayCycleManager.Phase.RESTING:
			next_bgm = PREPARATION_BGM

	if current_bgm == next_bgm and bgm_player.playing:
		return

	current_bgm = next_bgm
	bgm_player.stream = next_bgm
	bgm_player.play()
