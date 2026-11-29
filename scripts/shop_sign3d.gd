extends RefCounted
## ------------------------------------------------------- 3D brand signs ==
## Every shop is its own brand: authentic Arabic + Latin name, a geometric
## emblem, a per-trade palette and one of four raised sign archetypes:
##   cf  channel letters on a full brand ACP fascia panel
##   cb  channel letters on bare cladding + spotlights
##   lb  protruding lightbox with framed face
##   ne  neon letters on a dark panel + neon under-strip
## All lettering is physical raised geometry (PhysSign), never a quad.
## Variant row: [arch, fascia, letters, accent]  (fascia unused for cb/ne/lb)
const TRADES := {
"pharmacy": ["cross", [
	["cf", [0.05,0.45,0.2], [1,1,1], [0.85,0.1,0.12]],
	["cf", [0.95,0.96,0.94], [0.05,0.5,0.22], [0.05,0.5,0.22]],
	["lb", [0,0,0], [0.05,0.5,0.22], [0.85,0.1,0.12]],
	["cb", [0,0,0], [0.07,0.65,0.32], [1,1,1]]]],
"ahwa": ["cup", [
	["cb", [0,0,0], [0.4,0.22,0.1], [0.85,0.65,0.3]],
	["cf", [0.25,0.12,0.06], [0.95,0.85,0.6], [0.85,0.65,0.3]],
	["ne", [0,0,0], [1.0,0.8,0.3], [0.2,0.9,0.9]],
	["cf", [0.1,0.35,0.3], [1,1,1], [0.9,0.7,0.3]]]],
"resto": ["dish", [
	["cf", [0.7,0.08,0.08], [1,1,1], [1,0.8,0.2]],
	["cf", [0.12,0.12,0.12], [0.95,0.8,0.4], [0.95,0.8,0.4]],
	["cb", [0,0,0], [0.8,0.15,0.1], [0.55,0.35,0.15]],
	["ne", [0,0,0], [1,0.5,0.15], [1,0.9,0.3]]]],
"fastfood": ["burger", [
	["cf", [0.85,0.1,0.1], [1,1,1], [1,0.8,0.1]],
	["cf", [1,0.5,0.05], [1,1,1], [0.8,0.08,0.08]],
	["lb", [0,0,0], [0.8,0.1,0.1], [1,0.5,0.05]],
	["ne", [0,0,0], [1,0.6,0.1], [1,0.2,0.15]]]],
"bakery": ["wheat", [
	["cf", [0.45,0.28,0.12], [1,0.95,0.8], [0.9,0.7,0.35]],
	["cf", [0.93,0.88,0.75], [0.4,0.22,0.1], [0.75,0.5,0.2]],
	["cb", [0,0,0], [0.55,0.32,0.1], [0.9,0.7,0.35]],
	["lb", [0,0,0], [0.5,0.3,0.12], [0.75,0.5,0.2]]]],
"sweets": ["candy", [
	["cf", [0.85,0.25,0.45], [1,1,1], [1,0.85,0.3]],
	["cf", [0.2,0.1,0.25], [1,0.8,0.4], [1,0.5,0.7]],
	["ne", [0,0,0], [1,0.4,0.6], [1,0.85,0.4]],
	["lb", [0,0,0], [0.75,0.2,0.4], [0.9,0.6,0.2]]]],
"market": ["basket", [
	["cf", [0.05,0.3,0.65], [1,1,1], [1,0.7,0.1]],
	["cf", [0.75,0.08,0.1], [1,1,1], [1,0.85,0.2]],
	["cf", [0.05,0.5,0.25], [1,1,1], [1,0.8,0.15]],
	["lb", [0,0,0], [0.05,0.35,0.6], [0.8,0.1,0.1]]]],
"fashion": ["hanger", [
	["cf", [0.1,0.08,0.12], [0.95,0.8,0.4], [0.95,0.8,0.4]],
	["cf", [0.35,0.1,0.3], [1,1,1], [0.9,0.7,0.3]],
	["cb", [0,0,0], [0.55,0.15,0.4], [0.85,0.6,0.25]],
	["ne", [0,0,0], [1,0.35,0.55], [0.9,0.75,0.4]]]],
"tech": ["phone", [
	["cf", [0.05,0.2,0.5], [1,1,1], [0.2,0.8,1]],
	["cf", [0.08,0.1,0.14], [0.3,0.85,1], [1,1,1]],
	["ne", [0,0,0], [0.3,0.85,1], [1,1,1]],
	["lb", [0,0,0], [0.05,0.25,0.55], [0.9,0.95,1]]]],
"juice": ["glass", [
	["cf", [0.95,0.45,0.05], [1,1,1], [0.1,0.6,0.2]],
	["cf", [0.1,0.55,0.2], [1,1,1], [0.95,0.5,0.1]],
	["ne", [0,0,0], [1,0.55,0.15], [0.4,1,0.4]],
	["lb", [0,0,0], [0.9,0.4,0.05], [0.1,0.55,0.25]]]],
"grill": ["flame", [
	["cf", [0.15,0.1,0.08], [1,0.65,0.2], [0.8,0.1,0.08]],
	["cf", [0.6,0.08,0.05], [1,0.9,0.7], [1,0.6,0.1]],
	["cb", [0,0,0], [0.7,0.1,0.08], [1,0.6,0.2]],
	["ne", [0,0,0], [1,0.45,0.1], [1,0.85,0.3]]]],
"salon": ["sparkle", [
	["cf", [0.4,0.1,0.35], [1,1,1], [0.9,0.7,0.4]],
	["cf", [0.9,0.85,0.88], [0.5,0.15,0.4], [0.75,0.5,0.6]],
	["ne", [0,0,0], [1,0.4,0.65], [0.9,0.8,0.5]],
	["cb", [0,0,0], [0.6,0.2,0.5], [0.9,0.65,0.7]]]],
"barber": ["pole", [
	["cf", [0.08,0.15,0.3], [1,1,1], [0.8,0.1,0.12]],
	["cb", [0,0,0], [0.15,0.2,0.35], [0.75,0.1,0.12]],
	["lb", [0,0,0], [0.1,0.2,0.4], [0.8,0.1,0.12]],
	["cf", [0.85,0.85,0.82], [0.15,0.2,0.35], [0.75,0.1,0.12]]]],
"auto": ["tire", [
	["cf", [0.2,0.22,0.25], [1,0.6,0.1], [0.85,0.85,0.85]],
	["cf", [0.7,0.35,0.05], [1,1,1], [0.15,0.15,0.15]],
	["cb", [0,0,0], [0.2,0.22,0.25], [0.8,0.4,0.05]],
	["lb", [0,0,0], [0.25,0.3,0.35], [0.9,0.5,0.1]]]],
"jewel": ["diamond", [
	["cf", [0.08,0.08,0.1], [0.95,0.8,0.35], [0.95,0.8,0.35]],
	["cf", [0.5,0.4,0.15], [1,1,1], [0.9,0.75,0.3]],
	["cb", [0,0,0], [0.45,0.35,0.1], [0.85,0.7,0.25]],
	["ne", [0,0,0], [1,0.85,0.4], [0.9,0.9,0.9]]]],
"shoes": ["shoe", [
	["cf", [0.4,0.15,0.08], [1,0.95,0.85], [0.8,0.5,0.2]],
	["cf", [0.75,0.2,0.1], [1,1,1], [0.9,0.7,0.3]],
	["cb", [0,0,0], [0.5,0.25,0.1], [0.85,0.65,0.4]],
	["lb", [0,0,0], [0.5,0.2,0.1], [0.8,0.55,0.25]]]],
"perfume": ["bottle", [
	["cf", [0.1,0.35,0.35], [1,1,1], [0.9,0.75,0.35]],
	["cf", [0.12,0.1,0.16], [0.9,0.75,0.4], [0.9,0.75,0.4]],
	["ne", [0,0,0], [0.5,0.9,0.85], [1,0.85,0.5]],
	["lb", [0,0,0], [0.15,0.4,0.4], [0.85,0.7,0.35]]]],
"gaming": ["gamepad", [
	["cf", [0.1,0.1,0.16], [0.6,0.3,1], [0.3,1,0.5]],
	["ne", [0,0,0], [0.65,0.35,1], [0.3,1,0.5]],
	["ne", [0,0,0], [0.3,0.9,0.5], [0.7,0.4,1]],
	["cf", [0.15,0.05,0.25], [1,1,1], [0.5,0.9,0.3]]]],
"books": ["book", [
	["cf", [0.2,0.3,0.5], [1,1,1], [0.85,0.65,0.3]],
	["cf", [0.5,0.35,0.18], [1,0.95,0.85], [0.3,0.2,0.1]],
	["cb", [0,0,0], [0.25,0.3,0.5], [0.8,0.6,0.25]],
	["lb", [0,0,0], [0.25,0.35,0.55], [0.8,0.6,0.25]]]],
"gym": ["dumbbell", [
	["cf", [0.1,0.1,0.12], [1,0.5,0.1], [0.9,0.9,0.9]],
	["cf", [0.8,0.3,0.05], [1,1,1], [0.1,0.1,0.1]],
	["ne", [0,0,0], [1,0.5,0.15], [0.9,0.9,0.9]],
	["cb", [0,0,0], [0.15,0.15,0.18], [0.85,0.35,0.05]]]],
"fabric": ["spool", [
	["cf", [0.5,0.2,0.3], [1,1,1], [0.9,0.7,0.4]],
	["cf", [0.2,0.35,0.4], [1,0.95,0.85], [0.8,0.5,0.3]],
	["cb", [0,0,0], [0.55,0.3,0.35], [0.85,0.75,0.55]],
	["lb", [0,0,0], [0.5,0.25,0.35], [0.8,0.6,0.35]]]],
"laundry": ["washer", [
	["cf", [0.3,0.6,0.85], [1,1,1], [1,1,1]],
	["cf", [0.9,0.93,0.95], [0.2,0.45,0.7], [0.2,0.45,0.7]],
	["lb", [0,0,0], [0.25,0.5,0.75], [0.5,0.8,0.95]],
	["cb", [0,0,0], [0.6,0.85,0.95], [0.2,0.45,0.7]]]],
"tailor": ["needle", [
	["cf", [0.25,0.2,0.3], [1,0.9,0.8], [0.8,0.6,0.3]],
	["cf", [0.55,0.45,0.35], [1,1,1], [0.3,0.2,0.2]],
	["cb", [0,0,0], [0.35,0.25,0.4], [0.8,0.6,0.3]],
	["lb", [0,0,0], [0.35,0.3,0.4], [0.75,0.55,0.3]]]],
"office": ["case", [
	["cf", [0.2,0.25,0.35], [1,1,1], [0.8,0.65,0.3]],
	["cf", [0.85,0.85,0.82], [0.2,0.3,0.45], [0.7,0.55,0.25]],
	["cb", [0,0,0], [0.25,0.35,0.5], [0.75,0.6,0.3]],
	["lb", [0,0,0], [0.25,0.35,0.5], [0.75,0.6,0.3]]]],
"attara": ["mortar", [
	["cf", [0.2,0.4,0.15], [1,0.95,0.8], [0.7,0.5,0.2]],
	["cf", [0.55,0.35,0.15], [1,1,1], [0.3,0.5,0.2]],
	["cb", [0,0,0], [0.25,0.45,0.2], [0.7,0.5,0.2]],
	["lb", [0,0,0], [0.3,0.45,0.2], [0.65,0.45,0.2]]]],
"flowers": ["flower", [
	["cf", [0.15,0.45,0.2], [1,1,1], [1,0.5,0.6]],
	["cf", [0.9,0.92,0.85], [0.2,0.5,0.25], [0.9,0.4,0.5]],
	["ne", [0,0,0], [1,0.45,0.6], [0.5,1,0.5]],
	["lb", [0,0,0], [0.25,0.5,0.3], [0.9,0.45,0.55]]]],
"electric": ["bulb", [
	["cf", [0.9,0.7,0.1], [0.1,0.1,0.1], [0.9,0.7,0.1]],
	["cf", [0.12,0.12,0.14], [1,0.85,0.2], [1,0.85,0.2]],
	["cb", [0,0,0], [0.15,0.15,0.15], [0.9,0.7,0.1]],
	["lb", [0,0,0], [0.75,0.6,0.1], [0.15,0.15,0.15]]]],
}

