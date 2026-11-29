extends RefCounted
## v47 — Egyptian street life pass (build-time only, baked by tools/bake_city.gd).
##
## Real scanned CC0 props from Poly Haven (res://assets/city/v47/models, see
## CREDITS.md) are placed in front of the shops by trade and along the
## pavements, drawn as MultiMeshInstance3D per cell (one draw call per model
## surface per cell, distance culled):
##   * ahwa      — monobloc plastic chairs, round tables, metal stools
##   * auto      — stacks of old tyres, rusty rims, tyre pump, oil barrels,
##                 welding cart, tool chest, jerrycans  (ورشة كاوتش / ميكانيكي)
##   * market    — plastic crates, jerrycans
##   * bakery    — wooden bread crates + bread rack + flour sacks
##   * foul/koshary/resto — brass foul pot (قدرة فول) on a stand
##   * pavements — electric / utility boxes with tutoring & plumber flyers,
##                 rubbish bags, bins, gas cylinders, manholes, street cats
##   * roofs     — real exterior AC units, horizontal blue water tanks
## Kit geometry (scripts/city_kit.gd, one shared material, concave colliders):
##   * kiosks (كشك سجائر وشيبسي) with drink fridges, street carts
##     (عربية فول / بطاطا / تين شوكي)
##   * sagging overhead power / dish cables between facing buildings
##   * microbus terminal (موقف ميكروباص) on block (1,3): bent tin canopies
##     (PBR rusty corrugated iron), route boards, platforms, tea & sandwich
##     kiosk, jersey barriers, police checkpoint (كمين) with cones & barriers,
##     parked HiAce microbuses
##   * Coptic church with twin bell towers and domes next to the terminal

const Kit := preload("res://scripts/city_kit.gd")
const MD := "res://assets/city/v47/models/%s/%s.gltf"
const TX := "res://assets/city/v47/textures/%s/%s_%s.jpg"
const G := 0.15
const TERMINAL_BLOCK := Vector2i(1, 3)
const SW := 4.5          # pavement width (city.gd SW)

const RED := Color(0.75, 0.08, 0.06)
const GREEN := Color(0.12, 0.42, 0.22)
const DGREEN := Color(0.08, 0.26, 0.14)
const BLUE := Color(0.1, 0.28, 0.62)
const YEL := Color(0.96, 0.78, 0.1)
const WHITE := Color(0.94, 0.93, 0.9)
const BLACK := Color(0.05, 0.05, 0.05)
const STEEL := Color(0.6, 0.62, 0.64)
const DSTEEL := Color(0.2, 0.21, 0.23)
const RUST := Color(0.45, 0.24, 0.12)
const WOOD := Color(0.5, 0.32, 0.17)
const CONC := Color(0.66, 0.65, 0.62)
const CREAM := Color(0.9, 0.84, 0.7)
const ORANGE := Color(1.0, 0.42, 0.04)
const FLYERS := ["دروس خصوصية", "سباك ٠١٠٠", "كهربائي", "مدرس رياضيات", "شقة للإيجار", "فني دش"]
const ROUTES := [["رمسيس", "العتبة"], ["التحرير", "الدقي"], ["الهرم", "فيصل"], ["الجيزة", "المنيب"], ["شبرا", "روض الفرج"], ["الدائري", "المرج"]]

var C: Node3D
var font: Font
var rng := RandomNumberGenerator.new()
var meshes := {}          # model name -> ArrayMesh (bottom at y = 0)
var aabbs := {}           # model name -> AABB
var inst := {}            # "name|vis" -> Array[Transform3D]
var chunks := {}          # Vector3i(cx, cz, vis) -> Kit
var used: Array[Vector3] = []
var kiosk_pts: Array[Vector3] = []
var kiosk_log: Array = []      # [kind, pos] for tests / screenshots
var _tex_mats := {}
var stats := {"models": 0, "props": 0, "kiosks": 0, "carts": 0, "wires": 0, "cats": 0, "flyers": 0, "roof": 0, "shops": 0}

func setup(city: Node3D) -> void:
	C = city
	rng.seed = 47_2026
	font = load("res://assets/fonts/Almarai-Bold.ttf")

# ============================================================ models =====
## Loads a Poly Haven glTF once and merges it into one mesh with one surface
## per material, moved so its base sits on y = 0 and centred on x/z.
func model(name: String) -> ArrayMesh:
	if meshes.has(name):
		return meshes[name]
	var ps: PackedScene = load(MD % [name, name])
	var root: Node = ps.instantiate()
	var parts: Array = []
	var box := AABB()
	var first := true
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
		parts.append([mi, xf])
		var bb: AABB = xf * mi.mesh.get_aabb()
		box = bb if first else box.merge(bb)
		first = false
	var off := Transform3D(Basis(), Vector3(-box.get_center().x, -box.position.y, -box.get_center().z))
	var by_mat := {}
	var order: Array = []
	for pr in parts:
		var mi: MeshInstance3D = pr[0]
		for s in mi.mesh.get_surface_count():
			var mat: Material = mi.get_surface_override_material(s)
			if mat == null:
				mat = mi.mesh.surface_get_material(s)
			if not by_mat.has(mat):
				var st := SurfaceTool.new()
				by_mat[mat] = st
				order.append(mat)
			(by_mat[mat] as SurfaceTool).append_from(mi.mesh, s, off * (pr[1] as Transform3D))
	var out := ArrayMesh.new()
	for mat in order:
		var st: SurfaceTool = by_mat[mat]
		st.commit(out)
		var m: Material = mat.duplicate() if mat != null else null
		if m is StandardMaterial3D:
			(m as StandardMaterial3D).texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		out.surface_set_material(out.get_surface_count() - 1, m)
	root.free()
	meshes[name] = out
	aabbs[name] = AABB(Vector3(-box.size.x * 0.5, 0, -box.size.z * 0.5), box.size)
	stats.models += 1
	return out

func size_of(name: String) -> Vector3:
	model(name)
	return (aabbs[name] as AABB).size

## Queues one instance of a real model.
func put(name: String, pos: Vector3, yaw := 0.0, vis := 90.0, extra := Basis()) -> void:
	model(name)
	var k := "%s|%d" % [name, int(vis)]
	if not inst.has(k):
		inst[k] = []
	inst[k].append(Transform3D(Basis(Vector3.UP, yaw) * extra, pos))
	stats.props += 1

func _col(size: Vector3, pos: Vector3, yaw := 0.0) -> void:
	C._col_box(size, pos, yaw)

## Free spot test (keeps props, kiosks and carts from piling up).
func _free(p: Vector3, r: float) -> bool:
	if C._blocked(p) or C._in_canal(p):
		return false
	for u in used:
		if Vector2(u.x - p.x, u.z - p.z).length() < r:
			return false
	return true

