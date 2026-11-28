extends PanelContainer
class_name MediaPanel
## v34 (ع الأسفلت): redesigned in-car radio / music sheet.
## Source tiles (Radio OR Music, never both), now-playing card with cover /
## station logo + progress or LIVE badge, round transport buttons with drawn
## icons, volume slider, import / scan and the song list.

var font: Font
var f_num: Font
var f_title: Font
var _list: VBoxContainer
var _now: Label
var _sub: Label
var _st: Label
var _art: TextureRect
var _prog: ProgressBar
var _live: Label
var _btn_radio: Button
var _btn_music: Button
var _btn_play: Button
var _play_icon: Control
var _dlg: FileDialog
var _waiting_permission := false
var u := 1.0

const ACC := Color(0.98, 0.72, 0.22)      # gold — matches the game menus
const ACC2 := Color(0.16, 0.78, 0.70)     # teal for "live"
const BG := Color(0.035, 0.04, 0.06, 0.96)
const CARD := Color(0.09, 0.10, 0.13, 1.0)

func _ready() -> void:
	f_title = load("res://assets/fonts/Lalezar-Regular.ttf")
	var s := get_viewport().get_visible_rect().size
	u = clampf(s.y / 720.0, 0.7, 2.0)
	var w := minf(660.0 * u, s.x - 40.0)
	var h := minf(600.0 * u, s.y - 40.0)
	size = Vector2(w, h)
	position = Vector2((s.x - w) * 0.5, (s.y - h) * 0.5)
	var sb := StyleBoxFlat.new()
	sb.bg_color = BG
	sb.set_corner_radius_all(int(26 * u))
	sb.border_color = Color(ACC, 0.55)
	sb.set_border_width_all(1)
	sb.border_width_top = int(4 * u)
	sb.shadow_color = Color(0, 0, 0, 0.6)
	sb.shadow_size = int(30 * u)
	sb.set_content_margin_all(18 * u)
	add_theme_stylebox_override("panel", sb)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	# v34: mashrabiya pattern + warm glow behind the sheet (Egyptian style)
	var deco := Control.new()
	deco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(deco)
	var pat := TextureRect.new()
	pat.texture = load("res://assets/ui/asphalt/pattern.jpg")
	pat.stretch_mode = TextureRect.STRETCH_TILE
	pat.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pat.set_anchors_preset(Control.PRESET_FULL_RECT)
	pat.offset_left = -18 * u; pat.offset_top = -18 * u; pat.offset_right = 18 * u; pat.offset_bottom = 18 * u
	pat.modulate = Color(1, 1, 1, 0.07)
	pat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	deco.add_child(pat)
	var glow := TextureRect.new()
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.colors = PackedColorArray([Color(ACC, 0.22), Color(ACC, 0.0)])
	gt.gradient = gr
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.85, 0.0)
	gt.fill_to = Vector2(0.2, 0.7)
	glow.texture = gt
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.stretch_mode = TextureRect.STRETCH_SCALE
	glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	deco.add_child(glow)
	var sc_all := ScrollContainer.new()
	sc_all.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(sc_all)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", int(12 * u))
	sc_all.add_child(v)
	# --- header ---
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", int(10 * u))
	v.add_child(top)
	var close := _round_btn("close", 48 * u, func(): queue_free())
	top.add_child(close)
	var ttl := _label("الراديو والموسيقى", int(32 * u), f_title)
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ttl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ttl.add_theme_color_override("font_color", ACC)
	top.add_child(ttl)
	var note := _icon("note", Vector2(40, 40) * u, ACC)
	top.add_child(note)
	# --- source tiles ---
	var src := HBoxContainer.new()
	src.add_theme_constant_override("separation", int(12 * u))
	v.add_child(src)
	_btn_music = _tile("موسيقى الهاتف", "أغانيك من الموبايل", "note", func(): Media.play_music())
	_btn_radio = _tile("إذاعة القرآن الكريم", "بث مباشر من القاهرة", "radio", func(): Media.play_radio())
	src.add_child(_btn_music)
	src.add_child(_btn_radio)
	# --- now playing card ---
	var card := PanelContainer.new()
	var csb := StyleBoxFlat.new()
	csb.bg_color = CARD
	csb.set_corner_radius_all(int(20 * u))
	csb.set_content_margin_all(14 * u)
	csb.border_color = Color(1, 1, 1, 0.06)
	csb.set_border_width_all(1)
	card.add_theme_stylebox_override("panel", csb)
	v.add_child(card)
	var ch := HBoxContainer.new()
	ch.add_theme_constant_override("separation", int(16 * u))
	card.add_child(ch)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_theme_constant_override("separation", int(4 * u))
	ch.add_child(info)
	_now = _label("", int(26 * u), f_title)
	_now.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_now.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_now.clip_text = true
	info.add_child(_now)
	_sub = _label("", int(18 * u))
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_sub.modulate = Color(1, 1, 1, 0.65)
	_sub.clip_text = true
	info.add_child(_sub)
	var pr := HBoxContainer.new()
	info.add_child(pr)
	_prog = ProgressBar.new()
	_prog.show_percentage = false
	_prog.custom_minimum_size = Vector2(0, 8 * u)
	_prog.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_prog.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var pb := StyleBoxFlat.new()
	pb.bg_color = Color(1, 1, 1, 0.1)
	pb.set_corner_radius_all(4)
	var pf := StyleBoxFlat.new()
	pf.bg_color = ACC
	pf.set_corner_radius_all(4)
	_prog.add_theme_stylebox_override("background", pb)
	_prog.add_theme_stylebox_override("fill", pf)
	pr.add_child(_prog)
	_live = _label("● مباشر", int(18 * u))
	_live.add_theme_color_override("font_color", ACC2)
	pr.add_child(_live)
	_st = _label("", int(16 * u))
	_st.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_st.modulate = Color(0.7, 0.75, 0.8)
	info.add_child(_st)
	var art_box := PanelContainer.new()
	var asb := StyleBoxFlat.new()
	asb.bg_color = Color(0, 0, 0, 0.5)
	asb.set_corner_radius_all(int(14 * u))
	asb.set_content_margin_all(4)
	art_box.add_theme_stylebox_override("panel", asb)
	ch.add_child(art_box)
	_art = TextureRect.new()
	_art.custom_minimum_size = Vector2(110, 110) * u
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_art.clip_contents = true
	art_box.add_child(_art)
	# --- transport ---
	var tr := HBoxContainer.new()
	tr.alignment = BoxContainer.ALIGNMENT_CENTER
	tr.add_theme_constant_override("separation", int(18 * u))
	v.add_child(tr)
	tr.add_child(_round_btn("stop", 58 * u, func(): Media.stop()))
	tr.add_child(_round_btn("next", 64 * u, func(): Media.next()))
	_btn_play = _round_btn("play", 84 * u, func(): _play_pause(), true)
	_play_icon = _btn_play.get_child(0)
	tr.add_child(_btn_play)
	tr.add_child(_round_btn("prev", 64 * u, func(): Media.prev()))
	# --- volume ---
	var vr := HBoxContainer.new()
	vr.add_theme_constant_override("separation", int(10 * u))
	v.add_child(vr)
	var sl := HSlider.new()
	sl.min_value = 0.0
	sl.max_value = 1.0
	sl.step = 0.05
	sl.value = Media.volume
	sl.custom_minimum_size = Vector2(0, 40 * u)
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.value_changed.connect(func(x): Media.set_volume(x))
	vr.add_child(sl)
	vr.add_child(_icon("speaker", Vector2(34, 34) * u, Color(1, 1, 1, 0.8)))
	# --- import ---
	var imp := HBoxContainer.new()
	imp.add_theme_constant_override("separation", int(10 * u))
	v.add_child(imp)
	var b1 := _btn("+ استيراد أغاني", int(20 * u), func(): _open_dialog())
	var b2 := _btn("بحث تلقائي في الهاتف", int(20 * u), func(): _scan())
	for b in [b2, b1]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 54 * u
		imp.add_child(b)
	var lt := _label("قائمة الأغاني", int(20 * u), f_title)
	lt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lt.modulate = Color(1, 1, 1, 0.7)
	v.add_child(lt)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(_list)
	Media.changed.connect(_refresh)
	Media.library_changed.connect(_fill_list)
	_fill_list()
	_refresh()
	if OS.get_name() == "Android":
		get_tree().on_request_permissions_result.connect(_permission_result)
	# drag the whole sheet with a finger
	sc_all.gui_input.connect(func(ev):
		if ev is InputEventScreenDrag:
			sc_all.scroll_vertical -= int(ev.relative.y))
	scale = Vector2(0.94, 0.94)
	pivot_offset = size * 0.5
	modulate.a = 0.0
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "scale", Vector2.ONE, 0.25)
	tw.tween_property(self, "modulate:a", 1.0, 0.18)

