extends RefCounted
## v17 landmark + street kit. Every landmark is generated into ONE KitMesh
## (one MeshInstance3D, one shared material, one ConcavePolygonShape3D), and
## street furniture is merged into one KitMesh per 200 m city chunk.

const Kit := preload("res://scripts/city_kit.gd")
const G := 0.15

var C: Node3D                  # the city
var chunks := {}               # Vector2i -> Kit (street kit, one mesh per chunk)
var stats := {"landmarks": 0, "street_chunks": 0, "verts": 0}

# palette (sRGB)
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

func setup(city: Node3D) -> void:
	C = city

func new_kit(o: Vector3, yaw: float) -> Kit:
	var k := Kit.new()
	k.frame(o, yaw)
	return k

func finish(k: Kit, name: String, vis := 0.0) -> MeshInstance3D:
	stats.landmarks += 1
	stats.verts += k.vertex_count()
	return k.instance(C, C._col, name, vis)

# ======================================================== GRAND MOSQUE ====
## Footprint W (x) by D (z) centred on o, front (+z local) faces the street.
func grand_mosque(o: Vector3, yaw: float, W: float, D: float) -> void:
	# v57: torn down and rebuilt from code, Ottoman-Egyptian silhouette
	# (Muhammad-Ali style): cascading domes, pencil minarets, rich stone
	# bands, star-tile mosaics, big portal. Baked into the city kit -- one
	# draw per material, so the detail costs nothing on weak phones.
	var k := new_kit(o, yaw)
	var plinth := 1.1
	var base := G + plinth
	var LEAD := Color(0.38, 0.42, 0.46)
	# --- plinth + wide ceremonial stairs
	k.style(STONE, 0.9)
	k.box(Vector3(W, plinth, D), Vector3(0, G + plinth * 0.5, 0), Basis(), true)
	k.style(MARBLE, 0.4)
	k.box(Vector3(W + 0.4, 0.14, D + 0.4), Vector3(0, base + 0.07, 0))
	for s in 6:
		k.style(MARBLE.darkened(0.04 * (s % 2)), 0.45)
		var sw := 16.0 - s * 0.5
		k.box(Vector3(sw, plinth / 6.0 * (s + 1), 0.5), Vector3(0, G + plinth / 12.0 * (s + 1), D * 0.5 + 0.5 * (6 - s) - 0.2), Basis(), true)
	# stair balustrades
	for sx in [-1.0, 1.0]:
		k.style(STONE, 0.8)
		k.beam(Vector3(sx * 8.2, G + 0.2, D * 0.5 + 3.0), Vector3(sx * 8.2, base + 0.5, D * 0.5 - 0.2), 0.35)
	# --- prayer hall
	var hall_d := D * 0.52
	var hall_z := -D * 0.5 + hall_d * 0.5
	var hall_h := 12.0
	k.style(SAND, 0.85)
	k.box(Vector3(W - 1.0, hall_h, hall_d), Vector3(0, base + hall_h * 0.5, hall_z), Basis(), true)
	# pilaster strips along the walls
	k.style(SAND.lightened(0.06), 0.8)
	var npil := int((W - 1.0) / 4.0)
	for i in npil + 1:
		var x := -(W - 1.0) * 0.5 + i * (W - 1.0) / npil
		k.box(Vector3(0.5, hall_h, 0.3), Vector3(x, base + hall_h * 0.5, hall_z - hall_d * 0.5 - 0.05), Basis(), true)
	# stone bands + double blue tile friezes with star mosaics
	k.style(STONE, 0.8)
	for yy in [1.0, hall_h * 0.55, hall_h - 2.2]:
		k.box(Vector3(W - 0.6, 0.4, hall_d + 0.3), Vector3(0, base + yy, hall_z))
	for yy in [hall_h * 0.55 + 1.1, hall_h - 1.2]:
		k.style(TILE_BLUE, 0.3, 0.1)
		k.box(Vector3(W - 0.8, 0.9, hall_d + 0.2), Vector3(0, base + yy, hall_z))
		# gold 8-star mosaic row set into the frieze
		var nstar := int((W - 1.0) / 1.6)
		for i in nstar:
			var x := -(W - 1.0) * 0.5 + (i + 0.5) * (W - 1.0) / nstar
			k.style(GOLD, 0.35, 0.85)
			k.extrude(Kit.star_poly(0.34, 0.15, 8), 0.05, Vector3(x, base + yy, hall_z + hall_d * 0.5 + 0.12))
	# cornice + crenellations
	k.style(MARBLE, 0.5)
	k.box(Vector3(W - 0.4, 0.45, hall_d + 0.6), Vector3(0, base + hall_h + 0.22, hall_z))
	_merlons(k, Vector3(-(W - 1.0) * 0.5, base + hall_h + 0.45, hall_z + hall_d * 0.5), Vector3(1, 0, 0), W - 1.0)
	_merlons(k, Vector3(-(W - 1.0) * 0.5, base + hall_h + 0.45, hall_z - hall_d * 0.5), Vector3(1, 0, 0), W - 1.0)
	_merlons(k, Vector3(-(W - 1.0) * 0.5, base + hall_h + 0.45, hall_z - hall_d * 0.5), Vector3(0, 0, 1), hall_d)
	_merlons(k, Vector3((W - 1.0) * 0.5, base + hall_h + 0.45, hall_z - hall_d * 0.5), Vector3(0, 0, 1), hall_d)
	# arched windows: lower tall row + upper paired row, colored glass
	var nside := int(hall_d / 4.0)
	for s in [-1.0, 1.0]:
		for i in nside:
			var z := hall_z - hall_d * 0.5 + (i + 0.5) * hall_d / nside
			var rot := Basis(Vector3.UP, s * PI * 0.5)
			_arch_window(k, Vector3(s * (W - 1.0) * 0.5, base + 1.8, z), rot, 1.6, 3.8)
			_arch_window(k, Vector3(s * (W - 1.0) * 0.5, base + 6.8, z), rot, 1.2, 2.6)
	var nback := int((W - 1.0) / 4.0)
	for i in nback:
		var x := -(W - 1.0) * 0.5 + (i + 0.5) * (W - 1.0) / nback
		_arch_window(k, Vector3(x, base + 1.8, hall_z - hall_d * 0.5), Basis(Vector3.UP, PI), 1.6, 3.8)
		_arch_window(k, Vector3(x, base + 6.8, hall_z - hall_d * 0.5), Basis(Vector3.UP, PI), 1.2, 2.6)
	# hall facade towards courtyard: grand arcade of 7 arches
	var hf := hall_z + hall_d * 0.5
	for i in 7:
		var x := -(W - 1.0) * 0.5 + (i + 0.5) * (W - 1.0) / 7.0
		_arch_window(k, Vector3(x, base + 0.0, hf), Basis(), 3.0, 7.0, true)
	# --- dome cascade: main dome + 4 semi domes + corner + eaves domes
	var dr := minf(W, hall_d) * 0.35
	var dy := base + hall_h + 0.45
	# tall windowed drum
	k.style(SAND, 0.8)
	k.lathe([Vector2(0, 0), Vector2(dr + 1.4, 0), Vector2(dr + 1.4, 1.2), Vector2(dr + 0.3, 1.2)], Vector3(0, dy, hall_z), 16)
	k.cyl(dr + 0.3, 4.2, Vector3(0, dy + 3.3, hall_z), 16, false)
	k.style(STONE, 0.7)
	k.cyl(dr + 0.6, 0.4, Vector3(0, dy + 5.4, hall_z), 16)
	for i in 16:
		var a := TAU * (i + 0.5) / 16.0
		var rot := Basis(Vector3.UP, -a + PI * 0.5)
		var p := Vector3(cos(a) * (dr + 0.3), dy + 2.0, hall_z + sin(a) * (dr + 0.3))
		k.style(Color(0.55, 0.75, 0.85), 0.1, 0.4, 0.15)
		k.extrude(Kit.arch_poly(0.85, 2.6, 0.3), 0.06, p, rot)
		k.style(MARBLE, 0.5)
		k.extrude(Kit.arch_poly(1.15, 2.85, 0.3), 0.03, p - rot * Vector3(0, 0.12, 0.0), rot)
	# 4 semi-domes hugging the drum (cascade silhouette)
	for i in 4:
		var a := TAU * i / 4.0 + PI * 0.25
		var p := Vector3(cos(a) * (dr + 0.9), dy - 0.3, hall_z + sin(a) * (dr + 0.9))
		k.style(SAND, 0.8)
		k.cyl(dr * 0.42, 1.6, p + Vector3(0, 0.8, 0), 12, false)
		k.style(DOME_GREEN, 0.32, 0.4)
		k.dome(dr * 0.45, p + Vector3(0, 1.6, 0), 16, 7, 0.2, 0.9)
		_finial(k, p + Vector3(0, 1.6 + dr * 0.45 * 0.9 + 0.4, 0), 0.5)
	# main dome: fuller onion + gold ribs + crescent finial
	k.style(DOME_GREEN, 0.32, 0.4)
	k.dome(dr + 0.3, Vector3(0, dy + 5.8, hall_z), 32, 14, 0.30, 1.05)
	_crescent_finial(k, Vector3(0, dy + 5.8 + (dr + 0.3) * 1.12, hall_z), 1.6)
	# corner domes + eaves domes along the roofline
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var p := Vector3(sx * ((W - 1.0) * 0.5 - 3.0), base + hall_h + 0.45, hall_z + sz * (hall_d * 0.5 - 3.0))
			k.style(SAND, 0.8)
			k.ngon_prism(2.5, 8, 1.8, p)
			k.style(DOME_GREEN, 0.32, 0.4)
			k.dome(2.3, p + Vector3(0, 1.8, 0), 16, 7, 0.35)
			_finial(k, p + Vector3(0, 1.8 + 2.7, 0), 0.55)
	var neave := int((W - 1.0) / 5.0)
	for i in neave:
		if absf(-(W - 1.0) * 0.5 + (i + 0.5) * (W - 1.0) / neave) < dr + 2.0: continue
		var x := -(W - 1.0) * 0.5 + (i + 0.5) * (W - 1.0) / neave
		var p := Vector3(x, base + hall_h + 0.45, hall_z + hall_d * 0.5 - 1.6)
		k.style(DOME_GREEN, 0.32, 0.4)
		k.dome(1.5, p, 12, 5, 0.25)
	# --- courtyard: patterned floor, riwaq arcades, fountain, palms
	var cz0 := hf
	var cz1 := D * 0.5 - 0.5
	var cd := cz1 - cz0
	var nx := int(W / 2.0)
	var nz := int(cd / 2.0)
	for ix in nx:
		for iz in nz:
			var light := (ix + iz) % 2 == 0
			k.style(MARBLE if light else Color(0.72, 0.66, 0.58), 0.35)
			k.box(Vector3(W / nx - 0.02, 0.02, cd / nz - 0.02), Vector3(-W * 0.5 + (ix + 0.5) * W / nx, base + 0.13, cz0 + (iz + 0.5) * cd / nz))
	var arc_d := 4.2
	_riwaq(k, Vector3(-W * 0.5 + 0.5, base, cz0), Vector3(0, 0, 1), cd - 0.5, arc_d, 1.0)
	_riwaq(k, Vector3(W * 0.5 - 0.5, base, cz1 - 0.5), Vector3(0, 0, -1), cd - 0.5, arc_d, 1.0)
	var gw := 10.0
	var side_l := (W - 1.0 - gw) * 0.5
	_riwaq(k, Vector3(W * 0.5 - 0.5, base, cz1), Vector3(-1, 0, 0), side_l, arc_d, 1.0)
	_riwaq(k, Vector3(-gw * 0.5, base, cz1), Vector3(-1, 0, 0), side_l, arc_d, 1.0)
	# --- monumental portal (pishtaq) with tiers + twin niches
	var gz := cz1 + 0.2
	var gh := 14.5
	k.style(SAND, 0.85)
	k.box(Vector3(gw + 2.4, gh, 3.4), Vector3(0, base + gh * 0.5, gz - 1.0), Basis(), false)
	k.style(STONE, 0.75)
	k.box(Vector3(gw + 2.8, 0.5, 3.8), Vector3(0, base + gh, gz - 1.0))
	_merlons(k, Vector3(-(gw + 2.4) * 0.5, base + gh + 0.25, gz + 0.7), Vector3(1, 0, 0), gw + 2.4)
	# flanking niches with small muqarnas hoods
	for sx in [-1.0, 1.0]:
		var nx2: float = sx * (gw * 0.5 + 0.6)
		k.style(TILE_BLUE, 0.3, 0.1)
		k.extrude(Kit.arch_poly(1.4, 4.2, 0.5), 0.06, Vector3(nx2, base + 1.0, gz + 0.75))
		k.style(MARBLE, 0.45)
		k.extrude(Kit.arch_poly(1.7, 4.5, 0.5), 0.03, Vector3(nx2, base + 0.85, gz + 0.72))
	# recessed portal: blue arch + marble arch + muqarnas tiers
	k.style(TILE_BLUE, 0.3, 0.1)
	k.extrude(Kit.arch_poly(gw - 1.2, gh - 2.0, 0.6, 14), 0.08, Vector3(0, base, gz + 0.72))
	k.style(MARBLE, 0.4)
	k.extrude(Kit.arch_poly(gw - 2.4, gh - 3.2, 0.6, 14), 0.08, Vector3(0, base, gz + 0.76))
	for t in 5:
		k.style(STONE.lightened(0.07 * t), 0.6)
		k.box(Vector3(gw - 3.0 - t * 0.85, 0.32, 0.55 + t * 0.14), Vector3(0, base + gh - 4.6 - t * 0.38, gz + 0.62))
	# doors: wood, gold studs, star plates, ring handles
	var dw := 3.8
	var dh := 6.4
	k.style(WOOD_D, 0.7)
	k.extrude(Kit.arch_poly(dw + 0.5, dh + 0.35, 0.5), 0.12, Vector3(0, base, gz + 0.8))
	k.style(WOOD, 0.65)
	k.extrude(Kit.arch_poly(dw, dh, 0.5), 0.14, Vector3(0, base, gz + 0.84))
	k.style(WOOD_D, 0.7)
	k.box(Vector3(0.08, dh - 0.6, 0.2), Vector3(0, base + (dh - 0.6) * 0.5, gz + 0.92))
	for sx in [-1.0, 1.0]:
		for row in 3:
			k.style(GOLD, 0.3, 0.9)
			k.extrude(Kit.star_poly(0.44, 0.2, 8), 0.04, Vector3(sx * dw * 0.25, base + 1.3 + row * 1.7, gz + 0.98))
		for row in 8:
			for col in 3:
				k.style(GOLD, 0.3, 0.9)
				k.box(Vector3(0.07, 0.07, 0.05), Vector3(sx * (0.3 + col * 0.55), base + 0.5 + row * 0.66, gz + 1.0))
		k.style(GOLD, 0.3, 0.9)
		k.cyl(0.15, 0.04, Vector3(sx * 0.32, base + 2.7, gz + 1.02), 10, true, false, Basis(Vector3.RIGHT, PI * 0.5))
	# portal lanterns
	for sx in [-1.0, 1.0]:
		var lp := Vector3(sx * (gw * 0.5 - 0.1), base + 4.6, gz + 0.9)
		k.style(IRON, 0.5, 0.6)
		k.box(Vector3(0.1, 0.1, 0.6), lp + Vector3(0, 0.6, -0.2))
		k.style(Color(1.0, 0.82, 0.5), 0.4, 0.0, 1.6)
		k.ngon_prism(0.22, 6, 0.6, lp + Vector3(0, -0.1, 0.1))
		k.style(IRON, 0.5, 0.6)
		k.cone(0.3, 0.0, 0.35, lp + Vector3(0, 0.5, 0.1), 6)
	# --- ablution fountain kiosk
	var fc := Vector3(0, base + 0.12, (cz0 + cz1) * 0.5)
	k.style(MARBLE, 0.35)
	k.ngon_prism(2.6, 8, 0.7, fc, true)
	k.style(Color(0.15, 0.45, 0.6), 0.05, 0.2)
	k.ngon_prism(2.3, 8, 0.05, fc + Vector3(0, 0.62, 0))
	k.style(MARBLE, 0.35)
	k.cyl(0.35, 1.4, fc + Vector3(0, 1.2, 0), 10)
	for i in 8:
		var a := TAU * i / 8.0
		k.style(MARBLE, 0.4)
		k.cyl(0.18, 3.8, fc + Vector3(cos(a) * 3.0, 1.9, sin(a) * 3.0), 8)
		var a2 := TAU * (i + 0.5) / 8.0
		k.style(MARBLE, 0.5)
		k.extrude(Kit.arch_poly(1.6, 2.4, 0.4), 0.1, fc + Vector3(cos(a2) * 3.0, 1.2, sin(a2) * 3.0), Basis(Vector3.UP, -a2 - PI * 0.5))
	k.style(SAND, 0.8)
	k.ngon_prism(3.5, 8, 0.6, fc + Vector3(0, 3.8, 0))
	k.style(DOME_GREEN, 0.32, 0.4)
	k.dome(3.1, fc + Vector3(0, 4.4, 0), 16, 7, 0.3)
	_crescent_finial(k, fc + Vector3(0, 4.4 + 3.5, 0), 0.7)
	# palms in the courtyard
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var pp := fc + Vector3(sx * W * 0.25, 0, sz * cd * 0.25)
			k.style(STONE, 0.8)
			k.box(Vector3(1.6, 0.6, 1.6), pp + Vector3(0, 0.3, 0))
			_palm(k, pp + Vector3(0, 0.6, 0), 6.5)
	# --- twin pencil minarets flanking the hall (Muhammad-Ali style)
	_pencil_minaret(k, Vector3((W - 1.0) * 0.5 - 1.6, base, hall_z - hall_d * 0.5 + 1.6), 1.0, LEAD)
	_pencil_minaret(k, Vector3(-(W - 1.0) * 0.5 + 1.6, base, hall_z - hall_d * 0.5 + 1.6), 1.0, LEAD)
	# name panel above the portal: layered Mamluk calligraphic panel --
	# gold rim + ivory border + navy field, star medallions, corbels, finials
	var pw := gw - 0.9
	var ph := 1.9
	var pcy := base + gh - 1.1
	k.style(GOLD, 0.3, 0.9)
	k.extrude(Kit.rrect_poly(pw + 0.26, ph + 0.26, 0.34), 0.10, Vector3(0, pcy, gz + 0.72))
	k.style(Color(0.92, 0.87, 0.74), 0.55)
	k.extrude(Kit.rrect_poly(pw + 0.02, ph + 0.02, 0.28), 0.13, Vector3(0, pcy, gz + 0.73))
	k.style(NAVY, 0.4)
	k.extrude(Kit.rrect_poly(pw - 0.36, ph - 0.36, 0.24), 0.17, Vector3(0, pcy, gz + 0.72))
	# gold star medallions flanking the calligraphy
	k.style(GOLD, 0.3, 0.9)
	for sx in [-1.0, 1.0]:
		k.extrude(Kit.star_poly(0.42, 0.18, 8), 0.05, Vector3(sx * (pw * 0.5 - 0.85), pcy, gz + 0.9))
	# corbels under the panel
	for sx in [-1.0, 1.0]:
		var bx: float = sx * pw * 0.3
		k.box(Vector3(0.36, 0.1, 0.2), Vector3(bx, pcy - ph * 0.5 - 0.06, gz + 0.78))
		k.box(Vector3(0.24, 0.1, 0.16), Vector3(bx, pcy - ph * 0.5 - 0.16, gz + 0.77))
	# crescent finial over the centre + corner finials
	k.style(GOLD, 0.3, 0.9)
	k.cyl(0.035, 0.3, Vector3(0, pcy + ph * 0.5 + 0.28, gz + 0.8), 6)
	k.extrude(Kit.crescent_poly(0.26), 0.05, Vector3(0, pcy + ph * 0.5 + 0.55, gz + 0.78))
	for sx in [-1.0, 1.0]:
		var fx: float = sx * (pw * 0.5 - 0.1)
		k.cyl(0.045, 0.16, Vector3(fx, pcy + ph * 0.5 + 0.2, gz + 0.8), 6)
		k.sphere(0.13, Vector3(fx, pcy + ph * 0.5 + 0.34, gz + 0.8), 8)
	var lbl: RefCounted = C._label("مسجد النور الكبير", o + Basis(Vector3.UP, yaw) * Vector3(0, pcy, gz + 0.96), 120, Color(0.98, 0.85, 0.45), yaw, false, 220.0)
	lbl.outline_size = 0
	finish(k, "GrandMosque")

