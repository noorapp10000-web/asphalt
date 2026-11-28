extends RefCounted
## V20 — real Egyptian residential facades (عمارات مصرية).
##
## Every residential building (h <= 55 m) gets a modelled front instead of
## the shader-painted window grid:
##   * a plaster / brick / stone skin with REAL recessed window openings,
##   * aluminium sliding windows behind the opening, curtains, lit rooms,
##   * wooden / aluminium louvred shutters (شيش) — closed, folded open
##     against the wall, or left ajar — on almost every window,
##   * cantilevered balconies stacked in columns: solid plaster parapets,
##     wrought-iron railings, half wall + iron, or enclosed aluminium/glass
##     (the classic "بلكونة مقفولة"), each with life on it — plants, clothes
##     lines, plastic chairs, gas cylinders, satellite dishes, AC units,
##   * split-AC condensers with copper pipes and drain hoses, downpipes and
##     dish cables running down the face,
##   * per-style architecture: classic plaster with surrounds, informal red
##     brick in an exposed concrete frame (with rebar "أشاير" on the roof),
##     modern stone cladding, Khedival downtown with pilasters, cornices and
##     pediments,
##   * roof life: dish clusters, water tanks, roof rooms, pigeon towers.
## All geometry goes into the per-chunk Kit meshes of landmarks_v18 (one draw
## call per chunk & range), split in three distance bands.

const Kit := preload("res://scripts/city_kit.gd")

const PZ := 0.08      # front face of the facade skin (local +z = street)
const GZ := -0.07     # glass plane, recessed behind the skin
const FH := 3.3       # floor height
const F0 := 4.4       # first residential floor above the curb

var C: Node3D
var V: RefCounted
var rng := RandomNumberGenerator.new()
var stats := {"buildings": 0, "windows": 0, "balconies": 0, "shish": 0, "ac": 0, "dishes": 0, "pigeon": 0}

var far: Kit     # skin + glass (always drawn)
var mid: Kit     # surrounds, balconies, frames
var near: Kit    # slats, railing bars, clutter

## Flags the buildings this module will dress, BEFORE the older facade
## passes run (they then skip their per-floor balconies / bands).
static func mark(specs: Array) -> void:
	for s in specs:
		var floors := int((float(s.h) - 0.8 - F0) / FH)
		s["v20"] = s.h <= 55.0 and floors >= 1 and s.w >= 6.0

func build(city: Node3D, specs: Array) -> void:
	C = city
	V = city.v18
	rng.seed = 20_2026_10
	for s in specs:
		if s.get("v20", false):
			_building(s)
	print("V20 facades ", stats)

# ============================================================ helpers ====
func _q(k: Kit, c: Vector3, sx: float, sy: float, rot := Basis()) -> void:
	## front-facing quad (local +z normal) centred at c
	var xf := k.T * Transform3D(rot, c)
	var a := xf * Vector3(-sx * 0.5, -sy * 0.5, 0)
	var b := xf * Vector3(sx * 0.5, -sy * 0.5, 0)
	var d := xf * Vector3(sx * 0.5, sy * 0.5, 0)
	var e := xf * Vector3(-sx * 0.5, sy * 0.5, 0)
	k._quad_w(a, b, d, e, (xf.basis * Vector3.BACK).normalized())

func _qr(k: Kit, x0: float, y0: float, x1: float, y1: float, z: float) -> void:
	if x1 - x0 < 0.005 or y1 - y0 < 0.005:
		return
	_q(k, Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, z), x1 - x0, y1 - y0)

func _side(k: Kit, x: float, y0: float, y1: float, z0: float, z1: float, nx: float) -> void:
	## vertical reveal quad in the y/z plane facing +x*nx
	var p0 := k.T * Vector3(x, y0, z0)
	var p1 := k.T * Vector3(x, y0, z1)
	var p2 := k.T * Vector3(x, y1, z1)
	var p3 := k.T * Vector3(x, y1, z0)
	k._quad_w(p0, p1, p2, p3, (k.T.basis * Vector3(nx, 0, 0)).normalized())

func _top(k: Kit, x0: float, x1: float, y: float, z0: float, z1: float, ny: float) -> void:
	var p0 := k.T * Vector3(x0, y, z0)
	var p1 := k.T * Vector3(x1, y, z0)
	var p2 := k.T * Vector3(x1, y, z1)
	var p3 := k.T * Vector3(x0, y, z1)
	k._quad_w(p0, p1, p2, p3, (k.T.basis * Vector3(0, ny, 0)).normalized())

func _bx(k: Kit, sx: float, sy: float, sz: float, x: float, y: float, z: float, rot := Basis()) -> void:
	k.box(Vector3(sx, sy, sz), Vector3(x, y, z), rot)

func _jit(c: Color, a := 0.04) -> Color:
	var f := 1.0 + rng.randf_range(-a, a)
	return Color(clampf(c.r * f, 0, 1), clampf(c.g * f, 0, 1), clampf(c.b * f, 0, 1))

func _pick(a: Array):
	return a[rng.randi() % a.size()]

# ============================================================ palettes ===
const PLASTER := [Color(0.87, 0.78, 0.62), Color(0.91, 0.85, 0.72), Color(0.86, 0.68, 0.56), Color(0.79, 0.71, 0.58),
	Color(0.9, 0.87, 0.81), Color(0.82, 0.75, 0.62), Color(0.74, 0.62, 0.49), Color(0.84, 0.81, 0.75),
	Color(0.88, 0.74, 0.52), Color(0.78, 0.8, 0.76), Color(0.9, 0.8, 0.7)]
