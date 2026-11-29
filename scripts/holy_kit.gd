extends RefCounted
## v57: shared builders for houses of worship, all procedural (no downloaded
## models). Two distinct styles so the city does not look copy-pasted:
##   * mamluk_mosque -- ablaq striped masonry, carved stone dome, tiered
##     Mamluk minaret (different from the Ottoman grand mosque in the old city)
##   * coptic_church -- twin bell towers, brick bands, dome + crosses
## Every building is drawn into ONE framed Kit (one mesh, one material) so
## the extra detail costs nothing at runtime on weak phones.

const Kit := preload("res://scripts/city_kit.gd")
const G := 0.15

const MARBLE := Color(0.93, 0.91, 0.86)
const SAND := Color(0.86, 0.79, 0.66)
const STONE := Color(0.74, 0.67, 0.55)
const TILE_BLUE := Color(0.1, 0.36, 0.55)
const TILE_TEAL := Color(0.12, 0.5, 0.5)
const DOME_GREEN := Color(0.2, 0.52, 0.45)
const GOLD := Color(0.9, 0.7, 0.25)
const WOOD := Color(0.42, 0.25, 0.12)
const WOOD_D := Color(0.28, 0.16, 0.08)
const GLASS := Color(0.1, 0.16, 0.2)
const IRON := Color(0.1, 0.1, 0.11)
const WHITE := Color(0.95, 0.95, 0.94)
const NAVY := Color(0.05, 0.12, 0.32)
const ABLAQ_RED := Color(0.55, 0.22, 0.14)
const ABLAQ_WHITE := Color(0.9, 0.87, 0.79)
const BRICK := Color(0.62, 0.3, 0.18)
const LEAD := Color(0.38, 0.42, 0.46)

# ============================================================ helpers ====
static func _finial(k: Kit, p: Vector3, s: float) -> void:
	k.style(GOLD, 0.25, 0.95)
	k.cyl(0.07 * s, 1.0 * s, p + Vector3(0, 0.5 * s, 0), 8)
	k.sphere(0.22 * s, p + Vector3(0, 0.75 * s, 0), 10)
	k.sphere(0.16 * s, p + Vector3(0, 1.05 * s, 0), 10)
	k.extrude(Kit.crescent_poly(0.42 * s), 0.06 * s, p + Vector3(0, 1.6 * s, -0.03 * s), Basis(Vector3.FORWARD, PI * 0.5))
	k.extrude(Kit.crescent_poly(0.42 * s), 0.06 * s, p + Vector3(0, 1.6 * s, -0.03 * s), Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.FORWARD, PI * 0.5))

static func _merlons(k: Kit, a: Vector3, dir: Vector3, L: float) -> void:
	k.style(SAND.lightened(0.05), 0.85)
	var n := int(L / 1.2)
	for i in n:
		var p := a + dir * ((i + 0.5) * L / n)
		var rot := Basis(Vector3.UP, atan2(dir.x, dir.z) + PI * 0.5)
		k.box(Vector3(0.7, 0.6, 0.3), p + Vector3(0, 0.3, 0), rot)
		k.box(Vector3(0.4, 0.35, 0.3), p + Vector3(0, 0.77, 0), rot)
		k.box(Vector3(0.16, 0.2, 0.3), p + Vector3(0, 1.04, 0), rot)

static func _arch_window(k: Kit, p: Vector3, rot: Basis, w: float, h: float, door := false) -> void:
	var out := rot * Vector3(0, 0, 1)
	k.style(MARBLE, 0.45)
	k.extrude(Kit.arch_poly(w + 0.5, h + 0.35, 0.5), 0.06, p + out * 0.02 + Vector3(0, -0.15 if not door else 0.0, 0), rot)
	k.style(WOOD_D if door else GLASS, 0.6 if door else 0.08, 0.0 if door else 0.4)
	k.extrude(Kit.arch_poly(w, h, 0.5), 0.06, p + out * 0.06, rot)
	if not door:
		k.style(STONE, 0.7)
		k.box(Vector3(w + 0.7, 0.14, 0.32), p + out * 0.16 + Vector3(0, -0.2, 0), rot)
		k.style(IRON, 0.5, 0.6)
		for i in 3:
			k.box(Vector3(0.04, h * 0.7, 0.04), p + out * 0.14 + rot * Vector3(-w * 0.25 + i * w * 0.25, h * 0.35, 0), rot)
		k.box(Vector3(w, 0.04, 0.04), p + out * 0.14 + Vector3(0, h * 0.4, 0), rot)
	else:
		k.style(GOLD, 0.3, 0.9)
		k.extrude(Kit.star_poly(0.35, 0.17), 0.03, p + out * 0.13 + Vector3(0, h * 0.62, 0), rot)

