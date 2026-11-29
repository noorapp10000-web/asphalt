extends RefCounted
## v48 — "حي السيدة زينب": a new Cairo district north of the old city
## (build-time only, baked by tools/bake_city.gd, same style as egypt_v47.gd).
##
## Real Sketchfab models (CC-BY, see CREDITS.md) live in
## res://assets/city/v48/models/<key>.glb. They are merged once into one mesh
## per model (scale, facade direction and base fixed here, see SPEC) and drawn
## as MultiMeshInstance3D per cell with visibility ranges. Per-building paint
## colour travels as MultiMesh instance colour (one draw call per surface).
##
## District layout (x = east, z = south; the old city ends at z = -282.5):
##   * main axis (محور) x = 0: 3 + 3 lanes, raised median with palms
##   * side streets (2 lanes) x = ±180, ±270 and z = -370, -460, -550, -640
##   * alleys (حواري, 7 m, no pavement) x = ±90 + inside the hawari block
##   * roundabout "ميدان السيدة زينب" at (0, -460) with fountain + lanterns
##   * green pedestrian bridge over the axis, corniche + canal at the north edge
## Landmarks: new police station (replaces the old one in the old city),
## hospital, Coptic church (replaces the v47 kit church), grand mosque,
## Abu El-Dahab mosque, zawya, fire station, club, school, metro, post office,
## bank + ATM, covered market, cinema.

const ENABLED := true          # v48 district on / off (link lines in city.gd)
const RAMADAN := true          # Ramadan lanterns + bunting over the alleys
const Kit := preload("res://scripts/city_kit.gd")
const HolyKit := preload("res://scripts/holy_kit.gd")
const MD := "res://assets/city/v48/models/%s.glb"
const TX := "res://assets/city/v48/textures/%s.png"
const G := 0.15

# ------------------------------------------------------------- layout ----
const ZS0 := -282.5                       # south edge of the district
const XS := [-270.0, -180.0, -90.0, 0.0, 90.0, 180.0, 270.0]
const XHW := [6.0, 6.0, 3.5, 12.0, 3.5, 6.0, 6.0]
const ZS := [-370.0, -460.0, -550.0, -640.0]
const ZHW := 6.0
const Z_END := -646.0                     # north kerb of the last road
const SQ := Vector3(0, 0, -460)
const SQ_R := 34.0                        # roundabout outer edge
const SQ_ISL := 15.0                      # central island
const MEDIAN := 1.6                       # half width of the axis median
const BRIDGE_Z := -415.0
const LINK_X := [-270.0, -180.0, 0.0, 180.0, 270.0]   # roads joining the ring road

const RED := Color(0.75, 0.08, 0.06)
const GREEN := Color(0.12, 0.42, 0.22)
const DGREEN := Color(0.08, 0.3, 0.16)
const BLUE := Color(0.08, 0.26, 0.6)
const YEL := Color(0.96, 0.78, 0.1)
const WHITE := Color(0.94, 0.93, 0.9)
const BLACK := Color(0.05, 0.05, 0.05)
const STEEL := Color(0.6, 0.62, 0.64)
const DSTEEL := Color(0.2, 0.21, 0.23)
const CONC := Color(0.66, 0.65, 0.62)
const ASPH := Color(0.17, 0.17, 0.18)
const RUST := Color(0.45, 0.24, 0.12)
const WOOD := Color(0.5, 0.32, 0.17)
const SCHOOL_BEIGE := Color(0.93, 0.8, 0.52)
const PAINTS := [Color(1, 1, 1), Color(1.0, 0.93, 0.8), Color(1.0, 0.84, 0.76), Color(1.0, 0.95, 0.72), Color(0.92, 0.9, 0.86)]

## model key -> [mode, value, yaw_fix, y_offset]
##   mode "h" = scale to this height, "l" = longest footprint side, "s" = scale
##   yaw_fix turns the facade to +Z; y_offset (after scale) moves the base.
const SPEC := {
	"mosque_grand": ["h", 52.0, 0.0, 0.0], "mosque_dahab": ["h", 17.0, 0.0, 0.0],
	"minaret_v2": ["h", 11.5, 0.0, 0.0], "zawya": ["h", 8.0, 0.0, 0.0],
	"police_station": ["h", 13.0, 0.0, 0.0], "guard_booth": ["s", 1.0, 0.0, 0.0],
	"police_car": ["s", 0.95, 0.0, 0.0], "hospital": ["h", 21.0, 0.0, 0.0],
	"church": ["h", 24.0, 0.0, 0.0], "fire_station": ["s", 1.2, 0.0, 0.0],
	"school": ["h", 12.0, 0.0, 0.0], "metro": ["s", 1.0, 0.0, -8.1],
	"footbridge": ["s", 1.6, PI * 0.5, 0.0], "billboard": ["h", 10.0, -PI * 0.5, 0.0],
	"market_stall": ["h", 3.0, 0.0, 0.0], "fruit_boxes": ["s", 1.0, 0.0, 0.0],
	"atm": ["h", 1.9, -PI * 0.5, 0.0], "mailbox": ["h", 1.3, 0.0, 0.0],
	"fountain": ["l", 9.0, 0.0, 0.0],
	"b_5storey": ["h", 16.5, 0.0, 0.0], "b_arab2": ["h", 6.6, -PI * 0.5, 0.0],
	"b_arabic4": ["h", 7.0, 0.0, 0.0], "b_arabic6": ["h", 7.0, 0.0, 0.0],
	"b_asian_tower": ["h", 40.0, 0.0, 0.0], "b_brick": ["h", 10.0, 0.0, 0.0],
	"b_brook_row": ["s", 1.0, -PI * 0.5, 0.0], "b_brook_twin": ["s", 1.0, 0.0, 0.0],
	"b_dbrick": ["s", 1.0, 0.0, 0.0], "b_highrise": ["h", 48.0, 0.0, 0.0],
	"b_jade": ["s", 1.0, 0.0, 0.0], "b_khrush": ["h", 15.6, -PI * 0.5, 0.0],
	"b_old_me": ["h", 7.0, 0.0, 0.0], "b_panelka": ["s", 1.0, 0.0, 0.0],
	"b_psx_apt": ["h", 18.0, 0.0, 0.0], "b_villa": ["s", 1.0, 0.0, 0.0],
	"palm_arabic": ["h", 9.5, 0.0, 0.0], "palm_coconut": ["h", 11.0, 0.0, 0.0],
	"lamp_cobra": ["h", 9.0, 0.0, 0.0], "lamp_heritage": ["h", 4.5, 0.0, 0.0],
	"traffic_light": ["s", 1.0, 0.0, 0.0], "bus_stop": ["h", 2.8, 0.0, 0.0],
	"kiosk": ["h", 2.7, 0.0, 0.0], "dumpster": ["h", 1.4, 0.0, 0.0],
	"bench": ["s", 1.6, 0.0, 0.0], "concrete_barrier": ["s", 0.55, 0.0, 0.0],
	"road_barrier": ["h", 1.2, -PI * 0.5, 0.0], "scooter": ["s", 0.8, 0.0, 0.0],
	"motorbike": ["l", 2.1, 0.0, 0.0], "bicycle": ["l", 1.75, 0.0, 0.0],
	"plastic_chairs": ["s", 1.0, 0.0, 0.0], "hookah": ["h", 0.75, 0.0, 0.0],
	"payphone": ["h", 0.55, 0.0, 0.0], "dog": ["l", 0.8, 0.0, 0.0],
	"kebab_cart": ["h", 2.4, 0.0, 0.0],
}
## Residential library (Sketchfab): [key, kind]  kind: tower / block / low
const LIB := [["b_5storey", "block"], ["b_arab2", "low"], ["b_arabic4", "low"], ["b_arabic6", "low"],
	["b_asian_tower", "tower"], ["b_brick", "block"], ["b_brook_row", "block"], ["b_brook_twin", "block"],
	["b_dbrick", "tower"], ["b_highrise", "tower"], ["b_jade", "block"], ["b_khrush", "block"],
	["b_old_me", "low"], ["b_panelka", "block"], ["b_psx_apt", "block"], ["b_villa", "low"]]
const SHOPS := [["فول وطعمية", "foul"], ["كشري أبو طارق", "koshary"], ["عصير قصب", "juice"], ["فرن عيش بلدي", "bakery"],
	["جزارة الأمانة", "butcher"], ["قهوة الحاج", "ahwa"], ["صيدلية الشفا", "pharmacy"], ["حلاق المودة", "barber"],
	["ورشة كاوتش", "tyres"], ["موبايلات النور", "mobile"], ["مكوجي", "ironing"], ["سوبر ماركت البركة", "market"],
	["عطارة", "attara"], ["قهوة البورصة", "ahwa"], ["مخبز أفرنجي", "bakery"], ["ورشة ميكانيكا", "tyres"]]
const STREETS_NS := ["ش. عبد المجيد اللبان", "ش. بورسعيد", "حارة السقايين", "محور السيدة زينب", "حارة الدرب", "ش. السد", "ش. مراسينا"]
const STREETS_EW := ["ش. قدري", "ش. السيدة زينب", "ش. خيرت", "كورنيش الترعة"]

var C: Node3D
var font: Font
var rng := RandomNumberGenerator.new()
var meshes := {}
var aabbs := {}
var inst := {}            # "name|vis" -> Array[[Transform3D, Color]]
var far := {}             # "key|begin|end" -> [mesh, mat, Array[Transform3D]]
var chunks := {}
var blocks: Array = []    # [Rect2, kind, curb_h]
var used: Array[Vector3] = []
var shots: Array = []     # [name, pos, look] for screenshots / tests
var _mats := {}
var stats := {"models": 0, "props": 0, "buildings": 0, "landmarks": 0, "bumps": 0, "signals": 0, "lamps": 0, "palms": 0, "signs": 0, "shops": 0}

func setup(city: Node3D) -> void:
	C = city
	rng.seed = 48_2026
	font = load("res://assets/fonts/Almarai-Bold.ttf")

## Area claimed by the district (outer city skips it).
static func zone() -> Rect2:
	return Rect2(-292.0, -690.0, 584.0, 690.0 - 282.0)