const TRIM := [Color(0.95, 0.93, 0.88), Color(0.97, 0.95, 0.9), Color(0.58, 0.45, 0.33), Color(0.72, 0.66, 0.56), Color(0.92, 0.88, 0.8)]
const BRICK := [Color(0.6, 0.3, 0.2), Color(0.66, 0.36, 0.24), Color(0.55, 0.27, 0.19)]
const CONCRETE := Color(0.63, 0.61, 0.57)
const STONE := [Color(0.85, 0.79, 0.66), Color(0.8, 0.74, 0.62), Color(0.88, 0.85, 0.78)]
const SHISH := [Color(0.42, 0.26, 0.14), Color(0.34, 0.2, 0.11), Color(0.18, 0.32, 0.22), Color(0.56, 0.38, 0.22),
	Color(0.86, 0.84, 0.78), Color(0.6, 0.5, 0.36), Color(0.3, 0.22, 0.18), Color(0.75, 0.62, 0.42)]
const ALU := [Color(0.78, 0.79, 0.8), Color(0.34, 0.25, 0.18), Color(0.93, 0.93, 0.92), Color(0.2, 0.2, 0.21)]
const CURTAIN := [Color(0.9, 0.85, 0.7), Color(0.75, 0.2, 0.18), Color(0.3, 0.45, 0.6), Color(0.85, 0.8, 0.75),
	Color(0.55, 0.35, 0.5), Color(0.95, 0.95, 0.92), Color(0.6, 0.7, 0.4), Color(0.85, 0.6, 0.3)]
const LAUNDRY := [Color(0.85, 0.15, 0.15), Color(0.15, 0.3, 0.7), Color(0.95, 0.95, 0.93), Color(0.95, 0.75, 0.2),
	Color(0.2, 0.55, 0.3), Color(0.9, 0.5, 0.65), Color(0.1, 0.1, 0.12), Color(0.55, 0.4, 0.3)]
const RAIL := [Color(0.08, 0.08, 0.09), Color(0.12, 0.2, 0.15), Color(0.3, 0.2, 0.12), Color(0.8, 0.8, 0.78)]

