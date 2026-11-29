extends RefCounted
## v18 kit assets — every one is built with scripts/city_kit.gd (one shared
## vertex-colour material, merged meshes, concave/box colliders):
##   * Civil-defence fire station complex       fire_station()
##   * ARKAB fuel forecourt (canopy, 4 islands x 2 dual pumps, price pylon,
##     vacuum)                                    fuel_canopy(), price_pylon(), vacuum()
##   * Elevated flyover with smooth ramps         flyover()
##   * Canal corniche (sloped banks, wet line, promenade furniture)  corniche()
##   * Residential / commercial facade detail pass                  building_details()
##   * Physical traffic-sign library (plates, poles, rivets, raised glyphs)  road_sign()
## Static detail is batched into 200 m chunk kits (draw distance per class);
## anything that blinks does it in the kit shader (no extra nodes).
## Build-time only: the bake keeps the meshes, not this object.

const Kit := preload("res://scripts/city_kit.gd")
const LOBBY_V20 := true
const G := 0.15

# palette (sRGB, converted per vertex by Kit.style)
const BRICK := Color(0.56, 0.22, 0.15)
const BRICK_D := Color(0.42, 0.16, 0.11)
const CONC := Color(0.62, 0.62, 0.6)
const CONC_L := Color(0.74, 0.73, 0.7)
const CONC_D := Color(0.45, 0.45, 0.44)
const STEEL := Color(0.62, 0.64, 0.66)
const DSTEEL := Color(0.2, 0.21, 0.23)
const RED := Color(0.78, 0.07, 0.05)
const YEL := Color(0.95, 0.75, 0.08)
const BLACK := Color(0.05, 0.05, 0.05)
const WHITE := Color(0.95, 0.95, 0.94)
const GLASS := Color(0.08, 0.12, 0.16)
const BRASS := Color(0.85, 0.62, 0.28)
const ASPH := Color(0.16, 0.16, 0.17)
const BRAND := Color(0.95, 0.55, 0.08)
const GREEN := Color(0.18, 0.42, 0.18)
const WOOD := Color(0.48, 0.3, 0.16)
const GRANITE := Color(0.55, 0.53, 0.52)

var C: Node3D
var font: Font
var font_digits: Font
var chunks := {}            # Vector3i(cx, cz, vis) -> Kit
var stats := {"fire": 0, "fuel": 0, "flyover": 0, "corniche": 0, "buildings": 0, "signs": 0}

func setup(city: Node3D) -> void:
	C = city
	font = load("res://assets/fonts/Almarai-Bold.ttf")   # overlap-free outlines for TextMesh
	font_digits = font

func _kit(o: Vector3, yaw: float) -> Kit:
	var k := Kit.new()
	k.frame(o, yaw)
	return k

func _w(o: Vector3, yaw: float, p: Vector3) -> Vector3:
	return o + Basis(Vector3.UP, yaw) * p

## Per-chunk detail kit (static clutter; one draw call per chunk + range).
func chunk(p: Vector3, vis := 160) -> Kit:
	# v20: cell size follows the draw distance (range is measured to the
	# mesh bounds centre, a 200 m cell would hide short-range detail)
	var cs := clampf(vis * 0.5, 40.0, 200.0)
	var ck := Vector3i(int(floor(p.x / cs)), int(floor(p.z / cs)), vis)
	if not chunks.has(ck):
		chunks[ck] = Kit.new()
	return chunks[ck]

func flush() -> void:
	for ck in chunks.keys():
		var k: Kit = chunks[ck]
		k.T = Transform3D.IDENTITY
		k.instance(C, C._col, "V18Detail_%d_%d_%d" % [ck.x, ck.y, ck.z], float(ck.z), ck.z > 200)
	chunks.clear()

func _finish(k: Kit, name: String, vis := 0.0, shadow := true) -> MeshInstance3D:
	return k.instance(C, C._col, name, vis, shadow)

## Lit acrylic light box with raised letters (both lines optional).
func light_box(k: Kit, c: Vector3, rot: Basis, w: float, h: float, face: Color, ink: Color, line1: String, line2 := "", depth := 0.35, glow := 0.9) -> void:
	k.style(DSTEEL, 0.4, 0.7)
	k.box(Vector3(w + 0.12, h + 0.12, depth), c, rot)
	k.style(face, 0.25, 0.0, glow)
	k.box(Vector3(w, h, 0.03), c + rot * Vector3(0, 0, depth * 0.5 + 0.005), rot)
	k.style(ink, 0.4, 0.0, glow * 0.6)
	var f := rot * Vector3(0, 0, depth * 0.5 + 0.03)
	if line2 == "":
		k.text(line1, font, h * 0.42, c + f, rot, 0.025)
	else:
		k.text(line1, font, h * 0.3, c + f + rot * Vector3(0, h * 0.2, 0), rot, 0.025)
		k.text(line2, font, h * 0.22, c + f + rot * Vector3(0, -h * 0.24, 0), rot, 0.025)
	# mounting brackets
	k.style(STEEL, 0.35, 0.8)
	for s in [-1.0, 1.0]:
		k.box(Vector3(0.06, 0.06, 0.3), c + rot * Vector3(s * w * 0.35, -h * 0.5 - 0.06, -depth * 0.5 - 0.1), rot)

