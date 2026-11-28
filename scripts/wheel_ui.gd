extends Control
## ARKAB touch controls (v21): photo-real steering wheel with a horn hub,
## photo-real aluminium pedals that tilt when pressed, a real carbon shifter
## gate whose leather lever SLIDES between P/R/N/D, a push-start button, and
## chrome/glass dashboard buttons with crisp vector icons.
## Every texture is a cut-out PNG with a fully transparent background.
var angle := 0.0
var label := ""
var kind := "wheel"           # wheel | pedal | selector | engine | button
var icon := ""                # left | right | hazard | cam | lights | pause | map | jobs | hand
var pressed := false          # finger is down
var active := false           # feature is on (indicator blinking, lights on…)
var engine_on := false
var horn_on := false          # wheel hub pressed
var accent := Color(0.86, 0.69, 0.38)
var on_color := Color(0.22, 1.0, 0.45)
var font: Font
var depression := 0.0
var glow_t := 0.0
var knob_pos := -1.0          # animated lever position (0=P … 3=D)
## v51: realistic photo emblem inside the chrome ring (replaces the vector
## icon) and a half-turn spin of the knurled bezel every time it is pressed
var photo: Texture2D
var spin := 0.0
var spin_to := 0.0
var _was_pressed := false

var wheel_texture: Texture2D = preload("res://assets/ui/controls/wheel_v3.png")
## v55: per-car skin of the touch steering wheel ("" = the standard wheel,
## "hiace" = the microbus' own Toyota OEM wheel rendered from its 3D model).
const WHEEL_STD := preload("res://assets/ui/controls/wheel_v3.png")
const WHEEL_HIACE := "res://assets/ui/controls/wheel_hiace.png"
var skin := ""
var hub := HUB
func set_skin(k: String) -> void:
	if k == skin:
		return
	skin = k
	if k == "hiace" and ResourceLoader.exists(WHEEL_HIACE):
		wheel_texture = load(WHEEL_HIACE)
		hub = 0.165       # Toyota horn pad (the emblem pad in the middle)
	else:
		wheel_texture = WHEEL_STD
		hub = HUB
	queue_redraw()
var gas_texture := preload("res://assets/ui/controls/gas_v3.png")
var brake_texture := preload("res://assets/ui/controls/brake_v3.png")
var gate_texture := preload("res://assets/ui/controls/gate_v3.png")
var knob_texture := preload("res://assets/ui/controls/gear_knob.png")
var stick_texture := preload("res://assets/ui/controls/knob_v3.png")
var btn_texture := preload("res://assets/ui/controls/btn_v3.png")
var start_texture := preload("res://assets/ui/arkab/start_btn.png")

const GOLD := Color(0.86, 0.69, 0.38)
const GATES := ["P", "R", "N", "D"]
# slot measured on gear_gate.png (fractions of the texture)
const SLOT_X := 0.5
const SLOT_TOP := 0.20
const SLOT_BOT := 0.80
const HUB := 0.17             # horn hub radius as a fraction of wheel size

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func _process(dt: float) -> void:
	glow_t += dt
	var redraw := false
	if pressed and not _was_pressed:
		spin_to += PI
	_was_pressed = pressed
	if absf(spin_to - spin) > 0.001:
		spin = lerpf(spin, spin_to, 1.0 - exp(-11.0 * dt))
		if absf(spin_to - spin) < 0.002: spin = spin_to
		redraw = true
	var next := move_toward(depression, 1.0 if pressed else 0.0, dt * 9.0)
	if next != depression:
		depression = next
		redraw = true
	if kind == "selector":
		var sel := float(GATES.find(label))
		if sel >= 0.0:
			if knob_pos < 0.0:
				knob_pos = sel
				redraw = true
			var k := lerpf(knob_pos, sel, 1.0 - exp(-14.0 * dt))
			if absf(k - sel) < 0.002: k = sel
			if k != knob_pos:
				knob_pos = k
				redraw = true
	if redraw or kind == "engine" or active or horn_on:
		queue_redraw()

func _draw() -> void:
	var r := minf(size.x, size.y) * 0.5
	var c := size * 0.5
	match kind:
		"wheel": _wheel(c, r)
		"pedal": _pedal(label == "brake")
		"selector": _selector()
		"engine": _engine(c, r)
		"icon_only": _icon(size * 0.5, bake_r, bake_color)
		_: _round(c, r)