# ============================================================ building ===
func _building(s: Dictionary) -> void:
	stats.buildings += 1
	var w: float = s.w
	var h: float = s.h
	var base: float = C.CURB_H
	var top: float = base + h
	var floors := int((h - 0.8 - F0) / FH)
	var xf := Transform3D(Basis(Vector3.UP, s.yaw), s.fpos)
	far = V.chunk(s.fpos, 420)
	mid = V.chunk(s.fpos, 230)
	near = V.chunk(s.fpos, 120)
	far.T = xf
	mid.T = xf
	near.T = xf
	var x0 := -w * 0.5 + 0.1
	var x1 := w * 0.5 - 0.1
	var y_start := base + 4.6      # top of the shop band (upper box bottom)
	# ---- architecture style & palette
	var style := rng.randi_range(0, 4)    # 0 classic, 1 brick+frame, 2 stone, 3 khedival, 4 pastel+closed balconies
	if h > 40.0 and style == 1:
		style = 2
	var skin: Color = _jit(_pick(PLASTER))
	var trim: Color = _pick(TRIM)
	match style:
		1: skin = _jit(_pick(BRICK), 0.06); trim = CONCRETE
		2: skin = _jit(_pick(STONE), 0.03); trim = skin.lightened(0.12)
		3: skin = _jit(_pick([Color(0.86, 0.78, 0.62), Color(0.8, 0.72, 0.58), Color(0.9, 0.84, 0.72), Color(0.82, 0.66, 0.52)]))
	var shish_col: Color = _pick(SHISH)
	var alu: Color = _pick(ALU)
	var rail: Color = _pick(RAIL)
	var shish_rate := 0.92 if style != 2 else 0.55
	# ---- bay grid
	var ncols := maxi(int(round((w - 0.4) / 3.3)), 1)
	var bay := (x1 - x0) / ncols
	var col_kind := []            # "win" | "balc" | "wide" per column (stacked vertically like real blocks)
	var pat := rng.randi_range(0, 3)
	for c in ncols:
		var kd := "win"
		match pat:
			0: kd = "balc" if c % 2 == 1 or ncols == 1 else "win"
			1: kd = "balc" if (c == 0 or c == ncols - 1) and ncols > 2 else "win"
			2: kd = "balc" if abs(c - (ncols - 1) * 0.5) < 0.6 else "win"
			_: kd = "balc" if rng.randf() < 0.45 else "win"
		col_kind.append(kd)
	var balc_type := rng.randi_range(0, 3)   # 0 solid, 1 iron, 2 half+iron, 3 enclosed
	if style == 4:
		balc_type = 3
	elif style == 3:
		balc_type = 1
	var win_w := clampf(bay * 0.42, 1.0, 1.6)
	# ---- SKIN with openings, floor by floor
	far.style(skin, 0.9)
	var y_par := base + F0 + floors * FH       # top of the last floor
	for fl in floors:
		var fy := base + F0 + fl * FH
		var cy0 := maxf(fy, y_start)
		var cy1 := fy + FH
		var sill := fy + 0.95
		var head := fy + 2.4
		# full-width strip above the openings
		far.style(skin, 0.9)
		_qr(far, x0, head, x1, cy1, PZ)
		# per column openings
		var px := x0
		for c in ncols:
			var cx := x0 + (c + 0.5) * bay
			var kd: String = col_kind[c]
			var ow := win_w
			var oy0 := sill
			if kd == "balc":
				ow = clampf(bay * 0.62, 1.4, 2.4)
				oy0 = fy + 0.12
			far.style(skin, 0.9)
			_qr(far, px, cy0, cx - ow * 0.5, head, PZ)            # pier left
			_qr(far, cx - ow * 0.5, cy0, cx + ow * 0.5, oy0, PZ)  # below opening
			px = cx + ow * 0.5
			if kd == "balc":
				_balcony(cx, fy, ow, bay, skin, trim, alu, shish_col, rail, balc_type, style)
			else:
				_window(cx, sill, head, ow, skin, trim, alu, shish_col, shish_rate, style, fl)
		far.style(skin, 0.9)
		_qr(far, px, cy0, x1, head, PZ)
		# floor slab line / bands
		match style:
			1:
				# exposed concrete slab edge + columns of the frame
				mid.style(CONCRETE, 0.9)
				_bx(mid, x1 - x0, 0.28, 0.06, 0, fy + 0.02, PZ + 0.02)
				for c in ncols + 1:
					_qr(mid, x0 + c * bay - 0.17, cy0, x0 + c * bay + 0.17, cy1, PZ + 0.012)
				# brick courses (near only)
				near.style(skin.darkened(0.25), 0.95)
				var by := cy0 + 0.25
				while by < cy1 - 0.1:
					_qr(near, x0, by - 0.006, x1, by + 0.006, PZ + 0.004)
					by += 0.25
			2:
				mid.style(skin.darkened(0.18), 0.6)
				_qr(mid, x0, fy - 0.006, x1, fy + 0.006, PZ + 0.004)
				_qr(mid, x0, fy + 1.65 - 0.005, x1, fy + 1.65 + 0.005, PZ + 0.004)
				var jx := x0 + 1.2
				while jx < x1:
					_qr(mid, jx - 0.005, cy0, jx + 0.005, head, PZ + 0.004)
					jx += 1.2
			3:
				mid.style(trim, 0.7)
				_bx(mid, x1 - x0, 0.16, 0.14, 0, fy + 0.95 - 0.12, PZ + 0.05)   # string course at sill level
				if fl == 0:
					_bx(mid, x1 - x0, 0.45, 0.18, 0, cy0 + 0.22, PZ + 0.08)   # heavy plinth band over the shops
			_:
				mid.style(trim, 0.75)
				_bx(mid, x1 - x0, 0.14, 0.1, 0, fy + 0.03, PZ + 0.03)
		# split AC condensers between the bays (very Cairo)
		for c in ncols:
			if rng.randf() < 0.32:
				var ax := x0 + c * bay + (0.0 if c == 0 else 0.0) + bay * (0.5 + (0.38 if rng.randf() < 0.5 else -0.38))
				_ac(ax, fy + rng.randf_range(0.25, 2.55), skin)
	# ---- parapet band + cornice
	far.style(skin, 0.9)
	_qr(far, x0, y_par, x1, top, PZ)
	match style:
		3:
			mid.style(trim, 0.7)
			_bx(mid, x1 - x0 + 0.3, 0.18, 0.3, 0, y_par + 0.1, PZ + 0.15)
			_bx(mid, x1 - x0 + 0.5, 0.12, 0.45, 0, y_par + 0.24, PZ + 0.22)
			_bx(mid, x1 - x0 + 0.6, 0.1, 0.55, 0, top - 0.05, PZ + 0.25)
			# dentils
			near.style(trim.darkened(0.08), 0.7)
			var dx := x0 + 0.1
			while dx < x1 - 0.05:
				_bx(near, 0.08, 0.1, 0.12, dx, y_par + 0.13, PZ + 0.38)
				dx += 0.2
			# pilasters between bays, full height
			mid.style(trim, 0.7)
			for c in ncols + 1:
				var pxx := x0 + c * bay
				_bx(mid, 0.4, y_par - y_start, 0.1, clampf(pxx, x0 + 0.2, x1 - 0.2), (y_start + y_par) * 0.5, PZ + 0.05)
				_bx(mid, 0.55, 0.3, 0.16, clampf(pxx, x0 + 0.27, x1 - 0.27), y_par - 0.2, PZ + 0.08)
		1:
			mid.style(CONCRETE, 0.9)
			_bx(mid, x1 - x0, 0.12, 0.2, 0, top - 0.06, PZ + 0.04)
		_:
			mid.style(trim, 0.75)
			_bx(mid, x1 - x0 + 0.1, 0.16, 0.22, 0, y_par + 0.08, PZ + 0.08)
			_bx(mid, x1 - x0 + 0.1, 0.1, 0.3, 0, top - 0.05, PZ + 0.1)
	# side returns of the skin (so the thickness reads at the building edges)
	far.style(skin.darkened(0.08), 0.9)
	_side(far, x0, y_start, top, -0.1, PZ, -1)
	_side(far, x1, y_start, top, -0.1, PZ, 1)
	# ---- downpipe + dish cables down the face
	var dpx := x1 - 0.2 if rng.randf() < 0.5 else x0 + 0.2
	mid.style(Color(0.42, 0.42, 0.43), 0.6, 0.2)
	mid.cyl(0.055, top - base - 0.3, Vector3(dpx, (top + base) * 0.5, PZ + 0.09), 6, false)
	var cby := base + 1.0
	while cby < top:
		_bx(mid, 0.16, 0.03, 0.1, dpx, cby, PZ + 0.04)
		cby += 2.4
	near.style(Color(0.05, 0.05, 0.05), 0.7)
	var nc := rng.randi_range(2, 6)
	for i in nc:
		var cx2 := dpx + (0.12 + i * 0.035) * (-1.0 if dpx > 0 else 1.0)
		_bx(near, 0.012, top - y_start, 0.012, cx2, (top + y_start) * 0.5, PZ + 0.02)
	# ---- roof
	_roof(s, w, top, style, x0, x1, ncols, bay)