func _claim(p: Vector3) -> void:
	used.append(p)

func chunk(p: Vector3, vis := 120) -> Kit:
	var cs := clampf(vis * 0.5, 40.0, 200.0)
	var ck := Vector3i(int(floor(p.x / cs)), int(floor(p.z / cs)), vis)
	if not chunks.has(ck):
		chunks[ck] = Kit.new()
	return chunks[ck]

## PBR CC0 material (Poly Haven), triplanar so plain boxes tile correctly.
func tex_mat(name: String, scale := 0.5, tint := Color.WHITE) -> StandardMaterial3D:
	var key := "%s_%.2f_%s" % [name, scale, tint.to_html()]
	if _tex_mats.has(key):
		return _tex_mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(TX % [name, name, "diff"])
	m.albedo_color = tint
	m.normal_enabled = true
	m.normal_texture = load(TX % [name, name, "nor"])
	var arm: Texture2D = load(TX % [name, name, "arm"])
	m.roughness_texture = arm
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.metallic_texture = arm
	m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	m.metallic = 1.0
	m.ao_enabled = true
	m.ao_texture = arm
	m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_tex_mats[key] = m
	return m

func tbox(mat: Material, size: Vector3, pos: Vector3, rot := Basis(), collide := true, vis := 0.0, nm := "V47Tex") -> void:
	var mi := MeshInstance3D.new()
	mi.name = nm
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.transform = Transform3D(rot, pos)
	if vis > 0.0:
		mi.visibility_range_end = vis
		mi.visibility_range_end_margin = 10.0
	C.add_child(mi)
	if collide:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		cs.transform = Transform3D(rot, pos)
		C._col.add_child(cs)

# ====================================================== street pass ======
func street(specs: Array) -> void:
	_shop_fronts()
	for s in specs:
		_building_edge(s)
		_roof(s)
	_kiosks_and_carts(specs)
	_wires(specs)

## Outdoor props per trade, in front of each shop.
func _shop_fronts() -> void:
	if C.shops == null:
		return
	for sl in C.shops.slots:
		if String(sl.get("kind", "")) != "shop" or not sl.has("arch"):
			continue
		var s: Dictionary = sl.spec
		var f: Vector3 = s.front
		var r: Vector3 = s.right
		var o: Vector3 = (sl.pos as Vector3) + Vector3(0, G, 0)
		var uw: float = sl.uw
		var yaw: float = s.yaw
		var arch: String = sl.arch
		var tag: String = String((sl.sign as Array)[2]) if sl.has("sign") else ""
		var at := func(lx: float, d: float) -> Vector3: return o + r * lx + f * d
		var done := true
		match arch:
			"ahwa":
				var n_t := clampi(int(uw / 3.2), 1, 3)
				for t in n_t:
					var lx := (t - (n_t - 1) * 0.5) * 3.0
					var tp: Vector3 = at.call(lx, 2.3)
					if not _free(tp, 1.0):
						continue
					put("round_wooden_table_01", tp, rng.randf() * TAU, 70.0)
					for c in 3:
						var a := TAU * c / 3.0 + rng.randf_range(-0.3, 0.3)
						var cp: Vector3 = tp + Vector3(cos(a), 0, sin(a)) * 0.85
						put("plastic_monobloc_chair_01", cp, -a - PI * 0.5 + rng.randf_range(-0.4, 0.4), 70.0)
					if rng.randf() < 0.5:
						put("metal_stool_01", at.call(lx + 1.3, 1.2), rng.randf() * TAU, 60.0)
					_claim(tp)
			"auto":
				var tp: Vector3 = at.call(-uw * 0.3, 1.6)
				_tyre_stack(tp, rng.randi_range(3, 6))
				_tyre_stack(tp + r * 0.9, rng.randi_range(2, 5))
				_tyre_stack(tp + r * 0.45 + f * 0.85, rng.randi_range(1, 4))
				put("rusted_wheel_rim_01", at.call(-uw * 0.3 - 0.9, 0.35), yaw + PI * 0.5, 70.0)
				put("tire_pump", at.call(uw * 0.05, 0.6), yaw, 70.0)
				put("Barrel_01", at.call(uw * 0.3, 0.7), rng.randf() * TAU, 90.0)
				put("barrel_03", at.call(uw * 0.3 + 0.75, 0.75), rng.randf() * TAU, 90.0)
				put("portable_welding_cart", at.call(uw * 0.15, 1.9), yaw + rng.randf_range(-0.5, 0.5), 70.0)
				put("metal_tool_chest", at.call(uw * 0.38, 1.8), yaw + PI, 70.0)
				put("metal_jerrycan_green", at.call(uw * 0.42, 0.35), yaw, 55.0)
				_claim(at.call(0, 1.5))
				_col(Vector3(uw * 0.9, 1.0, 2.0), at.call(0, 1.3) + Vector3(0, 0.5, 0), yaw)
			"market", "juice", "attara", "flowers":
				for k in rng.randi_range(2, 4):
					var cp: Vector3 = at.call(rng.randf_range(-uw * 0.4, uw * 0.4), rng.randf_range(0.6, 1.3))
					var stack := rng.randi_range(1, 3)
					var nm := "plastic_crate_01" if rng.randf() < 0.6 else "plastic_crate_03"
					var h := size_of(nm).y
					var cy := rng.randf() * 0.3
					for q in stack:
						put(nm, cp + Vector3(0, q * h, 0), yaw + cy + rng.randf_range(-0.08, 0.08), 70.0)
				if rng.randf() < 0.5:
					put("plastic_jerrycan", at.call(uw * 0.45, 0.4), rng.randf() * TAU, 55.0)
			"bakery":
				for k in 3:
					var cp: Vector3 = at.call(-uw * 0.35 + k * 0.9, 0.8)
					for q in rng.randi_range(2, 4):
						put("wooden_crate_01", cp + Vector3(0, q * size_of("wooden_crate_01").y, 0), yaw + rng.randf_range(-0.1, 0.1), 70.0)
				put("steel_frame_shelves_01", at.call(uw * 0.3, 0.7), yaw, 70.0)
				for k in rng.randi_range(2, 4):
					put("cement_bag", at.call(uw * 0.05 + k * 0.45, 0.5), yaw + rng.randf_range(-0.3, 0.3), 55.0)
			"resto", "fastfood", "grill":
				var foul := tag.contains("foul") or tag.contains("ful") or tag.contains("taam") or tag.contains("koshar") or rng.randf() < 0.3
				if foul:
					var sp: Vector3 = at.call(-uw * 0.3, 0.8)
					var k := chunk(sp, 90)
					k.style(Color(0.7, 0.72, 0.74), 0.3, 0.8)
					k.box(Vector3(0.8, 0.85, 0.8), sp + Vector3(0, 0.425, 0), Basis(Vector3.UP, yaw), true)
					put("brass_pot_01", sp + Vector3(0, 0.85, 0), rng.randf() * TAU, 70.0)
					put("plastic_monobloc_chair_01", at.call(-uw * 0.3 + 1.0, 0.8), yaw + PI * 0.6, 70.0)
			"electric", "office":
				put("wooden_ladder", at.call(uw * 0.4, 0.25), yaw, 70.0, Basis(Vector3.RIGHT, -0.2))
				for k in 3:
					put("cement_bag", at.call(-uw * 0.3 + k * 0.5, 0.5), yaw, 55.0)
			_:
				done = false
		if done:
			stats.shops += 1
			if (arch == "ahwa" or arch == "auto") and kiosk_log.filter(func(e): return e[0] == arch).size() < 2:
				kiosk_log.append([arch, o + f * 2.0, f])

