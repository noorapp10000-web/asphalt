extends RefCounted
## ARKAB city detail pass (v14).
##
## * Residential facades: real balconies (slab + parapet + rail), window AC
##   units, plants, roof parapets, water tanks and satellite dishes; every
##   building gets a unique number that is shown on its entrance and the map.
## * Solid back buildings fill block courtyards (no hollow blocks).
## * Civic compounds with a purpose: hospital, police station, sports club,
##   business park, fire station, mosque + school.
## * Full ARKAB service station: canopy, detailed pumps, 24h market with a
##   real interior, mechanic workshop with lift, automatic car wash, tyre /
##   air point, vacuum bays and the ARKAB Petroleum head office.
## Everything is batched through city._batch (MultiMesh) for performance.

var C: Node3D
var M := {}
var places: Array = []        # {ar, en, pos, kind} — map + GPS list
var map_rects: Array = []     # {rect: Rect2, col: Color} — painted on the map
var map_labels: Array = []    # {pos: Vector3, ar, en} — small map captions
var buildings: Array = []     # {pos: Vector3, num: int} — numbered buildings
var _o := Vector3.ZERO
var _yaw := 0.0
var _basis := Basis()
var rng := RandomNumberGenerator.new()

const EgyptV48 := preload("res://scripts/egypt_v48.gd")
const G := 0.15               # sidewalk / block ground height

const CIVIC := {
	Vector2i(0, 1): "hospital",
	Vector2i(4, 2): "police",
	Vector2i(4, 5): "club",
	Vector2i(5, 1): "business",
	Vector2i(0, 2): "fire",
	Vector2i(2, 5): "mosque_school",
}

func setup(city: Node3D) -> void:
	C = city
	rng.seed = 14_2026
	var mk := func(c: Color, r := 0.8, m := 0.0) -> StandardMaterial3D:
		var s := StandardMaterial3D.new()
		s.albedo_color = c
		s.roughness = r
		s.metallic = m
		return s
	M.plaster_a = mk.call(Color(0.86, 0.82, 0.74))
	M.plaster_b = mk.call(Color(0.78, 0.7, 0.58))
	M.plaster_c = mk.call(Color(0.7, 0.55, 0.45))
	M.white_wall = mk.call(Color(0.93, 0.93, 0.91), 0.7)
	M.grey_wall = mk.call(Color(0.6, 0.62, 0.64), 0.75)
	M.dark_wall = mk.call(Color(0.22, 0.24, 0.27), 0.6)
	M.slab = mk.call(Color(0.8, 0.78, 0.74), 0.85)
	M.rail = mk.call(Color(0.12, 0.12, 0.13), 0.45, 0.6)
	M.rail_green = mk.call(Color(0.12, 0.28, 0.22), 0.5, 0.4)
	M.ac = mk.call(Color(0.9, 0.9, 0.88), 0.5, 0.2)
	M.ac_grill = mk.call(Color(0.25, 0.25, 0.26), 0.6, 0.3)
	M.tank = mk.call(Color(0.12, 0.13, 0.15), 0.6)
	M.dish = mk.call(Color(0.92, 0.92, 0.9), 0.4, 0.3)
	M.plant = mk.call(Color(0.2, 0.42, 0.16), 0.9)
	M.pot = mk.call(Color(0.55, 0.28, 0.16), 0.9)
	M.laundry = mk.call(Color(0.85, 0.35, 0.3), 0.9)
	M.laundry2 = mk.call(Color(0.3, 0.45, 0.8), 0.9)
	M.glass = mk.call(Color(0.12, 0.2, 0.26), 0.05, 0.6)
	M.glass_blue = mk.call(Color(0.1, 0.22, 0.36), 0.05, 0.7)
	M.glass_clear = mk.call(Color(0.55, 0.7, 0.75, 0.3), 0.05, 0.2)
	M.glass_clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	M.alu = mk.call(Color(0.72, 0.74, 0.76), 0.35, 0.8)
	M.red = mk.call(Color(0.78, 0.07, 0.06), 0.5)
	M.blue = mk.call(Color(0.06, 0.22, 0.6), 0.5)
	M.navy = mk.call(Color(0.05, 0.1, 0.25), 0.5)
	M.green = mk.call(Color(0.1, 0.5, 0.2), 0.6)
	M.yellow = mk.call(Color(0.96, 0.75, 0.1), 0.5)
	M.black = mk.call(Color(0.05, 0.05, 0.06), 0.5)
	M.rubber = mk.call(Color(0.06, 0.06, 0.06), 0.9)
	M.chrome = mk.call(Color(0.85, 0.85, 0.86), 0.15, 1.0)
	M.wood = mk.call(Color(0.45, 0.3, 0.18), 0.8)
	M.tile = mk.call(Color(0.86, 0.86, 0.84), 0.3)
	M.epoxy = mk.call(Color(0.42, 0.44, 0.46), 0.35)
	M.pitch = mk.call(Color(0.16, 0.48, 0.18), 0.95)
	M.court = mk.call(Color(0.2, 0.42, 0.62), 0.8)
	M.court_out = mk.call(Color(0.55, 0.25, 0.2), 0.85)
	M.track = mk.call(Color(0.62, 0.24, 0.18), 0.9)
	M.line = mk.call(Color(0.96, 0.96, 0.96), 0.6)
	M.water = mk.call(Color(0.1, 0.55, 0.75, 0.85), 0.05, 0.1)
	M.water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	M.pool_tile = mk.call(Color(0.35, 0.75, 0.85), 0.3)
	M.asphalt = mk.call(Color(0.16, 0.16, 0.17), 0.95)
	M.concrete = mk.call(Color(0.62, 0.61, 0.58), 0.9)
	M.concrete_dark = mk.call(Color(0.42, 0.41, 0.39), 0.95)
	M.orange = mk.call(Color(0.95, 0.45, 0.08), 0.8)
	M.marble = mk.call(Color(0.9, 0.88, 0.84), 0.25)
	M.gold = mk.call(Color(0.85, 0.65, 0.2), 0.3, 0.9)
	M.dome = mk.call(Color(0.32, 0.58, 0.55), 0.45, 0.3)
	M.brand = C.mats.brand
	M.goods = []
	for col in [Color(0.85, 0.2, 0.15), Color(0.95, 0.75, 0.1), Color(0.15, 0.45, 0.85), Color(0.2, 0.65, 0.3), Color(0.95, 0.95, 0.9), Color(0.6, 0.3, 0.6)]:
		M.goods.append(mk.call(col, 0.6))
	M.light = _em(Color(1, 0.98, 0.92), 2.2)
	M.light_blue = _em(Color(0.4, 0.75, 1.0), 2.5)
	M.light_red = _em(Color(1, 0.15, 0.1), 2.5)
	M.screen = _em(Color(0.45, 0.85, 1.0), 1.2)
	M.fridge = _em(Color(0.85, 0.95, 1.0), 1.4)
	M.cross = _em(Color(0.9, 0.05, 0.05), 1.5)
	M.green_cross = _em(Color(0.1, 0.85, 0.3), 1.5)

func _em(c: Color, e: float) -> StandardMaterial3D:
	var s := StandardMaterial3D.new()
	s.albedo_color = c
	s.emission_enabled = true
	s.emission = c
	s.emission_energy_multiplier = e
	return s

# ---------------------------------------------------------------- helpers --
func B(mat: Material, size: Vector3, pos: Vector3, yaw := 0.0, vis := 0.0, shadow := true) -> void:
	C._bbox("d%d" % mat.get_instance_id(), mat, size, pos, yaw, vis, shadow)

func CY(mat: Material, r: float, h: float, pos: Vector3, seg := 12, vis := 0.0, basis := Basis()) -> void:
	C._batch("c%d_%.2f_%.2f_%d" % [mat.get_instance_id(), r, h, seg], C._cyl_mesh(r, r, h, seg), mat, Transform3D(basis, pos), vis, true)

func SP(mat: Material, r: float, pos: Vector3, vis := 0.0) -> void:
	if _mute: return
	C._batch("s%d_%.2f" % [mat.get_instance_id(), r], C._sphere_mesh(r, 10), mat, Transform3D(Basis(), pos), vis, false)

## Local frame: origin, yaw (local +Z = front).
func frame(o: Vector3, yaw: float) -> void:
	_o = o
	_yaw = yaw
	_basis = Basis(Vector3.UP, yaw)

func P(x: float, y: float, z: float) -> Vector3:
	return _o + _basis * Vector3(x, y, z)

var _mute := false
func b(mat: Material, sx: float, sy: float, sz: float, x: float, y: float, z: float, vis := 0.0, shadow := true) -> void:
	if _mute: return
	B(mat, Vector3(sx, sy, sz), P(x, y, z), _yaw, vis, shadow)

func _hedge_col(sx: float, sy: float, sz: float, x: float, y: float, z: float) -> void:
	C._col_box(Vector3(sx, sy, sz), P(x, y, z), _yaw)

func solid(mat: Material, sx: float, sy: float, sz: float, x: float, y: float, z: float) -> void:
	b(mat, sx, sy, sz, x, y, z)
	C._col_box(Vector3(sx, sy, sz), P(x, y, z), _yaw)

func cy(mat: Material, r: float, h: float, x: float, y: float, z: float, seg := 12, vis := 0.0) -> void:
	if _mute: return
	CY(mat, r, h, P(x, y, z), seg, vis)

func txt(t: String, x: float, y: float, z: float, size: int, col: Color, outline := Color(0, 0, 0, 0), vis := 120.0, face_yaw := 0.0) -> RefCounted:
	var l: RefCounted = C._label(t, P(x, y, z), size, col, _yaw + face_yaw, false, vis)
	if outline.a > 0.0:
		l.outline_size = maxi(size / 10, 4)
		l.outline_modulate = outline
	return l

func place(ar: String, en: String, pos: Vector3, kind: String) -> void:
	places.append({"ar": ar, "en": en, "pos": pos, "kind": kind})

func _rect_local(x0: float, z0: float, x1: float, z1: float) -> Rect2:
	var pts := [P(x0, 0, z0), P(x1, 0, z0), P(x1, 0, z1), P(x0, 0, z1)]
	var r := Rect2(Vector2(pts[0].x, pts[0].z), Vector2.ZERO)
	for p in pts:
		r = r.expand(Vector2(p.x, p.z))
	return r

func map_rect(x0: float, z0: float, x1: float, z1: float, col: Color) -> void:
	map_rects.append({"rect": _rect_local(x0, z0, x1, z1), "col": col})

func bld_rect(x0: float, z0: float, x1: float, z1: float) -> void:
	C._bld_rects.append(_rect_local(x0, z0, x1, z1))

# ======================================================= residential =====
## Called for every building row spec (after shops.gd built the box).
func facades(specs: Array) -> void:
	for s in specs:
		_facade(s)