func _process(_dt: float) -> void:
	if _prog == null:
		return
	var music := Media.source == "music"
	_prog.visible = music
	_live.visible = Media.source == "radio"
	if music:
		var L := Media.length()
		_prog.value = (Media.position() / L * 100.0) if L > 0.0 else 0.0
	if _play_icon:
		var want := "pause" if Media.is_playing() else "play"
		if _play_icon.get_meta("kind") != want:
			_play_icon.set_meta("kind", want)
			_play_icon.queue_redraw()

func _label(t: String, sz: int, f: Font = null) -> Label:
	var l := Label.new()
	l.text = t
	var ff: Font = f if f else font
	if ff: l.add_theme_font_override("font", ff)
	l.add_theme_font_size_override("font_size", sz)
	return l

func _sbox(col: Color, r: float, border := Color(1, 1, 1, 0.08), bw := 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(r))
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.anti_aliasing = true
	return sb

func _btn(t: String, sz: int, cb: Callable) -> Button:
	var b := Button.new()
	b.text = t
	if font: b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", sz)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	b.add_theme_stylebox_override("normal", _sbox(CARD, 14 * u))
	b.add_theme_stylebox_override("hover", _sbox(CARD.lightened(0.06), 14 * u, Color(ACC, 0.5)))
	b.add_theme_stylebox_override("pressed", _sbox(Color(ACC, 0.25), 14 * u, ACC, 2))
	b.add_theme_stylebox_override("hover_pressed", _sbox(Color(ACC, 0.25), 14 * u, ACC, 2))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", Color(0.95, 0.94, 0.9))
	b.add_theme_color_override("font_pressed_color", ACC.lightened(0.3))
	return b