# ============================================================ models =====
func model(name: String) -> ArrayMesh:
	if meshes.has(name):
		return meshes[name]
	var ps: PackedScene = load(MD % name)
	var root: Node = ps.instantiate()
	var spec: Array = SPEC.get(name, ["s", 1.0, 0.0, 0.0])
	var parts: Array = []
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		if mi.mesh == null:
			continue
		var xf := Transform3D.IDENTITY
		var p: Node = mi
		while p != null and p != root:
			if p is Node3D:
				xf = (p as Node3D).transform * xf
			p = p.get_parent()
		parts.append([mi, Transform3D(Basis(Vector3.UP, float(spec[2])), Vector3.ZERO) * xf])
	var box := AABB()
	var first := true
	for pr in parts:
		var bb: AABB = (pr[1] as Transform3D) * (pr[0] as MeshInstance3D).mesh.get_aabb()
		box = bb if first else box.merge(bb)
		first = false
	var s := float(spec[1])
	match String(spec[0]):
		"h": s = float(spec[1]) / maxf(box.size.y, 0.001)
		"l": s = float(spec[1]) / maxf(maxf(box.size.x, box.size.z), 0.001)
	var off := Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3.ZERO) * Transform3D(Basis(), Vector3(-box.get_center().x, -box.position.y, -box.get_center().z))
	off.origin.y += float(spec[3])
	var by_mat := {}
	var order: Array = []
	for pr in parts:
		var mi: MeshInstance3D = pr[0]
		for si in mi.mesh.get_surface_count():
			var mat: Material = mi.get_surface_override_material(si)
			if mat == null:
				mat = mi.mesh.surface_get_material(si)
			if not by_mat.has(mat):
				by_mat[mat] = SurfaceTool.new()
				order.append(mat)
			var src: Mesh = mi.mesh
			var ssi := si
			var sa := mi.mesh.surface_get_arrays(si)
			if sa[Mesh.ARRAY_BONES] != null or sa[Mesh.ARRAY_WEIGHTS] != null or sa[Mesh.ARRAY_CUSTOM0] != null:
				# rigged / custom-attribute surfaces: keep only static geometry
				for ai in [Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS, Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3]:
					sa[ai] = null
				var tmp := ArrayMesh.new()
				tmp.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sa)
				src = tmp
				ssi = 0
			(by_mat[mat] as SurfaceTool).append_from(src, ssi, off * (pr[1] as Transform3D))
	var out := ArrayMesh.new()
	for mat in order:
		var st: SurfaceTool = by_mat[mat]
		st.commit(out)
		var m: Material = mat.duplicate() if mat != null else StandardMaterial3D.new()
		if m is BaseMaterial3D:
			var bm := m as BaseMaterial3D
			bm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			bm.vertex_color_use_as_albedo = true      # MultiMesh instance colour = paint
			if bm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
				bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				bm.alpha_scissor_threshold = 0.4
		out.surface_set_material(out.get_surface_count() - 1, m)
	root.free()
	# strip baked vertex colours so the instance colour is the only tint
	var clean := ArrayMesh.new()
	for si in out.get_surface_count():
		var arr := out.surface_get_arrays(si)
		if arr[Mesh.ARRAY_VERTEX] == null or (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
			continue
		arr[Mesh.ARRAY_COLOR] = null
		# static props: drop skinning data (rigged Sketchfab models)
		arr[Mesh.ARRAY_BONES] = null
		arr[Mesh.ARRAY_WEIGHTS] = null
		clean.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		clean.surface_set_material(clean.get_surface_count() - 1, out.surface_get_material(si))
	meshes[name] = clean
	var sz := box.size * s
	aabbs[name] = AABB(Vector3(-sz.x * 0.5, float(spec[3]), -sz.z * 0.5), sz)
	stats.models += 1
	return clean

func size_of(name: String) -> Vector3:
	model(name)
	return (aabbs[name] as AABB).size

## Queues one instance of a Sketchfab model (front = local +Z).
func put(name: String, pos: Vector3, yaw := 0.0, vis := 120.0, tint := Color.WHITE) -> void:
	model(name)
	var k := "%s|%d" % [name, int(vis)]
	if not inst.has(k):
		inst[k] = []
	inst[k].append([Transform3D(Basis(Vector3.UP, yaw), pos), tint])
	stats.props += 1

## Model + simple box collider (scaled footprint).
func put_solid(name: String, pos: Vector3, yaw := 0.0, vis := 400.0, tint := Color.WHITE, shrink := 0.9) -> Vector3:
	put(name, pos, yaw, vis, tint)
	var sz := size_of(name)
	C._col_box(Vector3(sz.x * shrink, sz.y, sz.z * shrink), pos + Vector3(0, sz.y * 0.5, 0), yaw)
	return sz

func far_add(key: String, mesh: Mesh, mat: Material, xf: Transform3D, vbeg: float, vend: float) -> void:
	var k := "%s|%d|%d" % [key, int(vbeg), int(vend)]
	if not far.has(k):
		far[k] = [mesh, mat, []]
	(far[k][2] as Array).append(xf)

func chunk(p: Vector3, vis := 160) -> Kit:
	var cs := clampf(vis * 0.5, 40.0, 200.0)
	var ck := Vector3i(int(floor(p.x / cs)), int(floor(p.z / cs)), vis)
	if not chunks.has(ck):
		chunks[ck] = Kit.new()
	return chunks[ck]

func _free(p: Vector3, r: float) -> bool:
	for u in used:
		if Vector2(u.x - p.x, u.z - p.z).length() < r:
			return false
	return true

func tile_mat(name: String, scale: float) -> StandardMaterial3D:
	var key := "%s%.2f" % [name, scale]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(TX % name)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	m.roughness = 0.85
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_mats[key] = m
	return m

func yaw_to(d: Vector3) -> float:
	return atan2(d.x, d.z)

# ======================================================== entry points ===
## Called from city._build_perimeter: north side of the old ring road with
## openings where the district roads join (replaces the north hedge).
func north_edge(e: float, o: float) -> void:
	var gaps: Array = []
	for i in XS.size():
		if LINK_X.has(XS[i]):
			gaps.append(Vector2(float(XS[i]) - float(XHW[i]), float(XS[i]) + float(XHW[i])))
	var x := -o
	for g in gaps + [Vector2(o, o)]:
		var a := x
		var b: float = (g as Vector2).x
		if b - a > 0.5:
			C._slab(Vector3(b - a, C.CURB_H, C.SW), Vector3((a + b) * 0.5, C.CURB_H * 0.5, -(e + C.SW * 0.5)), C.mats.paving_grey)
			C._curb_line(Vector3(a, 0, -e), Vector3(b, 0, -e))
			C._curb_line(Vector3(a, 0, -o), Vector3(b, 0, -o))
			C._curb_line(Vector3(a, 0, -e), Vector3(a, 0, -o))
			C._curb_line(Vector3(b, 0, -e), Vector3(b, 0, -o))
		x = (g as Vector2).y
	# asphalt through the old pavement band at every link
	for g in gaps:
		var gg: Vector2 = g
		var r := Rect2(gg.x, -o - 0.5, gg.y - gg.x, C.SW + 1.0)
		C.road_rects.append(r)
		C._plane(r.size, Vector3(r.get_center().x, 0.013, r.get_center().y), C.mats.asphalt)

## Called from details.civic("police"): the new Sketchfab police station
## (قسم شرطة السيدة) replaces the old PoliceHQ kit building.
func police_block(o: Vector3, yaw: float, hx: float, hz: float) -> void:
	var rot := Basis(Vector3.UP, yaw)
	var P := func(x: float, z: float) -> Vector3: return o + rot * Vector3(x, 0, z)
	var k := Kit.new()
	# yard: white-blue walls, main building at the back, gate on the street
	k.style(Color(0.55, 0.56, 0.55), 0.9)
	k.box(Vector3(hx * 2.0 - 1.0, 0.04, hz * 2.0 - 1.0), P.call(0, 0) + Vector3(0, G + 0.02, 0), rot)
	var sz := size_of("police_station")
	var bz := -hz + sz.z * 0.5 + 3.0
	put_solid("police_station", P.call(0, bz) + Vector3(0, G, 0), yaw, 900.0)
	# eagle of the republic + name plate over the entrance
	var front: Vector3 = P.call(0, bz + sz.z * 0.5 + 0.4) + Vector3(0, G, 0)
	C.v18.light_box(k, front + Vector3(0, sz.y + 1.4, 0), rot, 12.0, 1.4, WHITE, BLUE, "قسم شرطة السيدة زينب", "وزارة الداخلية", 0.3, 0.6)
	_eagle(k, front + Vector3(0, sz.y + 3.2, 0), rot, 1.2)
	# perimeter wall (white with blue top) with a gate in the street side
	_compound(k, o, yaw, hx - 0.6, hz - 0.6, 2.4, WHITE, BLUE, 9.0)
	# guard booth + boom barrier + cones + jersey barriers in front
	var gp: Vector3 = P.call(6.5, hz - 2.5) + Vector3(0, G, 0)
	put_solid("guard_booth", gp, yaw + PI, 200.0)
	for q in 6:
		_cone(k, P.call(-5.0 + q * 1.4, hz + 1.5) + Vector3(0, G, 0))
	for q in 2:
		put("concrete_barrier", P.call(-10.0 + q * 20.0, hz - 6.0) + Vector3(0, G, 0), yaw + PI * 0.5, 160.0)
		C._col_box(Vector3(5.6, 1.0, 0.6), P.call(-10.0 + q * 20.0, hz - 6.0) + Vector3(0, G + 0.5, 0), yaw)
	# parked police box (static model, not a drivable car)
	for q in 2:
		put_solid("police_car", P.call(-hx + 7.0 + q * 3.2, hz - 9.0) + Vector3(0, G, 0), yaw + PI * 0.5, 220.0)
	_flag(k, P.call(-6.0, hz - 4.0) + Vector3(0, G, 0))
	k.instance(C, C._col, "V48PoliceStation", 0.0, true)
	stats.landmarks += 1
	shots.append(["police", P.call(0, hz + 34.0) + Vector3(0, 9, 0), P.call(0, 0) + Vector3(0, 6, 0)])

## Called from egypt_v47.terminal_block when its kit church is disabled:
## a real church model in the same yard (كنيسة السيدة العذراء).
func church_block(r: Rect2) -> void:
	var c := r.get_center()
	var k := Kit.new()
	var o := Vector3(c.x, G, c.y + 1.0)
	# v57: downloaded Sketchfab model replaced by a procedural Coptic church
	# (twin bell towers, brick bands, dome + crosses) -- one baked mesh.
	var kc := Kit.new()
	kc.frame(o, 0.0)
	HolyKit.coptic_church(kc, r.size.x * 0.8, r.size.y * 0.78)
	kc.instance(C, C._col, "V48ChurchBldg", 0.0, true)
	for s in [-1.0, 1.0]:
		_cross(k, o + Vector3(s * 9.0, 0, r.size.y * 0.5 - 2.0), 1.0, 3.5)
	C.v18.light_box(k, Vector3(c.x, G + 4.2, r.end.y - 1.2), Basis(), 8.0, 1.0, WHITE, Color(0.35, 0.15, 0.05), "كنيسة السيدة العذراء", "", 0.2, 0.5)
	var hx := r.size.x * 0.5 - 1.0
	var hz := r.size.y * 0.5 - 1.0
	_compound(k, Vector3(c.x, 0, c.y), 0.0, hx, hz, 2.0, Color(0.1, 0.1, 0.1), Color(0.85, 0.7, 0.3), 6.0, true)
	k.instance(C, C._col, "V48Church", 0.0, true)
	C._bld_rects.append(Rect2(r.position.x + 2.0, r.position.y + 2.0, r.size.x - 4.0, r.size.y - 4.0))
	C.details.place("كنيسة السيدة العذراء", "St. Mary Church", Vector3(c.x, 0, c.y), "church")
	stats.landmarks += 1
	shots.append(["church", Vector3(c.x, 8, r.end.y + 26.0), Vector3(c.x, 8, c.y)])

## Main pass (called from city._ready, before signs / batches are flushed).
func build() -> void:
	_ground_and_roads()
	_blocks()
	_square()
	_axis()
	_markings()
	_bumps()
	_signals()
	_street_signs()
	_landmarks()
	_residential()
	_street_furniture()
	_footbridge()
	_roadworks()
	_corniche()
	_edges()
	if RAMADAN:
		_ramadan()
	print("V48 stats ", stats)
	for s in shots:
		print("V48 shot ", s[0], " ", s[1], " ", s[2])

# =============================================================== roads ===
func _ground_and_roads() -> void:
	# one asphalt sheet under the whole district, blocks are raised on top
	var r := Rect2(-276.0, Z_END, 552.0, -278.0 - Z_END)
	var mi: MeshInstance3D = C._plane(r.size, Vector3(r.get_center().x, 0.012, r.get_center().y), C.mats.asphalt)
	mi.name = "V48Asphalt"
	# drivable rects for GPS / map
	for i in XS.size():
		var x: float = XS[i]
		var h: float = XHW[i]
		C.road_rects.append(Rect2(x - h, Z_END, h * 2.0, -278.0 - Z_END))
	for z in ZS:
		C.road_rects.append(Rect2(-276.0, float(z) - ZHW, 552.0, ZHW * 2.0))
	C.road_rects.append(Rect2(SQ.x - SQ_R, SQ.z - SQ_R, SQ_R * 2.0, SQ_R * 2.0))

func _block_rects() -> Array:
	var out := []
	var zb := [ZS0, ZS[0], ZS[1], ZS[2], ZS[3]]
	for row in 4:
		var z1: float = (zb[row] as float) - (0.0 if row == 0 else ZHW)
		var z0: float = (zb[row + 1] as float) + ZHW
		for col in 6:
			var x0: float = XS[col] + XHW[col]
			var x1: float = XS[col + 1] - XHW[col + 1]
			out.append([Rect2(x0, z0, x1 - x0, z1 - z0), Vector2i(col, row)])
	return out

const KINDS := {
	Vector2i(0, 0): "school", Vector2i(1, 0): "market", Vector2i(2, 0): "metro", Vector2i(3, 0): "bank_post",
	Vector2i(4, 0): "mosque", Vector2i(5, 0): "fire",
	Vector2i(0, 1): "club", Vector2i(1, 1): "res", Vector2i(2, 1): "towers", Vector2i(3, 1): "towers",
	Vector2i(4, 1): "hospital", Vector2i(5, 1): "res",
	Vector2i(0, 2): "res", Vector2i(1, 2): "hawari", Vector2i(2, 2): "cinema", Vector2i(3, 2): "towers",
	Vector2i(4, 2): "dahab", Vector2i(5, 2): "res",
	Vector2i(0, 3): "low", Vector2i(1, 3): "low", Vector2i(2, 3): "res", Vector2i(3, 3): "res",
	Vector2i(4, 3): "res", Vector2i(5, 3): "low",
}

## Raised pavement blocks (checker / grey tiles), varying kerb heights,
## kerbs painted black-white at the corners and along the square's curve.
func _blocks() -> void:
	var cut := Kit.circle_poly(SQ_R + 4.5, 40)
	for i in cut.size():
		cut[i] += Vector2(SQ.x, SQ.z)
	for e in _block_rects():
		var r: Rect2 = e[0]
		var key: Vector2i = e[1]
		var kind: String = KINDS.get(key, "res")
		var h := rng.randf_range(0.12, 0.24)
		if kind == "hawari" or kind == "low":
			h = 0.12
		var poly := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
		var near_sq := r.grow(SQ_R + 5.0).has_point(Vector2(SQ.x, SQ.z))
		if near_sq:
			var cl := Geometry2D.clip_polygons(poly, cut)
			if cl.size() > 0:
				poly = cl[0]
		var mat := tile_mat("tiles_checker", 0.5) if (key.x + key.y) % 2 == 0 or kind in ["mosque", "metro", "bank_post", "school"] else tile_mat("tiles_grey", 0.5)
		_poly_slab(poly, h, mat, "V48Block_%d_%d" % [key.x, key.y])
		_kerbs(poly, h)
		_broken_bits(r, h)
		blocks.append([r, kind, h, key])
		if kind == "club":
			C._park_rects.append(r)

## Extruded slab with top at y = h, world-UV tiles, trimesh collider.
func _poly_slab(poly: PackedVector2Array, h: float, mat: Material, nm: String) -> void:
	var idx := Geometry2D.triangulate_polygon(poly)
	if idx.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()
	for t in range(0, idx.size(), 3):
		for q in [0, 2, 1]:
			var p := poly[idx[t + q]]
			st.set_normal(Vector3.UP)
			st.set_uv(p * 0.5)
			st.add_vertex(Vector3(p.x, h, p.y))
			faces.append(Vector3(p.x, h, p.y))
	var ccw := 0.0
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		ccw += a.x * b.y - b.x * a.y
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var e := b - a
		var n2 := Vector2(e.y, -e.x).normalized() * (-1.0 if ccw > 0.0 else 1.0)
		var nn := Vector3(n2.x, 0, n2.y)
		var A := Vector3(a.x, -0.05, a.y)
		var B := Vector3(b.x, -0.05, b.y)
		var A2 := Vector3(a.x, h, a.y)
		var B2 := Vector3(b.x, h, b.y)
		var tri := [A, B, B2, A, B2, A2] if ccw > 0.0 else [A, B2, B, A, A2, B2]
		for v in tri:
			st.set_normal(nn)
			st.set_uv(Vector2((v as Vector3).x + (v as Vector3).z, (v as Vector3).y) * 0.5)
			st.add_vertex(v)
			faces.append(v)
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	C.add_child(mi)
	# collision: convex slab (top + a deep base) when the outline is convex,
	# so a fast hit on the kerb can never push a car through the thin walls
	# into the ground; concave outlines (blocks clipped by the square) are
	# split into convex parts.
	for part in Geometry2D.decompose_polygon_in_convex(poly):
		var pts := PackedVector3Array()
		for q in (part as PackedVector2Array):
			pts.append(Vector3(q.x, h, q.y))
			pts.append(Vector3(q.x, -1.0, q.y))
		var cs := CollisionShape3D.new()
		var sh := ConvexPolygonShape3D.new()
		sh.points = pts
		cs.shape = sh
		C._col.add_child(cs)

func _kerbs(poly: PackedVector2Array, h: float) -> void:
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var L := a.distance_to(b)
		if L < 0.05:
			continue
		var d := (b - a) / L
		var k := chunk(Vector3(a.x, 0, a.y), 160)
		var rot := Basis(Vector3.UP, atan2(d.x, d.y))
		var curved := L < 6.0
		var t := 0.0
		var seg := 0
		while t < L - 0.01:
			var sl := minf(0.5 if curved or t < 5.0 or t > L - 5.0 else L, L - t)
			var m := a + d * (t + sl * 0.5)
			var painted := curved or t < 5.0 or t > L - 5.0
			if painted:
				k.style(WHITE if seg % 2 == 0 else BLACK, 0.7)
			else:
				k.style(Color(0.72, 0.71, 0.68), 0.85)
			k.box(Vector3(0.22, h + 0.03, sl), Vector3(m.x, (h + 0.03) * 0.5 - 0.01, m.y), rot)
			t += sl
			seg += 1

func _broken_bits(r: Rect2, h: float) -> void:
	for q in rng.randi_range(2, 5):
		var p := Vector3(rng.randf_range(r.position.x + 1.0, r.end.x - 1.0), h + 0.004, r.position.y + rng.randf_range(0.6, 2.4) if rng.randf() < 0.5 else r.end.y - rng.randf_range(0.6, 2.4))
		var k := chunk(p, 90)
		k.style(Color(0.33, 0.31, 0.28), 0.95)
		k.extrude(Kit.ngon_poly(rng.randf_range(0.3, 0.8), rng.randi_range(5, 7), rng.randf()), 0.01, p, Basis(Vector3.RIGHT, -PI * 0.5))

# ============================================================== square ===
func _square() -> void:
	var k := Kit.new()
	var c := SQ
	# island: raised ring kerb painted b/w, grass, fountain, palms, lanterns
	var isl := Kit.circle_poly(SQ_ISL, 36)
	for i in isl.size():
		isl[i] += Vector2(c.x, c.z)
	_poly_slab(isl, 0.3, C.mats.grass, "V48SquareIsland")
	for i in isl.size():
		var a := isl[i]
		var b := isl[(i + 1) % isl.size()]
		var m := (a + b) * 0.5
		var d := (b - a).normalized()
		k.style(WHITE if i % 2 == 0 else BLACK, 0.7)
		k.box(Vector3(0.3, 0.36, a.distance_to(b) + 0.05), Vector3(m.x, 0.17, m.y), Basis(Vector3.UP, atan2(d.x, d.y)))
	k.style(Color(0.85, 0.82, 0.76), 0.6)
	k.cyl(5.6, 0.45, c + Vector3(0, 0.3 + 0.22, 0), 28, true, true)
	put("fountain", c + Vector3(0, 0.75, 0), 0.0, 600.0)
	C._col_cyl(5.0, 3.0, c + Vector3(0, 1.5, 0))
	k.style(Color(0.2, 0.45, 0.75), 0.05, 0.0, 0.15)
	k.cyl(4.6, 0.05, c + Vector3(0, 0.78, 0), 28)
	for q in 8:
		var a := TAU * q / 8.0
		var p := c + Vector3(cos(a), 0, sin(a)) * 11.0 + Vector3(0, 0.3, 0)
		if q % 2 == 0:
			_palm(p)
		else:
			put("lamp_heritage", p, a, 220.0)
			_bulb(p + Vector3(0, 4.2, 0), true)
	# name board of the square
	C.v18.light_box(k, c + Vector3(0, 2.4, SQ_ISL - 1.2), Basis(), 7.0, 1.0, GREEN, WHITE, "ميدان السيدة زينب", "", 0.25, 0.7)
	k.style(DSTEEL, 0.5, 0.7)
	for s in [-1.0, 1.0]:
		k.box(Vector3(0.15, 2.0, 0.15), c + Vector3(s * 3.2, 1.0, SQ_ISL - 1.2), Basis())
	# roundabout lane arrows
	for q in 8:
		var a := TAU * q / 8.0 + 0.2
		var p := c + Vector3(cos(a), 0, sin(a)) * ((SQ_ISL + SQ_R) * 0.5) + Vector3(0, 0.024, 0)
		var dirv := Vector3(-sin(a), 0, cos(a))   # counter-clockwise (right-hand traffic)
		k.style(WHITE.darkened(0.15), 0.8)
		k.extrude(Kit.arrow_poly(3.0, 0.9), 0.01, p, Basis(Vector3.UP, yaw_to(dirv)) * Basis(Vector3.RIGHT, -PI * 0.5))
	k.instance(C, C._col, "V48Square", 0.0, true)
	C._park_rects.append(Rect2(c.x - SQ_ISL, c.z - SQ_ISL, SQ_ISL * 2.0, SQ_ISL * 2.0))
	C.details.place("ميدان السيدة زينب", "Sayeda Zeinab Square", c, "city")
	stats.landmarks += 1
	shots.append(["square", c + Vector3(30, 14, 30), c + Vector3(0, 2, 0)])

# ================================================================ axis ===
## Raised median with palms + lane markings for the 3+3 lane axis.
func _axis() -> void:
	var segs := [[-278.0, SQ.z + SQ_R], [SQ.z - SQ_R, Z_END]]
	for s in segs:
		var z0: float = s[0]
		var z1: float = s[1]
		# median pieces between cross streets
		var cuts := [z0]
		for z in ZS:
			if float(z) < z0 and float(z) > z1 and absf(float(z) - SQ.z) > 1.0:
				cuts.append(float(z) + ZHW + 2.0)
				cuts.append(float(z) - ZHW - 2.0)
		cuts.append(z1)
		for q in range(0, cuts.size() - 1, 2):
			var a: float = cuts[q] - (2.0 if q == 0 else 0.0)
			var b: float = cuts[q + 1] + (2.0 if q + 1 == cuts.size() - 1 else 0.0)
			if a - b < 4.0:
				continue
			var poly := PackedVector2Array([Vector2(-MEDIAN, b), Vector2(MEDIAN, b), Vector2(MEDIAN, a), Vector2(-MEDIAN, a)])
			_poly_slab(poly, 0.25, C.mats.grass, "V48Median")
			_kerbs(poly, 0.25)
			var z := a - 6.0
			while z > b + 4.0:
				_palm(Vector3(0, 0.25, z))
				z -= 14.0

func _palm(p: Vector3) -> void:
	var nm := "palm_arabic" if rng.randf() < 0.6 else "palm_coconut"
	put(nm, p, rng.randf() * TAU, 90.0, Color(1, 1, 1).darkened(rng.randf() * 0.15))
	C._col_cyl(0.28, 3.0, p + Vector3(0, 1.5, 0))
	# far LOD: billboard-ish low palm (trunk + crown) beyond 80 m
	var h := size_of(nm).y
	far_add("palm_far_trunk", C._cyl_mesh(0.18, 0.26, 1.0, 5), C.mats.trunk, Transform3D(Basis.from_scale(Vector3(1, h * 0.85, 1)), p + Vector3(0, h * 0.42, 0)), 80.0, 500.0)
	far_add("palm_far_crown", C._sphere_mesh(1.0, 6), C.mats.foliage_palm, Transform3D(Basis.from_scale(Vector3(3.2, 1.0, 3.2)), p + Vector3(0, h * 0.88, 0)), 80.0, 500.0)
	stats.palms += 1

# =========================================================== markings ====
func _rng_fade(c: Color) -> Color:
	return c.lerp(ASPH, rng.randf_range(0.0, 0.45))

## Dashed lane lines, yellow edge lines, zebras, stop lines, arrows, "قف",
## patches, cracks, oil, manholes. Faded and broken like the real thing.
func _markings() -> void:
	# north-south roads
	for i in XS.size():
		var x: float = XS[i]
		var h: float = XHW[i]
		var stops := [-278.0]
		for z in ZS:
			stops.append(float(z))
		for q in stops.size() - 1:
			var za: float = stops[q] - (0.0 if q == 0 else ZHW)
			var zb: float = stops[q + 1] + ZHW
			if i == 3 and (za > SQ.z - SQ_R and zb < SQ.z + SQ_R):
				pass
			if i == 3:
				if za > SQ.z and zb < SQ.z + SQ_R:
					zb = SQ.z + SQ_R
				elif za < SQ.z and za > SQ.z - SQ_R:
					za = SQ.z - SQ_R
			_road_marks(Vector3(x, 0, za), Vector3(x, 0, zb), h, i == 3, i == 2 or i == 4)
	# east-west roads
	for z in ZS:
		for i in XS.size() - 1:
			var xa: float = XS[i] + XHW[i]
			var xb: float = XS[i + 1] - XHW[i + 1]
			if absf(float(z) - SQ.z) < 1.0:
				if i == 2: xb = SQ.x - SQ_R
				if i == 3: xa = SQ.x + SQ_R
			_road_marks(Vector3(xa, 0, z), Vector3(xb, 0, z), ZHW, false, false)
	# wear: patches, cracks, oil, manholes
	for q in 260:
		var onx := rng.randf() < 0.5
		var p: Vector3
		if onx:
			var i := rng.randi() % XS.size()
			p = Vector3(float(XS[i]) + rng.randf_range(-float(XHW[i]) + 0.8, float(XHW[i]) - 0.8), 0.021, rng.randf_range(Z_END + 4.0, -282.0))
		else:
			p = Vector3(rng.randf_range(-270.0, 270.0), 0.021, float(ZS[rng.randi() % ZS.size()]) + rng.randf_range(-ZHW + 0.8, ZHW - 0.8))
		if Vector2(p.x - SQ.x, p.z - SQ.z).length() < SQ_ISL + 1.0 or absf(p.x) < MEDIAN + 0.3:
			continue
		var k := chunk(p, 120)
		var flat := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, -PI * 0.5)
		match q % 4:
			0:
				k.style(Color(0.11, 0.11, 0.115), 0.85)
				k.extrude(Kit.ngon_poly(rng.randf_range(0.8, 2.4), rng.randi_range(5, 8), rng.randf()), 0.006, p, flat)
			1:
				k.style(Color(0.06, 0.06, 0.06), 0.9)
				var a := p
				for s in rng.randi_range(4, 9):
					var b := a + Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.6, 0.6))
					var L := a.distance_to(b)
					if L > 0.05:
						k.box(Vector3(0.025, 0.004, L), (a + b) * 0.5, Basis(Vector3.UP, yaw_to(b - a)))
					a = b
			2:
				k.style(Color(0.05, 0.05, 0.06), 0.15, 0.3)
				k.extrude(Kit.ngon_poly(rng.randf_range(0.3, 0.9), 9, rng.randf()), 0.004, p, flat)
			3:
				C._batch("manhole", C._cyl_mesh(0.35, 0.35, 0.02, 16), C.mats.manhole, Transform3D(Basis(), p), 80.0, false)

