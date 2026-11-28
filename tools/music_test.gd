extends Node
## Test helper: imports songs from a folder and plays them.
func _ready() -> void:
	var n := Media.import_files(PackedStringArray(["/tmp/g/phone/song1.mp3", "/tmp/g/phone/song2.ogg", "/tmp/g/phone/song3.wav"]))
	print("imported=", n, " tracks=", Media.tracks.size())
	for i in Media.tracks.size():
		Media.play_music(i)
		await get_tree().create_timer(0.6).timeout
		print("track ", i, " title=", Media.title, " artist=", Media.artist, " art=", Media.art != null, " len=%.1f pos=%.2f playing=%s" % [Media.length(), Media.position(), Media.is_playing()])
	Media.play_radio()
	await get_tree().create_timer(0.3).timeout
	print("radio on -> music player playing=", Media._p.playing and Media._p.stream is not AudioStreamMP3 or Media.source)
	Media.play_music(0)
	await get_tree().create_timer(0.3).timeout
	print("music on -> radio http=", Media._tcp, Media._http, " src=", Media.source)
	get_tree().quit()