# ===================================================== FIRE STATION ====
## Local frame: +z = street front. Main block x[-17,17] z[-10,6].
func fire_station(o: Vector3, yaw: float, hx: float, hz: float) -> void:
	stats.fire += 1
	var k := _kit(o, yaw)          # shell (far)
	var d := _kit(o, yaw)          # details (near)
	var rb := Basis(Vector3.UP, yaw)
	var top := G + 8.4
	# ---- shell: brick body, concrete plinth / floor band / coping
	k.style(CONC_D, 0.9)
	k.box(Vector3(34.4, 0.5, 16.4), Vector3(0, G + 0.25, -2))
	k.style(Color(0.93, 0.92, 0.89), 0.85)
	k.box(Vector3(34, 7.9, 16), Vector3(0, G + 0.5 + 3.95, -2))
	# v65: bold red wrap stripes (Seif's reference: red/white striped station)
	k.style(Color(0.72, 0.08, 0.05), 0.6)
	k.box(Vector3(34.15, 1.3, 15.9), Vector3(0, G + 2.2, -2.05))
	k.box(Vector3(34.15, 1.3, 15.9), Vector3(0, G + 6.4, -2.05))
	k.style(CONC, 0.85)
	k.box(Vector3(34.3, 0.5, 16.3), Vector3(0, G + 5.05, -2))            # floor band
	k.box(Vector3(34.5, 0.3, 16.5), Vector3(0, top + 0.65, -2))          # coping
	k.style(Color(0.72, 0.08, 0.05), 0.7)
	k.box(Vector3(34.1, 0.5, 16.1), Vector3(0, top + 0.25, -2))          # parapet
	k.style(CONC_D, 0.95)
	k.box(Vector3(33.4, 0.05, 15.4), Vector3(0, top + 0.03, -2))         # roof membrane
	C._col_box(Vector3(34.4, 9.2, 16.4), _w(o, yaw, Vector3(0, G + 4.6, -2)), yaw)
	# brick mortar courses (subtle darker lines on the front and sides)
	d.style(BRICK_D, 0.95)
	for r in 12:
		var y := G + 5.5 + r * 0.24
		d.box(Vector3(34.02, 0.025, 0.02), Vector3(0, y, 6.0))
	# ---- three appliance bays with sectional doors
	for bi in 3:
		var x := -12.0 + bi * 8.0
		k.style(CONC, 0.85)
		for s in [-1.0, 1.0]:
			k.box(Vector3(0.8, 4.8, 0.4), Vector3(x + s * 3.6, G + 2.4, 6.1))   # piers
		k.box(Vector3(8.0, 0.45, 0.4), Vector3(x, G + 4.6, 6.1))                # lintel
		# door: dark backing + 8 ribbed red slats + glazed top row
		d.style(BLACK, 0.8)
		d.box(Vector3(6.4, 4.4, 0.05), Vector3(x, G + 2.2, 6.0))
		for r in 8:
			d.style(RED, 0.4, 0.5)
			d.box(Vector3(6.3, 0.42, 0.06), Vector3(x, G + 0.23 + r * 0.45, 6.06))
			d.style(Color(0.6, 0.05, 0.04), 0.5, 0.5)
			d.box(Vector3(6.3, 0.04, 0.07), Vector3(x, G + 0.23 + r * 0.45 + 0.12, 6.08))
		d.style(GLASS, 0.1, 0.4)
		d.box(Vector3(6.3, 0.62, 0.05), Vector3(x, G + 3.95, 6.06))
		d.style(RED, 0.4, 0.5)
		for m in 5:
			d.box(Vector3(0.06, 0.62, 0.07), Vector3(x - 3.15 + m * 1.575, G + 3.95, 6.08))
		d.box(Vector3(6.3, 0.06, 0.07), Vector3(x, G + 4.27, 6.08))
		# side guide rails, handle, bottom seal, door motor + conduit
		d.style(STEEL, 0.35, 0.8)
		for s in [-1.0, 1.0]:
			d.box(Vector3(0.08, 4.4, 0.1), Vector3(x + s * 3.22, G + 2.2, 6.12))
		d.box(Vector3(0.4, 0.05, 0.06), Vector3(x, G + 1.0, 6.12))
		d.style(BLACK, 0.9)
		d.box(Vector3(6.3, 0.05, 0.08), Vector3(x, G + 0.03, 6.08))
		d.style(Color(0.5, 0.52, 0.55), 0.5, 0.6)
		d.box(Vector3(0.55, 0.38, 0.35), Vector3(x + 2.9, G + 5.0 - 0.02, 6.5))
		d.cyl(0.03, 0.9, Vector3(x + 3.3, G + 4.5, 6.35), 6)
		# bay number plate (raised white digits on red) + amber warning beacon
		d.style(RED, 0.5, 0.2)
		d.box(Vector3(0.6, 0.5, 0.04), Vector3(x - 2.6, G + 4.6, 6.32))
		d.style(WHITE, 0.4, 0.0, 0.4)
		d.text(str(bi + 1), font_digits, 0.3, Vector3(x - 2.6, G + 4.6, 6.35), Basis(), 0.02)
		d.style(Color(1.0, 0.45, 0.05), 0.2, 0.0, 2.5, 0.15 + bi * 0.3)
		d.cyl(0.11, 0.18, Vector3(x + 2.0, G + 5.0, 6.55), 10)
	# ---- watch room / lobby (double height glass, brass slide pole inside)
	k.style(CONC, 0.85)
	k.box(Vector3(0.6, 8.4, 0.5), Vector3(7.8, G + 4.2, 6.1))
	k.box(Vector3(0.6, 8.4, 0.5), Vector3(16.8, G + 4.2, 6.1))
	d.style(Color(0.3, 0.3, 0.3), 0.9)
	d.box(Vector3(8.4, 0.05, 3.8), Vector3(12.3, G + 0.03, 4.0))            # floor
	d.style(CONC_L, 0.8)
	d.box(Vector3(8.4, 0.25, 3.8), Vector3(12.3, G + 4.6, 4.0))             # mezzanine
	d.style(Color(0.9, 0.85, 0.7), 0.6, 0.0, 1.2)
	d.box(Vector3(6.0, 0.04, 0.3), Vector3(12.3, G + 4.45, 4.0))            # warm ceiling light
	d.box(Vector3(6.0, 0.04, 0.3), Vector3(12.3, G + 8.0, 4.0))
	d.style(BRASS, 0.2, 1.0)
	d.cyl(0.05, 8.0, Vector3(13.5, G + 4.0, 4.4), 10)                       # slide pole
	d.cyl(0.35, 0.06, Vector3(13.5, G + 4.62, 4.4), 14)                     # hole collar
	d.style(RED, 0.7)
	d.cyl(0.6, 0.12, Vector3(13.5, G + 0.06, 4.4), 14)                      # landing mat
	for i in 6:                                                              # turnout lockers
		d.style(RED, 0.5, 0.3)
		d.box(Vector3(0.55, 1.9, 0.5), Vector3(9.0 + i * 0.6, G + 0.95, 2.4))
		d.style(YEL, 0.5)
		d.sphere(0.13, Vector3(9.0 + i * 0.6, G + 2.1, 2.55), 8)            # helmets
	# glass front (opaque-tinted panes from the kit + aluminium mullions)
	for x in [9.0, 11.2, 13.4, 15.6]:
		d.style(DSTEEL, 0.4, 0.7)
		d.box(Vector3(0.07, 8.0, 0.1), Vector3(x - 1.1, G + 4.2, 6.18))
	d.box(Vector3(9.0, 0.08, 0.1), Vector3(12.3, G + 4.6, 6.18))
	d.box(Vector3(9.0, 0.08, 0.1), Vector3(12.3, G + 8.2, 6.18))
	# entrance door + steps + small canopy
	d.style(CONC_L, 0.7)
	for st in 2:
		d.box(Vector3(3.0, 0.14, 0.6 - st * 0.3), Vector3(12.3, G + 0.07 + st * 0.14, 6.6 - st * 0.15))
	d.style(STEEL, 0.3, 0.8)
	d.box(Vector3(3.6, 0.12, 1.6), Vector3(12.3, G + 3.0, 6.9))
	for s in [-1.0, 1.0]:
		d.beam(Vector3(12.3 + s * 1.7, G + 3.0, 7.6), Vector3(12.3 + s * 1.7, G + 4.2, 6.3), 0.05)
	# ---- upper floor: tall dark windows with metal frames + sills
	for wi in 12:
		var x := -16.0 + wi * 2.05
		if x > 7.2:
			break
		d.style(DSTEEL, 0.4, 0.7)
		d.box(Vector3(1.05, 2.45, 0.08), Vector3(x + 0.5, G + 6.7, 6.03))
		d.style(GLASS, 0.08, 0.5)
		d.box(Vector3(0.88, 2.28, 0.04), Vector3(x + 0.5, G + 6.7, 6.08))
		d.style(DSTEEL, 0.4, 0.7)
		d.box(Vector3(0.88, 0.05, 0.06), Vector3(x + 0.5, G + 7.3, 6.1))
		d.style(CONC_L, 0.8)
		d.box(Vector3(1.25, 0.08, 0.22), Vector3(x + 0.5, G + 5.45, 6.12))
	# side & back windows (same type, fewer)
	for wi in 6:
		for s in [-1.0, 1.0]:
			var z := -8.0 + wi * 2.6
			d.style(DSTEEL, 0.4, 0.7)
			d.box(Vector3(0.08, 2.45, 1.05), Vector3(s * 17.03, G + 6.7, z))
			d.style(GLASS, 0.08, 0.5)
			d.box(Vector3(0.04, 2.28, 0.88), Vector3(s * 17.08, G + 6.7, z))
	# ---- illuminated physical name sign on the parapet
	light_box(k, Vector3(-4.0, top + 1.55, 6.25), Basis(), 15.0, 1.45, WHITE, RED, "الدفاع المدني - FIRE STATION", "", 0.35, 1.0)
	# ---- roof: siren mast, horn speakers, beacons, AC units, roof hatch
	d.style(STEEL, 0.35, 0.8)
	d.cyl(0.08, 3.0, Vector3(10.0, top + 1.5, -2.0), 8)
	d.style(Color(0.85, 0.85, 0.85), 0.4, 0.6)
	d.cyl(0.3, 0.5, Vector3(10.0, top + 3.1, -2.0), 14)                     # siren drum
	d.dome(0.3, Vector3(10.0, top + 3.35, -2.0), 14, 4)
	for a in 4:
		var dir := Basis(Vector3.UP, a * PI * 0.5) * Vector3(0, 0, 1)
		var hb := Basis(Vector3.UP, a * PI * 0.5) * Basis(Vector3.RIGHT, PI * 0.5)
		d.style(Color(0.9, 0.9, 0.88), 0.4, 0.3)
		d.cone(0.07, 0.24, 0.45, Vector3(10.0, top + 2.5, -2.0) + dir * 0.12, 10, false)
		d.box(Vector3(0.12, 0.12, 0.3), Vector3(10.0, top + 2.5, -2.0) + dir * 0.15, hb)
	for cx in [-16.6, 16.6]:
		d.style(RED, 0.3, 0.0, 3.0, 0.5 if cx > 0 else 0.0)
		d.cyl(0.12, 0.25, Vector3(cx, top + 0.95, 5.6), 10)
		d.style(DSTEEL, 0.5, 0.4)
		d.box(Vector3(0.35, 0.25, 0.25), Vector3(cx, top + 1.25, 5.4))       # loudspeaker
	for i in 3:
		_ac(d, Vector3(-10.0 + i * 3.0, top + 0.05, -6.0), Basis())
	d.style(CONC_L, 0.8)
	d.box(Vector3(2.6, 2.6, 2.6), Vector3(-14.0, top + 1.3, -7.0))           # stair head
	d.style(DSTEEL, 0.5, 0.6)
	d.box(Vector3(0.9, 2.0, 0.05), Vector3(-14.0, top + 1.0, -5.68))
	# ---- drill tower (4 storeys) with caged steel ladder + top platform
	var tp := Vector3(-hx + 6.0, 0, -hz + 6.0)
	var th := 4 * 3.4
	k.style(Color(0.88, 0.86, 0.82), 0.9)  # v65: white tower with red bands (civil-defence drill towers)
	k.box(Vector3(5.0, th, 5.0), tp + Vector3(0, G + th * 0.5, 0))
	k.style(CONC_L, 0.85)
	k.box(Vector3(5.3, 0.3, 5.3), tp + Vector3(0, G + th + 0.15, 0))
	C._col_box(Vector3(5.2, th + 0.4, 5.2), _w(o, yaw, tp + Vector3(0, G + th * 0.5, 0)), yaw)
	for fl in 4:
		var y := G + 1.6 + fl * 3.4
		k.style(RED, 0.7)
		k.box(Vector3(5.06, 0.4, 5.06), tp + Vector3(0, G + (fl + 1) * 3.4 - 0.2, 0))
		k.style(BLACK, 0.9)
		k.box(Vector3(1.3, 1.8, 0.05), tp + Vector3(0.9, y, 2.52))         # window openings
		k.box(Vector3(0.05, 1.8, 1.3), tp + Vector3(2.52, y, 0.0))
		k.box(Vector3(0.05, 1.8, 1.3), tp + Vector3(-2.52, y, 0.0))
		d.style(RED, 0.5, 0.2)
		d.box(Vector3(1.5, 0.1, 0.6), tp + Vector3(0.9, y - 1.0, 2.8))        # sill ledges
	# ladder: two stiles, rungs, safety cage hoops + verticals
	var lx := tp.x - 1.2
	var lz := tp.z + 2.5
	d.style(STEEL, 0.4, 0.8)
	for s in [-1.0, 1.0]:
		d.box(Vector3(0.06, th + 1.2, 0.06), Vector3(lx + s * 0.25, G + (th + 1.2) * 0.5, lz + 0.18))
		d.box(Vector3(0.06, 0.06, 0.2), Vector3(lx + s * 0.25, G + 2.0, lz + 0.09))
		d.box(Vector3(0.06, 0.06, 0.2), Vector3(lx + s * 0.25, G + th - 1.0, lz + 0.09))
	var rn := int((th + 1.0) / 0.3)
	for r in rn:
		d.box(Vector3(0.5, 0.035, 0.035), Vector3(lx, G + 0.3 + r * 0.3, lz + 0.18))
	var hoop_n := int((th - 2.2) / 0.9)
	for hn in hoop_n + 1:
		var y := G + 2.4 + hn * 0.9
		var prev := Vector3(lx - 0.36, y, lz + 0.18)
		for sg in range(1, 9):
			var a := PI * sg / 8.0
			var q := Vector3(lx - cos(a) * 0.36, y, lz + 0.18 + sin(a) * 0.62)
			d.beam(prev, q, 0.035)
			prev = q
	for vb in 5:
		var a := PI * (vb + 0.5) / 5.0
		d.box(Vector3(0.035, th - 2.2, 0.035), Vector3(lx - cos(a) * 0.36, G + 2.4 + (th - 2.2) * 0.5, lz + 0.18 + sin(a) * 0.62))
	# top balcony railing + hose drying hooks
	d.style(RED, 0.5, 0.5)
	for s in [-1.0, 1.0]:
		d.box(Vector3(5.4, 0.05, 0.05), tp + Vector3(0, G + th + 1.3, s * 2.65))
		d.box(Vector3(0.05, 0.05, 5.4), tp + Vector3(s * 2.65, G + th + 1.3, 0))
	for px in 5:
		for pz in [-2.65, 2.65]:
			d.box(Vector3(0.05, 1.0, 0.05), tp + Vector3(-2.6 + px * 1.3, G + th + 0.8, pz))
	d.style(RED, 0.3, 0.0, 3.0, 0.7)
	d.sphere(0.18, tp + Vector3(0, G + th + 0.6, 0), 8)                     # aviation light
	# ---- apron: asphalt, crossed yellow hatching per bay, curbs, drains
	var az0 := 6.4
	var az1 := hz - 1.0
	d.style(ASPH, 0.95)
	d.box(Vector3(34.0, 0.02, az1 - az0), Vector3(0, G + 0.012, (az0 + az1) * 0.5))
	for bi in 3:
		var x := -12.0 + bi * 8.0
		var cz := az0 + 4.0
		_hatch(d, Vector3(x, G + 0.026, cz), 3.0, YEL)
	d.style(CONC_L, 0.8)
	for s in [-1.0, 1.0]:
		d.box(Vector3(0.25, 0.14, az1 - az0), Vector3(s * 17.1, G + 0.07, (az0 + az1) * 0.5))
	d.style(Color(0.12, 0.12, 0.13), 0.6, 0.7)
	d.box(Vector3(26.0, 0.025, 0.35), Vector3(-4.0, G + 0.025, az0 + 0.4))     # channel drain
	d.style(STEEL, 0.5, 0.8)
	for i in 52:
		d.box(Vector3(0.03, 0.03, 0.33), Vector3(-17.0 + i * 0.5, G + 0.04, az0 + 0.4))
	for gx in [-8.0, 8.0]:
		d.style(Color(0.12, 0.12, 0.13), 0.6, 0.7)
		d.box(Vector3(0.6, 0.025, 0.6), Vector3(gx, G + 0.025, az1 - 4.0))
	_finish(k, "FireStationV18", 0.0, true)
	_finish(d, "FireStationV18_detail", 160.0, false)
	var em := Transform3D(Basis(Vector3.UP, yaw), o)
	road_sign("emergency", em * Vector3(hx - 2.0, 0, hz + 0.8), rb * Vector3(0, 0, 1))