func _crescent_finial(k: Kit, p: Vector3, s: float) -> void:
	k.style(GOLD, 0.3, 0.9)
	k.cyl(0.06 * s, 1.1 * s, p + Vector3(0, 0.45 * s, 0), 6)
	k.sphere(0.16 * s, p + Vector3(0, 1.0 * s, 0), 8)
	k.extrude(Kit.crescent_poly(0.55 * s), 0.1 * s, p + Vector3(0, 1.55 * s, 0))

func _pencil_minaret(k: Kit, p: Vector3, s: float, lead: Color) -> void:
	# square base with stone bands
	k.style(SAND, 0.85)
	k.box(Vector3(3.6, 8.0, 3.6) * s, p + Vector3(0, 4.0 * s, 0), Basis(), true)
	k.style(STONE, 0.75)
	for yy in [2.6, 5.2, 7.8]:
		k.box(Vector3(3.9, 0.3, 3.9) * s, p + Vector3(0, yy * s, 0))
	# octagonal transition
	k.style(SAND, 0.85)
	k.cone(2.4 * s, 1.35 * s, 2.2 * s, p + Vector3(0, 9.1 * s, 0), 8)
	# slender shaft
	k.style(SAND.lightened(0.04), 0.8)
	k.cyl(1.15 * s, 12.0 * s, p + Vector3(0, 16.2 * s, 0), 12)
	# two balconies with corbels + railings
	for b in 2:
		var by := (21.6 + b * 5.4) * s
		k.style(STONE, 0.7)
		k.cone(1.2 * s, 1.85 * s, 1.1 * s, p + Vector3(0, by - 0.55 * s, 0), 12)
		k.style(MARBLE, 0.45)
		k.cyl(1.85 * s, 0.28 * s, p + Vector3(0, by + 0.14 * s, 0), 12)
		for i in 12:
			var a := TAU * i / 12.0
			k.style(STONE, 0.7)
			k.cyl(0.06 * s, 0.85 * s, p + Vector3(cos(a) * 1.65 * s, by + 0.7 * s, sin(a) * 1.65 * s), 6)
		k.style(STONE, 0.7)
		k.cyl(1.68 * s, 0.1 * s, p + Vector3(0, by + 1.12 * s, 0), 12, false)
		if b == 0:
			k.style(SAND.lightened(0.04), 0.8)
			k.cyl(1.0 * s, 5.4 * s, p + Vector3(0, by + 2.85 * s, 0), 12)
	# upper shaft + lead cap + crescent
	k.style(SAND.lightened(0.04), 0.8)
	k.cyl(0.85 * s, 2.6 * s, p + Vector3(0, (27.0 + 1.3) * s, 0), 10)
	k.style(lead, 0.5, 0.6)
	k.cone(1.25 * s, 0.02 * s, 4.6 * s, p + Vector3(0, (28.3 + 2.3) * s, 0), 12)
	_crescent_finial(k, p + Vector3(0, (30.6 + 0.3) * s, 0), 0.85 * s)