const Brands := preload("res://scripts/shop_brands.gd")

## Estimated text width: avg Arabic glyph ~0.62*height, Latin ~0.5, space 0.34.
static func _est(t: String, hgt: float, per: float) -> float:
	var u := 0.0
	for i in t.length():
		u += 0.34 if t[i] == " " else per
	return u * hgt

static func _fit(t: String, hgt: float, max_w: float, per: float) -> float:
	if t == "":
		return 0.0
	var w := _est(t, hgt, per)
	return hgt if w <= max_w else hgt * max_w / w

## Build the full 3D brand sign for one shop unit. S = shops builder.
static func build(S: Object, tag: String, trade: String, uw: float) -> void:
	var nm: Array = Brands.NAMES.get(tag, [tag, ""])
	var t: Array = TRADES.get(trade, TRADES["resto"])
	var variants: Array = t[1]
	var v: Array = variants[abs(hash(tag)) % variants.size()]
	var arch: String = v[0]
	var letters := Color(v[2][0], v[2][1], v[2][2])
	var accent := Color(v[3][0], v[3][1], v[3][2])
	var fascia := Color(v[1][0], v[1][1], v[1][2])
	var glow := 0.35
	if arch == "ne":
		glow = 0.9
	elif arch == "lb":
		glow = 0.25
	var has_emblem := uw >= 5.5
	var max_w := uw - (2.0 if has_emblem else 0.9)
	var ar_h := _fit(nm[0], 0.46 if nm[1] != "" else 0.56, max_w, 0.62)
	var lat_h := _fit(nm[1], 0.16, max_w, 0.5) if nm[1] != "" else 0.0
	var cy_ := 3.98
	var text_x := 0.3 if has_emblem else 0.0
	var z := 0.12
	match arch:
		"cf":
			var mf: Material = S._m(fascia, 0.5)
			S.bx(mf, uw - 0.08, 1.18, 0.14, 0, cy_, 0.05, S.VIS_OUT * 1.4, true)
			var ma: Material = S._m(accent, 0.5)
			S.bx(ma, uw - 0.08, 0.06, 0.15, 0, cy_ + 0.56, 0.06, S.VIS_OUT, true)
			S.bx(ma, uw - 0.08, 0.06, 0.15, 0, cy_ - 0.56, 0.06, S.VIS_OUT, true)
			z = 0.14
		"lb":
			var sw: float = minf(uw - 0.5, _est(nm[0], ar_h, 0.62) + (1.7 if has_emblem else 0.9))
			var face: Material = S._em(Color(0.96, 0.94, 0.88), 0.45)
			S.bx(face, sw, 0.98, 0.2, 0, cy_, 0.08, S.VIS_OUT * 1.4, true)
			var fr: Material = S._m(Color(0.12, 0.12, 0.13), 0.5, 0.6)
			S.bx(fr, sw + 0.1, 0.09, 0.22, 0, cy_ + 0.53, 0.08, S.VIS_OUT, true)
			S.bx(fr, sw + 0.1, 0.09, 0.22, 0, cy_ - 0.53, 0.08, S.VIS_OUT, true)
			z = 0.19
		"ne":
			var md: Material = S._m(Color(0.06, 0.06, 0.08), 0.6)
			S.bx(md, uw - 0.08, 1.18, 0.1, 0, cy_, 0.03, S.VIS_OUT * 1.4, true)
			var nsm: Material = S._em(accent, 2.4, false)
			S.bx(nsm, _est(nm[0], ar_h, 0.62) * 0.9, 0.035, 0.03, text_x, cy_ - 0.5, 0.12, S.VIS_OUT, true)
			z = 0.1
	if arch == "cb" or arch == "ne":
		var fix: Material = S._m(Color(0.1, 0.1, 0.1), 0.4, 0.7)
		var lens: Material = S._em(Color(1, 0.95, 0.85), 1.8)
		var nsp := maxi(int(uw / 3.0), 2)
		for i in nsp:
			var sx: float = -uw * 0.5 + (i + 0.5) * uw / nsp
			S.bx(fix, 0.12, 0.06, 0.18, sx, 4.68, 0.22, S.VIS_OUT, true)
			S.bx(lens, 0.1, 0.02, 0.14, sx, 4.64, 0.24, S.VIS_OUT)
	if has_emblem:
		_emblem(S, t[0], -(uw * 0.5) + 0.72, cy_, z + 0.03, 0.6, letters, accent)
	var ly1 := cy_ + (0.27 if lat_h > 0.0 else 0.0)
	var l1: RefCounted = S._text(nm[0], text_x, ly1, z, int(ar_h / 0.0036), letters, Color(0, 0, 0, 0), 130.0)
	l1.outline_size = 0
	l1.glow = glow
	if lat_h > 0.0:
		var l2: RefCounted = S._text(nm[1], text_x, cy_ - 0.33, z, int(lat_h / 0.0036), accent, Color(0, 0, 0, 0), 110.0)
		l2.outline_size = 0
		l2.glow = glow * 0.8
	if uw > 7.0 and abs(hash(tag)) % 5 == 0:
		_blade(S, nm[0].split(" ")[0], letters, uw)

