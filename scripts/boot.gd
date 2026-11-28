extends Node
## Loading screen: streams the game scene, every car model and the fonts on a
## background thread, then builds the city behind the overlay and keeps it up
## for a moment so shaders compile before the player sees anything — no
## hitching when the game starts.

const TEX_LOGO := preload("res://assets/ui/asphalt/logo.png")
const TEX_BG := preload("res://assets/ui/asphalt/loading_bg.jpg")
const MAIN := "res://scenes/main.tscn"
const CITY := "res://assets/city/city_baked.scn"

var _paths: Array[String] = []
var _layer: CanvasLayer
var _bar: ProgressBar
var _status: Label
var _tip: Label
var _pct: Label
var _logo: TextureRect
var _shown := 0.0
var _phase := 0
var _t := 0.0
var _main: Node
var _keep := []
const TIPS := [
	["Respect the traffic lights — traffic stops on red.", "احترم إشارات المرور — العربيات بتقف في الأحمر."],
	["Slow down for speed bumps (مطب) on side streets.", "هدّي قبل المطبات في الشوارع الجانبية."],
	["The fuel station is downtown, next to Tahrir Square.", "البنزينة في وسط البلد جنب ميدان التحرير."],
	["Use the handbrake (Space) for tight turns.", "استخدم فرامل اليد (Space) في اللفات الضيقة."],
	["Open the map (Tab) and pick a place for GPS.", "افتح الخريطة (Tab) واختار مكان للـ GPS."],
	["Taxi pays more when you drive smoothly — every hit costs you.", "التاكسي بيدفع أكتر لو سوقت بهدوء — كل خبطة بتتخصم."],
	["Visit the mechanic in the garage to upgrade engine, brakes and tyres.", "روح للميكانيكي في الجراج وطوّر الموتور والفرامل والكاوتش."],
	["Delivery orders are timed — take the shortest road.", "طلبات الدليفري بالوقت — خد أقصر طريق."],
]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# v56: weak phones run physics at 30 Hz (interpolation keeps it smooth) --
	# halves the CPU cost of traffic + suspension on quad-core chips.
	if Save.low_end():
		Engine.physics_ticks_per_second = 30
	_build_ui()
	Bgm.play("loading")
	_paths.append(MAIN)
	# v49: stream the (big) baked city on the loader thread too, so the
	# blocking step after the bar is only node creation — slow phones no longer
	# freeze for a minute (Android "not responding") on the city file.
	if ResourceLoader.exists(CITY):
		_paths.append(CITY)
	# v56: weak phones only preload the car you'll actually drive; the rest
	# load on demand later (saves a big chunk of boot RAM on <=3 GB phones).
	var preload_ids: Array = [String(Save.data.get("selected", Save.DEFAULT_CAR))] if Save.low_end() else Save.CARS.keys()
	for id in preload_ids:
		var m := String(Save.CARS[id].model)
		if ResourceLoader.exists("res://assets/cars/lite/%s.scn" % id):
			m = "res://assets/cars/lite/%s.scn" % id
		if not m in _paths:
			_paths.append(m)
	for f in ["res://assets/fonts/Cairo.ttf", "res://assets/fonts/Lalezar-Regular.ttf", "res://assets/fonts/Rajdhani-Bold.ttf", "res://assets/fonts/ReemKufi_wght.ttf"]:
		_paths.append(f)
	for p in _paths:
		ResourceLoader.load_threaded_request(p, "", true)

func _ar() -> bool:
	return String(Save.data.settings.get("lang", "ar")) == "ar"

