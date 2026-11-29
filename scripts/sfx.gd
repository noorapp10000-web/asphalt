extends Node
## ARKAB sound manager — real recorded engine / starter / horn samples,
## relay ticks for indicators and soft UI sounds. Everything sits low in the mix.

var car: Car
var horn := false
var master := 0.8          # 0..1 from settings
const BASE_DB := -13.0     # keep the whole game quiet / background-level

var _idle: AudioStreamPlayer
var _high: AudioStreamPlayer
var _horn: AudioStreamPlayer
var _one: AudioStreamPlayer      # starter / stop / intro
var _tick: AudioStreamPlayer
var _ui: AudioStreamPlayer
var _s := {}
var _last_blink := false
var _starting := 0.0
var _was_on := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n in ["engine_idle", "engine_high", "engine_start", "engine_stop", "horn_loop", "tick", "tock", "ui_click", "ui_swoosh", "intro"]:
		var st = load("res://assets/audio/%s.ogg" % n)
		if st is AudioStreamOggVorbis and n in ["engine_idle", "engine_high", "horn_loop"]:
			st.loop = true
		_s[n] = st
	_idle = _player(_s.engine_idle)
	_high = _player(_s.engine_high)
	_horn = _player(_s.horn_loop)
	_one = _player(null)
	_tick = _player(null)
	_ui = _player(null)

func _player(st: AudioStream) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = st
	p.volume_db = -80.0
	add_child(p)
	return p

func _db(lin: float) -> float:
	return linear_to_db(maxf(lin * master, 0.0001)) + BASE_DB

func set_car(c: Car) -> void:
	car = c
	_was_on = c != null and c.engine_on
	if not _was_on:
		_idle.stop()
		_high.stop()
	# v57: the player's horn follows the car they're sitting in
	_horn.stop()
	_horn.stream = _car_horn(c)
	_horn.volume_db = -80.0

func _car_horn(c: Car) -> AudioStream:
	if c != null:
		var hp := "res://assets/audio/horns/%s.wav" % c.id
		if ResourceLoader.exists(hp):
			var st: AudioStreamWAV = load(hp)
			st.loop_mode = AudioStreamWAV.LOOP_FORWARD
			st.loop_begin = 0
			st.loop_end = st.get_data().size() / 2   # 16-bit mono
			return st
	return _s.horn_loop

func play_ui(swoosh := false) -> void:
	_ui.stream = _s.ui_swoosh if swoosh else _s.ui_click
	_ui.volume_db = _db(0.55 if swoosh else 0.7)
	_ui.play()

func play_intro() -> void:
	_one.stream = _s.intro
	_one.volume_db = _db(0.9)
	_one.play()

## Starter crank: returns the delay before the engine "catches".
func engine_start() -> float:
	_one.stream = _s.engine_start
	_one.volume_db = _db(1.0)
	_one.play()
	_starting = 0.85
	return 0.85

func engine_stop() -> void:
	_one.stream = _s.engine_stop
	_one.volume_db = _db(0.8)
	_one.play()

func stop_all() -> void:
	for p in [_idle, _high, _horn]:
		p.stop()

func _process(dt: float) -> void:
	if _starting > 0.0:
		_starting -= dt
	var on := car != null and is_instance_valid(car) and car.engine_on and car.fuel > 0.0 and car.process_mode != Node.PROCESS_MODE_DISABLED
	if on and not _was_on and _starting <= 0.0:
		pass
	_was_on = on
	if on:
		if not _idle.playing:
			_idle.play(randf() * 3.0)
		if not _high.playing:
			_high.play(randf() * 3.0)
		var n := clampf(car.rpm / maxf(car.max_rpm, 1.0), 0.0, 1.0)
		var ld := clampf(car.throttle, 0.0, 1.0)
		# idle sample carries low revs, the high sample fades in with rpm/load
		var hi := clampf((n - 0.22) / 0.5, 0.0, 1.0)
		_idle.pitch_scale = clampf(0.85 + n * 1.6, 0.6, 2.6)
		_high.pitch_scale = clampf(0.55 + n * 0.9, 0.5, 1.6)
		_idle.volume_db = _db(0.55 * (1.0 - hi * 0.7) + 0.1 * ld)
		_high.volume_db = _db((0.15 + 0.35 * ld) * hi)
	else:
		if _idle.playing:
			_idle.stop()
			_high.stop()
	# horn (held)
	if horn and car != null:
		if not _horn.playing:
			_horn.play()
		_horn.volume_db = _db(0.75)
	elif _horn.playing:
		_horn.stop()
	# indicator relay
	if car != null and is_instance_valid(car) and car.indicator != 0:
		if car.blink_on != _last_blink:
			_tick.stream = _s.tick if car.blink_on else _s.tock
			_tick.volume_db = _db(0.6)
			_tick.play()
	if car != null and is_instance_valid(car):
		_last_blink = car.blink_on