## Crossed (X-hatched) yellow box marking of half-size `a`, local frame of k.
func _hatch(k: Kit, c: Vector3, a: float, col: Color) -> void:
	k.style(col, 0.7, 0.0, 0.05)
	for e in [[Vector3(-a, 0, -a), Vector3(a, 0, -a)], [Vector3(a, 0, -a), Vector3(a, 0, a)], [Vector3(a, 0, a), Vector3(-a, 0, a)], [Vector3(-a, 0, a), Vector3(-a, 0, -a)]]:
		var p0: Vector3 = e[0]
		var p1: Vector3 = e[1]
		var dd := p1 - p0
		k.box(Vector3(0.15, 0.01, dd.length() + 0.15), c + (p0 + p1) * 0.5, Basis(Vector3.UP, atan2(dd.x, dd.z)))
	for diag in [1.0, -1.0]:
		var off := -2.0 * a + 0.9
		while off < 2.0 * a - 0.5:
			# line z = diag * x + off clipped to the square
			var xs := []
			for x in [-a, a]:
				var z: float = diag * x + off
				if absf(z) <= a: xs.append(Vector3(x, 0, z))
			for z in [-a, a]:
				var x: float = (z - off) * diag
				if absf(x) <= a: xs.append(Vector3(x, 0, z))
			if xs.size() >= 2:
				var p0: Vector3 = xs[0]
				var p1: Vector3 = xs[1]
				for q in xs:
					if (q as Vector3).distance_to(p0) > p1.distance_to(p0): p1 = q
				var dd := p1 - p0
				if dd.length() > 0.3:
					k.box(Vector3(0.12, 0.01, dd.length()), c + (p0 + p1) * 0.5, Basis(Vector3.UP, atan2(dd.x, dd.z)))
			off += 0.9

## Outdoor AC condenser with a real fan grille (box, guard ring, spokes, hub).
func _ac(k: Kit, p: Vector3, rot: Basis, s := 1.0) -> void:
	k.style(Color(0.86, 0.86, 0.84), 0.6, 0.1)
	k.box(Vector3(0.9, 0.62, 0.34) * s, p + rot * Vector3(0, 0.31 * s, 0), rot)
	var fc := p + rot * Vector3(0.12 * s, 0.31 * s, 0.172 * s)
	var fr := rot * Basis(Vector3.RIGHT, PI * 0.5)
	k.style(Color(0.12, 0.12, 0.13), 0.7)
	k.cyl(0.24 * s, 0.01, fc, 14, true, false, fr)
	k.style(Color(0.5, 0.5, 0.5), 0.5, 0.6)
	for a in 4:
		k.box(Vector3(0.46 * s, 0.015, 0.012), fc + rot * Vector3(0, 0, 0.008), rot * Basis(Vector3.BACK, a * PI * 0.25))
	k.cyl(0.05 * s, 0.03, fc + rot * Vector3(0, 0, 0.01), 8, true, false, fr)
	k.style(DSTEEL, 0.5, 0.6)
	for sx in [-0.35, 0.35]:
		k.box(Vector3(0.04, 0.04, 0.42) * s, p + rot * Vector3(sx * s, 0.02, 0.02), rot)

# ======================================================= FUEL STATION ====
## Rounded-edge canopy on steel columns, 4 islands x 2 dual dispensers.
func fuel_canopy(c: Vector3) -> void:
	stats.fuel += 1
	var k := _kit(c, 0.0)
	var d := _kit(c, 0.0)
	var up := Basis(Vector3.RIGHT, -PI * 0.5)        # extrude along +Y
	var W := 30.0
	var D := 17.0
	# v57: chunkier sculpted canopy -- thick white deck, tall brand band,
	# LED strip glowing under the fascia edge all around, parapet on top.
	k.style(Color(0.9, 0.9, 0.9), 0.5, 0.1)
	k.extrude(Kit.rrect_poly(W, D, 1.8, 5), 1.35, Vector3(0, 5.0, 0), up)
	k.style(BRAND, 0.4, 0.1, 0.25)
	k.extrude(Kit.rrect_poly(W + 0.14, D + 0.14, 1.9, 5), 0.62, Vector3(0, 5.4, 0), up)
	k.style(Color(0.97, 0.97, 0.97), 0.4, 0.1)
	k.extrude(Kit.rrect_poly(W + 0.1, D + 0.1, 1.86, 5), 0.3, Vector3(0, 6.02, 0), up)
	k.style(Color(0.8, 0.8, 0.82), 0.4, 0.3)
	k.extrude(Kit.rrect_poly(W - 0.6, D - 0.6, 1.5, 5), 0.06, Vector3(0, 4.95, 0), up)   # soffit
	# LED strip under the fascia (emissive band on all four faces)
	d.style(Color(0.9, 0.95, 1.0), 0.3, 0.0, 1.8)
	for f in [[Vector3(0, 5.06, D * 0.5 - 0.02), 0.0, W - 0.6, 0], [Vector3(0, 5.06, -D * 0.5 + 0.02), PI, W - 0.6, 0],
			[Vector3(W * 0.5 - 0.02, 5.06, 0), PI * 0.5, D - 0.6, 0], [Vector3(-W * 0.5 + 0.02, 5.06, 0), -PI * 0.5, D - 0.6, 0]]:
		d.box(Vector3(f[2], 0.07, 0.05), f[0], Basis(Vector3.UP, f[1]))
	C._col_box(Vector3(W, 1.35, D), c + Vector3(0, 5.7, 0))
	# integrated down-lights (emissive; real light budget stays in city.gd)
	for x in [-12.0, -7.0, -2.0, 2.0, 7.0, 12.0]:
		for z in [-5.5, 0.0, 5.5]:
			d.style(Color(0.95, 0.97, 1.0), 0.2, 0.0, 2.2)
			d.cyl(0.32, 0.03, Vector3(x, 4.93, z), 12)
			d.style(STEEL, 0.3, 0.9)
			d.cyl(0.38, 0.02, Vector3(x, 4.94, z), 12, false)
	# lit fascia lettering on all four faces
	for f in [[Vector3(0, 5.62, D * 0.5 + 0.1), 0.0, "ع الأسفلت"], [Vector3(0, 5.62, -D * 0.5 - 0.1), PI, "ع الأسفلت"],
			[Vector3(W * 0.5 + 0.1, 5.62, 0), PI * 0.5, "FUEL • وقود"], [Vector3(-W * 0.5 - 0.1, 5.62, 0), -PI * 0.5, "FUEL • وقود"]]:
		k.style(WHITE, 0.3, 0.0, 1.4)
		k.text(String(f[2]), font, 0.55, f[0], Basis(Vector3.UP, f[1]), 0.04)
	# islands, columns, guards, dispensers
	for x in [-10.5, -3.5, 3.5, 10.5]:
		k.style(CONC_L, 0.8)
		k.box(Vector3(1.5, 0.22, 8.0), Vector3(x, 0.11, 0))
		C._col_box(Vector3(1.5, 0.25, 8.0), c + Vector3(x, 0.12, 0))
		for s in [-1.0, 1.0]:
			k.style(YEL, 0.6)
			k.cyl(0.75, 0.23, Vector3(x, 0.115, s * 4.0), 12)                # rounded nose
			for st in 3:
				d.style(BLACK, 0.6)
				d.box(Vector3(1.52, 0.235, 0.18), Vector3(x, 0.115, s * (3.35 - st * 0.45)))
			# clad square column with capital plate on a yellow/black crash guard
			k.style(Color(0.85, 0.86, 0.88), 0.35, 0.6)
			k.box(Vector3(0.5, 4.6, 0.5), Vector3(x, 0.22 + 2.3, s * 2.7))
			k.style(STEEL, 0.3, 0.85)
			k.box(Vector3(0.6, 0.18, 0.6), Vector3(x, 4.72, s * 2.7))
			k.box(Vector3(0.56, 0.12, 0.56), Vector3(x, 0.28, s * 2.7))
			k.cyl(0.2, 4.95, Vector3(x, 0.22 + 2.47, s * 2.7), 14)
			k.style(YEL, 0.5, 0.1)
			k.cyl(0.36, 0.95, Vector3(x, 0.22 + 0.47, s * 2.7), 14)
			d.style(BLACK, 0.5)
			for bnd in 2:
				d.cyl(0.365, 0.12, Vector3(x, 0.45 + bnd * 0.4, s * 2.7), 14, false)
			C._col_cyl(0.38, 2.0, c + Vector3(x, 1.0, s * 2.7))
			# yellow bollard at the island nose
			k.style(YEL, 0.5)
			k.cyl(0.11, 0.95, Vector3(x, 0.22 + 0.47, s * 4.4), 10)
			C._col_cyl(0.13, 1.0, c + Vector3(x, 0.5, s * 4.4))
		for z in [-1.25, 1.25]:
			_dispenser(k, d, Vector3(x, 0.22, z))
			C._col_box(Vector3(0.8, 2.3, 1.1), c + Vector3(x, 1.2, z))
		# extinguisher + paper towel bin
		d.style(RED, 0.4, 0.3)
		d.cyl(0.1, 0.5, Vector3(x + 0.55, 0.47, 0), 10)
		d.style(GREEN, 0.6)
		d.cyl(0.18, 0.6, Vector3(x - 0.5, 0.52, 0), 10)
	_finish(k, "FuelCanopyV18", 0.0, true)
	_finish(d, "FuelCanopyV18_detail", 110.0, false)