func _fit(tex: Texture2D, box: Vector2) -> Vector2:
	var ts := tex.get_size()
	var k := minf(box.x / ts.x, box.y / ts.y)
	return ts * k

# ------------------------------------------------------------------ wheel --
func _wheel(c: Vector2, r: float) -> void:
	var s := _fit(wheel_texture, size)
	# soft drop shadow under the rim
	for i in 3:
		draw_circle(c + Vector2(0, r * 0.05), r * (0.99 - i * 0.02), Color(0, 0, 0, 0.10))
	draw_set_transform(c, angle, Vector2.ONE)
	draw_texture_rect(wheel_texture, Rect2(-s * 0.5, s), false)
	if horn_on:
		# hub pushed in: darker face + warm ring
		draw_circle(Vector2.ZERO, s.x * hub * 0.92, Color(0, 0, 0, 0.30))
		_glow_ring(Vector2.ZERO, s.x * hub, GOLD, maxf(2.0, r * 0.03), 0.9)
	draw_set_transform(Vector2.ZERO)

## soft glow: ONE pre-built mesh with alpha-graded bands, drawn with modulate
var _glow_mesh: ArrayMesh
var _glow_key := Vector2.ZERO
func _build_glow(rad: float, width: float) -> ArrayMesh:
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var SEG := 64
	var prof := [[-width * 3.2, 0.0], [-width * 1.2, 0.22], [-width * 0.3, 0.9], [0.0, 1.0],
		[width * 0.3, 0.9], [width * 1.2, 0.22], [width * 3.2, 0.0]]
	for b in prof.size() - 1:
		var r0: float = rad + prof[b][0]
		var r1: float = rad + prof[b + 1][0]
		var a0: float = prof[b][1]
		var a1: float = prof[b + 1][1]
		for k in SEG:
			var t0 := TAU * k / SEG
			var t1 := TAU * (k + 1) / SEG
			var d0 := Vector2(cos(t0), sin(t0))
			var d1 := Vector2(cos(t1), sin(t1))
			var q := [d0 * r0, d1 * r0, d1 * r1, d0 * r0, d1 * r1, d0 * r1]
			var qa := [a0, a0, a1, a0, a1, a1]
			for i in 6:
				pts.append(q[i])
				cols.append(Color(1, 1, 1, qa[i]))
	var am := ArrayMesh.new()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pts
	arr[Mesh.ARRAY_COLOR] = cols
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return am

func _glow_ring(c: Vector2, rad: float, col: Color, width: float, strength: float) -> void:
	if _glow_mesh == null or _glow_key != Vector2(rad, width):
		_glow_mesh = _build_glow(rad, width)
		_glow_key = Vector2(rad, width)
	draw_mesh(_glow_mesh, null, Transform2D(0.0, c), Color(col.lightened(0.25), clampf(strength, 0.0, 1.0)))

# ----------------------------------------------------------------- engine --
func _engine(c: Vector2, r: float) -> void:
	var s := r * 2.0 * (1.0 - depression * 0.05)
	draw_circle(c + Vector2(0, r * 0.06), r * 0.98, Color(0, 0, 0, 0.5))
	var col := Color(0.25, 0.85, 1.0) if engine_on else Color(1.0, 0.22, 0.12)
	var pulse := 1.0 if engine_on else 0.55 + 0.45 * sin(glow_t * 3.2)
	draw_texture_rect(start_texture, Rect2(c - Vector2(s, s) * 0.5, Vector2(s, s)), false)
	_glow_ring(c, s * 0.5 * 0.80, col, maxf(2.0, r * 0.045), pulse)
	if pressed:
		draw_circle(c, s * 0.38, Color(1, 1, 1, 0.06))