func _facade(s: Dictionary) -> void:
	var h: float = s.h
	var w: float = s.w
	var d: float = s.d
	var f: Vector3 = s.front
	frame(s.fpos, s.yaw)
	_trim(s)
	var top := G + h
	var floors := int((h - 0.8 - 4.4) / 3.3)
	buildings.append({"pos": s.fpos - f * 1.0, "num": int(s.get("num", 0))})
	# roof parapet + roof furniture on every building
	var pz := -d * 0.5
	b(M.slab, w - 0.2, 0.9, 0.25, 0, top + 0.45, -0.22, 260.0)
	b(M.slab, w - 0.2, 0.9, 0.25, 0, top + 0.45, -d + 0.35, 260.0)
	b(M.slab, 0.25, 0.9, d - 0.5, -w * 0.5 + 0.22, top + 0.45, pz, 260.0)
	b(M.slab, 0.25, 0.9, d - 0.5, w * 0.5 - 0.22, top + 0.45, pz, 260.0)
	# stair / lift room on the roof
	b(M.plaster_a, 3.0, 2.6, 3.4, -w * 0.25, top + 1.3, pz, 260.0)
	for k in rng.randi_range(1, 3):
		cy(M.tank, 0.55, 1.1, rng.randf_range(-w * 0.35, w * 0.35), top + 0.55, pz + rng.randf_range(-d * 0.25, d * 0.25), 10, 220.0)
	if rng.randf() < 0.7:
		var dx := rng.randf_range(-w * 0.3, w * 0.3)
		cy(M.rail, 0.03, 1.2, dx, top + 0.6, -1.2, 6, 160.0)
		CY(M.dish, 0.45, 0.06, P(dx, top + 1.2, -1.0), 14, 160.0, _basis * Basis(Vector3.RIGHT, 1.1))
	if floors < 1 or h > 55.0:
		return
	_mute = s.get("v20", false)   # v20 builds its own modelled floors
	# balcony style per building
	var style := rng.randi_range(0, 3)
	var plaster: Material = [M.plaster_a, M.plaster_b, M.plaster_c, M.white_wall][rng.randi_range(0, 3)]
	var railm: Material = M.rail if rng.randf() < 0.7 else M.rail_green
	for k in floors:
		var y := 0.15 + 4.4 + k * 3.3
		# v17: projecting window sill course + lintel band on every floor
		b(M.slab, w - 0.5, 0.1, 0.16, 0, y + 0.68, 0.08, 140.0, false)
		b(M.slab, w - 0.5, 0.07, 0.08, 0, y + 2.82, 0.04, 110.0, false)
		match style:
			0:   # one wide central balcony per floor
				_balcony(0.0, y, minf(w * 0.55, 9.0), plaster, railm)
			1:   # two balconies
				_balcony(-w * 0.25, y, minf(w * 0.3, 5.0), plaster, railm)
				_balcony(w * 0.25, y, minf(w * 0.3, 5.0), plaster, railm)
			2:   # alternating: balcony on odd floors, AC units on others
				if k % 2 == 0:
					_balcony(w * 0.2, y, minf(w * 0.4, 6.0), plaster, railm)
				else:
					_ac_unit(-w * 0.3, y + 0.9)
			_:   # bay windows (closed box balconies, very Cairene)
				b(plaster, minf(w * 0.4, 5.0), 3.0, 0.9, 0, y + 1.5, 0.45, 160.0)
				b(M.glass, minf(w * 0.4, 5.0) - 0.6, 1.5, 0.05, 0, y + 1.75, 0.92, 160.0, false)
				b(plaster, minf(w * 0.4, 5.0) + 0.1, 0.12, 1.0, 0, y + 0.06, 0.5, 160.0, false)
		if rng.randf() < 0.35:
			_ac_unit(rng.randf_range(-w * 0.45, w * 0.45), y + 0.8)
	_mute = false
	# building number plate high on the facade (also on map)
	if s.get("num", 0) > 0 and w > 8.0:
		b(M.navy, 1.0, 0.5, 0.04, w * 0.5 - 0.9, 4.25, 0.03, 60.0, false)
		txt(str(s.num), w * 0.5 - 0.9, 4.25, 0.06, 64, Color(1, 1, 1), Color(0, 0, 0, 0), 60.0)

func _balcony(x: float, y: float, bw: float, plaster: Material, railm: Material) -> void:
	var dep := 1.15
	b(M.slab, bw, 0.16, dep, x, y, dep * 0.5, 180.0)
	b(plaster, bw, 0.55, 0.1, x, y + 0.36, dep - 0.05, 180.0)
	b(plaster, 0.1, 0.55, dep, x - bw * 0.5 + 0.05, y + 0.36, dep * 0.5, 180.0, false)
	b(plaster, 0.1, 0.55, dep, x + bw * 0.5 - 0.05, y + 0.36, dep * 0.5, 180.0, false)
	b(railm, bw, 0.05, 0.05, x, y + 1.05, dep - 0.05, 120.0, false)
	var n := int(bw / 0.6)
	for k in n + 1:
		b(railm, 0.03, 0.42, 0.03, x - bw * 0.5 + k * bw / maxf(n, 1), y + 0.84, dep - 0.05, 70.0, false)
	var r := rng.randf()
	if r < 0.3:
		cy(M.pot, 0.18, 0.35, x + bw * 0.35, y + 0.26, dep * 0.5, 8, 60.0)
		SP(M.plant, 0.3, P(x + bw * 0.35, y + 0.65, dep * 0.5), 60.0)
	elif r < 0.5:
		b(M.rail, bw * 0.8, 0.02, 0.02, x, y + 1.9, dep * 0.6, 50.0, false)
		b(M.laundry if rng.randf() < 0.5 else M.laundry2, 0.5, 0.6, 0.02, x - bw * 0.2, y + 1.6, dep * 0.6, 50.0, false)
		b(M.white_wall, 0.4, 0.5, 0.02, x + bw * 0.1, y + 1.65, dep * 0.6, 50.0, false)
	elif r < 0.65:
		_ac_unit(x - bw * 0.3, y + 0.5, dep * 0.5)

func _ac_unit(x: float, y: float, z := 0.3) -> void:
	b(M.ac, 0.8, 0.55, 0.3, x, y, z, 90.0)
	b(M.ac_grill, 0.4, 0.4, 0.02, x + 0.12, y, z + 0.16, 60.0, false)
	b(M.rail, 0.04, 0.04, 0.4, x - 0.3, y - 0.3, z - 0.05, 60.0, false)
	b(M.rail, 0.04, 0.04, 0.4, x + 0.3, y - 0.3, z - 0.05, 60.0, false)

## Solid low back-building filling a block courtyard (no hollow blocks).
func courtyard(inner: Rect2) -> void:
	if inner.size.x < 3.0 or inner.size.y < 3.0:
		return
	var floors := rng.randi_range(2, 3)
	var h := 4.4 + floors * 3.3 + 0.8
	var c := inner.get_center()
	C._bbox("bld", C.mats.building, Vector3(inner.size.x, h, inner.size.y), Vector3(c.x, G + h * 0.5, c.y), 0.0, 0.0, true)
	C._bld_rects.append(inner)
	frame(Vector3(c.x, 0, c.y), 0.0)
	for k in 2:
		cy(M.tank, 0.55, 1.1, rng.randf_range(-inner.size.x * 0.3, inner.size.x * 0.3), G + h + 0.55, rng.randf_range(-inner.size.y * 0.3, inner.size.y * 0.3), 10, 220.0)

# ========================================================== generic ======
## Modern building in current frame, footprint centred at (x, z), front +Z.
func office(x: float, z: float, w: float, d: float, floors: int, wall: Material, glass: Material, fh := 3.6, base := G, ribbon := true) -> float:
	var h := floors * fh
	solid(wall, w, h, d, x, base + h * 0.5, z)
	for k in floors:
		var y := base + k * fh + fh * 0.55
		if ribbon:
			b(glass, w - 0.8, fh * 0.55, 0.06, x, y, z + d * 0.5 + 0.02, 0.0, false)
			b(glass, w - 0.8, fh * 0.55, 0.06, x, y, z - d * 0.5 - 0.02, 0.0, false)
			b(glass, 0.06, fh * 0.55, d - 0.8, x - w * 0.5 - 0.02, y, z, 0.0, false)
			b(glass, 0.06, fh * 0.55, d - 0.8, x + w * 0.5 + 0.02, y, z, 0.0, false)
		else:
			var n := int(w / 3.0)
			for i in n:
				var wx := x - w * 0.5 + (i + 0.5) * w / n
				b(glass, 1.4, fh * 0.5, 0.06, wx, y, z + d * 0.5 + 0.02, 140.0, false)
				b(glass, 1.4, fh * 0.5, 0.06, wx, y, z - d * 0.5 - 0.02, 140.0, false)
		# slab edge lines
		b(M.slab, w + 0.1, 0.18, d + 0.1, x, base + (k + 1) * fh - 0.09, z, 200.0, false)
	# vertical mullions on the front
	var nm := int(w / 1.8)
	for i in nm + 1:
		b(M.alu, 0.08, h - 0.4, 0.1, x - w * 0.5 + 0.4 + i * (w - 0.8) / maxf(nm, 1), base + h * 0.5, z + d * 0.5 + 0.06, 110.0, false)
	# parapet + roof plant
	b(wall, w, 1.0, 0.3, x, base + h + 0.5, z + d * 0.5 - 0.15)
	b(wall, w, 1.0, 0.3, x, base + h + 0.5, z - d * 0.5 + 0.15)
	b(wall, 0.3, 1.0, d, x - w * 0.5 + 0.15, base + h + 0.5, z)
	b(wall, 0.3, 1.0, d, x + w * 0.5 - 0.15, base + h + 0.5, z)
	for k in int(w / 8.0) + 1:
		b(M.ac, 2.0, 1.4, 1.4, x - w * 0.35 + k * 6.0, base + h + 0.7, z - d * 0.2, 260.0)
	bld_rect(x - w * 0.5, z - d * 0.5, x + w * 0.5, z + d * 0.5)
	return h

func entrance(x: float, z: float, w: float, title: String, col: Color, base := G) -> void:
	b(M.alu, w + 1.0, 0.3, 3.0, x, base + 3.4, z + 1.5)
	cy(M.alu, 0.1, 3.3, x - w * 0.5, base + 1.65, z + 2.8, 8)
	cy(M.alu, 0.1, 3.3, x + w * 0.5, base + 1.65, z + 2.8, 8)
	b(M.glass_clear, w, 2.8, 0.06, x, base + 1.4, z + 0.05, 0.0, false)
	b(M.alu, 0.08, 2.8, 0.1, x, base + 1.4, z + 0.08, 80.0, false)
	b(M.marble, w + 2.0, 0.15, 3.4, x, base + 0.075, z + 1.7, 0.0, false)
	b(M.light, w * 0.6, 0.05, 0.6, x, base + 3.22, z + 1.5, 80.0, false)
	txt(title, x, base + 3.4, z + 3.02, 90, col, Color(0, 0, 0, 0.8), 140.0)

func fence(a: Vector3, bb: Vector3, gap_c := Vector3.INF, gap_w := 0.0, mat: Material = null) -> void:
	if mat == null:
		mat = M.rail_green
	var d := bb - a
	var L := d.length()
	var dir := d / L
	var yaw := atan2(dir.x, dir.z) + PI * 0.5
	var t := 0.0
	while t < L:
		var seg := minf(3.0, L - t)
		var m := a + dir * (t + seg * 0.5)
		if gap_w > 0.0 and Vector2(m.x - gap_c.x, m.z - gap_c.z).length() < gap_w * 0.5:
			t += seg
			continue
		B(M.plaster_a, Vector3(seg, 0.6, 0.3), Vector3(m.x, G + 0.3, m.z), yaw, 160.0)
		B(mat, Vector3(seg, 0.05, 0.05), Vector3(m.x, G + 2.0, m.z), yaw, 120.0, false)
		B(mat, Vector3(0.12, 1.4, 0.12), a + dir * t + Vector3(0, G + 1.3, 0), yaw, 120.0)
		for k in 6:
			B(mat, Vector3(0.025, 1.4, 0.025), a + dir * (t + seg * (k + 0.5) / 6.0) + Vector3(0, G + 1.3, 0), yaw, 60.0, false)
		C._col_box(Vector3(seg, 2.2, 0.3), Vector3(m.x, G + 1.1, m.z), yaw)
		t += seg

## Rectangle fence (current frame) with a gate in the front (+Z) side.
func compound(hx: float, hz: float, gate_x: float, gate_w: float, mat: Material = null) -> void:
	var p := [P(-hx, 0, -hz), P(hx, 0, -hz), P(hx, 0, hz), P(-hx, 0, hz)]
	fence(p[0], p[1], Vector3.INF, 0.0, mat)
	fence(p[1], p[2], Vector3.INF, 0.0, mat)
	fence(p[3], p[0], Vector3.INF, 0.0, mat)
	fence(p[2], p[3], P(gate_x, 0, hz), gate_w, mat)
	# gate pillars + sliding gate rolled back
	for s in [-1.0, 1.0]:
		b(M.plaster_b, 0.8, 2.8, 0.8, gate_x + s * (gate_w * 0.5 + 0.4), G + 1.4, hz)
		C._col_box(Vector3(0.8, 2.8, 0.8), P(gate_x + s * (gate_w * 0.5 + 0.4), G + 1.4, hz), _yaw)
		b(M.light, 0.3, 0.3, 0.3, gate_x + s * (gate_w * 0.5 + 0.4), G + 3.0, hz, 90.0, false)