## One dual-sided dispenser standing at local p (island top).
func _dispenser(k: Kit, d: Kit, p: Vector3) -> void:
	k.style(WHITE, 0.45, 0.1)
	k.box(Vector3(0.75, 1.75, 1.05), p + Vector3(0, 0.875, 0))
	k.style(BRAND, 0.4, 0.1, 0.3)
	k.box(Vector3(0.8, 0.4, 1.1), p + Vector3(0, 1.95, 0))
	k.style(DSTEEL, 0.4, 0.5)
	k.box(Vector3(0.8, 0.1, 1.1), p + Vector3(0, 0.05, 0))
	var grades := [["92", Color(0.1, 0.55, 0.2)], ["95", Color(0.8, 0.1, 0.08)], ["Diesel", Color(0.95, 0.75, 0.1)]]
	for s in [-1.0, 1.0]:
		var rot := Basis(Vector3.UP, s * PI * 0.5)                 # face +x / -x
		var fx: float = s * 0.38
		d.style(WHITE, 0.5, 0.0, 0.6)
		d.text("ع الأسفلت", font, 0.13, p + Vector3(s * 0.405, 1.95, 0), rot, 0.01)
		# display bezel + two LED rows (litres / price)
		d.style(BLACK, 0.3, 0.2)
		d.box(Vector3(0.62, 0.52, 0.03), p + Vector3(fx + s * 0.005, 1.48, 0), rot)
		d.style(Color(0.2, 1.0, 0.45), 0.3, 0.0, 1.6)
		d.text("00.00 L", font_digits, 0.09, p + Vector3(fx + s * 0.025, 1.58, 0), rot, 0.006)
		d.style(Color(1.0, 0.55, 0.1), 0.3, 0.0, 1.6)
		d.text("EGP 0.00", font_digits, 0.08, p + Vector3(fx + s * 0.025, 1.38, 0), rot, 0.006)
		# grade buttons with raised labels + nozzle holsters, nozzles, hoses
		for gi in 3:
			var lz := -0.32 + gi * 0.32
			var gcol: Color = grades[gi][1]
			d.style(gcol, 0.4, 0.1, 0.4)
			d.box(Vector3(0.24, 0.12, 0.03), p + Vector3(fx + s * 0.01, 1.12, lz), rot)
			d.style(WHITE, 0.4, 0.0, 0.3)
			d.text(String(grades[gi][0]), font_digits, 0.05, p + Vector3(fx + s * 0.03, 1.12, lz), rot, 0.005)
			d.style(DSTEEL, 0.5, 0.5)
			d.box(Vector3(0.1, 0.22, 0.14), p + Vector3(fx + s * 0.05, 0.8, lz))      # holster
			d.style(gcol, 0.5, 0.0)
			d.box(Vector3(0.06, 0.2, 0.08), p + Vector3(fx + s * 0.12, 0.82, lz), Basis(Vector3.BACK, s * 0.4))   # grip
			d.style(STEEL, 0.25, 0.9)
			d.cyl(0.015, 0.2, p + Vector3(fx + s * 0.17, 0.68, lz), 6, true, false, Basis(Vector3.BACK, s * 1.1))  # spout
			d.style(Color(0.06, 0.06, 0.06), 0.8)
			var a := p + Vector3(s * 0.4, 1.68, lz)
			var b := p + Vector3(fx + s * 0.13, 0.92, lz)
			var prev := a
			for t in range(1, 9):
				var u := t / 8.0
				var q := a.lerp(b, u) + Vector3(s * 0.32 * sin(u * PI), -0.25 * sin(u * PI), 0)
				d.beam(prev, q, 0.035)
				prev = q

## Tall price pylon: LED digits, lit logo cabinet, steel cladding.
func price_pylon(p: Vector3, yaw: float) -> void:
	var k := _kit(p, yaw)
	k.style(CONC_D, 0.9)
	k.box(Vector3(3.0, 0.5, 1.2), Vector3(0, 0.25, 0))
	k.style(DSTEEL, 0.4, 0.6)
	k.box(Vector3(2.4, 8.4, 0.6), Vector3(0, 4.7, 0))
	k.style(STEEL, 0.25, 0.9)
	for s in [-1.0, 1.0]:
		k.box(Vector3(0.08, 8.4, 0.64), Vector3(s * 1.22, 4.7, 0))
	C._col_box(Vector3(2.6, 9.0, 0.8), p + Vector3(0, 4.5, 0), yaw)
	var rows := [["بنزين ٩٢", "19.25"], ["بنزين ٩٥", "21.00"], ["بنزين ٨٠", "17.75"], ["سولار", "17.50"]]
	for s in [-1.0, 1.0]:
		var rot := Basis(Vector3.UP, 0.0 if s > 0 else PI)
		var f: float = s * 0.31
		light_box(k, Vector3(0, 7.9, f * 1.0), rot, 2.3, 1.3, BRAND, WHITE, "ع الأسفلت", "ASFALT", 0.08, 1.1)
		for i in rows.size():
			var y := 6.5 - i * 0.95
			k.style(BLACK, 0.3, 0.2)
			k.box(Vector3(2.2, 0.8, 0.03), Vector3(0, y, f + s * 0.01), rot)
			k.style(WHITE, 0.4, 0.0, 0.6)
			k.text(String(rows[i][0]), font, 0.2, Vector3(s * 0.55, y, f + s * 0.03), rot, 0.01)
			k.style(Color(1.0, 0.3, 0.1), 0.3, 0.0, 2.0)
			k.text(String(rows[i][1]), font_digits, 0.36, Vector3(-s * 0.5, y, f + s * 0.03), rot, 0.012)
		k.style(Color(1, 0.85, 0.4), 0.4, 0.0, 0.5)
		k.text("ماركت • مغسلة • ميكانيكي • ATM", font, 0.13, Vector3(0, 2.2, f + s * 0.03), rot, 0.008)
	_finish(k, "PricePylonV18", 300.0, true)

func vacuum(p: Vector3, yaw: float) -> void:
	var k := chunk(p, 90)
	var rot := Basis(Vector3.UP, yaw)
	k.T = Transform3D.IDENTITY
	k.style(YEL, 0.5, 0.1)
	k.box(Vector3(0.7, 1.7, 0.6), p + Vector3(0, 0.85, 0), rot)
	k.dome(0.36, p + Vector3(0, 1.7, 0), 12, 3, 0.0, 0.5)
	k.style(BLACK, 0.5)
	k.box(Vector3(0.4, 0.3, 0.02), p + rot * Vector3(0, 1.2, 0.31), rot)
	k.style(WHITE, 0.4, 0.0, 0.4)
	k.text("مكنسة VACUUM", font, 0.06, p + rot * Vector3(0, 1.2, 0.33), rot, 0.005)
	k.style(Color(0.1, 0.1, 0.1), 0.8)
	var prev := p + rot * Vector3(0.3, 1.5, 0)
	for t in range(1, 12):
		var a := TAU * t / 11.0
		var q := p + rot * Vector3(0.36 + cos(a) * 0.25, 1.2 + sin(a) * 0.25, 0.1)
		k.beam(prev, q, 0.05)
		prev = q
	C._col_box(Vector3(0.8, 1.8, 0.7), p + Vector3(0, 0.9, 0), yaw)