func _tyre_stack(p: Vector3, n: int) -> void:
	var sz := size_of("old_tyre")
	var lying := sz.y < minf(sz.x, sz.z) * 0.7
	var b := Basis() if lying else Basis(Vector3.RIGHT, PI * 0.5)
	var h := sz.y if lying else sz.z
	for q in n:
		put("old_tyre", p + Vector3(rng.randf_range(-0.04, 0.04), q * h + (0.0 if lying else sz.z * 0.5 - sz.y * 0.0), rng.randf_range(-0.04, 0.04)), rng.randf() * TAU, 80.0, b)

## Between two buildings: electric box with flyers, rubbish, gas cylinders.
func _building_edge(s: Dictionary) -> void:
	var f: Vector3 = s.front
	var r: Vector3 = s.right
	var w: float = s.w
	var o: Vector3 = (s.fpos as Vector3) + Vector3(0, G, 0)
	var yaw: float = s.yaw
	var roll := rng.randf()
	var p: Vector3 = o + r * (w * 0.5 - 0.7) + f * 0.55
	if not _free(p, 2.0):
		return
	_claim(p)
	if roll < 0.32:
		var nm: String = ["power_box_01", "utility_box_01", "utility_box_02"][rng.randi() % 3]
		put(nm, p, yaw, 110.0)
		var sz := size_of(nm)
		_col(Vector3(maxf(sz.x, 0.3), sz.y, maxf(sz.z, 0.3)), p + Vector3(0, sz.y * 0.5, 0), yaw)
		# paper flyers stuck on the box face (دروس خصوصية / سباك)
		var k := chunk(p, 60)
		var rot := Basis(Vector3.UP, yaw)
		for q in rng.randi_range(2, 4):
			var fp := p + f * (sz.z * 0.5 + 0.012) + r * rng.randf_range(-sz.x * 0.3, sz.x * 0.3) + Vector3(0, rng.randf_range(sz.y * 0.35, sz.y * 0.8), 0)
			var tilt := Basis(f, rng.randf_range(-0.15, 0.15))
			k.style([WHITE, YEL, Color(0.95, 0.6, 0.7), Color(0.6, 0.85, 0.95)][q % 4], 0.9)
			k.box(Vector3(0.22, 0.3, 0.004), fp, tilt * rot)
			k.style(BLACK, 0.9)
			k.text(FLYERS[rng.randi() % FLYERS.size()], font, 0.035, fp + f * 0.004, tilt * rot, 0.002)
			stats.flyers += 1
	elif roll < 0.6:
		for q in rng.randi_range(2, 5):
			put("trashbag", p + r * rng.randf_range(-0.6, 0.4) + f * rng.randf_range(-0.2, 0.4), rng.randf() * TAU, 70.0)
		if rng.randf() < 0.6:
			put("metal_trash_can", p + r * 0.5, rng.randf() * TAU, 80.0)
		if rng.randf() < 0.5:
			_cat(p + r * -0.9 + f * 0.6, rng.randf() * TAU)
	elif roll < 0.75:
		for q in rng.randi_range(1, 3):
			put("propane_tank", p + r * (q * 0.38 - 0.4), rng.randf() * TAU, 60.0)
	elif roll < 0.85:
		_cat(p, rng.randf() * TAU)
	# manhole in the parking lane in front of some buildings
	if rng.randf() < 0.3:
		var mp: Vector3 = (s.fpos as Vector3) + f * (SW + 1.4)
		mp.y = 0.012
		if not C._in_canal(mp) and not C._blocked(mp):
			put("water_manhole_cover", mp, rng.randf() * TAU, 70.0)

## Simple low-poly street cat (sitting), kit geometry.
func _cat(p: Vector3, yaw: float) -> void:
	var k := chunk(p, 50)
	var col: Color = [Color(0.85, 0.55, 0.25), Color(0.15, 0.14, 0.13), Color(0.55, 0.52, 0.48), WHITE][rng.randi() % 4]
	var b := Basis(Vector3.UP, yaw)
	k.style(col, 0.95)
	k.box(Vector3(0.16, 0.2, 0.3), p + b * Vector3(0, 0.12, 0), b * Basis(Vector3.RIGHT, -0.5))
	k.sphere(0.075, p + b * Vector3(0, 0.27, 0.11), 8)
	k.cone(0.03, 0.0, 0.06, p + b * Vector3(0.04, 0.35, 0.11), 4)
	k.cone(0.03, 0.0, 0.06, p + b * Vector3(-0.04, 0.35, 0.11), 4)
	k.box(Vector3(0.03, 0.03, 0.25), p + b * Vector3(0.05, 0.03, -0.2), b * Basis(Vector3.UP, 0.6))
	k.style(Color(0.8, 0.85, 0.2), 0.3)
	k.box(Vector3(0.1, 0.015, 0.01), p + b * Vector3(0, 0.285, 0.18), b)
	stats.cats += 1