## Perpendicular double-sided lightbox blade with the trade word.
static func _blade(S: Object, word: String, letters: Color, uw: float) -> void:
	var x: float = uw * 0.5 - 0.16
	var face: Material = S._em(Color(0.95, 0.93, 0.86), 0.5)
	var fr: Material = S._m(Color(0.1, 0.1, 0.12), 0.5, 0.6)
	S.bx(fr, 0.05, 0.05, 0.6, x, 3.42, 0.5, S.VIS_OUT, true)
	S.bx(fr, 0.05, 0.05, 0.6, x, 2.5, 0.5, S.VIS_OUT, true)
	S.bx(face, 0.08, 0.78, 0.9, x, 2.95, 0.75, S.VIS_OUT, true)
	S.bx(fr, 0.09, 0.06, 0.94, x, 3.36, 0.75, S.VIS_OUT, true)
	S.bx(fr, 0.09, 0.06, 0.94, x, 2.54, 0.75, S.VIS_OUT, true)
	var l: RefCounted = S.city._label(word, S.P(x, 2.95, 0.76), 52, letters, S._yaw + PI * 0.5, true, 70.0)
	l.outline_size = 0
	l.glow = 0.6

## In-plane rolled box (emblem parts) and street-facing disc helpers.
static func _bxz(S: Object, mat: Material, sx: float, sy: float, sz: float, lx: float, ly: float, lz: float, roll: float) -> void:
	var b := Basis(Vector3.UP, S._yaw) * Basis(Vector3.FORWARD, roll) * Basis.from_scale(Vector3(sx, sy, sz))
	S.city._batch("sh_bz_%d" % mat.get_instance_id(), S.city._box_mesh(), mat, Transform3D(b, S.P(lx, ly, lz)), S.VIS_OUT, true)