# ============================================================== window ===
func _window(cx: float, y0: float, y1: float, ow: float, skin: Color, trim: Color, alu: Color, shish: Color, shish_rate: float, style: int, fl: int) -> void:
	stats.windows += 1
	var oh := y1 - y0
	var xl := cx - ow * 0.5
	var xr := cx + ow * 0.5
	# reveals (recess)
	far.style(skin.darkened(0.15), 0.9)
	_side(far, xl, y0, y1, GZ, PZ, 1)
	_side(far, xr, y0, y1, GZ, PZ, -1)
	_top(far, xl, xr, y1, GZ, PZ, -1)
	_top(far, xl, xr, y0, GZ, PZ, 1)
	# glass: dark, some rooms lit, curtains behind
	var lit := rng.randf() < 0.38
	if lit:
		far.style(_pick([Color(1.0, 0.82, 0.55), Color(0.95, 0.9, 0.8), Color(0.85, 0.9, 1.0)]), 0.1, 0.0, 0.35)
	else:
		far.style(Color(0.1, 0.13, 0.16).lerp(Color(0.25, 0.3, 0.35), rng.randf() * 0.5), 0.06, 0.6)
	_qr(far, xl, y0, xr, y1, GZ)
	if rng.randf() < 0.7:
		var cc: Color = _pick(CURTAIN)
		mid.style(cc.darkened(0.15) if not lit else cc, 0.95, 0.0, 0.12 if lit else 0.0)
		var cw := ow * rng.randf_range(0.25, 0.45)
		_qr(mid, xl + 0.04, y0 + 0.05, xl + 0.04 + cw, y1 - 0.05, GZ + 0.006)
		if rng.randf() < 0.6:
			_qr(mid, xr - 0.04 - cw, y0 + 0.05, xr - 0.04, y1 - 0.05, GZ + 0.006)
	# aluminium sliding window frame
	mid.style(alu, 0.35, 0.7 if alu.r > 0.7 else 0.2)
	_qr(mid, xl, y0, xr, y0 + 0.06, GZ + 0.012)
	_qr(mid, xl, y1 - 0.06, xr, y1, GZ + 0.012)
	_qr(mid, xl, y0, xl + 0.06, y1, GZ + 0.012)
	_qr(mid, xr - 0.06, y0, xr, y1, GZ + 0.012)
	_qr(mid, cx - 0.03, y0, cx + 0.05, y1, GZ + 0.018)
	if rng.randf() < 0.25:   # fixed transom bar
		_qr(mid, xl, y1 - 0.42, xr, y1 - 0.38, GZ + 0.014)
	# iron security grille on low floors (حماية)
	if fl <= 1 and rng.randf() < 0.45:
		near.style(Color(0.1, 0.1, 0.1), 0.5, 0.5)
		var gx := xl + 0.12
		while gx < xr - 0.05:
			_qr(near, gx - 0.012, y0, gx + 0.012, y1, PZ - 0.02)
			gx += 0.13
		_qr(near, xl, y0 + oh * 0.5 - 0.015, xr, y0 + oh * 0.5 + 0.015, PZ - 0.018)
	# surround / sill / lintel per style
	match style:
		1:
			mid.style(CONCRETE, 0.9)
			_bx(mid, ow + 0.1, 0.07, 0.16, cx, y0 - 0.035, PZ + 0.04)
		2:
			mid.style(trim.darkened(0.05), 0.5)
			_bx(mid, ow + 0.06, 0.05, 0.12, cx, y0 - 0.025, PZ + 0.03)
		3:
			mid.style(trim, 0.7)
			_bx(mid, ow + 0.36, 0.1, 0.18, cx, y0 - 0.05, PZ + 0.06)
			_bx(mid, 0.16, oh, 0.07, xl - 0.08, (y0 + y1) * 0.5, PZ + 0.035)
			_bx(mid, 0.16, oh, 0.07, xr + 0.08, (y0 + y1) * 0.5, PZ + 0.035)
			_bx(mid, ow + 0.42, 0.14, 0.14, cx, y1 + 0.07, PZ + 0.05)
			# triangular pediment on alternate floors, keystone otherwise
			if fl % 2 == 0:
				var tri := PackedVector2Array([Vector2(-ow * 0.5 - 0.25, 0), Vector2(ow * 0.5 + 0.25, 0), Vector2(0, 0.35)])
				mid.extrude(tri, 0.12, Vector3(cx, y1 + 0.14, PZ + 0.0))
			else:
				_bx(mid, 0.2, 0.26, 0.12, cx, y1 + 0.1, PZ + 0.08)
			# little console brackets under the sill
			_bx(mid, 0.1, 0.18, 0.12, xl - 0.05, y0 - 0.18, PZ + 0.06)
			_bx(mid, 0.1, 0.18, 0.12, xr + 0.05, y0 - 0.18, PZ + 0.06)
		_:
			mid.style(trim, 0.75)
			_bx(mid, ow + 0.24, 0.07, 0.15, cx, y0 - 0.035, PZ + 0.05)
			_qr(mid, xl - 0.1, y0, xl, y1 + 0.1, PZ + 0.01)
			_qr(mid, xr, y0, xr + 0.1, y1 + 0.1, PZ + 0.01)
			_qr(mid, xl - 0.1, y1, xr + 0.1, y1 + 0.1, PZ + 0.01)
	# ---- شيش: louvred shutters
	if rng.randf() < shish_rate:
		stats.shish += 1
		var st := rng.randf()
		var lw := ow * 0.5
		if st < 0.4:          # both closed, in the opening
			_shutter(Vector3(xl, y0, PZ - 0.04), lw, oh, 0.0, 1.0, shish)
			_shutter(Vector3(xr, y0, PZ - 0.04), lw, oh, 0.0, -1.0, shish)
		elif st < 0.75:       # both folded back flat against the wall
			_shutter(Vector3(xl - 0.02, y0, PZ + 0.03), lw, oh, 0.0, -1.0, shish)
			_shutter(Vector3(xr + 0.02, y0, PZ + 0.03), lw, oh, 0.0, 1.0, shish)
		else:                 # one closed, one ajar
			_shutter(Vector3(xl, y0, PZ - 0.04), lw, oh, 0.0, 1.0, shish)
			_shutter(Vector3(xr, y0, PZ - 0.02), lw, oh, deg_to_rad(rng.randf_range(45.0, 80.0)), -1.0, shish)