func parking(x: float, z: float, n: int, along_x := true, bay := 2.6, depth := 5.0) -> void:
	b(M.asphalt, (n * bay if along_x else depth) + 0.4, 0.02, (depth if along_x else n * bay) + 0.4, x, G + 0.01, z, 0.0, false)
	for k in n + 1:
		var o := -n * bay * 0.5 + k * bay
		if along_x:
			b(M.line, 0.12, 0.012, depth, x + o, G + 0.025, z, 90.0, false)
		else:
			b(M.line, depth, 0.012, 0.12, x, G + 0.025, z + o, 90.0, false)

func tree(x: float, z: float, s := 1.0) -> void:
	C._tree(P(x, G, z), rng.randf() < 0.3, s, true)

func vehicle(kind: String, x: float, z: float, face := 0.0, base := G) -> void:
	var sy := _yaw
	var so := _o
	var sb := _basis
	frame(P(x, 0, z), _yaw + face)
	var body: Material = M.white_wall
	var L := 4.6
	var W := 1.8
	var H := 1.45
	match kind:
		"ambulance":
			L = 5.6; W = 2.1; H = 2.6
		"fire":
			body = M.red; L = 8.5; W = 2.5; H = 3.0
		"police":
			pass
		"bus":
			body = M.yellow; L = 9.0; W = 2.4; H = 2.9
	if kind != "fire":
		b(body, W, H - 0.45, L, 0, base + 0.45 + (H - 0.45) * 0.5, 0, 160.0)
		b(M.glass, W + 0.02, 0.55, 0.9, 0, base + H - 0.45, L * 0.5 - 0.6, 120.0, false)
		b(M.glass, W - 0.2, 0.6, 0.05, 0, base + H - 0.5, L * 0.5 + 0.01, 120.0, false)
		b(M.chrome, W, 0.25, 0.15, 0, base + 0.55, L * 0.5 + 0.05, 80.0, false)
		b(M.light, 0.3, 0.15, 0.03, -W * 0.35, base + 0.85, L * 0.5 + 0.02, 60.0, false)
		b(M.light, 0.3, 0.15, 0.03, W * 0.35, base + 0.85, L * 0.5 + 0.02, 60.0, false)
		b(M.light_red, 0.25, 0.2, 0.03, -W * 0.38, base + 0.9, -L * 0.5 - 0.02, 60.0, false)
		b(M.light_red, 0.25, 0.2, 0.03, W * 0.38, base + 0.9, -L * 0.5 - 0.02, 60.0, false)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			CY(M.rubber, 0.36, 0.28, P(sx * (W * 0.5 - 0.1), base + 0.36, sz * (L * 0.5 - 0.95)), 12, 120.0, _basis * Basis(Vector3.FORWARD, PI * 0.5))
	match kind:
		"ambulance":
			b(M.red, W + 0.02, 0.25, L - 1.4, 0, base + 1.3, -0.5, 100.0, false)
			b(M.cross, 0.7, 0.2, 0.04, 0, base + 1.9, -L * 0.5 - 0.01, 80.0, false)
			b(M.cross, 0.2, 0.7, 0.04, 0, base + 1.9, -L * 0.5 - 0.01, 80.0, false)
			b(M.light_blue, 1.2, 0.15, 0.25, 0, base + H + 0.08, L * 0.5 - 0.8, 120.0, false)
			txt("إسعاف", W * 0.5 + 0.03, base + 1.75, -0.5, 80, Color(0.8, 0.05, 0.05), Color(0, 0, 0, 0), 60.0, PI * 0.5)
		"police":
			b(M.navy, W + 0.02, 0.3, L - 0.6, 0, base + 0.85, 0, 100.0, false)
			b(M.light_blue, 0.6, 0.12, 0.25, -0.32, base + H + 0.06, 0, 120.0, false)
			b(M.light_red, 0.6, 0.12, 0.25, 0.32, base + H + 0.06, 0, 120.0, false)
			txt("شرطة POLICE", W * 0.5 + 0.03, base + 0.85, 0, 60, Color(1, 1, 1), Color(0, 0, 0, 0), 60.0, PI * 0.5)
		"fire":
			_fire_truck_detail(L, W, H, base)
		"bus":
			for k in 5:
				b(M.glass, W + 0.02, 0.8, 1.2, 0, base + 2.0, -L * 0.5 + 1.2 + k * 1.6, 100.0, false)
			txt("مدرسة", W * 0.5 + 0.03, base + 1.2, 0, 90, Color(0.1, 0.1, 0.1), Color(0, 0, 0, 0), 60.0, PI * 0.5)
	C._col_box(Vector3(W, H, L), P(0, base + H * 0.5, 0), _yaw)
	_o = so
	_yaw = sy
	_basis = sb

func flag(x: float, z: float) -> void:
	cy(M.alu, 0.07, 9.0, x, G + 4.5, z, 8, 200.0)
	b(M.red, 0.04, 0.5, 2.2, x, G + 8.3, z + 1.15, 200.0, false)
	b(M.white_wall, 0.04, 0.5, 2.2, x, G + 7.8, z + 1.15, 200.0, false)
	b(M.black, 0.04, 0.5, 2.2, x, G + 7.3, z + 1.15, 200.0, false)
	b(M.gold, 0.05, 0.25, 0.25, x, G + 7.8, z + 1.15, 80.0, false)

func lamp_post(x: float, z: float) -> void:
	cy(M.rail, 0.07, 5.0, x, G + 2.5, z, 8, 160.0)
	b(C.lamp_mat, 0.5, 0.15, 0.3, x, G + 5.0, z, 160.0, false)

# =========================================================== civic =======
func civic(kind: String, r: Rect2) -> void:
	var c := Vector3(r.get_center().x, 0, r.get_center().y)
	# fronts face the nearer avenue / centre: use the side towards city centre
	var to_c := -c
	var yaw := 0.0
	if absf(to_c.x) > absf(to_c.z):
		yaw = PI * 0.5 if to_c.x > 0 else -PI * 0.5
	else:
		yaw = 0.0 if to_c.z > 0 else PI
	frame(c, yaw)
	var hx := r.size.x * 0.5
	var hz := r.size.y * 0.5
	if absf(sin(yaw)) > 0.5:
		var t := hx
		hx = hz
		hz = t
	b(M.concrete, hx * 2.0, 0.02, hz * 2.0, 0, G + 0.005, 0, 0.0, false)
	match kind:
		"hospital": _hospital(hx, hz)
		"police": _police(hx, hz)
		"club": _club(hx, hz)
		"business": _business(hx, hz)
		"fire": _fire(hx, hz)
		"mosque_school": _mosque_school(hx, hz)

func _hospital(hx: float, hz: float) -> void:
	compound(hx - 0.5, hz - 0.5, 0.0, 9.0, M.rail)
	map_rect(-hx, -hz, hx, hz, Color(0.86, 0.84, 0.86))
	# v65: asphalt yard over the bright civic slab (same fix as police/fire)
	b(M.asphalt, hx * 2.0 - 2.0, 0.02, hz * 2.0 - 2.0, 0, G + 0.025, 0, 0.0, false)
	# main ward block (7 floors) + emergency wing
	office(0, -hz + 14.0, hx * 2.0 - 10.0, 16.0, 7, M.white_wall, M.glass_blue)
	entrance(0, -hz + 22.0, 8.0, "مستشفى أركب العام", Color(0.85, 0.05, 0.05))
	b(M.white_wall, 14.0, 2.4, 0.3, 0, G + 7 * 3.6 + 2.2, -hz + 22.1)
	txt("مستشفى القاهرة العام", 0, G + 7 * 3.6 + 2.2, -hz + 22.3, 90, Color(0.75, 0.05, 0.05), Color(0, 0, 0, 0), 300.0)
	# red crescent / cross sign on the roof edge
	b(M.cross, 2.4, 0.7, 0.2, hx - 10.0, G + 7 * 3.6 + 2.2, -hz + 22.2, 300.0, false)
	b(M.cross, 0.7, 2.4, 0.2, hx - 10.0, G + 7 * 3.6 + 2.2, -hz + 22.2, 300.0, false)
	# helipad
	var top := G + 7 * 3.6 + 1.0
	cy(M.dark_wall, 6.0, 0.1, 0, top + 0.05, -hz + 14.0, 32, 300.0)
	b(M.line, 0.6, 0.02, 4.0, -1.2, top + 0.11, -hz + 14.0, 300.0, false)
	b(M.line, 0.6, 0.02, 4.0, 1.2, top + 0.11, -hz + 14.0, 300.0, false)
	b(M.line, 2.4, 0.02, 0.6, 0, top + 0.11, -hz + 14.0, 300.0, false)
	# emergency wing on the right with ambulance canopy
	office(hx - 9.0, 6.0, 12.0, 14.0, 2, M.white_wall, M.glass_blue)
	b(M.red, 12.0, 0.6, 6.0, hx - 9.0, G + 4.2, 15.5)
	for s in [-1.0, 1.0]:
		cy(M.white_wall, 0.15, 4.0, hx - 9.0 + s * 5.5, G + 2.0, 18.0, 8)
	txt("الطوارئ  EMERGENCY", hx - 9.0, G + 4.2, 18.55, 100, Color(1, 1, 1), Color(0, 0, 0, 0), 160.0)
	vehicle("ambulance", hx - 11.0, 14.5, PI)
	vehicle("ambulance", hx - 7.0, 14.5, PI)
	# visitor parking + garden
	parking(-hx * 0.4, 8.0, 8)
	parking(-hx * 0.4, hz - 6.0, 8)
	for k in 6:
		tree(-hx + 3.0, -hz + 26.0 + k * 6.0)
	for k in 3:
		C._bench(P(-6.0 + k * 6.0, G, hz - 13.0), _yaw)
	# pharmacy kiosk at the gate
	solid(M.white_wall, 4.0, 3.0, 3.0, 9.0, G + 1.5, hz - 3.0)
	b(M.green_cross, 0.8, 0.25, 0.05, 9.0, G + 2.4, hz - 1.47, 120.0, false)
	b(M.green_cross, 0.25, 0.8, 0.05, 9.0, G + 2.4, hz - 1.47, 120.0, false)
	txt("صيدلية المستشفى 24 ساعة", 9.0, G + 1.6, hz - 1.45, 40, Color(0.05, 0.4, 0.15), Color(0, 0, 0, 0), 50.0)
	place("مستشفى القاهرة العام", "Cairo General Hospital", P(0, 0, hz), "hospital")
	map_labels.append({"pos": P(hx - 9.0, 0, 6.0), "ar": "طوارئ", "en": "ER"})
	C.landmarks.hospital(_o, _yaw, hx, hz)

func _police(hx: float, hz: float) -> void:
	map_rect(-hx, -hz, hx, hz, Color(0.7, 0.74, 0.86))
	# v65: the v48 Sketchfab GLB (a small blue shed lost in an empty block)
	# is retired -- back to the full code-built station below (4-floor office,
	# portico, helipad, gate, guard booth, barriers, parked police cars).
	compound(hx - 0.5, hz - 0.5, 0.0, 8.0, M.rail)
	# v65: asphalt yard over the bright civic slab + walkway gate -> portal
	b(M.asphalt, hx * 2.0 - 2.0, 0.02, hz * 2.0 - 2.0, 0, G + 0.025, 0, 0.0, false)
	b(M.concrete_dark, 5.0, 0.02, hz * 2.0 - 25.0, 0, G + 0.035, 10.5, 0.0, false)
	# v65: the building itself is landmarks.police_station (blue/blue Egyptian
	# station from Seif's reference photos); this yard keeps the dressing.
	flag(-8.0, hz - 6.0)
	flag(8.0, hz - 6.0)
	# guard booth + barrier
	solid(M.white_wall, 2.2, 2.6, 2.2, 6.5, G + 1.3, hz - 2.0)
	b(M.blue, 2.4, 0.3, 2.4, 6.5, G + 2.75, hz - 2.0)
	b(M.glass, 2.22, 1.0, 1.6, 6.5, G + 1.8, hz - 2.0, 60.0, false)
	b(M.red, 6.0, 0.12, 0.12, 0.5, G + 1.0, hz - 1.0, 80.0, false)
	for k in 6:
		b(M.white_wall, 0.5, 0.125, 0.13, -2.0 + k * 1.0, G + 1.0, hz - 1.0, 80.0, false)
	for k in 4:
		vehicle("police", -hx + 6.0 + k * 3.2, 4.0, 0.0 if k % 2 == 0 else PI)
	vehicle("bus", hx - 8.0, 6.0, 0.0)
	parking(-hx + 10.5, 4.0, 5)
	# concrete jersey barriers in front
	for k in 6:
		b(M.concrete, 2.0, 0.9, 0.6, -12.0 + k * 2.2 + (5.0 if k >= 3 else -5.0), G + 0.45, hz - 9.0, 120.0)
	place("قسم شرطة وسط البلد", "Downtown Police Station", P(0, 0, hz), "police")
	C.landmarks.police_station(_o, _yaw, hx, hz)