static func _riwaq(k: Kit, a: Vector3, dir: Vector3, L: float, depth: float, side: float) -> void:
	var inward := Vector3(dir.z, 0, -dir.x) * side
	var rot := Basis(Vector3.UP, atan2(dir.x, dir.z) - PI * 0.5)
	var h := 5.2
	var bays := maxi(int(L / 3.2), 1)
	var bw := L / bays
	k.style(SAND, 0.85)
	k.box(Vector3(L, h + 0.8, 0.5), a + dir * (L * 0.5) - inward * 0.25 + Vector3(0, (h + 0.8) * 0.5, 0), rot, true)
	k.style(MARBLE, 0.5)
	k.box(Vector3(L, 0.45, depth + 0.4), a + dir * (L * 0.5) + inward * (depth * 0.5 - 0.3) + Vector3(0, h + 0.2, 0), rot)
	k.style(TILE_TEAL, 0.35, 0.1)
	k.box(Vector3(L, 0.5, 0.06), a + dir * (L * 0.5) + inward * (depth - 0.08) + Vector3(0, h - 0.2, 0), rot)
	for i in bays + 1:
		var p := a + dir * (i * bw) + inward * (depth - 0.4)
		k.style(MARBLE, 0.35)
		k.box(Vector3(0.7, 0.4, 0.7), p + Vector3(0, 0.2, 0))
		k.cyl(0.24, h - 1.2, p + Vector3(0, 0.4 + (h - 1.2) * 0.5, 0), 10, false, true)
		k.style(STONE, 0.6)
		k.box(Vector3(0.7, 0.35, 0.7), p + Vector3(0, h - 0.65, 0))
	for i in bays:
		var p := a + dir * ((i + 0.5) * bw) + inward * (depth - 0.4)
		k.style(SAND.lightened(0.04), 0.85)
		var arot := Basis(Vector3.UP, atan2(inward.x, inward.z))
		k.extrude(Kit.spandrel_poly(bw, h - 0.4, h - 0.5 - bw * 0.48), 0.4, p - inward * 0.2, arot)
		k.style(IRON, 0.5, 0.6)
		k.box(Vector3(0.03, 0.9, 0.03), p - inward * 1.4 + Vector3(0, h - 1.1, 0))
		k.style(Color(1.0, 0.82, 0.5), 0.4, 0.0, 1.5)
		k.ngon_prism(0.16, 6, 0.4, p - inward * 1.4 + Vector3(0, h - 1.9, 0))
	_merlons(k, a - inward * 0.25 + Vector3(0, h + 0.8, 0), dir, L)

static func _palm(k: Kit, p: Vector3, h: float) -> void:
	k.style(Color(0.4, 0.3, 0.2), 0.95)
	for t in 5:
		k.cyl(0.24 - t * 0.02, h / 5.0, p + Vector3(sin(t * 0.4) * 0.08, h / 5.0 * (t + 0.5), 0), 7, false)
	for i in 9:
		var a := TAU * i / 9.0
		k.style(Color(0.24, 0.45, 0.16).lightened(0.05 * (i % 3)), 0.9)
		var rot := Basis(Vector3.UP, -a) * Basis(Vector3.RIGHT, deg_to_rad(35.0 + (i % 2) * 15.0))
		k.box(Vector3(0.7, 0.06, 3.0), p + Vector3(0, h, 0) + Vector3(sin(-a), 0, cos(-a)) * -1.3 + Vector3(0, -0.4, 0), rot)

static func _cross(k: Kit, p: Vector3, s: float, col := GOLD) -> void:
	# Coptic cross inside a thin ring
	k.style(col, 0.3, 0.85)
	k.box(Vector3(0.12 * s, 1.1 * s, 0.08 * s), p + Vector3(0, 0.55 * s, 0))
	k.box(Vector3(0.7 * s, 0.12 * s, 0.08 * s), p + Vector3(0, 0.78 * s, 0))
	for q in 4:
		var a := PI * 0.5 * q
		k.box(Vector3(0.16 * s, 0.16 * s, 0.07 * s), p + Vector3(cos(a) * 0.41 * s, 0.78 * s + sin(a) * 0.41 * s, 0))
	k.cyl(0.62 * s, 0.05 * s, p + Vector3(0, 0.72 * s, 0), 20, false, false, Basis(Vector3.RIGHT, PI * 0.5))

