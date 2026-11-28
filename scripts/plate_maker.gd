extends RefCounted
class_name PlateMaker
## v33: Egyptian private-car plate rendered at runtime (1024 x 512) exactly
## like the real metal plate: dark rim, blue "EGYPT  مصر" band, grey divider,
## Naskh digits (left) and spaced letters (right). A second pass draws the
## glyphs as a height map that becomes a normal map, so the characters are
## physically raised (embossed) and catch the light like pressed aluminium.

const W := 1024
const H := 512
const BAND := 0.355          # blue band height (fraction of the plate)
const C_BLUE := Color(0.09, 0.45, 0.74)
const C_BLUE_D := Color(0.04, 0.27, 0.48)
const C_BODY := Color(0.93, 0.935, 0.94)
const C_BODY_D := Color(0.84, 0.85, 0.86)
const C_INK := Color(0.035, 0.035, 0.04)
const C_DIV := Color(0.40, 0.41, 0.43)

static var _cache := {}        # key -> [albedo ImageTexture, normal ImageTexture]
static var _pending := {}      # key -> Array of materials waiting
static var _f_ar: Font
static var _f_en: Font
static var _holder: Node

static func fonts() -> void:
	if _f_ar == null:
		var fv := FontVariation.new()
		fv.base_font = load("res://assets/fonts/NotoNaskhArabic.ttf")
		fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("weight"): 700}
		fv.variation_embolden = 0.45
		_f_ar = fv
		_f_en = load("res://assets/fonts/BarlowCondensed-SemiBold.ttf")

## Returns a material for this plate. The textures are filled in a couple of
## frames later (one SubViewport render per unique plate, then cached).
static func material(num: String, let: String) -> StandardMaterial3D:
	var key := num + "|" + let
	var m := StandardMaterial3D.new()
	m.resource_name = "v33_plate"
	m.metallic = 0.12
	m.roughness = 0.42
	m.metallic_specular = 0.6
	m.normal_enabled = true
	m.normal_scale = 1.6
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.albedo_color = Color(1, 1, 1)
	if _cache.has(key):
		m.albedo_texture = _cache[key][0]
		m.normal_texture = _cache[key][1]
		m.normal_enabled = _cache[key][1] != null
		return m
	m.albedo_color = C_BODY
	if _pending.has(key):
		_pending[key].append(m)
	else:
		_pending[key] = [m]
		_render.call_deferred(num, let)
	return m

static func _render(num: String, let: String) -> void:
	var key := num + "|" + let
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	fonts()
	if _holder == null or not is_instance_valid(_holder):
		_holder = Node.new()
		_holder.name = "PlateMaker"
		tree.root.add_child(_holder)
	var vps: Array[SubViewport] = []
	for pass_i in 2:
		var vp := SubViewport.new()
		vp.size = Vector2i(W, H)
		vp.transparent_bg = false
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		vp.disable_3d = true
		var c := PlateCanvas.new()
		c.height_pass = pass_i == 1
		c.num = num
		c.let = let
		c.size = Vector2(W, H)
		vp.add_child(c)
		_holder.add_child(vp)
		vps.append(vp)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var alb := vps[0].get_texture().get_image()
	var hgt := vps[1].get_texture().get_image()
	for vp in vps:
		vp.queue_free()
	# v49: plates are drawn at 1024x512 for crisp text but stored at 512x256
	# (256x128 on weak phones, without the raised-letter normal map): every
	# car has its own plate, and at full size they used ~5 MB of GPU memory each.
	var low := Save.low_end()
	var ps := Vector2i(256, 128) if low else Vector2i(512, 256)
	alb.resize(ps.x, ps.y, Image.INTERPOLATE_LANCZOS)
	alb.generate_mipmaps()
	var ta := ImageTexture.create_from_image(alb)
	var tn: ImageTexture = null
	if not low:
		hgt.resize(ps.x, ps.y, Image.INTERPOLATE_BILINEAR)
		hgt.convert(Image.FORMAT_RGBA8)
		hgt.bump_map_to_normal_map(9.0)
		hgt.generate_mipmaps()
		tn = ImageTexture.create_from_image(hgt)
	_cache[key] = [ta, tn]
	for m in _pending.get(key, []):
		if is_instance_valid(m):
			m.albedo_texture = ta
			m.normal_texture = tn
			m.normal_enabled = tn != null
			m.albedo_color = Color(1, 1, 1)
	_pending.erase(key)

