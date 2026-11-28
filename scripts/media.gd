extends Node
## v33 autoload "Media": in-car audio. One source at a time:
##   "radio" -> live إذاعة القرآن الكريم من القاهرة (MP3 over HTTP, decoded
##              in short frame-aligned chunks that play back to back)
##   "music" -> the player's own songs imported from the phone (copied into
##              user://music so they stay after restart), with cover art read
##              from the ID3 APIC frame.
## Starting one source always stops the other.

signal changed            # source / state / track / art changed
signal library_changed

const RADIO_URL := "https://stream.radiojar.com/8s5u5tpdtwzuv"
const RADIO_NAME := "إذاعة القرآن الكريم من القاهرة"
const RADIO_LOGO := "res://assets/radio/quran_cairo.png"
const MUSIC_DIR := "user://music"
const EXT := ["mp3", "ogg", "wav"]

var source := "off"            # off | radio | music
var status := ""               # human readable (connecting / live / ...)
var volume := 0.8
var tracks: Array[String] = [] # absolute paths inside user://music
var index := -1
var shuffle := false
var repeat_all := true
var title := ""
var artist := ""
var art: Texture2D
var radio_logo: Texture2D
var paused := false

var _p: AudioStreamPlayer
var _q: AudioStreamPlayer      # second player for gapless radio chunks
var _active: AudioStreamPlayer

# --- radio stream state ---
var _http: HTTPClient
var _host := ""
var _path := ""
var _port := 443
var _tls := true
var _requested := false
var _buf := PackedByteArray()
var _chunks: Array[AudioStreamMP3] = []
var _redirects := 0
var _retry_t := 0.0
var _started_t := 0.0
var _tcp: StreamPeerTCP        # plain-http audio body (Icecast style)
var _tcp_hdr := true
var _tcp_sent := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_p = AudioStreamPlayer.new()
	_q = AudioStreamPlayer.new()
	for pl in [_p, _q]:
		add_child(pl)
	_p.finished.connect(_on_finished.bind(_p))
	_q.finished.connect(_on_finished.bind(_q))
	radio_logo = load(RADIO_LOGO)
	DirAccess.make_dir_recursive_absolute(MUSIC_DIR)
	_reload_library()
	set_volume(float(Save.setting("vol")) if Save.has_method("setting") else 0.8)

func set_volume(v: float) -> void:
	volume = clampf(v, 0.0, 1.0)
	for pl in [_p, _q]:
		pl.volume_db = linear_to_db(volume * 0.9 + 0.0001)

func stop() -> void:
	_stop_radio()
	_p.stop()
	_q.stop()
	source = "off"
	status = ""
	paused = false
	changed.emit()

func toggle_pause() -> void:
	if source == "off":
		return
	paused = not paused
	for pl in [_p, _q]:
		pl.stream_paused = paused
	if source == "radio" and not paused:
		# live radio: resume at "now", not where we paused
		stop_and_play_radio()
		return
	changed.emit()

func is_playing() -> bool:
	return source != "off" and not paused

# ------------------------------------------------------------ radio --
func play_radio() -> void:
	_p.stop()
	_q.stop()
	source = "radio"
	paused = false
	title = RADIO_NAME
	artist = "بث مباشر  •  98.2 FM"
	art = radio_logo
	_redirects = 0
	_connect_url(RADIO_URL)
	changed.emit()

func stop_and_play_radio() -> void:
	_stop_radio()
	play_radio()

func _stop_radio() -> void:
	if _http:
		_http.close()
	_http = null
	if _tcp:
		_tcp.disconnect_from_host()
	_tcp = null
	_requested = false
	_buf.clear()
	_chunks.clear()
	_radio_started = false