# ================================================= MAMLUK MOSQUE (v48) ===
## Footprint W (x) by D (z) centred on the kit frame origin, front +z.
static func mamluk_mosque(k: Kit, W: float, D: float) -> void:
	var plinth := 1.0
	var base := G + plinth
	k.style(STONE, 0.9)
	k.box(Vector3(W, plinth, D), Vector3(0, G + plinth * 0.5, 0), Basis(), true)
	k.style(MARBLE, 0.4)
	k.box(Vector3(W + 0.4, 0.14, D + 0.4), Vector3(0, base + 0.07, 0))
	for s in 5:
		k.style(ABLAQ_WHITE.darkened(0.05 * (s % 2)), 0.5)
		k.box(Vector3(14.0 - s * 0.55, plinth / 5.0 * (s + 1), 0.5), Vector3(0, G + plinth / 10.0 * (s + 1), D * 0.5 + 0.5 * (5 - s) - 0.2), Basis(), true)
	# --- prayer hall, ablaq striped walls
	var hall_d := D * 0.5
	var hall_z := -D * 0.5 + hall_d * 0.5
	var hall_h := 13.0
	var band := 1.45
	var nb := int(hall_h / band)
	for i in nb:
		k.style(ABLAQ_WHITE if i % 2 == 0 else ABLAQ_RED, 0.8)
		k.box(Vector3(W - 1.0, band + 0.02, hall_d), Vector3(0, base + (i + 0.5) * hall_h / nb, hall_z), Basis(), true)
	# corners + frames in plain stone (reads as dressed quoins)
	k.style(STONE, 0.8)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			k.box(Vector3(1.2, hall_h, 1.2), Vector3(sx * (W - 1.0) * 0.5, base + hall_h * 0.5, hall_z + sz * hall_d * 0.5), Basis(), true)
	# cornice + merlons
	k.style(MARBLE, 0.5)
	k.box(Vector3(W - 0.4, 0.45, hall_d + 0.6), Vector3(0, base + hall_h + 0.22, hall_z))
	_merlons(k, Vector3(-(W - 1.0) * 0.5, base + hall_h + 0.45, hall_z + hall_d * 0.5), Vector3(1, 0, 0), W - 1.0)
	_merlons(k, Vector3(-(W - 1.0) * 0.5, base + hall_h + 0.45, hall_z - hall_d * 0.5), Vector3(1, 0, 0), W - 1.0)
	_merlons(k, Vector3(-(W - 1.0) * 0.5, base + hall_h + 0.45, hall_z - hall_d * 0.5), Vector3(0, 0, 1), hall_d)
	_merlons(k, Vector3((W - 1.0) * 0.5, base + hall_h + 0.45, hall_z - hall_d * 0.5), Vector3(0, 0, 1), hall_d)
	# pointed-arch windows, two rows, striped arches
	var nside := int(hall_d / 4.0)
	for s in [-1.0, 1.0]:
		for i in nside:
			var z := hall_z - hall_d * 0.5 + (i + 0.5) * hall_d / nside
			var rot := Basis(Vector3.UP, s * PI * 0.5)
			_arch_window(k, Vector3(s * (W - 1.0) * 0.5, base + 1.9, z), rot, 1.5, 3.6)
			_arch_window(k, Vector3(s * (W - 1.0) * 0.5, base + 7.0, z), rot, 1.1, 2.4)
	var nback := int((W - 1.0) / 4.0)
	for i in nback:
		var x := -(W - 1.0) * 0.5 + (i + 0.5) * (W - 1.0) / nback
		_arch_window(k, Vector3(x, base + 1.9, hall_z - hall_d * 0.5), Basis(Vector3.UP, PI), 1.5, 3.6)
		_arch_window(k, Vector3(x, base + 7.0, hall_z - hall_d * 0.5), Basis(Vector3.UP, PI), 1.1, 2.4)
	# facade arcade towards the courtyard
	var hf := hall_z + hall_d * 0.5
	for i in 5:
		var x := -(W - 1.0) * 0.5 + (i + 0.5) * (W - 1.0) / 5.0
		_arch_window(k, Vector3(x, base + 0.0, hf), Basis(), 3.0, 6.6, true)
	# --- carved stone dome on high drum (Mamluk: stone, chevron ribs)
	var dr := minf(W, hall_d) * 0.33
	var dy := base + hall_h + 0.45
	k.style(SAND, 0.8)
	k.lathe([Vector2(0, 0), Vector2(dr + 1.3, 0), Vector2(dr + 1.3, 1.1), Vector2(dr + 0.25, 1.1)], Vector3(0, dy, hall_z), 16)
	k.cyl(dr + 0.25, 4.6, Vector3(0, dy + 3.4, hall_z), 16, false)
	k.style(STONE, 0.7)
	k.cyl(dr + 0.55, 0.4, Vector3(0, dy + 5.7, hall_z), 16)
	for i in 16:
		var a := TAU * (i + 0.5) / 16.0
		var rot := Basis(Vector3.UP, -a + PI * 0.5)
		var p := Vector3(cos(a) * (dr + 0.25), dy + 2.2, hall_z + sin(a) * (dr + 0.25))
		k.style(Color(0.55, 0.75, 0.85), 0.1, 0.4, 0.15)
		k.extrude(Kit.arch_poly(0.8, 2.4, 0.4), 0.06, p, rot)
		k.style(MARBLE, 0.5)
		k.extrude(Kit.arch_poly(1.05, 2.6, 0.4), 0.03, p - rot * Vector3(0, 0.1, 0.0), rot)
	# stone dome with zigzag (chevron) carving
	k.style(STONE.lightened(0.1), 0.65)
	k.dome(dr + 0.25, Vector3(0, dy + 5.9, hall_z), 32, 12, 0.18, 1.05)
	k.style(ABLAQ_RED.darkened(0.1), 0.7)
	var zig := []
	var zn := 24
	for i in zn + 1:
		var a := TAU * i / zn
		var rr := (dr + 0.3) * (0.82 if i % 2 == 0 else 0.55)
		var yy := dy + 5.9 + (dr + 0.3) * (0.42 if i % 2 == 0 else 0.78)
		zig.append(Vector3(cos(a) * rr, yy, hall_z + sin(a) * rr))
	for i in zn:
		k.beam(zig[i], zig[i + 1], 0.16)
	var zig2 := []
	for i in zn + 1:
		var a := TAU * i / zn + TAU / zn * 0.5
		var rr := (dr + 0.3) * (0.5 if i % 2 == 0 else 0.26)
		var yy := dy + 5.9 + (dr + 0.3) * (0.82 if i % 2 == 0 else 0.98)
		zig2.append(Vector3(cos(a) * rr, yy, hall_z + sin(a) * rr))
	for i in zn:
		k.beam(zig2[i], zig2[i + 1], 0.14)
	_finial(k, Vector3(0, dy + 5.9 + (dr + 0.25) * 1.05, hall_z), 1.3)
	# corner domes, plain stone
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var p := Vector3(sx * ((W - 1.0) * 0.5 - 2.8), base + hall_h + 0.45, hall_z + sz * (hall_d * 0.5 - 2.8))
			k.style(SAND, 0.8)
			k.ngon_prism(2.3, 8, 1.6, p)
			k.style(STONE.lightened(0.1), 0.65)
			k.dome(2.1, p + Vector3(0, 1.6, 0), 14, 6, 0.3)
			_finial(k, p + Vector3(0, 1.6 + 2.4, 0), 0.5)
	# --- courtyard
	var cz0 := hf
	var cz1 := D * 0.5 - 0.5
	var cd := cz1 - cz0
	var nx := int(W / 2.2)
	var nz := int(cd / 2.2)
	for ix in nx:
		for iz in nz:
			var light := (ix + iz) % 2 == 0
			k.style(ABLAQ_WHITE if light else Color(0.6, 0.5, 0.42), 0.4)
			k.box(Vector3(W / nx - 0.02, 0.02, cd / nz - 0.02), Vector3(-W * 0.5 + (ix + 0.5) * W / nx, base + 0.13, cz0 + (iz + 0.5) * cd / nz))
	var arc_d := 4.2
	_riwaq(k, Vector3(-W * 0.5 + 0.5, base, cz0), Vector3(0, 0, 1), cd - 0.5, arc_d, 1.0)
	_riwaq(k, Vector3(W * 0.5 - 0.5, base, cz1 - 0.5), Vector3(0, 0, -1), cd - 0.5, arc_d, 1.0)
	var gw := 10.0
	var side_l := (W - 1.0 - gw) * 0.5
	_riwaq(k, Vector3(W * 0.5 - 0.5, base, cz1), Vector3(-1, 0, 0), side_l, arc_d, 1.0)
	_riwaq(k, Vector3(-gw * 0.5, base, cz1), Vector3(-1, 0, 0), side_l, arc_d, 1.0)
	# --- Mamluk portal: high pishtaq, striped voussoirs, muqarnas hood
	var gz := cz1 + 0.2
	var gh := 16.0
	k.style(SAND, 0.85)
	k.box(Vector3(gw + 2.2, gh, 3.4), Vector3(0, base + gh * 0.5, gz - 1.0), Basis(), false)
	# ablaq bands on the portal
	for i in int(gh / 1.6):
		if i % 2 == 1:
			k.style(ABLAQ_RED, 0.75)
			k.box(Vector3(gw + 2.3, 0.75, 3.45), Vector3(0, base + (i + 0.5) * 1.6, gz - 1.0))
	k.style(STONE, 0.75)
	k.box(Vector3(gw + 2.6, 0.5, 3.8), Vector3(0, base + gh, gz - 1.0))
	_merlons(k, Vector3(-(gw + 2.2) * 0.5, base + gh + 0.25, gz + 0.7), Vector3(1, 0, 0), gw + 2.2)
	# striped recessed arch (alternating voussoir rings)
	k.style(ABLAQ_RED, 0.7)
	k.extrude(Kit.arch_poly(gw - 1.0, gh - 1.6, 0.65, 14), 0.07, Vector3(0, base, gz + 0.7))
	k.style(ABLAQ_WHITE, 0.6)
	k.extrude(Kit.arch_poly(gw - 1.8, gh - 2.4, 0.65, 14), 0.08, Vector3(0, base, gz + 0.74))
	k.style(TILE_BLUE, 0.3, 0.1)
	k.extrude(Kit.arch_poly(gw - 2.6, gh - 3.2, 0.65, 14), 0.08, Vector3(0, base, gz + 0.78))
	# muqarnas hood tiers
	for t in 5:
		k.style(STONE.lightened(0.07 * t), 0.6)
		k.box(Vector3(gw - 3.2 - t * 0.8, 0.3, 0.5 + t * 0.13), Vector3(0, base + gh - 4.8 - t * 0.36, gz + 0.66))
	# doors
	var dw := 3.8
	var dh := 6.2
	k.style(WOOD_D, 0.7)
	k.extrude(Kit.arch_poly(dw + 0.5, dh + 0.35, 0.55), 0.12, Vector3(0, base, gz + 0.84))
	k.style(WOOD, 0.65)
	k.extrude(Kit.arch_poly(dw, dh, 0.55), 0.14, Vector3(0, base, gz + 0.88))
	for sx in [-1.0, 1.0]:
		for row in 3:
			k.style(GOLD, 0.3, 0.9)
			k.extrude(Kit.star_poly(0.42, 0.19, 8), 0.04, Vector3(sx * dw * 0.25, base + 1.3 + row * 1.7, gz + 1.02))
		for row in 8:
			for col in 3:
				k.style(GOLD, 0.3, 0.9)
				k.box(Vector3(0.07, 0.07, 0.05), Vector3(sx * (0.3 + col * 0.55), base + 0.5 + row * 0.66, gz + 1.04))
	# lanterns
	for sx in [-1.0, 1.0]:
		var lp := Vector3(sx * (gw * 0.5 - 0.1), base + 4.6, gz + 0.9)
		k.style(IRON, 0.5, 0.6)
		k.box(Vector3(0.1, 0.1, 0.6), lp + Vector3(0, 0.6, -0.2))
		k.style(Color(1.0, 0.82, 0.5), 0.4, 0.0, 1.6)
		k.ngon_prism(0.22, 6, 0.6, lp + Vector3(0, -0.1, 0.1))
		k.style(IRON, 0.5, 0.6)
		k.cone(0.3, 0.0, 0.35, lp + Vector3(0, 0.5, 0.1), 6)
	# fountain kiosk
	var fc := Vector3(0, base + 0.12, (cz0 + cz1) * 0.5)
	k.style(MARBLE, 0.35)
	k.ngon_prism(2.6, 8, 0.7, fc, true)
	k.style(Color(0.15, 0.45, 0.6), 0.05, 0.2)
	k.ngon_prism(2.3, 8, 0.05, fc + Vector3(0, 0.62, 0))
	for i in 8:
		var a := TAU * i / 8.0
		k.style(MARBLE, 0.4)
		k.cyl(0.18, 3.6, fc + Vector3(cos(a) * 3.0, 1.8, sin(a) * 3.0), 8)
	k.style(SAND, 0.8)
	k.ngon_prism(3.4, 8, 0.6, fc + Vector3(0, 3.6, 0))
	k.style(STONE.lightened(0.1), 0.65)
	k.dome(3.0, fc + Vector3(0, 4.2, 0), 16, 7, 0.3)
	_finial(k, fc + Vector3(0, 4.2 + 3.4, 0), 0.6)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var pp := fc + Vector3(sx * W * 0.25, 0, sz * cd * 0.25)
			k.style(STONE, 0.8)
			k.box(Vector3(1.6, 0.6, 1.6), pp + Vector3(0, 0.3, 0))
			_palm(k, pp + Vector3(0, 0.6, 0), 6.5)
	# --- Mamluk minaret: square base, two octagonal tiers, round bulb
	_mamluk_minaret(k, Vector3(W * 0.5 - 3.0, base, D * 0.5 - 3.0), 1.0)
	_mamluk_minaret(k, Vector3(-W * 0.5 + 3.0, base, D * 0.5 - 3.0), 0.85)