## Rooftop: real AC units + horizontal blue / white water tanks.
func _roof(s: Dictionary) -> void:
	var h: float = s.h
	if h < 12.0:
		return
	var sz: Vector3 = s.size
	var pos: Vector3 = s.pos
	var top := pos.y + h * 0.5 + 0.02
	var yaw: float = s.yaw
	for q in rng.randi_range(1, 3):
		var p := Vector3(pos.x + rng.randf_range(-sz.x * 0.35, sz.x * 0.35), top, pos.z + rng.randf_range(-sz.z * 0.35, sz.z * 0.35))
		put("exterior_aircon_unit", p, yaw + [0.0, PI * 0.5, PI][rng.randi() % 3], 220.0)
		stats.roof += 1
	if rng.randf() < 0.55:
		var p := Vector3(pos.x - sz.x * 0.2, top, pos.z + sz.z * 0.2)
		var k := chunk(p, 260)
		var rot := Basis(Vector3.UP, yaw + rng.randf_range(-0.3, 0.3)) * Basis(Vector3.FORWARD, PI * 0.5)
		for q in rng.randi_range(1, 3):
			var tp := p + Basis(Vector3.UP, yaw) * Vector3(0, 0.7, q * 1.3)
			k.style(DSTEEL, 0.6, 0.6)
			k.box(Vector3(1.6, 0.25, 0.9), tp + Vector3(0, -0.57, 0), Basis(Vector3.UP, yaw))
			k.style(BLUE if rng.randf() < 0.6 else WHITE, 0.5)
			k.cyl(0.55, 1.6, tp, 12, true, false, rot)
		stats.roof += 1