func _connect_url(url: String) -> void:
	_stop_radio()
	_tls = url.begins_with("https://")
	var rest := url.substr(8 if _tls else 7)
	var sl := rest.find("/")
	_host = rest.substr(0, sl) if sl >= 0 else rest
	_path = rest.substr(sl) if sl >= 0 else "/"
	_port = 443 if _tls else 80
	if ":" in _host:
		_port = int(_host.get_slice(":", 1))
		_host = _host.get_slice(":", 0)
	status = "جاري الاتصال…"
	_started_t = Time.get_ticks_msec() / 1000.0
	if not _tls:
		# the audio itself comes over plain http: read it raw (HTTPClient
		# does not stream an endless body without content-length)
		_tcp = StreamPeerTCP.new()
		_tcp_hdr = true
		_tcp_sent = false
		if _tcp.connect_to_host(_host, _port) != OK:
			_radio_fail("تعذر الاتصال")
		changed.emit()
		return
	_http = HTTPClient.new()
	var err := _http.connect_to_host(_host, _port, TLSOptions.client() if _tls else null)
	status = "جاري الاتصال…"
	_started_t = Time.get_ticks_msec() / 1000.0
	if err != OK:
		_radio_fail("تعذر الاتصال")
	changed.emit()

func _radio_fail(msg: String) -> void:
	status = msg + " — إعادة المحاولة"
	_stop_radio()
	_retry_t = 4.0
	changed.emit()

func _process(dt: float) -> void:
	if source == "radio":
		_poll_radio(dt)
		_feed_radio()

func _poll_tcp() -> void:
	_tcp.poll()
	var st := _tcp.get_status()
	if st == StreamPeerTCP.STATUS_CONNECTING:
		return
	if st != StreamPeerTCP.STATUS_CONNECTED:
		_radio_fail("انقطع البث")
		return
	if not _tcp_sent:
		_tcp_sent = true
		var req := "GET %s HTTP/1.0\r\nHost: %s\r\nUser-Agent: ARKAB/1.0\r\nAccept: */*\r\nConnection: close\r\n\r\n" % [_path, _host]
		_tcp.put_data(req.to_utf8_buffer())
	var n := _tcp.get_available_bytes()
	if n <= 0:
		return
	var r: Array = _tcp.get_partial_data(mini(n, 65536))
	if r[0] != OK:
		return
	_buf.append_array(r[1])
	if _tcp_hdr:
		var txt := _buf.slice(0, mini(_buf.size(), 4096)).get_string_from_ascii()
		var e := txt.find("\r\n\r\n")
		if e < 0:
			return
		var head := txt.substr(0, e)
		var code := int(head.get_slice(" ", 1))
		_buf = _buf.slice(e + 4)
		_tcp_hdr = false
		if code in [301, 302, 303, 307, 308]:
			for line in head.split("\r\n"):
				if line.to_lower().begins_with("location:"):
					_redirects += 1
					if _redirects <= 5:
						_connect_url(line.substr(9).strip_edges())
						return
			_radio_fail("خطأ في البث")
			return
		if code != 200:
			_radio_fail("البث غير متاح (%d)" % code)
			return
	_cut_chunks()

func _poll_radio(dt: float) -> void:
	if _tcp:
		_poll_tcp()
		if status.begins_with("جاري") and Time.get_ticks_msec() / 1000.0 - _started_t > 20.0:
			_radio_fail("البث لا يستجيب")
		return
	if _http == null:
		if _retry_t > 0.0:
			_retry_t -= dt
			if _retry_t <= 0.0 and source == "radio":
				_redirects = 0
				_connect_url(RADIO_URL)
		return
	_http.poll()
	var st := _http.get_status()
	match st:
		HTTPClient.STATUS_CONNECTED:
			if not _requested:
				_requested = true
				var rq := _http.request(HTTPClient.METHOD_GET, _path, ["User-Agent: ARKAB/1.0 (Godot)", "Accept: */*"])
				if OS.is_debug_build(): print("[radio] GET ", _host, _path.left(40), " err=", rq)
			elif _http.has_response():
				_on_headers()
		HTTPClient.STATUS_BODY:
			if _requested and _http.has_response() and _http.get_response_code() in [301, 302, 303, 307, 308]:
				_on_headers()
				return
			for i in 8:
				var chunk := _http.read_response_body_chunk()
				if chunk.is_empty():
					break
				_buf.append_array(chunk)
			_cut_chunks()
		HTTPClient.STATUS_CANT_CONNECT, HTTPClient.STATUS_CANT_RESOLVE, HTTPClient.STATUS_CONNECTION_ERROR, HTTPClient.STATUS_TLS_HANDSHAKE_ERROR:
			_radio_fail("لا يوجد إنترنت")
		HTTPClient.STATUS_DISCONNECTED:
			if _requested:
				_radio_fail("انقطع البث")
	if status.begins_with("جاري") and Time.get_ticks_msec() / 1000.0 - _started_t > 20.0:
		_radio_fail("البث لا يستجيب")