# ---------------------------------------------------------------- buttons --
func _round(c: Vector2, r: float) -> void:
	var lit := active
	var col := on_color if icon in ["left", "right"] else GOLD
	if icon == "hazard": col = Color(1.0, 0.22, 0.16)
	if icon == "lights": col = Color(0.35, 0.85, 1.0)
	var s := 2.0 * r * (1.0 - depression * 0.06)
	draw_circle(c + Vector2(0, r * 0.08), r * 0.96, Color(0, 0, 0, 0.38))
	if lit:
		_glow_ring(c, r * 0.92, col, maxf(2.0, r * 0.07), 0.95)
	if photo:
		# bezel turns half a revolution per press, the emblem stays upright
		draw_set_transform(c, spin, Vector2.ONE)
		draw_texture_rect(btn_texture, Rect2(-Vector2(s, s) * 0.5, Vector2(s, s)), false)
		draw_set_transform(Vector2.ZERO)
		var ps := s * 0.70
		draw_texture_rect(photo, Rect2(c - Vector2(ps, ps) * 0.5, Vector2(ps, ps)), false, Color(1, 1, 1) if not pressed else Color(0.8, 0.8, 0.8))
		if lit:
			draw_circle(c, r * 0.70, Color(col, 0.16))
		if pressed:
			draw_circle(c, r * 0.70, Color(1, 1, 1, 0.07))
		return
	draw_texture_rect(btn_texture, Rect2(c - Vector2(s, s) * 0.5, Vector2(s, s)), false)
	if lit:
		draw_circle(c, r * 0.70, Color(col, 0.20))
	if pressed:
		draw_circle(c, r * 0.72, Color(1, 1, 1, 0.08))
	var ic := col.lightened(0.3) if lit else Color(0.93, 0.93, 0.95)
	if icon == "hazard" and not lit: ic = Color(1.0, 0.36, 0.30)
	_icon_cached(c, r * 0.82, ic)

# ------------------------------------------------------------- v26 ----
## Vector icons (antialiased arcs / polylines) cost up to ~70 draw calls per
## button every frame on Godot 4.3's 2D renderer. Each icon variant is now
## drawn ONCE into a small texture and then shown as a single textured quad.
static var _icon_cache := {}
static var _icon_baking := {}
var bake_color := Color.WHITE
var bake_r := 0.0

func _icon_key(r: float, ic: Color) -> String:
	return "%s|%s|%s|%d|%d" % [icon, label, ic.to_html(), int(r), int(pressed and label == "P")]

func _icon_cached(c: Vector2, r: float, ic: Color) -> void:
	var key := _icon_key(r, ic)
	var tex: Texture2D = _icon_cache.get(key)
	if tex:
		var half := Vector2(tex.get_width(), tex.get_height()) * 0.5
		draw_texture(tex, (c - half).round())
		return
	_icon(c, r, ic)   # first frame: draw live while the texture is baked
	if not _icon_baking.has(key) and is_inside_tree() and r >= 4.0:
		_icon_baking[key] = true
		_bake_icon(key, r, ic)

func _bake_icon(key: String, r: float, ic: Color) -> void:
	var side := int(ceil(r * 2.4)) + 4
	var vp := SubViewport.new()
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.size = Vector2i(side, side)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var painter = get_script().new()
	painter.kind = "icon_only"
	painter.icon = icon
	painter.label = label
	painter.font = font
	painter.pressed = pressed
	painter.bake_color = ic
	painter.bake_r = r
	painter.size = Vector2(side, side)
	painter.set_process(false)
	vp.add_child(painter)
	get_tree().root.add_child(vp)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	if img and not img.is_empty():
		# the transparent target holds colour already multiplied by alpha:
		# undo it so antialiased edges don't get a dark fringe
		img.convert(Image.FORMAT_RGBA8)
		for y in img.get_height():
			for x in img.get_width():
				var px := img.get_pixel(x, y)
				if px.a > 0.003 and px.a < 0.997:
					img.set_pixel(x, y, Color(minf(px.r / px.a, 1.0), minf(px.g / px.a, 1.0), minf(px.b / px.a, 1.0), px.a))
		_icon_cache[key] = ImageTexture.create_from_image(img)
	_icon_baking.erase(key)
	if is_inside_tree():
		queue_redraw()