# ============================================================ FLYOVER ====
## Elevated two-lane flyover across a city block (west<->east), joining
## the two bounding streets with smooth vertical curves. Top surface +
## barriers are concave colliders; piers / retaining walls are boxes.
var fly := {}
## v19: parabola - straight grade - parabola profile (C1 continuous, no lip).
## Starts tangent to the street at the mouth (no kink for the chassis box to
## catch), clears the 0.15 m sidewalk slab at the block edge, and keeps the
## grade at ~18 % (0.09 m per 0.5 m) instead of the v18 27 % Hermite peak.
func fly_height(x: float) -> float:
	var u := absf(x - fly.xm)
	var H: float = fly.H
	if u <= fly.deck_half:
		return H
	var L: float = fly.ramp                     # mouth -> deck edge
	var a: float = fly.vc                       # vertical-curve length
	var g: float = H / (L - a)                  # straight grade
	var k: float = g / a                        # curvature
	var s := clampf(fly.deck_half + L - u, 0.0, L)  # distance from mouth
	var y: float
	if s < a:
		y = 0.5 * k * s * s
	elif s > L - a:
		var r := L - s
		y = H - 0.5 * k * r * r
	else:
		y = 0.5 * k * a * a + g * (s - a)
	return maxf(y, 0.008)

func flyover(r: Rect2) -> void:
	stats.flyover += 1
	var zc := r.get_center().y
	var xa := r.position.x - 2.6
	var xb := r.end.x + 2.6
	fly = {"xm": (xa + xb) * 0.5, "H": 4.5, "deck_half": 13.0, "vc": 3.6, "zc": zc, "xa": xa, "xb": xb}
	fly.ramp = (xb - xa) * 0.5 - fly.deck_half
	var k := _kit(Vector3(0, 0, zc), 0.0)       # structure + driving surface
	var d := _kit(Vector3(0, 0, zc), 0.0)       # paint, cat-eyes, lamps, rails
	var path := []
	var x := xa
	while x < xb - 0.01:
		path.append(Vector3(x, fly_height(x), 0))
		x += 0.5
	path.append(Vector3(xb, fly_height(xb), 0))
	var HW := 4.6
	# driving surface (solid) + slab body + girders
	k.style(ASPH, 0.93)
	k.sweep(path, [Vector2(-HW, 0), Vector2(HW, 0)], true)
	k.style(CONC, 0.85)
	k.sweep(path, [Vector2(5.15, -0.05), Vector2(5.15, -0.8), Vector2(-5.15, -0.8), Vector2(-5.15, -0.05)])
	k.style(CONC_D, 0.9)
	for gz in [-2.8, 2.8]:
		k.sweep(path, [Vector2(gz + 0.45, -0.8), Vector2(gz + 0.45, -1.5), Vector2(gz - 0.45, -1.5), Vector2(gz - 0.45, -0.8)])
	# jersey barriers (solid, concave) on both sides
	var jb := [Vector2(HW, 0), Vector2(HW + 0.1, 0.08), Vector2(HW + 0.17, 0.33), Vector2(HW + 0.32, 0.85), Vector2(HW + 0.5, 0.85), Vector2(HW + 0.55, -0.06)]
	var jl := []
	for q in jb:
		jl.push_front(Vector2(-(q as Vector2).x, (q as Vector2).y))
	k.style(Color(0.8, 0.8, 0.78), 0.85)
	k.sweep(path, jb, true)
	k.sweep(path, jl, true)
	# metal handrail on the barrier tops (posts + square tube)
	d.style(STEEL, 0.35, 0.85)
	for side in [-1.0, 1.0]:
		var zr: float = side * (HW + 0.42)
		d.sweep(path, [Vector2(zr - 0.04, 1.32), Vector2(zr + 0.04, 1.32), Vector2(zr + 0.04, 1.4), Vector2(zr - 0.04, 1.4)], false, true)
		var px := xa + 1.0
		while px < xb - 1.0:
			d.box(Vector3(0.05, 0.5, 0.05), Vector3(px, fly_height(px) + 1.1, zr))
			px += 2.0
	# markings: yellow edge lines, white dashed centre, expansion joints
	d.style(YEL, 0.7, 0.0, 0.08)
	for ez in [-HW + 0.35, HW - 0.35]:
		d.sweep(path, [Vector2(ez - 0.08, 0.012), Vector2(ez + 0.08, 0.012)])
	d.style(WHITE, 0.7, 0.0, 0.08)
	var dash := []
	for i in path.size():
		var pi_: Vector3 = path[i]
		var ph := fmod(pi_.x - xa, 9.0)
		if ph < 3.5:
			dash.append(pi_)
		elif dash.size() > 1:
			d.sweep(dash, [Vector2(-0.07, 0.012), Vector2(0.07, 0.012)])
			dash = []
		else:
			dash = []
	if dash.size() > 1:
		d.sweep(dash, [Vector2(-0.07, 0.012), Vector2(0.07, 0.012)])
	# cat's eyes (reflective studs) every 6 m on edges + centre
	var cx := xa + 3.0
	while cx < xb - 2.0:
		var cy := fly_height(cx)
		for cz in [-HW + 0.55, 0.0, HW - 0.55]:
			d.style(DSTEEL, 0.5, 0.5)
			d.box(Vector3(0.12, 0.025, 0.1), Vector3(cx, cy + 0.012, cz))
			d.style(Color(1.0, 0.85, 0.2) if cz != 0.0 else WHITE, 0.1, 0.0, 1.6)
			d.box(Vector3(0.02, 0.018, 0.07), Vector3(cx - 0.06, cy + 0.02, cz))
			d.box(Vector3(0.02, 0.018, 0.07), Vector3(cx + 0.06, cy + 0.02, cz))
		cx += 6.0
	for jx in [fly.xm - fly.deck_half, fly.xm, fly.xm + fly.deck_half]:
		var jy := fly_height(jx)
		d.style(Color(0.4, 0.42, 0.44), 0.3, 0.9)
		d.box(Vector3(0.3, 0.012, HW * 2.0), Vector3(jx, jy + 0.004, 0))
		d.style(BLACK, 0.9)
		d.box(Vector3(0.04, 0.014, HW * 2.0), Vector3(jx, jy + 0.006, 0))
	# transition plates at both mouths (steel, flush to the road)
	for mx in [xa + 0.4, xb - 0.4]:
		d.style(Color(0.35, 0.36, 0.38), 0.4, 0.85)
		d.box(Vector3(0.8, 0.02, HW * 2.0), Vector3(mx, fly_height(mx) + 0.002, 0))
	# piers with pour-joint bands, cap beams, footings (box colliders)
	for px in [fly.xm - 22.0, fly.xm - 9.0, fly.xm + 9.0, fly.xm + 22.0]:
		var top := fly_height(px) - 1.5
		if top < 2.2:
			continue
		k.style(CONC_L, 0.85)
		k.box(Vector3(1.4, 1.0, 10.6), Vector3(px, top - 0.0, 0))
		for pz in [-3.0, 3.0]:
			var ph := top - 0.5 - G
			k.style(CONC, 0.88)
			k.box(Vector3(1.1, ph, 1.1), Vector3(px, G + ph * 0.5, pz))
			k.style(CONC_D, 0.9)
			k.box(Vector3(1.8, 0.3, 1.8), Vector3(px, G + 0.15, pz))
			var jy := G + 1.25
			while jy < top - 0.8:
				d.style(CONC_D, 0.95)
				d.box(Vector3(1.12, 0.03, 1.12), Vector3(px, jy, pz))
				jy += 1.25
			C._col_box(Vector3(1.2, ph, 1.2), Vector3(px, G + ph * 0.5, zc + pz))
	# solid retaining walls where the deck is low (nobody gets under it)
	var wall_u: float = fly.deck_half + fly.ramp * 0.42
	for side in [-1.0, 1.0]:
		var wz: float = side * 5.12
		var wx0: float = fly.xm - side * 0.0
		for dir in [-1.0, 1.0]:
			var u0: float = wall_u
			var u1: float = fly.deck_half + fly.ramp
			var xs := []
			var u := u0
			while u <= u1 + 0.01:
				xs.append(fly.xm + dir * u)
				u += 1.0
			for i in xs.size() - 1:
				var x0: float = xs[i]
				var x1: float = xs[i + 1]
				var y0 := fly_height(x0) - 0.8
				var y1 := fly_height(x1) - 0.8
				k.style(CONC, 0.9)
				var p0 := Vector3(x0, G, wz); var p1 := Vector3(x1, G, wz); var p2 := Vector3(x1, maxf(y1, G), wz); var p3 := Vector3(x0, maxf(y0, G), wz)
				k._quad_w(k.T * p0, k.T * p1, k.T * p2, k.T * p3, Vector3(0, 0, side))
				if i % 3 == 0:
					d.style(CONC_D, 0.95)
					d.box(Vector3(0.04, maxf(y0 - G, 0.05), 0.03), Vector3(x0, G + maxf(y0 - G, 0.05) * 0.5, wz + side * 0.02))
			# end closure wall under the deck + box collider for the fill
			var xe: float = fly.xm + dir * u0
			var ye := fly_height(xe) - 0.8
			if side > 0:
				k.style(CONC, 0.9)
				k.box(Vector3(0.3, ye - G, 10.24), Vector3(xe, G + (ye - G) * 0.5, 0))
				C._col_box(Vector3(0.4, ye - G, 10.3), Vector3(xe, G + (ye - G) * 0.5, zc))
	# double curved lamp posts on the barriers (emissive heads, no lights)
	for lxp in [fly.xm - 18.0, fly.xm, fly.xm + 18.0]:
		var by := fly_height(lxp) + 0.85
		for side in [-1.0, 1.0]:
			var bz: float = side * (HW + 0.42)
			d.style(DSTEEL, 0.4, 0.7)
			d.cyl(0.2, 0.15, Vector3(lxp, by + 0.07, bz), 10)
			d.cyl(0.08, 7.5, Vector3(lxp, by + 3.75, bz), 10, false)
			for arm in [-1.0, 1.0]:
				var prev := Vector3(lxp, by + 7.4, bz)
				var R := 1.3
				for t in range(1, 8):
					var a := PI * 0.5 * t / 7.0
					var q := Vector3(lxp, by + 7.4 + sin(a) * R * 0.6, bz - side * arm * (1.0 - cos(a)) * R * 1.6)
					d.beam(prev, q, 0.07)
					prev = q
				d.style(Color(0.25, 0.26, 0.28), 0.4, 0.6)
				d.box(Vector3(0.35, 0.14, 0.7), prev + Vector3(0, -0.05, -side * arm * 0.25))
				d.style(Color(1.0, 0.92, 0.75), 0.2, 0.0, 2.6)
				d.box(Vector3(0.28, 0.02, 0.55), prev + Vector3(0, -0.13, -side * arm * 0.25))
				d.style(DSTEEL, 0.4, 0.7)
				prev = Vector3(lxp, by + 7.4, bz)
	# barrier end terminals: chevron panels + yellow/black crash cushions
	for mx in [xa + 2.6, xb - 2.6]:
		var my := fly_height(mx)
		var face := Basis(Vector3.UP, PI * 0.5 if mx < fly.xm else -PI * 0.5)
		for side in [-1.0, 1.0]:
			var mz: float = side * (HW + 0.3)
			d.style(YEL, 0.5, 0.0, 0.3)
			d.box(Vector3(0.6, 0.85, 0.7), Vector3(mx - 0.4 * (1.0 if mx < fly.xm else -1.0), my + 0.43, mz))
			d.style(BLACK, 0.5)
			for st in 3:
				d.box(Vector3(0.62, 0.12, 0.72), Vector3(mx - 0.4 * (1.0 if mx < fly.xm else -1.0), my + 0.15 + st * 0.28, mz))
	_finish(k, "FlyoverV18", 0.0, true)
	_finish(d, "FlyoverV18_detail", 220.0, false)
	# approach signs on the block sidewalk beside each mouth (face the street)
	for e in [[r.position.x + 1.0, -1.0], [r.end.x - 1.0, 1.0]]:
		var ex: float = e[0]
		var out: float = e[1]
		var face := Vector3(out, 0, 0)
		var inn := -out
		road_sign("ramp", Vector3(ex, G, zc - 7.4), face)
		road_sign("speed40", Vector3(ex, G, zc + 7.4), face, "", 40)
		road_sign("ahead", Vector3(ex + inn * 2.2, G, zc + 7.4), face)
		road_sign("direction", Vector3(ex + inn * 2.4, G, zc - 8.6), face, "الكوبري العلوي  FLYOVER")