## One louvred shutter leaf. `hinge` local position (bottom of the hinge
## edge), leaf extends toward +x*dir when closed; `ang` swings it outward.
func _shutter(hinge: Vector3, lw: float, lh: float, ang: float, dir: float, col: Color) -> void:
	var rot := Basis(Vector3.UP, -ang * dir)
	var o := hinge
	var lx := func(x: float, y: float) -> Vector3:
		return o + rot * Vector3(x * dir, y, 0)
	# leaf frame (stiles + rails) — mid band
	mid.style(col, 0.7)
	mid.box(Vector3(0.05, lh, 0.035), lx.call(0.025, lh * 0.5), rot)
	mid.box(Vector3(0.05, lh, 0.035), lx.call(lw - 0.025, lh * 0.5), rot)
	mid.box(Vector3(lw, 0.06, 0.035), lx.call(lw * 0.5, 0.03), rot)
	mid.box(Vector3(lw, 0.06, 0.035), lx.call(lw * 0.5, lh - 0.03), rot)
	mid.box(Vector3(lw, 0.05, 0.03), lx.call(lw * 0.5, lh * 0.52), rot)
	# dark backing so the louvres read as depth
	far.style(col.darkened(0.55), 0.9)
	_q(far, lx.call(lw * 0.5, lh * 0.5) + rot * Vector3(0, 0, -0.012), lw - 0.08, lh - 0.1, rot)
	# the slats (near band) — tilted quads
	near.style(col.lightened(0.06), 0.65)
	var tilt := Basis(Vector3.RIGHT, -0.75)
	var y := 0.11
	while y < lh - 0.08:
		if absf(y - lh * 0.52) > 0.05:
			_q(near, lx.call(lw * 0.5, y), lw - 0.09, 0.075, rot * tilt)
		y += 0.075

