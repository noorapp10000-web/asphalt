extends Control
class_name MediaScreen
## v33: the infotainment display drawn into the dashboard screen (SubViewport,
## 1280 x 480). Pure _draw so it is crisp and cheap: status bar with clock,
## source tabs, cover art / station logo, title, artist, progress or LIVE
## badge, animated spectrum and transport icons.

var f_ui: Font
var f_num: Font
var t := 0.0
var bars := PackedFloat32Array()

const BG := Color(0.035, 0.045, 0.06)
const PANEL := Color(0.08, 0.10, 0.13)
const ACC := Color(0.18, 0.86, 0.78)
const ACC2 := Color(0.95, 0.74, 0.30)
const TXT := Color(0.94, 0.96, 0.98)
const DIM := Color(0.58, 0.63, 0.70)

func _ready() -> void:
	f_ui = load("res://assets/fonts/Cairo.ttf")
	f_num = load("res://assets/fonts/Rajdhani-Bold.ttf")
	bars.resize(28)
	Media.changed.connect(queue_redraw)

func _process(dt: float) -> void:
	t += dt
	var playing := Media.is_playing()
	for i in bars.size():
		var target := 0.08
		if playing:
			target = 0.25 + 0.75 * absf(sin(t * (2.1 + i * 0.37) + i * 1.7) * cos(t * 1.3 + i * 0.6))
		bars[i] = lerpf(bars[i], target, 1.0 - exp(-10.0 * dt))
	queue_redraw()