func _on_headers() -> void:
	var code := _http.get_response_code()
	if OS.is_debug_build(): print("[radio] HTTP ", code, " from ", _host)
	if code in [301, 302, 303, 307, 308]:
		var loc := String(_http.get_response_headers_as_dictionary().get("location", _http.get_response_headers_as_dictionary().get("Location", "")))
		_redirects += 1
		if loc == "" or _redirects > 5:
			_radio_fail("خطأ في البث")
			return
		_connect_url(loc)
		return
	if code != 200:
		_radio_fail("البث غير متاح (%d)" % code)

## MP3 frame walker: cut the buffer on frame boundaries every ~4 s so each
## chunk decodes on its own.
const _BR1 := [0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320, 0]
const _BR2 := [0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160, 0]
const _SR := [[11025, 12000, 8000], [0, 0, 0], [22050, 24000, 16000], [44100, 48000, 32000]]

static func frame_len(b: PackedByteArray, i: int) -> int:
	if i + 4 > b.size() or b[i] != 0xFF or (b[i + 1] & 0xE0) != 0xE0:
		return 0
	var ver := (b[i + 1] >> 3) & 3
	var layer := (b[i + 1] >> 1) & 3
	if ver == 1 or layer != 1:
		return 0
	var bri := (b[i + 2] >> 4) & 15
	var sri := (b[i + 2] >> 2) & 3
	if bri == 0 or bri == 15 or sri == 3:
		return 0
	var pad := (b[i + 2] >> 1) & 1
	var sr: int = _SR[ver][sri]
	if ver == 3:
		return int(144 * _BR1[bri] * 1000 / sr) + pad
	return int(72 * _BR2[bri] * 1000 / sr) + pad

func _cut_chunks() -> void:
	# find first sync
	var i := 0
	while i < _buf.size() - 4 and not (frame_len(_buf, i) > 0 and frame_len(_buf, i + frame_len(_buf, i)) > 0):
		i += 1
		if i > 20000:
			break
	if i > 0:
		_buf = _buf.slice(i)
	var target := 4.0 if not _chunks.is_empty() or _active and _active.playing else 2.0
	var pos := 0
	var frames := 0
	var dur := 0.0
	while true:
		var fl := frame_len(_buf, pos)
		if fl <= 0 or pos + fl > _buf.size():
			break
		pos += fl
		frames += 1
		dur += 1152.0 / 44100.0
		if dur >= target:
			var s := AudioStreamMP3.new()
			s.data = _buf.slice(0, pos)
			_chunks.append(s)
			_buf = _buf.slice(pos)
			pos = 0
			dur = 0.0
			if status != "مباشر" and _chunks.size() >= 2:
				status = "مباشر"
				changed.emit()
			elif status.begins_with("جاري"):
				status = "جاري التحميل…"

var _radio_started := false
func _feed_radio() -> void:
	if paused or _chunks.is_empty():
		return
	if _active == null or not _active.playing:
		# first start waits for a reserve chunk; afterwards resume at once
		if not _radio_started and _chunks.size() < 2:
			return
		_radio_started = true
		_active = _p
		_active.stream = _chunks.pop_front()
		_active.play()

func _on_finished(pl: AudioStreamPlayer) -> void:
	if source == "radio" and not paused and not _chunks.is_empty():
		# chain the next live chunk in the same mix step (no audible gap)
		pl.stream = _chunks.pop_front()
		pl.play()
		_active = pl
		return
	if source == "music" and pl == _p and not paused:
		next()