# ============================================================= balcony ===
func _balcony(cx: float, fy: float, ow: float, bay: float, skin: Color, trim: Color, alu: Color, shish: Color, rail: Color, bt: int, style: int) -> void:
	stats.balconies += 1
	var bw := minf(bay - 0.25, ow + 1.2)
	var dep := rng.randf_range(1.0, 1.35)
	var y0 := fy + 0.12
	var y1 := fy + 2.45
	var xl := cx - ow * 0.5
	var xr := cx + ow * 0.5
	# reveals + door glass deep in the opening
	far.style(skin.darkened(0.18), 0.9)
	_side(far, xl, y0, y1, GZ, PZ, 1)
	_side(far, xr, y0, y1, GZ, PZ, -1)
	_top(far, xl, xr, y1, GZ, PZ, -1)
	var lit := rng.randf() < 0.35
	if lit:
		far.style(Color(1.0, 0.84, 0.6), 0.1, 0.0, 0.3)
	else:
		far.style(Color(0.09, 0.11, 0.14), 0.06, 0.6)
	_qr(far, xl, y0, xr, y1, GZ)
	# balcony door + side window, aluminium
	mid.style(alu, 0.35, 0.5)
	var dw := minf(0.95, ow * 0.5)
	_qr(mid, xl, y0, xr, y0 + 0.08, GZ + 0.012)
	_qr(mid, xl, y1 - 0.06, xr, y1, GZ + 0.012)
	_qr(mid, xl, y0, xl + 0.06, y1, GZ + 0.012)
	_qr(mid, xr - 0.06, y0, xr, y1, GZ + 0.012)
	_qr(mid, xl + dw - 0.03, y0, xl + dw + 0.03, y1, GZ + 0.012)
	_qr(mid, xl + dw, y0 + 0.9, xr, y0 + 0.95, GZ + 0.012)    # window sill bar
	if rng.randf() < 0.6:
		var cc: Color = _pick(CURTAIN)
		mid.style(cc, 0.95, 0.0, 0.1 if lit else 0.0)
		_qr(mid, xl + 0.07, y0 + 0.1, xl + dw * 0.6, y1 - 0.08, GZ + 0.006)
	# door shutters
	if rng.randf() < 0.85:
		var st := rng.randf()
		if st < 0.5:
			_shutter(Vector3(xl - 0.02, y0, PZ + 0.03), dw * 0.5, y1 - y0, 0.0, -1.0, shish)
			_shutter(Vector3(xl + dw * 0.5, y0, PZ - 0.04), dw * 0.5, y1 - y0, 0.0, 1.0, shish)
		else:
			_shutter(Vector3(xl, y0, PZ - 0.04), dw * 0.5, y1 - y0, 0.0, 1.0, shish)
			_shutter(Vector3(xl + dw, y0, PZ - 0.04), dw * 0.5, y1 - y0, 0.0, -1.0, shish)
	# slab + soffit
	mid.style(trim if style != 1 else CONCRETE, 0.85)
	_bx(mid, bw, 0.18, dep, cx, fy + 0.03, PZ + dep * 0.5)
	if style == 3:
		# carved stone brackets under the slab
		for e in [-1.0, 1.0]:
			_bx(mid, 0.14, 0.42, 0.5, cx + e * (bw * 0.5 - 0.2), fy - 0.25, PZ + 0.25)
			_bx(mid, 0.14, 0.2, dep * 0.75, cx + e * (bw * 0.5 - 0.2), fy - 0.12, PZ + dep * 0.37)
	var ph := 1.05
	var front_z := PZ + dep - 0.05
	match bt:
		0:   # solid plaster parapet with coping
			mid.style(skin, 0.9)
			_bx(mid, bw, ph, 0.1, cx, fy + 0.12 + ph * 0.5, front_z)
			_bx(mid, 0.1, ph, dep - 0.1, cx - bw * 0.5 + 0.05, fy + 0.12 + ph * 0.5, PZ + dep * 0.5 - 0.05)
			_bx(mid, 0.1, ph, dep - 0.1, cx + bw * 0.5 - 0.05, fy + 0.12 + ph * 0.5, PZ + dep * 0.5 - 0.05)
			mid.style(trim, 0.7)
			_bx(mid, bw + 0.06, 0.06, 0.16, cx, fy + 0.15 + ph, front_z)
			# decorative recessed panel
			mid.style(skin.darkened(0.08), 0.9)
			_qr(mid, cx - bw * 0.35, fy + 0.35, cx + bw * 0.35, fy + 0.95, front_z + 0.052)
		1, 2:   # wrought iron (2 = on a low wall)
			var wall_h := 0.0
			if bt == 2:
				wall_h = 0.5
				mid.style(skin, 0.9)
				_bx(mid, bw, wall_h, 0.1, cx, fy + 0.12 + wall_h * 0.5, front_z)
				_bx(mid, 0.1, wall_h, dep - 0.1, cx - bw * 0.5 + 0.05, fy + 0.12 + wall_h * 0.5, PZ + dep * 0.5 - 0.05)
				_bx(mid, 0.1, wall_h, dep - 0.1, cx + bw * 0.5 - 0.05, fy + 0.12 + wall_h * 0.5, PZ + dep * 0.5 - 0.05)
			_railing(cx, fy + 0.12 + wall_h, bw, dep, ph - wall_h, front_z, rail)
		_:   # enclosed with aluminium + glass (closed balcony)
			mid.style(skin, 0.9)
			_bx(mid, bw, 0.95, 0.1, cx, fy + 0.12 + 0.475, front_z)
			far.style(Color(0.3, 0.36, 0.4), 0.05, 0.6)
			_qr(far, cx - bw * 0.5, fy + 1.07, cx + bw * 0.5, fy + FH - 0.2, front_z + 0.02)
			_side(far, cx - bw * 0.5, fy + 1.07, fy + FH - 0.2, PZ, front_z, -1)
			_side(far, cx + bw * 0.5, fy + 1.07, fy + FH - 0.2, PZ, front_z, 1)
			mid.style(alu, 0.35, 0.6)
			var n := maxi(int(bw / 0.8), 2)
			for i in n + 1:
				_bx(mid, 0.05, FH - 1.27, 0.06, cx - bw * 0.5 + i * bw / n, fy + 1.07 + (FH - 1.27) * 0.5, front_z + 0.04)
			_bx(mid, bw, 0.06, 0.08, cx, fy + 1.1, front_z + 0.04)
			_bx(mid, bw, 0.06, 0.08, cx, fy + FH - 0.22, front_z + 0.04)
			_bx(mid, bw, 0.05, 0.07, cx, fy + 2.2, front_z + 0.04)
			mid.style(skin.darkened(0.05), 0.9)
			_bx(mid, bw + 0.06, 0.2, dep + 0.04, cx, fy + FH - 0.1, PZ + dep * 0.5)   # roof slab of the enclosure
			if rng.randf() < 0.5:   # half-drawn curtain inside
				mid.style(_pick(CURTAIN), 0.95)
				_qr(mid, cx - bw * 0.45, fy + 1.2, cx - bw * 0.1, fy + FH - 0.3, front_z - 0.02)
			if rng.randf() < 0.4:
				_ac(cx + bw * 0.25, fy + 0.6, skin, front_z + 0.05)
			return
	_balcony_life(cx, fy + 0.21, bw, dep)

func _railing(cx: float, y: float, bw: float, dep: float, rh: float, fz: float, rail: Color) -> void:
	mid.style(rail, 0.45, 0.5)
	_bx(mid, bw, 0.05, 0.06, cx, y + rh, fz)                                  # hand rail
	_bx(mid, bw, 0.04, 0.04, cx, y + 0.06, fz)
	for e in [-1.0, 1.0]:
		_bx(mid, 0.05, 0.05, dep - 0.1, cx + e * (bw * 0.5 - 0.03), y + rh, PZ + dep * 0.5 - 0.05)
		_bx(mid, 0.05, rh, 0.05, cx + e * (bw * 0.5 - 0.03), y + rh * 0.5, fz)
	near.style(rail, 0.45, 0.5)
	var n := int(bw / 0.12)
	for i in n:
		var bxp := cx - bw * 0.5 + (i + 0.5) * bw / n
		_qr(near, bxp - 0.01, y + 0.06, bxp + 0.01, y + rh, fz)
	# decorative ring band (Egyptian wrought iron) — a row of small diamonds
	var dn := int(bw / 0.24)
	for i in dn:
		var dxp := cx - bw * 0.5 + (i + 0.5) * bw / dn
		_q(near, Vector3(dxp, y + rh - 0.18, fz + 0.012), 0.11, 0.11, Basis(Vector3.BACK, PI * 0.25))
	# sides
	var sn := int(dep / 0.14)
	for e in [-1.0, 1.0]:
		for i in sn:
			var zp := PZ + (i + 0.5) * (dep - 0.1) / sn
			_side(near, cx + e * (bw * 0.5 - 0.03), y + 0.06, y + rh, zp - 0.01, zp + 0.01, e)