func _minaret(k: Kit, p: Vector3, s := 1.0) -> void:
	k.style(SAND, 0.85)
	k.box(Vector3(4.2, 14.0 * s, 4.2) * Vector3(s, 1, s), p + Vector3(0, 7.0 * s, 0), Basis(), true)
	k.style(STONE, 0.75)
	for yy in [3.5, 7.5, 13.6]:
		k.box(Vector3(4.5 * s, 0.3, 4.5 * s), p + Vector3(0, yy * s, 0))
	# blind arch panels on the square base
	for face in 4:
		var rot := Basis(Vector3.UP, face * PI * 0.5)
		k.style(TILE_TEAL, 0.35, 0.1)
		k.extrude(Kit.arch_poly(1.4 * s, 3.2 * s, 0.5), 0.05, p + rot * Vector3(0, 8.6 * s, 2.1 * s), rot)
	# shaft 1 (octagonal)
	var y := 14.0 * s
	k.style(SAND, 0.85)
	k.ngon_prism(1.75 * s, 8, 12.0 * s, p + Vector3(0, y, 0), true)
	k.style(TILE_BLUE, 0.35, 0.1)
	k.ngon_prism(1.8 * s, 8, 0.8, p + Vector3(0, y + 9.0 * s, 0))
	y += 12.0 * s
	_minaret_balcony(k, p + Vector3(0, y, 0), 2.7 * s, 1.75 * s)
	# shaft 2
	y += 1.0
	k.style(SAND, 0.85)
	k.ngon_prism(1.4 * s, 8, 9.0 * s, p + Vector3(0, y, 0))
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		var rot := Basis(Vector3.UP, -a + PI * 0.5)
		k.style(GLASS, 0.1, 0.3)
		k.extrude(Kit.arch_poly(0.5 * s, 1.5 * s, 0.4), 0.04, p + Vector3(cos(a) * 1.3 * s, y + 4.0 * s, sin(a) * 1.3 * s), rot)
	y += 9.0 * s
	_minaret_balcony(k, p + Vector3(0, y, 0), 2.2 * s, 1.4 * s)
	# shaft 3 + pavilion (jawsaq) on 8 columns
	y += 1.0
	k.style(SAND, 0.85)
	k.ngon_prism(1.05 * s, 8, 4.5 * s, p + Vector3(0, y, 0))
	y += 4.5 * s
	_minaret_balcony(k, p + Vector3(0, y, 0), 1.7 * s, 1.05 * s)
	y += 1.0
	for i in 8:
		var a := TAU * i / 8.0
		k.style(MARBLE, 0.4)
		k.cyl(0.1 * s, 2.6 * s, p + Vector3(cos(a) * 0.9 * s, y + 1.3 * s, sin(a) * 0.9 * s), 6)
	k.style(Color(1.0, 0.85, 0.55), 0.4, 0.0, 1.2)
	k.ngon_prism(0.55 * s, 8, 2.2 * s, p + Vector3(0, y + 0.2, 0))
	y += 2.6 * s
	k.style(SAND, 0.8)
	k.ngon_prism(1.15 * s, 8, 0.4, p + Vector3(0, y, 0))
	k.style(DOME_GREEN, 0.35, 0.35)
	k.dome(1.05 * s, p + Vector3(0, y + 0.4, 0), 12, 7, 0.45, 1.4)
	_finial(k, p + Vector3(0, y + 0.4 + 2.0 * s, 0), 0.9 * s)
	C._col_cyl(1.8 * s, 30.0 * s, k.T * (p + Vector3(0, 29.0 * s, 0)))