func _icon(c: Vector2, r: float, ic: Color) -> void:
	var w := maxf(2.0, r * 0.10)
	match icon:
		"left", "right":
			var sx := -1.0 if icon == "left" else 1.0
			var pts := PackedVector2Array([c + Vector2(sx * r * 0.50, 0), c + Vector2(sx * r * 0.02, -r * 0.42),
				c + Vector2(sx * r * 0.02, -r * 0.17), c + Vector2(-sx * r * 0.44, -r * 0.17),
				c + Vector2(-sx * r * 0.44, r * 0.17), c + Vector2(sx * r * 0.02, r * 0.17), c + Vector2(sx * r * 0.02, r * 0.42)])
			draw_colored_polygon(pts, ic)
		"hazard":
			var tri := PackedVector2Array([c + Vector2(0, -r * 0.50), c + Vector2(r * 0.52, r * 0.38), c + Vector2(-r * 0.52, r * 0.38), c + Vector2(0, -r * 0.50)])
			draw_polyline(tri, ic, w * 1.1, true)
			var tri2 := PackedVector2Array([c + Vector2(0, -r * 0.16), c + Vector2(r * 0.22, r * 0.22), c + Vector2(-r * 0.22, r * 0.22), c + Vector2(0, -r * 0.16)])
			draw_polyline(tri2, ic, w * 0.8, true)
		"cam":
			# camera body + lens + viewfinder bump
			var body := Rect2(c - Vector2(r * 0.50, r * 0.26), Vector2(r * 1.0, r * 0.64))
			draw_style_box(_box(Color(0, 0, 0, 0), ic, int(r * 0.12), int(w)), body)
			draw_rect(Rect2(c + Vector2(-r * 0.20, -r * 0.40), Vector2(r * 0.40, r * 0.15)), ic)
			draw_arc(c + Vector2(0, r * 0.06), r * 0.20, 0, TAU, 28, ic, w, true)
			draw_circle(c + Vector2(0, r * 0.06), r * 0.08, ic)
			draw_circle(c + Vector2(r * 0.34, -r * 0.13), r * 0.05, ic)
		"lights":
			# low-beam headlamp symbol
			var hl := PackedVector2Array()
			for k in 15:
				var a := -PI * 0.5 + PI * k / 14.0
				hl.append(c + Vector2(r * 0.06, 0) + Vector2(cos(a) * r * 0.30, sin(a) * r * 0.34))
			hl.append(hl[0])
			draw_polyline(hl, ic, w, true)
			var beams := PackedVector2Array()
			for i in 4:
				var y := (i - 1.5) * r * 0.19
				beams.append(c + Vector2(-r * 0.54, y + r * 0.10))
				beams.append(c + Vector2(-r * 0.16, y))
			draw_multiline(beams, ic, w * 0.85, true)
		"pause":
			draw_style_box(_box(ic, Color(0, 0, 0, 0), int(r * 0.06)), Rect2(c + Vector2(-r * 0.30, -r * 0.38), Vector2(r * 0.20, r * 0.76)))
			draw_style_box(_box(ic, Color(0, 0, 0, 0), int(r * 0.06)), Rect2(c + Vector2(r * 0.10, -r * 0.38), Vector2(r * 0.20, r * 0.76)))
		"mirror":
			# rear-view mirror: wide rounded glass on a short stem
			var gl := Rect2(c + Vector2(-r * 0.52, -r * 0.20), Vector2(r * 1.04, r * 0.40))
			draw_style_box(_box(Color(ic, 0.18), ic, int(r * 0.18), int(w)), gl)
			draw_line(c + Vector2(0, -r * 0.20), c + Vector2(0, -r * 0.44), ic, w, true)
			draw_line(c + Vector2(-r * 0.30, r * 0.06), c + Vector2(-r * 0.08, -r * 0.08), ic, w * 0.6, true)
		"music":
			# double quaver: two filled heads joined by a beam
			draw_circle(c + Vector2(-r * 0.26, r * 0.26), r * 0.15, ic)
			draw_circle(c + Vector2(r * 0.26, r * 0.16), r * 0.15, ic)
			draw_line(c + Vector2(-r * 0.13, r * 0.26), c + Vector2(-r * 0.13, -r * 0.36), ic, w * 0.8, true)
			draw_line(c + Vector2(r * 0.39, r * 0.16), c + Vector2(r * 0.39, -r * 0.46), ic, w * 0.8, true)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.13 - w * 0.4, -r * 0.36), c + Vector2(r * 0.39 + w * 0.4, -r * 0.46), c + Vector2(r * 0.39 + w * 0.4, -r * 0.30), c + Vector2(-r * 0.13 - w * 0.4, -r * 0.20)]), ic)
		"map":
			var pts2 := PackedVector2Array([c + Vector2(-r * 0.48, -r * 0.30), c + Vector2(-r * 0.16, -r * 0.42), c + Vector2(r * 0.16, -r * 0.30), c + Vector2(r * 0.48, -r * 0.42), c + Vector2(r * 0.48, r * 0.30), c + Vector2(r * 0.16, r * 0.42), c + Vector2(-r * 0.16, r * 0.30), c + Vector2(-r * 0.48, r * 0.42), c + Vector2(-r * 0.48, -r * 0.30)])
			draw_polyline(pts2, ic, w * 0.85, true)
			draw_line(c + Vector2(-r * 0.16, -r * 0.42), c + Vector2(-r * 0.16, r * 0.30), ic, w * 0.65, true)
			draw_line(c + Vector2(r * 0.16, -r * 0.30), c + Vector2(r * 0.16, r * 0.42), ic, w * 0.65, true)
		"steer_l", "steer_r":
			# v44: curved turn arrow (bike steering) -- unlike the straight
			# indicator arrows
			var sx := -1.0 if icon == "steer_l" else 1.0
			var arc := PackedVector2Array()
			for k in 13:
				var t := k / 12.0
				var ang := PI * (0.5 + 0.55 * t)
				arc.append(c + Vector2(sx * (r * 0.42 + cos(ang) * r * 0.62), r * 0.38 - sin(ang) * r * 0.62 + r * 0.25))
			arc.reverse()
			draw_polyline(arc, ic, w * 1.5, true)
			var tip := arc[arc.size() - 1]
			var dir := (tip - arc[arc.size() - 3]).normalized()
			var nrm := Vector2(-dir.y, dir.x)
			draw_colored_polygon(PackedVector2Array([tip + dir * r * 0.22, tip + nrm * r * 0.2, tip - nrm * r * 0.2]), ic)
		"door_out", "door_in":
			# v44: open door frame + arrow (out = leaving, in = entering)
			var fr := PackedVector2Array([c + Vector2(-r * 0.05, -r * 0.30), c + Vector2(-r * 0.05, -r * 0.50), c + Vector2(-r * 0.50, -r * 0.50), c + Vector2(-r * 0.50, r * 0.50), c + Vector2(-r * 0.05, r * 0.50), c + Vector2(-r * 0.05, r * 0.30)])
			draw_polyline(fr, ic, w, true)
			# the door leaf swung open
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.50, -r * 0.50), c + Vector2(-r * 0.22, -r * 0.38), c + Vector2(-r * 0.22, r * 0.62), c + Vector2(-r * 0.50, r * 0.50)]), Color(ic, 0.85))
			var ax := 1.0 if icon == "door_out" else -1.0
			var x0 := -r * 0.02 if icon == "door_out" else r * 0.56
			var x1 := r * 0.56 if icon == "door_out" else -r * 0.02
			draw_line(c + Vector2(x0, 0), c + Vector2(x1 - ax * r * 0.10, 0), ic, w * 1.2, true)
			draw_colored_polygon(PackedVector2Array([c + Vector2(x1, 0), c + Vector2(x1 - ax * r * 0.24, -r * 0.20), c + Vector2(x1 - ax * r * 0.24, r * 0.20)]), ic)
		_:
			if label == "P":
				# parking / handbrake symbol: (P) with brackets
				draw_arc(c, r * 0.46, 0, TAU, 40, Color(1.0, 0.33, 0.28) if pressed else ic, w, true)
			if label != "" and font:
				var fs := int(clampf(r * (0.55 if label.length() <= 1 else 0.42), 12, 40))
				var ts := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
				draw_string(font, Vector2(c.x - ts.x * 0.5, c.y + fs * 0.36), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ic)