## The things people keep on an Egyptian balcony.
func _balcony_life(cx: float, y: float, bw: float, dep: float) -> void:
	var r := rng.randf()
	var zc := PZ + dep * 0.5
	if r < 0.32:
		# clothes line between two arms, with laundry pegged on it
		near.style(Color(0.3, 0.3, 0.3), 0.5, 0.6)
		_bx(near, bw - 0.2, 0.012, 0.012, cx, y + 1.85, PZ + dep - 0.25)
		_bx(near, bw - 0.2, 0.012, 0.012, cx, y + 1.85, PZ + dep - 0.5)
		var lx := cx - bw * 0.5 + 0.25
		while lx < cx + bw * 0.5 - 0.3:
			var lwid := rng.randf_range(0.25, 0.55)
			var lh := rng.randf_range(0.3, 0.75)
			near.style(_pick(LAUNDRY), 0.95)
			_q(near, Vector3(lx + lwid * 0.5, y + 1.85 - lh * 0.5, PZ + dep - (0.25 if rng.randf() < 0.5 else 0.5)), lwid, lh)
			lx += lwid + rng.randf_range(0.05, 0.25)
	elif r < 0.55:
		# potted plants along the parapet
		for i in rng.randi_range(2, 4):
			var px := cx - bw * 0.4 + i * 0.45
			near.style(_pick([Color(0.6, 0.32, 0.18), Color(0.92, 0.92, 0.9), Color(0.2, 0.45, 0.25)]), 0.8)
			near.cyl(0.13, 0.28, Vector3(px, y + 0.14, PZ + dep - 0.3), 7, true)
			near.style(_pick([Color(0.18, 0.42, 0.15), Color(0.25, 0.5, 0.2), Color(0.15, 0.35, 0.12)]), 0.85)
			near.sphere(rng.randf_range(0.18, 0.3), Vector3(px, y + 0.48, PZ + dep - 0.3), 5)
	elif r < 0.68:
		# plastic chair + small table
		near.style(_pick([Color(0.95, 0.95, 0.93), Color(0.15, 0.4, 0.2), Color(0.7, 0.1, 0.1)]), 0.5)
		_bx(near, 0.44, 0.04, 0.42, cx - bw * 0.25, y + 0.44, zc)
		_bx(near, 0.44, 0.45, 0.04, cx - bw * 0.25, y + 0.7, zc - 0.2)
		for e in [-0.19, 0.19]:
			_bx(near, 0.035, 0.44, 0.035, cx - bw * 0.25 + e, y + 0.22, zc + 0.18)
			_bx(near, 0.035, 0.44, 0.035, cx - bw * 0.25 + e, y + 0.22, zc - 0.18)
		near.cyl(0.25, 0.03, Vector3(cx + bw * 0.1, y + 0.62, zc), 10, true)
		near.cyl(0.02, 0.6, Vector3(cx + bw * 0.1, y + 0.31, zc), 5, false)
	elif r < 0.78:
		# butane gas cylinder (أنبوبة) + a plastic water drum
		near.style(Color(0.15, 0.3, 0.6), 0.5, 0.3)
		near.cyl(0.15, 0.55, Vector3(cx + bw * 0.35, y + 0.28, zc - 0.2), 9, true)
		near.style(Color(0.3, 0.3, 0.3), 0.4, 0.8)
		near.cyl(0.04, 0.08, Vector3(cx + bw * 0.35, y + 0.6, zc - 0.2), 6, true)
		near.style(Color(0.2, 0.45, 0.75), 0.5)
		near.cyl(0.2, 0.6, Vector3(cx - bw * 0.35, y + 0.3, zc - 0.15), 9, true)
	elif r < 0.88:
		# satellite dish clamped to the railing
		_dish(near, Vector3(cx + bw * 0.3, y + 1.15, PZ + dep - 0.15), 0.32)
	# else: empty balcony

func _dish(k: Kit, p: Vector3, r: float) -> void:
	stats.dishes += 1
	k.style(Color(0.93, 0.93, 0.92), 0.5, 0.2)
	var rot := Basis(Vector3.UP, rng.randf_range(-0.6, 0.6)) * Basis(Vector3.RIGHT, PI * 0.5 + 0.35)
	k.lathe([Vector2(0.0, 0.08 * r / 0.4), Vector2(r * 0.5, 0.05 * r / 0.4), Vector2(r, 0.0)], p, 10, rot)
	k.lathe([Vector2(r, 0.0), Vector2(r * 0.5, 0.045 * r / 0.4), Vector2(0.0, 0.07 * r / 0.4)], p + rot * Vector3(0, -0.012, 0), 10, rot)
	k.style(Color(0.2, 0.2, 0.2), 0.5, 0.6)
	k.box(Vector3(0.02, 0.02, r * 1.2), p + rot * Vector3(0, r * 0.55, 0) , rot * Basis(Vector3.RIGHT, PI * 0.5))
	k.box(Vector3(0.07, 0.07, 0.09), p + rot * Vector3(0, r * 1.1, 0), rot)
	k.box(Vector3(0.04, 0.5, 0.04), p + Vector3(0, -0.25, -0.05))