func _minaret_balcony(k: Kit, p: Vector3, r: float, shaft_r: float) -> void:
	# corbelled underside (muqarnas tiers) + floor + railing + night lights
	for t in 3:
		k.style(STONE.lightened(0.05 * t), 0.7)
		k.lathe([Vector2(shaft_r + (r - shaft_r) * t / 3.0, -0.9 + t * 0.3), Vector2(shaft_r + (r - shaft_r) * (t + 1) / 3.0, -0.6 + t * 0.3)], p, 8)
	k.style(MARBLE, 0.5)
	k.ngon_prism(r, 8, 0.25, p + Vector3(0, -0.05, 0))
	k.style(IRON, 0.5, 0.6)
	var posts := 16
	for i in posts:
		var a := TAU * i / posts
		k.box(Vector3(0.06, 1.0, 0.06), p + Vector3(cos(a) * (r - 0.1), 0.7, sin(a) * (r - 0.1)))
	k.lathe([Vector2(r - 0.06, 1.15), Vector2(r - 0.06, 1.25)], p, 16, Basis(), false)
	k.lathe([Vector2(r - 0.14, 1.25), Vector2(r - 0.14, 1.15)], p, 16)
	k.style(Color(0.4, 1.0, 0.55), 0.4, 0.0, 1.4)
	k.lathe([Vector2(r + 0.02, -0.06), Vector2(r + 0.02, 0.06)], p, 16)

func _finial(k: Kit, p: Vector3, s: float) -> void:
	k.style(GOLD, 0.25, 0.95)
	k.cyl(0.07 * s, 1.0 * s, p + Vector3(0, 0.5 * s, 0), 8)
	k.sphere(0.22 * s, p + Vector3(0, 0.75 * s, 0), 10)
	k.sphere(0.16 * s, p + Vector3(0, 1.05 * s, 0), 10)
	# crescent, double sided (faces both ways)
	k.extrude(Kit.crescent_poly(0.42 * s), 0.06 * s, p + Vector3(0, 1.6 * s, -0.03 * s), Basis(Vector3.FORWARD, PI * 0.5))
	k.extrude(Kit.crescent_poly(0.42 * s), 0.06 * s, p + Vector3(0, 1.6 * s, -0.03 * s), Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.FORWARD, PI * 0.5))

func _merlons(k: Kit, a: Vector3, dir: Vector3, L: float) -> void:
	k.style(SAND.lightened(0.05), 0.85)
	var n := int(L / 1.2)
	for i in n:
		var p := a + dir * ((i + 0.5) * L / n)
		var rot := Basis(Vector3.UP, atan2(dir.x, dir.z) + PI * 0.5)
		k.box(Vector3(0.7, 0.6, 0.3), p + Vector3(0, 0.3, 0), rot)
		k.box(Vector3(0.4, 0.35, 0.3), p + Vector3(0, 0.77, 0), rot)
		k.box(Vector3(0.16, 0.2, 0.3), p + Vector3(0, 1.04, 0), rot)

## Arched window: frame (marble) + glass + sill + iron mashrabiya bars.
func _arch_window(k: Kit, p: Vector3, rot: Basis, w: float, h: float, door := false) -> void:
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

## Arcade (riwaq): columns with capitals, arches, back wall, flat roof,
## merlons and hanging lanterns. Starts at `a`, runs `L` along `dir`.
func _riwaq(k: Kit, a: Vector3, dir: Vector3, L: float, depth: float, side: float) -> void:
	var inward := Vector3(dir.z, 0, -dir.x) * side
	var rot := Basis(Vector3.UP, atan2(dir.x, dir.z) - PI * 0.5)
	var h := 5.2
	var bays := maxi(int(L / 3.2), 1)
	var bw := L / bays
	# back wall (outer wall of the mosque) + roof
	k.style(SAND, 0.85)
	k.box(Vector3(L, h + 0.8, 0.5), Vector3(0, 0, 0) + a + dir * (L * 0.5) - inward * 0.25 + Vector3(0, (h + 0.8) * 0.5, 0), rot, true)
	k.style(MARBLE, 0.5)
	k.box(Vector3(L, 0.45, depth + 0.4), a + dir * (L * 0.5) + inward * (depth * 0.5 - 0.3) + Vector3(0, h + 0.2, 0), rot)
	k.style(TILE_TEAL, 0.35, 0.1)
	k.box(Vector3(L, 0.5, 0.06), a + dir * (L * 0.5) + inward * (depth - 0.08) + Vector3(0, h - 0.2, 0), rot)
	# columns + arches on the courtyard side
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
		k.extrude(Kit.spandrel_poly(bw, h - 0.4, h - 0.5 - bw * 0.48), 0.4, p + Vector3(0, 0, 0) - inward * 0.2, arot)
		# lantern hanging in each bay
		k.style(IRON, 0.5, 0.6)
		k.box(Vector3(0.03, 0.9, 0.03), p - inward * 1.4 + Vector3(0, h - 1.1, 0))
		k.style(Color(1.0, 0.82, 0.5), 0.4, 0.0, 1.5)
		k.ngon_prism(0.16, 6, 0.4, p - inward * 1.4 + Vector3(0, h - 1.9, 0))
	_merlons(k, a - inward * 0.25 + Vector3(0, h + 0.8, 0), dir, L)