## Shared glyph layout (used by both passes so emboss matches the ink).
class PlateCanvas extends Control:
	var height_pass := false
	var num := ""
	var let := ""

	func _draw() -> void:
		var f_ar := PlateMaker._f_ar
		var f_en := PlateMaker._f_en
		var w := float(PlateMaker.W)
		var h := float(PlateMaker.H)
		var band := h * PlateMaker.BAND
		var hp := height_pass
		var ink := Color(1, 1, 1) if hp else PlateMaker.C_INK
		if hp:
			draw_rect(Rect2(0, 0, w, h), Color(0, 0, 0))
			# pressed rim of the plate stands up a little
			_round(Rect2(0, 0, w, h), 40, Color(0.55, 0.55, 0.55))
			_round(Rect2(14, 14, w - 28, h - 28), 30, Color(0.18, 0.18, 0.18))
		else:
			draw_rect(Rect2(0, 0, w, h), Color(0.05, 0.05, 0.06))
			_round(Rect2(0, 0, w, h), 40, Color(0.10, 0.10, 0.11))
			_round(Rect2(8, 8, w - 16, h - 16), 34, Color(0.62, 0.63, 0.65))
			_round(Rect2(14, 14, w - 28, h - 28), 30, PlateMaker.C_BODY)
			# brushed aluminium: soft vertical gradient on the white field
			for i in 24:
				var y0 := band + (h - 14 - band) * i / 24.0
				var t := float(i) / 23.0
				draw_rect(Rect2(16, y0, w - 32, (h - 14 - band) / 24.0 + 1), PlateMaker.C_BODY.lerp(PlateMaker.C_BODY_D, t * 0.55))
			# blue band with a gentle sheen
			_round_top(Rect2(14, 14, w - 28, band - 14), 30, PlateMaker.C_BLUE)
			for i in 12:
				var t2 := float(i) / 11.0
				draw_rect(Rect2(16, 14 + (band - 14) * (0.55 + 0.45 * t2), w - 32, (band - 14) * 0.045 + 1), PlateMaker.C_BLUE.lerp(PlateMaker.C_BLUE_D, t2 * 0.6))
			draw_rect(Rect2(14, band - 4, w - 28, 10), Color(0.04, 0.04, 0.05))
			# grey divider bar between numbers and letters
			draw_rect(Rect2(w * 0.5 - 13, band + 6, 26, h - band - 22), PlateMaker.C_DIV)
			# rivets
			for rx in [44.0, w - 44.0]:
				draw_circle(Vector2(rx, 50), 17, Color(0.45, 0.46, 0.48))
				draw_circle(Vector2(rx - 2, 48), 14, Color(0.86, 0.87, 0.88))
		if hp:
			for rx in [44.0, w - 44.0]:
				draw_circle(Vector2(rx, 50), 16, Color(0.75, 0.75, 0.75))
		# --- band texts (printed + slightly raised) ---
		var en_size := 150
		var en_ink := Color(0.7, 0.7, 0.7) if hp else PlateMaker.C_INK
		draw_string(f_en, Vector2(84, band - 28), "EGYPT", HORIZONTAL_ALIGNMENT_LEFT, -1, en_size, en_ink)
		var ar_size := 150
		var tw := f_ar.get_string_size("مصر", HORIZONTAL_ALIGNMENT_LEFT, -1, ar_size).x
		draw_string(f_ar, Vector2(w - 100 - tw, band - 62), "مصر", HORIZONTAL_ALIGNMENT_LEFT, -1, ar_size, en_ink)
		# --- digits: left half, read left-to-right, evenly spread ---
		var digits := Save.arabic_digits(num)
		_row(f_ar, digits, w * 0.25, h - 80.0, 340, 6.0, false, ink)
		# --- letters: right half, first letter on the right (RTL), isolated ---
		_row(f_ar, let, w * 0.75, h - 128.0, 250, 40.0, true, ink)

	## Lays out isolated glyphs centred on cx inside one half of the plate,
	## shrinking the size until the group fits (max 430 px wide).
	func _row(f: Font, txt: String, cx: float, base_y: float, sz: int, gap: float, rtl: bool, ink: Color) -> void:
		var n := txt.length()
		if n == 0:
			return
		var ws := []
		var total := 0.0
		while true:
			ws.clear()
			total = 0.0
			for i in n:
				var cw := f.get_string_size(txt[i], HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
				ws.append(cw)
				total += cw
			total += gap * (n - 1)
			if total <= 440.0 or sz <= 120:
				break
			sz -= 8
		var x := cx + total * 0.5 if rtl else cx - total * 0.5
		for i in n:
			var cw: float = ws[i]
			var px := x - cw if rtl else x
			_glyph(f, Vector2(px, base_y), txt[i], sz, ink)
			x = (x - cw - gap) if rtl else (x + cw + gap)

	## Embossed glyph: light rim up-left, soft shadow down-right, black face.
	func _glyph(f: Font, pos: Vector2, ch: String, sz: int, ink: Color) -> void:
		if height_pass:
			# blurred stack -> rounded bevel in the normal map
			for k in [10, 7, 4]:
				draw_string_outline(f, pos, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, k * 2, Color(1, 1, 1, 0.22))
			draw_string(f, pos, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(1, 1, 1))
			return
		draw_string_outline(f, pos + Vector2(5, 7), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 14, Color(0, 0, 0, 0.16))
		draw_string(f, pos + Vector2(4, 6), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(0, 0, 0, 0.35))
		draw_string_outline(f, pos + Vector2(-3, -3), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 12, Color(1, 1, 1, 0.55))
		draw_string_outline(f, pos + Vector2(-2, -2), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 6, Color(1, 1, 1, 0.9))
		draw_string_outline(f, pos, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 4, Color(0.22, 0.22, 0.24))
		draw_string(f, pos, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, ink)

	func _round(r: Rect2, rad: float, c: Color) -> void:
		var sb := StyleBoxFlat.new()
		sb.bg_color = c
		sb.set_corner_radius_all(int(rad))
		sb.anti_aliasing = true
		draw_style_box(sb, r)

	func _round_top(r: Rect2, rad: float, c: Color) -> void:
		var sb := StyleBoxFlat.new()
		sb.bg_color = c
		sb.corner_radius_top_left = int(rad)
		sb.corner_radius_top_right = int(rad)
		draw_style_box(sb, r)