func _tile(t: String, sub: String, ic: String, cb: Callable) -> Button:
	var b := _btn("", 1, cb)
	b.toggle_mode = true
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = 92 * u
	var h := HBoxContainer.new()
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 12 * u
	h.offset_right = -12 * u
	h.alignment = BoxContainer.ALIGNMENT_END
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var tv := VBoxContainer.new()
	tv.alignment = BoxContainer.ALIGNMENT_CENTER
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 0)
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(tv)
	var l1 := _label(t, int(22 * u), f_title)
	l1.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.add_child(l1)
	var l2 := _label(sub, int(15 * u))
	l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l2.modulate = Color(1, 1, 1, 0.6)
	l2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.add_child(l2)
	if ic == "radio" and Media.radio_logo:
		var lg := TextureRect.new()
		lg.texture = Media.radio_logo
		lg.custom_minimum_size = Vector2(62, 62) * u
		lg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		lg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		lg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		lg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(lg)
	else:
		var icn := _icon(ic, Vector2(58, 58) * u, ACC)
		icn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(icn)
	return b

func _round_btn(kind: String, d: float, cb: Callable, hero := false) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(d, d)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(cb)
	var base := ACC if hero else CARD
	b.add_theme_stylebox_override("normal", _sbox(base, d * 0.5, Color(1, 1, 1, 0.12)))
	b.add_theme_stylebox_override("hover", _sbox(base.lightened(0.1), d * 0.5, Color(ACC, 0.7)))
	b.add_theme_stylebox_override("pressed", _sbox(base.darkened(0.2), d * 0.5, ACC, 2))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var ic := _icon(kind, Vector2(d, d), Color(0.05, 0.05, 0.07) if hero else Color(0.95, 0.94, 0.9))
	ic.set_anchors_preset(Control.PRESET_FULL_RECT)
	b.add_child(ic)
	return b

## Vector icons drawn in code (no glyph / font dependency).
func _icon(kind: String, sz: Vector2, col: Color) -> Control:
	var c := Control.new()
	c.custom_minimum_size = sz
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set_meta("kind", kind)
	c.draw.connect(_draw_icon.bind(c, col))
	return c