static func _mamluk_minaret(k: Kit, p: Vector3, s: float) -> void:
	k.style(SAND, 0.85)
	k.box(Vector3(4.0, 9.0, 4.0) * s, p + Vector3(0, 4.5 * s, 0), Basis(), true)
	k.style(ABLAQ_RED, 0.75)
	for yy in [3.0, 6.0]:
		k.box(Vector3(4.1 * s, 0.7 * s, 4.1 * s), p + Vector3(0, yy * s, 0))
	# octagonal tier 1 with balcony
	k.style(SAND.lightened(0.03), 0.8)
	k.ngon_prism(1.7 * s, 8, 8.5 * s, p + Vector3(0, 9.0 * s, 0), true)
	_minaret_balcony(k, p + Vector3(0, 17.5 * s, 0), 2.1 * s)
	k.ngon_prism(1.4 * s, 8, 6.5 * s, p + Vector3(0, 17.9 * s, 0), true)
	_minaret_balcony(k, p + Vector3(0, 24.4 * s, 0), 1.8 * s)
	# round pavilion + bulb
	k.style(MARBLE, 0.5)
	k.cyl(1.15 * s, 2.4 * s, p + Vector3(0, 25.6 * s, 0), 10)
	for i in 8:
		var a := TAU * i / 8.0
		k.style(SAND, 0.8)
		k.cyl(0.12 * s, 2.4 * s, p + Vector3(cos(a) * 1.0 * s, 25.6 * s, sin(a) * 1.0 * s), 6)
	k.style(DOME_GREEN, 0.35, 0.4)
	k.dome(1.35 * s, p + Vector3(0, 26.8 * s, 0), 14, 6, 0.5)
	_finial(k, p + Vector3(0, 26.8 * s + 1.6 * s, 0), 0.6 * s)

