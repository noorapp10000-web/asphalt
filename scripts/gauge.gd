extends Control
## Analogue instrument: photo bezel (assets/ui/arkab/gauge.png) with precise
## code-drawn scale, numerals and a glowing needle.

var bezel: Texture2D = preload("res://assets/ui/arkab/gauge.png")
var num_font: Font
var label_font: Font
var title := ""
var unit := ""
var min_v := 0.0
var max_v := 240.0
var major := 20.0
var minor_div := 4
var red_from := -1.0          # value where the red zone starts (-1 = none)
var low_red_to := -1.0        # fuel: red zone at the bottom
var num_scale := 1.0          # displayed numeral = value * num_scale
var labels: Array = []      # optional text for each major tick (e.g. E, ½, F)
var digital := true           # show big digital value in the centre
var value := 0.0
var _shown := 0.0
var start_deg := 135.0
var sweep_deg := 270.0
var accent := Color(0.86, 0.69, 0.38)
var needle_col := Color(1.0, 0.33, 0.18)
var lamp := ""                # small warning text under the hub
var lamp_on := false

func _process(dt: float) -> void:
	var t := clampf(value, min_v, max_v)
	var nxt := lerpf(_shown, t, 1.0 - exp(-12.0 * dt))
	if absf(nxt - _shown) > 0.001:
		_shown = nxt
		queue_redraw()

var _scale_mesh: ArrayMesh
var _scale_key := Vector2.ZERO

func _quad(pts: PackedVector2Array, cols: PackedColorArray, a: Vector2, b: Vector2, w: float, col: Color) -> void:
	var d := (b - a).normalized()
	var n := Vector2(-d.y, d.x) * w * 0.5
	for q in [a + n, b + n, b - n, a + n, b - n, a - n]:
		pts.append(q)
		cols.append(col)

func _arc(pts: PackedVector2Array, cols: PackedColorArray, c: Vector2, r: float, a0: float, a1: float, seg: int, col: Color, w: float) -> void:
	for k in seg:
		var t0 := lerpf(a0, a1, float(k) / seg)
		var t1 := lerpf(a0, a1, float(k + 1) / seg)
		var o0 := c + Vector2(cos(t0), sin(t0)) * (r + w * 0.5)
		var o1 := c + Vector2(cos(t1), sin(t1)) * (r + w * 0.5)
		var i0 := c + Vector2(cos(t0), sin(t0)) * (r - w * 0.5)
		var i1 := c + Vector2(cos(t1), sin(t1)) * (r - w * 0.5)
		for q in [o0, o1, i1, o0, i1, i0]:
			pts.append(q)
			cols.append(col)

func _build_scale(c: Vector2, face: float) -> ArrayMesh:
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	if red_from >= 0.0:
		_arc(pts, cols, c, face * 0.93, _ang(red_from), _ang(max_v), 32, Color(0.9, 0.12, 0.1, 0.85), face * 0.07)
	if low_red_to >= 0.0:
		_arc(pts, cols, c, face * 0.93, _ang(min_v), _ang(low_red_to), 16, Color(0.9, 0.12, 0.1, 0.85), face * 0.07)
	var steps := int(round((max_v - min_v) / major))
	for i in steps * minor_div + 1:
		var v := min_v + major * float(i) / minor_div
		var a := _ang(v)
		var dir := Vector2(cos(a), sin(a))
		var is_major := i % minor_div == 0
		var l := face * (0.16 if is_major else 0.08)
		var col := Color(0.95, 0.93, 0.88) if is_major else Color(0.75, 0.75, 0.75, 0.8)
		if red_from >= 0.0 and v >= red_from: col = Color(1, 0.35, 0.3)
		_quad(pts, cols, c + dir * face, c + dir * (face - l), maxf(1.0, face * (0.025 if is_major else 0.012)), col)
	var am := ArrayMesh.new()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pts
	arr[Mesh.ARRAY_COLOR] = cols
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return am

func _ang(v: float) -> float:
	return deg_to_rad(start_deg + sweep_deg * clampf((v - min_v) / (max_v - min_v), 0.0, 1.0))

## v19: the static face (shadow, bezel photo, scale mesh, numerals, title)
## is rendered ONCE into a texture through a throw-away SubViewport and then
## drawn as a single textured quad. In Godot 4.3 the RD canvas renderer has no
## batching, so every draw_string glyph run was its own draw call every frame
## (~20-40 per gauge). Only the digital readout, lamp and needle stay live.
class _FacePainter extends Control:
	var g: Control
	var k := 1.0
	func _draw() -> void:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
		g._paint_static(self)

var _face_tex: Texture2D
var _face_key := Vector2.ZERO
var _baking := false
var _face_sig := ""

func _bake_face() -> void:
	if _baking or size.x < 4.0 or size.y < 4.0:
		return
	_baking = true
	var key := size
	var bsig := _face_sig
	var k := 1.0
	var vpt := get_viewport()
	if vpt:
		k = clampf(vpt.get_final_transform().get_scale().x * get_global_transform().get_scale().x, 1.0, 3.0)
	var vp := SubViewport.new()
	vp.size = Vector2i(ceili(size.x * k), ceili(size.y * k))
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var painter := _FacePainter.new()
	painter.g = self
	painter.k = k
	painter.size = size
	vp.add_child(painter)
	add_child(vp)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if is_instance_valid(vp):
		var img := vp.get_texture().get_image()
		if img and not img.is_empty() and key == size and bsig == _face_sig:
			_face_tex = ImageTexture.create_from_image(img)
			_face_key = key
		vp.queue_free()
	_baking = false
	queue_redraw()