func _build_ui() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 120
	add_child(_layer)
	var bg := TextureRect.new()
	bg.texture = TEX_BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_layer.add_child(bg)
	# v34: bottom-heavy gradient so the night skyline stays visible on top
	var shade := TextureRect.new()
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	gr.colors = PackedColorArray([Color(0.01, 0.015, 0.04, 0.35), Color(0.01, 0.015, 0.04, 0.45), Color(0.01, 0.012, 0.03, 0.96)])
	gt.gradient = gr
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	shade.texture = gt
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(shade)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 14)
	_layer.add_child(col)
	var logo := TextureRect.new()
	logo.texture = TEX_LOGO
	logo.custom_minimum_size = Vector2(0, 250)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	col.add_child(logo)
	_logo = logo
	var font: Font = load("res://assets/fonts/Cairo.ttf")
	var f_title: Font = load("res://assets/fonts/Lalezar-Regular.ttf")
	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.add_theme_font_override("font", f_title)
	_status.add_theme_font_size_override("font_size", 28)
	_status.add_theme_color_override("font_color", Color(1.0, 0.82, 0.42))
	_status.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_status.add_theme_constant_override("outline_size", 6)
	col.add_child(_status)
	var holder := CenterContainer.new()
	col.add_child(holder)
	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(560, 18)
	_bar.show_percentage = false
	var bgs := StyleBoxFlat.new()
	bgs.bg_color = Color(0, 0, 0, 0.55)
	bgs.border_color = Color(0.95, 0.72, 0.3, 0.55)
	bgs.set_border_width_all(2)
	bgs.set_corner_radius_all(9)
	var fgs := StyleBoxFlat.new()
	fgs.bg_color = Color(0.98, 0.72, 0.2)
	fgs.border_color = Color(1.0, 0.9, 0.6)
	fgs.border_width_top = 2
	fgs.set_corner_radius_all(9)
	fgs.shadow_color = Color(1.0, 0.65, 0.15, 0.45)
	fgs.shadow_size = 10
	_bar.add_theme_stylebox_override("background", bgs)
	_bar.add_theme_stylebox_override("fill", fgs)
	holder.add_child(_bar)
	_pct = Label.new()
	_pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pct.add_theme_font_override("font", load("res://assets/fonts/Rajdhani-Bold.ttf"))
	_pct.add_theme_font_size_override("font_size", 22)
	_pct.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	col.add_child(_pct)
	_tip = Label.new()
	_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip.custom_minimum_size = Vector2(700, 0)
	_tip.add_theme_font_override("font", font)
	_tip.add_theme_font_size_override("font_size", 20)
	_tip.add_theme_color_override("font_color", Color(1, 1, 1, 0.8))
	_tip.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	_tip.add_theme_constant_override("outline_size", 4)
	var tc := CenterContainer.new()
	col.add_child(tc)
	tc.add_child(_tip)
	var tip: Array = TIPS[randi() % TIPS.size()]
	_tip.text = ("💡 " if false else "") + (("نصيحة: " + tip[1]) if _ar() else ("Tip: " + tip[0]))
	_status.text = "جاري تحميل العربيات والمدينة…" if _ar() else "Loading cars and city…"