func _road_marks(a: Vector3, b: Vector3, h: float, axis: bool, alley: bool) -> void:
	var d := b - a
	var L := d.length()
	if L < 12.0:
		return
	var dir := d / L
	var right := dir.cross(Vector3.UP)
	var yaw := yaw_to(dir)
	var y := 0.022
	var k := chunk((a + b) * 0.5, 160)
	var rot := Basis(Vector3.UP, yaw)
	if alley:
		return
	var lanes: Array = []
	if axis:
		for s in [-1.0, 1.0]:
			lanes.append(s * (MEDIAN + 3.5))
			lanes.append(s * (MEDIAN + 7.0))
	else:
		lanes.append(0.0)
	var t := 6.0
	while t < L - 9.0:
		for off in lanes:
			if rng.randf() < 0.14:
				continue        # worn away
			k.style(_rng_fade(WHITE), 0.8)
			k.box(Vector3(0.13, 0.008, 3.0), a + dir * (t + 1.5) + right * float(off) + Vector3(0, y, 0), rot)
		t += 9.0
	# yellow edge lines (with gaps)
	for s in [-1.0, 1.0]:
		var u := 5.0
		while u < L - 5.0:
			var sl := minf(rng.randf_range(8.0, 22.0), L - 5.0 - u)
			if rng.randf() > 0.12:
				k.style(_rng_fade(YEL), 0.8)
				k.box(Vector3(0.14, 0.008, sl), a + dir * (u + sl * 0.5) + right * s * (h - 0.4) + Vector3(0, y, 0), rot)
			u += sl + rng.randf_range(0.0, 1.5)
	# zebra + stop line + arrows + "قف" at both ends
	for e in [[a, dir], [b, -dir]]:
		var p: Vector3 = e[0]
		var dd: Vector3 = e[1]
		var rr := dd.cross(Vector3.UP)
		var rb := Basis(Vector3.UP, yaw_to(dd))
		var kk := -h + 0.7
		while kk < h - 0.5:
			if absf(kk) > MEDIAN or not axis:
				if rng.randf() > 0.08:
					k.style(_rng_fade(WHITE), 0.8)
					k.box(Vector3(0.5, 0.008, 3.0), p + dd * 2.2 + rr * kk + Vector3(0, y + 0.001, 0), rb)
			kk += 1.0
		k.style(_rng_fade(WHITE), 0.8)
		var inner := MEDIAN if axis else 0.0
		k.box(Vector3(h - inner - 0.3, 0.008, 0.4), p + dd * 4.3 - rr * ((h + inner) * 0.5) + Vector3(0, y, 0), rb)
		# arrows on the approach lanes (traffic moving -dd)
		var arr_off: Array = [-(MEDIAN + 1.75), -(MEDIAN + 5.25), -(MEDIAN + 8.75)] if axis else [-h * 0.5]
		for off in arr_off:
			k.style(_rng_fade(WHITE), 0.8)
			k.extrude(Kit.arrow_poly(3.0, 0.8), 0.01, p + dd * 9.5 + rr * float(off) + Vector3(0, y, 0), Basis(Vector3.UP, yaw_to(-dd)) * Basis(Vector3.RIGHT, -PI * 0.5))
		if not axis:
			k.style(_rng_fade(WHITE), 0.8)
			k.text("قف", font, 1.4, p + dd * 6.2 - rr * (h * 0.5) + Vector3(0, y + 0.004, 0), Basis(Vector3.UP, yaw_to(dd)) * Basis(Vector3.RIGHT, -PI * 0.5), 0.004)

# ============================================================== bumps ====
## Unmarked tall asphalt bumps (مطب عشوائي), painted yellow/black ones and
## "مطبات صناعية" rows in front of the school and the mosques. Real collision.
func _bump(p: Vector3, along: Vector3, half: float, painted: bool, tall := false) -> void:
	var across := along.cross(Vector3.UP).normalized()
	var hgt := 0.16 if tall else 0.1
	var w := 2.2 if tall else 3.0
	var prof := PackedVector2Array()
	for q in 9:
		var t := float(q) / 8.0
		prof.append(Vector2((t - 0.5) * w, sin(t * PI) * hgt))
	var rot := Basis(along, Vector3.UP, along.cross(Vector3.UP))
	rot = Basis(across.cross(Vector3.UP) * -1.0, Vector3.UP, across) if false else Basis(along, Vector3.UP, -across)
	var k := chunk(p, 160)
	k.style(Color(0.16, 0.16, 0.17) if not painted else BLACK, 0.85)
	k.extrude(prof, half * 2.0, p - (-across) * half + Vector3(0, 0.012, 0), rot, true)
	if painted:
		var s := -half + 0.3
		var q := 0
		while s < half - 0.3:
			k.style(YEL if q % 2 == 0 else BLACK, 0.7)
			k.box(Vector3(0.5, 0.02, w * 0.55), p + across * s + Vector3(0, hgt + 0.0, 0), Basis(Vector3.UP, yaw_to(along)))
			s += 0.6
			q += 1
	stats.bumps += 1

func _bumps() -> void:
	# random unmarked tall ones on side streets + painted ones
	for i in [0, 1, 5, 6]:
		for q in 3:
			var z := rng.randf_range(Z_END + 30.0, -300.0)
			var near := false
			for zz in ZS:
				if absf(z - float(zz)) < 22.0: near = true
			if near: continue
			_bump(Vector3(float(XS[i]), 0, z), Vector3(0, 0, 1), float(XHW[i]), q == 0, q != 0)
			if q == 0:
				C._warning_sign(Vector3(float(XS[i]) + float(XHW[i]) + 0.8, G, z + 22.0), PI, "مطب")
	for z in ZS:
		for q in 2:
			var x := rng.randf_range(-250.0, 250.0)
			if absf(x) < 40.0 or absf(x - 180.0) < 20.0 or absf(x + 180.0) < 20.0 or absf(x - 90.0) < 12.0 or absf(x + 90.0) < 12.0:
				continue
			_bump(Vector3(x, 0, float(z)), Vector3(1, 0, 0), ZHW, q == 1, q == 0)

## "مطبات صناعية" row (3 painted humps) in front of a building on a street.
func _bump_row(p: Vector3, along: Vector3, half: float) -> void:
	for q in 3:
		_bump(p + along * (q * 2.2 - 2.2), along, half, true)
	C._warning_sign(p + along * 18.0 + along.cross(Vector3.UP) * -(half + 0.8) + Vector3(0, G, 0), yaw_to(along), "مطبات صناعية")

# ============================================================ signals ====
## Working traffic lights (shared city signal materials, same timing).
func _signals() -> void:
	var ints := [[Vector3(0, 0, -370), 12.0, 6.0], [Vector3(0, 0, -550), 12.0, 6.0],
		[Vector3(-180, 0, -460), 6.0, 6.0], [Vector3(180, 0, -460), 6.0, 6.0], [Vector3(0, 0, -640), 12.0, 6.0]]
	var par := 0
	for e in ints:
		_signal_at(e[0], e[1], e[2], par % 2)
		par += 1

func _signal_at(I: Vector3, hwx: float, hwz: float, p: int) -> void:
	for d in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		if I.z <= -639.0 and d.z > 0.0:
			continue
		var axis := "x" if absf(d.x) > 0.5 else "z"
		var along: float = hwz if axis == "z" else hwx
		along = hwz if axis == "z" else hwx
		var along_half: float = (hwz if axis == "z" else hwx)
		var across: float = (hwx if axis == "z" else hwz)
		along_half = hwz if axis == "z" else hwx
		var r: Vector3 = d.cross(Vector3.UP)
		var pole: Vector3 = I - d * ((hwz if axis == "z" else hwx) + 1.4) + r * (across + 0.9) + Vector3(0, 0.15, 0)
		# approach along z uses the cross-street half width for the stop distance
		if axis == "z":
			pole = I - d * (hwz + 1.4) + r * (hwx + 0.9) + Vector3(0, 0.15, 0)
		else:
			pole = I - d * (hwx + 1.4) + r * (hwz + 0.9) + Vector3(0, 0.15, 0)
		var arm_len := (hwx if axis == "z" else hwz) * 0.8
		var yaw: float = C._yaw_of(-d)
		C._batch("sig_pole", C._cyl_mesh(0.09, 0.12, 6.4, 8), C.mats.dark_metal, Transform3D(Basis(), pole + Vector3(0, 3.2, 0)), 300.0)
		C._bbox("sig_arm", C.mats.dark_metal, Vector3(0.1, 0.1, arm_len), pole + Vector3(0, 6.2, 0) - r * (arm_len * 0.5), C._yaw_of(r), 260.0)
		C._col_cyl(0.14, 6.4, pole + Vector3(0, 3.2, 0))
		for hp in [pole + Vector3(0, 5.6, 0) - r * (arm_len - 0.4), pole + Vector3(0, 3.0, 0) - r * 0.25]:
			C._bbox("sig_box", C.mats.dark_metal, Vector3(0.38, 1.15, 0.3), hp, yaw, 260.0)
			var q := 0
			for c in ["r", "y", "g"]:
				var lp: Vector3 = hp + Vector3(0, 0.36 - q * 0.36, 0) - d * 0.16
				C._batch("sig_%d%s%s" % [p, axis, c], C._sphere_mesh(0.13, 10), C._sig_mats["%d%s%s" % [p, axis, c]], Transform3D(Basis(), lp), 300.0, false)
				C._bbox("sig_visor", C.mats.dark_metal, Vector3(0.34, 0.04, 0.22), lp + Vector3(0, 0.15, 0) - d * 0.1, yaw, 120.0, false)
				q += 1
		stats.signals += 1

# ======================================================== street signs ===
func _street_signs() -> void:
	# blue street-name plates at every corner of the grid
	for i in XS.size():
		for z in [-282.0] + ZS:
			var x: float = XS[i]
			var h: float = XHW[i]
			if i == 3 and absf(float(z) - SQ.z) < 1.0:
				continue
			var p := Vector3(x + h + 1.2, G, float(z) - ZHW - 1.2)
			if not _inside_district(p):
				continue
			var k := chunk(p, 120)
			k.style(STEEL, 0.4, 0.7)
			k.cyl(0.04, 2.9, p + Vector3(0, 1.45, 0), 6)
			C.v18.light_box(k, p + Vector3(0, 2.75, 0), Basis(Vector3.UP, PI * 0.5), 1.7, 0.42, BLUE, WHITE, STREETS_NS[i], "", 0.04, 0.25)
			var zi := ZS.find(z)
			if zi >= 0:
				C.v18.light_box(k, p + Vector3(0, 2.25, 0), Basis(), 1.7, 0.42, BLUE, WHITE, STREETS_EW[zi], "", 0.04, 0.25)
			stats.signs += 1
	# regulatory signs
	for z in [-300.0, -400.0, -500.0, -600.0]:
		C._speed_sign(Vector3(12.0 + 1.0, G, z), PI, 60 if z > -450.0 else 80)
		C._speed_sign(Vector3(-13.0, G, z - 20.0), 0.0, 60)
		_no_parking(Vector3(-12.0 - 1.0, G, z + 10.0), 0.0)
		_no_uturn(Vector3(MEDIAN - 0.2, 0.25, z - 30.0), 0.0)
	for i in [0, 1, 5, 6]:
		_no_parking(Vector3(float(XS[i]) - float(XHW[i]) - 0.9, G, -320.0 - i * 20.0), PI * 0.5)
	# blue / green guide gantries over the axis
	for g in [[-300.0, ["رمسيس ↑", "التحرير ←", "الدائري →"], GREEN], [-600.0, ["الهرم ↑", "الكورنيش ←", "السيدة زينب →"], BLUE]]:
		var z: float = g[0]
		var k := chunk(Vector3(0, 0, z), 300)
		k.style(STEEL, 0.4, 0.8)
		for s in [-1.0, 1.0]:
			k.box(Vector3(0.35, 7.2, 0.35), Vector3(s * 13.4, 3.6, z), Basis(), true)
			C._col_box(Vector3(0.4, 7.2, 0.4), Vector3(s * 13.4, 3.6, z))
		k.box(Vector3(27.2, 0.4, 0.4), Vector3(0, 6.9, z), Basis())
		var names: Array = g[1]
		for q in 3:
			C.v18.light_box(k, Vector3(-8.5 + q * 8.5, 6.0, z + 0.4), Basis(), 7.4, 1.4, g[2], WHITE, names[q], "", 0.2, 0.6)
		stats.signs += 3
	# speed radar on the axis
	var rp := Vector3(13.2, G, -510.0)
	var kr := chunk(rp, 160)
	kr.style(DSTEEL, 0.4, 0.7)
	kr.cyl(0.12, 5.5, rp + Vector3(0, 2.75, 0), 8, true, true)
	kr.style(Color(0.85, 0.85, 0.8), 0.4, 0.4)
	kr.box(Vector3(0.6, 0.7, 0.9), rp + Vector3(-0.5, 5.4, 0), Basis(), false)
	kr.style(BLACK, 0.2, 0.0)
	kr.box(Vector3(0.4, 0.4, 0.05), rp + Vector3(-0.5, 5.4, 0.47), Basis())
	C.v18.light_box(kr, rp + Vector3(0, 3.6, 0.2), Basis(), 1.2, 0.5, YEL, BLACK, "رادار", "", 0.04, 0.2)
	C._col_cyl(0.14, 5.5, rp + Vector3(0, 2.75, 0))

func _inside_district(p: Vector3) -> bool:
	return p.x > -276.0 and p.x < 276.0 and p.z < -283.0 and p.z > Z_END

func _sign_pole(k: Kit, p: Vector3) -> void:
	k.style(STEEL, 0.35, 0.8)
	k.cyl(0.045, 2.6, p + Vector3(0, 1.3, 0), 8, true, true)
	C._col_cyl(0.06, 2.6, p + Vector3(0, 1.3, 0))

func _no_parking(p: Vector3, yaw: float) -> void:
	var k := chunk(p, 120)
	_sign_pole(k, p)
	var rot := Basis(Vector3.UP, yaw)
	var c := p + Vector3(0, 2.75, 0)
	k.style(RED, 0.5)
	k.extrude(Kit.circle_poly(0.33, 20), 0.03, c, rot)
	k.style(BLUE, 0.5)
	k.extrude(Kit.circle_poly(0.26, 20), 0.035, c, rot)
	k.style(RED, 0.5)
	k.box(Vector3(0.5, 0.06, 0.04), c + rot * Vector3(0, 0, 0.03), rot * Basis(Vector3.FORWARD, PI * 0.25))
	k.style(WHITE, 0.5)
	k.text("ممنوع الوقوف", font, 0.08, c + Vector3(0, -0.45, 0) + rot * Vector3(0, 0, 0.03), rot, 0.006)
	k.style(WHITE, 0.6)
	k.box(Vector3(0.62, 0.16, 0.02), c + Vector3(0, -0.45, 0), rot)
	stats.signs += 1

func _no_uturn(p: Vector3, yaw: float) -> void:
	var k := chunk(p, 120)
	_sign_pole(k, p)
	var rot := Basis(Vector3.UP, yaw)
	var c := p + Vector3(0, 2.75, 0)
	k.style(RED, 0.5)
	k.extrude(Kit.circle_poly(0.33, 20), 0.03, c, rot)
	k.style(WHITE, 0.5)
	k.extrude(Kit.circle_poly(0.26, 20), 0.035, c, rot)
	k.style(BLACK, 0.5)
	k.box(Vector3(0.05, 0.28, 0.04), c + rot * Vector3(0.08, -0.04, 0.04), rot)
	k.box(Vector3(0.05, 0.2, 0.04), c + rot * Vector3(-0.08, 0.0, 0.04), rot)
	k.box(Vector3(0.2, 0.05, 0.04), c + rot * Vector3(0.0, 0.1, 0.04), rot)
	k.style(RED, 0.5)
	k.box(Vector3(0.5, 0.06, 0.045), c + rot * Vector3(0, 0, 0.045), rot * Basis(Vector3.FORWARD, PI * 0.25))
	stats.signs += 1

# =========================================================== landmarks ===
func _blk(kind: String) -> Array:
	for b in blocks:
		if b[1] == kind:
			return b
	return []

## Frame helper: block centre, facade towards the given street direction.
func _frame(b: Array, face: Vector3) -> Array:
	var r: Rect2 = b[0]
	var c := Vector3(r.get_center().x, float(b[2]), r.get_center().y)
	var yaw := yaw_to(face)
	var hx := r.size.x * 0.5
	var hz := r.size.y * 0.5
	if absf(face.x) > 0.5:
		var t := hx
		hx = hz
		hz = t
	return [c, yaw, hx, hz]