## Call after changing title / labels / range at runtime.
func invalidate_face() -> void:
	_face_tex = null
	_face_key = Vector2.ZERO
	queue_redraw()

func _paint_static(ci: CanvasItem) -> void:
	var s := minf(size.x, size.y)
	var c := size * 0.5
	var r := s * 0.5
	ci.draw_circle(c + Vector2(0, r * 0.05), r * 1.0, Color(0, 0, 0, 0.45))
	ci.draw_texture_rect(bezel, Rect2(c - Vector2(r, r), Vector2(s, s)), false)
	var face := r * 0.80
	if _scale_mesh == null or _scale_key != Vector2(s, face):
		_scale_mesh = _build_scale(c, face)
		_scale_key = Vector2(s, face)
	ci.draw_mesh(_scale_mesh, null)
	var steps := int(round((max_v - min_v) / major))
	if num_font:
		for i in range(0, steps * minor_div + 1, minor_div):
			var v := min_v + major * float(i) / minor_div
			var a := _ang(v)
			var dir := Vector2(cos(a), sin(a))
			var l := face * 0.16
			var col := Color(0.95, 0.93, 0.88)
			if red_from >= 0.0 and v >= red_from: col = Color(1, 0.35, 0.3)
			var txt := str(int(round(v * num_scale))) if labels.is_empty() else String(labels[mini(i / minor_div, labels.size() - 1)])
			var fs := int(maxf(9.0, face * 0.17))
			var ts := num_font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
			var p := c + dir * (face - l - fs * 0.85) - Vector2(ts.x * 0.5, -fs * 0.35)
			ci.draw_string(num_font, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	if label_font and title != "":
		var fs2 := int(maxf(9.0, face * 0.15))
		var ts2 := label_font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2)
		ci.draw_string(label_font, c + Vector2(-ts2.x * 0.5, -face * 0.22), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, accent)
	if digital and num_font and unit != "":
		var fs4 := int(maxf(8.0, face * 0.13))
		var ts4 := num_font.get_string_size(unit, HORIZONTAL_ALIGNMENT_LEFT, -1, fs4)
		ci.draw_string(num_font, c + Vector2(-ts4.x * 0.5, face * 0.70), unit, HORIZONTAL_ALIGNMENT_LEFT, -1, fs4, Color(0.8, 0.8, 0.8, 0.8))

func _draw() -> void:
	var s := minf(size.x, size.y)
	var c := size * 0.5
	var r := s * 0.5
	var face := r * 0.80
	var sig := "%s|%s|%s|%s|%s|%s" % [min_v, max_v, red_from, low_red_to, title, labels]
	if sig != _face_sig:
		_face_sig = sig
		_face_tex = null
		_scale_mesh = null
	if _face_tex != null and _face_key == size:
		draw_texture_rect(_face_tex, Rect2(Vector2.ZERO, size), false)
	else:
		_paint_static(self)
		if not _baking:
			_bake_face.call_deferred()
	if digital and num_font:
		var fs3 := int(maxf(12.0, face * 0.34))
		var txt3 := str(int(round(_shown * num_scale)))
		var ts3 := num_font.get_string_size(txt3, HORIZONTAL_ALIGNMENT_LEFT, -1, fs3)
		draw_string(num_font, c + Vector2(-ts3.x * 0.5, face * 0.52), txt3, HORIZONTAL_ALIGNMENT_LEFT, -1, fs3, Color(1, 1, 1))
	if lamp != "" and label_font:
		var fs5 := int(maxf(8.0, face * 0.13))
		var ts5 := label_font.get_string_size(lamp, HORIZONTAL_ALIGNMENT_LEFT, -1, fs5)
		draw_string(label_font, c + Vector2(-ts5.x * 0.5, face * 0.46), lamp, HORIZONTAL_ALIGNMENT_LEFT, -1, fs5, Color(1, 0.3, 0.2) if lamp_on else Color(0.4, 0.4, 0.4, 0.6))
	# needle with glow
	var na := _ang(_shown)
	var nd := Vector2(cos(na), sin(na))
	var tip := c + nd * face * 0.9
	var tail := c - nd * face * 0.18
	var perp := Vector2(-nd.y, nd.x)
	draw_line(tail, tip, Color(needle_col, 0.18), face * 0.09, false)
	draw_colored_polygon(PackedVector2Array([tip, tail + perp * face * 0.035, tail - perp * face * 0.035]), needle_col)
	draw_circle(c, face * 0.11, Color(0.08, 0.08, 0.09))
	draw_arc(c, face * 0.11, 0, TAU, 24, Color(0.7, 0.7, 0.72), maxf(1.0, face * 0.02), false)
	draw_circle(c, face * 0.04, needle_col)