static func _disc(S: Object, mat: Material, r: float, thick: float, lx: float, ly: float, lz: float) -> void:
	var mesh: Mesh = S.city._cyl_mesh(r, r, thick, 14)
	S.city._batch("sh_dc_%d_%d" % [mat.get_instance_id(), mesh.get_instance_id()], mesh, mat, Transform3D(Basis(Vector3.UP, S._yaw) * Basis(Vector3.RIGHT, PI * 0.5), S.P(lx, ly, lz)), S.VIS_OUT, true)

## Geometric trade emblem (the shop's logo), centred at cx/cy_, scale s.
static func _emblem(S: Object, id: String, cx: float, cy_: float, z: float, s: float, lc: Color, ac: Color) -> void:
	var m1: Material = S._m(lc, 0.45)
	var m2: Material = S._m(ac, 0.45)
	var mw: Material = S._m(Color(0.95, 0.95, 0.93), 0.5)
	var mg: Material = S._em(ac, 1.4, false)
	match id:
		"cross":
			_disc(S, mw, 0.52 * s, 0.04, cx, cy_, z)
			S.bx(m2, 0.24 * s, 0.9 * s, 0.05, cx, cy_, z + 0.03, S.VIS_OUT, true)
			S.bx(m2, 0.7 * s, 0.26 * s, 0.05, cx, cy_, z + 0.03, S.VIS_OUT, true)
		"cup":
			S.bx(m1, 0.5 * s, 0.5 * s, 0.06, cx, cy_ - 0.02 * s, z, S.VIS_OUT, true)
			S.bx(m2, 0.56 * s, 0.08 * s, 0.07, cx, cy_ + 0.26 * s, z, S.VIS_OUT, true)
			S.bx(m2, 0.72 * s, 0.06 * s, 0.07, cx, cy_ - 0.34 * s, z, S.VIS_OUT, true)
			S.bx(m2, 0.06 * s, 0.22 * s, 0.06, cx + 0.33 * s, cy_ + 0.06 * s, z, S.VIS_OUT, true)
			S.bx(m2, 0.14 * s, 0.06 * s, 0.06, cx + 0.37 * s, cy_ + 0.16 * s, z, S.VIS_OUT, true)
			for sx in [-0.09, 0.09]:
				_bxz(S, m2, 0.045 * s, 0.22 * s, 0.04, cx + sx * s, cy_ + 0.5 * s, z, 0.15 * sx * 10.0)
		"dish":
			_disc(S, mw, 0.44 * s, 0.05, cx, cy_ - 0.18 * s, z)
			S.sp(m1, 0.3 * s, cx, cy_ - 0.14 * s, z, 10, S.VIS_OUT)
			S.sp(m2, 0.07 * s, cx, cy_ + 0.17 * s, z, 6, S.VIS_OUT)
		"burger":
			S.bx(m1, 0.6 * s, 0.15 * s, 0.07, cx, cy_ - 0.25 * s, z, S.VIS_OUT, true)
			S.bx(S._m(Color(0.3, 0.15, 0.08), 0.7), 0.64 * s, 0.1 * s, 0.07, cx, cy_ - 0.09 * s, z, S.VIS_OUT, true)
			S.bx(m2, 0.62 * s, 0.06 * s, 0.07, cx, cy_ + 0.02 * s, z, S.VIS_OUT, true)
			S.sp(m1, 0.3 * s, cx, cy_ + 0.06 * s, z, 10, S.VIS_OUT)
		"wheat":
			_bxz(S, m2, 0.05 * s, 0.85 * s, 0.05, cx, cy_, z, 0.28)
			for i in 3:
				var yy: float = cy_ + (0.02 + i * 0.2) * s
				_bxz(S, m1, 0.18 * s, 0.09 * s, 0.05, cx - 0.11 * s, yy, z, 0.5)
				_bxz(S, m1, 0.18 * s, 0.09 * s, 0.05, cx + 0.11 * s, yy, z, -0.5)
		"candy":
			S.bx(m1, 0.45 * s, 0.34 * s, 0.07, cx, cy_, z, S.VIS_OUT, true)
			S.bx(m2, 0.1 * s, 0.34 * s, 0.08, cx, cy_, z, S.VIS_OUT, true)
			_bxz(S, m2, 0.2 * s, 0.2 * s, 0.05, cx - 0.32 * s, cy_, z, PI * 0.25)
			_bxz(S, m2, 0.2 * s, 0.2 * s, 0.05, cx + 0.32 * s, cy_, z, PI * 0.25)
		"basket":
			S.bx(m1, 0.56 * s, 0.36 * s, 0.07, cx, cy_ - 0.14 * s, z, S.VIS_OUT, true)
			S.bx(m2, 0.64 * s, 0.07 * s, 0.08, cx, cy_ + 0.07 * s, z, S.VIS_OUT, true)
			_bxz(S, m2, 0.05 * s, 0.32 * s, 0.05, cx - 0.15 * s, cy_ + 0.28 * s, z, 0.5)
			_bxz(S, m2, 0.05 * s, 0.32 * s, 0.05, cx + 0.15 * s, cy_ + 0.28 * s, z, -0.5)
		"hanger":
			_bxz(S, m2, 0.05 * s, 0.2 * s, 0.05, cx, cy_ + 0.38 * s, z, 0.45)
			_bxz(S, m1, 0.05 * s, 0.52 * s, 0.05, cx - 0.14 * s, cy_ + 0.04 * s, z, 0.85)
			_bxz(S, m1, 0.05 * s, 0.52 * s, 0.05, cx + 0.14 * s, cy_ + 0.04 * s, z, -0.85)
			S.bx(m1, 0.46 * s, 0.05 * s, 0.05, cx, cy_ - 0.16 * s, z, S.VIS_OUT, true)
		"phone":
			S.bx(m1, 0.34 * s, 0.64 * s, 0.07, cx, cy_, z, S.VIS_OUT, true)
			S.bx(mg, 0.26 * s, 0.46 * s, 0.02, cx, cy_ + 0.01 * s, z + 0.045, S.VIS_OUT)
			S.bx(m2, 0.1 * s, 0.03 * s, 0.02, cx, cy_ + 0.27 * s, z + 0.045, S.VIS_OUT)
		"glass":
			S.bx(m1, 0.36 * s, 0.5 * s, 0.07, cx, cy_ - 0.03 * s, z, S.VIS_OUT, true)
			S.bx(mg, 0.3 * s, 0.34 * s, 0.02, cx, cy_ - 0.08 * s, z + 0.045, S.VIS_OUT)
			_bxz(S, m2, 0.045 * s, 0.32 * s, 0.04, cx + 0.11 * s, cy_ + 0.33 * s, z, 0.35)
			S.sp(m2, 0.09 * s, cx - 0.14 * s, cy_ + 0.24 * s, z, 8, S.VIS_OUT)
		"flame":
			S.cy(m1, 0.02 * s, 0.27 * s, 0.72 * s, cx, cy_ + 0.1 * s, z, 8, S.VIS_OUT, true)
			S.cy(mg, 0.01 * s, 0.15 * s, 0.45 * s, cx, cy_ + 0.02 * s, z + 0.02, 8, S.VIS_OUT)
		"sparkle":
			_bxz(S, m2, 0.1 * s, 0.72 * s, 0.05, cx, cy_, z, 0.0)
			_bxz(S, m2, 0.1 * s, 0.5 * s, 0.05, cx, cy_, z, PI * 0.5)
			S.sp(m1, 0.09 * s, cx, cy_, z + 0.02, 6, S.VIS_OUT)
		"pole":
			S.cy(mw, 0.13 * s, 0.13 * s, 0.75 * s, cx, cy_, z, 10, S.VIS_OUT, true)
			S.cy(S._m(Color(0.8, 0.1, 0.12), 0.5), 0.135 * s, 0.135 * s, 0.12 * s, cx, cy_ + 0.18 * s, z, 10, S.VIS_OUT, true)
			S.cy(S._m(Color(0.1, 0.2, 0.6), 0.5), 0.135 * s, 0.135 * s, 0.12 * s, cx, cy_ - 0.08 * s, z, 10, S.VIS_OUT, true)
			S.sp(m2, 0.12 * s, cx, cy_ + 0.46 * s, z, 8, S.VIS_OUT)
			S.sp(m2, 0.12 * s, cx, cy_ - 0.46 * s, z, 8, S.VIS_OUT)
		"tire":
			_disc(S, S._m(Color(0.08, 0.08, 0.08), 0.85), 0.42 * s, 0.08, cx, cy_, z)
			_disc(S, m1, 0.2 * s, 0.1, cx, cy_, z + 0.01)
			S.sp(m2, 0.05 * s, cx, cy_, z + 0.06, 6, S.VIS_OUT)
		"diamond":
			S.cy(m1, 0.001 * s, 0.28 * s, 0.3 * s, cx, cy_ + 0.24 * s, z, 4, S.VIS_OUT, true)
			S.cy(m1, 0.28 * s, 0.001 * s, 0.44 * s, cx, cy_ - 0.19 * s, z, 4, S.VIS_OUT, true)
			S.sp(mg, 0.05 * s, cx + 0.24 * s, cy_ + 0.42 * s, z, 6, S.VIS_OUT)
		"shoe":
			S.bx(m1, 0.62 * s, 0.08 * s, 0.07, cx, cy_ - 0.2 * s, z, S.VIS_OUT, true)
			S.bx(m1, 0.1 * s, 0.16 * s, 0.07, cx - 0.24 * s, cy_ - 0.09 * s, z, S.VIS_OUT, true)
			_bxz(S, m2, 0.46 * s, 0.2 * s, 0.06, cx + 0.03 * s, cy_ + 0.03 * s, z, 0.15)
		"bottle":
			S.bx(m1, 0.34 * s, 0.46 * s, 0.07, cx, cy_ - 0.1 * s, z, S.VIS_OUT, true)
			S.cy(m2, 0.05 * s, 0.05 * s, 0.15 * s, cx, cy_ + 0.2 * s, z, 8, S.VIS_OUT, true)
			S.bx(m2, 0.15 * s, 0.12 * s, 0.07, cx, cy_ + 0.33 * s, z, S.VIS_OUT, true)
		"gamepad":
			S.bx(m1, 0.6 * s, 0.3 * s, 0.07, cx, cy_ + 0.05 * s, z, S.VIS_OUT, true)
			_bxz(S, m1, 0.15 * s, 0.26 * s, 0.07, cx - 0.26 * s, cy_ - 0.14 * s, z, 0.3)
			_bxz(S, m1, 0.15 * s, 0.26 * s, 0.07, cx + 0.26 * s, cy_ - 0.14 * s, z, -0.3)
			S.sp(m2, 0.05 * s, cx + 0.16 * s, cy_ + 0.08 * s, z + 0.04, 6, S.VIS_OUT)
			S.sp(m2, 0.05 * s, cx + 0.24 * s, cy_ + 0.0 * s, z + 0.04, 6, S.VIS_OUT)
			S.bx(m2, 0.12 * s, 0.04 * s, 0.02, cx - 0.16 * s, cy_ + 0.05 * s, z + 0.045, S.VIS_OUT)
			S.bx(m2, 0.04 * s, 0.12 * s, 0.02, cx - 0.16 * s, cy_ + 0.05 * s, z + 0.045, S.VIS_OUT)
		"book":
			_bxz(S, m1, 0.3 * s, 0.42 * s, 0.05, cx - 0.13 * s, cy_, z, 0.22)
			_bxz(S, m1, 0.3 * s, 0.42 * s, 0.05, cx + 0.13 * s, cy_, z, -0.22)
			S.bx(m2, 0.06 * s, 0.42 * s, 0.06, cx, cy_, z, S.VIS_OUT, true)
		"dumbbell":
			var rot := Basis(Vector3.FORWARD, PI * 0.5)
			S.cy(m2, 0.035 * s, 0.035 * s, 0.62 * s, cx, cy_, z, 8, S.VIS_OUT, true, rot)
			for ex in [-1.0, 1.0]:
				S.cy(m1, 0.15 * s, 0.15 * s, 0.07 * s, cx + ex * 0.22 * s, cy_, z, 10, S.VIS_OUT, true, rot)
				S.cy(m1, 0.11 * s, 0.11 * s, 0.07 * s, cx + ex * 0.3 * s, cy_, z, 10, S.VIS_OUT, true, rot)
		"spool":
			S.cy(m1, 0.15 * s, 0.15 * s, 0.42 * s, cx, cy_, z, 10, S.VIS_OUT, true)
			S.cy(m2, 0.21 * s, 0.21 * s, 0.05 * s, cx, cy_ + 0.21 * s, z, 10, S.VIS_OUT, true)
			S.cy(m2, 0.21 * s, 0.21 * s, 0.05 * s, cx, cy_ - 0.21 * s, z, 10, S.VIS_OUT, true)
		"washer":
			S.bx(m1, 0.56 * s, 0.62 * s, 0.07, cx, cy_, z, S.VIS_OUT, true)
			_disc(S, m2, 0.24 * s, 0.02, cx, cy_ - 0.04 * s, z + 0.04)
			_disc(S, mw, 0.18 * s, 0.03, cx, cy_ - 0.04 * s, z + 0.05)
			S.bx(m2, 0.5 * s, 0.08 * s, 0.02, cx, cy_ + 0.25 * s, z + 0.045, S.VIS_OUT)
		"needle":
			_bxz(S, m2, 0.035 * s, 0.75 * s, 0.04, cx + 0.12 * s, cy_, z, -0.3)
			S.cy(m1, 0.13 * s, 0.13 * s, 0.22 * s, cx - 0.14 * s, cy_ - 0.2 * s, z, 8, S.VIS_OUT, true)
		"case":
			S.bx(m1, 0.56 * s, 0.4 * s, 0.07, cx, cy_ - 0.06 * s, z, S.VIS_OUT, true)
			S.bx(m2, 0.56 * s, 0.06 * s, 0.08, cx, cy_ + 0.05 * s, z, S.VIS_OUT, true)
			S.bx(m2, 0.2 * s, 0.05 * s, 0.06, cx, cy_ + 0.22 * s, z, S.VIS_OUT, true)
			S.bx(m2, 0.05 * s, 0.08 * s, 0.06, cx - 0.1 * s, cy_ + 0.18 * s, z, S.VIS_OUT, true)
			S.bx(m2, 0.05 * s, 0.08 * s, 0.06, cx + 0.1 * s, cy_ + 0.18 * s, z, S.VIS_OUT, true)
		"mortar":
			S.cy(m1, 0.3 * s, 0.2 * s, 0.3 * s, cx, cy_ - 0.15 * s, z, 10, S.VIS_OUT, true)
			_bxz(S, m2, 0.08 * s, 0.42 * s, 0.06, cx + 0.15 * s, cy_ + 0.14 * s, z, -0.5)
		"flower":
			for i in 5:
				var a: float = i * TAU / 5.0
				S.sp(m1, 0.12 * s, cx + cos(a) * 0.22 * s, cy_ + sin(a) * 0.22 * s, z, 6, S.VIS_OUT)
			S.sp(m2, 0.11 * s, cx, cy_, z + 0.02, 6, S.VIS_OUT)
		"bulb":
			S.sp(mg, 0.22 * s, cx, cy_ + 0.08 * s, z, 10, S.VIS_OUT)
			S.cy(m1, 0.09 * s, 0.11 * s, 0.17 * s, cx, cy_ - 0.2 * s, z, 8, S.VIS_OUT, true)
			for a in [0.5, 1.07, 1.64]:
				_bxz(S, m2, 0.04 * s, 0.14 * s, 0.03, cx + cos(a) * 0.34 * s, cy_ + 0.08 * s + sin(a) * 0.34 * s, z, a - PI * 0.5)