# ============================================================ CORNICHE ====
## Sloped stone banks with a wet line + algae toe along the canal, coping,
## and promenade furniture per block (hedge strip, pergola, benches,
## planters, bollard lights).
func corniche(z0: float, z1: float, x_from: float, x_to: float) -> void:
	stats.corniche += 1
	var seg := 100.0
	var x := x_from
	while x < x_to - 1.0:
		var xe := minf(x + seg, x_to)
		var k := _kit(Vector3.ZERO, 0.0)
		var path := [Vector3(x, 0, 0), Vector3(xe, 0, 0)]
		for bank in [[z0, 1.0], [z1, -1.0]]:
			var zb: float = bank[0]
			var s: float = bank[1]
			var layers := [
				[CONC_L, [Vector2(zb + s * 0.8, 0.0), Vector2(zb + s * 2.2, -1.12)]],
				[Color(0.22, 0.2, 0.17), [Vector2(zb + s * 2.2, -1.12), Vector2(zb + s * 2.62, -1.5)]],
				[Color(0.1, 0.16, 0.1), [Vector2(zb + s * 2.62, -1.5), Vector2(zb + s * 3.6, -2.4)]],
			]
			for ly in layers:
				var pr: Array = ly[1]
				if s < 0:
					pr = [pr[1], pr[0]]
				k.style(ly[0], 0.9)
				k.sweep(path, pr, true)
			# stone course joints on the slope
			k.style(Color(0.5, 0.48, 0.44), 0.95)
			for t in [0.33, 0.66]:
				var zq: float = zb + s * (0.8 + 1.4 * t) + s * 0.02
				var yq: float = -1.12 * t + 0.02
				k.box(Vector3(xe - x, 0.03, 0.04), Vector3((x + xe) * 0.5, yq, zq))
			# granite coping on the wall head
			k.style(GRANITE, 0.6, 0.1)
			k.box(Vector3(xe - x, 0.12, 0.95), Vector3((x + xe) * 0.5, C.CURB_H + 0.06, zb + s * 0.38))
		k.T = Transform3D.IDENTITY
		k.instance(C, C._col, "CanalBanks_%d" % int(x), 300.0, false)
		x = xe

func promenade(x0: float, x1: float, a: float, b: float, road_side: float) -> void:
	# road_side: z of the edge touching the road; the water edge is the other
	var water := b if road_side == a else a
	var inw := 1.0 if road_side == a else -1.0      # +z from road to water
	var y : float = C.CURB_H
	var cx := (x0 + x1) * 0.5
	var k := chunk(Vector3(cx, 0, a), 160)
	k.T = Transform3D.IDENTITY
	# granite borders + interlock header course along both edges
	k.style(GRANITE, 0.6, 0.05)
	k.box(Vector3(x1 - x0, 0.02, 0.45), Vector3(cx, y + 0.01, road_side + inw * 0.4))
	k.box(Vector3(x1 - x0, 0.02, 0.45), Vector3(cx, y + 0.01, water - inw * 0.95))
	# low hedge strip between the road and the walkway (gaps for access)
	var hz := road_side + inw * 1.25
	var hx := x0 + 3.0
	while hx < x1 - 3.0:
		var hl := minf(9.0, x1 - 3.0 - hx)
		k.style(CONC, 0.9)
		k.box(Vector3(hl, 0.3, 0.9), Vector3(hx + hl * 0.5, y + 0.15, hz))
		k.style(Color(0.2, 0.38, 0.16), 0.9)
		k.box(Vector3(hl - 0.1, 0.4, 0.75), Vector3(hx + hl * 0.5, y + 0.5, hz))
		C._col_box(Vector3(hl, 1.0, 0.9), Vector3(hx + hl * 0.5, y + 0.5, hz))
		var bx := hx + 0.6
		while bx < hx + hl - 0.4:
			k.style(Color(0.18, 0.34 + fmod(bx, 0.07), 0.14), 0.9)
			k.sphere(0.38, Vector3(bx, y + 0.72, hz), 6)
			bx += 1.1
		hx += hl + 2.5
	# modern Arabic pergola at the middle of the walkway
	var pz := (a + b) * 0.5 - inw * 2.5
	_pergola(k, Vector3(cx, y, pz))
	# benches (stone / wooden) and planters along the walkway
	var bz := road_side + inw * 3.4
	var bxp := x0 + 6.0
	var i := 0
	while bxp < x1 - 6.0:
		if absf(bxp - cx) > 5.0:
			if i % 3 == 0:
				_planter(k, Vector3(bxp, y, bz))
			elif i % 3 == 1:
				k.style(GRANITE, 0.7)
				k.box(Vector3(1.9, 0.45, 0.55), Vector3(bxp, y + 0.225, bz))
				k.style(Color(0.62, 0.6, 0.58), 0.6)
				k.box(Vector3(2.0, 0.06, 0.6), Vector3(bxp, y + 0.47, bz))
				C._col_box(Vector3(1.9, 0.5, 0.55), Vector3(bxp, y + 0.25, bz))
			else:
				_wood_bench(k, Vector3(bxp, y, bz), inw)
		bxp += 7.0
		i += 1
	# short bollard lights near the railing
	var lx := x0 + 4.0
	while lx < x1 - 2.0:
		var lz := water - inw * 1.3
		k.style(DSTEEL, 0.4, 0.6)
		k.cyl(0.09, 0.85, Vector3(lx, y + 0.425, lz), 8)
		k.style(Color(1.0, 0.9, 0.7), 0.2, 0.0, 2.0)
		k.cyl(0.085, 0.12, Vector3(lx, y + 0.75, lz), 8, false)
		k.style(DSTEEL, 0.4, 0.6)
		k.cyl(0.12, 0.04, Vector3(lx, y + 0.87, lz), 8)
		lx += 8.0

func _pergola(k: Kit, p: Vector3) -> void:
	var W := 6.0
	var D := 3.2
	var H := 2.9
	k.style(Color(0.86, 0.82, 0.74), 0.8)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			k.box(Vector3(0.3, H, 0.3), p + Vector3(sx * W * 0.5, H * 0.5, sz * D * 0.5))
			k.box(Vector3(0.45, 0.2, 0.45), p + Vector3(sx * W * 0.5, 0.1, sz * D * 0.5))
			C._col_box(Vector3(0.32, H, 0.32), p + Vector3(sx * W * 0.5, H * 0.5, sz * D * 0.5))
	for sz in [-1.0, 1.0]:
		k.box(Vector3(W + 0.6, 0.3, 0.2), p + Vector3(0, H + 0.15, sz * D * 0.5))
	k.style(WOOD, 0.8)
	for i in 13:
		k.box(Vector3(0.09, 0.18, D + 0.8), p + Vector3(-W * 0.5 + i * W / 12.0, H + 0.39, 0))
	# geometric (8-point star) lattice screens on the two short sides
	for sx in [-1.0, 1.0]:
		k.style(Color(0.86, 0.82, 0.74), 0.8)
		k.box(Vector3(0.06, 1.6, D - 0.3), p + Vector3(sx * W * 0.5, 1.6, 0) + Vector3(0, 0, 0))
		k.style(Color(0.55, 0.42, 0.22), 0.6, 0.3)
		for zz in [-0.9, 0.0, 0.9]:
			k.extrude(Kit.star_poly(0.36, 0.18, 8), 0.08, p + Vector3(sx * W * 0.5 - 0.04, 1.6, zz), Basis(Vector3.UP, PI * 0.5))
	# stone seat under it
	k.style(GRANITE, 0.7)
	k.box(Vector3(W - 1.0, 0.45, 0.6), p + Vector3(0, 0.225, 0))
	C._col_box(Vector3(W - 1.0, 0.5, 0.6), p + Vector3(0, 0.25, 0))

