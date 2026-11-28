extends AudioStreamPlayer
## Tyre-skid loop + impact thump. Engine, starter and horn use real samples (sfx.gd).
## v15: no per-sample script synthesis any more (that crackled whenever a frame
## was slow on phones) — the noise is rendered once into looping WAV buffers
## and only volume/pitch change per frame.

var car: Car
var horn := false
var _impact_p: AudioStreamPlayer
var _skid_vol := 0.0
const RATE := 22050

static func _noise_wav(seconds: float, smooth: float, loop: bool) -> AudioStreamWAV:
	var n := int(RATE * seconds)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var lp := 0.0
	for i in n:
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), smooth)
		var env := 1.0 if loop else pow(1.0 - float(i) / n, 2.0)
		data.encode_s16(i * 2, int(clampf(lp * env, -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = n
	return w

func _ready() -> void:
	stream = _noise_wav(1.5, 0.35, true)
	volume_db = -80.0
	_impact_p = AudioStreamPlayer.new()
	_impact_p.stream = _noise_wav(0.25, 0.6, false)
	add_child(_impact_p)

func impact(strength: float) -> void:
	var k := clampf(strength / 8.0, 0.2, 1.0)
	_impact_p.volume_db = linear_to_db(k) - 4.0
	_impact_p.play()

var _base_db := -6.0
func _process(dt: float) -> void:
	if car == null or not is_instance_valid(car):
		if playing:
			stop()
		return
	var skid := 0.0
	for w in car.wheels:
		if w.is_in_contact():
			skid = maxf(skid, 1.0 - w.get_skidinfo())
	skid = clampf((skid - 0.25) * 1.6, 0.0, 1.0) * clampf(car.speed_kmh / 15.0, 0.0, 1.0)
	_skid_vol = move_toward(_skid_vol, skid, dt * 6.0)
	if _skid_vol > 0.02:
		if not playing:
			play()
		volume_db = linear_to_db(_skid_vol * 0.35) + _base_db
		pitch_scale = 0.9 + 0.3 * clampf(car.speed_kmh / 80.0, 0.0, 1.0)
	elif playing:
		stop()