# ----------------------------------------------------------------- pedals --
func _pedal(is_brake: bool) -> void:
	var tex: Texture2D = brake_texture if is_brake else gas_texture
	var s := _fit(tex, size)
	var base := Vector2((size.x - s.x) * 0.5, size.y - s.y)
	# pressed: the plate tilts away (shorter + slightly narrower at the top)
	var squash := 1.0 - depression * 0.10
	var ds := Vector2(s.x * (1.0 - depression * 0.04), s.y * squash)
	var pos := base + Vector2((s.x - ds.x) * 0.5, s.y - ds.y)
	draw_style_box(_box(Color(0, 0, 0, 0.45), Color(0, 0, 0, 0), int(s.x * 0.1)), Rect2(pos + Vector2(4, 8), ds))
	draw_texture_rect(tex, Rect2(pos, ds), false, Color(1, 1, 1).darkened(depression * 0.28))
	# coloured hint strip under the plate
	var tag := Color(0.95, 0.25, 0.2) if is_brake else Color(0.25, 0.95, 0.45)
	draw_style_box(_box(Color(tag, 0.55 + depression * 0.45), Color(0, 0, 0, 0), 3), Rect2(Vector2(pos.x + ds.x * 0.3, size.y + 4), Vector2(ds.x * 0.4, 5)))