func _process(dt: float) -> void:
	_t += dt
	if _pct and _bar:
		_pct.text = "%d%%" % int(_bar.value)
	if _logo:
		_logo.pivot_offset = _logo.size * 0.5
		var k := 1.0 + 0.025 * sin(Time.get_ticks_msec() * 0.0025)
		_logo.scale = Vector2(k, k)
	match _phase:
		0:
			var total := 0.0
			var done := true
			for p in _paths:
				var prog := []
				var st := ResourceLoader.load_threaded_get_status(p, prog)
				if st == ResourceLoader.THREAD_LOAD_LOADED:
					total += 1.0
				elif st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
					total += float(prog[0]) if prog.size() > 0 else 0.0
					done = false
				else:
					total += 1.0   # failed: let the game report it normally
			var target := total / float(_paths.size()) * 0.7
			_shown = move_toward(_shown, target, dt * 1.5)
			_bar.value = _shown * 100.0
			if done and _shown >= target - 0.001:
				for p in _paths:
					_keep.append(ResourceLoader.load_threaded_get(p))   # keep them cached
				_phase = 1
				_t = 0.0
				_status.text = "تجهيز الشوارع والمباني والإشارات…" if _ar() else "Building streets, buildings and traffic…"
		1:
			# give the label one frame to show, then build the city (blocking)
			if _t > 0.08:
				var scene: PackedScene = load(MAIN)
				_main = scene.instantiate()
				get_tree().root.add_child(_main)
				get_tree().current_scene = _main
				# v49: the city is instanced now — drop the packed copy (tens of MB)
				_keep = _keep.filter(func(r): return not (r is PackedScene and (r as PackedScene).resource_path == CITY))
				# v50: the warm-up runs on EVERY phone again (skipping it on weak
				# GPUs made shaders compile while driving = stutter + pop-in).
				# Weak GPUs render it at a quarter resolution so it costs nothing.
				_phase = 2
				_t = 0.0
				_status.text = "تسخين الجرافيكس…" if _ar() else "Warming up graphics…"
		2:
			# v26: draw EVERYTHING once behind the overlay (all shops, bumps,
			# signs, parked cars, far details, rain) so every mesh is on the GPU
			# and every shader pipeline is compiled before the player drives:
			# nothing pops in or hitches the first time it comes into view.
			_warm_frames += 1
			if _warm_frames == 2:
				_warmup_begin()
			elif _warm_frames == 8:
				_warmup_end()
			_shown = move_toward(_shown, 1.0, dt * 0.35)
			_bar.value = _shown * 100.0
			if _t > 1.6 and _shown >= 0.999 and _warm_frames > 8:
				_phase = 3
				_t = 0.0
		3:
			var a := 1.0 - clampf(_t / 0.5, 0.0, 1.0)
			for c in _layer.get_children():
				if c is CanvasItem:
					(c as CanvasItem).modulate.a = a
			if a <= 0.0:
				queue_free()

# ------------------------------------------------------------- v26 ----
var _warm_frames := 0
var _warm_saved := []
var _warm_cam: Camera3D
var _warm_prev_cam: Camera3D
var _warm_rain: Array = []
var _warm_scale := -1.0

func _warmup_begin() -> void:
	if _main == null:
		return
	var box := AABB(); var first := true
	var stack: Array = [_main]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is GeometryInstance3D:
			var g := n as GeometryInstance3D
			if g.visibility_range_begin > 0.0 or g.visibility_range_end > 0.0:
				_warm_saved.append([g, g.visibility_range_begin, g.visibility_range_end])
				g.visibility_range_begin = 0.0
				g.visibility_range_end = 0.0
			if n is VisualInstance3D and g.is_visible_in_tree():
				var b: AABB = g.global_transform * g.get_aabb()
				if b.size.length() < 2000.0:
					box = b if first else box.merge(b)
					first = false
		if n is GPUParticles3D and not (n as GPUParticles3D).emitting:
			(n as GPUParticles3D).emitting = true
			_warm_rain.append(n)
		stack.append_array(n.get_children())
	if first:
		return
	_warm_scale = get_viewport().scaling_3d_scale
	if Save.low_end():
		get_viewport().scaling_3d_scale = 0.25
	_warm_prev_cam = get_viewport().get_camera_3d()
	_warm_cam = Camera3D.new()
	_warm_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_warm_cam.size = maxf(box.size.x, box.size.z) * 1.05
	_warm_cam.near = 0.5
	_warm_cam.far = box.size.y + 600.0
	_main.add_child(_warm_cam)
	var c := box.get_center()
	_warm_cam.global_transform = Transform3D(Basis.looking_at(Vector3.DOWN, Vector3.FORWARD), Vector3(c.x, box.end.y + 300.0, c.z))
	_warm_cam.make_current()

func _warmup_end() -> void:
	if _warm_scale > 0.0:
		get_viewport().scaling_3d_scale = _warm_scale   # v50: normal scale back
		_warm_scale = -1.0
	for e in _warm_saved:
		if is_instance_valid(e[0]):
			(e[0] as GeometryInstance3D).visibility_range_begin = e[1]
			(e[0] as GeometryInstance3D).visibility_range_end = e[2]
	_warm_saved.clear()
	for r in _warm_rain:
		if is_instance_valid(r):
			(r as GPUParticles3D).emitting = false
	_warm_rain.clear()
	if _warm_cam:
		if is_instance_valid(_warm_prev_cam):
			_warm_prev_cam.make_current()
		_warm_cam.queue_free()
		_warm_cam = null