func _club(hx: float, hz: float) -> void:
	compound(hx - 0.5, hz - 0.5, 8.0, 7.0, M.rail_green)
	map_rect(-hx, -hz, hx, hz, Color(0.28, 0.5, 0.26))
	# football pitch (5-a-side / 7-a-side size) with stands
	var px := 8.0
	var pw := hx * 2.0 - 30.0
	var pl := hz * 2.0 - 30.0
	b(M.track, pw + 4.0, 0.03, pl + 4.0, px, G + 0.015, -2.0, 0.0, false)
	b(M.pitch, pw, 0.04, pl, px, G + 0.03, -2.0, 0.0, false)
	map_rect(px - pw * 0.5, -2.0 - pl * 0.5, px + pw * 0.5, -2.0 + pl * 0.5, Color(0.2, 0.62, 0.22))
	for e in [[0.0, -pl * 0.5, pw, 0.12], [0.0, pl * 0.5, pw, 0.12], [-pw * 0.5, 0.0, 0.12, pl], [pw * 0.5, 0.0, 0.12, pl], [0.0, 0.0, pw, 0.12]]:
		b(M.line, e[2], 0.012, e[3], px + e[0], G + 0.055, -2.0 + e[1], 120.0, false)
	cy(M.line, 4.0, 0.011, px, G + 0.052, -2.0, 32, 120.0)
	cy(M.pitch, 3.85, 0.012, px, G + 0.054, -2.0, 32, 120.0)
	for s in [-1.0, 1.0]:
		var gz: float = -2.0 + s * (pl * 0.5)
		b(M.line, 10.0, 0.012, 0.12, px, G + 0.055, gz - s * 6.0, 120.0, false)
		b(M.line, 0.12, 0.012, 6.0, px - 5.0, G + 0.055, gz - s * 3.0, 120.0, false)
		b(M.line, 0.12, 0.012, 6.0, px + 5.0, G + 0.055, gz - s * 3.0, 120.0, false)
		# goal
		cy(M.white_wall, 0.06, 2.2, px - 2.5, G + 1.1, gz, 8, 140.0)
		cy(M.white_wall, 0.06, 2.2, px + 2.5, G + 1.1, gz, 8, 140.0)
		b(M.white_wall, 5.1, 0.1, 0.1, px, G + 2.2, gz, 140.0)
		b(M.glass_clear, 5.0, 2.2, 1.2, px, G + 1.1, gz + s * 0.6, 60.0, false)
	# floodlight masts
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			cy(M.alu, 0.18, 16.0, px + sx * (pw * 0.5 + 3.0), G + 8.0, -2.0 + sz * (pl * 0.5 + 1.0), 8, 300.0)
			b(M.light, 2.2, 1.2, 0.3, px + sx * (pw * 0.5 + 3.0), G + 16.2, -2.0 + sz * (pl * 0.5 + 1.0), 300.0, false)
	# stand on one side
	for k in 5:
		b(M.concrete, 2.0, 0.5 + k * 0.5, pl * 0.7, px + pw * 0.5 + 4.5 + k * 1.0, G + (0.5 + k * 0.5) * 0.5, -2.0, 160.0)
		for s in int(pl * 0.7 / 0.6):
			b(M.goods[(k + s) % 3], 0.45, 0.4, 0.45, px + pw * 0.5 + 4.2 + k * 1.0, G + 0.7 + k * 0.5, -2.0 - pl * 0.35 + 0.3 + s * 0.6, 50.0, false)
	# clubhouse with gym + pool on the left
	office(-hx + 9.0, -hz + 9.0, 14.0, 14.0, 3, M.plaster_b, M.glass)
	entrance(-hx + 9.0, -hz + 16.0, 5.0, "نادي أركب الرياضي", Color(0.05, 0.4, 0.15))
	b(M.green, 10.0, 1.4, 0.3, -hx + 9.0, G + 12.0, -hz + 16.1)
	txt("ASFALT SPORTING CLUB", -hx + 9.0, G + 12.0, -hz + 16.3, 70, Color(1, 1, 1), Color(0, 0, 0, 0), 300.0)
	# swimming pool
	var pzc := hz - 12.0
	b(M.marble, 16.0, 0.2, 10.0, -hx + 10.0, G + 0.1, pzc, 0.0, false)
	b(M.pool_tile, 13.0, 0.05, 7.0, -hx + 10.0, G + 0.17, pzc, 0.0, false)
	b(M.water, 13.0, 0.05, 7.0, -hx + 10.0, G + 0.21, pzc, 0.0, false)
	map_rect(-hx + 3.5, pzc - 3.5, -hx + 16.5, pzc + 3.5, Color(0.2, 0.6, 0.85))
	for k in 5:
		b(M.line, 13.0, 0.03, 0.06, -hx + 10.0, G + 0.24, pzc - 3.5 + (k + 1) * 7.0 / 6.0, 60.0, false)
	for k in 4:
		b(M.white_wall, 0.7, 0.3, 1.8, -hx + 4.0 + k * 2.2, G + 0.35, pzc + 5.5, 60.0)
	# two tennis courts
	for k in 2:
		var tz := -hz + 24.0 + k * 12.0
		b(M.court_out, 13.0, 0.03, 11.0, -hx + 10.0, G + 0.015, tz, 0.0, false)
		b(M.court, 11.0, 0.04, 6.0, -hx + 10.0, G + 0.03, tz, 0.0, false)
		b(M.line, 11.0, 0.01, 0.06, -hx + 10.0, G + 0.055, tz - 3.0, 90.0, false)
		b(M.line, 11.0, 0.01, 0.06, -hx + 10.0, G + 0.055, tz + 3.0, 90.0, false)
		b(M.line, 0.06, 0.01, 6.0, -hx + 10.0, G + 0.055, tz, 90.0, false)
		b(M.black, 0.04, 0.9, 6.4, -hx + 10.0, G + 0.5, tz, 90.0, false)
	place("نادي الأسفلت الرياضي", "Asfalt Sporting Club", P(8.0, 0, hz), "club")
	map_labels.append({"pos": P(px, 0, -2.0), "ar": "ملعب كورة", "en": "Football pitch"})
	map_labels.append({"pos": P(-hx + 10.0, 0, pzc), "ar": "حمام سباحة", "en": "Pool"})

func _business(hx: float, hz: float) -> void:
	map_rect(-hx, -hz, hx, hz, Color(0.62, 0.66, 0.72))
	var names := [["برج النيل للاتصالات", "NILE TELECOM", M.glass_blue, 14], ["بنك القاهرة — الإدارة العامة", "BANQUE DU CAIRE", M.glass, 10], ["الأسفلت تك  ASFALT TECH", "ASFALT TECH", M.glass_blue, 7]]
	var xs := [-hx + 11.0, 2.0, hx - 11.0]
	for k in 3:
		var n: Array = names[k]
		var h := office(xs[k], -hz + 14.0 + (k % 2) * 6.0, 18.0, 18.0, int(n[3]), M.dark_wall, n[2], 3.8)
		entrance(xs[k], -hz + 23.0 + (k % 2) * 6.0, 6.0, String(n[0]), Color(1, 1, 1))
		b(M.dark_wall, 12.0, 2.0, 0.3, xs[k], G + h + 2.2, -hz + 23.0 + (k % 2) * 6.0)
		txt(String(n[1]), xs[k], G + h + 2.2, -hz + 23.2 + (k % 2) * 6.0, 120, Color(0.95, 0.85, 0.5), Color(0, 0, 0, 0), 400.0)
		place(String(n[0]), String(n[1]), P(xs[k], 0, hz), "company")
	# plaza with fountain + parking
	cy(M.marble, 3.5, 0.6, 0, G + 0.3, hz - 12.0, 24, 160.0)
	cy(M.water, 3.1, 0.62, 0, G + 0.32, hz - 12.0, 24, 160.0)
	cy(M.marble, 0.4, 2.0, 0, G + 1.0, hz - 12.0, 12, 160.0)
	parking(-hx * 0.55, hz - 6.0, 9)
	parking(hx * 0.55, hz - 6.0, 9)
	for k in 7:
		tree(-hx + 4.0 + k * (hx * 2.0 - 8.0) / 6.0, hz - 2.5)
	# ATM wall
	solid(M.dark_wall, 3.0, 2.6, 0.8, 10.0, G + 1.3, hz - 15.0)
	b(M.screen, 0.5, 0.4, 0.02, 9.3, G + 1.4, hz - 14.59, 40.0, false)
	b(M.screen, 0.5, 0.4, 0.02, 10.7, G + 1.4, hz - 14.59, 40.0, false)
	txt("ATM  صراف آلي", 10.0, G + 2.2, hz - 14.58, 40, Color(1, 0.85, 0.4), Color(0, 0, 0, 0), 50.0)

func _fire(hx: float, hz: float) -> void:
	map_rect(-hx, -hz, hx, hz, Color(0.8, 0.55, 0.5))
	compound(hx - 0.5, hz - 0.5, 0.0, 22.0, M.red)
	# v65: asphalt apron over the bright civic slab
	b(M.asphalt, hx * 2.0 - 2.0, 0.02, hz * 2.0 - 2.0, 0, G + 0.025, 0, 0.0, false)
	# v18: full civil-defence complex as one kit landmark (landmarks_v18.gd)
	C.v18.fire_station(P(0, 0, 0), _yaw, hx, hz)
	bld_rect(-17.2, -10.2, 17.2, 6.2)
	bld_rect(-hx + 3.4, -hz + 3.4, -hx + 8.6, -hz + 8.6)
	for k in 3:
		vehicle("fire", -12.0 + k * 8.0, 13.0, 0.0)
	vehicle("ambulance", hx - 6.0, 12.0, PI)
	for k in 4:
		cy(M.red, 0.15, 0.8, -12.0 + k * 8.0, G + 0.4, hz - 2.0, 10, 70.0)
	# v65 detail pass: fill the empty right half — water tank, hose reels, cones
	cy(M.red, 1.3, 2.4, hx - 12.0, G + 1.2, -hz + 12.0, 14, 70.0)
	b(M.rail, 0.25, 0.25, 2.8, hx - 12.0, G + 2.5, -hz + 12.0, 60.0, false)
	for k in 3:
		b(M.red, 0.9, 0.9, 0.35, hx - 8.0, G + 0.8 + k * 0.9, -hz + 6.0, 60.0, false)
	for k in 4:
		solid(M.orange, 0.35, 0.6, 0.35, hx - 16.0 + k * 2.2, G + 0.3, 2.0 + k * 1.1)
	place("الدفاع المدني — المطافي", "Civil Defence Fire Station", P(0, 0, hz), "fire")