func _planter(k: Kit, p: Vector3) -> void:
	k.style(CONC_L, 0.85)
	k.box(Vector3(1.6, 0.6, 1.0), p + Vector3(0, 0.3, 0))
	k.style(Color(0.25, 0.17, 0.1), 0.95)
	k.box(Vector3(1.45, 0.02, 0.85), p + Vector3(0, 0.6, 0))
	for i in 3:
		k.style(Color(0.16 + i * 0.03, 0.4, 0.15), 0.9)
		k.sphere(0.32, p + Vector3(-0.45 + i * 0.45, 0.85, 0), 6)
	k.style(Color(0.85, 0.2, 0.3), 0.8)
	k.sphere(0.12, p + Vector3(0.2, 1.05, 0.15), 5)
	C._col_box(Vector3(1.6, 0.6, 1.0), p + Vector3(0, 0.3, 0))

func _wood_bench(k: Kit, p: Vector3, face: float) -> void:
	k.style(DSTEEL, 0.5, 0.6)
	for sx in [-0.75, 0.75]:
		k.box(Vector3(0.06, 0.45, 0.5), p + Vector3(sx, 0.225, 0))
		k.box(Vector3(0.06, 0.45, 0.05), p + Vector3(sx, 0.65, -face * 0.24), Basis(Vector3.RIGHT, -face * 0.2))
	k.style(WOOD, 0.75)
	for i in 4:
		k.box(Vector3(1.8, 0.04, 0.1), p + Vector3(0, 0.46, -0.18 + i * 0.12))
	for i in 3:
		k.box(Vector3(1.8, 0.1, 0.03), p + Vector3(0, 0.6 + i * 0.13, -face * 0.25), Basis(Vector3.RIGHT, -face * 0.2))
	C._col_box(Vector3(1.8, 0.5, 0.5), p + Vector3(0, 0.25, 0))

# ===================================================== BUILDING DETAIL ====
## Extra realism on every procedural building: AC condensers with fans,
## clothes lines, downpipes, roof pipes / lift machine room, varied facade
## cladding (brick piers, marble corners, concrete fins, glass curtain wall
## on towers), lobby intercoms, bells and mail boxes.
func building_details(specs: Array, rng: RandomNumberGenerator) -> void:
	for s in specs:
		stats.buildings += 1
		var h: float = s.h
		var w: float = s.w
		var dd: float = s.d
		var yaw: float = s.yaw
		var fpos: Vector3 = s.fpos
		var rot := Basis(Vector3.UP, yaw)
		var base : float = C.CURB_H
		var top := base + h
		var GF := 4.6
		var floors := maxi(int((h - 0.8 - 4.4) / 3.3), 0)
		var k := chunk(fpos, 160)
		var far := chunk(fpos, 260)
		k.T = Transform3D(rot, fpos)
		far.T = Transform3D(rot, fpos)
		var roof_k := k
		var roof_far := far
		if s.get("v20", false):
			# v20 models this facade; keep the rng sequence, draw into a dummy
			far = Kit.new()
			k = Kit.new()
			far.T = Transform3D(rot, fpos)
			k.T = Transform3D(rot, fpos)
		var kind := rng.randi_range(0, 3)
		if h > 55.0:
			kind = 4
		match kind:
			0:   # exposed brick piers between the window bays
				far.style(Color(0.55, 0.28, 0.2), 0.9)
				var px := -w * 0.5 + 0.35
				while px <= w * 0.5 - 0.3:
					far.box(Vector3(0.45, h - GF - 0.6, 0.08), Vector3(px, base + GF + (h - GF - 0.6) * 0.5, 0.04))
					px += 3.6
			1:   # marble corner cladding + marble entrance band
				far.style(Color(0.9, 0.88, 0.84), 0.35, 0.05)
				for sx in [-1.0, 1.0]:
					far.box(Vector3(0.9, h - GF, 0.07), Vector3(sx * (w * 0.5 - 0.45), base + GF + (h - GF) * 0.5, 0.035))
				far.box(Vector3(w - 0.2, 0.5, 0.1), Vector3(0, base + GF + 0.25, 0.05))
			2:   # concrete vertical fins (modern)
				far.style(Color(0.7, 0.7, 0.68), 0.85)
				var fx := -w * 0.5 + 1.0
				while fx < w * 0.5 - 0.5:
					far.box(Vector3(0.14, h - GF - 0.4, 0.45), Vector3(fx, base + GF + (h - GF - 0.4) * 0.5, 0.22))
					fx += 1.8
			4:   # glass curtain wall on commercial towers
				var gh := h - GF - 0.4
				far.style(Color(0.16, 0.24, 0.32), 0.08, 0.7)
				far.box(Vector3(w - 0.4, gh, 0.04), Vector3(0, base + GF + gh * 0.5, 0.06))
				far.style(Color(0.55, 0.58, 0.6), 0.3, 0.85)
				var mx := -w * 0.5 + 0.2
				while mx <= w * 0.5 - 0.15:
					far.box(Vector3(0.06, gh, 0.08), Vector3(mx, base + GF + gh * 0.5, 0.1))
					mx += 1.5
				var my := base + GF
				while my < top - 0.3:
					far.box(Vector3(w - 0.4, 0.08, 0.08), Vector3(0, my, 0.1))
					my += 3.3
			_:
				pass
		# downpipe with brackets on one front corner
		var dx := (w * 0.5 - 0.25) * (1.0 if rng.randf() < 0.5 else -1.0)
		k.style(Color(0.4, 0.4, 0.42), 0.6, 0.3)
		k.cyl(0.055, h, Vector3(dx, base + h * 0.5, 0.12), 6, false)
		var by := base + 1.0
		while by < top:
			k.box(Vector3(0.16, 0.03, 0.12), Vector3(dx, by, 0.07))
			by += 2.5
		# per floor: AC condensers, clothes lines, sill planters
		if kind != 4:
			for fl in floors:
				var y := base + 4.4 + fl * 3.3
				if rng.randf() < 0.45:
					var ax := rng.randf_range(-w * 0.42, w * 0.42)
					_ac(k, Vector3(ax, y + 0.15, 0.1), Basis(), 0.85)
					k.style(Color(0.85, 0.85, 0.85), 0.6)
					k.cyl(0.012, 1.0, Vector3(ax + 0.3, y - 0.35, 0.15), 4, false)
				if h < 32.0 and rng.randf() < 0.28:
					_clothes_line(k, Vector3(rng.randf_range(-w * 0.3, w * 0.3), y + 0.4, 0.0), rng)
				if rng.randf() < 0.2:
					var px := rng.randf_range(-w * 0.4, w * 0.4)
					k.style(Color(0.55, 0.3, 0.18), 0.85)
					k.box(Vector3(0.8, 0.22, 0.25), Vector3(px, y + 0.82, 0.25))
					k.style(Color(0.2, 0.45, 0.18), 0.9)
					k.sphere(0.22, Vector3(px - 0.2, y + 1.02, 0.25), 5)
					k.sphere(0.2, Vector3(px + 0.2, y + 1.0, 0.25), 5)
		# roof: lift machine room door + louvres, pipe runs to the tanks
		k = roof_k
		far = roof_far
		var pz := -dd * 0.5
		far.style(Color(0.3, 0.3, 0.32), 0.6, 0.5)
		far.box(Vector3(0.9, 2.0, 0.05), Vector3(-w * 0.25, top + 1.0, pz + 1.72))
		far.style(Color(0.55, 0.55, 0.55), 0.6, 0.4)
		for lv in 4:
			far.box(Vector3(1.2, 0.05, 0.06), Vector3(-w * 0.25 + 0.0, top + 1.9 + lv * 0.0, pz - 1.72 - 0.03 * lv))
		far.style(Color(0.82, 0.8, 0.75), 0.8)
		far.box(Vector3(1.8, 1.0, 1.8), Vector3(-w * 0.25, top + 3.1, pz))
		k.style(Color(0.85, 0.85, 0.85), 0.5, 0.2)
		k.cyl(0.05, w * 0.6, Vector3(0, top + 0.25, pz + 0.8), 6, false, false, Basis(Vector3.BACK, PI * 0.5))
		k.cyl(0.05, dd * 0.5, Vector3(w * 0.3, top + 0.25, pz + 0.8 - dd * 0.25), 6, false, false, Basis(Vector3.RIGHT, PI * 0.5))
	# lobby fittings (marble threshold, intercom, bell, letter boxes)
	for s in specs:
		if not s.has("units"):
			continue
		for u in s.units:
			if String(u.get("kind", "")) != "lobby" or LOBBY_V20:
				continue   # v20: shops._lobby models the whole entrance
			var rot := Basis(Vector3.UP, s.yaw)
			var o: Vector3 = s.fpos + (s.right as Vector3) * float(u.lx)
			var k := chunk(o, 60)
			k.T = Transform3D(rot, o)
			var dw := minf(1.8, float(u.uw) - 1.0)
			var y : float = C.CURB_H
			k.style(Color(0.92, 0.9, 0.86), 0.25, 0.05)
			k.box(Vector3(dw + 0.9, 0.06, 0.65), Vector3(0, y + 0.18, 0.33))
			k.style(Color(0.7, 0.7, 0.72), 0.25, 0.9)
			k.box(Vector3(0.22, 0.36, 0.02), Vector3(-dw * 0.5 - 0.35, y + 1.45, 0.06))
			k.style(BLACK, 0.4)
			for bi in 8:
				k.box(Vector3(0.04, 0.025, 0.012), Vector3(-dw * 0.5 - 0.39 + (bi % 2) * 0.08, y + 1.35 + (bi / 2) * 0.05, 0.075))
			k.cyl(0.03, 0.01, Vector3(-dw * 0.5 - 0.35, y + 1.58, 0.075), 8, true, false, Basis(Vector3.RIGHT, PI * 0.5))
			k.style(Color(0.95, 0.85, 0.3), 0.3, 0.8)
			k.cyl(0.025, 0.02, Vector3(dw * 0.5 + 0.3, y + 1.3, 0.06), 8, true, false, Basis(Vector3.RIGHT, PI * 0.5))
			for mb in 6:
				k.style(Color(0.35, 0.22, 0.12) if mb % 2 == 0 else Color(0.3, 0.32, 0.35), 0.6, 0.3)
				k.box(Vector3(0.28, 0.2, 0.1), Vector3(dw * 0.5 + 0.6 + (mb % 2) * 0.3, y + 1.05 + (mb / 2) * 0.22, 0.06))
				k.style(BLACK, 0.5)
				k.box(Vector3(0.16, 0.015, 0.012), Vector3(dw * 0.5 + 0.6 + (mb % 2) * 0.3, y + 1.1 + (mb / 2) * 0.22, 0.112))