static func _minaret_balcony(k: Kit, p: Vector3, r: float) -> void:
	k.style(STONE, 0.7)
	k.cone(r * 0.62, r, 1.0, p + Vector3(0, -0.5, 0), 12)
	k.style(MARBLE, 0.45)
	k.cyl(r, 0.26, p + Vector3(0, 0.13, 0), 12)
	for i in 12:
		var a := TAU * i / 12.0
		k.style(STONE, 0.7)
		k.cyl(0.055, 0.8, p + Vector3(cos(a) * (r - 0.18), 0.62, sin(a) * (r - 0.18)), 6)
	k.style(STONE, 0.7)
	k.cyl(r - 0.15, 0.09, p + Vector3(0, 1.02, 0), 12, false)

# ================================================= COPTIC CHURCH (v48) ===
## Basilica with twin bell towers, brick bands, central dome, crosses.
static func coptic_church(k: Kit, W: float, D: float) -> void:
	var base := G + 0.6
	# plinth + steps
	k.style(STONE, 0.85)
	k.box(Vector3(W * 0.9, 0.6, D * 0.85), Vector3(0, G + 0.3, 0), Basis(), true)
	for s in 3:
		k.style(MARBLE, 0.5)
		k.box(Vector3(7.0 - s * 0.5, 0.2 * (s + 1), 0.5), Vector3(0, G + 0.1 * (s + 1), D * 0.425 + 0.5 * (3 - s) - 0.2), Basis(), true)
	# nave
	var nw := W * 0.62
	var nd := D * 0.68
	var nh := 9.5
	var nz0 := -D * 0.06
	k.style(ABLAQ_WHITE, 0.85)
	k.box(Vector3(nw, nh, nd), Vector3(0, base + nh * 0.5, nz0), Basis(), true)
	# brick string courses
	k.style(BRICK, 0.8)
	for yy in [1.4, nh * 0.52, nh - 1.4]:
		k.box(Vector3(nw + 0.2, 0.55, nd + 0.2), Vector3(0, base + yy, nz0))
	# buttresses
	k.style(STONE, 0.85)
	var nbut := int(nd / 4.5)
	for s in [-1.0, 1.0]:
		for i in nbut + 1:
			var z := nz0 - nd * 0.5 + i * nd / nbut
			k.box(Vector3(0.7, nh * 0.72, 1.0), Vector3(s * nw * 0.5, base + nh * 0.36, z), Basis(), true)
	# round-arch windows with blue glass
	for s in [-1.0, 1.0]:
		for i in nbut:
			var z := nz0 - nd * 0.5 + (i + 0.5) * nd / nbut
			_church_window(k, Vector3(s * nw * 0.5, base + 2.2, z), Basis(Vector3.UP, s * PI * 0.5), 1.3, 4.2)
	var nback := int(nw / 4.0)
	for i in nback:
		var x := -nw * 0.5 + (i + 0.5) * nw / nback
		_church_window(k, Vector3(x, base + 2.2, nz0 - nd * 0.5), Basis(Vector3.UP, PI), 1.3, 4.2)
	# gable roof (red tile) over the nave
	var gable := PackedVector2Array([Vector2(-nw * 0.5 - 0.4, 0), Vector2(nw * 0.5 + 0.4, 0), Vector2(0, 2.6)])
	k.style(Color(0.55, 0.2, 0.12), 0.85)
	k.extrude(gable, nd, Vector3(0, base + nh, nz0 - nd * 0.5), Basis(), true)
	# gable cross on the front apex
	_cross(k, Vector3(0, base + nh + 3.2, nz0 + nd * 0.5 - 0.1), 0.9)
	# --- central dome on drum over the nave
	var dr := minf(nw, nd) * 0.3
	var dc := Vector3(0, base + nh + 1.2, nz0 - nd * 0.1)
	k.style(ABLAQ_WHITE, 0.8)
	k.cyl(dr + 0.4, 3.2, dc + Vector3(0, 1.6, 0), 14, false)
	k.style(STONE, 0.7)
	k.cyl(dr + 0.65, 0.35, dc + Vector3(0, 3.2, 0), 14)
	for i in 12:
		var a := TAU * (i + 0.5) / 12.0
		var rot := Basis(Vector3.UP, -a + PI * 0.5)
		k.style(Color(0.5, 0.7, 0.85), 0.1, 0.35, 0.1)
		k.extrude(Kit.arch_poly(0.7, 2.0), 0.06, dc + Vector3(cos(a) * (dr + 0.4), 0.6, sin(a) * (dr + 0.4)), rot)
	k.style(WHITE, 0.45)
	k.dome(dr + 0.4, dc + Vector3(0, 3.35, 0), 24, 9, 0.15, 1.0)
	_cross(k, dc + Vector3(0, 3.35 + (dr + 0.4) * 1.0, 0), 1.1)
	# --- twin bell towers at the front corners
	for sx in [-1.0, 1.0]:
		_bell_tower(k, Vector3(sx * (nw * 0.5 + 1.6), base, nz0 + nd * 0.5 - 1.6))
	# --- entrance portal: recessed arch + doors + icon + cross
	var fz := nz0 + nd * 0.5
	k.style(STONE, 0.8)
	k.box(Vector3(7.0, 8.6, 1.2), Vector3(0, base + 4.3, fz + 0.4), Basis(), true)
	k.style(MARBLE, 0.45)
	k.extrude(Kit.arch_poly(3.6, 6.4, 0.35), 0.1, Vector3(0, base, fz + 1.02))
	k.style(BRICK, 0.75)
	k.extrude(Kit.arch_poly(3.0, 5.8, 0.35), 0.08, Vector3(0, base, fz + 1.06))
	k.style(WOOD_D, 0.7)
	k.extrude(Kit.arch_poly(2.6, 5.4, 0.35), 0.14, Vector3(0, base, fz + 1.12))
	k.style(WOOD, 0.65)
	k.box(Vector3(0.06, 4.6, 0.16), Vector3(0, base + 2.4, fz + 1.18))
	# icon panel above the door
	k.style(NAVY, 0.4)
	k.box(Vector3(2.2, 1.5, 0.1), Vector3(0, base + 6.2, fz + 1.06))
	k.style(GOLD, 0.3, 0.9)
	_cross(k, Vector3(0, base + 5.7, fz + 1.14), 0.75)
	_cross(k, Vector3(0, base + 8.6, fz + 0.5), 1.2)
	# side rose window on the facade
	k.style(MARBLE, 0.45)
	k.cyl(1.5, 0.1, Vector3(0, base + nh + 0.9, fz + 0.06), 16, true, false, Basis(Vector3.RIGHT, PI * 0.5))
	k.style(Color(0.5, 0.7, 0.85), 0.1, 0.35, 0.12)
	k.cyl(1.2, 0.08, Vector3(0, base + nh + 0.9, fz + 0.10), 16, true, false, Basis(Vector3.RIGHT, PI * 0.5))
	k.style(GOLD, 0.3, 0.85)
	for i in 8:
		var a := TAU * i / 8.0
		k.beam(Vector3(cos(a) * 0.25, base + nh + 0.9 + sin(a) * 0.25, fz + 0.15), Vector3(cos(a) * 1.1, base + nh + 0.9 + sin(a) * 1.1, fz + 0.15), 0.07)