func _draw_icon(c: Control, col: Color) -> void:
	var k: String = c.get_meta("kind")
	var s := c.size
	var m := s * 0.5
	var r := minf(s.x, s.y) * 0.5
	match k:
		"play":
			c.draw_colored_polygon(PackedVector2Array([m + Vector2(-r * 0.28, -r * 0.42), m + Vector2(r * 0.45, 0), m + Vector2(-r * 0.28, r * 0.42)]), col)
		"pause":
			c.draw_rect(Rect2(m + Vector2(-r * 0.34, -r * 0.4), Vector2(r * 0.24, r * 0.8)), col)
			c.draw_rect(Rect2(m + Vector2(r * 0.1, -r * 0.4), Vector2(r * 0.24, r * 0.8)), col)
		"next", "prev":
			var sg := 1.0 if k == "next" else -1.0
			for o in [-0.3, 0.12]:
				var ox: float = r * float(o) * sg
				c.draw_colored_polygon(PackedVector2Array([m + Vector2(ox - r * 0.0 * sg, -r * 0.32), m + Vector2(ox + r * 0.36 * sg, 0), m + Vector2(ox, r * 0.32)]), col)
		"stop":
			c.draw_rect(Rect2(m - Vector2.ONE * r * 0.28, Vector2.ONE * r * 0.56), col)
		"close":
			c.draw_line(m + Vector2(-r, -r) * 0.32, m + Vector2(r, r) * 0.32, col, 3.0 * u, true)
			c.draw_line(m + Vector2(r, -r) * 0.32, m + Vector2(-r, r) * 0.32, col, 3.0 * u, true)
		"note":
			c.draw_circle(m + Vector2(-r * 0.3, r * 0.45), r * 0.24, col)
			c.draw_circle(m + Vector2(r * 0.45, r * 0.3), r * 0.24, col)
			c.draw_line(m + Vector2(-r * 0.08, r * 0.45), m + Vector2(-r * 0.08, -r * 0.6), col, r * 0.12)
			c.draw_line(m + Vector2(r * 0.67, r * 0.3), m + Vector2(r * 0.67, -r * 0.75), col, r * 0.12)
			c.draw_line(m + Vector2(-r * 0.08, -r * 0.6), m + Vector2(r * 0.67, -r * 0.75), col, r * 0.22)
		"radio":
			c.draw_rect(Rect2(m + Vector2(-r * 0.8, -r * 0.3), Vector2(r * 1.6, r * 1.0)), col, false, 3.0)
			c.draw_circle(m + Vector2(r * 0.35, r * 0.2), r * 0.25, col)
			c.draw_line(m + Vector2(-r * 0.6, -r * 0.3), m + Vector2(r * 0.4, -r * 0.85), col, 3.0)
		"speaker":
			c.draw_colored_polygon(PackedVector2Array([m + Vector2(-r * 0.7, -r * 0.25), m + Vector2(-r * 0.35, -r * 0.25), m + Vector2(r * 0.05, -r * 0.6), m + Vector2(r * 0.05, r * 0.6), m + Vector2(-r * 0.35, r * 0.25), m + Vector2(-r * 0.7, r * 0.25)]), col)
			c.draw_arc(m + Vector2(r * 0.05, 0), r * 0.4, -0.8, 0.8, 12, col, 2.0, true)
			c.draw_arc(m + Vector2(r * 0.05, 0), r * 0.7, -0.8, 0.8, 12, col, 2.0, true)

func _play_pause() -> void:
	if Media.source == "off":
		if Media.tracks.is_empty():
			Media.play_radio()
		else:
			Media.play_music()
	else:
		Media.toggle_pause()

func _refresh() -> void:
	if not is_inside_tree():
		return
	_btn_radio.set_pressed_no_signal(Media.source == "radio")
	_btn_music.set_pressed_no_signal(Media.source == "music")
	match Media.source:
		"radio":
			_now.text = Media.RADIO_NAME
			_sub.text = "من القاهرة • على مدار الساعة"
			_art.texture = Media.radio_logo
		"music":
			_now.text = Media.title
			_sub.text = Media.artist if Media.artist != "" else "موسيقى الهاتف"
			_art.texture = Media.art if Media.art else load("res://assets/ui/asphalt/icon.png")
		_:
			_now.text = "اختار تشغل إيه"
			_sub.text = "راديو أو أغانيك"
			_art.texture = load("res://assets/ui/asphalt/icon.png")
	_st.text = Media.status
	# v34: the LIVE badge already says "مباشر" — don't repeat it
	_st.visible = not (Media.source == "radio" and (Media.status.strip_edges() in ["مباشر", "بث مباشر", "● مباشر"] or Media.status.strip_edges() == ""))
	_fill_list()