func _clothes_line(k: Kit, p: Vector3, rng: RandomNumberGenerator) -> void:
	k.style(DSTEEL, 0.5, 0.6)
	for sx in [-1.1, 1.1]:
		k.box(Vector3(0.04, 0.04, 0.7), p + Vector3(sx, 0, 0.35))
	k.style(Color(0.9, 0.9, 0.9), 0.7)
	for ln in 3:
		k.box(Vector3(2.2, 0.01, 0.01), p + Vector3(0, -0.01, 0.2 + ln * 0.2))
	var cols := [Color(0.85, 0.2, 0.2), Color(0.2, 0.4, 0.8), Color(0.95, 0.95, 0.9), Color(0.9, 0.75, 0.2), Color(0.3, 0.6, 0.35), Color(0.6, 0.3, 0.6)]
	for i in rng.randi_range(3, 6):
		k.style(cols[rng.randi_range(0, cols.size() - 1)], 0.95)
		var cz := 0.2 + rng.randi_range(0, 2) * 0.2
		var hgt := rng.randf_range(0.3, 0.6)
		k.box(Vector3(rng.randf_range(0.25, 0.45), hgt, 0.01), p + Vector3(-0.9 + i * 0.35, -hgt * 0.5 - 0.01, cz))

# ======================================================== SIGN LIBRARY ====
## Physical traffic sign: galvanised pole, clamp brackets, aluminium plate
## with rolled rim, rivets, reflective face and raised glyphs. `face` =
## direction the sign looks at (towards approaching drivers).
func road_sign(kind: String, p: Vector3, face: Vector3, label := "", limit := 0) -> void:
	# v19: never plant a pole (it has a collider) inside a flyover mouth —
	# v18 put a speed-sign pole at (96.6, -221) on the west ramp lane.
	# v36: poles that landed on the carriageway move to the sidewalk
	var moved: Vector3 = C.to_sidewalk(p)
	if moved == Vector3.INF:
		stats["signs_skipped"] = int(stats.get("signs_skipped", 0)) + 1
		return
	p = moved
	if C._blocked(p):
		stats["signs_skipped"] = int(stats.get("signs_skipped", 0)) + 1
		return
	stats.signs += 1
	var k := chunk(p, 160)
	k.T = Transform3D.IDENTITY
	var rot := Basis(Vector3.UP, atan2(face.x, face.z))
	var ph := 2.6
	var wide := kind == "street" or kind == "direction"
	if wide: ph = 3.0
	k.style(STEEL, 0.35, 0.8)
	k.cyl(0.045, ph, p + Vector3(0, ph * 0.5, 0), 8, true, true)
	k.cyl(0.11, 0.04, p + Vector3(0, 0.02, 0), 8)
	k.style(DSTEEL, 0.5, 0.6)
	k.cyl(0.05, 0.05, p + Vector3(0, ph + 0.02, 0), 8)
	var c := p + Vector3(0, ph - 0.35, 0) + rot * Vector3(0, 0, 0.07)
	# clamp brackets
	k.style(STEEL, 0.3, 0.9)
	for cy in [-0.18, 0.18]:
		k.box(Vector3(0.14, 0.05, 0.12), c + Vector3(0, cy, 0) + rot * Vector3(0, 0, -0.04), rot)
	var poly: PackedVector2Array
	var face_col := WHITE
	var rim_col := RED
	var inner := 0.0
	match kind:
		"stop":
			poly = Kit.ngon_poly(0.42, 8, PI / 8.0); face_col = RED; rim_col = WHITE; inner = 0.38
		"speed40", "speed":
			poly = Kit.circle_poly(0.4, 24); face_col = WHITE; rim_col = RED; inner = 0.32
		"no_uturn", "no_entry":
			poly = Kit.circle_poly(0.4, 24); face_col = WHITE; rim_col = RED; inner = 0.32
		"ahead", "right_only":
			poly = Kit.circle_poly(0.4, 24); face_col = Color(0.05, 0.3, 0.7); rim_col = WHITE; inner = 0.37
		"ramp", "curve_left", "curve_right", "bumps":
			poly = Kit.tri_poly(0.5); face_col = WHITE; rim_col = RED; inner = 0.38
		"parking", "emergency":
			poly = Kit.rrect_poly(0.7, 0.7, 0.06, 2); face_col = Color(0.05, 0.3, 0.7) if kind == "parking" else Color(0.1, 0.5, 0.25); rim_col = WHITE; inner = 0.0
		_:
			poly = Kit.rrect_poly(1.9, 0.5, 0.05, 2); face_col = Color(0.05, 0.3, 0.62) if kind != "direction" else Color(0.05, 0.42, 0.22); rim_col = WHITE; inner = 0.0
	# metal back + rim + reflective face (slightly emissive = retro-reflection)
	k.style(Color(0.55, 0.57, 0.6), 0.4, 0.85)
	k.extrude(poly, 0.02, c - rot * Vector3(0, 0, 0.01), rot)
	k.style(rim_col, 0.35, 0.0, 0.25)
	k.extrude(poly, 0.012, c + rot * Vector3(0, 0, 0.01), rot)
	if inner > 0.0:
		var ip: PackedVector2Array
		match kind:
			"stop": ip = Kit.ngon_poly(inner, 8, PI / 8.0)
			"ramp", "curve_left", "curve_right", "bumps": ip = Kit.tri_poly(inner)
			_: ip = Kit.circle_poly(inner, 24)
		k.style(face_col, 0.35, 0.0, 0.25)
		k.extrude(ip, 0.012, c + rot * Vector3(0, 0, 0.016), rot)
	var g := c + rot * Vector3(0, 0, 0.032)
	match kind:
		"stop":
			k.style(WHITE, 0.4, 0.0, 0.35)
			k.text("STOP", font_digits, 0.16, g + Vector3(0, 0.05, 0), rot, 0.008)
			k.text("قف", font, 0.09, g + Vector3(0, -0.15, 0), rot, 0.008)
		"speed40", "speed":
			k.style(BLACK, 0.5)
			k.text(str(limit if limit > 0 else 40), font_digits, 0.3, g, rot, 0.01)
		"no_uturn":
			k.style(BLACK, 0.5)
			var prev := g + rot * Vector3(0.1, -0.18, 0)
			for t in range(0, 10):
				var a := PI * t / 9.0
				var q := g + rot * Vector3(cos(a) * 0.1, 0.06 + sin(a) * 0.1, 0)
				k.beam(prev if t > 0 else g + rot * Vector3(0.1, -0.18, 0), q, 0.045)
				prev = q
			k.beam(prev, g + rot * Vector3(-0.1, -0.08, 0), 0.045)
			k.extrude(Kit.tri_poly(0.07, true), 0.01, g + rot * Vector3(-0.1, -0.1, 0), rot)
			k.style(RED, 0.4, 0.0, 0.25)
			k.box(Vector3(0.07, 0.62, 0.012), g + rot * Vector3(0, 0, 0.005), rot * Basis(Vector3.BACK, PI * 0.25))
		"ahead":
			k.style(WHITE, 0.4, 0.0, 0.3)
			k.extrude(Kit.arrow_poly(0.5, 0.36), 0.01, g + rot * Vector3(0, -0.25, 0), rot)
		"right_only":
			k.style(WHITE, 0.4, 0.0, 0.3)
			k.extrude(Kit.arrow_poly(0.5, 0.36), 0.01, g + rot * Vector3(-0.25, 0, 0), rot * Basis(Vector3.BACK, -PI * 0.5))
		"ramp":
			k.style(BLACK, 0.5)
			k.extrude(PackedVector2Array([Vector2(-0.22, -0.13), Vector2(0.22, -0.13), Vector2(0.22, 0.05)]), 0.01, g, rot)
			k.text("منحدر", font, 0.06, g + Vector3(0, -0.23, 0) + rot * Vector3(0, 0, 0.0), rot, 0.006)
		"curve_left", "curve_right":
			k.style(BLACK, 0.5)
			var sgn := -1.0 if kind == "curve_left" else 1.0
			var prev := g + rot * Vector3(0, -0.18, 0)
			for t in range(1, 8):
				var u := t / 7.0
				var q := g + rot * Vector3(sgn * 0.12 * sin(u * PI * 0.5) * u, -0.18 + u * 0.3, 0)
				k.beam(prev, q, 0.05)
				prev = q
		"bumps":
			k.style(BLACK, 0.5)
			for bx in [-0.1, 0.1]:
				k.extrude(Kit.circle_poly(0.08, 10), 0.01, g + rot * Vector3(bx, -0.12, 0), rot)
			k.text(label if label != "" else "مطب", font, 0.06, g + Vector3(0, -0.24, 0), rot, 0.006)
		"parking":
			k.style(WHITE, 0.4, 0.0, 0.35)
			k.text("P", font_digits, 0.42, g, rot, 0.012)
		"emergency":
			k.style(WHITE, 0.4, 0.0, 0.35)
			k.box(Vector3(0.36, 0.11, 0.01), g + Vector3(0, 0.06, 0), rot)
			k.box(Vector3(0.11, 0.36, 0.01), g + Vector3(0, 0.06, 0), rot)
			k.text("طوارئ", font, 0.06, g + Vector3(0, -0.22, 0), rot, 0.006)
		_:
			k.style(WHITE, 0.4, 0.0, 0.35)
			k.text(label, font, 0.15, g, rot, 0.008)
	# rivets
	k.style(Color(0.85, 0.85, 0.86), 0.3, 0.9)
	for ry in [-0.18, 0.18]:
		k.cyl(0.015, 0.012, c + Vector3(0, ry, 0) + rot * Vector3(0, 0, 0.034), 6, true, false, rot * Basis(Vector3.RIGHT, PI * 0.5))