func _mosque_school(hx: float, hz: float) -> void:
	map_rect(-hx, -hz, hx, hz, Color(0.82, 0.78, 0.66))
	# mosque on the left half — v17 kit landmark (one merged mesh)
	var mx := -hx * 0.5
	var mw := hx - 3.0
	var md := hz * 2.0 - 4.0
	C.landmarks.grand_mosque(P(mx, 0, 0), _yaw, mw, md)
	bld_rect(mx - mw * 0.5, -md * 0.5, mx + mw * 0.5, md * 0.5)
	place("مسجد النور الكبير", "Al-Nour Grand Mosque", P(mx, 0, hz), "mosque")
	# school on the right half
	var sx := hx * 0.5
	compound_part(sx, hx, hz)
	office(sx, -hz + 11.0, hx - 6.0, 12.0, 3, M.plaster_b, M.glass, 3.6, G, false)
	b(M.yellow, hx - 5.8, 0.5, 12.2, sx, G + 3.6 * 3 - 0.3, -hz + 11.0, 0.0, false)
	entrance(sx, -hz + 17.0, 5.0, "مدرسة أركب الرسمية للغات", Color(0.1, 0.25, 0.6))
	b(M.court_out, hx - 8.0, 0.03, hz - 6.0, sx, G + 0.015, 6.0, 0.0, false)
	for s in [-1.0, 1.0]:
		cy(M.alu, 0.08, 3.0, sx + s * (hx - 8.0) * 0.4, G + 1.5, 6.0, 8, 120.0)
		b(M.white_wall, 1.8, 1.0, 0.05, sx + s * (hx - 8.0) * 0.4, G + 3.0, 6.0, 120.0, false)
	vehicle("bus", sx + 6.0, hz - 6.0, PI * 0.5)
	flag(sx - 6.0, hz - 6.0)
	place("مدرسة الأسفلت الرسمية للغات", "Asfalt Language School", P(sx, 0, hz), "school")
	map_labels.append({"pos": P(sx, 0, 6.0), "ar": "حوش المدرسة", "en": "Schoolyard"})

func compound_part(sx: float, hx: float, hz: float) -> void:
	var a := P(0.5, 0, -hz + 0.5)
	var bb := P(hx - 0.5, 0, -hz + 0.5)
	var c := P(hx - 0.5, 0, hz - 0.5)
	var d := P(0.5, 0, hz - 0.5)
	fence(a, bb)
	fence(bb, c)
	fence(c, d, P(sx, 0, hz - 0.5), 7.0)

# ===================================================== service station ===
## Rebuilds the ARKAB station block with real detail. Zones / lights stay in
## city.gd (_build_gas_station) so gameplay is unchanged.
func gas_station() -> void:
	var c := Vector3(-30.0, 0.0, -30.0)
	place("محطة ع الأسفلت — وسط البلد", "3a El Asfalt Station — Downtown", c, "fuel")
	C.v18.fuel_canopy(c)   # v18 kit canopy + 4 islands x 2 dual dispensers
	_market(Vector3(-32.0, 0, -54.0))
	_workshop(Vector3(-70.0, 0, -32.0))
	_carwash(Vector3(-64.0, 0, -57.0))
	_tyre_air(Vector3(-14.5, 0, -46.0))
	C.v18.price_pylon(Vector3(-11.5, 0, -11.5), PI * 0.25)
	# ARKAB Petroleum head office closing the block to the north
	frame(Vector3(-50.0, 0, -76.0), 0.0)
	office(0, 0, 62.0, 14.0, 6, M.white_wall, M.glass_blue, 3.6, 0.0)
	entrance(0, 7.0, 6.0, "شركة أركب للبترول — الإدارة العامة", Color(0.95, 0.65, 0.1), 0.0)
	b(M.brand, 30.0, 2.2, 0.3, 0, 6 * 3.6 + 2.0, 7.15)
	txt("ASFALT PETROLEUM", 0, 6 * 3.6 + 2.0, 7.35, 200, Color(0.08, 0.08, 0.1), Color(0, 0, 0, 0), 400.0)
	place("شركة الأسفلت للبترول", "Asfalt Petroleum HQ", Vector3(-50, 0, -68), "company")
	# ground arrows + lane paint across the forecourt
	frame(c, 0.0)
	for x in [-13.5, 13.5]:
		for z in [-4.0, 4.0]:
			b(M.line, 0.25, 0.012, 2.5, x, 0.03, z, 90.0, false)
			b(M.line, 1.0, 0.012, 0.25, x, 0.03, z + 1.25, 90.0, false)
	var slow := txt("ادخل ببطء — 10 كم", 0, 0.03, 10.0, 160, Color(1, 1, 1, 0.9), Color(0, 0, 0, 0), 60.0)
	slow.rotation = Vector3(-PI * 0.5, 0, 0)

func _canopy(c: Vector3) -> void:
	frame(c, 0.0)
	b(C.mats.canopy, 26.0, 0.9, 16.0, 0, 5.6, 0)
	C._col_box(Vector3(26, 0.9, 16), c + Vector3(0, 5.6, 0))
	b(M.brand, 26.3, 0.5, 16.3, 0, 5.3, 0, 0.0, false)
	b(M.white_wall, 26.35, 0.12, 16.35, 0, 5.62, 0, 0.0, false)
	txt("ع الأسفلت", 0, 5.65, 8.2, 220, Color(0.08, 0.08, 0.1), Color(0, 0, 0, 0), 220.0)
	txt("ع الأسفلت", 13.2, 5.65, 0, 220, Color(0.08, 0.08, 0.1), Color(0, 0, 0, 0), 220.0, PI * 0.5)
	txt("ع الأسفلت", 0, 5.65, -8.2, 220, Color(0.08, 0.08, 0.1), Color(0, 0, 0, 0), 220.0, PI)
	# recessed light panels under the canopy
	for x in [-10.5, -5.5, -0.5, 4.5, 9.5]:
		for z in [-5.0, 0.0, 5.0]:
			b(M.light, 1.6, 0.04, 1.0, x + 0.5, 5.13, z, 120.0, false)
	for x in [-9.0, 0.0, 9.0]:
		# clad square columns with brand stripe
		for z in [-4.5, 4.5]:
			solid(M.white_wall, 0.6, 5.2, 0.6, x, 2.6, z)
			b(M.brand, 0.62, 0.4, 0.62, x, 4.6, z, 120.0, false)
			cy(M.red, 0.12, 0.5, x + 0.38, 1.0, z, 10, 50.0)       # extinguisher
		# island with yellow/black nose bumpers
		solid(M.concrete, 1.4, 0.2, 7.0, x, 0.1, 0)
		for s in [-1.0, 1.0]:
			b(M.yellow, 1.42, 0.22, 0.4, x, 0.11, s * 3.3, 90.0, false)
			cy(M.yellow, 0.1, 1.0, x, 0.7, s * 3.6, 10, 90.0)
			C._col_cyl(0.12, 1.0, c + Vector3(x, 0.5, s * 3.6))
			for k in 4:
				b(M.black, 0.21, 0.1, 0.21, x, 0.45 + k * 0.22, s * 3.6, 50.0, false)
		for z in [-1.4, 1.4]:
			_pump(x, z)
		# bin + squeegee bucket
		cy(M.green, 0.22, 0.7, x, 0.55, 0, 10, 60.0)
		cy(M.blue, 0.18, 0.35, x + 0.4, 0.38, 0.3, 10, 50.0)
	# no smoking / switch off engine signs
	for p in [Vector3(-13.0, 0, 7.5), Vector3(13.0, 0, -7.5)]:
		cy(M.rail, 0.04, 2.4, p.x, 1.2, p.z, 6, 80.0)
		b(M.white_wall, 0.7, 0.9, 0.04, p.x, 2.3, p.z, 80.0, false)
		b(M.red, 0.5, 0.06, 0.05, p.x, 2.45, p.z, 60.0, false)
		txt("ممنوع التدخين\nأطفئ المحرك", p.x, 2.15, p.z + 0.03, 34, Color(0.6, 0.0, 0.0), Color(0, 0, 0, 0), 30.0)

func _pump(x: float, z: float) -> void:
	solid(M.white_wall, 0.9, 2.0, 0.6, x, 1.2, z)
	b(M.brand, 0.92, 0.35, 0.62, x, 2.05, z, 0.0, false)
	for s in [-1.0, 1.0]:
		var fx: float = x + s * 0.46
		b(M.black, 0.02, 0.4, 0.5, fx, 1.6, z, 60.0, false)
		b(M.screen, 0.02, 0.3, 0.42, fx + s * 0.005, 1.6, z, 50.0, false)
		b(M.dark_wall, 0.02, 0.25, 0.3, fx, 1.15, z, 50.0, false)
		for k in 3:
			b([M.green, M.red, M.black][k], 0.08, 0.28, 0.12, fx + s * 0.05, 0.8, z - 0.18 + k * 0.18, 50.0, false)
			cy(M.rubber, 0.025, 0.9, fx + s * 0.1, 0.45, z - 0.18 + k * 0.18, 6, 40.0)
		var l := txt("٩٢   ٩٥   سولار", fx + s * 0.02, 0.6, z, 22, Color(0.1, 0.1, 0.1), Color(0, 0, 0, 0), 25.0, s * PI * 0.5)
		l.position = P(fx + s * 0.02, 1.0, z)
		var d := txt("00.00 L", fx + s * 0.02, 1.6, z, 30, Color(0.1, 1, 0.6), Color(0, 0, 0, 0), 25.0, s * PI * 0.5)
		d.position = P(fx + s * 0.015, 1.62, z)

func _market(s: Vector3) -> void:
	frame(s, 0.0)
	var w := 22.0
	var d := 10.0
	var h := 4.6
	# walls + roof (solid all round, interior visible through the glass)
	solid(M.white_wall, w, h, 0.3, 0, h * 0.5, -d * 0.5 + 0.15)
	solid(M.white_wall, 0.3, h, d, -w * 0.5 + 0.15, h * 0.5, 0)
	solid(M.white_wall, 0.3, h, d, w * 0.5 - 0.15, h * 0.5, 0)
	b(M.slab, w + 0.4, 0.35, d + 0.4, 0, h + 0.17, 0)
	b(M.tile, w - 0.6, 0.04, d - 0.6, 0, 0.03, 0, 0.0, false)
	b(M.light, w - 2.0, 0.04, 0.4, 0, h - 0.05, -2.0, 60.0, false)
	b(M.light, w - 2.0, 0.04, 0.4, 0, h - 0.05, 2.0, 60.0, false)
	# glass front with mullions, sliding door in the middle
	b(M.dark_wall, w, 0.4, 0.3, 0, 0.2, d * 0.5 - 0.15)
	C._col_box(Vector3(w, 3.6, 0.3), s + Vector3(0, 1.8, d * 0.5 - 0.15))
	b(M.glass_clear, w - 0.4, 3.2, 0.05, 0, 2.0, d * 0.5 - 0.1, 0.0, false)
	for k in 9:
		b(M.alu, 0.08, 3.2, 0.12, -w * 0.5 + 0.3 + k * (w - 0.6) / 8.0, 2.0, d * 0.5 - 0.1, 90.0, false)
	b(M.alu, w, 0.15, 0.15, 0, 3.6, d * 0.5 - 0.1, 90.0, false)
	b(M.brand, w + 0.2, 1.0, 0.4, 0, h - 0.5, d * 0.5)
	txt("ماركت ع الأسفلت 24 ساعة", 0, h - 0.5, d * 0.5 + 0.22, 90, Color(0.1, 0.1, 0.12), Color(0, 0, 0, 0), 160.0)
	# interior: aisles of shelves with goods
	for a in 4:
		var ax := -7.5 + a * 4.0
		b(M.alu, 0.9, 1.7, 5.0, ax, 0.85, -0.8, 60.0, false)
		for lvl in 4:
			for side in [-1.0, 1.0]:
				b(M.goods[(a + lvl) % 6], 0.15, 0.25, 4.8, ax + side * 0.42, 0.35 + lvl * 0.4, -0.8, 45.0, false)
	# fridges along the back wall
	for k in 7:
		b(M.dark_wall, 1.4, 2.2, 0.7, -9.0 + k * 1.5, 1.1, -d * 0.5 + 0.7, 60.0, false)
		b(M.fridge, 1.2, 1.9, 0.02, -9.0 + k * 1.5, 1.15, -d * 0.5 + 1.06, 60.0, false)
		for lvl in 4:
			b(M.goods[(k + lvl) % 6], 1.1, 0.25, 0.3, -9.0 + k * 1.5, 0.45 + lvl * 0.45, -d * 0.5 + 0.8, 40.0, false)
	# cashier counter, register, coffee corner
	b(M.wood, 4.0, 1.05, 0.8, 7.0, 0.52, 2.6, 60.0, false)
	b(M.dark_wall, 0.4, 0.3, 0.3, 6.0, 1.2, 2.6, 50.0, false)
	b(M.screen, 0.35, 0.25, 0.02, 6.0, 1.3, 2.76, 40.0, false)
	b(M.goods[1], 3.0, 1.6, 0.3, 7.5, 0.8, 1.6, 50.0, false)       # cigarettes / snacks rack
	b(M.dark_wall, 1.2, 1.0, 0.6, 9.5, 1.55, -0.5, 50.0, false)    # coffee machine
	txt("قهوة  COFFEE", 9.5, 2.3, -0.19, 34, Color(1, 0.85, 0.5), Color(0, 0, 0, 0), 30.0)
	# exterior: ATM, ice chest, gas cylinders cage, newspaper stand
	b(M.dark_wall, 1.0, 2.0, 0.4, -w * 0.5 - 0.2, 1.0, 3.0, 60.0)
	b(M.screen, 0.02, 0.3, 0.35, -w * 0.5 - 0.71, 1.4, 3.0, 40.0, false)
	txt("ATM", -w * 0.5 - 0.72, 1.9, 3.0, 40, Color(1, 0.85, 0.3), Color(0, 0, 0, 0), 40.0, -PI * 0.5)
	b(M.white_wall, 1.6, 1.0, 0.8, -6.0, 0.5, d * 0.5 + 0.8, 60.0)
	b(M.light_blue, 1.4, 0.3, 0.02, -6.0, 0.7, d * 0.5 + 1.21, 40.0, false)
	txt("ثلج  ICE", -6.0, 0.7, d * 0.5 + 1.23, 34, Color(1, 1, 1), Color(0, 0, 0, 0), 30.0)
	b(M.rail, 2.0, 1.6, 1.0, w * 0.5 + 1.2, 0.8, 2.5, 60.0)
	for k in 6:
		cy(M.blue, 0.16, 0.6, w * 0.5 + 0.6 + (k % 3) * 0.55, 0.3 + (k / 3) * 0.65, 2.3 + (k % 2) * 0.3, 10, 50.0)
	txt("أنابيب بوتاجاز", w * 0.5 + 1.2, 1.85, 3.02, 34, Color(1, 1, 1), Color(0, 0, 0, 0), 30.0)
	for k in 3:
		cy(M.green, 0.25, 0.9, 3.0 + k * 1.2, 0.45, d * 0.5 + 0.6, 10, 60.0)
	C._bld_rects.append(Rect2(s.x - 11, s.z - 5, 22, 10))
	place("ماركت ع الأسفلت 24 ساعة", "Asfalt Market 24/7", s + Vector3(0, 0, 6), "shop")