## Kiosks (أكشاك) and street carts, spaced along the pavements.
func _kiosks_and_carts(specs: Array) -> void:
	var order := specs.duplicate()
	for i in range(order.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t = order[i]; order[i] = order[j]; order[j] = t
	var n := 0
	for s in order:
		var f: Vector3 = s.front
		var r: Vector3 = s.right
		var p: Vector3 = (s.fpos as Vector3) + r * rng.randf_range(-float(s.w) * 0.25, float(s.w) * 0.25) + f * 2.25 + Vector3(0, G, 0)
		if not _free(p, 2.6):
			continue
		var far := true
		for q in kiosk_pts:
			if q.distance_to(p) < 30.0:
				far = false
				break
		if not far:
			continue
		kiosk_pts.append(p)
		_claim(p)
		kiosk_log.append([("kiosk" if n % 2 == 0 else "cart"), p])
		if n % 2 == 0:
			_kiosk(p, s.yaw)
		else:
			_cart(p, s.yaw + PI * 0.5, ["foul", "koshary", "batata", "tin"][(n / 2) % 4])
		n += 1
		if n >= 34:
			break

func _kiosk(p: Vector3, yaw: float) -> void:
	stats.kiosks += 1
	var k := chunk(p, 140)
	var b := Basis(Vector3.UP, yaw)
	var body: Color = [GREEN, BLUE, Color(0.85, 0.65, 0.15)][rng.randi() % 3]
	k.style(body, 0.55, 0.3)
	k.box(Vector3(1.8, 2.2, 1.3), p + b * Vector3(0, 1.1, -0.1), b, true)
	k.style(DSTEEL, 0.5, 0.6)
	k.box(Vector3(2.4, 0.08, 1.9), p + b * Vector3(0, 2.3, 0.1), b * Basis(Vector3.RIGHT, 0.08))
	# open front shelves full of chips / chocolate / cigarettes
	var goods := [Color(0.95, 0.75, 0.1), RED, Color(0.2, 0.5, 0.9), Color(0.3, 0.7, 0.25), Color(0.55, 0.2, 0.55), WHITE]
	for row in 4:
		k.style(Color(0.85, 0.85, 0.82), 0.5, 0.5)
		k.box(Vector3(1.7, 0.03, 0.35), p + b * Vector3(0, 0.75 + row * 0.35, 0.72), b)
		for c in 8:
			k.style(goods[(row * 3 + c) % goods.size()], 0.6)
			k.box(Vector3(0.18, 0.24, 0.2), p + b * Vector3(-0.72 + c * 0.205, 0.89 + row * 0.35, 0.72), b)
	# hanging chip bags along the roof edge
	for c in 9:
		k.style(goods[c % goods.size()], 0.5)
		k.box(Vector3(0.14, 0.22, 0.03), p + b * Vector3(-0.85 + c * 0.21, 2.05, 0.95), b)
	k.style(WHITE, 0.4, 0.0, 0.7)
	k.box(Vector3(1.7, 0.3, 0.03), p + b * Vector3(0, 2.0, 0.56), b)
	k.style(RED, 0.4, 0.0, 0.5)
	k.text("سجاير - شيبسي - حاجة ساقعة", font, 0.12, p + b * Vector3(0, 2.0, 0.58), b, 0.01)
	# drinks fridge next to the kiosk
	var fp := p + b * Vector3(1.35, 0, 0.1)
	k.style(RED if rng.randf() < 0.5 else Color(0.1, 0.25, 0.75), 0.4, 0.2)
	k.box(Vector3(0.7, 1.75, 0.65), fp + b * Vector3(0, 0.875, 0), b, true)
	k.style(Color(0.75, 0.9, 1.0), 0.1, 0.0, 0.6)
	k.box(Vector3(0.56, 1.3, 0.02), fp + b * Vector3(0, 0.95, 0.33), b)
	for row in 4:
		k.style([RED, Color(0.1, 0.2, 0.7), Color(0.1, 0.6, 0.2), YEL][row], 0.4)
		k.box(Vector3(0.5, 0.18, 0.02), fp + b * Vector3(0, 0.45 + row * 0.3, 0.345), b)
	k.style(WHITE, 0.4, 0.0, 0.6)
	k.text("ساقع", font, 0.12, fp + b * Vector3(0, 1.62, 0.34), b, 0.01)
	_col(Vector3(2.6, 2.2, 1.4), p + b * Vector3(0.35, 1.1, -0.1), yaw)
	put("plastic_monobloc_chair_01", p + b * Vector3(-1.4, 0, 0.6), yaw + 0.8, 60.0)

func _cart(p: Vector3, yaw: float, kind: String) -> void:
	stats.carts += 1
	var k := chunk(p, 120)
	var b := Basis(Vector3.UP, yaw)
	# wooden / steel cart with two bicycle wheels and handles
	k.style(WOOD if kind != "foul" else Color(0.75, 0.77, 0.78), 0.7, 0.0 if kind != "foul" else 0.7)
	k.box(Vector3(1.9, 0.12, 0.95), p + b * Vector3(0, 0.85, 0), b, true)
	k.box(Vector3(1.9, 0.3, 0.04), p + b * Vector3(0, 1.0, 0.46), b)
	k.box(Vector3(1.9, 0.3, 0.04), p + b * Vector3(0, 1.0, -0.46), b)
	k.style(DSTEEL, 0.5, 0.6)
	for s in [-1.0, 1.0]:
		k.cyl(0.36, 0.05, p + b * Vector3(0.2, 0.36, s * 0.52), 14, true, false, b * Basis(Vector3.RIGHT, PI * 0.5))
		k.beam(p + b * Vector3(-0.95, 0.9, s * 0.35), p + b * Vector3(-1.6, 0.8, s * 0.35), 0.04)
	k.box(Vector3(0.05, 0.8, 0.05), p + b * Vector3(0.85, 0.42, 0), b)
	# umbrella
	k.style(DSTEEL, 0.5, 0.6)
	k.box(Vector3(0.04, 1.6, 0.04), p + b * Vector3(0, 1.7, 0), b)
	k.style([RED, BLUE, GREEN][rng.randi() % 3], 0.8)
	k.cone(1.15, 0.05, 0.45, p + b * Vector3(0, 2.55, 0), 8, false)
	match kind:
		"koshary":
			# vitrine: steel frame + glass back/top, open front, bowls on shelves
			k.style(Color(0.72, 0.88, 0.95), 0.15, 0.1, 0.3)
			k.box(Vector3(1.1, 0.72, 0.04), p + b * Vector3(-0.35, 1.3, -0.33), b)
			k.box(Vector3(1.1, 0.04, 0.7), p + b * Vector3(-0.35, 1.66, 0), b)
			k.style(DSTEEL, 0.4, 0.7)
			for ex in [-1.0, 1.0]:
				for ez in [-1.0, 1.0]:
					k.box(Vector3(0.04, 0.76, 0.04), p + b * Vector3(-0.35 + ex * 0.55, 1.3, ez * 0.33), b)
			k.box(Vector3(1.14, 0.04, 0.74), p + b * Vector3(-0.35, 0.94, 0), b)
			for s in 2:
				var sy: float = 1.08 + s * 0.3
				k.style(DSTEEL, 0.4, 0.7)
				k.box(Vector3(1.06, 0.02, 0.62), p + b * Vector3(-0.35, sy, 0), b)
				for q in 4:
					k.style(Color(0.95, 0.93, 0.85), 0.5)
					k.cyl(0.08, 0.07, p + b * Vector3(-0.71 + q * 0.24, sy + 0.05, 0.12 * (1.0 if q % 2 == 0 else -1.0)), 8)
			# big steel pots with lids
			for q in 2:
				k.style(Color(0.6, 0.62, 0.65), 0.3, 0.9)
				k.cyl(0.2, 0.36, p + b * Vector3(0.55, 1.09, -0.18 + q * 0.38), 12)
				k.style(Color(0.88, 0.88, 0.9), 0.3, 0.9)
				k.cyl(0.21, 0.03, p + b * Vector3(0.55, 1.28, -0.18 + q * 0.38), 12)
			_cart_sign(k, p, b, "كشري مصري", Color(0.95, 0.2, 0.15))
		"foul":
			put("brass_pot_01", p + b * Vector3(0.45, 0.91, 0), rng.randf() * TAU, 70.0)
			k.style(Color(0.9, 0.8, 0.55), 0.8)
			for q in 6:
				k.box(Vector3(0.18, 0.04, 0.18), p + b * Vector3(-0.6 + (q % 3) * 0.22, 0.93 + (q / 3) * 0.045, (q / 3) * 0.2 - 0.1), b)
			_cart_sign(k, p, b, "فول وطعمية", YEL)
		"batata":
			k.style(Color(0.08, 0.08, 0.08), 0.5, 0.6)
			k.cyl(0.32, 0.9, p + b * Vector3(0.1, 1.25, 0), 12, true, false, b * Basis(Vector3.FORWARD, PI * 0.5))
			k.cyl(0.06, 0.9, p + b * Vector3(0.45, 1.75, 0.2), 8)
			k.style(Color(1.0, 0.45, 0.1), 0.6, 0.0, 0.8)
			k.box(Vector3(0.3, 0.12, 0.02), p + b * Vector3(-0.2, 1.1, 0.33), b)
			k.style(Color(0.45, 0.22, 0.12), 0.9)
			for q in 7:
				k.box(Vector3(0.22, 0.07, 0.08), p + b * Vector3(-0.75 + (q % 4) * 0.1, 0.95, -0.2 + q * 0.06), b * Basis(Vector3.UP, q * 0.7))
			_cart_sign(k, p, b, "بطاطا سخنة", WHITE)
		_:
			for q in 40:
				k.style(Color(0.95, 0.55, 0.12) if q % 3 else Color(0.5, 0.65, 0.2), 0.7)
				var a := q * 2.4
				var rr := 0.06 + 0.012 * (q % 7)
				k.sphere(0.07, p + b * Vector3(cos(a) * rr * 5.0, 0.98 + (q / 14) * 0.09, sin(a) * rr * 3.5), 6)
			_cart_sign(k, p, b, "تين شوكي", YEL)
	_col(Vector3(2.0, 1.2, 1.0), p + Vector3(0, 0.6, 0), yaw)

func _cart_sign(k: Kit, p: Vector3, b: Basis, t: String, face: Color) -> void:
	k.style(face, 0.5, 0.0, 0.4)
	k.box(Vector3(1.2, 0.28, 0.02), p + b * Vector3(0, 1.3, 0.5), b)
	k.style(RED, 0.5)
	k.text(t, font, 0.16, p + b * Vector3(0, 1.3, 0.515), b, 0.01)

## Sagging cables strung across streets between facing facades.
func _wires(specs: Array) -> void:
	var n := 0
	for i in specs.size():
		var a: Dictionary = specs[i]
		if rng.randf() > 0.55:
			continue
		var fa: Vector3 = a.front
		for j in specs.size():
			if i == j:
				continue
			var bs: Dictionary = specs[j]
			var fb: Vector3 = bs.front
			if fa.dot(fb) > -0.95:
				continue
			var d: Vector3 = (bs.fpos as Vector3) - (a.fpos as Vector3)
			var across := d.dot(fa)
			var side := absf(d.dot(a.right))
			if across < 18.0 or across > 26.0 or side > 5.0:
				continue
			if minf(float(a.h), float(bs.h)) < 9.0:
				continue
			for q in rng.randi_range(1, 3):
				var off: Vector3 = (a.right as Vector3) * rng.randf_range(-3.0, 3.0)
				var pa: Vector3 = (a.fpos as Vector3) + off + Vector3(0, rng.randf_range(6.5, 9.0), 0)
				var pb: Vector3 = (bs.fpos as Vector3) + off + (a.right as Vector3) * rng.randf_range(-1.5, 1.5) + Vector3(0, rng.randf_range(6.5, 9.0), 0)
				_cable(pa, pb, rng.randf_range(0.6, 1.4))
			n += 1
			break
	stats.wires = n

func _cable(a: Vector3, b: Vector3, sag: float) -> void:
	var k := chunk((a + b) * 0.5, 160)
	k.style(Color(0.04, 0.04, 0.04), 0.6)
	var seg := 8
	var prev := a
	for i in range(1, seg + 1):
		var t := float(i) / seg
		var p := a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
		k.beam(prev, p, 0.025)
		prev = p

# ================================================= terminal + church =====
## Replaces the park of block (1,3): north half microbus terminal (موقف),
## south half a Coptic church. `r` is the inner rect (pavement removed).
func terminal_block(r: Rect2) -> void:
	var c := r.get_center()
	var zmid := r.position.y + r.size.y * 0.52
	var tr := Rect2(r.position.x, r.position.y, r.size.x, zmid - r.position.y)
	var cr := Rect2(r.position.x, zmid, r.size.x, r.end.y - zmid)
	_terminal(tr)
	# v48: the kit church is disabled, a real church model takes the same yard
	if C.get("v48") != null:
		C.v48.church_block(cr)
	else:
		_church(cr)

func _terminal(r: Rect2) -> void:
	var c := r.get_center()
	var k := Kit.new()
	# asphalt yard (PBR cracked asphalt) on top of the pavement slab
	tbox(tex_mat("asphalt_02", 0.25, Color(0.85, 0.85, 0.85)), Vector3(r.size.x, 0.04, r.size.y), Vector3(c.x, G + 0.02, c.y), Basis(), false, 0.0, "V47TerminalYard")
	# entry ramps over the kerb on the north (avenue) side
	for x in [r.position.x + 8.0, r.end.x - 8.0]:
		var z0 := r.position.y - SW
		var rh := G + 0.04
		var ang := atan2(rh, 1.6)
		k.style(Color(0.3, 0.3, 0.31), 0.9)
		k.box(Vector3(7.0, 0.06, 1.65), Vector3(x, rh * 0.5 - 0.03, z0 - 0.8), Basis(Vector3.RIGHT, -ang), true)
		k.style(Color(0.95, 0.85, 0.1), 0.8)
		k.box(Vector3(0.25, 0.062, 1.66), Vector3(x - 3.4, rh * 0.5 - 0.028, z0 - 0.8), Basis(Vector3.RIGHT, -ang))
		k.box(Vector3(0.25, 0.062, 1.66), Vector3(x + 3.4, rh * 0.5 - 0.028, z0 - 0.8), Basis(Vector3.RIGHT, -ang))
		k.style(Color(0.3, 0.3, 0.31), 0.9)
		k.box(Vector3(7.0, 0.04, SW), Vector3(x, G + 0.02, z0 + SW * 0.5), Basis(), true)
	C.ramp_zones.append(Rect2(r.position.x + 3.0, r.position.y - SW - 1.0, 11.0, SW + 2.0))
	C.ramp_zones.append(Rect2(r.end.x - 14.0, r.position.y - SW - 1.0, 11.0, SW + 2.0))
	# three long platforms with bent tin canopies + route boards
	var tin := tex_mat("rusty_corrugated_iron", 0.3)
	var tin2 := tex_mat("corrugated_iron_02", 0.3, Color(0.8, 0.85, 0.9))
	var plat_len := r.size.x - 22.0
	for i in 3:
		var pz := r.position.y + 9.0 + i * 9.0
		var px := c.x
		k.style(CONC, 0.9)
		k.box(Vector3(plat_len, 0.22, 1.6), Vector3(px, G + 0.11, pz), Basis(), true)
		k.style(Color(0.95, 0.85, 0.1), 0.8)
		k.box(Vector3(plat_len, 0.05, 0.12), Vector3(px, G + 0.245, pz + 0.74), Basis())
		k.style(Color(0.35, 0.35, 0.35), 0.6, 0.5)
		var posts := int(plat_len / 5.0)
		for q in posts + 1:
			var x := px - plat_len * 0.5 + q * plat_len / posts
			var hgt := 3.3 + 0.18 * sin(q * 1.7 + i)
			k.box(Vector3(0.12, hgt, 0.12), Vector3(x, G + hgt * 0.5, pz), Basis(), true)
		# canopy sheets: each panel a bit crooked (صاج معوج)
		var panels := int(plat_len / 4.0)
		for q in panels:
			var x := px - plat_len * 0.5 + (q + 0.5) * plat_len / panels
			var rot := Basis(Vector3.RIGHT, 0.09 + rng.randf_range(-0.05, 0.05)) * Basis(Vector3.FORWARD, rng.randf_range(-0.04, 0.04))
			tbox(tin if rng.randf() < 0.7 else tin2, Vector3(plat_len / panels + 0.05, 0.03, 4.2), Vector3(x, G + 3.4 + rng.randf_range(-0.05, 0.08), pz), rot, false, 220.0, "V47Canopy")
		# route boards (لوحات خطوط السير) hanging under the canopy
		for q in 2:
			var rt: Array = ROUTES[(i * 2 + q) % ROUTES.size()]
			var bp := Vector3(px + (q - 0.5) * plat_len * 0.5, G + 2.75, pz + 0.9)
			C.v18.light_box(k, bp, Basis(), 2.6, 0.7, YEL, BLACK, rt[0] + " ← " + rt[1], "", 0.08, 0.5)
			k.style(DSTEEL, 0.4, 0.7)
			for s in [-1.0, 1.0]:
				k.box(Vector3(0.03, 0.5, 0.03), bp + Vector3(s * 1.1, 0.6, -0.1), Basis())
		# waiting benches
		for q in 3:
			put("metal_stool_01", Vector3(px - plat_len * 0.3 + q * plat_len * 0.3, G + 0.22, pz - 0.4), rng.randf() * TAU, 70.0)
		# parked microbus at the platform
		if i < 3:
			C._parked_car("hiace", Vector3(px - plat_len * 0.25 + i * 6.0, 0.0 + G + 0.04, pz + 3.0), PI * 0.5)
	# tea & sandwich kiosk with chairs (كشك شاي وسندوتشات)
	var kp := Vector3(r.end.x - 6.0, G + 0.04, r.end.y - 4.0)
	k.style(Color(0.15, 0.45, 0.25), 0.6, 0.3)
	k.box(Vector3(3.2, 2.4, 2.2), kp + Vector3(0, 1.2, 0), Basis(), true)
	k.style(Color(0.6, 0.62, 0.6), 0.4, 0.7)
	k.box(Vector3(3.0, 0.08, 0.6), kp + Vector3(0, 1.05, -1.3), Basis())
	tbox(tin, Vector3(4.4, 0.03, 3.6), kp + Vector3(0, 2.6, -0.5), Basis(Vector3.RIGHT, -0.12), false, 160.0, "V47Canopy")
	C.v18.light_box(k, kp + Vector3(0, 2.05, -1.12), Basis(Vector3.UP, PI), 2.6, 0.55, WHITE, RED, "شاي - قهوة - سندوتشات", "", 0.06, 0.6)
	for q in 6:
		var cp := kp + Vector3(-2.5 + (q % 3) * 1.4, 0, -3.0 - (q / 3) * 1.3)
		put("plastic_monobloc_chair_01", cp, rng.randf() * TAU, 70.0)
	put("round_wooden_table_01", kp + Vector3(-1.1, 0, -3.6), 0.0, 70.0)
	# jersey barriers on the west and east edges (real model)
	var jb := "concrete_road_barrier_02"
	var jl := maxf(size_of(jb).x, size_of(jb).z)
	var along_x := size_of(jb).x >= size_of(jb).z
	for side in [r.position.x + 0.8, r.end.x - 0.8]:
		var n := int((r.size.y - 4.0) / jl)
		for q in n:
			var p := Vector3(side, G + 0.04, r.position.y + 2.0 + (q + 0.5) * jl)
			put(jb, p, PI * 0.5 if along_x else 0.0, 160.0)
		var sz := size_of(jb)
		_col(Vector3(minf(sz.x, sz.z), sz.y, n * jl), Vector3(side, G + sz.y * 0.5, r.position.y + 2.0 + n * jl * 0.5))
	# police checkpoint (كمين) at the west exit: booth, barriers, cones
	var cp0 := Vector3(r.position.x + 2.6, G + 0.04, r.position.y + 3.0)
	k.style(WHITE, 0.5)
	k.box(Vector3(1.6, 2.4, 1.6), cp0 + Vector3(0, 1.2, 0), Basis(), true)
	k.style(BLUE, 0.5)
	k.box(Vector3(1.62, 0.35, 1.62), cp0 + Vector3(0, 2.0, 0), Basis())
	k.style(Color(0.15, 0.2, 0.25), 0.1)
	k.box(Vector3(1.0, 0.7, 1.64), cp0 + Vector3(0, 1.4, 0), Basis())
	k.style(WHITE, 0.4, 0.0, 0.5)
	k.text("شرطة المرور", font, 0.2, cp0 + Vector3(0, 2.0, 0.82), Basis(), 0.01)
	k.style(Color(0.95, 0.1, 0.1), 0.3, 0.0, 2.0, 1.0)
	k.box(Vector3(0.3, 0.12, 0.3), cp0 + Vector3(0, 2.46, 0), Basis())
	for q in [0, 2]:
		_barrier(k, cp0 + Vector3(3.4 + q * 2.4, 0, 1.6))
	for q in 8:
		_traffic_cone(k, cp0 + Vector3(2.0 + q * 1.3, 0, 3.2 + (q % 2) * 0.4))
	put("security_camera_01", cp0 + Vector3(0.6, 2.4, 0.6), PI, 60.0)
	# big entrance board
	var gp := Vector3(c.x, G, r.position.y + 1.0)
	k.style(DSTEEL, 0.5, 0.7)
	for s in [-1.0, 1.0]:
		k.box(Vector3(0.25, 5.4, 0.25), gp + Vector3(s * 4.6, 2.7, 0), Basis(), true)
	C.v18.light_box(k, gp + Vector3(0, 5.0, 0), Basis(Vector3.UP, PI), 9.4, 1.4, GREEN, WHITE, "موقف الميكروباص", "رمسيس • التحرير • الهرم • الدائري", 0.25, 0.7)
	k.instance(C, C._col, "V47Terminal", 0.0, true)
	C._bld_rects.append(Rect2(kp.x - 1.6, kp.z - 1.1, 3.2, 2.2))
	C.flat_rects.append(r)
	C.details.place("موقف الميكروباص", "Microbus Terminal", Vector3(c.x, 0, c.y), "transit")
	C.details.place("كمين مرور", "Police Checkpoint", cp0, "police")
	stats["terminal"] = 1

func _barrier(k: Kit, p: Vector3) -> void:
	k.style(YEL, 0.6, 0.4)
	for s in [-0.9, 0.9]:
		k.box(Vector3(0.06, 1.0, 0.5), p + Vector3(s, 0.5, 0), Basis())
	for row in 2:
		k.style(YEL, 0.6, 0.4)
		k.box(Vector3(1.9, 0.18, 0.05), p + Vector3(0, 0.55 + row * 0.3, 0), Basis(), row == 0)
		k.style(BLACK, 0.6)
		for q in 4:
			k.box(Vector3(0.22, 0.185, 0.055), p + Vector3(-0.7 + q * 0.47, 0.55 + row * 0.3, 0), Basis(Vector3.FORWARD, 0.5))

func _traffic_cone(k: Kit, p: Vector3) -> void:
	k.style(BLACK, 0.8)
	k.box(Vector3(0.42, 0.04, 0.42), p + Vector3(0, 0.02, 0), Basis())
	k.style(ORANGE, 0.5, 0.0, 0.15)
	k.cone(0.18, 0.03, 0.72, p + Vector3(0, 0.04, 0), 10)
	k.style(WHITE, 0.3, 0.0, 0.3)
	k.cone(0.125, 0.095, 0.1, p + Vector3(0, 0.34, 0), 10, false)

func _church(r: Rect2) -> void:
	var c := r.get_center()
	var k := Kit.new()
	var o := Vector3(c.x, G, c.y + 1.0)
	k.frame(o, PI)          # facade (+z local) faces north, toward the terminal
	var plaster := CREAM
	var trim := Color(0.62, 0.5, 0.36)
	# nave
	k.style(plaster, 0.85)
	k.box(Vector3(14.0, 11.0, 22.0), Vector3(0, 5.5, -2.0), Basis(), true)
	k.style(trim, 0.8)
	k.box(Vector3(14.4, 0.5, 22.4), Vector3(0, 11.2, -2.0), Basis())
	# main dome on a drum + small domes
	k.style(plaster, 0.85)
	k.cyl(3.6, 2.2, Vector3(0, 12.4, -3.0), 20, true, true)
	k.style(Color(0.92, 0.92, 0.9), 0.5)
	k.dome(3.7, Vector3(0, 13.5, -3.0), 20, 8)
	_cross(k, Vector3(0, 17.4, -3.0), 1.4)
	for s in [-1.0, 1.0]:
		k.style(plaster, 0.85)
		k.cyl(1.4, 1.0, Vector3(s * 4.0, 11.9, -9.5), 14)
		k.style(Color(0.92, 0.92, 0.9), 0.5)
		k.dome(1.45, Vector3(s * 4.0, 12.4, -9.5), 14, 6)
		_cross(k, Vector3(s * 4.0, 14.1, -9.5), 0.7)
	# twin bell towers on the facade corners
	for s in [-1.0, 1.0]:
		var tx: float = s * 8.2
		k.style(plaster, 0.85)
		k.box(Vector3(4.0, 20.0, 4.0), Vector3(tx, 10.0, 8.0), Basis(), true)
		k.style(trim, 0.8)
		for lv in [7.0, 14.0, 20.0]:
			k.box(Vector3(4.4, 0.35, 4.4), Vector3(tx, lv, 8.0), Basis())
		# belfry arches (dark openings on 4 faces)
		k.style(Color(0.1, 0.09, 0.08), 0.9)
		for f in 4:
			var rb := Basis(Vector3.UP, f * PI * 0.5)
			k.extrude(Kit.arch_poly(1.6, 3.0, 0.0), 0.05, Vector3(tx, 16.0, 8.0) + rb * Vector3(0, 0, 2.01), rb)
		k.style(BRASS(), 0.3, 0.9)
		k.cyl(0.5, 0.7, Vector3(tx, 16.8, 8.0), 10)
		k.style(plaster, 0.85)
		k.box(Vector3(3.2, 1.6, 3.2), Vector3(tx, 21.0, 8.0), Basis())
		k.style(Color(0.92, 0.92, 0.9), 0.5)
		k.dome(1.7, Vector3(tx, 21.8, 8.0), 14, 6, 0.25, 1.3)
		_cross(k, Vector3(tx, 24.6, 8.0), 1.0)
	# facade block between the towers with an arched doorway + rose window
	k.style(plaster, 0.85)
	k.box(Vector3(12.4, 13.0, 1.4), Vector3(0, 6.5, 9.3), Basis(), true)
	k.style(Color(0.35, 0.2, 0.1), 0.7)
	k.extrude(Kit.arch_poly(3.2, 4.6, 0.0), 0.1, Vector3(0, 0.0, 10.02), Basis())
	k.style(trim, 0.8)
	k.extrude(Kit.arch_poly(4.0, 5.2, 0.0), 0.05, Vector3(0, 0.0, 10.0), Basis())
	k.style(Color(0.2, 0.35, 0.65), 0.2, 0.0, 0.35)
	k.extrude(Kit.circle_poly(1.3, 20), 0.06, Vector3(0, 8.6, 10.03), Basis())
	k.style(trim, 0.8)
	_cross(k, Vector3(0, 13.9, 9.3), 1.2)
	# side windows (tall arched, stained)
	for s in [-1.0, 1.0]:
		for q in 4:
			var rb := Basis(Vector3.UP, s * PI * 0.5)
			k.style(Color(0.25, 0.35, 0.6), 0.2, 0.0, 0.25)
			k.extrude(Kit.arch_poly(1.1, 3.4, 0.0), 0.05, Vector3(s * 7.02, 3.5, -10.0 + q * 4.6), rb)
	k.style(WHITE, 0.6)
	k.text("كنيسة السيدة العذراء", font, 0.7, Vector3(0, 11.9, 10.05), Basis(), 0.04)
	# fence + gate around the church yard
	var hx := r.size.x * 0.5 - 1.0
	var hz := r.size.y * 0.5 - 1.0
	k.style(Color(0.1, 0.1, 0.1), 0.5, 0.7)
	for q in int(hx * 2.0 / 0.5):
		var x := -hx + q * 0.5
		if absf(x) < 3.0:
			continue
		k.box(Vector3(0.04, 2.0, 0.04), Vector3(x, 1.0, hz - 1.0), Basis())
	k.box(Vector3(hx * 2.0, 0.08, 0.06), Vector3(0, 1.95, hz - 1.0), Basis())
	k.box(Vector3(hx * 2.0, 0.08, 0.06), Vector3(0, 0.4, hz - 1.0), Basis())
	k.style(CONC, 0.9)
	k.box(Vector3(hx * 2.0, 0.5, 0.3), Vector3(0, 0.25, hz - 1.0), Basis(), true)
	for s in [-1.0, 1.0]:
		k.style(CONC, 0.9)
		k.box(Vector3(0.6, 3.2, 0.6), Vector3(s * 3.2, 1.6, hz - 1.0), Basis(), true)
		_cross(k, Vector3(s * 3.2, 3.6, hz - 1.0), 0.5)
	k.instance(C, C._col, "V47Church", 0.0, true)
	for s in [-1.0, 1.0]:
		for q in 3:
			C._tree(o + Vector3(s * (hx - 2.5), 0, -8.0 + q * 7.0), q == 1, 1.0)
	var fp := Rect2(c.x - 10.2, o.z - 10.7, 20.4, 23.7)
	C._bld_rects.append(fp)
	C.details.place("كنيسة السيدة العذراء", "St. Mary Church", Vector3(c.x, 0, c.y), "church")
	stats["church"] = 1

static func BRASS() -> Color:
	return Color(0.85, 0.62, 0.28)

func _cross(k: Kit, p: Vector3, h: float) -> void:
	k.style(Color(0.85, 0.7, 0.3), 0.3, 0.9)
	k.box(Vector3(h * 0.12, h, h * 0.12), p + Vector3(0, h * 0.5, 0), Basis())
	k.box(Vector3(h * 0.6, h * 0.12, h * 0.12), p + Vector3(0, h * 0.65, 0), Basis())

# ============================================================ flush ======
func flush() -> void:
	for key in inst.keys():
		var parts := String(key).split("|")
		var name := parts[0]
		var vis := float(parts[1])
		var mesh: ArrayMesh = meshes[name]
		var cs := clampf(vis * 0.5, 30.0, 200.0)
		var cells := {}
		for t in inst[key]:
			var xf: Transform3D = t
			var ck := Vector2i(int(floor(xf.origin.x / cs)), int(floor(xf.origin.z / cs)))
			if not cells.has(ck):
				cells[ck] = []
			cells[ck].append(xf)
		for ck in cells.keys():
			var list: Array = cells[ck]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh
			mm.instance_count = list.size()
			for i in list.size():
				mm.set_instance_transform(i, list[i])
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "V47_%s_%d_%d" % [name, ck.x, ck.y]
			mmi.multimesh = mm
			mmi.visibility_range_end = vis
			mmi.visibility_range_end_margin = 10.0
			if vis <= 130.0:
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			C.add_child(mmi)
	inst.clear()
	for ck in chunks.keys():
		var k: Kit = chunks[ck]
		k.T = Transform3D.IDENTITY
		k.instance(C, C._col, "V47Detail_%d_%d_%d" % [ck.x, ck.y, ck.z], float(ck.z), ck.z > 130)
	chunks.clear()
	print("V47 stats ", stats)
	for e in kiosk_log:
		if e.size() == 3 or kiosk_log.find(e) < 4:
			print("V47 ", e[0], " at ", e[1], " front ", e[2] if e.size() == 3 else Vector3.ZERO)