static func _church_window(k: Kit, p: Vector3, rot: Basis, w: float, h: float) -> void:
	var out := rot * Vector3(0, 0, 1)
	k.style(MARBLE, 0.45)
	k.extrude(Kit.arch_poly(w + 0.45, h + 0.3), 0.07, p + out * 0.02 + Vector3(0, -0.12, 0), rot)
	k.style(Color(0.35, 0.55, 0.75), 0.1, 0.4, 0.1)
	k.extrude(Kit.arch_poly(w, h), 0.07, p + out * 0.07, rot)
	k.style(STONE, 0.7)
	k.box(Vector3(w + 0.6, 0.15, 0.3), p + out * 0.15 + Vector3(0, -0.2, 0), rot)

static func _bell_tower(k: Kit, p: Vector3) -> void:
	var th := 15.0
	k.style(ABLAQ_WHITE, 0.85)
	k.box(Vector3(3.6, th, 3.6), p + Vector3(0, th * 0.5, 0), Basis(), true)
	k.style(BRICK, 0.8)
	for yy in [2.2, 6.6, 11.0]:
		k.box(Vector3(3.75, 0.55, 3.75), p + Vector3(0, yy, 0))
	# belfry: arched openings on all 4 faces
	for i in 4:
		var rot := Basis(Vector3.UP, i * PI * 0.5)
		k.style(Color(0.12, 0.1, 0.09), 0.9)
		k.extrude(Kit.arch_poly(1.5, 2.6, 0.4), 0.1, p + Vector3(0, th - 3.4, 0) + rot * Vector3(0, 0, 1.78), rot)
		k.style(MARBLE, 0.45)
		k.extrude(Kit.arch_poly(1.8, 2.9, 0.4), 0.05, p + Vector3(0, th - 3.55, 0) + rot * Vector3(0, 0, 1.76), rot)
	# bell
	k.style(GOLD, 0.35, 0.8)
	k.cone(0.5, 0.25, 0.8, p + Vector3(0, th - 2.2, 0), 10)
	# cornice + small dome + cross
	k.style(MARBLE, 0.5)
	k.box(Vector3(4.0, 0.4, 4.0), p + Vector3(0, th + 0.2, 0))
	k.style(WHITE, 0.5)
	k.dome(1.7, p + Vector3(0, th + 0.4, 0), 14, 6, 0.4)
	_cross(k, p + Vector3(0, th + 2.4, 0), 0.95)