func _workshop(g: Vector3) -> void:
	# front faces +X (towards the forecourt)
	frame(g, PI * 0.5)
	var w := 22.0   # along local x (world z)
	var d := 16.0   # along local z (world x)
	var h := 6.5
	solid(M.grey_wall, w, h, 0.4, 0, h * 0.5, -d * 0.5 + 0.2)
	solid(M.grey_wall, 0.4, h, d, -w * 0.5 + 0.2, h * 0.5, 0)
	solid(M.grey_wall, 0.4, h, d, w * 0.5 - 0.2, h * 0.5, 0)
	solid(M.grey_wall, 1.2, h, 0.6, 0, h * 0.5, d * 0.5 - 0.3)   # middle pier
	b(M.slab, w + 0.4, 0.4, d + 0.4, 0, h + 0.2, 0)
	C._col_box(Vector3(w, 0.4, d), P(0, h + 0.2, 0), _yaw)
	b(M.grey_wall, w, 1.4, 0.4, 0, h - 0.7, d * 0.5 - 0.2)        # lintel
	b(M.epoxy, w - 0.8, 0.03, d - 0.8, 0, 0.02, 0, 0.0, false)
	b(M.dark_wall, 0.12, 0.012, d - 1.0, -5.0, 0.04, 0, 60.0, false)
	b(M.dark_wall, 0.12, 0.012, d - 1.0, 5.0, 0.04, 0, 60.0, false)
	# rolled-up shutters
	for x in [-5.5, 5.5]:
		cy(M.alu, 0.35, 8.6, x, h - 1.6, d * 0.5 - 0.5, 12, 80.0)
		b(M.light, 3.0, 0.05, 0.3, x, h - 1.45, 0, 60.0, false)
	# brand fascia
	b(M.brand, w + 0.3, 1.4, 0.3, 0, h + 0.5, d * 0.5 + 0.05)
	txt("مركز أركب لخدمة السيارات", 0, h + 0.75, d * 0.5 + 0.22, 110, Color(0.08, 0.08, 0.1), Color(0, 0, 0, 0), 200.0)
	txt("ميكانيكا • كهرباء • عفشة • تغيير زيت • كاوتش", 0, h + 0.2, d * 0.5 + 0.22, 60, Color(0.08, 0.08, 0.1), Color(0, 0, 0, 0), 120.0)
	# bay 1: two-post lift with a car up on it
	var lx := -5.5
	for s in [-1.0, 1.0]:
		b(M.red, 0.4, 4.2, 0.4, lx + s * 1.9, 2.1, -1.0, 80.0)
		b(M.yellow, 0.15, 0.1, 2.0, lx + s * 1.2, 1.55, -1.0, 60.0, false)
	b(M.red, 4.2, 0.3, 0.4, lx, 4.25, -1.0, 80.0)
	C._parked_car("corolla", P(lx, 1.6, -1.0), _yaw + PI)
	b(M.black, 0.9, 0.6, 0.9, lx, 0.3, 2.5, 50.0, false)            # oil drain
	# bay 2: car with bonnet open over a pit
	C._parked_car("fusion", P(5.5, 0.0, 0.0), _yaw)
	b(M.yellow, 0.3, 0.02, 4.8, 5.5 - 1.5, 0.04, 0.0, 50.0, false)
	b(M.yellow, 0.3, 0.02, 4.8, 5.5 + 1.5, 0.04, 0.0, 50.0, false)
	# back wall: tool cabinets, pegboard, workbench, tyres, drums, compressor
	for k in 5:
		b(M.red, 1.2, 1.1, 0.6, -9.0 + k * 1.3, 0.55, -d * 0.5 + 0.8, 60.0)
		for dr in 5:
			b(M.alu, 1.0, 0.02, 0.02, -9.0 + k * 1.3, 0.2 + dr * 0.18, -d * 0.5 + 1.11, 30.0, false)
	b(M.wood, 6.0, 1.6, 0.05, 4.0, 2.4, -d * 0.5 + 0.45, 60.0, false)
	for k in 14:
		b(M.dark_wall, 0.05, 0.3, 0.05, 1.2 + k * 0.4, 2.4 + (k % 3 - 1) * 0.4, -d * 0.5 + 0.5, 30.0, false)
	b(M.wood, 4.0, 0.9, 0.8, 4.0, 0.45, -d * 0.5 + 0.9, 60.0)
	for k in 8:
		cy(M.rubber, 0.33, 0.22, w * 0.5 - 1.0, 0.11 + k * 0.23, -d * 0.5 + 1.5, 16, 60.0)
		cy(M.rubber, 0.33, 0.22, w * 0.5 - 1.8, 0.11 + (k % 5) * 0.23, -d * 0.5 + 1.5, 16, 60.0)
	for k in 3:
		cy([M.blue, M.red, M.green][k], 0.3, 0.9, -w * 0.5 + 1.0, 0.45, -2.0 + k * 0.7, 12, 60.0)
	b(M.red, 0.6, 0.9, 1.2, -w * 0.5 + 0.9, 0.45, 3.0, 60.0)        # compressor
	cy(M.red, 0.3, 1.0, -w * 0.5 + 0.9, 1.0, 3.0, 12, 60.0)
	# reception office window on the side
	b(M.glass, 3.0, 1.4, 0.05, w * 0.5 - 2.5, 1.6, d * 0.5 + 0.02, 80.0, false)
	txt("الاستقبال", w * 0.5 - 2.5, 2.6, d * 0.5 + 0.05, 50, Color(1, 1, 1), Color(0, 0, 0, 0), 50.0)
	C._bld_rects.append(Rect2(g.x - 8, g.z - 11, 16, 22))
	place("مركز ع الأسفلت لخدمة السيارات (ميكانيكي)", "Asfalt Car Service (Mechanic)", g + Vector3(12, 0, 0), "garage")

func _carwash(cw: Vector3) -> void:
	# tunnel along world X, open at both ends
	frame(cw, PI * 0.5)
	var L := 14.0
	var W := 6.0
	var H := 4.4
	for s in [-1.0, 1.0]:
		solid(M.white_wall, 0.3, H, L, s * (W * 0.5), H * 0.5, 0)
		for k in 6:
			b(M.glass_blue, 0.05, 1.6, 1.8, s * (W * 0.5 + 0.16), 2.6, -L * 0.5 + 1.3 + k * 2.3, 80.0, false)
	b(M.blue, W + 0.6, 0.6, L + 0.4, 0, H + 0.3, 0)
	b(M.blue, W + 0.8, 1.0, 0.3, 0, H - 0.2, L * 0.5)
	txt("مغسلة أركب — غسيل أوتوماتيك", 0, H - 0.2, L * 0.5 + 0.17, 70, Color(1, 1, 1), Color(0, 0, 0, 0), 160.0)
	txt("مغسلة أركب — غسيل أوتوماتيك", 0, H - 0.2, -L * 0.5 - 0.17, 70, Color(1, 1, 1), Color(0, 0, 0, 0), 160.0, PI)
	b(M.dark_wall, W - 0.4, 0.02, L, 0, 0.02, 0, 0.0, false)
	b(M.rail, 0.5, 0.025, L - 1.0, 0, 0.035, 0, 60.0, false)       # drain grate
	b(M.yellow, 0.2, 0.15, L, -1.3, 0.08, 0, 60.0, false)          # wheel guide rail
	# gantry with brushes and spray arch
	b(M.alu, W - 0.8, 0.3, 0.4, 0, H - 0.8, -1.5, 60.0, false)
	for s in [-1.0, 1.0]:
		b(M.alu, 0.3, H - 0.8, 0.4, s * (W * 0.5 - 0.6), (H - 0.8) * 0.5, -1.5, 60.0, false)
		CY(M.light_blue, 0.45, 2.6, P(s * 1.8, 1.4, -1.5), 14, 60.0)
	CY(M.light_blue, 0.4, W - 1.8, P(0, 2.6, -1.5), 14, 60.0, _basis * Basis(Vector3.FORWARD, PI * 0.5))
	for k in 2:
		var z := 2.5 + k * 2.0
		b(M.chrome, W - 0.8, 0.08, 0.08, 0, H - 0.9, z, 50.0, false)
		for s in [-1.0, 1.0]:
			b(M.chrome, 0.08, H - 0.9, 0.08, s * (W * 0.5 - 0.5), (H - 0.9) * 0.5, z, 50.0, false)
	# traffic light at the entrance
	b(M.black, 0.3, 0.8, 0.2, W * 0.5 + 0.4, 2.2, L * 0.5 - 0.3, 60.0)
	b(_em(Color(0.1, 1, 0.3), 2.0), 0.18, 0.18, 0.05, W * 0.5 + 0.4, 2.0, L * 0.5 - 0.18, 60.0, false)
	# vacuum bays next to the wash
	for k in 2:
		var vx := -W * 0.5 - 3.5 - k * 0.0
		var vz := -3.0 + k * 6.0
		b(M.yellow, 0.6, 1.6, 0.6, vx, 0.8, vz, 60.0)
		cy(M.rubber, 0.05, 1.8, vx + 0.3, 1.6, vz, 6, 40.0)
		txt("مكنسة", vx, 1.4, vz + 0.31, 30, Color(0.1, 0.1, 0.1), Color(0, 0, 0, 0), 30.0)
	C._bld_rects.append(Rect2(cw.x - 7.2, cw.z - 3.2, 14.4, 6.4))
	place("مغسلة ع الأسفلت الأوتوماتيك", "Asfalt Car Wash", cw, "wash")

