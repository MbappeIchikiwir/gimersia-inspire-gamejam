extends AudioStreamPlayer3D
class_name SFXHandler

func play_sfx(
	audio: AudioStream,
	volume: float = 0.0,
	pitch: float = 1.0
) -> void:
	if audio == null:
		return

	stream = audio
	volume_db = volume
	pitch_scale = pitch
	play()