# ------------------------------------------------------------ music --
func _reload_library() -> void:
	tracks.clear()
	var d := DirAccess.open(MUSIC_DIR)
	if d:
		for f in d.get_files():
			if f.get_extension().to_lower() in EXT:
				tracks.append(MUSIC_DIR + "/" + f)
	tracks.sort()
	library_changed.emit()

## Copies the picked phone files into the game's music folder.
func import_files(paths: PackedStringArray) -> int:
	var n := _copy_files(paths)
	_reload_library()
	return n

func _copy_files(paths) -> int:
	DirAccess.make_dir_recursive_absolute(MUSIC_DIR)
	var n := 0
	for item in paths:
		var src := String(item)
		if not src.get_extension().to_lower() in EXT:
			continue
		var dst := MUSIC_DIR + "/" + src.get_file()
		if FileAccess.file_exists(dst):
			var existing := FileAccess.open(dst, FileAccess.READ)
			var original := FileAccess.open(src, FileAccess.READ)
			if existing and original and existing.get_length() == original.get_length():
				continue
			dst = MUSIC_DIR.path_join(src.get_basename().get_file() + "_" + src.sha256_text().left(8) + "." + src.get_extension())
			if FileAccess.file_exists(dst):
				continue
		var fi := FileAccess.open(src, FileAccess.READ)
		if fi == null:
			scan_failed += 1
			continue
		var fo := FileAccess.open(dst, FileAccess.WRITE)
		if fo == null:
			scan_failed += 1
			fi.close()
			continue
		# copy in 1 MB chunks (no giant buffer for long songs)
		var copied := true
		while fi.get_position() < fi.get_length():
			var chunk := fi.get_buffer(1048576)
			if chunk.is_empty():
				copied = false
				break
			fo.store_buffer(chunk)
			if fo.get_error() != OK:
				copied = false
				break
		fi.close()
		fo.close()
		if copied:
			n += 1
		else:
			scan_failed += 1
	return n

## v34: phone scan runs on a background thread so the game never freezes.
## Emits scan_done(added, found) on the main thread when finished.
signal scan_done(added: int, found: int)
var scanning := false
var _scan_thread: Thread
var scan_failed := 0
var scan_partial := false

func _scan_roots() -> Array:
	var roots := []
	if OS.get_name() == "Android":
		for d in [OS.SYSTEM_DIR_MUSIC, OS.SYSTEM_DIR_DOWNLOADS, OS.SYSTEM_DIR_DOCUMENTS]:
			roots.append(OS.get_system_dir(d))
		roots.append_array(["/storage/emulated/0/Music", "/storage/emulated/0/Download", "/storage/emulated/0/Downloads", "/storage/emulated/0/WhatsApp/Media/WhatsApp Audio", "/storage/emulated/0/Android/media/com.whatsapp/WhatsApp/Media/WhatsApp Audio", "/storage/emulated/0/Ringtones", "/storage/emulated/0/Audio", "/storage/emulated/0/Recordings", "/sdcard/Music"])
		roots.append("/storage/emulated/0")
	else:
		roots.append(OS.get_system_dir(OS.SYSTEM_DIR_MUSIC))
		roots.append(OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS))
	var uniq := []
	for r in roots:
		var rs := String(r).simplify_path()
		if rs != "" and not uniq.has(rs):
			uniq.append(rs)
	return uniq

func scan_phone_async(roots: Array = []) -> bool:
	if scanning:
		return false
	scanning = true
	scan_failed = 0
	scan_partial = false
	_scan_thread = Thread.new()
	var err := _scan_thread.start(_scan_worker.bind(_scan_roots() if roots.is_empty() else roots))
	if err != OK:
		_scan_thread = null
		scanning = false
		status = "تعذر بدء البحث — حاول تاني"
		changed.emit()
		return false
	return true

func _scan_worker(roots: Array) -> void:
	var found: Array = []
	for r in roots:
		var budget := [12000]
		_scan_dir(String(r), found, 0, budget)
		if budget[0] <= 0:
			scan_partial = true
	var n := _copy_files(found)
	call_deferred("_scan_finish", n, found.size())