func _fill_list() -> void:
	if _list == null:
		return
	for c in _list.get_children():
		c.queue_free()
	if Media.tracks.is_empty():
		var l := _label("لا توجد أغاني بعد — اضغط استيراد", int(18 * u))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.modulate = Color(0.6, 0.65, 0.7)
		_list.add_child(l)
		return
	for i in Media.tracks.size():
		var nm := Media.tracks[i].get_file().get_basename()
		var on := i == Media.index and Media.source == "music"
		var b := _btn(("●  " if on else "") + nm, int(19 * u), func(): Media.play_music(i))
		b.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.custom_minimum_size.y = 48 * u
		if on:
			b.add_theme_color_override("font_color", ACC)
		_list.add_child(b)

func _open_dialog() -> void:
	if OS.get_name() == "Android":
		OS.request_permissions()
	_dlg = FileDialog.new()
	_dlg.access = FileDialog.ACCESS_FILESYSTEM
	_dlg.file_mode = FileDialog.FILE_MODE_OPEN_FILES
	_dlg.filters = PackedStringArray(["*.mp3, *.ogg, *.wav ; Audio"])
	_dlg.use_native_dialog = true
	_dlg.title = "اختار الأغاني"
	var start := OS.get_system_dir(OS.SYSTEM_DIR_MUSIC)
	if OS.get_name() == "Android":
		start = "/storage/emulated/0/"
	_dlg.current_dir = start
	_dlg.files_selected.connect(func(paths: PackedStringArray):
		var n := Media.import_files(paths)
		_st.text = "تمت إضافة %d أغنية" % n
		if n > 0 and Media.source != "radio":
			Media.play_music(Media.tracks.size() - 1 if Media.index < 0 else Media.index))
	_dlg.file_selected.connect(func(path: String):
		var n := Media.import_files(PackedStringArray([path]))
		_st.text = "تمت إضافة %d أغنية" % n)
	get_tree().root.add_child(_dlg)
	var s := get_viewport().get_visible_rect().size
	_dlg.popup_centered(Vector2i(int(s.x * 0.9), int(s.y * 0.9)))

func _scan() -> void:
	if OS.get_name() == "Android" and not _has_audio_permission():
		_waiting_permission = true
		_st.visible = true
		_st.text = "اسمح للعبة بالوصول للصوتيات عشان يبدأ البحث"
		OS.request_permissions()
		return
	if Media.scanning:
		_st.visible = true
		_st.text = "البحث شغال بالفعل…"
		return
	_st.visible = true
	_st.text = "جاري البحث في الهاتف… تقدر تكمل سواقة"
	if not Media.scan_done.is_connected(_on_scan_done):
		Media.scan_done.connect(_on_scan_done, CONNECT_ONE_SHOT)
	if not Media.scan_phone_async():
		_st.text = "تعذر بدء البحث — جرّب تاني"

func _has_audio_permission() -> bool:
	var granted := OS.get_granted_permissions()
	return "android.permission.READ_MEDIA_AUDIO" in granted or "android.permission.READ_EXTERNAL_STORAGE" in granted

func _permission_result(_permission: String, granted: bool) -> void:
	if not _waiting_permission:
		return
	if _has_audio_permission():
		_waiting_permission = false
		_scan()
	elif not granted:
		_st.visible = true
		_st.text = "الوصول للصوتيات مرفوض — اسمح به من إعدادات الهاتف، أو اختار «استيراد أغاني»"

func _on_scan_done(n: int, total: int) -> void:
	if not is_inside_tree():
		return
	_st.visible = true
	if n > 0:
		_st.text = "تمت إضافة %d أغنية جديدة" % n
		if Media.source != "radio":
			Media.play_music(Media.tracks.size() - n)
	elif Media.scan_failed > 0:
		_st.text = "تعذر قراءة %d ملف — جرّب استيرادها بنفسك" % Media.scan_failed
	elif total > 0:
		_st.text = "كل الأغاني اللي على الهاتف (%d) موجودة بالفعل" % total
	else:
		_st.text = "مالقيناش أغاني — جرّب «استيراد أغاني» واختارها بنفسك"
	if Media.scan_partial:
		_st.text += " • البحث جزئي؛ اختار الملفات الناقصة من الاستيراد"