func _tyre_air(p: Vector3) -> void:
	frame(p, -PI * 0.5)
	solid(M.white_wall, 6.0, 3.2, 4.0, 0, 1.6, 0)
	b(M.dark_wall, 3.0, 2.6, 0.05, 0, 1.3, 2.02, 80.0, false)
	b(M.brand, 6.2, 0.6, 4.2, 0, 3.0, 0)
	txt("كاوتش وهواء  TYRES & AIR", 0, 3.0, 2.12, 60, Color(0.1, 0.1, 0.1), Color(0, 0, 0, 0), 100.0)
	for k in 6:
		cy(M.rubber, 0.33, 0.22, -2.5, 0.11 + k * 0.23, 2.6, 16, 60.0)
	b(M.blue, 0.5, 1.3, 0.4, 2.0, 0.65, 3.0, 60.0)
	b(M.screen, 0.3, 0.25, 0.02, 2.0, 1.0, 3.21, 30.0, false)
	txt("هواء", 2.0, 1.4, 3.21, 30, Color(1, 1, 1), Color(0, 0, 0, 0), 30.0)
	C._bld_rects.append(Rect2(p.x - 2, p.z - 3, 4, 6))
	place("كاوتش وهواء", "Tyres & Air", p, "garage")

func _totem(py: Vector3) -> void:
	frame(py, PI * 0.25)
	solid(M.dark_wall, 2.4, 8.0, 0.6, 0, 4.0, 0)
	b(M.brand, 2.5, 1.6, 0.65, 0, 7.4, 0, 0.0, false)
	for s in [-1.0, 1.0]:
		var f: float = s * 0.33
		var rot := 0.0 if s > 0 else PI
		txt("أركب", 0, 7.4, f, 140, Color(0.08, 0.08, 0.1), Color(0, 0, 0, 0), 200.0, rot)
		var rows := [["بنزين ٩٢", "19.25"], ["بنزين ٩٥", "21.00"], ["بنزين ٨٠", "17.75"], ["سولار", "17.50"]]
		for k in rows.size():
			var y := 6.0 - k * 1.0
			b(M.black, 2.2, 0.8, 0.02, 0, y, f, 120.0, false)
			txt(String(rows[k][0]), 0.5 * (-1.0 if s > 0 else 1.0), y, f + s * 0.02, 50, Color(1, 1, 1), Color(0, 0, 0, 0), 90.0, rot)
			txt(String(rows[k][1]), -0.55 * (-1.0 if s > 0 else 1.0), y, f + s * 0.02, 70, Color(1, 0.3, 0.2), Color(0, 0, 0, 0), 90.0, rot)
		txt("ماركت • مغسلة • ميكانيكي • ATM", 0, 1.8, f + s * 0.02, 34, Color(1, 0.85, 0.4), Color(0, 0, 0, 0), 60.0, rot)

# ======================================================= street extras ===
## Extra road furniture: pedestrian-crossing and no-parking signs, school /
## hospital zone bumps.
func street_extras() -> void:
	_bump_rows()
	_uturns()
	for kv in CIVIC.keys():
		var key: Vector2i = kv
		var kind: String = CIVIC[kv]
		if kind != "hospital" and kind != "mosque_school" and kind != "police":
			continue
		var r: Rect2 = C.block_rect(key.x, key.y)
		# bump on the street along the north edge of the block (z = lines[bz])
		var z: float = C.lines[key.y]
		var x := r.get_center().x
		var half: float = C.hw(key.y)
		C._bump(Vector3(x - 18.0, 0, z), Vector3(1, 0, 0), half)
		var t := "مدرسة — هدّي السرعة" if kind == "mosque_school" else ("مستشفى — ممنوع الكلاكس" if kind == "hospital" else "منطقة أمنية — ممنوع الوقوف")
		var sp := Vector3(x + 6.0, G, r.position.y + 0.8)
		C._batch("sign_pole", C._cyl_mesh(0.045, 0.045, 2.6, 6), C.mats.metal, Transform3D(Basis(), sp + Vector3(0, 1.3, 0)), 140.0)
		B(M.blue, Vector3(1.6, 0.8, 0.04), sp + Vector3(0, 2.6, 0), PI, 120.0, false)
		var l: RefCounted = C._label(t, sp + Vector3(0, 2.6, -0.03), 40, Color(1, 1, 1), PI, false, 50.0)
		l.outline_size = 0


func _fire_truck_detail(L: float, W: float, H: float, base: float) -> void:
	var cab := 2.4
	var cz := L * 0.5 - cab * 0.5
	# cab: red body, big windscreen, side windows, white roof, chrome grille
	b(M.red, W, 2.2, cab, 0, base + 0.5 + 1.1, cz, 160.0)
	b(M.white_wall, W + 0.02, 0.12, cab, 0, base + 2.75, cz, 120.0, false)
	b(M.glass, W - 0.2, 0.9, 0.05, 0, base + 2.1, L * 0.5 + 0.01, 120.0, false)
	b(M.glass, W + 0.02, 0.8, 1.0, 0, base + 2.1, cz + 0.4, 120.0, false)
	b(M.chrome, W - 0.4, 0.5, 0.05, 0, base + 1.0, L * 0.5 + 0.02, 80.0, false)
	b(M.chrome, W + 0.1, 0.3, 0.25, 0, base + 0.55, L * 0.5 + 0.1, 80.0, false)
	for sx in [-1.0, 1.0]:
		b(M.light, 0.3, 0.2, 0.03, sx * W * 0.36, base + 0.95, L * 0.5 + 0.03, 60.0, false)
		b(M.chrome, 0.06, 0.4, 0.25, sx * (W * 0.5 + 0.1), base + 2.0, L * 0.5 - 0.1, 60.0, false)   # mirrors
	b(M.light_blue, 1.4, 0.15, 0.3, 0, base + 2.9, cz + 0.6, 120.0, false)
	b(M.light_red, 0.3, 0.15, 0.3, -0.85, base + 2.9, cz + 0.6, 120.0, false)
	b(M.light_red, 0.3, 0.15, 0.3, 0.85, base + 2.9, cz + 0.6, 120.0, false)
	# body with roller-shutter equipment lockers
	var bl := L - cab - 0.2
	var bz := -L * 0.5 + bl * 0.5
	b(M.red, W, H - 0.6, bl, 0, base + 0.6 + (H - 0.6) * 0.5, bz, 160.0)
	for sx in [-1.0, 1.0]:
		for k in 3:
			var lz := bz - bl * 0.33 + k * bl * 0.33
			b(M.alu, 0.03, 1.5, bl * 0.3, sx * (W * 0.5 + 0.01), base + 1.6, lz, 80.0, false)
			for r in 6:
				b(M.dark_wall, 0.04, 0.02, bl * 0.3, sx * (W * 0.5 + 0.02), base + 0.95 + r * 0.25, lz, 40.0, false)
		b(M.yellow, 0.03, 0.15, L, sx * (W * 0.5 + 0.03), base + 0.75, 0, 80.0, false)   # reflective stripe
		b(M.white_wall, 0.03, 0.15, bl, sx * (W * 0.5 + 0.03), base + 2.5, bz, 80.0, false)
		b(M.rail, 0.06, 0.06, bl, sx * (W * 0.5 - 0.1), base + H + 0.35, bz, 80.0, false)   # roof rail
	# turntable ladder + hose reel
	cy(M.chrome, 0.6, 0.3, 0, base + H + 0.15, bz - bl * 0.35, 16, 120.0)
	for sx in [-0.35, 0.35]:
		b(M.chrome, 0.08, 0.12, bl * 0.95 + cab * 0.6, sx, base + H + 0.45, bz + cab * 0.3, 120.0, false)
	for k in int((bl * 0.95 + cab * 0.6) / 0.4):
		b(M.chrome, 0.7, 0.04, 0.04, 0, base + H + 0.45, bz - bl * 0.47 + k * 0.4, 60.0, false)
	CY(M.yellow, 0.45, 0.6, P(0, base + 1.4, -L * 0.5 - 0.1), 14, 60.0, _basis * Basis(Vector3.RIGHT, PI * 0.5))
	b(M.rail, W - 0.3, 0.4, 0.3, 0, base + 0.6, -L * 0.5 - 0.15, 60.0, false)   # rear step
	# third axle
	for sx in [-1.0, 1.0]:
		CY(M.rubber, 0.45, 0.35, P(sx * (W * 0.5 - 0.15), base + 0.45, -L * 0.5 + 2.4), 14, 120.0, _basis * Basis(Vector3.FORWARD, PI * 0.5))
		for wz in [L * 0.5 - 1.2, -L * 0.5 + 1.2, -L * 0.5 + 2.4]:
			CY(M.chrome, 0.22, 0.37, P(sx * (W * 0.5 - 0.15), base + 0.45, wz), 10, 50.0, _basis * Basis(Vector3.FORWARD, PI * 0.5))
	txt("الحماية المدنية 180", W * 0.5 + 0.04, base + 2.5, cz - 0.2, 40, Color(1, 1, 1), Color(0, 0, 0, 0), 40.0, PI * 0.5)
	txt("مطافي", W * 0.5 + 0.04, base + 1.8, bz, 90, Color(1, 1, 1), Color(0, 0, 0, 0), 60.0, PI * 0.5)
	txt("مطافي", -W * 0.5 - 0.04, base + 1.8, bz, 90, Color(1, 1, 1), Color(0, 0, 0, 0), 60.0, -PI * 0.5)

## Facade trim shared by every row building: corner pilasters, floor bands,
## crown cornice, ground-floor base band, side-wall windows + drain pipes.
func _trim(s: Dictionary) -> void:
	var h: float = s.h
	var w: float = s.w
	var d: float = s.d
	var top := G + h
	var trim: Material = [M.slab, M.plaster_a, M.white_wall, M.plaster_b][int(s.get("num", 0)) % 4]
	# crown cornice (stepped)
	b(trim, w + 0.3, 0.35, 0.5, 0, top - 0.2, 0.1, 260.0)
	b(trim, w + 0.1, 0.2, 0.3, 0, top - 0.55, 0.0, 200.0, false)
	# corner pilasters
	for sx in [-1.0, 1.0]:
		b(trim, 0.6, h - 4.6, 0.25, sx * (w * 0.5 - 0.3), G + 4.6 + (h - 4.6) * 0.5, 0.05, 220.0)
	# floor bands every other floor
	var floors := int((h - 0.8 - 4.4) / 3.3)
	for k in range(1, floors, 2):
		b(trim, w - 1.2, 0.14, 0.12, 0, 0.15 + 4.4 + k * 3.3, 0.02, 160.0, false)
	# drain pipe down one corner
	b(M.dark_wall, 0.12, h - 0.5, 0.12, w * 0.5 - 0.75, G + (h - 0.5) * 0.5, 0.12, 90.0, false)
	# exposed side walls: small windows column + AC units (gable walls)
	for sx in [-1.0, 1.0]:
		if rng.randf() < 0.5:
			for k in floors:
				var y := 0.15 + 4.4 + k * 3.3 + 1.6
				b(M.glass, 0.05, 1.1, 0.8, sx * (w * 0.5 + 0.02), y, -d * 0.35, 120.0, false)
				b(trim, 0.08, 0.1, 1.0, sx * (w * 0.5 + 0.04), y - 0.62, -d * 0.35, 120.0, false)
				if k % 3 == 1:
					b(M.ac, 0.3, 0.5, 0.8, sx * (w * 0.5 + 0.17), y - 0.2, -d * 0.6, 80.0)