func _box(c: Color, rad: int, border := Color(0, 0, 0, 0), bw := 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(rad)
	sb.anti_aliasing = true
	if bw > 0:
		sb.border_color = border
		sb.set_border_width_all(bw)
	return sb

func _txt(f: Font, pos: Vector2, s: String, sz: int, c: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	draw_string(f, pos, s, align, width, sz, c)

func _draw() -> void:
	var W := size.x
	var H := size.y
	# glass background with a soft vignette
	draw_rect(Rect2(0, 0, W, H), BG)
	for i in 10:
		draw_rect(Rect2(0, H * i / 10.0, W, H / 10.0 + 1), Color(0.05, 0.08, 0.11, 0.05 * (10 - i)))
	# --- status bar ---
	var tm := Time.get_time_dict_from_system()
	_txt(f_num, Vector2(36, 50), "%02d:%02d" % [tm.hour, tm.minute], 40, TXT)
	_txt(f_ui, Vector2(W - 36 - 300, 48), "ع الأسفلت  •  وسائط", 26, DIM, HORIZONTAL_ALIGNMENT_RIGHT, 300)
	# signal / bluetooth dots
	for k in 4:
		draw_rect(Rect2(150 + k * 12, 46 - 8 - k * 6, 8, 8 + k * 6), TXT if k < 3 else DIM)
	draw_line(Vector2(24, 72), Vector2(W - 24, 72), Color(1, 1, 1, 0.07), 2)
	# --- source tabs ---
	var tabs := [["radio", "الراديو"], ["music", "الموسيقى"]]
	for k in 2:
		var r := Rect2(36 + k * 190, 92, 176, 54)
		var on: bool = Media.source == tabs[k][0]
		draw_style_box(_box(Color(ACC, 0.22) if on else PANEL, 27, ACC if on else Color(1, 1, 1, 0.08), 2), r)
		_txt(f_ui, Vector2(r.position.x, r.position.y + 39), tabs[k][1], 28, TXT if on else DIM, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	# --- art ---
	var art_r := Rect2(36, 168, 280, 280)
	draw_style_box(_box(PANEL, 26), art_r)
	var art: Texture2D = Media.art
	if Media.source == "off" or art == null:
		_vinyl(art_r.get_center(), 118)
	else:
		var ts := art.get_size()
		var sc := minf(art_r.size.x / ts.x, art_r.size.y / ts.y)
		if Media.source == "music":
			sc = maxf(art_r.size.x / ts.x, art_r.size.y / ts.y)
		var ds := ts * sc
		var src := Rect2(Vector2.ZERO, ts)
		if ds.x > art_r.size.x or ds.y > art_r.size.y:
			var crop := art_r.size / sc
			src = Rect2((ts - crop) * 0.5, crop)
			ds = art_r.size
		draw_texture_rect_region(art, Rect2(art_r.get_center() - ds * 0.5, ds), src)
		draw_style_box(_box(Color(0, 0, 0, 0), 26, Color(1, 1, 1, 0.10), 2), art_r)
	# --- info ---
	var x0 := 352.0
	var wtxt := W - x0 - 40
	var title := Media.title if Media.source != "off" else "اختار راديو أو موسيقى"
	var artist := Media.artist if Media.source != "off" else "اضغط زر الموسيقى أعلى الشاشة"
	_txt(f_ui, Vector2(x0, 222), _clip(f_ui, title, 56, wtxt), 56, TXT, HORIZONTAL_ALIGNMENT_RIGHT, wtxt)
	_txt(f_ui, Vector2(x0, 270), _clip(f_ui, artist, 34, wtxt), 34, DIM, HORIZONTAL_ALIGNMENT_RIGHT, wtxt)
	# progress / live
	var py := 316.0
	if Media.source == "radio":
		var live := Media.status == "مباشر"
		var br := Rect2(W - 40 - 150, py - 30, 150, 44)
		var pulse := 0.6 + 0.4 * sin(t * 4.0)
		draw_style_box(_box(Color(0.85, 0.15, 0.18, 0.9 if live else 0.35), 22), br)
		draw_circle(br.position + Vector2(26, 22), 8, Color(1, 1, 1, pulse if live else 0.5))
		_txt(f_ui, br.position + Vector2(44, 32), "مباشر" if live else "…", 26, TXT)
		_txt(f_ui, Vector2(x0, py), Media.status, 26, ACC if live else ACC2)
	elif Media.source == "music":
		var L := maxf(Media.length(), 0.001)
		var p := clampf(Media.position() / L, 0.0, 1.0)
		var bar := Rect2(x0, py - 10, wtxt, 10)
		draw_style_box(_box(Color(1, 1, 1, 0.10), 5), bar)
		draw_style_box(_box(ACC, 5), Rect2(bar.position, Vector2(bar.size.x * p, bar.size.y)))
		draw_circle(Vector2(bar.position.x + bar.size.x * p, bar.position.y + 5), 11, TXT)
		_txt(f_num, Vector2(x0, py + 34), Media.fmt_time(Media.position()), 26, DIM)
		_txt(f_num, Vector2(x0, py + 34), Media.fmt_time(L), 26, DIM, HORIZONTAL_ALIGNMENT_RIGHT, wtxt)
	# spectrum
	var sx := x0
	var sw := (wtxt * 0.5) / bars.size()
	for i in bars.size():
		var hh := 70.0 * bars[i]
		draw_style_box(_box(ACC.lerp(ACC2, float(i) / bars.size()) * Color(1, 1, 1, 0.85), 3), Rect2(sx + i * sw, 446 - hh, sw * 0.62, hh))
	# transport icons
	var cx := x0 + wtxt * 0.77
	var cy := 410.0
	_icon_prev(Vector2(cx - 120, cy))
	draw_circle(Vector2(cx, cy), 42, ACC)
	if Media.is_playing():
		draw_rect(Rect2(cx - 15, cy - 18, 10, 36), BG)
		draw_rect(Rect2(cx + 5, cy - 18, 10, 36), BG)
	else:
		draw_colored_polygon(PackedVector2Array([Vector2(cx - 12, cy - 20), Vector2(cx - 12, cy + 20), Vector2(cx + 20, cy)]), BG)
	_icon_next(Vector2(cx + 120, cy))

func _icon_prev(c: Vector2) -> void:
	var col := TXT if Media.source == "music" else DIM
	draw_rect(Rect2(c.x - 18, c.y - 16, 6, 32), col)
	draw_colored_polygon(PackedVector2Array([Vector2(c.x + 18, c.y - 16), Vector2(c.x + 18, c.y + 16), Vector2(c.x - 10, c.y)]), col)

func _icon_next(c: Vector2) -> void:
	var col := TXT if Media.source == "music" else DIM
	draw_rect(Rect2(c.x + 12, c.y - 16, 6, 32), col)
	draw_colored_polygon(PackedVector2Array([Vector2(c.x - 18, c.y - 16), Vector2(c.x - 18, c.y + 16), Vector2(c.x + 10, c.y)]), col)

func _vinyl(c: Vector2, r: float) -> void:
	draw_circle(c, r, Color(0.02, 0.02, 0.025))
	for k in 6:
		draw_arc(c, r * (0.45 + k * 0.09), 0, TAU, 64, Color(1, 1, 1, 0.05), 2, true)
	var a := t * 1.5 if Media.is_playing() else 0.0
	draw_arc(c, r * 0.8, a, a + 0.9, 24, Color(1, 1, 1, 0.12), 6, true)
	draw_circle(c, r * 0.32, ACC)
	draw_circle(c, r * 0.06, BG)

func _clip(f: Font, s: String, sz: int, w: float) -> String:
	if f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x <= w:
		return s
	while s.length() > 1 and f.get_string_size(s + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > w:
		s = s.substr(0, s.length() - 1)
	return s + "…"