func _scan_finish(n: int, total: int) -> void:
	if _scan_thread and _scan_thread.is_alive():
		get_tree().create_timer(0.02).timeout.connect(_scan_finish.bind(n, total))
		return
	if _scan_thread:
		_scan_thread.wait_to_finish()
		_scan_thread = null
	scanning = false
	_reload_library()
	scan_done.emit(n, total)

## Blocking version kept for old callers.
func scan_phone() -> int:
	var found: Array = []
	var budget := [4000]
	for r in _scan_roots():
		_scan_dir(String(r), found, 0, budget)
	return import_files(PackedStringArray(found))

# NOTE: Arrays are passed by reference (PackedStringArray is NOT — that was
# why the old scan never found anything).
func _scan_dir(path: String, out: Array, depth: int, budget: Array) -> void:
	if path == "" or depth > 8 or budget[0] <= 0:
		return
	var d := DirAccess.open(path)
	if d == null:
		return
	for f in d.get_files():
		if budget[0] <= 0:
			return
		budget[0] -= 1
		if f.get_extension().to_lower() in EXT:
			var full := path.path_join(f)
			if not out.has(full):
				out.append(full)
	for sub in d.get_directories():
		if sub.begins_with(".") or (path.ends_with("/Android") and sub in ["data", "obb"]):
			continue
		budget[0] -= 1
		if budget[0] <= 0:
			return
		_scan_dir(path.path_join(sub), out, depth + 1, budget)

func remove_track(i: int) -> void:
	if i < 0 or i >= tracks.size():
		return
	if i == index and source == "music":
		stop()
	DirAccess.remove_absolute(tracks[i])
	_reload_library()

func play_music(i: int = -1) -> void:
	if tracks.is_empty():
		status = "لا توجد أغاني — استورد من الهاتف"
		changed.emit()
		return
	_stop_radio()
	_q.stop()
	if i < 0:
		i = index if index >= 0 else 0
	index = clampi(i, 0, tracks.size() - 1)
	var path := tracks[index]
	var st := load_stream(path)
	if st == null:
		status = "تعذر تشغيل الملف"
		changed.emit()
		return
	source = "music"
	paused = false
	_p.stream_paused = false
	_p.stream = st
	_p.play()
	_active = _p
	var meta := read_tags(path)
	title = meta.get("title", path.get_file().get_basename())
	artist = meta.get("artist", "")
	art = meta.get("art", null)
	status = "%d / %d" % [index + 1, tracks.size()]
	changed.emit()

func next() -> void:
	if tracks.is_empty():
		return
	if shuffle and tracks.size() > 1:
		var n := index
		while n == index:
			n = randi() % tracks.size()
		play_music(n)
	else:
		play_music((index + 1) % tracks.size())

func prev() -> void:
	if tracks.is_empty():
		return
	if source == "music" and _p.get_playback_position() > 3.0:
		play_music(index)
		return
	play_music((index - 1 + tracks.size()) % tracks.size())

func position() -> float:
	return _p.get_playback_position() if source == "music" and _p.playing or paused else 0.0

func length() -> float:
	return _p.stream.get_length() if source == "music" and _p.stream else 0.0

func seek(t: float) -> void:
	if source == "music" and _p.stream:
		_p.seek(clampf(t, 0.0, length()))

static func load_stream(path: String) -> AudioStream:
	var ext := path.get_extension().to_lower()
	if ext == "mp3":
		var s := AudioStreamMP3.new()
		s.data = FileAccess.get_file_as_bytes(path)
		return s if s.data.size() > 0 else null
	if ext == "ogg":
		return AudioStreamOggVorbis.load_from_file(path)
	if ext == "wav":
		return _load_wav(path)
	return null