func _palm(k: Kit, p: Vector3, h: float) -> void:
	k.style(Color(0.4, 0.3, 0.2), 0.95)
	for t in 5:
		k.cyl(0.24 - t * 0.02, h / 5.0, p + Vector3(sin(t * 0.4) * 0.08, h / 5.0 * (t + 0.5), 0), 7, false)
	for i in 9:
		var a := TAU * i / 9.0
		k.style(Color(0.24, 0.45, 0.16).lightened(0.05 * (i % 3)), 0.9)
		var rot := Basis(Vector3.UP, -a) * Basis(Vector3.RIGHT, deg_to_rad(35.0 + (i % 2) * 15.0))
		k.box(Vector3(0.7, 0.06, 3.0), p + Vector3(0, h, 0) + Vector3(sin(-a), 0, cos(-a)) * -1.3 + Vector3(0, -0.4, 0), rot)

# ===================================================== POLICE UPGRADE ====
## Adds portico, glass security gate, blinking emergency light bars, roof
## helipad and an electronic sliding gate to the existing police station.
## Coordinates follow details._police (local frame o/yaw, half sizes hx/hz).
## v65: rebuilt from Seif's reference photos (Nov 29): real Egyptian police
## stations are BLUE-dominant -- blue aluminum cladding, a big blue portal
## with tall columns at the entrance, emblem discs, the name on a blue band,
## palms in front. No helipad, no plain white office slab.
func police_station(o: Vector3, yaw: float, hx: float, hz: float) -> void:
	var k := new_kit(o, yaw)
	var rot := Basis(Vector3.UP, yaw)
	var BLUEP := Color(0.07, 0.27, 0.62)
	var bw := hx * 2.0 - 14.0
	var fz := -hz + 19.0          # office front face (toward street)
	var floors := 3
	var fh := 3.6
	var top := G + floors * fh
	# main body: off-white block
	k.style(Color(0.92, 0.92, 0.93), 0.7)
	k.box(Vector3(bw, floors * fh, 14.0), Vector3(0, G + floors * fh * 0.5, fz - 7.0))
	# blue corner cladding towers, rising past the parapet
	for s in [-1.0, 1.0]:
		k.style(BLUEP, 0.55)
		k.box(Vector3(2.4, floors * fh + 1.0, 1.4), Vector3(s * (bw * 0.5 - 1.2), G + (floors * fh + 1.0) * 0.5, fz + 0.2))
		k.style(Color(0.9, 0.9, 0.92), 0.6)
		for fl in floors:
			k.box(Vector3(2.46, 0.28, 1.46), Vector3(s * (bw * 0.5 - 1.2), G + fl * fh + 0.6, fz + 0.2))
	# window bands per floor: dark glass strip framed in blue
	for fl in floors:
		var wy := G + fl * fh + fh * 0.55
		k.style(Color(0.16, 0.2, 0.26), 0.25, 0.6)
		k.box(Vector3(bw - 6.0, fh * 0.5, 0.12), Vector3(0, wy, fz + 0.02))
		k.style(BLUEP, 0.55)
		k.box(Vector3(bw - 5.9, 0.22, 0.16), Vector3(0, wy + fh * 0.27, fz + 0.02))
		k.box(Vector3(bw - 5.9, 0.22, 0.16), Vector3(0, wy - fh * 0.27, fz + 0.02))
		for i in 13:
			k.box(Vector3(0.14, fh * 0.5, 0.16), Vector3(-bw * 0.5 + 3.0 + i * (bw - 6.0) / 12.0, wy, fz + 0.02))
	# top sign band wrapped on all 4 faces + emblem discs on the front ends
	k.style(BLUEP, 0.5)
	k.box(Vector3(bw, 1.8, 0.5), Vector3(0, top + 0.9, fz + 0.1))
	k.box(Vector3(bw, 1.8, 0.5), Vector3(0, top + 0.9, fz - 14.35))
	k.box(Vector3(0.5, 1.8, 14.6), Vector3(bw * 0.5 + 0.05, top + 0.9, fz - 7.0))
	k.box(Vector3(0.5, 1.8, 14.6), Vector3(-bw * 0.5 - 0.05, top + 0.9, fz - 7.0))
	for s in [-1.0, 1.0]:
		k.style(Color(0.95, 0.95, 0.96), 0.4)
		k.cyl(1.05, 0.14, Vector3(s * (bw * 0.5 - 2.6), top + 0.9, fz + 0.4), 20, true, false, Basis(Vector3.RIGHT, PI * 0.5))
		k.style(Color(0.05, 0.05, 0.06), 0.4)
		k.cyl(0.7, 0.16, Vector3(s * (bw * 0.5 - 2.6), top + 0.9, fz + 0.4), 20, true, false, Basis(Vector3.RIGHT, PI * 0.5))
	# side walls: same blue-framed window bands so no wall is plain white
	for s in [-1.0, 1.0]:
		var sx: float = s * (bw * 0.5 + 0.02)
		for fl in floors:
			var wy := G + fl * fh + fh * 0.55
			k.style(Color(0.16, 0.2, 0.26), 0.25, 0.6)
			k.box(Vector3(0.12, fh * 0.5, 12.0), Vector3(sx, wy, fz - 7.0))
			k.style(BLUEP, 0.55)
			k.box(Vector3(0.16, 0.22, 12.1), Vector3(sx, wy + fh * 0.27, fz - 7.0))
			k.box(Vector3(0.16, 0.22, 12.1), Vector3(sx, wy - fh * 0.27, fz - 7.0))
			for i in 5:
				k.box(Vector3(0.16, fh * 0.5, 0.14), Vector3(sx, wy, fz - 12.0 + i * 2.5))
	# entrance portal (Giza reference): blue frame, 3 tall columns, white doors
	var pw := 19.0
	var ph := 13.4
	for s in [-1.0, 1.0]:
		k.style(BLUEP, 0.5)
		k.box(Vector3(1.4, ph, 1.8), Vector3(s * (pw * 0.5 - 0.7), G + ph * 0.5, fz + 1.0))
	k.style(BLUEP, 0.5)
	k.box(Vector3(pw, 1.2, 1.8), Vector3(0, G + ph - 0.6, fz + 1.0))
	for i in 3:
		var cx := -pw * 0.5 + 1.4 + (i + 1.0) * (pw - 2.8) / 4.0
		k.box(Vector3(0.7, ph - 1.2, 0.7), Vector3(cx, G + (ph - 1.2) * 0.5, fz + 1.0))
	# recessed dark vestibule + white double doors with gold studs
	k.style(Color(0.1, 0.12, 0.16), 0.6)
	k.box(Vector3(pw - 2.6, 4.6, 0.4), Vector3(0, G + 2.3, fz + 0.42))
	for s in [-1.0, 1.0]:
		k.style(Color(0.94, 0.94, 0.95), 0.35)
		k.box(Vector3(2.2, 3.6, 0.12), Vector3(s * 1.15, G + 1.8, fz + 0.66))
		for r in 4:
			for c in 3:
				k.style(Color(0.85, 0.68, 0.2), 0.3, 0.8)
				k.sphere(0.07, Vector3(s * (0.45 + c * 0.55), G + 0.7 + r * 0.75, fz + 0.74), 6)
	# black/gold emblem above the doors
	k.style(Color(0.06, 0.06, 0.07), 0.4)
	k.cyl(0.7, 0.1, Vector3(0, G + 4.4, fz + 0.66), 20, true, false, Basis(Vector3.RIGHT, PI * 0.5))
	k.style(Color(0.85, 0.68, 0.2), 0.35, 0.7)
	k.cyl(0.45, 0.12, Vector3(0, G + 4.4, fz + 0.66), 20, true, false, Basis(Vector3.RIGHT, PI * 0.5))
	# marble steps
	for s in 3:
		k.style(Color(0.88, 0.87, 0.85), 0.35)
		k.box(Vector3(pw, 0.15 * (3 - s), 0.5), Vector3(0, G + 0.075 * (3 - s), fz + 2.2 + s * 0.5))
	# roof parapet (blue roofline, per the references) + AC units
	k.style(BLUEP, 0.55)
	k.box(Vector3(bw + 0.2, 0.5, 14.2), Vector3(0, top + 0.25, fz - 7.0))
	k.style(Color(0.75, 0.76, 0.78), 0.6)
	for i in 4:
		k.box(Vector3(1.4, 0.9, 1.4), Vector3(-bw * 0.3 + i * bw * 0.2, top + 0.7, fz - 9.0))
	# detention yard palisade behind
	for i in 30:
		var x := -hx + 2.0 + i * ((hx * 2.0 - 4.0) / 29.0)
		k.style(IRON, 0.5, 0.6)
		k.box(Vector3(0.07, 2.6, 0.07), Vector3(x, G + 1.3, -hz + 3.0))
		k.cone(0.07, 0.0, 0.25, Vector3(x, G + 2.6, -hz + 3.0), 4)
	k.style(IRON, 0.5, 0.6)
	k.box(Vector3(hx * 2.0 - 4.0, 0.08, 0.08), Vector3(0, G + 2.3, -hz + 3.0))
	k.box(Vector3(hx * 2.0 - 4.0, 0.08, 0.08), Vector3(0, G + 0.3, -hz + 3.0))
	finish(k, "V48PoliceStation")
	# Arabic name on the sign band + palms flanking the entrance walkway
	var l: RefCounted = C._label("قسم شرطة السيدة زينب", o + rot * Vector3(0, top + 0.95, fz + 0.5), 105, Color(1, 1, 1), yaw, false, 150.0)
	l.outline_size = 0
	for i in 4:
		var px: float = (-bw * 0.5 + 6.0) if i < 2 else (bw * 0.5 - 6.0)
		var pz := -hz + 24.0 + (i % 2) * 3.0
		C._tree(o + rot * Vector3(px + (i % 2) * 2.0 * (1.0 if i < 2 else -1.0), 0, pz), true, 1.0)