func _landmarks() -> void:
	_lm_school()
	_lm_market()
	_lm_metro()
	_lm_bank_post()
	_lm_mosque()
	_lm_fire()
	_lm_club()
	_lm_hospital()
	_lm_cinema()
	_lm_dahab()

func _lm_school() -> void:
	var b := _blk("school")
	var f := _frame(b, Vector3(0, 0, 1))   # faces the old city
	var o: Vector3 = f[0]
	var yaw: float = f[1]
	var hx: float = f[2]
	var hz: float = f[3]
	var rot := Basis(Vector3.UP, yaw)
	var k := Kit.new()
	var sz := size_of("school")
	var bpos := o + rot * Vector3(0, 0, -hz + sz.z * 0.5 + 2.0)
	put("school", bpos, yaw, 900.0, SCHOOL_BEIGE)
	C._col_box(Vector3(sz.x * 0.95, sz.y, minf(sz.z, 16.0)), bpos + rot * Vector3(0, sz.y * 0.5, -sz.z * 0.5 + 8.0), yaw)
	# yard with the flag of Egypt, iron gate, name board
	k.style(Color(0.6, 0.58, 0.52), 0.95)
	k.box(Vector3(hx * 2.0 - 2.0, 0.03, 18.0), o + rot * Vector3(0, 0.015, hz - 10.0), rot)
	_flag(k, o + rot * Vector3(0, 0, hz - 12.0), 9.0)
	_compound(k, o - Vector3(0, float(b[2]), 0), yaw, hx - 0.6, hz - 0.6, 2.6, SCHOOL_BEIGE, Color(0.5, 0.3, 0.15), 8.0)
	C.v18.light_box(k, o + rot * Vector3(0, 3.6, hz - 0.6), rot, 9.0, 1.1, SCHOOL_BEIGE, Color(0.25, 0.15, 0.05), "مدرسة السيدة زينب الرسمية للغات", "", 0.25, 0.4)
	k.instance(C, C._col, "V48School", 0.0, true)
	var street := o + rot * Vector3(0, 0, hz + ZHW * 0.0 + 4.0)
	_bump_row(Vector3(street.x, 0, -276.0), Vector3(1, 0, 0), 8.0)
	C._warning_sign(o + rot * Vector3(hx - 3.0, 0, hz - 0.8), yaw, "مدرسة")
	C.details.place("مدرسة السيدة زينب الرسمية", "Sayeda Zeinab School", Vector3(o.x, 0, o.z), "school")
	stats.landmarks += 1
	shots.append(["school", o + rot * Vector3(0, 10, hz + 30.0), o + Vector3(0, 5, 0)])

func _lm_market() -> void:
	var b := _blk("market")
	var f := _frame(b, Vector3(0, 0, 1))
	var o: Vector3 = f[0]
	var yaw: float = f[1]
	var hx: float = f[2]
	var hz: float = f[3]
	var rot := Basis(Vector3.UP, yaw)
	var k := Kit.new()
	# covered hall: concrete columns + corrugated roof, stalls inside
	var W := hx * 2.0 - 10.0
	var D := hz * 2.0 - 18.0
	var c := o + rot * Vector3(0, 0, -2.0)
	k.style(CONC, 0.9)
	for i in 7:
		for j in 4:
			var p := c + rot * Vector3(-W * 0.5 + i * W / 6.0, 3.0, -D * 0.5 + j * D / 3.0)
			k.box(Vector3(0.5, 6.0, 0.5), p, rot, true)
	var tin: Material = C.v47.tex_mat("corrugated_iron_02", 0.3, Color(0.75, 0.8, 0.82))
	C.v47.tbox(tin, Vector3(W + 2.0, 0.08, D + 2.0), c + Vector3(0, 6.1, 0), rot * Basis(Vector3.RIGHT, 0.04), false, 500.0, "V48MarketRoof")
	for i in 5:
		for j in 3:
			var p := c + rot * Vector3(-W * 0.4 + i * W * 0.2, 0, -D * 0.35 + j * D * 0.35)
			put("market_stall", p, yaw + (PI if j % 2 == 1 else 0.0), 120.0)
			put("fruit_boxes", p + rot * Vector3(0, 0, 2.6), yaw, 80.0)
			for q in 2:
				C.v47.put("plastic_crate_01", p + rot * Vector3(-2.0 + q * 0.6, 0, 2.0), yaw, 60.0)
	C.v18.light_box(k, c + rot * Vector3(0, 7.2, D * 0.5 + 1.0), rot, 10.0, 1.4, GREEN, WHITE, "سوق الخضار والفاكهة", "سوق السيدة زينب", 0.3, 0.7)
	k.instance(C, C._col, "V48Market", 0.0, true)
	C.details.place("سوق الخضار", "Vegetable Market", Vector3(o.x, 0, o.z), "market")
	stats.landmarks += 1
	shots.append(["market", c + rot * Vector3(0, 6, D * 0.5 + 22.0), c + Vector3(0, 3, 0)])

func _lm_metro() -> void:
	var b := _blk("metro")
	var f := _frame(b, Vector3(1, 0, 0))   # faces the axis
	var o: Vector3 = f[0]
	var yaw: float = f[1]
	var hx: float = f[2]
	var hz: float = f[3]
	var rot := Basis(Vector3.UP, yaw)
	var k := Kit.new()
	var ep := o + rot * Vector3(-12.0, 0, hz - 12.0)
	put("metro", ep, yaw, 300.0)
	# red M pylon
	var mp := ep + rot * Vector3(9.0, 0, 5.0)
	k.style(DSTEEL, 0.4, 0.7)
	k.box(Vector3(0.3, 5.0, 0.3), mp + Vector3(0, 2.5, 0), Basis(), true)
	k.style(RED, 0.4, 0.0, 0.8)
	k.box(Vector3(1.4, 1.4, 0.3), mp + Vector3(0, 5.5, 0), rot)
	k.style(WHITE, 0.4, 0.0, 0.8)
	k.text("M", font, 1.0, mp + Vector3(0, 5.4, 0) + rot * Vector3(0, 0, 0.17), rot, 0.03)
	k.text("مترو", font, 0.4, mp + Vector3(0, 4.4, 0) + rot * Vector3(0, 0, 0.17), rot, 0.02)
	C.v18.light_box(k, ep + rot * Vector3(0, 3.6, 8.0), rot, 7.0, 1.0, RED, WHITE, "محطة مترو السيدة زينب", "", 0.25, 0.8)
	# small rail station: platform + canopy at the back of the block
	var sp := o + rot * Vector3(0, 0, -hz + 9.0)
	k.style(CONC, 0.9)
	k.box(Vector3(hx * 2.0 - 8.0, 1.0, 5.0), sp + Vector3(0, 0.5, 0), rot, true)
	k.style(YEL, 0.7)
	k.box(Vector3(hx * 2.0 - 8.0, 0.02, 0.25), sp + rot * Vector3(0, 1.01, 2.3), rot)
	k.style(Color(0.35, 0.18, 0.12), 0.8)
	for q in int((hx * 2.0 - 8.0) / 0.7):
		k.box(Vector3(0.25, 0.12, 3.2), sp + rot * Vector3(-hx + 4.5 + q * 0.7, 0.06, 6.5), rot)
	k.style(STEEL, 0.4, 0.8)
	for s in [-1.0, 1.0]:
		k.box(Vector3(hx * 2.0 - 8.0, 0.1, 0.1), sp + rot * Vector3(0, 0.17, 6.5 + s * 0.72), rot)
	var tin: Material = C.v47.tex_mat("rusty_corrugated_iron", 0.3)
	for q in 5:
		k.style(DSTEEL, 0.5, 0.7)
		k.box(Vector3(0.18, 3.4, 0.18), sp + rot * Vector3(-hx + 8.0 + q * (hx * 2.0 - 16.0) / 4.0, 2.7, -1.0), rot, true)
	C.v47.tbox(tin, Vector3(hx * 2.0 - 10.0, 0.05, 5.5), sp + Vector3(0, 4.4, 0), rot * Basis(Vector3.RIGHT, 0.08), false, 300.0, "V48StationRoof")
	C.v18.light_box(k, sp + rot * Vector3(0, 3.6, 1.6), rot, 6.0, 0.8, BLUE, WHITE, "محطة السيدة زينب", "", 0.15, 0.5)
	for q in 4:
		put("bench", sp + rot * Vector3(-hx + 10.0 + q * 8.0, 1.0, 0.6), yaw, 70.0)
	k.instance(C, C._col, "V48Metro", 0.0, true)
	C.details.place("مترو السيدة زينب", "Sayeda Zeinab Metro", Vector3(o.x, 0, o.z), "transit")
	stats.landmarks += 1
	shots.append(["metro", ep + rot * Vector3(0, 5, 22.0), ep + Vector3(0, 1, 0)])

func _lm_bank_post() -> void:
	var b := _blk("bank_post")
	var f := _frame(b, Vector3(-1, 0, 0))  # faces the axis (west)
	var o: Vector3 = f[0]
	var yaw: float = f[1]
	var hx: float = f[2]
	var hz: float = f[3]
	var rot := Basis(Vector3.UP, yaw)
	var k := Kit.new()
	# bank: stone block with glass entrance + ATM
	var bp := o + rot * Vector3(-hx * 0.5, 0, hz - 12.0)
	k.frame(bp, yaw)
	k.style(Color(0.78, 0.74, 0.66), 0.7)
	k.box(Vector3(hx - 4.0, 14.0, 20.0), Vector3(0, 7.0, -2.0), Basis(), true)
	k.style(Color(0.15, 0.25, 0.3), 0.1, 0.5, 0.15)
	for fl in 3:
		k.box(Vector3(hx - 6.0, 2.2, 0.05), Vector3(0, 5.2 + fl * 3.4, 8.03), Basis())
	k.style(Color(0.2, 0.3, 0.35), 0.05, 0.6)
	k.box(Vector3(5.0, 3.0, 0.05), Vector3(0, 1.5, 8.03), Basis())
	k.T = Transform3D.IDENTITY
	C.v18.light_box(k, bp + rot * Vector3(0, 12.0, 8.3), rot, 9.0, 1.4, Color(0.0, 0.25, 0.55), WHITE, "بنك مصر", "BANQUE MISR", 0.3, 0.9)
	put("atm", bp + rot * Vector3(4.5, 0, 8.4), yaw, 90.0)
	put("atm", bp + rot * Vector3(5.6, 0, 8.4), yaw, 90.0)
	C.v18.light_box(k, bp + rot * Vector3(5.0, 2.4, 8.3), rot, 2.4, 0.4, Color(0.0, 0.25, 0.55), WHITE, "ATM  صراف آلي", "", 0.06, 0.8)
	# post office: green + yellow, mail boxes in front
	var pp := o + rot * Vector3(hx * 0.5, 0, hz - 12.0)
	k.frame(pp, yaw)
	k.style(Color(0.86, 0.82, 0.68), 0.8)
	k.box(Vector3(hx - 4.0, 9.0, 20.0), Vector3(0, 4.5, -2.0), Basis(), true)
	k.style(Color(0.1, 0.45, 0.25), 0.6)
	k.box(Vector3(hx - 3.6, 1.2, 20.4), Vector3(0, 9.2, -2.0), Basis())
	k.box(Vector3(hx - 3.8, 0.6, 20.2), Vector3(0, 3.4, -2.0), Basis())
	k.style(YEL, 0.6)
	k.box(Vector3(hx - 3.7, 0.25, 20.3), Vector3(0, 2.95, -2.0), Basis())
	k.style(Color(0.25, 0.2, 0.15), 0.6)
	k.extrude(Kit.arch_poly(3.0, 3.6), 0.05, Vector3(0, 0, 8.02), Basis())
	k.T = Transform3D.IDENTITY
	C.v18.light_box(k, pp + rot * Vector3(0, 7.2, 8.3), rot, 8.0, 1.2, Color(0.1, 0.45, 0.25), YEL, "مكتب بريد السيدة زينب", "البريد المصري", 0.25, 0.6)
	for q in 3:
		var mp := pp + rot * Vector3(-4.0 + q * 1.6, 0, 10.0)
		put("mailbox", mp, yaw, 90.0, [Color(1, 1, 1), Color(0.35, 0.6, 1.0), Color(0.4, 1.0, 0.45)][q])
		C._col_box(Vector3(0.5, 1.3, 0.5), mp + Vector3(0, 0.65, 0))
	k.instance(C, C._col, "V48BankPost", 0.0, true)
	C.details.place("بنك مصر", "Banque Misr + ATM", bp, "bank")
	C.details.place("مكتب البريد", "Post Office", pp, "post")
	stats.landmarks += 2
	shots.append(["bank_post", o + rot * Vector3(0, 7, hz + 26.0), o + Vector3(0, 5, 0)])

func _lm_mosque() -> void:
	var b := _blk("mosque")
	var f := _frame(b, Vector3(0, 0, 1))
	var o: Vector3 = f[0]
	var yaw: float = f[1]
	var hx: float = f[2]
	var hz: float = f[3]
	var rot := Basis(Vector3.UP, yaw)
	var k := Kit.new()
	# v57: downloaded Sketchfab model replaced by a procedural Mamluk mosque
	# (ablaq stripes, carved stone dome, tiered minarets) -- one baked mesh.
	var km := Kit.new()
	km.frame(o, yaw)
	HolyKit.mamluk_mosque(km, hx * 2.0 - 6.0, hz * 2.0 - 6.0)
	km.instance(C, C._col, "V48GrandMosqueBldg", 0.0, true)
	# midaa (ablution), shoe rack, fence and gate
	var md := o + rot * Vector3(hx - 9.0, 0, hz - 10.0)
	k.style(Color(0.85, 0.82, 0.74), 0.7)
	k.box(Vector3(8.0, 3.2, 5.0), md + Vector3(0, 1.6, 0), rot, true)
	k.style(Color(0.2, 0.45, 0.4), 0.6)
	k.box(Vector3(8.4, 0.3, 5.4), md + Vector3(0, 3.3, 0), rot)
	k.style(STEEL, 0.3, 0.9)
	for q in 6:
		k.cyl(0.05, 0.3, md + rot * Vector3(-3.0 + q * 1.2, 1.0, 2.6), 6)
	C.v18.light_box(k, md + rot * Vector3(0, 2.6, 2.6), rot, 3.2, 0.5, WHITE, DGREEN, "ميضة", "", 0.05, 0.3)
	var shoe := o + rot * Vector3(-hx + 9.0, 0, hz - 10.0)
	k.style(WOOD, 0.8)
	for lv in 4:
		k.box(Vector3(4.0, 0.05, 0.5), shoe + Vector3(0, 0.3 + lv * 0.35, 0), rot)
	k.box(Vector3(0.06, 1.5, 0.5), shoe + rot * Vector3(-2.0, 0.75, 0), rot)
	k.box(Vector3(0.06, 1.5, 0.5), shoe + rot * Vector3(2.0, 0.75, 0), rot)
	C.v18.light_box(k, shoe + rot * Vector3(0, 2.0, 0.3), rot, 2.6, 0.45, WHITE, DGREEN, "جزامة", "", 0.05, 0.3)
	_compound(k, o - Vector3(0, float(b[2]), 0), yaw, hx - 0.6, hz - 0.6, 2.2, Color(0.88, 0.84, 0.74), Color(0.2, 0.45, 0.4), 8.0)
	C.v18.light_box(k, o + rot * Vector3(0, 4.0, hz - 0.6), rot, 9.0, 1.2, DGREEN, WHITE, "مسجد السيدة زينب الكبير", "", 0.25, 0.8)
	k.instance(C, C._col, "V48GrandMosque", 0.0, true)
	_bump_row(Vector3(o.x, 0, -276.0), Vector3(1, 0, 0), 8.0)
	C._bld_rects.append(Rect2(o.x - hx + 3.0, o.z - hz + 3.0, hx * 2.0 - 6.0, hz * 2.0 - 6.0))
	C.details.place("مسجد السيدة زينب الكبير", "Grand Mosque", Vector3(o.x, 0, o.z), "mosque")
	stats.landmarks += 1
	shots.append(["mosque", o + rot * Vector3(0, 16, hz + 45.0), o + Vector3(0, 10, 0)])

func _lm_fire() -> void:
	var b := _blk("fire")
	var f := _frame(b, Vector3(-1, 0, 0))
	var o: Vector3 = f[0]
	var yaw: float = f[1]
	var hx: float = f[2]
	var hz: float = f[3]
	var rot := Basis(Vector3.UP, yaw)
	var k := Kit.new()
	# v65: dark Sketchfab shed retired -> the full code-built civil-defence
	# station (same as FireStationV18: white + red stripes, 3 bay doors).
	var fp := o + rot * Vector3(0, 0, hz - 18.0)
	C.v18.fire_station(fp, yaw, hx, hz)
	k.style(Color(0.4, 0.4, 0.42), 0.9)
	k.box(Vector3(36.0, 0.03, 10.0), o + rot * Vector3(0, 0.015, hz - 5.0), rot)
	k.style(Color(0.95, 0.9, 0.2), 0.6)
	for q in 4:
		k.box(Vector3(0.15, 0.02, 9.0), o + rot * Vector3(-13.5 + q * 9.0, 0.04, hz - 5.0), rot)
	# three red pump trucks on the apron (cab, white stripe, roof ladder)
	for q in 3:
		var tp2 := o + rot * Vector3(-12.0 + q * 8.0, 0, hz - 5.0)
		k.style(Color(0.72, 0.08, 0.05), 0.5)
		k.box(Vector3(2.5, 1.8, 2.2), tp2 + rot * Vector3(0, 1.5, 2.6), rot, true)
		k.box(Vector3(2.5, 2.0, 5.0), tp2 + rot * Vector3(0, 1.7, -1.2), rot, true)
		k.style(Color(0.92, 0.92, 0.94), 0.4)
		k.box(Vector3(2.54, 0.45, 7.4), tp2 + rot * Vector3(0, 1.35, 0), rot)
		k.style(Color(0.12, 0.14, 0.18), 0.2, 0.5)
		k.box(Vector3(2.3, 0.7, 0.1), tp2 + rot * Vector3(0, 1.8, 3.72), rot)
		k.style(Color(0.8, 0.8, 0.82), 0.4, 0.7)
		k.box(Vector3(1.0, 0.16, 5.6), tp2 + rot * Vector3(0, 2.85, -0.8), rot)
		k.style(Color(0.08, 0.08, 0.09), 0.9)
		for wz in [2.4, -0.4, -2.6]:
			for ws in [-1.0, 1.0]:
				k.cyl(0.55, 0.3, tp2 + rot * Vector3(ws * 1.15, 0.55, wz), 10, true, false, rot * Basis(Vector3.FORWARD, PI * 0.5))
	# training tower with hoses
	var tp := o + rot * Vector3(-hx + 6.0, 0, -hz + 6.0)
	k.style(Color(0.75, 0.15, 0.1), 0.8)
	k.box(Vector3(4.0, 18.0, 4.0), tp + Vector3(0, 9.0, 0), rot, true)
	k.style(Color(0.15, 0.12, 0.1), 0.9)
	for lv in 5:
		k.box(Vector3(1.6, 1.8, 0.05), tp + rot * Vector3(0, 2.5 + lv * 3.2, 2.02), rot)
	k.style(Color(0.85, 0.82, 0.75), 0.6)
	for q in 3:
		k.cyl(0.08, 14.0 - q * 3.0, tp + rot * Vector3(-1.4 + q * 1.4, (14.0 - q * 3.0) * 0.5, -2.1), 6)
	C.v18.light_box(k, fp + rot * Vector3(0, 10.2, 9.0), rot, 12.0, 1.4, RED, WHITE, "الحماية المدنية", "مطافي السيدة زينب  ١٨٠", 0.3, 0.9)
	_compound(k, o - Vector3(0, float(b[2]), 0), yaw, hx - 0.6, hz - 0.6, 2.2, Color(0.85, 0.3, 0.2), WHITE, 22.0)
	k.instance(C, C._col, "V48FireStation", 0.0, true)
	C.details.place("الحماية المدنية", "Civil Defence Fire Station", Vector3(o.x, 0, o.z), "fire")
	stats.landmarks += 1
	shots.append(["fire", o + rot * Vector3(0, 8, hz + 30.0), fp + Vector3(0, 4, 0)])