## Minimal PCM WAV reader (8/16-bit, mono/stereo).
static func _load_wav(path: String) -> AudioStreamWAV:
	var b := FileAccess.get_file_as_bytes(path)
	if b.size() < 44 or b.slice(0, 4).get_string_from_ascii() != "RIFF":
		return null
	var i := 12
	var ch := 2
	var rate := 44100
	var bits := 16
	while i + 8 <= b.size():
		var id := b.slice(i, i + 4).get_string_from_ascii()
		var sz := b.decode_u32(i + 4)
		if id == "fmt ":
			ch = b.decode_u16(i + 10)
			rate = b.decode_u32(i + 12)
			bits = b.decode_u16(i + 22)
		elif id == "data":
			var w := AudioStreamWAV.new()
			w.format = AudioStreamWAV.FORMAT_16_BITS if bits == 16 else AudioStreamWAV.FORMAT_8_BITS
			w.stereo = ch == 2
			w.mix_rate = rate
			var data := b.slice(i + 8, mini(i + 8 + sz, b.size()))
			if bits == 8:
				for k in data.size():
					data[k] = (data[k] - 128) & 0xFF
			w.data = data
			return w
		i += 8 + sz + (sz & 1)
	return null

## ID3v2 title / artist / cover (APIC) for mp3. Returns {} when missing.
static func read_tags(path: String) -> Dictionary:
	var out := {}
	if path.get_extension().to_lower() != "mp3":
		return out
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return out
	var head := f.get_buffer(10)
	if head.size() < 10 or head.slice(0, 3).get_string_from_ascii() != "ID3":
		return out
	var ver := head[3]
	var tag_size := (head[6] << 21) | (head[7] << 14) | (head[8] << 7) | head[9]
	var tag := f.get_buffer(tag_size)
	var i := 0
	while i + 10 <= tag.size():
		var fid := tag.slice(i, i + 4).get_string_from_ascii()
		if fid.length() < 4 or tag[i] == 0:
			break
		var fsz: int
		if ver >= 4:
			fsz = (tag[i + 4] << 21) | (tag[i + 5] << 14) | (tag[i + 6] << 7) | tag[i + 7]
		else:
			fsz = (tag[i + 4] << 24) | (tag[i + 5] << 16) | (tag[i + 6] << 8) | tag[i + 7]
		if fsz <= 0 or i + 10 + fsz > tag.size():
			break
		var body := tag.slice(i + 10, i + 10 + fsz)
		if fid == "TIT2" or fid == "TPE1":
			var t := _id3_text(body)
			if t != "":
				out["title" if fid == "TIT2" else "artist"] = t
		elif fid == "APIC" and not out.has("art"):
			var tex := _id3_pic(body)
			if tex:
				out["art"] = tex
		i += 10 + fsz
	return out

static func _id3_text(b: PackedByteArray) -> String:
	if b.size() < 2:
		return ""
	var enc := b[0]
	var d := b.slice(1)
	var s := ""
	match enc:
		1, 2: s = d.get_string_from_utf16()
		3: s = d.get_string_from_utf8()
		_: s = d.get_string_from_ascii()
	return s.strip_edges().replace("\u0000", "")

static func _id3_pic(b: PackedByteArray) -> Texture2D:
	if b.size() < 10:
		return null
	var enc := b[0]
	var i := 1
	while i < b.size() and b[i] != 0:   # mime
		i += 1
	i += 2                                # NUL + picture type
	if enc == 1 or enc == 2:              # UTF-16 description, double NUL
		while i + 1 < b.size() and not (b[i] == 0 and b[i + 1] == 0):
			i += 2
		i += 2
	else:
		while i < b.size() and b[i] != 0:
			i += 1
		i += 1
	if i >= b.size():
		return null
	var data := b.slice(i)
	var img := Image.new()
	var err := ERR_FILE_UNRECOGNIZED
	if data.size() > 3 and data[0] == 0x89 and data[1] == 0x50:
		err = img.load_png_from_buffer(data)
	elif data.size() > 3 and data[0] == 0xFF and data[1] == 0xD8:
		err = img.load_jpg_from_buffer(data)
	else:
		err = img.load_webp_from_buffer(data)
	if err != OK:
		return null
	if img.get_width() > 512:
		img.resize(512, int(512.0 * img.get_height() / img.get_width()), Image.INTERPOLATE_LANCZOS)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func fmt_time(t: float) -> String:
	var s := int(t)
	return "%d:%02d" % [s / 60, s % 60]