func _ramp(k: Kit, p: Vector3, dir: Vector3, L: float, h: float) -> void:
	var rot := Basis(Vector3.UP, atan2(dir.x, dir.z))
	var slope := atan2(h, L)
	k.style(Color(0.72, 0.72, 0.7), 0.85)
	k.box(Vector3(1.6, 0.12, L / cos(slope)), p + rot * Vector3(0, h * 0.5, L * 0.5), rot * Basis(Vector3.RIGHT, slope), true)
	k.style(Color(0.8, 0.82, 0.85), 0.25, 0.9)
	for s in [-1.0, 1.0]:
		for t in 4:
			var z := L * t / 3.0
			k.box(Vector3(0.05, 0.95, 0.05), p + rot * Vector3(s * 0.8, h * (z / L) + 0.47, z))
		k.beam(p + rot * Vector3(s * 0.8, 0.95, 0), p + rot * Vector3(s * 0.8, h + 0.95, L), 0.06)
	# wheelchair pictogram
	k.style(Color(0.1, 0.3, 0.8), 0.5)
	k.box(Vector3(0.6, 0.02, 0.6), p + rot * Vector3(0, h + 0.08, L + 0.6))
	k.style(WHITE, 0.5)
	k.lathe([Vector2(0.16, 0.0), Vector2(0.2, 0.0)], p + rot * Vector3(0.05, h + 0.1, L + 0.55), 12)

# =================================================== HOSPITAL UPGRADE ====
func hospital(o: Vector3, yaw: float, hx: float, hz: float) -> void:
	var k := new_kit(o, yaw)
	var fz := -hz + 22.0
	# wheelchair ramps both sides of the main entrance
	_ramp(k, Vector3(-6.5, G, fz + 7.0), Vector3(0, 0, -1), 6.0, 0.3)
	_ramp(k, Vector3(6.5, G, fz + 7.0), Vector3(0, 0, -1), 6.0, 0.3)
	# automatic glass doors + canopy
	k.style(Color(0.2, 0.32, 0.4), 0.05, 0.6)
	k.box(Vector3(4.0, 2.8, 0.08), Vector3(0, G + 1.4, fz + 0.12))
	k.style(Color(0.85, 0.85, 0.88), 0.2, 0.9)
	k.box(Vector3(0.08, 2.8, 0.12), Vector3(0, G + 1.4, fz + 0.15))
	k.style(WHITE, 0.45)
	k.box(Vector3(10.0, 0.4, 4.0), Vector3(0, G + 3.8, fz + 2.0))
	for s in [-1.0, 1.0]:
		k.cyl(0.15, 3.6, Vector3(s * 4.6, G + 1.8, fz + 3.7), 8, false, true)
	# illuminated red cross totem at the gate
	var tp := Vector3(-9.0, G, hz - 2.0)
	k.style(WHITE, 0.4)
	k.box(Vector3(2.2, 6.0, 0.6), tp + Vector3(0, 3.0, 0), Basis(), true)
	k.style(Color(1.0, 0.05, 0.05), 0.3, 0.0, 2.5)
	k.box(Vector3(1.6, 0.5, 0.64), tp + Vector3(0, 4.6, 0))
	k.box(Vector3(0.5, 1.6, 0.64), tp + Vector3(0, 4.6, 0))
	# emergency drop-off bay markings under the ER canopy
	var er := Vector3(hx - 9.0, G + 0.02, 15.5)
	k.style(Color(0.95, 0.75, 0.1), 0.6)
	for s in [-1.0, 1.0]:
		k.box(Vector3(0.2, 0.02, 7.0), er + Vector3(s * 5.6, 0, 0))
	for t in 8:
		k.box(Vector3(11.0, 0.02, 0.25), er + Vector3(0, 0, -3.3 + t * 0.95), Basis(Vector3.UP, 0.6))
	k.style(Color(1.0, 0.1, 0.05), 0.3, 0.0, 2.6, 0.2)
	k.box(Vector3(11.5, 0.25, 0.2), Vector3(hx - 9.0, G + 4.6, 18.6))
	finish(k, "HospitalKit")

# ======================================================= STREET KIT =====
func chunk(p: Vector3) -> Kit:
	var ck := Vector2i(int(floor(p.x / 200.0)), int(floor(p.z / 200.0)))
	if not chunks.has(ck):
		var k := Kit.new()
		chunks[ck] = k
	return chunks[ck]

