extends Node
## Autoload "Bgm" — background music for every screen (ع الأسفلت).
## Two players cross-fade between tracks. Music volume / on-off live in the
## settings ("music", "music_vol"). Gameplay keeps silence for the engine and
## the in-car radio; menus, loading and the garage each get their own tune.

const TRACKS := {
	"loading": "res://assets/music/music_loading.ogg",
	"menu": "res://assets/music/music_menu.ogg",
	"garage": "res://assets/music/music_garage.ogg",
	"result": "res://assets/music/music_result.ogg",
}
const BASE_DB := -9.0

var current := ""
var _a: AudioStreamPlayer
var _b: AudioStreamPlayer
var _active: AudioStreamPlayer
var _cache := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_a = AudioStreamPlayer.new()
	_b = AudioStreamPlayer.new()
	for p in [_a, _b]:
		p.volume_db = -80.0
		add_child(p)
	_active = _a

func _stream(id: String) -> AudioStream:
	if not _cache.has(id):
		var st = load(TRACKS[id])
		if st is AudioStreamOggVorbis:
			st.loop = true
		_cache[id] = st
	return _cache[id]

func target_db() -> float:
	if not bool(Save.data.settings.get("music", true)):
		return -80.0
	var v := float(Save.data.settings.get("music_vol", 0.7))
	return linear_to_db(maxf(v, 0.0001)) + BASE_DB

func play(id: String) -> void:
	if id == current or not TRACKS.has(id):
		return
	current = id
	var old := _active
	_active = _b if _active == _a else _a
	_active.stream = _stream(id)
	_active.volume_db = -40.0
	_active.play()
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_active, "volume_db", target_db(), 1.2)
	if old.playing:
		tw.tween_property(old, "volume_db", -60.0, 1.0)
		tw.chain().tween_callback(old.stop)

func stop(fade := 0.8) -> void:
	if current == "":
		return
	current = ""
	var p := _active
	var tw := create_tween()
	tw.tween_property(p, "volume_db", -60.0, fade)
	tw.tween_callback(p.stop)

## Called by the settings sliders.
func refresh_volume() -> void:
	if current != "" and _active.playing:
		_active.volume_db = target_db()

func _process(_dt: float) -> void:
	# never fight the in-car radio / phone songs
	if current != "" and Media.source != "off" and Media.is_playing():
		stop(0.4)