# ========================================================= parks / outer ==
func park_extras(r: Rect2) -> void:
	var c := Vector3(r.get_center().x, 0, r.get_center().y)
	frame(c, 0.0)
	var q := r.size * 0.25
	# playground in one quarter
	b(M.court_out, 12.0, 0.03, 10.0, -q.x, G + 0.03, -q.y, 0.0, false)
	for k in 2:
		cy(M.red, 0.08, 2.4, -q.x - 3.0 + k * 3.0, G + 1.2, -q.y - 2.0, 8, 80.0)
	b(M.red, 3.2, 0.1, 0.1, -q.x - 1.5, G + 2.4, -q.y - 2.0, 80.0)
	for k in 2:
		b(M.yellow, 0.5, 0.05, 0.3, -q.x - 2.2 + k * 1.4, G + 0.6, -q.y - 2.0, 60.0, false)
		b(M.rail, 0.02, 1.8, 0.02, -q.x - 2.2 + k * 1.4, G + 1.5, -q.y - 2.0, 60.0, false)
	b(M.blue, 1.6, 1.8, 1.6, -q.x + 3.0, G + 0.9, -q.y + 1.0, 80.0)
	b(M.yellow, 0.8, 0.08, 3.4, -q.x + 3.0, G + 0.9, -q.y + 3.2, 80.0)      # slide
	b(M.green, 3.0, 0.4, 0.3, -q.x - 3.0, G + 0.5, -q.y + 2.5, 60.0)        # seesaw
	# kiosk + toilets
	solid(M.plaster_b, 4.0, 3.0, 3.0, q.x, G + 1.5, q.y)
	b(M.green, 4.6, 0.25, 3.8, q.x, G + 3.1, q.y)
	b(M.dark_wall, 2.5, 1.2, 0.05, q.x, G + 1.5, q.y + 1.52, 60.0, false)
	txt("كشك الجنينة — مشروبات", q.x, G + 2.6, q.y + 1.55, 40, Color(1, 1, 1), Color(0, 0, 0, 0), 50.0)
	# flower beds around the fountain
	for k in 8:
		var a := TAU * k / 8.0
		var p := Vector3(cos(a) * 6.5, 0, sin(a) * 6.5)
		b(M.pot, 1.6, 0.25, 0.8, p.x, G + 0.12, p.z, 60.0)
		SP([M.laundry, M.yellow, M.plant][k % 3], 0.35, P(p.x, G + 0.4, p.z), 60.0)
	# perimeter low hedge with entrances
	for e in [[0.0, -r.size.y * 0.5 + 0.6, r.size.x - 1.2, 0.6], [0.0, r.size.y * 0.5 - 0.6, r.size.x - 1.2, 0.6], [-r.size.x * 0.5 + 0.6, 0.0, 0.6, r.size.y - 1.2], [r.size.x * 0.5 - 0.6, 0.0, 0.6, r.size.y - 1.2]]:
		var horiz: bool = e[2] > e[3]
		for half in [-1.0, 1.0]:
			var len: float = (float(e[2]) if horiz else float(e[3])) * 0.5 - 2.0
			var off: float = half * (len * 0.5 + 2.0)
			b(C.mats.foliage, len if horiz else 0.6, 0.8, 0.6 if horiz else len, float(e[0]) + (off if horiz else 0.0), G + 0.4, float(e[1]) + (0.0 if horiz else off), 120.0)
			_hedge_col(len if horiz else 0.6, 0.8, 0.6 if horiz else len, float(e[0]) + (off if horiz else 0.0), G + 0.4, float(e[1]) + (0.0 if horiz else off))
	map_labels.append({"pos": c + Vector3(-q.x, 0, -q.y), "ar": "ملاهي أطفال", "en": "Playground"})

## Districts outside the ring road: paved ground, streets with markings,
## grid-aligned buildings with facades + roof furniture. Replaces the old
## random skyline that floated on grass.
func outer_city() -> void:
	var inner := 300.0
	var outer := 640.0
	var pitch := 60.0
	var cz: float = C.CANAL_Z
	var ch: float = C.CANAL_HALF
	# v48: the Sayeda Zeinab district claims the north band (no suburbs on it)
	var v48z: Rect2 = EgyptV48.zone() if C.get("v48") != null else Rect2()
	var north_ring := [Rect2(-outer, -outer, outer * 2, outer - inner)]
	if v48z.has_area():
		north_ring = [Rect2(-outer, -outer, v48z.position.x + outer, outer - inner), Rect2(v48z.end.x, -outer, outer - v48z.end.x, outer - inner)]
	# paved ground ring
	for r in north_ring + [Rect2(-outer, inner, outer * 2, outer - inner), Rect2(-outer, -inner, outer - inner, inner * 2), Rect2(inner, -inner, outer - inner, inner * 2)]:
		var c: Vector2 = r.get_center()
		B(C.mats.paving_grey, Vector3(r.size.x, 0.1, r.size.y), Vector3(c.x, 0.05, c.y), 0.0, 0.0, false)
	# streets
	var x := -outer + 20.0
	while x < outer:
		for horiz in [true, false]:
			if absf(x) > inner - 10.0 and horiz and v48z.has_area() and x > v48z.position.y - 6.0 and x < v48z.end.y + 6.0:
				# v48: east / west pieces only, the district has its own streets
				for seg in [Vector2(-outer, v48z.position.x), Vector2(v48z.end.x, outer)]:
					var sl: float = seg.y - seg.x
					var sm: float = (seg.x + seg.y) * 0.5
					B(M.asphalt, Vector3(sl, 0.02, 12.0), Vector3(sm, 0.11, x), 0.0, 0.0, false)
					B(M.yellow, Vector3(sl, 0.01, 0.2), Vector3(sm, 0.125, x), 0.0, 0.0, false)
			elif absf(x) > inner - 10.0:
				var sz := Vector3(outer * 2.0, 0.02, 12.0) if horiz else Vector3(12.0, 0.02, outer * 2.0)
				B(M.asphalt, sz, Vector3(0, 0.11, x) if horiz else Vector3(x, 0.11, 0), 0.0, 0.0, false)
				var ls := Vector3(outer * 2.0, 0.01, 0.2) if horiz else Vector3(0.2, 0.01, outer * 2.0)
				B(M.yellow, ls, Vector3(0, 0.125, x) if horiz else Vector3(x, 0.125, 0), 0.0, 0.0, false)
			else:
				# side segments only (outside the ring)
				for side in [-1.0, 1.0]:
					if not horiz and side < 0.0 and v48z.has_area() and x > v48z.position.x - 6.0 and x < v48z.end.x + 6.0:
						continue   # v48 district north of the old city
					var len := outer - inner
					var mid: float = side * (inner + len * 0.5)
					B(M.asphalt, Vector3(len, 0.02, 12.0) if horiz else Vector3(12.0, 0.02, len), Vector3(mid, 0.11, x) if horiz else Vector3(x, 0.11, mid), 0.0, 0.0, false)
		x += pitch
	# buildings in each cell
	var gx := -outer + 20.0
	while gx < outer - pitch:
		var gz := -outer + 20.0
		while gz < outer - pitch:
			var cx := gx + pitch * 0.5
			var czz := gz + pitch * 0.5
			var inside := absf(cx) < inner + 15.0 and absf(czz) < inner + 15.0
			var in_canal := absf(czz - cz) < ch + pitch * 0.5
			var in_v48 := v48z.has_area() and v48z.grow(pitch * 0.5).has_point(Vector2(cx, czz))
			if not inside and not in_canal and not in_v48:
				for k in 4:
					var ox := (-1.0 if k % 2 == 0 else 1.0) * 12.0
					var oz := (-1.0 if k < 2 else 1.0) * 12.0
					var dist := Vector2(cx, czz).length()
					var hh := rng.randf_range(12.0, lerpf(70.0, 30.0, clampf((dist - 300.0) / 400.0, 0.0, 1.0)))
					var floors := int((hh - 4.4) / 3.3)
					hh = 4.4 + floors * 3.3 + 0.8
					var w := rng.randf_range(16.0, 21.0)
					var p := Vector3(cx + ox, 0.1 + hh * 0.5, czz + oz)
					C._bbox("skyline", C.mats.building, Vector3(w, hh, w), p, 0.0, 0.0, true)
					# roof parapet + tank
					B(M.slab, Vector3(w + 0.3, 0.8, w + 0.3), p + Vector3(0, hh * 0.5 + 0.1, 0), 0.0, 0.0, false)
					B(C.mats.building, Vector3(w - 0.4, 0.4, w - 0.4), p + Vector3(0, hh * 0.5 + 0.35, 0), 0.0, 0.0, false)
					CY(M.tank, 0.6, 1.2, p + Vector3(w * 0.25, hh * 0.5 + 1.1, w * 0.2), 10, 400.0)
				if not in_v48:
					C._tree(Vector3(cx, 0.1, czz), false, 1.3, false)
			gz += pitch
		gx += pitch


## "خط مطبات": rows of 3 small rubber bumps before busy intersections.
func _bump_rows() -> void:
	var L: Array = C.lines
	for i in [0, 3, 6]:
		for j in [1, 2, 5]:
			var z: float = L[j] + C.hw(j) + 30.0
			for k in 3:
				_small_bump(Vector3(L[i], 0, z + k * 1.6), Vector3(0, 0, 1), C.hw(i))
			C._warning_sign(Vector3(L[i] + C.hw(i) + 0.6, G, z - 20.0), PI, "خط مطبات")
	for j in [0, 3, 6]:
		for i in [1, 4]:
			var x: float = L[i] + C.hw(i) + 30.0
			for k in 3:
				_small_bump(Vector3(x + k * 1.6, 0, L[j]), Vector3(1, 0, 0), C.hw(j))
			C._warning_sign(Vector3(x - 20.0, G, L[j] - C.hw(j) - 0.6), -PI * 0.5, "خط مطبات")

func _small_bump(p: Vector3, along: Vector3, half: float) -> void:
	var across := along.cross(Vector3.UP)
	var yaw := atan2(across.x, across.z)
	var w := half * 2.0 - 0.6
	B(C.mats.bump, Vector3(0.0 + 0.5, 0.07, w) if absf(along.x) > 0.5 else Vector3(w, 0.07, 0.5), p + Vector3(0, 0.035, 0), 0.0, 120.0, false)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.28
	cap.height = w
	cs.shape = cap
	var basis := Basis(Vector3.FORWARD, PI * 0.5) if absf(along.z) > 0.5 else Basis(Vector3.RIGHT, PI * 0.5)
	cs.transform = Transform3D(basis, p + Vector3(0, -0.21, 0))
	C._col.add_child(cs)

## U-turn points ("ملف") on the avenues: break in the double line, painted
## U-turn arrows and a blue sign.
func _uturns() -> void:
	var L: Array = C.lines
	for i in [0, 3, 6]:
		for j in [0, 2, 5]:
			var z: float = (float(L[j]) + float(L[j + 1])) * 0.5 + 10.0
			var x: float = L[i]
			B(M.asphalt, Vector3(0.6, 0.012, 10.0), Vector3(x, 0.028, z), 0.0, 120.0, false)
			for s in [-1.0, 1.0]:
				var ax: float = x + s * 1.8
				B(M.line, Vector3(0.18, 0.012, 2.4), Vector3(ax + s * 0.5, 0.03, z), 0.0, 90.0, false)
				B(M.line, Vector3(0.18, 0.012, 2.0), Vector3(ax - s * 0.3, 0.03, z - s * 0.4), 0.0, 90.0, false)
				B(M.line, Vector3(0.9, 0.012, 0.18), Vector3(ax + s * 0.1, 0.03, z + s * 1.2), 0.0, 90.0, false)
				var sp := Vector3(x + s * (float(C.hw(i)) + 0.7), G, z - s * 14.0)
				C._batch("sign_pole", C._cyl_mesh(0.045, 0.045, 2.6, 6), C.mats.metal, Transform3D(Basis(), sp + Vector3(0, 1.3, 0)), 140.0)
				var yaw := 0.0 if s < 0 else PI
				B(M.blue, Vector3(0.9, 0.9, 0.04), sp + Vector3(0, 2.6, 0), yaw, 120.0, false)
				var l: RefCounted = C._label("↶\nملف", sp + Vector3(0, 2.6, 0) + Basis(Vector3.UP, yaw) * Vector3(0, 0, 0.03), 60, Color(1, 1, 1), yaw, false, 60.0)