func street_kit() -> void:
	var L: Array = C.lines
	var NB: int = C.NB
	for i in NB + 1:
		for j in NB + 1:
			var I := Vector3(L[i], 0, L[j])
			for d in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
				var axis := "x" if absf(d.x) > 0.5 else "z"
				var along: float = C.hw(i) if axis == "x" else C.hw(j)
				var across: float = C.hw(j) if axis == "x" else C.hw(i)
				var outside: bool = (d.x > 0 and i == 0) or (d.x < 0 and i == NB) or (d.z > 0 and j == 0) or (d.z < 0 and j == NB)
				var r: Vector3 = d.cross(Vector3.UP)
				if outside:
					_stop_sign(I - d * (along + 1.0) + r * (across + 0.8), d)
					continue
				_signal_brace(I - d * (along + 1.2) + r * (across + 0.9) + Vector3(0, C.CURB_H, 0), r, across * 0.8)
				var li: int = j if axis == "x" else i
				if C.is_avenue(li):
					# lane arrows before the stop line (straight + right turn)
					var base_p: Vector3 = I - d * (along + 9.0)
					_arrow(base_p + r * 3.9 * 0.5 * -1.0 + r * 2.0, -d, false)
					_arrow(base_p + r * (C.hw(li) - 1.8), -d, true)
					if (i + j) % 2 == 0:
						_warning_sign(I - d * (along + 13.0) + r * (across + 0.8), d, "pedestrian")
	# storm drains along every road edge + no-parking signs mid block
	for rr in C.road_rects:
		var rect: Rect2 = rr
		var long_x := rect.size.x > rect.size.y
		var Lg := rect.size.x if long_x else rect.size.y
		if Lg < 30.0 or minf(rect.size.x, rect.size.y) > 30.0:
			continue
		var t := 8.0
		while t < Lg - 8.0:
			for s in [0.0, 1.0]:
				var p: Vector3
				if long_x:
					p = Vector3(rect.position.x + t, 0.02, rect.position.y + 0.35 + s * (rect.size.y - 0.7))
				else:
					p = Vector3(rect.position.x + 0.35 + s * (rect.size.x - 0.7), 0.02, rect.position.y + t)
				if not C._in_canal(p):
					_drain(p, long_x)
			t += 24.0
		var mid := rect.get_center()
		var side := Vector3(0, 0, rect.size.y * 0.5 + 1.2) if long_x else Vector3(rect.size.x * 0.5 + 1.2, 0, 0)
		var mp := Vector3(mid.x, C.CURB_H, mid.y) + side
		if not C._in_canal(mp):
			_no_parking(mp, Vector3(0, 0, -1) if long_x else Vector3(-1, 0, 0))

func flush_chunks() -> void:
	for ck in chunks.keys():
		var k: Kit = chunks[ck]
		stats.street_chunks += 1
		stats.verts += k.vertex_count()
		k.instance(C, C._col, "StreetKit_%d_%d" % [ck.x, ck.y], 180.0, false)
	chunks.clear()

func _drain(p: Vector3, along_x: bool) -> void:
	var k := chunk(p)
	var rot := Basis(Vector3.UP, 0.0 if along_x else PI * 0.5)
	k.style(Color(0.2, 0.2, 0.21), 0.5, 0.8)
	k.box(Vector3(1.0, 0.03, 0.45), p, rot)
	k.style(Color(0.03, 0.03, 0.03), 0.9)
	for i in 6:
		k.box(Vector3(0.07, 0.032, 0.36), p + rot * Vector3(-0.38 + i * 0.152, 0.002, 0), rot)

func _arrow(p: Vector3, dir: Vector3, right_turn: bool) -> void:
	var k := chunk(p)
	var rot := Basis(Vector3.UP, atan2(dir.x, dir.z)) * Basis(Vector3.RIGHT, -PI * 0.5)
	k.style(Color(0.94, 0.94, 0.9), 0.65)
	k.extrude(Kit.arrow_poly(4.5, 1.1), 0.012, p + Vector3(0, 0.024, 0), rot)
	if right_turn:
		var r := dir.cross(Vector3.UP)
		var rot2 := Basis(Vector3.UP, atan2(r.x, r.z)) * Basis(Vector3.RIGHT, -PI * 0.5)
		k.extrude(Kit.arrow_poly(1.8, 0.9), 0.012, p + dir * 2.0 + Vector3(0, 0.025, 0), rot2)

func _pole(k: Kit, p: Vector3, h: float) -> void:
	k.style(Color(0.62, 0.64, 0.66), 0.35, 0.8)
	k.cyl(0.045, h, p + Vector3(0, h * 0.5, 0), 6, false, true)

func _stop_sign(p: Vector3, d: Vector3) -> void:
	var k := chunk(p)
	p.y = C.CURB_H
	_pole(k, p, 2.6)
	var yaw := atan2(-d.x, -d.z)
	var rot := Basis(Vector3.UP, yaw)
	var face := rot * Vector3(0, 0, 1)
	var c := p + Vector3(0, 2.4, 0)
	# galvanised back, white border octagon, red face (Egyptian standard)
	k.style(Color(0.55, 0.57, 0.6), 0.4, 0.8)
	k.extrude(Kit.ngon_poly(0.43, 8, PI / 8.0), 0.024, c + face * 0.03, rot)
	k.style(WHITE, 0.35, 0.0, 0.35)
	k.extrude(Kit.ngon_poly(0.42, 8, PI / 8.0), 0.02, c + face * 0.048, rot)
	k.style(Color(0.78, 0.04, 0.04), 0.4, 0.0, 0.35)
	k.extrude(Kit.ngon_poly(0.375, 8, PI / 8.0), 0.016, c + face * 0.062, rot)
	# real lettering: قف over STOP
	var l1: RefCounted = C._label("قف", c + face * 0.082 + Vector3(0, 0.14, 0), 58, WHITE, yaw, false, 45.0)
	l1.outline_size = 0
	l1.glow = 0.4
	var l2: RefCounted = C._label("STOP", c + face * 0.082 + Vector3(0, -0.13, 0), 38, WHITE, yaw, false, 45.0)
	l2.outline_size = 0
	l2.glow = 0.4