func _lm_club() -> void:
	var b := _blk("club")
	var f := _frame(b, Vector3(1, 0, 0))
	var o: Vector3 = f[0]
	var yaw: float = f[1]
	var hx: float = f[2]
	var hz: float = f[3]
	var rot := Basis(Vector3.UP, yaw)
	var k := Kit.new()
	# 5-a-side artificial turf pitch with net cage + floodlights
	var pc := o + rot * Vector3(-hx * 0.35, 0, 0)
	var pw := hx * 0.9
	var pd := minf(hz * 1.5, 46.0)
	k.style(Color(0.18, 0.55, 0.22), 0.95)
	k.box(Vector3(pw, 0.04, pd), pc + Vector3(0, 0.02, 0), rot)
	k.style(Color(0.15, 0.48, 0.18), 0.95)
	for q in 6:
		k.box(Vector3(pw, 0.045, pd / 12.0), pc + rot * Vector3(0, 0.02, -pd * 0.5 + pd / 12.0 * (q * 2 + 0.5)), rot)
	k.style(WHITE, 0.6)
	k.box(Vector3(pw - 1.0, 0.05, 0.1), pc + rot * Vector3(0, 0.03, 0), rot)
	k.cyl(3.0, 0.05, pc + Vector3(0, 0.025, 0), 24, false)
	k.style(Color(0.18, 0.55, 0.22), 0.95)
	k.cyl(2.85, 0.055, pc + Vector3(0, 0.026, 0), 24, false)
	for s in [-1.0, 1.0]:
		k.style(WHITE, 0.4, 0.5)
		k.box(Vector3(3.0, 0.1, 0.1), pc + rot * Vector3(0, 2.0, s * (pd * 0.5 - 0.5)), rot)
		k.box(Vector3(0.1, 2.0, 0.1), pc + rot * Vector3(-1.5, 1.0, s * (pd * 0.5 - 0.5)), rot)
		k.box(Vector3(0.1, 2.0, 0.1), pc + rot * Vector3(1.5, 1.0, s * (pd * 0.5 - 0.5)), rot)
	k.style(Color(0.1, 0.35, 0.2), 0.6, 0.4)  # v65: club-green mesh fence, was near-black
	for e in [[Vector3(pw, 4.0, 0.04), Vector3(0, 2.0, pd * 0.5)], [Vector3(pw, 4.0, 0.04), Vector3(0, 2.0, -pd * 0.5)], [Vector3(0.04, 4.0, pd), Vector3(pw * 0.5, 2.0, 0)], [Vector3(0.04, 4.0, pd), Vector3(-pw * 0.5, 2.0, 0)]]:
		k.box(e[0], pc + rot * (e[1] as Vector3), rot, true)
	for cx in [-1.0, 1.0]:
		for cz in [-1.0, 1.0]:
			var lp := pc + rot * Vector3(cx * (pw * 0.5 + 0.6), 0, cz * (pd * 0.5 + 0.6))
			k.style(DSTEEL, 0.5, 0.7)
			k.cyl(0.15, 12.0, lp + Vector3(0, 6.0, 0), 8, true, true)
			k.style(WHITE, 0.2, 0.0, 1.5)
			k.box(Vector3(1.8, 0.8, 0.3), lp + Vector3(0, 12.2, 0), Basis(Vector3.UP, yaw_to(pc - lp)))
	# swimming pool
	var sp := o + rot * Vector3(hx * 0.45, 0, -hz * 0.35)
	k.style(Color(0.85, 0.86, 0.84), 0.5)
	k.box(Vector3(14.0, 0.3, 26.0), sp + Vector3(0, 0.15, 0), rot, true)
	k.style(Color(0.15, 0.55, 0.85), 0.05, 0.0, 0.1)
	k.box(Vector3(12.0, 0.05, 24.0), sp + Vector3(0, 0.29, 0), rot)
	k.style(WHITE, 0.4)
	for q in 5:
		k.box(Vector3(0.08, 0.06, 23.0), sp + rot * Vector3(-4.8 + q * 2.4, 0.3, 0), rot)
	# cafeteria with umbrellas
	var cp := o + rot * Vector3(hx * 0.45, 0, hz * 0.45)
	k.style(Color(0.95, 0.9, 0.8), 0.7)
	k.box(Vector3(12.0, 3.5, 6.0), cp + rot * Vector3(0, 1.75, -4.0), rot, true)
	C.v18.light_box(k, cp + rot * Vector3(0, 3.0, -0.9), rot, 4.0, 0.6, Color(0.1, 0.4, 0.2), WHITE, "كافيتريا", "", 0.08, 0.6)
	for q in 4:
		put("plastic_chairs", cp + rot * Vector3(-4.0 + (q % 2) * 7.0, 0, 2.0 + (q / 2) * 3.0), yaw + q, 70.0)
	# v65: cafeteria terrace canopy over the chairs
	k.style(Color(0.9, 0.88, 0.8), 0.7)
	k.box(Vector3(12.0, 0.25, 4.0), cp + rot * Vector3(0, 3.4, 3.0), rot, true)
	for s in [-1.0, 1.0]:
		for zz in [1.4, 4.4]:
			k.style(Color(0.6, 0.6, 0.62), 0.5, 0.6)
			k.cyl(0.12, 3.3, cp + rot * Vector3(s * 5.4, 1.65, zz), 8, true, true)
	# v65: paver yard slab (was one dark asphalt lot)
	k.style(Color(0.78, 0.74, 0.66), 0.9)
	k.box(Vector3(hx * 2.0 - 2.0, 0.03, hz * 2.0 - 2.0), o + rot * Vector3(0, 0.018, 0), rot)
	# v65: real entrance gate (Desouk SC reference: pillars + sign band + metal gate) + Egypt flag trio
	var gp := o + rot * Vector3(0, 0, hz - 0.9)
	k.style(WHITE, 0.5)
	for s in [-1.0, 1.0]:
		k.box(Vector3(1.0, 5.6, 1.0), gp + rot * Vector3(s * 5.2, 2.8, 0), rot, true)
	k.box(Vector3(11.4, 1.0, 1.2), gp + rot * Vector3(0, 5.9, 0), rot, true)
	k.style(Color(0.1, 0.35, 0.2), 0.6, 0.4)
	for q in 11:
		var gx: float = -4.5 + q * 0.9
		k.box(Vector3(0.08, 3.6, 0.08), gp + rot * Vector3(gx, 1.8, 0), rot)
	k.box(Vector3(9.2, 0.12, 0.1), gp + rot * Vector3(0, 3.4, 0), rot)
	for q in 3:
		var fx: float = -8.0 + q * 8.0
		var fp2 := gp + rot * Vector3(fx, 0, -2.5)
		k.style(Color(0.75, 0.75, 0.78), 0.4, 0.7)
		k.cyl(0.07, 9.0, fp2 + rot * Vector3(0, 4.5, 0), 8, true, true)
		k.style(Color(0.8, 0.05, 0.1), 0.6)
		k.box(Vector3(1.3, 0.28, 0.04), fp2 + rot * Vector3(0.7, 8.6, 0), rot)
		k.style(WHITE, 0.6)
		k.box(Vector3(1.3, 0.28, 0.04), fp2 + rot * Vector3(0.7, 8.32, 0), rot)
		k.style(Color(0.15, 0.15, 0.15), 0.6)
		k.box(Vector3(1.3, 0.28, 0.04), fp2 + rot * Vector3(0.7, 8.04, 0), rot)
	_compound(k, o - Vector3(0, float(b[2]), 0), yaw, hx - 0.6, hz - 0.6, 2.4, Color(0.2, 0.45, 0.25), WHITE, 8.0)
	C.v18.light_box(k, o + rot * Vector3(0, 4.6, hz - 0.6), rot, 10.0, 1.5, Color(0.1, 0.4, 0.2), WHITE, "نادي الشمس الرياضي", "", 0.25, 0.8)
	k.instance(C, C._col, "V48Club", 0.0, true)
	C.details.place("نادي الشمس", "El Shams Club", Vector3(o.x, 0, o.z), "club")
	stats.landmarks += 1
	shots.append(["club", o + rot * Vector3(0, 16, hz + 22.0), pc])

func _lm_hospital() -> void:
	var b := _blk("hospital")
	var f := _frame(b, Vector3(0, 0, 1))
	var o: Vector3 = f[0]
	var yaw: float = f[1]
	var hx: float = f[2]
	var hz: float = f[3]
	var rot := Basis(Vector3.UP, yaw)
	var k := Kit.new()
	var sz := size_of("hospital")
	var hp := o + rot * Vector3(0, 0, -hz + sz.z * 0.5 + 4.0)
	put_solid("hospital", hp, yaw, 1000.0)
	# emergency entrance with red sign, ambulance ramp, outside pharmacy
	var ep := hp + rot * Vector3(sz.x * 0.3, 0, sz.z * 0.5)
	k.style(WHITE, 0.5)
	k.box(Vector3(10.0, 0.3, 6.0), ep + rot * Vector3(0, 3.6, 3.0), rot)
	for s in [-1.0, 1.0]:
		k.box(Vector3(0.3, 3.6, 0.3), ep + rot * Vector3(s * 4.8, 1.8, 5.8), rot, true)
	C.v18.light_box(k, ep + rot * Vector3(0, 4.3, 6.05), rot, 8.0, 1.0, RED, WHITE, "استقبال وطوارئ", "EMERGENCY", 0.25, 1.0)
	# ramp (عربية الإسعاف) from the yard up to the entrance platform
	k.style(Color(0.6, 0.6, 0.6), 0.9)
	k.box(Vector3(9.0, 0.6, 6.0), ep + rot * Vector3(0, 0.3, 3.0), rot, true)
	var ang := atan2(0.6, 6.0)
	k.box(Vector3(5.0, 0.1, 6.1), ep + rot * Vector3(0, 0.28, 8.9), rot * Basis(Vector3.RIGHT, ang), true)
	k.style(YEL, 0.7)
	k.box(Vector3(0.2, 0.11, 6.1), ep + rot * Vector3(-2.4, 0.3, 8.9), rot * Basis(Vector3.RIGHT, ang))
	k.box(Vector3(0.2, 0.11, 6.1), ep + rot * Vector3(2.4, 0.3, 8.9), rot * Basis(Vector3.RIGHT, ang))
	# two kit-built ambulances at the ER bay (white van, red stripe, cross, light bar)
	for q in 2:
		var ap := ep + rot * Vector3(-7.0 + q * 6.5, 0, 7.5 + q * 1.5)
		k.style(WHITE, 0.45)
		k.box(Vector3(2.2, 2.0, 4.6), ap + rot * Vector3(0, 1.6, -0.4), rot, true)
		k.box(Vector3(2.1, 1.1, 1.6), ap + rot * Vector3(0, 1.15, 2.6), rot, true)
		k.style(Color(0.85, 0.06, 0.05), 0.5)
		k.box(Vector3(2.26, 0.45, 4.7), ap + rot * Vector3(0, 1.5, -0.4), rot)
		k.style(Color(0.12, 0.14, 0.18), 0.2, 0.5)
		k.box(Vector3(2.0, 0.75, 0.1), ap + rot * Vector3(0, 1.85, 1.82), rot)
		for s in [-1.0, 1.0]:
			k.style(Color(0.85, 0.06, 0.05), 0.5)
			k.box(Vector3(0.03, 0.7, 0.25), ap + rot * Vector3(s * 1.12, 2.05, -1.6), rot)
			k.box(Vector3(0.03, 0.25, 0.7), ap + rot * Vector3(s * 1.12, 2.05, -1.6), rot)
		k.style(Color(0.9, 0.05, 0.05), 0.3, 0.0, 2.2, 0.3)
		k.box(Vector3(0.5, 0.18, 0.3), ap + rot * Vector3(-0.4, 2.72, 1.2), rot)
		k.style(Color(0.1, 0.25, 0.9), 0.3, 0.0, 2.2, 0.3)
		k.box(Vector3(0.5, 0.18, 0.3), ap + rot * Vector3(0.4, 2.72, 1.2), rot)
		k.style(Color(0.08, 0.08, 0.09), 0.9)
		for wz in [1.9, -1.7]:
			for ws in [-1.0, 1.0]:
				k.cyl(0.45, 0.3, ap + rot * Vector3(ws * 1.05, 0.45, wz), 10, true, false, rot * Basis(Vector3.FORWARD, PI * 0.5))
	# palms along the left yard wall
	for q in 3:
		put("palm_arabic", hp + rot * Vector3(-sz.x * 0.5 + 2.0, 0, sz.z * 0.5 + 2.0 + q * 5.0), yaw + q, 90.0)
	# pharmacy kiosk on the street side
	var php := o + rot * Vector3(-hx + 6.0, 0, hz - 4.0)
	k.style(WHITE, 0.6)
	k.box(Vector3(6.0, 3.2, 4.0), php + Vector3(0, 1.6, 0), rot, true)
	C.v18.light_box(k, php + rot * Vector3(0, 2.8, 2.05), rot, 4.8, 0.6, Color(0.1, 0.6, 0.3), WHITE, "صيدلية المستشفى", "", 0.08, 0.9)
	# rows of waiting chairs
	for row in 3:
		for q in 5:
			C.v47.put("plastic_monobloc_chair_01", hp + rot * Vector3(-sz.x * 0.3 + q * 0.7, 0, sz.z * 0.5 + 3.0 + row * 0.9), yaw + PI, 60.0)
	_compound(k, o - Vector3(0, float(b[2]), 0), yaw, hx - 0.6, hz - 0.6, 2.2, WHITE, Color(0.1, 0.5, 0.7), 10.0)
	C.v18.light_box(k, hp + rot * Vector3(0, sz.y + 1.2, sz.z * 0.5), rot, 14.0, 1.6, WHITE, RED, "مستشفى السيدة زينب العام", "وزارة الصحة والسكان", 0.3, 0.8)
	k.instance(C, C._col, "V48Hospital", 0.0, true)
	C.details.place("مستشفى السيدة زينب العام", "Sayeda Zeinab Hospital", Vector3(o.x, 0, o.z), "hospital")
	stats.landmarks += 1
	shots.append(["hospital", o + rot * Vector3(0, 12, hz + 40.0), hp + Vector3(0, 8, 0)])

func _lm_cinema() -> void:
	var b := _blk("cinema")
	var f := _frame(b, Vector3(1, 0, 0))
	var o: Vector3 = f[0]
	var yaw: float = f[1]
	var hx: float = f[2]
	var hz: float = f[3]
	var rot := Basis(Vector3.UP, yaw)
	var k := Kit.new()
	var cp := o + rot * Vector3(-hx * 0.3, 0, hz - 16.0)
	k.frame(cp, yaw)
	k.style(Color(0.82, 0.72, 0.58), 0.8)
	k.box(Vector3(26.0, 13.0, 24.0), Vector3(0, 6.5, -4.0), Basis(), true)
	k.style(Color(0.6, 0.12, 0.1), 0.6)
	k.box(Vector3(27.0, 0.8, 24.8), Vector3(0, 13.2, -4.0), Basis())
	# marquee + posters (أفيش)
	k.style(Color(0.15, 0.12, 0.1), 0.6)
	k.box(Vector3(16.0, 0.4, 3.0), Vector3(0, 4.2, 9.5), Basis())
	var posters := [[Color(0.85, 0.2, 0.15), "الناظر"], [Color(0.15, 0.3, 0.7), "الكيت كات"], [Color(0.9, 0.6, 0.1), "عسل إسود"], [Color(0.25, 0.55, 0.3), "الإرهاب والكباب"]]
	for q in 4:
		var px := -9.0 + q * 6.0
		k.style(Color(0.85, 0.75, 0.3), 0.4, 0.8)
		k.box(Vector3(4.2, 5.6, 0.12), Vector3(px, 8.4, 8.06), Basis())
		k.style((posters[q][0] as Color), 0.5, 0.0, 0.25)
		k.box(Vector3(3.8, 5.2, 0.05), Vector3(px, 8.4, 8.14), Basis())
		k.style(WHITE, 0.5, 0.0, 0.3)
		k.text(posters[q][1], font, 0.55, Vector3(px, 6.6, 8.18), Basis(), 0.01)
		k.style(Color(0.95, 0.85, 0.7), 0.6)
		k.box(Vector3(2.0, 2.4, 0.04), Vector3(px, 9.0, 8.18), Basis())
	k.T = Transform3D.IDENTITY
	C.v18.light_box(k, cp + rot * Vector3(0, 11.4, 8.3), rot, 14.0, 1.8, Color(0.6, 0.1, 0.1), YEL, "سينما الشرق", "عرض مستمر", 0.3, 1.2)
	# rooftop billboard
	var bb := cp + rot * Vector3(0, 13.6, -4.0)
	put("billboard", bb, yaw, 600.0)
	C.v18.light_box(k, bb + rot * Vector3(0, size_of("billboard").y * 0.72, 0.4), rot, 10.0, 4.2, Color(0.95, 0.75, 0.1), Color(0.6, 0.05, 0.05), "شيبسي بالجبنة", "الطعم الأصلي", 0.15, 0.6)
	k.instance(C, C._col, "V48Cinema", 0.0, true)
	C.details.place("سينما الشرق", "El Sharq Cinema", Vector3(o.x, 0, o.z), "cinema")
	stats.landmarks += 1
	shots.append(["cinema", cp + rot * Vector3(0, 6, 34.0), cp + Vector3(0, 7, 0)])
	_row_buildings(Rect2(o.x - 34.0, o.z - 8.0, 30.0, 40.0), b, 2)