# --------------------------------------------------------------- selector --
func gate_rect() -> Rect2:
	var s := _fit(gate_texture, size)
	return Rect2(Vector2((size.x - s.x) * 0.5, (size.y - s.y) * 0.5), s)

## index of the gate row under a local point (used by main for taps/drags)
func row_at(local_y: float) -> int:
	var g := gate_rect()
	var t := (local_y - (g.position.y + g.size.y * SLOT_TOP)) / (g.size.y * (SLOT_BOT - SLOT_TOP))
	return clampi(int(roundf(t * 3.0)), 0, 3)

func _gate_y(g: Rect2, i: float) -> float:
	return g.position.y + g.size.y * (SLOT_TOP + (SLOT_BOT - SLOT_TOP) * i / 3.0)

func _selector() -> void:
	var g := gate_rect()
	var sel := GATES.find(label)
	draw_style_box(_box(Color(0, 0, 0, 0.45), Color(0, 0, 0, 0), int(g.size.x * 0.12)), Rect2(g.position + Vector2(4, 8), g.size))
	draw_texture_rect(gate_texture, g, false)
	var lx := g.position.x + g.size.x * 0.80
	for i in 4:
		var y := _gate_y(g, i)
		var lit := i == sel
		var col := Color(0.50, 0.52, 0.55)
		if lit:
			col = Color(1.0, 0.95, 0.85)
			if GATES[i] == "R": col = Color(1, 0.38, 0.32)
			if GATES[i] == "D": col = on_color
			if GATES[i] == "P": col = Color(1.0, 0.78, 0.35)
		# detent tick next to the slot
		draw_line(Vector2(g.position.x + g.size.x * 0.64, y), Vector2(g.position.x + g.size.x * 0.69, y), Color(1, 1, 1, 0.25), 2.0)
		if font:
			var fs := int(clampf(g.size.y * 0.075, 14, 40))
			var ts := font.get_string_size(GATES[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
			if lit:
				draw_circle(Vector2(lx, y), fs * 0.78, Color(col, 0.18))
			draw_string(font, Vector2(lx - ts.x * 0.5, y + fs * 0.36), GATES[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	# lever seen from above: leather boot sits in the slot, knob on top
	if knob_pos >= 0.0:
		var ky := _gate_y(g, knob_pos)
		var kx := g.position.x + g.size.x * SLOT_X
		var kw := g.size.x * 0.64 * (1.0 - depression * 0.05)
		var ksz: Vector2 = stick_texture.get_size() * (kw / stick_texture.get_size().x)
		# knob head (upper ~45% of the image) centred on the selected row
		var kp := Vector2(kx - ksz.x * 0.5, ky - ksz.y * 0.5)
		draw_style_box(_box(Color(0, 0, 0, 0.45), Color(0, 0, 0, 0), int(ksz.x * 0.4)), Rect2(kp + Vector2(ksz.x * 0.1, ksz.y * 0.08), ksz * Vector2(0.9, 0.92)))
		draw_texture_rect(stick_texture, Rect2(kp, ksz), false)

func _box(fill: Color, border: Color, radius: int, bw := 2) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(bw if border.a > 0.0 else 0)
	style.set_corner_radius_all(maxi(radius, 0))
	style.anti_aliasing = true
	style.draw_center = fill.a > 0.0
	return style