## Rounded-corner equilateral triangle (Egyptian warning plates have them),
## centroid at origin, `up` false = give-way (point down).
static func _tri_poly(r: float, up: bool, cr: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var verts: Array[Vector2] = []
	for i in 3:
		var a := (PI * 0.5 if up else -PI * 0.5) + float(i) * TAU / 3.0
		verts.append(Vector2(cos(a), sin(a)) * r * (1.0 if up else -1.0) * (1.0 if up else -1.0))
	if not up:
		verts.reverse()
	for i in 3:
		var v0: Vector2 = verts[i]
		var vp: Vector2 = verts[(i + 2) % 3]
		var vn: Vector2 = verts[(i + 1) % 3]
		var t := cr * 1.73   # tangent length for 60-degree corners
		var pa: Vector2 = v0 + (vp - v0).normalized() * t
		var pb: Vector2 = v0 + (vn - v0).normalized() * t
		var cen: Vector2 = v0 + ((vp - v0).normalized() + (vn - v0).normalized()).normalized() * cr * 2.0
		if i > 0:
			pts.append(pa)
		else:
			pts.append(pa)
		var a0 := (pa - cen).angle()
		var a1 := (pb - cen).angle()
		var sweep := fposmod(a1 - a0 + PI, TAU) - PI
		for sg in range(1, 4):
			var aa := a0 + sweep * float(sg) / 4.0
			pts.append(cen + Vector2(cos(aa), sin(aa)) * cr)
		pts.append(pb)
	return pts

## Give-way: inverted red-bordered white triangle.
func _yield_sign(p: Vector3, d: Vector3) -> void:
	var k := chunk(p)
	p.y = C.CURB_H
	_pole(k, p, 2.5)
	var yaw := atan2(-d.x, -d.z)
	var rot := Basis(Vector3.UP, yaw)
	var face := rot * Vector3(0, 0, 1)
	var c := p + Vector3(0, 2.4, 0)
	k.style(Color(0.55, 0.57, 0.6), 0.4, 0.8)
	k.extrude(_tri_poly(0.56, false, 0.07), 0.024, c + face * 0.03, rot)
	k.style(Color(0.78, 0.04, 0.04), 0.4, 0.0, 0.35)
	k.extrude(_tri_poly(0.55, false, 0.07), 0.018, c + face * 0.048, rot)
	k.style(WHITE, 0.35, 0.0, 0.35)
	k.extrude(_tri_poly(0.4, false, 0.05), 0.014, c + face * 0.06, rot)

## Warning plate: white rounded triangle, red border, black pictogram.
## kind: bump | pedestrian | crossroads | bend
func _warning_sign(p: Vector3, d: Vector3, kind: String) -> void:
	var k := chunk(p)
	p.y = C.CURB_H
	_pole(k, p, 2.5)
	var yaw := atan2(-d.x, -d.z)
	var rot := Basis(Vector3.UP, yaw)
	var face := rot * Vector3(0, 0, 1)
	var c := p + Vector3(0, 2.42, 0)
	k.style(Color(0.55, 0.57, 0.6), 0.4, 0.8)
	k.extrude(_tri_poly(0.56, true, 0.08), 0.024, c + face * 0.03, rot)
	k.style(Color(0.78, 0.04, 0.04), 0.4, 0.0, 0.35)
	k.extrude(_tri_poly(0.55, true, 0.075), 0.018, c + face * 0.048, rot)
	k.style(WHITE, 0.35, 0.0, 0.35)
	k.extrude(_tri_poly(0.4, true, 0.055), 0.014, c + face * 0.06, rot)
	_picto(k, c + face * 0.075, rot, kind)

## Black pictograms for the warning plates (flat extrusions on the face).
func _picto(k: Kit, c: Vector3, rot: Basis, kind: String) -> void:
	k.style(Color(0.04, 0.04, 0.045), 0.55)
	match kind:
		"bump":
			var pts := PackedVector2Array()
			pts.append(Vector2(-0.26, -0.2))
			pts.append(Vector2(0.26, -0.2))
			pts.append(Vector2(0.26, -0.14))
			for i in range(9):
				var t := float(i) / 8.0
				pts.append(Vector2(0.15 - t * 0.3, -0.14 + 0.17 * sin(t * PI)))
			pts.append(Vector2(-0.26, -0.14))
			k.extrude(pts, 0.012, c, rot)
		"pedestrian":
			k.extrude(Kit.circle_poly(0.055, 10), 0.012, c + rot * Vector3(-0.03, 0.16, 0), rot)
			k.box(Vector3(0.08, 0.15, 0.012), c + rot * Vector3(-0.01, 0.02, 0), rot * Basis(Vector3.BACK, -0.15))
			k.box(Vector3(0.11, 0.04, 0.012), c + rot * Vector3(0.02, 0.0, 0), rot * Basis(Vector3.BACK, 0.55))
			k.box(Vector3(0.045, 0.16, 0.012), c + rot * Vector3(-0.065, -0.16, 0), rot * Basis(Vector3.BACK, 0.45))
			k.box(Vector3(0.045, 0.16, 0.012), c + rot * Vector3(0.05, -0.16, 0), rot * Basis(Vector3.BACK, -0.35))
		"crossroads":
			k.box(Vector3(0.09, 0.38, 0.012), c + rot * Vector3(0, -0.02, 0), rot)
			k.box(Vector3(0.34, 0.09, 0.012), c + rot * Vector3(0, 0.03, 0), rot)
		"bend":
			k.box(Vector3(0.085, 0.2, 0.012), c + rot * Vector3(-0.07, -0.13, 0), rot)
			k.box(Vector3(0.085, 0.24, 0.012), c + rot * Vector3(0.045, 0.06, 0), rot * Basis(Vector3.BACK, -0.8))
			k.extrude(Kit.ngon_poly(0.075, 3, PI * 0.5), 0.012, c + rot * Vector3(0.145, 0.19, 0), rot * Basis(Vector3.BACK, -0.8))

## Speed limit: white disc, red ring, black number.
func _speed_limit(p: Vector3, d: Vector3, n: int) -> void:
	var k := chunk(p)
	p.y = C.CURB_H
	_pole(k, p, 2.5)
	var yaw := atan2(-d.x, -d.z)
	var rot := Basis(Vector3.UP, yaw)
	var face := rot * Vector3(0, 0, 1)
	var c := p + Vector3(0, 2.4, 0)
	k.style(Color(0.55, 0.57, 0.6), 0.4, 0.8)
	k.extrude(Kit.circle_poly(0.36, 20), 0.024, c + face * 0.03, rot)
	k.style(Color(0.78, 0.04, 0.04), 0.4, 0.0, 0.35)
	k.extrude(Kit.circle_poly(0.35, 20), 0.018, c + face * 0.048, rot)
	k.style(WHITE, 0.35, 0.0, 0.35)
	k.extrude(Kit.circle_poly(0.265, 20), 0.014, c + face * 0.06, rot)
	var l: RefCounted = C._label(str(n), c + face * 0.08, 72, Color(0.03, 0.03, 0.03), yaw, false, 45.0)
	l.outline_size = 0
	l.glow = 0.2

func _no_parking(p: Vector3, face: Vector3) -> void:
	if C._blocked(p):
		return
	var k := chunk(p)
	_pole(k, p, 2.5)
	var rot := Basis(Vector3.UP, atan2(face.x, face.z))
	var c := p + Vector3(0, 2.35, 0) + rot * Vector3(0, 0, 0.05)
	k.style(Color(0.8, 0.05, 0.05), 0.4)
	k.extrude(Kit.circle_poly(0.32, 18), 0.02, c, rot)
	k.style(Color(0.05, 0.25, 0.7), 0.4)
	k.extrude(Kit.circle_poly(0.25, 18), 0.022, c + rot * Vector3(0, 0, 0.002), rot)
	k.style(Color(0.8, 0.05, 0.05), 0.4)
	k.box(Vector3(0.06, 0.55, 0.026), c + rot * Vector3(0, 0, 0.004), rot * Basis(Vector3.BACK, PI * 0.25))
	k.box(Vector3(0.06, 0.55, 0.026), c + rot * Vector3(0, 0, 0.004), rot * Basis(Vector3.BACK, -PI * 0.25))

func _street_name_sign(I: Vector3, i: int, j: int) -> void:
	var p: Vector3 = I + Vector3(-C.hw(i) - 1.6, C.CURB_H, -C.hw(j) - 1.6)
	if C._in_canal(p):
		return
	var k := chunk(p)
	_pole(k, p, 3.4)
	var names: Array = C.STREET_NAMES
	var en: Array = C.STREET_NAMES_EN
	for axis in 2:
		var rot := Basis(Vector3.UP, 0.0 if axis == 0 else PI * 0.5)
		var y := 3.2 - axis * 0.42
		var c := p + Vector3(0, y, 0)
		k.style(WHITE, 0.4)
		k.box(Vector3(1.7, 0.38, 0.04), c, rot)
		k.style(Color(0.05, 0.3, 0.62), 0.4)
		k.box(Vector3(1.62, 0.3, 0.05), c, rot)
		var idx := (j if axis == 0 else i) % names.size()
		for s in [1.0, -1.0]:
			var face := rot * Vector3(0, 0, s)
			var l1: RefCounted = C._label("ش %s" % names[idx], c + face * 0.035 + Vector3(0, 0.075, 0), 30, Color(1, 1, 1), atan2(face.x, face.z), false, 40.0)
			l1.outline_size = 0
			l1.glow = 0.4
			var l2: RefCounted = C._label("%s St" % en[idx], c + face * 0.035 + Vector3(0, -0.085, 0), 18, Color(1, 1, 1), atan2(face.x, face.z), false, 40.0)
			l2.outline_size = 0
			l2.glow = 0.4

## Curved steel brace between the signal pole and its mast arm.
func _signal_brace(pole: Vector3, r: Vector3, arm_len: float) -> void:
	var k := chunk(pole)
	k.style(Color(0.08, 0.09, 0.1), 0.5, 0.6)
	var R := 1.4
	var prev := pole + Vector3(0, 6.2 - R, 0)
	for t in range(1, 8):
		var a := PI * 0.5 * t / 7.0
		var q := pole + Vector3(0, 6.2 - R + sin(a) * R, 0) - r * ((1.0 - cos(a)) * R)
		k.beam(prev, q, 0.09)
		prev = q
	# pole cap, base plate + bolts, push-button box for pedestrians
	k.sphere(0.13, pole + Vector3(0, 6.45, 0), 8)
	k.cyl(0.3, 0.05, pole + Vector3(0, 0.03, 0), 10)
	k.style(Color(0.9, 0.75, 0.1), 0.5)
	k.box(Vector3(0.16, 0.26, 0.12), pole + Vector3(0, 1.1, 0) + r * 0.12)
	k.style(WHITE, 0.4)
	k.cyl(0.04, 0.02, pole + Vector3(0, 1.12, 0) + r * 0.19, 8, true, false, Basis(Vector3.RIGHT, PI * 0.5))
	# end-of-arm finial
	k.style(Color(0.08, 0.09, 0.1), 0.5, 0.6)
	k.sphere(0.08, pole + Vector3(0, 6.2, 0) - r * arm_len, 6)