func _lm_dahab() -> void:
	var b := _blk("dahab")
	var f := _frame(b, Vector3(0, 0, 1))
	var o: Vector3 = f[0]
	var yaw: float = f[1]
	var hx: float = f[2]
	var hz: float = f[3]
	var rot := Basis(Vector3.UP, yaw)
	var k := Kit.new()
	var mp := o + rot * Vector3(-6.0, 0, 0)
	var sz := size_of("mosque_dahab")
	k.style(Color(0.72, 0.62, 0.48), 0.9)
	k.box(Vector3(sz.x + 8.0, 1.0, sz.z + 8.0), mp + Vector3(0, 0.5, 0), rot, true)
	put("mosque_dahab", mp + Vector3(0, 1.0, 0), yaw, 1000.0)
	C._col_box(Vector3(sz.x * 0.75, sz.y, sz.z * 0.75), mp + Vector3(0, 1.0 + sz.y * 0.5, 0), yaw)
	for s in [-1.0, 1.0]:
		var np := mp + rot * Vector3(s * (sz.x * 0.5 + 5.0), 1.0, sz.z * 0.5 + 1.0)
		put_solid("minaret_v2", np, yaw, 1200.0)
	k.style(Color(0.72, 0.62, 0.48), 0.9)
	for s in 4:
		k.box(Vector3(10.0, 0.25 * (s + 1), 0.6), mp + rot * Vector3(0, 0.125 * (s + 1), sz.z * 0.5 + 4.0 + (3 - s) * 0.6), rot, true)
	_compound(k, o - Vector3(0, float(b[2]), 0), yaw, hx - 0.6, hz - 0.6, 2.6, Color(0.72, 0.62, 0.48), Color(0.5, 0.4, 0.3), 8.0)
	# sahn treatment: two-tone paved courtyard, palms along the walls,
	# central ablution fountain (mida'a) — the real mosque's courtyard is
	# paved and planted, not an empty asphalt plot.
	var cw := (hx - 0.6) * 2.0 - 3.0
	var cd := (hz - 0.6) * 2.0 - 3.0
	var tile := 3.0
	var nx2 := int(cw / tile)
	var nz2 := int(cd / tile)
	for ix in nx2:
		for iz in nz2:
			var light2 := (ix + iz) % 2 == 0
			k.style(Color(0.78, 0.74, 0.66) if light2 else Color(0.62, 0.55, 0.45), 0.55)
			k.box(Vector3(tile - 0.04, 0.06, tile - 0.04), o + rot * Vector3(-cw * 0.5 + (ix + 0.5) * cw / nx2, 0.10, -cd * 0.5 + (iz + 0.5) * cd / nz2), rot)
	# mida'a fountain: octagonal basin + columns + small dome
	var fp := mp + rot * Vector3(10.0, 0, 18.0)
	k.style(Color(0.72, 0.66, 0.58), 0.4)
	k.ngon_prism(3.4, 8, 1.0, fp + Vector3(0, 0.5, 0))
	k.style(Color(0.35, 0.55, 0.6), 0.15, 0.5)
	k.cyl(2.6, 0.25, fp + Vector3(0, 1.0, 0), 12)
	for i in 8:
		var a2 := TAU * i / 8.0
		k.style(Color(0.72, 0.66, 0.58), 0.5)
		k.cyl(0.16, 2.8, fp + Vector3(cos(a2) * 2.6, 2.4, sin(a2) * 2.6), 8)
	k.style(Color(0.62, 0.55, 0.45), 0.5)
	k.cyl(3.1, 0.3, fp + Vector3(0, 3.9, 0), 12)
	k.style(DGREEN, 0.35, 0.4)
	k.dome(2.9, fp + Vector3(0, 4.05, 0), 16, 8, 0.3)
	# palms ringing the sahn
	for i in 10:
		var a3 := TAU * i / 10.0 + 0.31
		var pp2 := o + rot * Vector3(cos(a3) * (cw * 0.5 - 2.5), 0.12, sin(a3) * (cd * 0.5 - 2.5))
		if (pp2 - mp).length() < sz.x * 0.5 + 5.0 or (pp2 - fp).length() < 5.5:
			continue
		put("palm_arabic", pp2, rng.randf() * TAU, 90.0)
	C.v18.light_box(k, o + rot * Vector3(0, 4.2, hz - 0.6), rot, 10.0, 1.2, Color(0.35, 0.25, 0.15), WHITE, "مسجد محمد بك أبو الدهب", "أثر رقم ٩٨", 0.25, 0.6)
	k.instance(C, C._col, "V48DahabMosque", 0.0, true)
	C.details.place("مسجد أبو الدهب", "Abu El-Dahab Mosque", Vector3(o.x, 0, o.z), "mosque")
	_bump_row(Vector3(o.x, 0, float(ZS[1])), Vector3(1, 0, 0), ZHW)
	stats.landmarks += 1
	shots.append(["dahab", o + rot * Vector3(0, 12, hz + 34.0), mp + Vector3(0, 8, 0)])

# ======================================================== residential ====
func _residential() -> void:
	for b in blocks:
		var kind: String = b[1]
		match kind:
			"res":
				_row_buildings(b[0], b, 1)
			"towers":
				_row_buildings(b[0], b, 0)
			"low":
				_row_buildings(b[0], b, 2)
			"hawari":
				_hawari(b)

func _pick(mode: int) -> String:
	var want: Array = []
	for e in LIB:
		var kd: String = e[1]
		if mode == 0 and kd == "tower": want.append(e[0])
		elif mode == 1 and kd == "block": want.append(e[0])
		elif mode == 2 and kd == "low": want.append(e[0])
	if mode == 0 and rng.randf() < 0.35:
		return LIB[[0, 7, 10, 13][rng.randi() % 4]][0]
	return want[rng.randi() % want.size()]

## Buildings along all four edges of a block rect (front faces the street).
func _row_buildings(r: Rect2, b: Array, mode: int) -> void:
	var h0: float = b[2]
	var edges := [
		[Vector2(r.position.x, r.end.y), Vector2(1, 0), r.size.x, Vector2(0, -1)],
		[Vector2(r.end.x, r.position.y), Vector2(-1, 0), r.size.x, Vector2(0, 1)],
	]
	var depth_s := 0.0
	var depth_n := 0.0
	for ei in edges.size():
		var e: Array = edges[ei]
		var dmax := _fill_edge(e[0], e[1], e[2], e[3], h0, mode, r)
		if ei == 0: depth_s = dmax
		else: depth_n = dmax
	var zlen := r.size.y - depth_s - depth_n - 1.0
	if zlen > 10.0:
		_fill_edge(Vector2(r.position.x, r.position.y + depth_n), Vector2(0, 1), zlen, Vector2(1, 0), h0, mode, r)
		_fill_edge(Vector2(r.end.x, r.end.y - depth_s), Vector2(0, -1), zlen, Vector2(-1, 0), h0, mode, r)

func _fill_edge(o: Vector2, dir: Vector2, length: float, inward: Vector2, h0: float, mode: int, r: Rect2) -> float:
	var t := 4.5
	var dmax := 0.0
	var guard := 0
	while t < length - 6.0 and guard < 20:
		guard += 1
		var nm := _pick(mode)
		var sz := size_of(nm)
		if sz.x > length - t - 3.0 or sz.z > minf(r.size.x, r.size.y) * 0.45:
			nm = _pick(2 if mode != 2 else 2)
			sz = size_of(nm)
			if sz.x > length - t - 3.0:
				break
		var c2 := o + dir * (t + sz.x * 0.5) + inward * (4.0 + sz.z * 0.5)
		var p := Vector3(c2.x, h0, c2.y)
		if Vector2(p.x - SQ.x, p.z - SQ.z).length() < SQ_R + 8.0 + sz.length() * 0.4 or not _free(p, 4.0):
			t += 6.0
			continue
		var face := Vector3(-inward.x, 0, -inward.y)
		var yaw := yaw_to(face)
		var tint: Color = PAINTS[rng.randi() % PAINTS.size()]
		put(nm, p, yaw, 700.0, tint)
		C._col_box(Vector3(sz.x * 0.96, sz.y, sz.z * 0.96), p + Vector3(0, sz.y * 0.5, 0), yaw)
		C._bld_rects.append(Rect2(minf(c2.x - (sz.x if absf(dir.x) > 0.5 else sz.z) * 0.5, c2.x + 0.0), c2.y - (sz.z if absf(dir.x) > 0.5 else sz.x) * 0.5, sz.x if absf(dir.x) > 0.5 else sz.z, sz.z if absf(dir.x) > 0.5 else sz.x))
		used.append(p)
		_dress(p, yaw, sz, mode)
		dmax = maxf(dmax, sz.z + 4.0)
		t += sz.x + rng.randf_range(0.0, 1.5)
		stats.buildings += 1
	return dmax

## Per-building dressing (code): shop fronts, balconies with laundry and
## striped curtains, AC units, dishes, tanks, roof rooms, rebar, pigeon
## towers, "للإيجار / للبيع" banners, night window glow.
func _dress(p: Vector3, yaw: float, sz: Vector3, mode: int) -> void:
	var rot := Basis(Vector3.UP, yaw)
	var k := chunk(p, 260)
	var fz := sz.z * 0.5 + 0.04
	var floors := maxi(int(sz.y / 3.1), 1)
	# ground-floor shops
	if mode != 2 or rng.randf() < 0.4:
		var units := clampi(int(sz.x / 4.5), 1, 5)
		for u in units:
			var ux := -sz.x * 0.5 + (u + 0.5) * sz.x / units
			var sh: Array = SHOPS[rng.randi() % SHOPS.size()]
			var w := sz.x / units - 0.5
			var col: Color = [Color(0.8, 0.15, 0.1), Color(0.1, 0.35, 0.65), Color(0.12, 0.5, 0.25), Color(0.9, 0.65, 0.1), Color(0.5, 0.15, 0.45)][rng.randi() % 5]
			# shutter / glass
			k.style(Color(0.55, 0.57, 0.58) if rng.randf() < 0.3 else Color(0.2, 0.18, 0.15), 0.5, 0.5)
			k.box(Vector3(w - 0.4, 2.6, 0.05), p + rot * Vector3(ux, 1.3, fz), rot)
			# goods inside
			k.style(col.lightened(0.3), 0.8, 0.0, 0.2)
			k.box(Vector3(w - 0.8, 1.2, 0.04), p + rot * Vector3(ux, 0.9, fz + 0.02), rot)
			# sign board
			C.v18.light_box(k, p + rot * Vector3(ux, 3.2, fz + 0.12), rot, w - 0.2, 0.7, col, WHITE, sh[0], "", 0.12, 0.8)
			# awning: tin or striped cloth
			if rng.randf() < 0.6:
				var striped := rng.randf() < 0.5
				for q in int((w - 0.3) / 0.5):
					k.style((col if q % 2 == 0 else WHITE) if striped else Color(0.55, 0.5, 0.45), 0.8, 0.0 if striped else 0.5)
					k.box(Vector3(0.5, 0.03, 1.3), p + rot * Vector3(ux - (w - 0.3) * 0.5 + 0.25 + q * 0.5, 2.75, fz + 0.65), rot * Basis(Vector3.RIGHT, 0.3))
			_shop_props(String(sh[1]), p + rot * Vector3(ux, 0, fz + 1.6), yaw, w)
			stats.shops += 1
	# balconies, laundry, curtains, AC, window glow
	for fl in range(1, floors):
		var y := 0.6 + fl * (sz.y / floors)
		if y > sz.y - 1.5:
			break
		for q in clampi(int(sz.x / 6.0), 1, 5):
			var bx := -sz.x * 0.5 + (q + 0.5) * sz.x / clampi(int(sz.x / 6.0), 1, 5)
			var roll := rng.randf()
			if roll < 0.22:
				k.style(CONC.darkened(0.1), 0.9)
				k.box(Vector3(2.6, 0.12, 0.9), p + rot * Vector3(bx, y - 0.4, fz + 0.45), rot)
				k.style(Color(0.2, 0.2, 0.2), 0.5, 0.6)
				k.box(Vector3(2.6, 0.9, 0.04), p + rot * Vector3(bx, y + 0.05, fz + 0.88), rot)
				# laundry line
				for c in 5:
					k.style([Color(0.9, 0.2, 0.2), WHITE, Color(0.2, 0.4, 0.85), YEL, Color(0.3, 0.7, 0.4)][rng.randi() % 5], 0.9)
					k.box(Vector3(0.38, rng.randf_range(0.4, 0.8), 0.02), p + rot * Vector3(bx - 1.0 + c * 0.5, y + 0.55, fz + 1.0), rot)
			elif roll < 0.36:
				# striped curtain (ستارة مقلمة)
				for c in 6:
					k.style(Color(0.85, 0.3, 0.2) if c % 2 == 0 else Color(0.95, 0.9, 0.7), 0.9)
					k.box(Vector3(0.25, 1.4, 0.03), p + rot * Vector3(bx - 0.62 + c * 0.25, y, fz + 0.06), rot)
			elif roll < 0.5:
				C.v47.put("exterior_aircon_unit", p + rot * Vector3(bx + 1.0, y - 0.7, fz + 0.3), yaw, 140.0)
			elif roll < 0.62:
				k.style(Color(0.95, 0.8, 0.45), 0.6, 0.0, 0.35)    # lit window
				k.box(Vector3(1.1, 1.3, 0.02), p + rot * Vector3(bx, y, fz + 0.02), rot)
	# "للإيجار" / "للبيع" banner
	if rng.randf() < 0.18 and floors > 2:
		k.style(WHITE, 0.8)
		k.box(Vector3(2.4, 1.0, 0.03), p + rot * Vector3(sz.x * 0.25, sz.y * 0.55, fz + 0.06), rot)
		k.style(RED, 0.6)
		k.text("للإيجار ٠١٠٠" if rng.randf() < 0.5 else "للبيع ٠١٢٢", font, 0.35, p + rot * Vector3(sz.x * 0.25, sz.y * 0.55, fz + 0.08), rot, 0.01)
	_roof(p + Vector3(0, sz.y, 0), yaw, sz)

func _shop_props(trade: String, p: Vector3, yaw: float, w: float) -> void:
	if not _free(p, 1.5):
		return
	used.append(p)
	var rot := Basis(Vector3.UP, yaw)
	match trade:
		"ahwa":
			put("plastic_chairs", p + rot * Vector3(0, 0, 0.4), yaw + rng.randf_range(-0.3, 0.3), 70.0)
			put("hookah", p + rot * Vector3(1.2, 0, 1.0), rng.randf() * TAU, 50.0)
			put("hookah", p + rot * Vector3(-1.6, 0, 0.8), rng.randf() * TAU, 50.0)
			var k := chunk(p, 90)
			k.style(BLACK, 0.3, 0.3)
			k.box(Vector3(1.0, 0.6, 0.08), p + rot * Vector3(0, 2.4, -1.5), rot)   # TV on the wall
			k.style(Color(0.3, 0.55, 0.9), 0.2, 0.0, 0.8)
			k.box(Vector3(0.9, 0.5, 0.02), p + rot * Vector3(0, 2.4, -1.45), rot)
		"market", "attara", "juice":
			for q in 3:
				C.v47.put("plastic_crate_01" if q % 2 == 0 else "plastic_crate_03", p + rot * Vector3(-w * 0.3 + q * 0.6, 0, -0.6), yaw, 60.0)
		"bakery":
			put("fruit_boxes", p + rot * Vector3(0, 0, -0.6), yaw, 70.0)
		"tyres":
			for q in 4:
				C.v47.put("old_tyre", p + rot * Vector3(-0.8, q * 0.2, -0.5), rng.randf() * TAU, 70.0)
			C.v47.put("Barrel_01", p + rot * Vector3(1.0, 0, -0.5), 0.0, 70.0)
		"foul", "koshary":
			C.v47.put("brass_pot_01", p + rot * Vector3(0, 0.85, -0.6), 0.0, 60.0)
			var k := chunk(p, 90)
			k.style(Color(0.7, 0.72, 0.74), 0.3, 0.8)
			k.box(Vector3(0.8, 0.85, 0.8), p + rot * Vector3(0, 0.425, -0.6), rot, true)
		_:
			if rng.randf() < 0.3:
				put(["scooter", "motorbike", "bicycle"][rng.randi() % 3], p + rot * Vector3(rng.randf_range(-1.0, 1.0), 0, 0.6), yaw + PI * 0.5 + rng.randf_range(-0.3, 0.3), 80.0)