func _ac(x: float, y: float, skin: Color, z := PZ + 0.18) -> void:
	stats.ac += 1
	mid.style(Color(0.9, 0.9, 0.88), 0.55, 0.1)
	_bx(mid, 0.82, 0.58, 0.3, x, y, z)
	near.style(Color(0.15, 0.15, 0.16), 0.7)
	near.cyl(0.21, 0.01, Vector3(x + 0.1, y, z + 0.152), 12, true, false, Basis(Vector3.RIGHT, PI * 0.5))
	near.style(Color(0.6, 0.6, 0.6), 0.4, 0.7)
	for a in 4:
		_q(near, Vector3(x + 0.1, y, z + 0.158), 0.4, 0.012, Basis(Vector3.BACK, a * PI * 0.25))
	mid.style(Color(0.3, 0.3, 0.32), 0.5, 0.6)
	_bx(mid, 0.04, 0.04, 0.36, x - 0.32, y - 0.31, z - 0.04)
	_bx(mid, 0.04, 0.04, 0.36, x + 0.32, y - 0.31, z - 0.04)
	# copper pipes + drain hose dripping down
	near.style(Color(0.72, 0.42, 0.22), 0.35, 0.9)
	_bx(near, 0.025, 0.5, 0.025, x - 0.36, y + 0.05, PZ + 0.02)
	near.style(Color(0.85, 0.85, 0.82), 0.7)
	_bx(near, 0.015, 0.9, 0.015, x + 0.3, y - 0.75, z - 0.1)

# ================================================================ roof ===
func _roof(s: Dictionary, w: float, top: float, style: int, x0: float, x1: float, ncols: int, bay: float) -> void:
	var dd: float = s.d
	var pz := -dd * 0.5
	# satellite dish forest along the front parapet (every flat has one)
	var nd := rng.randi_range(2, mini(3 + int(w / 3.0), 9))
	for i in nd:
		var dp := Vector3(rng.randf_range(x0 + 0.6, x1 - 0.6), top + 0.55, rng.randf_range(-2.8, -0.7))
		mid.style(Color(0.25, 0.25, 0.25), 0.5, 0.6)
		_bx(mid, 0.05, 0.9, 0.05, dp.x, top + 0.45, dp.z)
		_bx(mid, 0.5, 0.05, 0.05, dp.x, top + 0.03, dp.z)
		_dish(mid, dp + Vector3(0, 0.55, 0.04), rng.randf_range(0.32, 0.5))
	# exposed rebar on the frame columns of informal brick buildings (أشاير)
	if style == 1:
		near.style(Color(0.35, 0.2, 0.12), 0.8, 0.6)
		for c in ncols + 1:
			var cx := clampf(x0 + c * bay, x0 + 0.2, x1 - 0.2)
			for e in [Vector2(-0.08, -0.12), Vector2(0.08, -0.12), Vector2(-0.08, -0.3), Vector2(0.08, -0.3)]:
				var hh := rng.randf_range(0.6, 1.3)
				_bx(near, 0.022, hh, 0.022, cx + e.x, top + hh * 0.5, e.y, Basis(Vector3.BACK, rng.randf_range(-0.1, 0.1)))
		mid.style(CONCRETE, 0.9)
		for c in ncols + 1:
			var cx2 := clampf(x0 + c * bay, x0 + 0.2, x1 - 0.2)
			_bx(mid, 0.34, 0.25, 0.34, cx2, top + 0.12, -0.2)
	# pigeon tower (برج حمام) on some roofs — a real Cairo roof sight
	if rng.randf() < 0.07 and w > 9.0:
		stats.pigeon += 1
		var tx := rng.randf_range(x0 + 2.0, x1 - 2.0)
		var tz := pz
		mid.style(Color(0.42, 0.3, 0.18), 0.85)
		for e in [Vector2(-0.8, -0.8), Vector2(0.8, -0.8), Vector2(-0.8, 0.8), Vector2(0.8, 0.8)]:
			_bx(mid, 0.08, 3.4, 0.08, tx + e.x, top + 1.7, tz + e.y)
		mid.style(Color(0.55, 0.45, 0.32), 0.9)
		_bx(mid, 1.7, 1.4, 1.7, tx, top + 3.1, tz)
		mid.style(Color(0.2, 0.2, 0.2), 0.9)
		for i in 3:
			_bx(mid, 0.25, 0.22, 0.02, tx - 0.5 + i * 0.5, top + 3.2, tz + 0.86)
		mid.style(Color(0.62, 0.52, 0.36), 0.9)
		_bx(mid, 2.0, 0.08, 2.0, tx, top + 3.85, tz)
		_bx(mid, 1.3, 0.06, 1.3, tx, top + 4.1, tz)
		near.style(Color(0.4, 0.4, 0.4), 0.8)
		for k in 5:
			near.sphere(0.07, Vector3(tx - 0.6 + k * 0.3, top + 3.95, tz + 0.95), 4)
	# laundry on the roof on lower blocks
	if top < 26.0 and rng.randf() < 0.5:
		near.style(Color(0.3, 0.3, 0.3), 0.5, 0.6)
		var lz := rng.randf_range(-6.0, -3.5)
		_bx(near, minf(w - 2.0, 6.0), 0.012, 0.012, 0, top + 1.7, lz)
		for e in [-1.0, 1.0]:
			_bx(near, 0.04, 1.7, 0.04, e * minf(w - 2.0, 6.0) * 0.5, top + 0.85, lz)
		var lx := -minf(w - 2.0, 6.0) * 0.5 + 0.2
		while lx < minf(w - 2.0, 6.0) * 0.5 - 0.4:
			var lwid := rng.randf_range(0.3, 0.7)
			var lh := rng.randf_range(0.35, 0.9)
			near.style(_pick(LAUNDRY), 0.95)
			_q(near, Vector3(lx + lwid * 0.5, top + 1.7 - lh * 0.5, lz), lwid, lh)
			_q(near, Vector3(lx + lwid * 0.5, top + 1.7 - lh * 0.5, lz - 0.005), lwid, lh, Basis(Vector3.UP, PI))
			lx += lwid + 0.15
