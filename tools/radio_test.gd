extends Node
## Test helper: connects to the Quran radio and reports what plays.
func _ready() -> void:
	Media.play_radio()
	for i in 30:
		await get_tree().create_timer(0.5).timeout
		var st := Media._http.get_status() if Media._http else -1
		print("t=%.1f http=%d status=%s buf=%d chunks=%d playing=%s pos=%.2f" % [i * 0.5, st, Media.status, Media._buf.size(), Media._chunks.size(), str(Media._active.playing if Media._active else false), Media._active.get_playback_position() if Media._active else 0.0])
	Media.stop()
	print("after stop src=", Media.source)
	get_tree().quit()