func _roof(p: Vector3, yaw: float, sz: Vector3) -> void:
	var rot := Basis(Vector3.UP, yaw)
	var k := chunk(p, 300)
	var hx := sz.x * 0.5 - 1.2
	var hz := sz.z * 0.5 - 1.2
	if hx < 1.0 or hz < 1.0:
		return
	# rebar columns (عواميد خرسانة طالع منها حديد)
	if rng.randf() < 0.55:
		for cx in [-1.0, 1.0]:
			for cz in [-1.0, 1.0]:
				var cp := p + rot * Vector3(cx * hx, 0, cz * hz)
				k.style(CONC, 0.95)
				k.box(Vector3(0.35, 0.9, 0.35), cp + Vector3(0, 0.45, 0), rot)
				k.style(RUST, 0.7, 0.6)
				for q in 4:
					k.box(Vector3(0.03, 1.1, 0.03), cp + rot * Vector3(-0.1 + (q % 2) * 0.2, 1.35, -0.1 + (q / 2) * 0.2), rot * Basis(Vector3.FORWARD, rng.randf_range(-0.2, 0.2)))
	# roof room (غرفة سطوح)
	if rng.randf() < 0.4:
		var rp := p + rot * Vector3(rng.randf_range(-hx * 0.4, hx * 0.4), 0, -hz * 0.4)
		k.style(Color(0.75, 0.55, 0.45) if rng.randf() < 0.5 else Color(0.85, 0.8, 0.7), 0.9)
		k.box(Vector3(4.0, 2.6, 3.5), rp + Vector3(0, 1.3, 0), rot)
		k.style(Color(0.15, 0.25, 0.4), 0.5)
		k.box(Vector3(0.9, 2.0, 0.04), rp + rot * Vector3(0.8, 1.0, 1.77), rot)
	# water tanks + dishes
	for q in rng.randi_range(1, 3):
		var tp := p + rot * Vector3(rng.randf_range(-hx, hx), 0, rng.randf_range(-hz, hz))
		k.style([Color(0.2, 0.45, 0.8), WHITE, Color(0.2, 0.2, 0.22)][q % 3], 0.6)
		k.cyl(0.55, 1.4, tp + Vector3(0, 0.7, 0), 10)
	for q in rng.randi_range(1, 4):
		var dp := p + rot * Vector3(rng.randf_range(-hx, hx), 0, rng.randf_range(-hz, hz))
		k.style(Color(0.85, 0.85, 0.82), 0.4, 0.5)
		k.box(Vector3(0.05, 1.2, 0.05), dp + Vector3(0, 0.6, 0), rot)
		k.dome(0.45, dp + Vector3(0, 1.2, 0), 10, 3, 0.0, 0.35)
	if rng.randf() < 0.3:
		C.v47.put("exterior_aircon_unit", p + rot * Vector3(rng.randf_range(-hx, hx), 0, hz * 0.5), yaw, 200.0)
	# pigeon tower (برج حمام)
	if rng.randf() < 0.12:
		var pp := p + rot * Vector3(hx * 0.6, 0, hz * 0.5)
		k.style(WOOD, 0.9)
		for q in 4:
			var a := q * PI * 0.5
			k.box(Vector3(0.08, 4.0, 0.08), pp + Vector3(cos(a), 2.0, sin(a)) * Vector3(1.0, 1, 1.0), rot)
		for lv in 6:
			k.style(WOOD.darkened(0.1 * (lv % 2)), 0.9)
			k.box(Vector3(2.0 - lv * 0.12, 0.05, 2.0 - lv * 0.12), pp + Vector3(0, 1.0 + lv * 0.55, 0), rot * Basis(Vector3.UP, lv * 0.3))
	# rooftop billboard on taller buildings
	if sz.y > 20.0 and rng.randf() < 0.2:
		put("billboard", p + rot * Vector3(0, 0, 0), yaw, 700.0)
		var ads := [["فودافون", "كلمني شكرًا", RED], ["أورانج", "عيش اللحظة", Color(1, 0.45, 0.05)], ["حديد عز", "أساس متين", BLUE], ["سمنة كريستال", "أكلة حلوة", YEL]]
		var ad: Array = ads[rng.randi() % ads.size()]
		C.v18.light_box(k, p + rot * Vector3(0, size_of("billboard").y * 0.72, 0.4), rot, 9.0, 3.8, ad[2], WHITE, ad[0], ad[1], 0.15, 0.7)

# ============================================================== hawari ===
## Narrow alleys (6-8 m, no pavement) with two-storey houses, a small zawya
## with a loudspeaker on its minaret, wooden power poles with sagging wires.
func _hawari(b: Array) -> void:
	var r: Rect2 = b[0]
	var h0: float = b[2]
	var ax := r.get_center().x
	var az := r.get_center().y
	var aw := 3.4
	var k := chunk(Vector3(ax, 0, az), 200)
	# alleys cut through the block (asphalt patches over the pavement)
	for e in [[Rect2(ax - aw, r.position.y, aw * 2.0, r.size.y)], [Rect2(r.position.x, az - aw, r.size.x, aw * 2.0)]]:
		var ar: Rect2 = e[0]
		var mi: MeshInstance3D = C._plane(ar.size, Vector3(ar.get_center().x, h0 + 0.012, ar.get_center().y), C.mats.asphalt_lot)
		mi.name = "V48Alley"
		C.road_rects.append(ar)
	# ramps from the street into the alleys
	for e in [[Vector3(ax, 0, r.position.y), Vector3(0, 0, 1)], [Vector3(ax, 0, r.end.y), Vector3(0, 0, -1)], [Vector3(r.position.x, 0, az), Vector3(1, 0, 0)], [Vector3(r.end.x, 0, az), Vector3(-1, 0, 0)]]:
		var p: Vector3 = e[0]
		var d: Vector3 = e[1]
		var ang := atan2(h0, 1.8)
		k.style(Color(0.24, 0.24, 0.25), 0.9)
		k.box(Vector3(aw * 2.0, 0.08, 1.9), p - d * 0.9 + Vector3(0, h0 * 0.5 - 0.02, 0), Basis(Vector3.UP, yaw_to(d)) * Basis(Vector3.RIGHT, -ang), true)
	# four quarters of 2-storey houses facing the alleys and streets
	var quarters := [Rect2(r.position.x, r.position.y, ax - aw - r.position.x, az - aw - r.position.y),
		Rect2(ax + aw, r.position.y, r.end.x - ax - aw, az - aw - r.position.y),
		Rect2(r.position.x, az + aw, ax - aw - r.position.x, r.end.y - az - aw),
		Rect2(ax + aw, az + aw, r.end.x - ax - aw, r.end.y - az - aw)]
	var zi := 0
	for qr in quarters:
		var qq: Rect2 = qr
		if zi == 1:
			_zawya(Vector3(qq.position.x + 8.0, h0, qq.end.y - 7.0), PI)
		else:
			_fill_edge(Vector2(qq.position.x, qq.end.y), Vector2(1, 0), qq.size.x, Vector2(0, -1), h0, 2, qq)
			_fill_edge(Vector2(qq.end.x, qq.position.y), Vector2(-1, 0), qq.size.x, Vector2(0, 1), h0, 2, qq)
		zi += 1
	# wooden / concrete power poles with sagging wires along the alleys
	var prev := Vector3.INF
	for q in 8:
		var pp := Vector3(ax + aw - 0.4, h0, r.position.y + 4.0 + q * (r.size.y - 8.0) / 7.0)
		if absf(pp.z - az) < aw + 1.0:
			continue
		k.style(WOOD if q % 2 == 0 else CONC, 0.9)
		k.cyl(0.13, 8.0, pp + Vector3(0, 4.0, 0), 6, true, true)
		k.style(DSTEEL, 0.5)
		k.box(Vector3(1.2, 0.08, 0.08), pp + Vector3(0, 7.6, 0), Basis())
		C._col_cyl(0.15, 8.0, pp + Vector3(0, 4.0, 0))
		if prev != Vector3.INF:
			_wire(k, prev + Vector3(0, 7.6, 0), pp + Vector3(0, 7.6, 0), 0.6)
			_wire(k, prev + Vector3(0.5, 7.6, 0), pp + Vector3(0.5, 7.6, 0), 0.8)
		prev = pp
	# cats + dogs + parked bikes in the alleys
	for q in 6:
		var p := Vector3(ax + rng.randf_range(-aw + 0.6, aw - 0.6), h0 + 0.012, rng.randf_range(r.position.y + 3.0, r.end.y - 3.0))
		if q < 2:
			put("dog", p, rng.randf() * TAU, 60.0)
		else:
			put(["scooter", "bicycle", "motorbike"][q % 3], p + Vector3(aw - 1.0 - (p.x - ax), 0, 0), PI * rng.randf(), 70.0)
	C.v18.light_box(k, Vector3(ax + aw + 0.4, h0 + 3.2, r.end.y - 1.0), Basis(), 1.8, 0.45, BLUE, WHITE, "حارة السقايين", "", 0.04, 0.3)
	C.details.place("حارة السقايين", "El Saqayin Alley", Vector3(ax, 0, az), "city")
	shots.append(["hawari", Vector3(ax + 1.5, h0 + 1.8, r.end.y + 4.0), Vector3(ax, h0 + 2.5, az)])
	shots.append(["roofs", Vector3(ax + 35.0, 32.0, r.end.y + 30.0), Vector3(ax, 8.0, az)])

func _zawya(p: Vector3, yaw: float) -> void:
	var rot := Basis(Vector3.UP, yaw)
	var k := Kit.new()
	# v65: flat green Sketchfab GLB retired -> code-built neighborhood zawya:
	# two-course sandstone walls, arched windows, portal door, drum + rounded dome
	var W := 10.0
	var D := 9.0
	var H := 4.6
	var sz := Vector3(W, H + 0.5, D)
	k.style(Color(0.6, 0.52, 0.42), 0.9)
	k.box(Vector3(W + 0.8, 0.5, D + 0.8), p + rot * Vector3(0, 0.25, 0), rot, true)
	k.style(Color(0.82, 0.74, 0.6), 0.9)
	k.box(Vector3(W, H, D), p + rot * Vector3(0, 0.5 + H * 0.5, 0), rot, true)
	k.style(Color(0.72, 0.62, 0.5), 0.9)
	for q in 3:
		k.box(Vector3(W + 0.12, 0.28, D + 0.12), p + rot * Vector3(0, 1.3 + q * 1.15, 0), rot)
	# parapet
	k.style(Color(0.72, 0.62, 0.5), 0.9)
	k.box(Vector3(W + 0.3, 0.45, D + 0.3), p + rot * Vector3(0, 0.5 + H + 0.2, 0), rot, true)
	# arched windows: white frame, dark green panel, half-round arch disc
	var place_win := func(lp: Vector3, wyaw: float) -> void:
		var wb := rot * Basis(Vector3.UP, wyaw)
		var wp := p + rot * lp
		k.style(WHITE, 0.6)
		k.box(Vector3(1.15, 2.3, 0.09), wp + wb * Vector3(0, 2.15, 0), wb)
		k.style(Color(0.1, 0.3, 0.25), 0.4, 0.3)
		k.box(Vector3(0.85, 1.7, 0.12), wp + wb * Vector3(0, 2.0, 0), wb)
		k.cyl(0.425, 0.12, wp + wb * Vector3(0, 2.8, 0), 12, true, false, wb * Basis(Vector3.RIGHT, PI * 0.5))
	for s in [-1.0, 1.0]:
		place_win.call(Vector3(s * W * 0.5, 0, -2.2), s * PI * 0.5)
		place_win.call(Vector3(s * W * 0.5, 0, 2.2), s * PI * 0.5)
		place_win.call(Vector3(s * 2.3, 0, D * 0.5), 0.0)
	# entrance portal: proud white frame + dark double door + arch + steps
	var db := rot
	var dp2 := p + rot * Vector3(0, 0, D * 0.5)
	k.style(WHITE, 0.6)
	k.box(Vector3(2.7, 3.6, 0.3), dp2 + db * Vector3(0, 1.8, 0.08), db, true)
	k.style(Color(0.12, 0.3, 0.22), 0.5, 0.3)
	k.box(Vector3(1.9, 2.7, 0.34), dp2 + db * Vector3(0, 1.35, 0.1), db)
	k.style(WHITE, 0.6)
	k.cyl(0.95, 0.3, dp2 + db * Vector3(0, 2.7, 0.12), 14, true, false, db * Basis(Vector3.RIGHT, PI * 0.5))
	k.style(Color(0.85, 0.7, 0.2), 0.4, 0.5)
	for q in 4:
		k.cyl(0.06, 0.06, dp2 + db * Vector3(-0.7 + q * 0.46, 1.35, 0.28), 8, true, false, db * Basis(Vector3.RIGHT, PI * 0.5))
	k.style(Color(0.6, 0.52, 0.42), 0.9)
	k.box(Vector3(3.4, 0.18, 1.2), dp2 + db * Vector3(0, 0.09, 0.7), db, true)
	# drum + rounded dome over the mihrab side
	var dc := p + rot * Vector3(0, 0, -1.0)
	k.style(WHITE, 0.5)
	k.cyl(2.3, 1.5, dc + Vector3(0, 0.5 + H + 0.75, 0), 16, true, true)
	k.style(Color(0.72, 0.62, 0.5), 0.8)
	k.cyl(2.45, 0.25, dc + Vector3(0, 0.5 + H + 0.12, 0), 16, true, true)
	k.style(Color(0.1, 0.42, 0.28), 0.45, 0.3)
	k.dome(2.3, dc + Vector3(0, 0.5 + H + 1.5, 0), 16, 8, 0.3)
	k.style(Color(0.85, 0.7, 0.2), 0.35, 0.6)
	k.cyl(0.07, 0.9, dc + Vector3(0, 0.5 + H + 3.6, 0), 8)
	k.sphere(0.14, dc + Vector3(0, 0.5 + H + 4.1, 0))
	C._col_box(Vector3(W, H + 0.5, D), p + rot * Vector3(0, (H + 0.5) * 0.5, 0), yaw)
	var mp := p + rot * Vector3(W * 0.5 + 1.5, 0, 0)
	put("minaret_v2", mp, yaw, 700.0, Color(1.0, 0.95, 0.9))
	var msz := size_of("minaret_v2")
	C._col_box(Vector3(msz.x * 0.8, msz.y, msz.z * 0.8), mp + Vector3(0, msz.y * 0.5, 0))
	# loudspeakers on top of the minaret
	k.style(Color(0.85, 0.85, 0.82), 0.4, 0.5)
	for q in 4:
		var a := q * PI * 0.5
		k.cone(0.12, 0.3, 0.5, mp + Vector3(0, msz.y * 0.82, 0) + Vector3(cos(a), 0, sin(a)) * (msz.x * 0.5 + 0.2), 8)
	C.v18.light_box(k, p + rot * Vector3(0, 3.6, sz.z * 0.5 + 0.2), rot, 4.0, 0.6, DGREEN, WHITE, "زاوية الرحمة", "", 0.08, 0.7)
	k.instance(C, C._col, "V48Zawya", 0.0, true)
	C.details.place("زاوية الرحمة", "El Rahma Zawya", p, "mosque")
	stats.landmarks += 1

func _wire(k: Kit, a: Vector3, b: Vector3, sag: float) -> void:
	k.style(Color(0.05, 0.05, 0.05), 0.8)
	var prev := a
	for q in range(1, 9):
		var t := float(q) / 8.0
		var p := a.lerp(b, t) - Vector3(0, sin(t * PI) * sag, 0)
		var L := prev.distance_to(p)
		if L > 0.01:
			var d := (p - prev) / L
			k.box(Vector3(0.025, 0.025, L), (prev + p) * 0.5, Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.99 else Vector3.RIGHT))
		prev = p

# ===================================================== street furniture ==
func _street_furniture() -> void:
	for b in blocks:
		var r: Rect2 = b[0]
		var h0: float = b[2]
		var kind: String = b[1]
		var edges := [[Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.end.y), Vector2(0, 1)],
			[Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.position.y), Vector2(0, -1)],
			[Vector2(r.position.x, r.position.y), Vector2(r.position.x, r.end.y), Vector2(-1, 0)],
			[Vector2(r.end.x, r.end.y), Vector2(r.end.x, r.position.y), Vector2(1, 0)]]
		for e in edges:
			var a: Vector2 = e[0]
			var bb: Vector2 = e[1]
			var out: Vector2 = e[2]
			var L := a.distance_to(bb)
			var d := (bb - a) / L
			var road := Vector3(out.x, 0, out.y)
			var on_axis := (absf(a.x - 12.0) < 0.5 or absf(a.x + 12.0) < 0.5) and absf(d.y) > 0.5
			var t := 8.0
			var n := 0
			while t < L - 8.0:
				var q := a + d * t + out * -0.9
				var p := Vector3(q.x, h0, q.y)
				if Vector2(p.x - SQ.x, p.z - SQ.z).length() < SQ_R + 3.0:
					t += 10.0
					continue
				if n % 3 == 0:
					_lamp(p, road, n % 6 == 0)
				elif n % 3 == 1 and kind != "hawari":
					if on_axis:
						_palm(p)
					elif rng.randf() < 0.6:
						_planter_tree(p - road * 0.3)
				elif rng.randf() < 0.18 and _free(p, 6.0):
					var roll := rng.randf()
					if roll < 0.3:
						put_solid("dumpster", p - road * 0.2, yaw_to(road) + PI * 0.5, 120.0, Color(0.7, 1.0, 0.7))
					elif roll < 0.45:
						put("bench", p, yaw_to(road), 80.0)
					elif roll < 0.6:
						put_solid("kiosk", p - road * 0.6, yaw_to(road), 160.0)
					elif roll < 0.72:
						put_solid("kebab_cart", p - road * 0.2, yaw_to(road), 120.0)
					elif roll < 0.82:
						_payphone(p, road)
					elif roll < 0.9:
						C.v47.put("power_box_01", p - road * 0.4, yaw_to(road), 100.0)
					else:
						put("dog", p, rng.randf() * TAU, 60.0)
					used.append(p)
				t += 10.0
				n += 1
	# bus stops on the axis (both sides)
	for z in [-330.0, -515.0, -600.0]:
		for s in [-1.0, 1.0]:
			var p := Vector3(s * 14.2, _blk_h(Vector3(s * 14.2, 0, z)), z)
			put_solid("bus_stop", p, 0.0 if s > 0.0 else PI, 160.0, Color(1, 1, 1), 0.7)
			var k := chunk(p, 120)
			C.v18.light_box(k, p + Vector3(0, 3.3, 0), Basis(Vector3.UP, PI * 0.5 * s), 2.2, 0.45, BLUE, WHITE, "موقف أتوبيس", "", 0.05, 0.6)

func _blk_h(p: Vector3) -> float:
	for b in blocks:
		if (b[0] as Rect2).grow(0.5).has_point(Vector2(p.x, p.z)):
			return b[2]
	return G

func _lamp(p: Vector3, road: Vector3, light: bool) -> void:
	var sz := size_of("lamp_cobra")
	var hx := sz.x * 0.5
	var yaw := atan2(road.z, -road.x)
	put("lamp_cobra", p + road * (hx - 0.1), yaw, 300.0, Color(0.75, 0.82, 0.75))
	C._col_cyl(0.12, 8.0, p + Vector3(0, 4.0, 0))
	_bulb(p + road * (sz.x - 0.35) + Vector3(0, sz.y - 0.35, 0), light)
	stats.lamps += 1

func _bulb(p: Vector3, light: bool) -> void:
	C._bbox("lamp_bulb", C.lamp_mat, Vector3(0.3, 0.05, 0.5), p, 0.0, 400.0, false)
	if light:
		var l := OmniLight3D.new()
		l.position = p - Vector3(0, 0.5, 0)
		l.omni_range = 18.0
		l.omni_attenuation = 1.2
		l.light_color = Color(1, 0.72, 0.4)       # sodium yellow
		l.distance_fade_enabled = true
		l.distance_fade_begin = 90.0
		l.distance_fade_length = 30.0
		l.visible = false
		C.add_child(l)
		C.lamp_lights.append(l)

func _planter_tree(p: Vector3) -> void:
	var k := chunk(p, 160)
	k.style(CONC, 0.95)
	k.box(Vector3(1.4, 0.5, 1.4), p + Vector3(0, 0.25, 0), Basis(), true)
	k.style(Color(0.3, 0.22, 0.15), 0.95)
	k.box(Vector3(1.2, 0.02, 1.2), p + Vector3(0, 0.5, 0), Basis())
	if rng.randf() < 0.25:
		# poinciana (بونسيانا) with red crown
		k.style(Color(0.35, 0.25, 0.18), 0.9)
		k.cyl(0.14, 3.2, p + Vector3(0, 2.1, 0), 6)
		k.style(Color(0.85, 0.15, 0.08), 0.9)
		k.dome(2.6, p + Vector3(0, 3.4, 0), 10, 3, 0.0, 0.5)
		k.style(Color(0.2, 0.42, 0.15), 0.9)
		k.dome(2.3, p + Vector3(0, 3.2, 0), 10, 3, 0.0, 0.45)
		C._col_cyl(0.2, 3.0, p + Vector3(0, 1.5, 0))
	else:
		C._tree(p + Vector3(0, 0.5, 0), false, rng.randf_range(0.9, 1.3))

func _payphone(p: Vector3, road: Vector3) -> void:
	var k := chunk(p, 90)
	k.style(Color(0.15, 0.35, 0.6), 0.6)
	k.box(Vector3(0.15, 2.0, 0.15), p + Vector3(0, 1.0, 0), Basis(), true)
	k.box(Vector3(0.7, 0.9, 0.08), p + Vector3(0, 1.4, 0) + road * 0.1, Basis(Vector3.UP, yaw_to(road)))
	put("payphone", p + Vector3(0, 1.1, 0) + road * 0.16, yaw_to(road), 50.0)

# ========================================================== footbridge ===
func _footbridge() -> void:
	var p := Vector3(0, 0.0, BRIDGE_Z)
	var sz := size_of("footbridge")
	put("footbridge", Vector3(0, G, BRIDGE_Z), 0.0, 900.0, Color(0.35, 0.75, 0.4))
	# piers outside the carriageway, deck high above (no collision on traffic)
	for s in [-1.0, 1.0]:
		C._col_box(Vector3(3.0, sz.y, 3.0), Vector3(s * (sz.x * 0.5 - 1.5), sz.y * 0.5, BRIDGE_Z))
	var k := chunk(p, 300)
	C.v18.light_box(k, Vector3(0, sz.y * 0.82, BRIDGE_Z + sz.z * 0.08), Basis(), 6.0, 0.9, GREEN, WHITE, "كوبري مشاة", "", 0.1, 0.5)
	C.details.place("كوبري المشاة", "Pedestrian Bridge", p, "city")
	stats.landmarks += 1
	shots.append(["footbridge", Vector3(6.0, 2.5, BRIDGE_Z + 45.0), Vector3(0, 5.0, BRIDGE_Z)])

# ========================================================== roadworks ====
## Road works on z = -550 (حفر + حواجز + أقماع): cars drive around them.
func _roadworks() -> void:
	var c := Vector3(-135.0, 0, -548.0)
	var k := Kit.new()
	k.style(Color(0.38, 0.28, 0.18), 1.0)
	k.box(Vector3(9.0, 0.05, 3.2), c + Vector3(0, 0.03, 0), Basis())
	k.style(Color(0.25, 0.18, 0.12), 1.0)
	k.box(Vector3(7.0, 0.06, 2.2), c + Vector3(0, 0.04, 0), Basis())
	for q in 4:
		k.style(Color(0.45, 0.33, 0.2), 1.0)
		k.dome(1.0 + q * 0.2, c + Vector3(-5.5 + q * 3.6, 0.02, 2.4 * (1.0 if q % 2 == 0 else -1.0) * 0.3), 8, 3, 0.0, 0.5)
	for q in 9:
		_cone(k, c + Vector3(-6.0 + q * 1.5, 0, -2.2))
		_cone(k, c + Vector3(-6.0 + q * 1.5, 0, 2.2))
	put("concrete_barrier", c + Vector3(-6.5, 0, 0), 0.0, 160.0)
	put("concrete_barrier", c + Vector3(6.5, 0, 0), 0.0, 160.0)
	put("road_barrier", c + Vector3(0, 0, -2.6), PI * 0.5, 120.0)
	for s in [-1.0, 1.0]:
		C._col_box(Vector3(14.0, 1.0, 0.4), c + Vector3(0, 0.5, s * 2.0))
		C._col_box(Vector3(0.6, 1.0, 4.0), c + Vector3(s * 7.0, 0.5, 0))
	C.v18.light_box(k, c + Vector3(-7.5, 1.2, -2.6), Basis(Vector3.UP, PI), 2.2, 0.8, YEL, BLACK, "احذر", "أعمال حفر", 0.05, 0.4)
	k.instance(C, C._col, "V48Roadworks", 0.0, true)
	C.details.place("أعمال حفر", "Road Works", c, "city")
	shots.append(["roadworks", c + Vector3(-22.0, 3.0, -2.0), c])

# =========================================================== corniche ====
## Promenade + canal along the north edge: railing, benches, palms, lanterns.
func _corniche() -> void:
	var z0 := Z_END                  # kerb of the last road
	var zp := z0 - 9.0               # end of the promenade
	var zc := zp - 16.0              # far bank
	_poly_slab(PackedVector2Array([Vector2(-276, zp), Vector2(276, zp), Vector2(276, z0), Vector2(-276, z0)]), 0.2, tile_mat("tiles_grey", 0.5), "V48Promenade")
	_kerbs(PackedVector2Array([Vector2(-276, z0 - 0.01), Vector2(276, z0 - 0.01)]), 0.2)
	C._slab(Vector3(560.0, 1.0, 16.0), Vector3(0, -3.2, (zp + zc) * 0.5), C.mats.soil, false)
	var w: MeshInstance3D = C._plane(Vector2(560.0, 16.0), Vector3(0, -1.2, (zp + zc) * 0.5), C.mats.water)
	w.name = "V48Canal"
	for z in [zp + 0.4, zc - 0.4]:
		C._slab(Vector3(560.0, 3.6, 0.8), Vector3(0, -1.6, z), C.mats.stone, true)
	C._slab(Vector3(560.0, 0.2, 14.0), Vector3(0, 0.1, zc - 7.0), C.mats.grass, true)
	var k := Kit.new()
	k.style(Color(0.15, 0.3, 0.2), 0.5, 0.6)
	var x := -275.0
	while x < 275.0:
		k.box(Vector3(0.08, 1.1, 0.08), Vector3(x, 0.75, zp + 0.5), Basis())
		x += 2.0
	k.box(Vector3(552.0, 0.08, 0.1), Vector3(0, 1.28, zp + 0.5), Basis())
	k.box(Vector3(552.0, 0.05, 0.06), Vector3(0, 0.7, zp + 0.5), Basis())
	C._col_box(Vector3(552.0, 2.0, 0.4), Vector3(0, 1.0, zp + 0.5))
	k.instance(C, C._col, "V48Corniche", 0.0, true)
	var xx := -268.0
	var q := 0
	while xx < 268.0:
		var p := Vector3(xx, 0.2, zp + 2.0)
		if q % 2 == 0:
			_palm(p)
		else:
			put("lamp_heritage", p, 0.0, 220.0)
			_bulb(p + Vector3(0, 4.2, 0), q % 4 == 1)
			put("bench", p + Vector3(2.5, 0, 0.2), 0.0, 80.0)
		xx += 12.0
		q += 1
	C.details.place("كورنيش الترعة", "Canal Corniche", Vector3(0, 0, zp), "city")
	C._park_rects.append(Rect2(-276, zp, 552, z0 - zp))
	shots.append(["corniche", Vector3(40.0, 3.0, z0 + 2.0), Vector3(0, 1.5, zp)])

## East / west edges: pavement + hedge wall like the old ring road.
func _edges() -> void:
	for s in [-1.0, 1.0]:
		var x: float = s * 276.0
		var len := -282.5 - (Z_END - 9.0)
		var zc := (-282.5 + Z_END - 9.0) * 0.5
		C._slab(Vector3(4.5, C.CURB_H, len), Vector3(x + s * 2.25, C.CURB_H * 0.5, zc), C.mats.paving_grey)
		C._curb_line(Vector3(x, 0, -282.5), Vector3(x, 0, Z_END - 9.0))
		C._bbox("hedge", C.mats.foliage, Vector3(1.2, 1.3, len), Vector3(x + s * 3.9, C.CURB_H + 0.65, zc), 0.0, 0.0, false)
		C._col_box(Vector3(1.2, 3.0, len), Vector3(x + s * 3.9, 1.5, zc))

# ============================================================= ramadan ===
func _ramadan() -> void:
	var b := _blk("hawari")
	if b.is_empty():
		return
	var r: Rect2 = b[0]
	var h0: float = b[2]
	var ax := r.get_center().x
	var k := chunk(Vector3(ax, 0, r.get_center().y), 160)
	for q in 6:
		var z := r.position.y + 6.0 + q * (r.size.y - 12.0) / 5.0
		var a := Vector3(ax - 3.4, h0 + 5.5, z)
		var bpt := Vector3(ax + 3.4, h0 + 5.5, z + rng.randf_range(-2.0, 2.0))
		_wire(k, a, bpt, 0.5)
		for f in 9:
			var t := (f + 0.5) / 9.0
			var p := a.lerp(bpt, t) - Vector3(0, sin(t * PI) * 0.5 + 0.18, 0)
			k.style([RED, YEL, Color(0.2, 0.5, 1.0), Color(0.2, 0.8, 0.3)][f % 4], 0.6, 0.0, 0.6)
			k.extrude(Kit.tri_poly(0.16, true), 0.01, p, Basis.looking_at((bpt - a).normalized().cross(Vector3.UP), Vector3.UP))
		# fanous (فانوس رمضان) in the middle
		var m := a.lerp(bpt, 0.5) - Vector3(0, 1.1, 0)
		k.style(Color(0.85, 0.65, 0.25), 0.3, 0.8)
		k.cone(0.0, 0.3, 0.35, m + Vector3(0, 0.45, 0), 6)
		k.style([RED, Color(0.2, 0.5, 1.0), YEL][q % 3], 0.3, 0.0, 1.2)
		k.ngon_prism(0.25, 6, 0.55, m - Vector3(0, 0.1, 0))
		k.style(Color(0.85, 0.65, 0.25), 0.3, 0.8)
		k.cone(0.3, 0.05, 0.2, m - Vector3(0, 0.3, 0), 6)

# ============================================================ helpers ====
## Compound wall with posts and a top band, gate gap on the +z (street) side.
func _compound(k: Kit, o: Vector3, yaw: float, hx: float, hz: float, h: float, col: Color, top: Color, gate: float, rails := false) -> void:
	var rot := Basis(Vector3.UP, yaw)
	var segs := [[Vector3(-hx, 0, -hz), Vector3(hx, 0, -hz)], [Vector3(-hx, 0, -hz), Vector3(-hx, 0, hz)], [Vector3(hx, 0, -hz), Vector3(hx, 0, hz)],
		[Vector3(-hx, 0, hz), Vector3(-gate * 0.5, 0, hz)], [Vector3(gate * 0.5, 0, hz), Vector3(hx, 0, hz)]]
	var y0 := _blk_h(o)
	for s in segs:
		var a: Vector3 = s[0]
		var b: Vector3 = s[1]
		var L := a.distance_to(b)
		if L < 0.3:
			continue
		var m := o + rot * ((a + b) * 0.5) + Vector3(0, y0, 0)
		var dr := rot * ((b - a) / L)
		var rb := Basis(Vector3.UP, yaw_to(dr))
		if rails:
			k.style(col, 0.5, 0.6)
			k.box(Vector3(0.06, 0.08, L), m + Vector3(0, h - 0.1, 0), rb)
			k.box(Vector3(0.06, 0.08, L), m + Vector3(0, 0.6, 0), rb)
			k.style(CONC, 0.9)
			k.box(Vector3(0.3, 0.5, L), m + Vector3(0, 0.25, 0), rb, true)
			var n := int(L / 0.25)
			k.style(col, 0.5, 0.6)
			for q in n:
				k.box(Vector3(0.03, h, 0.03), o + rot * a.lerp(b, (q + 0.5) / n) + Vector3(0, y0 + h * 0.5, 0), rb)
		else:
			k.style(col, 0.85)
			k.box(Vector3(0.3, h, L), m + Vector3(0, h * 0.5, 0), rb, true)
			k.style(top, 0.7)
			k.box(Vector3(0.36, 0.2, L + 0.06), m + Vector3(0, h + 0.1, 0), rb)
		C._col_box(Vector3(0.3, h, L), m + Vector3(0, h * 0.5, 0), yaw_to(dr))
	# gate posts + iron gate leaves (open)
	for s in [-1.0, 1.0]:
		var gp := o + rot * Vector3(s * gate * 0.5, 0, hz) + Vector3(0, y0, 0)
		k.style(col.darkened(0.1), 0.8)
		k.box(Vector3(0.6, h + 0.8, 0.6), gp + Vector3(0, (h + 0.8) * 0.5, 0), rot, true)
		k.style(Color(0.12, 0.12, 0.12), 0.5, 0.7)
		var leaf := rot * Basis(Vector3.UP, s * 1.3)
		for q in 8:
			k.box(Vector3(0.04, h, 0.04), gp + leaf * Vector3(-s * (0.3 + q * gate * 0.06), h * 0.5, 0), leaf)
		k.box(Vector3(gate * 0.48, 0.06, 0.05), gp + leaf * Vector3(-s * gate * 0.24, h - 0.1, 0), leaf)

func _flag(k: Kit, p: Vector3, h := 7.0) -> void:
	k.style(STEEL, 0.3, 0.9)
	k.cyl(0.06, h, p + Vector3(0, h * 0.5, 0), 8, true, true)
	var cols := [RED, WHITE, BLACK]
	for q in 3:
		k.style(cols[q], 0.8)
		k.box(Vector3(1.8, 0.4, 0.02), p + Vector3(0.95, h - 0.3 - q * 0.4, 0), Basis())
	k.style(Color(0.85, 0.65, 0.2), 0.4, 0.7)
	k.box(Vector3(0.25, 0.25, 0.025), p + Vector3(0.95, h - 0.7, 0), Basis())

func _eagle(k: Kit, p: Vector3, rot: Basis, s: float) -> void:
	k.style(Color(0.85, 0.65, 0.2), 0.35, 0.8)
	k.extrude(Kit.tri_poly(0.6 * s, true), 0.06, p, rot)
	for side in [-1.0, 1.0]:
		k.box(Vector3(1.0 * s, 0.25 * s, 0.05), p + rot * Vector3(side * 0.6 * s, 0.2 * s, 0.02), rot * Basis(Vector3.FORWARD, side * 0.35))
	k.style(WHITE, 0.6)
	k.box(Vector3(0.35 * s, 0.4 * s, 0.07), p + rot * Vector3(0, -0.1 * s, 0.03), rot)

func _cone(k: Kit, p: Vector3) -> void:
	k.style(BLACK, 0.8)
	k.box(Vector3(0.42, 0.04, 0.42), p + Vector3(0, 0.02, 0), Basis())
	k.style(Color(1.0, 0.42, 0.04), 0.5, 0.0, 0.15)
	k.cone(0.18, 0.03, 0.72, p + Vector3(0, 0.04, 0), 10)
	k.style(WHITE, 0.3, 0.0, 0.3)
	k.cone(0.125, 0.095, 0.1, p + Vector3(0, 0.34, 0), 10, false)

func _cross(k: Kit, p: Vector3, h: float, pole := 0.0) -> void:
	if pole > 0.0:
		k.style(CONC, 0.9)
		k.box(Vector3(0.5, pole, 0.5), p + Vector3(0, pole * 0.5, 0), Basis(), true)
		p += Vector3(0, pole, 0)
	k.style(Color(0.85, 0.7, 0.3), 0.3, 0.9)
	k.box(Vector3(h * 0.12, h, h * 0.12), p + Vector3(0, h * 0.5, 0), Basis())
	k.box(Vector3(h * 0.6, h * 0.12, h * 0.12), p + Vector3(0, h * 0.65, 0), Basis())

# ============================================================== flush ====
func flush() -> void:
	for key in inst.keys():
		var parts := String(key).split("|")
		var name := parts[0]
		var vis := float(parts[1])
		var mesh: ArrayMesh = meshes[name]
		var cs := clampf(vis * 0.5, 30.0, 200.0)
		var cells := {}
		for e in inst[key]:
			var xf: Transform3D = e[0]
			var ck := Vector2i(int(floor(xf.origin.x / cs)), int(floor(xf.origin.z / cs)))
			if not cells.has(ck):
				cells[ck] = []
			cells[ck].append(e)
		for ck in cells.keys():
			var list: Array = cells[ck]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = mesh
			mm.instance_count = list.size()
			for i in list.size():
				mm.set_instance_transform(i, list[i][0])
				mm.set_instance_color(i, list[i][1])
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "V48_%s_%d_%d" % [name, ck.x, ck.y]
			mmi.multimesh = mm
			mmi.visibility_range_end = vis
			mmi.visibility_range_end_margin = 10.0
			if vis <= 130.0:
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			C.add_child(mmi)
	inst.clear()
	for key in far.keys():
		var parts := String(key).split("|")
		var e: Array = far[key]
		var list: Array = e[2]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = e[0]
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "V48Far_%s" % parts[0]
		mmi.multimesh = mm
		mmi.material_override = e[1]
		mmi.visibility_range_begin = float(parts[1])
		mmi.visibility_range_begin_margin = 5.0
		mmi.visibility_range_end = float(parts[2])
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		C.add_child(mmi)
	far.clear()
	for ck in chunks.keys():
		var k: Kit = chunks[ck]
		k.T = Transform3D.IDENTITY
		k.instance(C, C._col, "V48Detail_%d_%d_%d" % [ck.x, ck.y, ck.z], float(ck.z), ck.z > 130)
	chunks.clear()
