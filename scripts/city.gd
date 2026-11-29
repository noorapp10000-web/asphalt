extends Node3D
## ARKAB open city — fully procedural, real-scale downtown.
##
## Layout: a 6x6 block grid (90 m pitch) of avenues (4 lanes) and streets
## (2 lanes + parking), cut east-west by a canal crossed by seven bridges.
## Every road has asphalt with grain/cracks/patches, lane markings, stop lines,
## zebra crossings and signalised intersections. Sidewalks are raised paving
## with Egyptian striped curbs, trees, lamps, benches, bins, bus stops and
## signs. Blocks carry facade-shaded buildings with ground-floor shops. The
## ARKAB fuel station + garage sits on the downtown block next to Tahrir
## Square; the parking-challenge lot is across the square.
##
## Public API (used by main.gd / map / GPS) is kept from the previous city.

const WorldData := preload("res://scripts/world_data.gd")
const ShopsScript := preload("res://scripts/shops.gd")
const V20Facades := preload("res://scripts/facades_v20.gd")
const DetailsScript := preload("res://scripts/city_details.gd")
const LandmarksScript := preload("res://scripts/landmarks.gd")
const KitScript := preload("res://scripts/city_kit.gd")
const PhysSign := preload("res://scripts/phys_sign.gd")
const V18Script := preload("res://scripts/landmarks_v18.gd")
const V47Script := preload("res://scripts/egypt_v47.gd")   # v47 Egyptian street-life pass
const EgyptV48 := preload("res://scripts/egypt_v48.gd")    # v48 Sayeda Zeinab district (north)
const BAKED_PATH := "res://assets/city/city_baked.scn"
## Batches that must stay real MultiMeshes (street furniture repeated city-wide)
const MM_FORCE := ["lamp_", "trunk", "canopy", "palm_", "bin_", "hydrant_"]
const NB := 6                    # blocks per axis
const PITCH := 90.0              # road centreline spacing
const SW := 4.5                  # sidewalk width
const CURB_H := 0.15
const CANAL_ROW := 4             # block row replaced by the canal
const CANAL_Z := 135.0
const CANAL_HALF := 15.0
const BLOCK := 44.0              # parking-challenge lot size
const SHOWROOM := Vector3(0, 0, 4000)
const LOT_C := Vector3(46.0, 0.02, 46.0)
const GAS_BLOCK := Vector2i(2, 2)
const LOT_BLOCK := Vector2i(3, 3)
const PARK_BLOCKS := [Vector2i(1, 3), Vector2i(4, 0)]
const FLYOVER_BLOCK := Vector2i(4, 0)   # v18: elevated flyover + ramps across this park block
const SPAWN_POS := Vector3(-5.3, 0.6, -60.0)
const LIGHT_CYCLE := 30.0
## v52: neighbouring junctions are 6 s apart (was 15 s = exactly opposite, so
## traffic hit a red at every junction). 6 s is a green wave at city speed.
const SIGNAL_OFFSET := 6.0
const STREET_NAMES := ["التحرير", "طلعت حرب", "قصر النيل", "عبد الخالق ثروت", "محمد فريد", "رمسيس", "الجمهورية"]
const STREET_NAMES_EN := ["Tahrir", "Talaat Harb", "Qasr El Nil", "Abdel Khalek Sarwat", "Mohamed Farid", "Ramses", "El Gomhoreya"]
const SHOPS := ["صيدلية الشفاء", "مخبز البلد", "سوبر ماركت", "بنك مصر", "عصير قصب", "مكتبة الشروق", "حلواني العبد", "موبايلات", "ملابس", "أحذية", "بيتزا", "فول وطعمية", "صرافة", "ساعات", "عطور", "إلكترونيات", "نظارات", "مطعم", "PHARMACY", "BAKERY", "BANK", "CAFE", "MARKET", "FASHION"]

var lot_center := LOT_C
var menu_focus := Vector3(0, 10, 0)
var bays: Array[Transform3D] = []
var traffic_paths: Array[PackedVector3Array] = []
## v52: per path point the lateral offset (from the path line) of lane 0 (inner)
## and lane 1 (outer). Streets have a single moving lane (x == y).
var traffic_lanes: Array[PackedVector2Array] = []
var lamp_lights: Array[OmniLight3D] = []
var lamp_mat: StandardMaterial3D
var fuel_area: Area3D
var garage_area: Area3D
var lot_area: Area3D
var fuel_areas: Array[Area3D] = []
var garage_areas: Array[Area3D] = []
var spawn_xform := Transform3D.IDENTITY
var mats := {}
var road_grid: AStarGrid2D
var map_texture: ImageTexture
var lines: Array[float] = []
var road_rects: Array[Rect2] = []
var flat_rects: Array[Rect2] = []

var _rng := RandomNumberGenerator.new()
var _mission_props: Array[Node] = []
var _lot_floor: MeshInstance3D
var _col: StaticBody3D
var _col_bump: StaticBody3D
var _noise_a: NoiseTexture2D
var _noise_b: NoiseTexture2D
var _noise_n: NoiseTexture2D
var _cloud: NoiseTexture2D
var _xf := {}                       # multimesh batches: key -> Array[Transform3D]
var _bld_rects: Array[Rect2] = []   # building footprints (map)
var _park_rects: Array[Rect2] = []
var _sig_mats := {}                 # "g<p><axis><c>" -> material
var _signal_time := 0.0
var _font: Font
var _main_ref: Node
var _bld_specs: Array = []          # building rows, consumed by shops.gd
var shops: RefCounted               # ground-floor shops (scripts/shops.gd)
var details: RefCounted             # v14 detail pass (scripts/city_details.gd)
var landmarks: RefCounted           # v17 kit landmarks + street kit (scripts/landmarks.gd)
var places: Array = []              # every named place (map + GPS list)
var v18: RefCounted                 # v18 kit assets (scripts/landmarks_v18.gd), build-time only
var v47: RefCounted                 # v47 street life + terminal + church (scripts/egypt_v47.gd), build-time only
var v48: RefCounted                 # v48 Sayeda Zeinab district (scripts/egypt_v48.gd), build-time only
var _signs: Array = []              # pending PhysSign jobs (build-time only)
var ramp_zones: Array[Rect2] = []   # v18: kept clear of street props (flyover mouths)
var _bld_num := 0

func _ready() -> void:
	if has_meta("bake_state"):
		_restore_baked()
		return
	_rng.seed = 20261016
	_font = load("res://assets/fonts/Cairo.ttf")
	for i in NB + 1:
		lines.append((i - NB * 0.5) * PITCH)
	_make_materials()
	_col = StaticBody3D.new()
	_col.name = "Colliders"
	add_child(_col)
	_col_bump = StaticBody3D.new()
	_col_bump.name = "BumpColliders"
	_col_bump.set_meta("bump", true)   # car.gd reads this for the jolt
	add_child(_col_bump)
	details = DetailsScript.new()
	details.setup(self)
	landmarks = LandmarksScript.new()
	landmarks.setup(self)
	v18 = V18Script.new()
	v18.setup(self)
	v47 = V47Script.new()
	v47.setup(self)
	if EgyptV48.ENABLED:
		v48 = EgyptV48.new()
		v48.setup(self)
	mats.kit = KitScript.material()
	_build_ground()
	_build_canal()
	_build_roads()
	_build_blocks()
	shops = ShopsScript.new()
	shops.build(self, _bld_specs)
	V20Facades.mark(_bld_specs)
	details.facades(_bld_specs)
	v18.building_details(_bld_specs, _rng)
	V20Facades.new().build(self, _bld_specs)
	_build_signals()
	_build_road_signs()
	_build_speed_bumps()
	details.street_extras()
	v47.street(_bld_specs)
	landmarks.street_kit()
	landmarks.flush_chunks()
	_build_gas_station()
	_build_lot(LOT_C)
	_build_parked_cars()
	_build_pois()
	_build_skyline()
	_build_perimeter()
	if v48:
		v48.build()
	_build_showroom()
	_build_traffic_paths()
	_build_v18_signs()
	v18.flush()
	v47.flush()
	if v48:
		v48.flush()
	_build_phys_signs()
	_flush_batches()
	_build_road_grid()
	_merge_static_meshes()
	places = details.places
	_build_map_texture()
	spawn_xform = Transform3D(Basis(), SPAWN_POS)

# ------------------------------------------------------------ geometry ----
func hw(i: int) -> float:
	return 8.0 if i == 0 or i == 3 or i == NB else 6.0

func is_avenue(i: int) -> bool:
	return i == 0 or i == 3 or i == NB

## Curb-line rectangle of block (bx, bz) in x/z.
func block_rect(bx: int, bz: int) -> Rect2:
	var x0 := lines[bx] + hw(bx)
	var x1 := lines[bx + 1] - hw(bx + 1)
	var z0 := lines[bz] + hw(bz)
	var z1 := lines[bz + 1] - hw(bz + 1)
	return Rect2(x0, z0, x1 - x0, z1 - z0)

# ------------------------------------------------------------ materials ---
func _noise_tex(freq: float, octaves: int, size: int, normal := false, seed := 1) -> NoiseTexture2D:
	var nt := NoiseTexture2D.new()
	nt.width = size
	nt.height = size
	nt.seamless = true
	nt.generate_mipmaps = true
	var fn := FastNoiseLite.new()
	fn.seed = seed
	fn.frequency = freq
	fn.fractal_octaves = octaves
	nt.noise = fn
	if normal:
		nt.as_normal_map = true
		nt.bump_strength = 6.0
	return nt

func _shader_mat(path: String, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path)
	m.set_shader_parameter("noise_a", _noise_a)
	m.set_shader_parameter("noise_b", _noise_b)
	m.set_shader_parameter("noise_n", _noise_n)
	for k in params.keys():
		m.set_shader_parameter(k, params[k])
	return m

func _make_materials() -> void:
	_noise_a = _noise_tex(0.06, 4, 512, false, 3)
	_noise_b = _noise_tex(0.012, 5, 512, false, 11)
	_noise_n = _noise_tex(0.05, 4, 512, true, 5)
	_cloud = _noise_tex(0.008, 6, 512, false, 21)
	mats.asphalt = _shader_mat("res://shaders/asphalt.gdshader")
	mats.asphalt_lot = _shader_mat("res://shaders/asphalt.gdshader", {"tint": Color(0.19, 0.19, 0.2)})
	mats.paving = _shader_mat("res://shaders/paving.gdshader")
	mats.paving_grey = _shader_mat("res://shaders/paving.gdshader", {"col_a": Color(0.6, 0.6, 0.6), "col_b": Color(0.5, 0.5, 0.52), "tile": 0.8, "pattern": 0.0})
	mats.plaza = _shader_mat("res://shaders/paving.gdshader", {"col_a": Color(0.78, 0.72, 0.6), "col_b": Color(0.5, 0.45, 0.4), "tile": 1.2})
	mats.curb = _shader_mat("res://shaders/stripes.gdshader")
	mats.bump = _shader_mat("res://shaders/stripes.gdshader", {"col_a": Color(0.95, 0.75, 0.05), "col_b": Color(0.06, 0.06, 0.06), "period": 1.2})
	mats.grass = _shader_mat("res://shaders/grass.gdshader")
	mats.building = _shader_mat("res://shaders/building.gdshader")
	mats.foliage = _shader_mat("res://shaders/foliage.gdshader")
	mats.foliage_palm = _shader_mat("res://shaders/foliage.gdshader", {"leaf": Color(0.28, 0.42, 0.14)})
	mats.water = _shader_mat("res://shaders/water.gdshader")
	mats.concrete = _mat(Color(0.62, 0.61, 0.58), 0.9)
	mats.stone = _mat(Color(0.55, 0.5, 0.42), 0.95)
	mats.paint = _mat(Color(0.93, 0.93, 0.9), 0.65)
	mats.yellow = _mat(Color(0.95, 0.72, 0.1), 0.65)
	mats.metal = _mat(Color(0.28, 0.3, 0.32), 0.45, 0.7)
	mats.dark_metal = _mat(Color(0.08, 0.09, 0.1), 0.5, 0.6)
	mats.green_metal = _mat(Color(0.1, 0.3, 0.2), 0.5, 0.4)
	mats.trunk = _mat(Color(0.3, 0.22, 0.15), 0.95)
	mats.soil = _mat(Color(0.18, 0.13, 0.09), 1.0)
	mats.wood = _mat(Color(0.45, 0.3, 0.18), 0.8)
	mats.glass = _mat(Color(0.2, 0.3, 0.35, 0.45), 0.05, 0.3)
	mats.glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mats.white = _mat(Color(0.95, 0.95, 0.95), 0.5)
	mats.red = _mat(Color(0.8, 0.08, 0.06), 0.5)
	mats.blue = _mat(Color(0.05, 0.25, 0.65), 0.5)
	mats.canopy = _mat(Color(0.96, 0.96, 0.96), 0.4, 0.2)
	mats.brand = _mat(Color(0.95, 0.68, 0.12), 0.4)
	mats.brand.emission_enabled = true
	mats.brand.emission = Color(1, 0.7, 0.2)
	mats.brand.emission_energy_multiplier = 0.3
	mats.manhole = _mat(Color(0.12, 0.12, 0.12), 0.6, 0.8)
	mats.skyline = _shader_mat("res://shaders/building.gdshader")
	lamp_mat = _mat(Color(1, 0.95, 0.85), 0.4)
	lamp_mat.emission_enabled = true
	lamp_mat.emission = Color(1, 0.82, 0.55)
	lamp_mat.emission_energy_multiplier = 0.0
	for p in 2:
		for ax in ["x", "z"]:
			for c in ["r", "y", "g"]:
				var base := Color(1, 0.12, 0.08)
				if c == "y": base = Color(1, 0.7, 0.05)
				elif c == "g": base = Color(0.1, 1, 0.45)
				var m := _mat(base * 0.25, 0.3)
				m.emission_enabled = true
				m.emission = base
				m.emission_energy_multiplier = 0.0
				_sig_mats["%d%s%s" % [p, ax, c]] = m
	mats.wet = mats.asphalt

func cloud_texture() -> Texture2D:
	return _cloud

func _mat(c: Color, rough := 0.8, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m

func set_wet(wet: bool) -> void:
	var w := 1.0 if wet else 0.0
	for k in ["asphalt", "asphalt_lot", "building"]:
		(mats[k] as ShaderMaterial).set_shader_parameter("wet", w)
	for k in ["paving", "paving_grey", "plaza"]:
		(mats[k] as ShaderMaterial).set_shader_parameter("wet", w)

func set_night(f: float) -> void:
	lamp_mat.emission_energy_multiplier = 5.0 * f
	mats.brand.emission_energy_multiplier = 0.3 + 3.0 * f
	(mats.building as ShaderMaterial).set_shader_parameter("night", f)
	(mats.skyline as ShaderMaterial).set_shader_parameter("night", f)
	if mats.has("kit"):
		(mats.kit as ShaderMaterial).set_shader_parameter("night", f)
	if shops:
		shops.set_night(f)
	_night_f = f

## Only the few lamps nearest the camera get a real light (light pool):
## mobile GPUs pay per light, the bulbs themselves stay emissive everywhere.
var _night_f := 0.0
static var lamp_budget := 6
func update_lamps(cam_pos: Vector3) -> void:
	if _night_f <= 0.05:
		for l in lamp_lights:
			if l.visible:
				l.visible = false
		return
	var order := []
	for k in lamp_lights.size():
		order.append([lamp_lights[k].global_position.distance_squared_to(cam_pos), k])
	order.sort_custom(func(a, b): return a[0] < b[0])
	var on := {}
	for k in mini(lamp_budget, order.size()):
		on[order[k][1]] = true
	for k in lamp_lights.size():
		var l := lamp_lights[k]
		var want := on.has(k)
		if l.visible != want:
			l.visible = want
		if want:
			l.light_energy = 2.6 * _night_f

# --------------------------------------------------------------- helpers --
## Adds a transform to a MultiMesh batch (flushed once at the end).
## Performance: plain opaque colour materials are collapsed into a handful of
## shared materials (colour travels as a per-instance colour), so hundreds of
## material variants become a few draw calls per city chunk on mobile.
func _batch(key: String, mesh: Mesh, mat: Material, xf: Transform3D, vis_end := 0.0, shadow := true) -> void:
	var cm: Array = _canon_mat(mat)
	if vis_end > 0.0 and vis_end <= 130.0:
		shadow = false   # small details never cast shadows (halves shadow-pass draws)
	var k := "%d|%d|%d|%d" % [mesh.get_instance_id(), (cm[0] as Material).get_instance_id(), int(vis_end), 1 if shadow else 0]
	if not _xf.has(k):
		var force_mm := false
		for pre in MM_FORCE:
			if key.begins_with(pre):
				force_mm = true
		_xf[k] = {"mesh": mesh, "mat": cm[0], "xf": [], "col": [], "vis": vis_end, "shadow": shadow, "colored": cm[1] != null, "force_mm": force_mm}
	var b: Dictionary = _xf[k]
	b.xf.append(xf)
	if b.colored:
		b.col.append(cm[1])

var _canon := {}
var _plain := {}
func _canon_mat(mat: Material) -> Array:
	if _canon.has(mat):
		return _canon[mat]
	var out := [mat, null]
	if mat != null and mat.get_class() == "StandardMaterial3D":
		var s: StandardMaterial3D = mat
		if s.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and s.albedo_texture == null \
				and not s.emission_enabled and not s.normal_enabled and not s.rim_enabled \
				and not s.clearcoat_enabled and not s.vertex_color_use_as_albedo \
				and s.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL \
				and s.cull_mode == BaseMaterial3D.CULL_BACK and s.billboard_mode == BaseMaterial3D.BILLBOARD_DISABLED \
				and s.roughness_texture == null and s.metallic_texture == null and not s.detail_enabled \
				and not s.uv1_triplanar and s.albedo_color.a >= 0.999:
			var sig := "%d_%d" % [roundi(s.roughness * 4.0), roundi(s.metallic * 2.0)]
			if not _plain.has(sig):
				var m := StandardMaterial3D.new()
				m.roughness = roundi(s.roughness * 4.0) / 4.0
				m.metallic = roundi(s.metallic * 2.0) / 2.0
				m.metallic_specular = s.metallic_specular
				m.vertex_color_use_as_albedo = true
				m.vertex_color_is_srgb = true
				_plain[sig] = m
			out = [_plain[sig], s.albedo_color]
	_canon[mat] = out
	return out

const CHUNK := 200.0

func _flush_batches() -> void:
	for key in _xf.keys():
		var b: Dictionary = _xf[key]
		var arr: Array = b.xf
		var cols: Array = b.col
		# split big batches spatially so frustum culling still works
		var cells := {}
		# v20: visibility ranges are measured to the batch bounds centre, so
		# short-range batches (shop interiors, 70 m) must live in small cells
		# or a whole 200 m chunk vanishes when its centre is out of range.
		var cs := CHUNK if float(b.vis) <= 0.0 else clampf(float(b.vis) * 0.5, 30.0, CHUNK)
		for i in arr.size():
			var t: Transform3D = arr[i]
			var ck := Vector2i(int(floor(t.origin.x / cs)), int(floor(t.origin.z / cs)))
			if not cells.has(ck):
				cells[ck] = []
			cells[ck].append(i)
		var small_mesh: bool = b.colored and _vcount(b.mesh) <= 200 and not b.force_mm
		for ck in cells.keys():
			var list: Array = cells[ck]
			if small_mesh and list.size() <= 256:
				# long tail: merged into one mesh per chunk/material (see _flush_merged)
				var vc := 0 if float(b.vis) <= 0.0 else (80 if b.vis <= 80.0 else (130 if b.vis <= 130.0 else (200 if b.vis <= 200.0 else 400)))
				var gk := "%d_%d_%d|%d|%d|%d" % [ck.x, ck.y, int(cs), (b.mat as Material).get_instance_id(), vc, 1 if b.shadow else 0]
				if not _merge.has(gk):
					_merge[gk] = {"mat": b.mat, "vis": vc, "shadow": b.shadow, "items": []}
				for idx in list:
					_merge[gk].items.append([b.mesh, cols[idx], arr[idx]])
				continue
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = b.colored
			mm.mesh = b.mesh
			mm.instance_count = list.size()
			for k in list.size():
				mm.set_instance_transform(k, arr[list[k]])
				if b.colored:
					mm.set_instance_color(k, cols[list[k]])
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.material_override = b.mat
			if float(b.vis) > 0.0:
				mmi.visibility_range_end = b.vis
				mmi.visibility_range_end_margin = 10.0
			if not b.shadow:
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mmi)
	_xf.clear()
	_flush_merged()

## Loose single meshes (slabs, pavements, road planes...) that share a
## material are merged per chunk. Shaders here work in world space, except the
## building/foliage shaders that read the per-object matrix — those stay.
func _merge_static_meshes() -> void:
	var groups := {}
	for n in get_children():
		if not (n is MeshInstance3D) or n == _lot_floor or n.get_script() != null or n.get_child_count() > 0:
			continue
		var mi: MeshInstance3D = n
		if mi.mesh == null or not mi.visible:
			continue
		var mat := mi.material_override
		if mat is ShaderMaterial:
			var code := String((mat as ShaderMaterial).shader.resource_path)
			if code.contains("building") or code.contains("foliage") or code.contains("kit"):
				continue
		var ab := mi.transform * mi.get_aabb()
		if ab.size.x > CHUNK or ab.size.z > CHUNK:
			continue
		var c := ab.get_center()
		var gk := "%d|%d|%d|%d|%d" % [int(floor(c.x / CHUNK)), int(floor(c.z / CHUNK)), mat.get_instance_id() if mat else 0, mi.cast_shadow, int(mi.visibility_range_end)]
		if not groups.has(gk):
			groups[gk] = []
		groups[gk].append(mi)
	for gk in groups.keys():
		var list: Array = groups[gk]
		if list.size() < 2:
			continue
		var first: MeshInstance3D = list[0]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var ok := true
		for mi in list:
			var m: Mesh = (mi as MeshInstance3D).mesh
			if m.get_surface_count() != 1:
				ok = false
				break
		if not ok:
			continue
		for mi in list:
			st.append_from((mi as MeshInstance3D).mesh, 0, (mi as MeshInstance3D).transform)
		var merged := MeshInstance3D.new()
		merged.mesh = st.commit()
		merged.material_override = first.material_override
		merged.cast_shadow = first.cast_shadow
		merged.visibility_range_end = first.visibility_range_end
		merged.visibility_range_end_margin = first.visibility_range_end_margin
		add_child(merged)
		for mi in list:
			remove_child(mi)
			mi.queue_free()

var _merge := {}
var _vc_cache := {}
var _colored_cache := {}

func _vcount(m: Mesh) -> int:
	if not _vc_cache.has(m):
		var n := 0
		for si in m.get_surface_count():
			n += (m.surface_get_arrays(si)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		_vc_cache[m] = n
	return _vc_cache[m]

## Copy of a primitive mesh with a baked vertex colour (cached per mesh+colour).
func _colored(m: Mesh, c: Color) -> ArrayMesh:
	var key := "%d_%s" % [m.get_instance_id(), c.to_html()]
	if not _colored_cache.has(key):
		var am := ArrayMesh.new()
		for si in m.get_surface_count():
			var a := m.surface_get_arrays(si)
			var n := (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			var cc := PackedColorArray()
			cc.resize(n)
			cc.fill(c)
			a[Mesh.ARRAY_COLOR] = cc
			a[Mesh.ARRAY_TANGENT] = null
			a[Mesh.ARRAY_TEX_UV2] = null
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		_colored_cache[key] = am
	return _colored_cache[key]

## Bakes the long tail of small coloured pieces into one mesh per chunk +
## material + distance class — a few draw calls instead of thousands.
func _flush_merged() -> void:
	for gk in _merge.keys():
		var g: Dictionary = _merge[gk]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for it in g.items:
			var cm := _colored(it[0], it[1])
			for si in cm.get_surface_count():
				st.append_from(cm, si, it[2])
		st.set_material(g.mat)
		var mesh := st.commit()
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = g.mat
		if int(g.vis) > 0:
			mi.visibility_range_end = float(g.vis) + 40.0
			mi.visibility_range_end_margin = 10.0
		if not g.shadow:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	_merge.clear()
	_colored_cache.clear()

func _box_mesh() -> BoxMesh:
	if not mats.has("_unit_box"):
		var bm := BoxMesh.new()
		bm.size = Vector3.ONE
		mats["_unit_box"] = bm
	return mats["_unit_box"]

func _cyl_mesh(r_top: float, r_bot: float, h: float, seg := 12) -> CylinderMesh:
	var key := "_cyl_%.3f_%.3f_%.3f_%d" % [r_top, r_bot, h, seg]
	if not mats.has(key):
		var c := CylinderMesh.new()
		c.top_radius = r_top
		c.bottom_radius = r_bot
		c.height = h
		c.radial_segments = seg
		c.rings = 1
		mats[key] = c
	return mats[key]

func _sphere_mesh(r: float, seg := 12) -> SphereMesh:
	var key := "_sph_%.3f_%d" % [r, seg]
	if not mats.has(key):
		var s := SphereMesh.new()
		s.radius = r
		s.height = r * 2.0
		s.radial_segments = seg
		s.rings = maxi(seg / 2, 4)
		mats[key] = s
	return mats[key]

## Unit box batch scaled to size, rotated by yaw, centred at pos.
func _bbox(key: String, mat: Material, size: Vector3, pos: Vector3, yaw := 0.0, vis := 0.0, shadow := true) -> void:
	var b := Basis(Vector3.UP, yaw) * Basis.from_scale(size)
	_batch(key, _box_mesh(), mat, Transform3D(b, pos), vis, shadow)

func _col_box(size: Vector3, pos: Vector3, yaw := 0.0) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	_col.add_child(cs)

func _col_cyl(r: float, h: float, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var s := CylinderShape3D.new()
	s.radius = r
	s.height = h
	cs.shape = s
	cs.position = pos
	_col.add_child(cs)

## Single mesh instance (used where per-object lighting matters: roads etc.).
func _plane(size: Vector2, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = size
	mi.mesh = pm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

func _slab(size: Vector3, pos: Vector3, mat: Material, collide := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	if collide:
		_col_box(size, pos)
	return mi

## v18: NO floating text. Returns a PhysSign spec (same fields as Label3D);
## the lettering is built later as raised glyph geometry on a physical
## plate and merged per chunk (see _build_phys_signs).
func _label(text: String, pos: Vector3, size: int, col: Color, yaw := 0.0, billboard := false, vis := 90.0) -> PhysSign:
	var l := PhysSign.new()
	l.text = text
	l.font = _font
	l.font_size = size
	l.modulate = col
	l.position = pos
	l.rotation = Vector3(0, yaw, 0)
	l.billboard = billboard
	l.vis = vis
	_signs.append(l)
	return l

## Builds every PhysSign as kit geometry: raised letters (+ plate with a
## folded metal rim and rivets when the sign had an outline / billboard).
## Signs are grouped per 200 m chunk and draw distance => a handful of
## draw calls for the whole city's lettering.
func _build_phys_signs() -> void:
	var groups := {}
	# Almarai Bold has overlap-free outlines (Cairo / Lalezar / Rajdhani
	# fail TextMesh triangulation on some Arabic glyph forms), so all
	# physical lettering uses it.
	var sign_font: Font = load("res://assets/fonts/Almarai-Bold.ttf")
	for l in _signs:
		var sg: PhysSign = l
		var vb := 0 if sg.vis <= 0.0 else (60 if sg.vis <= 60.0 else (160 if sg.vis <= 160.0 else 400))
		var gk := Vector3i(int(floor(sg.position.x / 200.0)), int(floor(sg.position.z / 200.0)), vb)
		if not groups.has(gk):
			groups[gk] = KitScript.new()
		var k = groups[gk]
		var faces := [0.0, PI] if sg.billboard else [0.0]
		for fy in faces:
			var b := Basis.from_euler(sg.rotation) * Basis(Vector3.UP, fy)
			k.T = Transform3D(b, sg.position)
			var hgt := sg.font_size * 0.005 * 0.72
			var with_plate := sg.plate or sg.billboard or sg.outline_size > 0
			k.style(sg.modulate, 0.45, 0.0, sg.glow)
			var ab: AABB = k.text(sg.text, sign_font, hgt, Vector3(0, 0, 0.012 if with_plate else 0.006), Basis(), maxf(0.006, hgt * 0.06))
			if with_plate and ab.size != Vector3.ZERO:
				var la: AABB = k.T.affine_inverse() * ab
				var pw := la.size.x + hgt * 0.8
				var ph := la.size.y + hgt * 0.6
				var pc := Vector3(la.get_center().x, la.get_center().y, -0.004)
				var pcol := sg.outline_modulate if sg.outline_size > 0 else Color(0.08, 0.2, 0.45)
				k.style(Color(0.62, 0.64, 0.66), 0.35, 0.8)
				k.box(Vector3(pw + 0.06, ph + 0.06, 0.03), pc + Vector3(0, 0, -0.012))
				k.style(pcol, 0.5, 0.1, 0.05)
				k.box(Vector3(pw, ph, 0.02), pc)
				k.style(Color(0.8, 0.8, 0.82), 0.3, 0.9)
				for cx in [-1.0, 1.0]:
					for cy in [-1.0, 1.0]:
						k.cyl(0.018, 0.012, pc + Vector3(cx * (pw * 0.5 - 0.05), cy * (ph * 0.5 - 0.05), 0.012), 6, true, false, Basis(Vector3.RIGHT, PI * 0.5))
	for gk in groups.keys():
		var k = groups[gk]
		k.T = Transform3D.IDENTITY
		k.instance(self, null, "Signs_%d_%d_%d" % [gk.x, gk.y, gk.z], float(gk.z), false)
	_signs.clear()

## yaw so that local +Z faces direction d (x, z).
func _yaw_of(d: Vector3) -> float:
	return atan2(d.x, d.z)

# --------------------------------------------------------------- ground ---
func _build_ground() -> void:
	var zc := CANAL_Z
	var north := Rect2(-700, -700, 1400, (zc - CANAL_HALF) + 700)
	var south := Rect2(-700, zc + CANAL_HALF, 1400, 700 - (zc + CANAL_HALF))
	for r in [north, south]:
		var c: Vector2 = r.get_center()
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = r.size
		pm.subdivide_width = 0
		mi.mesh = pm
		mi.material_override = mats.grass
		mi.position = Vector3(c.x, -0.005, c.y)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		# v48: 20 m deep ground so a hard kerb hit can never eject a car below the world
		_col_box(Vector3(r.size.x, 20.0, r.size.y), Vector3(c.x, -10.0, c.y))

# ---------------------------------------------------------------- canal ---
func _build_canal() -> void:
	var z0 := CANAL_Z - CANAL_HALF
	var z1 := CANAL_Z + CANAL_HALF
	_slab(Vector3(1400, 1.0, CANAL_HALF * 2.0), Vector3(0, -4.5, CANAL_Z), mats.soil)
	var w := _plane(Vector2(1400, CANAL_HALF * 2.0), Vector3(0, -1.6, CANAL_Z), mats.water)
	w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# stone embankment walls
	for z in [z0 + 0.4, z1 - 0.4]:
		_slab(Vector3(1400, 4.2, 0.8), Vector3(0, -2.1, z), mats.stone, false)
	# promenades between the canal and the two east-west roads, with railings
	var pz0 := lines[CANAL_ROW] + hw(CANAL_ROW)
	var pz1 := lines[CANAL_ROW + 1] - hw(CANAL_ROW + 1)
	for bx in NB:
		var x0 := lines[bx] + hw(bx)
		var x1 := lines[bx + 1] - hw(bx + 1)
		var cx := (x0 + x1) * 0.5
		var wx := x1 - x0
		for seg in [[pz0, z0], [z1, pz1]]:
			var a: float = seg[0]
			var b: float = seg[1]
			var cz := (a + b) * 0.5
			_slab(Vector3(wx, CURB_H, b - a), Vector3(cx, CURB_H * 0.5, cz), mats.plaza)
			_park_rects.append(Rect2(x0, a, wx, b - a))
			_curb_line(Vector3(x0, 0, a), Vector3(x1, 0, a))
			_curb_line(Vector3(x0, 0, b), Vector3(x1, 0, b))
			_curb_line(Vector3(x0, 0, a), Vector3(x0, 0, b))
			_curb_line(Vector3(x1, 0, a), Vector3(x1, 0, b))
			# trees along the water, benches
			var n := int(wx / 9.0)
			for k in n:
				var x := x0 + 4.5 + k * (wx - 9.0) / maxf(n - 1, 1)
				var zt := (b - 2.5) if a == pz0 else (a + 2.5)
				_tree(Vector3(x, CURB_H, zt), k % 3 == 0)
				if k % 2 == 1:
					_bench(Vector3(x, CURB_H, (a + b) * 0.5), 0.0 if a == pz0 else PI)
				if k % 3 == 1:
					_lamp(Vector3(x, CURB_H, (a + b) * 0.5 + (1.5 if a == pz0 else -1.5)), Vector3(0, 0, 1), k % 2 == 0)
		# railings along the water edge
		for z in [z0 + 0.3, z1 - 0.3]:
			_railing(Vector3(x0, CURB_H, z), Vector3(x1, CURB_H, z))
	# v18 corniche: sloped stone banks, wet line, promenade furniture
	v18.corniche(z0, z1, -700.0, 700.0)
	for bx in NB:
		var x0 := lines[bx] + hw(bx)
		var x1 := lines[bx + 1] - hw(bx + 1)
		v18.promenade(x0, x1, pz0, z0, pz0)
		v18.promenade(x0, x1, z1, pz1, pz1)
	# bridges for every north-south road
	for i in NB + 1:
		var x := lines[i]
		var half := hw(i) + SW
		var deck_w := half * 2.0
		var dz0 := z0 - 1.0
		var dz1 := z1 + 1.0
		_slab(Vector3(deck_w, 1.4, dz1 - dz0), Vector3(x, -0.7, CANAL_Z), mats.concrete, true)
		# sidewalks on the bridge
		for s in [-1.0, 1.0]:
			var sx: float = x + s * (hw(i) + SW * 0.5)
			_slab(Vector3(SW, CURB_H, dz1 - dz0), Vector3(sx, CURB_H * 0.5, CANAL_Z), mats.paving_grey)
			_curb_line(Vector3(x + s * hw(i), 0, dz0), Vector3(x + s * hw(i), 0, dz1))
			_railing(Vector3(x + s * (half - 0.15), CURB_H, dz0), Vector3(x + s * (half - 0.15), CURB_H, dz1), true)
		# arch beams and piers
		for s in [-1.0, 1.0]:
			_bbox("bridge_beam", mats.concrete, Vector3(deck_w * 0.9, 1.0, 1.2), Vector3(x, -1.9, CANAL_Z + s * 7.5))
		for s in [-1.0, 1.0]:
			_bbox("bridge_pier", mats.stone, Vector3(1.6, 3.0, 1.6), Vector3(x + s * (half - 2.0), -3.0, CANAL_Z))
		# bridge lamps
		for s in [-1.0, 1.0]:
			for zz in [CANAL_Z - 8.0, CANAL_Z + 8.0]:
				_lamp(Vector3(x + s * (half - 0.5), CURB_H, zz), Vector3(-s, 0, 0), s > 0)

func _railing(a: Vector3, b: Vector3, heavy := false) -> void:
	var d := b - a
	var L := d.length()
	var dir := d / L
	var yaw := _yaw_of(dir)
	var mid := (a + b) * 0.5
	_bbox("rail_top", mats.dark_metal if not heavy else mats.metal, Vector3(0.08, 0.08, L), mid + Vector3(0, 1.05, 0), yaw)
	_bbox("rail_mid", mats.dark_metal if not heavy else mats.metal, Vector3(0.04, 0.04, L), mid + Vector3(0, 0.55, 0), yaw)
	var n := int(L / 2.0)
	for k in n + 1:
		var p := a + dir * (L * k / maxf(n, 1))
		_bbox("rail_post", mats.dark_metal, Vector3(0.07, 1.1, 0.07), p + Vector3(0, 0.55, 0), yaw)
	_col_box(Vector3(0.2, 1.2, L), mid + Vector3(0, 0.6, 0), yaw)

func _curb_line(a: Vector3, b: Vector3) -> void:
	var d := b - a
	var L := d.length()
	if L < 0.1:
		return
	var yaw := _yaw_of(d / L)
	_bbox("curb", mats.curb, Vector3(0.22, CURB_H + 0.04, L), (a + b) * 0.5 + Vector3(0, (CURB_H + 0.04) * 0.5 - 0.02, 0), yaw, 160.0, false)

# ---------------------------------------------------------------- roads ---
func _build_roads() -> void:
	var white := _box_mesh()
	# segments along z (north-south roads, line i at x)
	for i in NB + 1:
		for j in NB:
			var z0 := lines[j] + hw(j)
			var z1 := lines[j + 1] - hw(j + 1)
			var r := Rect2(lines[i] - hw(i), z0, hw(i) * 2.0, z1 - z0)
			road_rects.append(r)
			_plane(r.size, Vector3(r.get_center().x, 0.012, r.get_center().y), mats.asphalt)
			_lane_marks(Vector3(lines[i], 0, z0), Vector3(lines[i], 0, z1), i)
	for j in NB + 1:
		for i in NB:
			var x0 := lines[i] + hw(i)
			var x1 := lines[i + 1] - hw(i + 1)
			var r := Rect2(x0, lines[j] - hw(j), x1 - x0, hw(j) * 2.0)
			road_rects.append(r)
			_plane(Vector2(r.size.x, r.size.y), Vector3(r.get_center().x, 0.012, r.get_center().y), mats.asphalt)
			_lane_marks(Vector3(x0, 0, lines[j]), Vector3(x1, 0, lines[j]), j)
	# intersections
	for i in NB + 1:
		for j in NB + 1:
			var r := Rect2(lines[i] - hw(i), lines[j] - hw(j), hw(i) * 2.0, hw(j) * 2.0)
			road_rects.append(r)
			_plane(r.size, Vector3(lines[i], 0.013, lines[j]), mats.asphalt)
			var cnt := 0
			for k in 2:
				var mp := Vector3(lines[i] + _rng.randf_range(-3, 3), 0.02, lines[j] + _rng.randf_range(-3, 3))
				if cnt == 0:
					_batch("manhole", _cyl_mesh(0.35, 0.35, 0.02, 16), mats.manhole, Transform3D(Basis(), mp), 80.0, false)
				cnt += 1

## Lane markings for one road segment from a to b on road line index li.
func _lane_marks(a: Vector3, b: Vector3, li: int) -> void:
	var d := b - a
	var L := d.length()
	var dir := d / L
	var right := dir.cross(Vector3.UP)
	var yaw := _yaw_of(dir)
	var h := hw(li)
	var y := 0.022
	var start := 4.2   # leave room for crosswalks
	var usable := L - start * 2.0
	var mid := (a + b) * 0.5
	if is_avenue(li):
		for s in [-0.15, 0.15]:
			_bbox("mark_y", mats.yellow, Vector3(0.12, 0.01, usable), mid + right * s + Vector3(0, y, 0), yaw, 220.0, false)
		for s in [-1.0, 1.0]:
			_bbox("mark_w", mats.paint, Vector3(0.14, 0.01, usable), mid + right * s * (h - 0.35) + Vector3(0, y, 0), yaw, 220.0, false)
			var t := start + 1.0
			while t < L - start - 3.0:
				_bbox("mark_w", mats.paint, Vector3(0.12, 0.01, 3.0), a + dir * (t + 1.5) + right * s * 3.9 + Vector3(0, y, 0), yaw, 160.0, false)
				t += 9.0
	else:
		var t := start + 1.0
		while t < L - start - 3.0:
			_bbox("mark_w", mats.paint, Vector3(0.12, 0.01, 3.0), a + dir * (t + 1.5) + Vector3(0, y, 0), yaw, 160.0, false)
			t += 8.0
		for s in [-1.0, 1.0]:
			_bbox("mark_w", mats.paint, Vector3(0.1, 0.01, usable), mid + right * s * 3.6 + Vector3(0, y, 0), yaw, 220.0, false)
			# parking bay ticks
			var u := start + 6.0
			while u < L - start - 6.0:
				_bbox("mark_w", mats.paint, Vector3(2.2, 0.01, 0.1), a + dir * u + right * s * 4.7 + Vector3(0, y, 0), yaw, 120.0, false)
				u += 6.0
	# stop lines + zebra crossings at both ends
	for e in [[a, dir], [b, -dir]]:
		var p: Vector3 = e[0]
		var dd: Vector3 = e[1]
		var rr := dd.cross(Vector3.UP)
		var yw := _yaw_of(dd)
		# zebra: stripes parallel to traffic
		var k := -h + 0.6
		while k < h - 0.4:
			_bbox("mark_w", mats.paint, Vector3(0.5, 0.01, 3.0), p + dd * 2.2 + rr * k + Vector3(0, y + 0.001, 0), yw, 160.0, false)
			k += 1.0
		# stop line on the approach (traffic travelling -dd arrives here)
		_bbox("mark_w", mats.paint, Vector3(h - 0.3, 0.01, 0.4), p + dd * 4.1 - rr * (h * 0.5) + Vector3(0, y, 0), yw, 160.0, false)

# --------------------------------------------------------------- blocks ---
func _build_blocks() -> void:
	for bz in NB:
		if bz == CANAL_ROW:
			continue
		for bx in NB:
			var r := block_rect(bx, bz)
			var key := Vector2i(bx, bz)
			if key == GAS_BLOCK or key == LOT_BLOCK:
				_flat_block(r)
				continue
			if key == FLYOVER_BLOCK:
				_flyover_block(r, key)
				continue
			_sidewalk_block(r, key)
			if details.CIVIC.has(key):
				details.civic(details.CIVIC[key], r.grow(-SW))
			elif key == V47Script.TERMINAL_BLOCK:
				v47.terminal_block(r.grow(-SW))
			elif key in PARK_BLOCKS:
				_park(r.grow(-SW))
			else:
				_buildings(r.grow(-SW), key)

## v18: park block crossed by the elevated flyover (scripts/landmarks_v18.gd).
func _flyover_block(r: Rect2, key: Vector2i) -> void:
	var zc := r.get_center().y
	for x in [r.position.x, r.end.x]:
		ramp_zones.append(Rect2(x - 6.0, zc - 7.0, 12.0, 14.0))
	_sidewalk_block(r, key)
	var inner := r.grow(-SW)
	var c := inner.get_center()
	_park_rects.append(inner)
	_slab(Vector3(inner.size.x, 0.02, inner.size.y), Vector3(c.x, CURB_H + 0.01, c.y), mats.grass, false)
	_bbox("park_path", mats.plaza, Vector3(3.0, 0.03, inner.size.y), Vector3(c.x, CURB_H + 0.02, c.y), 0.0, 0.0, false)
	for k in 30:
		var p := Vector3(_rng.randf_range(inner.position.x + 3, inner.end.x - 3), CURB_H, _rng.randf_range(inner.position.y + 3, inner.end.y - 3))
		if absf(p.z - zc) < 9.0 or absf(p.x - c.x) < 3.0:
			continue
		_tree(p, _rng.randf() < 0.3, _rng.randf_range(0.9, 1.4))
	for s in [-1.0, 1.0]:
		_bench(Vector3(c.x + 2.6, CURB_H, zc + s * 14.0), -PI * 0.5)
		_lamp(Vector3(c.x - 2.2, CURB_H, zc + s * 18.0), Vector3(1, 0, 0), true)
	v18.flyover(r)
	details.place("الكوبري العلوي", "Flyover", Vector3(c.x, 0, zc), "park")

func _blocked(p: Vector3) -> bool:
	for z in ramp_zones:
		if (z as Rect2).has_point(Vector2(p.x, p.z)):
			return true
	return false

## v18 sign library placements (physical plates, see landmarks_v18.sign).
func _build_v18_signs() -> void:
	for i in [0, 3, NB]:
		for j in NB:
			if j == CANAL_ROW:
				continue
			var z := (lines[j] + lines[j + 1]) * 0.5 - 18.0
			var p := Vector3(lines[i] + hw(i) + 0.8, CURB_H, z)
			if absf(p.x) < lines[NB] + hw(NB) - 1.0 and not _blocked(p) and not _in_canal(p):
				v18.road_sign("no_uturn", p, Vector3(0, 0, -1))
	# parking-lot and station signs
	v18.road_sign("parking", Vector3(LOT_C.x - BLOCK * 0.5 - 2.2, CURB_H, LOT_C.z - 6.0), Vector3(-1, 0, 0))
	v18.road_sign("parking", Vector3(LOT_C.x + 6.0, CURB_H, LOT_C.z - BLOCK * 0.5 - 2.2), Vector3(0, 0, -1))
	v18.vacuum(Vector3(-14.5, 0.0, -39.5), -PI * 0.5)

func _sidewalk_block(r: Rect2, key: Vector2i) -> void:
	var c := r.get_center()
	_slab(Vector3(r.size.x, CURB_H, r.size.y), Vector3(c.x, CURB_H * 0.5, c.y), mats.paving)
	var p0 := Vector3(r.position.x, 0, r.position.y)
	var p1 := Vector3(r.end.x, 0, r.position.y)
	var p2 := Vector3(r.end.x, 0, r.end.y)
	var p3 := Vector3(r.position.x, 0, r.end.y)
	for e in [[p0, p1], [p1, p2], [p2, p3], [p3, p0]]:
		_curb_line(e[0], e[1])
		_sidewalk_props(e[0], e[1], r, key)

## Trees, lamps and street furniture along one block edge (a->b).
func _sidewalk_props(a: Vector3, b: Vector3, r: Rect2, key: Vector2i) -> void:
	var d := b - a
	var L := d.length()
	var dir := d / L
	var c3 := Vector3(r.get_center().x, 0, r.get_center().y)
	var inward := (c3 - (a + b) * 0.5)
	inward = (inward - dir * inward.dot(dir)).normalized()
	var road_dir := -inward
	var n_tree := int((L - 16.0) / 11.0)
	for k in n_tree + 1:
		var t := 8.0 + k * (L - 16.0) / maxf(n_tree, 1)
		var p := a + dir * t + inward * 1.3 + Vector3(0, CURB_H, 0)
		if _blocked(p) or _blocked(a + dir * (t + 4.5)) or _blocked(a + dir * (t - 3.0)):
			continue
		if k % 3 == 1:
			_lamp(a + dir * t + inward * 0.5 + Vector3(0, CURB_H, 0), road_dir, k % 6 == 1)
		else:
			_tree(p, _rng.randf() < 0.18)
		if k % 4 == 2:
			_batch("bin_kit", _kit_prop("bin"), KitScript.material(), Transform3D(Basis(Vector3.UP, _yaw_of(road_dir)), a + dir * (t + 2.5) + inward * 0.6 + Vector3(0, CURB_H, 0)), 90.0, false)
		if k % 5 == 3:
			_batch("hydrant_kit", _kit_prop("hydrant"), KitScript.material(), Transform3D(Basis(Vector3.UP, _yaw_of(road_dir)), a + dir * (t - 3.0) + inward * 0.5 + Vector3(0, CURB_H, 0)), 80.0, false)
		if k % 7 == 4:
			_batch("bin_mailbox", _kit_prop("mailbox"), KitScript.material(), Transform3D(Basis(Vector3.UP, _yaw_of(road_dir)), a + dir * (t + 4.5) + inward * 0.7 + Vector3(0, CURB_H, 0)), 80.0, false)
	# bus stop in the middle of avenue-facing edges
	var mid := (a + b) * 0.5
	if _edge_on_avenue(mid) and (key.x + key.y) % 2 == 0 and not _blocked(mid):
		_bus_stop(mid + inward * 2.6 + Vector3(0, CURB_H, 0), _yaw_of(road_dir))

## Small detailed street props, built once as kit meshes and repeated with
## MultiMesh (one draw call per chunk for every bin / hydrant / mailbox).
func _kit_prop(kind: String) -> ArrayMesh:
	var key := "_kitprop_" + kind
	if mats.has(key):
		return mats[key]
	var k := KitScript.new()
	match kind:
		"bin":       # green street bin: body, darker lid, foot ring, logo band
			k.style(Color(0.1, 0.36, 0.2), 0.55, 0.3)
			k.cyl(0.27, 0.85, Vector3(0, 0.5, 0), 12, false)
			k.style(Color(0.07, 0.22, 0.12), 0.5, 0.3)
			k.dome(0.29, Vector3(0, 0.92, 0), 12, 3, 0.0, 0.45)
			k.box(Vector3(0.22, 0.06, 0.08), Vector3(0, 0.95, 0.28))
			k.cyl(0.3, 0.08, Vector3(0, 0.04, 0), 12)
			k.style(Color(0.95, 0.95, 0.9), 0.5)
			k.cyl(0.275, 0.08, Vector3(0, 0.7, 0), 12, false)
		"hydrant":   # red fire hydrant with chained caps
			k.style(Color(0.78, 0.07, 0.05), 0.45, 0.3)
			k.cyl(0.13, 0.65, Vector3(0, 0.37, 0), 10)
			k.cyl(0.19, 0.06, Vector3(0, 0.05, 0), 10)
			k.dome(0.14, Vector3(0, 0.7, 0), 10, 3)
			k.style(Color(0.85, 0.75, 0.1), 0.4, 0.6)
			k.cyl(0.04, 0.1, Vector3(0, 0.88, 0), 6)
			for sx in [-1.0, 1.0]:
				k.cyl(0.055, 0.12, Vector3(sx * 0.16, 0.5, 0), 8, true, false, Basis(Vector3.BACK, PI * 0.5))
			k.cyl(0.07, 0.12, Vector3(0, 0.45, 0.16), 8, true, false, Basis(Vector3.RIGHT, PI * 0.5))
		"mailbox":   # Egyptian post box: red pillar box with slot + emblem
			k.style(Color(0.75, 0.08, 0.06), 0.5, 0.3)
			k.box(Vector3(0.5, 1.1, 0.4), Vector3(0, 0.6, 0))
			k.dome(0.28, Vector3(0, 1.15, 0), 10, 3, 0.0, 0.4)
			k.style(Color(0.05, 0.05, 0.05), 0.6)
			k.box(Vector3(0.3, 0.04, 0.02), Vector3(0, 0.95, 0.205))
			k.style(Color(0.95, 0.8, 0.2), 0.4, 0.7)
			k.box(Vector3(0.18, 0.18, 0.02), Vector3(0, 0.7, 0.205))
			k.style(Color(0.2, 0.2, 0.22), 0.6)
			k.box(Vector3(0.56, 0.08, 0.46), Vector3(0, 0.04, 0))
	mats[key] = k.commit()
	return mats[key]

func _in_canal(p: Vector3) -> bool:
	return absf(p.z - CANAL_Z) < CANAL_HALF + 1.0

func _edge_on_avenue(p: Vector3) -> bool:
	for i in [0, 3, NB]:
		if absf(p.x - lines[i]) < hw(i) + 1.0 or absf(p.z - lines[i]) < hw(i) + 1.0:
			return true
	return false

## Flush (no curb) paved block with bollards, used by the station and lot.
func _flat_block(r: Rect2) -> void:
	flat_rects.append(r)
	var c := r.get_center()
	_plane(r.size, Vector3(c.x, 0.011, c.y), mats.asphalt_lot)
	# paved border strip
	for e in [[Vector2(r.position.x, r.position.y), Vector2(r.end.x, r.position.y)], [Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y)], [Vector2(r.end.x, r.end.y), Vector2(r.position.x, r.end.y)], [Vector2(r.position.x, r.end.y), Vector2(r.position.x, r.position.y)]]:
		var a: Vector2 = e[0]
		var b: Vector2 = e[1]
		var d := b - a
		var L := d.length()
		var dir := d / L
		var inward := Vector2(r.get_center() - (a + b) * 0.5)
		inward = (inward - dir * inward.dot(dir)).normalized()
		var m := (a + b) * 0.5 + inward * 1.5
		var mesh := _plane(Vector2(3.0 if absf(dir.x) < 0.5 else L, L if absf(dir.x) < 0.5 else 3.0), Vector3(m.x, 0.016, m.y), mats.paving_grey)
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# bollards except two driveways per side
		var t := 1.0
		while t < L - 1.0:
			var f := t / L
			if not ((f > 0.2 and f < 0.38) or (f > 0.62 and f < 0.8)):
				var p := a + dir * t
				_batch("bollard", _cyl_mesh(0.1, 0.12, 0.9, 8), mats.curb, Transform3D(Basis(), Vector3(p.x, 0.45, p.y) + Vector3(inward.x, 0, inward.y) * 0.3), 90.0)
				_col_cyl(0.12, 0.9, Vector3(p.x, 0.45, p.y) + Vector3(inward.x, 0, inward.y) * 0.3)
			t += 2.2

# ------------------------------------------------------------- buildings --
func _buildings(r: Rect2, key: Vector2i) -> void:
	var dc := clampf(r.get_center().length() / 300.0, 0.0, 1.0)
	var depth_n := _rng.randf_range(15.0, 22.0)
	var depth_s := _rng.randf_range(15.0, 22.0)
	# north & south rows run the full width, east & west rows fill between
	_row(Vector2(r.position.x, r.position.y), Vector2(1, 0), r.size.x, Vector2(0, 1), depth_n, dc)
	_row(Vector2(r.end.x, r.end.y), Vector2(-1, 0), r.size.x, Vector2(0, -1), depth_s, dc)
	var zlen := r.size.y - depth_n - depth_s
	if zlen > 8.0:
		var dw := minf(_rng.randf_range(15.0, 22.0), r.size.x * 0.5)
		var de := minf(_rng.randf_range(15.0, 22.0), r.size.x * 0.5)
		_row(Vector2(r.position.x, r.end.y - depth_s), Vector2(0, -1), zlen, Vector2(1, 0), dw, dc)
		_row(Vector2(r.end.x, r.position.y + depth_n), Vector2(0, 1), zlen, Vector2(-1, 0), de, dc)
		# inner courtyard floor so gaps never show the void
		var inner := Rect2(r.position.x + dw, r.position.y + depth_n, r.size.x - dw - de, zlen)
		if inner.size.x > 2.0:
			_bbox("court", mats.concrete, Vector3(inner.size.x, 0.1, inner.size.y), Vector3(inner.get_center().x, CURB_H + 0.05, inner.get_center().y), 0.0, 0.0, false)
			details.courtyard(inner.grow(-0.6))

## A row of buildings starting at corner `o`, running along `dir` for `len`,
## going `depth` into the block along `inward`. Front faces -inward (street).
func _row(o: Vector2, dir: Vector2, length: float, inward: Vector2, depth: float, dc: float) -> void:
	var t := 0.0
	while t < length - 4.0:
		var w := _rng.randf_range(11.0, 24.0)
		if length - t - w < 9.0:
			w = length - t
		var tall := lerpf(70.0, 14.0, dc)
		var h := clampf(_rng.randf_range(0.35, 1.0) * tall, 9.0, 85.0)
		var floors := maxi(int((h - 4.4) / 3.3), 1)
		h = 4.4 + floors * 3.3 + 0.8
		var d := depth * _rng.randf_range(0.85, 1.0)
		var c := o + dir * (t + w * 0.5) + inward * (d * 0.5)
		var pos := Vector3(c.x, CURB_H + h * 0.5, c.y)
		var size := Vector3(absf(dir.x) * w + absf(inward.x) * d, h, absf(dir.y) * w + absf(inward.y) * d)
		_col_box(size, pos)
		_bld_rects.append(Rect2(c.x - size.x * 0.5, c.y - size.z * 0.5, size.x, size.z))
		var front := Vector3(-inward.x, 0, -inward.y)
		var fpos := Vector3(c.x, 0, c.y) + front * (d * 0.5)
		var yaw := _yaw_of(front)
		# the building box and its ground-floor shops are built by shops.gd
		_bld_num += 1
		_bld_specs.append({"num": _bld_num, "pos": pos, "size": size, "h": h, "d": d, "w": w, "front": front, "fpos": fpos, "yaw": yaw, "right": Basis(Vector3.UP, yaw) * Vector3.RIGHT})
		# rooftop details on taller buildings
		if h > 16.0:
			var top := pos.y + h * 0.5
			for k in _rng.randi_range(1, 3):
				var rp := Vector3(c.x + _rng.randf_range(-size.x * 0.3, size.x * 0.3), top + 0.6, c.y + _rng.randf_range(-size.z * 0.3, size.z * 0.3))
				_bbox("roof_ac", mats.metal, Vector3(1.6, 1.2, 1.2), rp, 0.0, 260.0, false)
			if _rng.randf() < 0.45:
				var tp := Vector3(c.x + size.x * 0.25, top + 1.4, c.y - size.z * 0.25)
				_batch("roof_tank", _cyl_mesh(0.8, 0.8, 1.8, 10), mats.concrete, Transform3D(Basis(), tp), 260.0, false)
			if _rng.randf() < 0.3:
				_bbox("roof_dish", mats.white, Vector3(0.1, 2.5, 0.1), Vector3(c.x, top + 1.25, c.y), 0.0, 200.0, false)
		t += w

func _park(r: Rect2) -> void:
	var c := r.get_center()
	_park_rects.append(r)
	_slab(Vector3(r.size.x, 0.02, r.size.y), Vector3(c.x, CURB_H + 0.01, c.y), mats.grass, false)
	# cross paths
	_bbox("park_path", mats.plaza, Vector3(r.size.x, 0.03, 3.0), Vector3(c.x, CURB_H + 0.02, c.y), 0.0, 0.0, false)
	_bbox("park_path", mats.plaza, Vector3(3.0, 0.03, r.size.y), Vector3(c.x, CURB_H + 0.02, c.y), 0.0, 0.0, false)
	# fountain
	_batch("fountain", _cyl_mesh(4.0, 4.2, 0.7, 24), mats.stone, Transform3D(Basis(), Vector3(c.x, CURB_H + 0.35, c.y)))
	_col_cyl(4.2, 0.7, Vector3(c.x, CURB_H + 0.35, c.y))
	_batch("fountain_w", _cyl_mesh(3.7, 3.7, 0.05, 24), mats.water, Transform3D(Basis(), Vector3(c.x, CURB_H + 0.62, c.y)))
	_batch("fountain_c", _cyl_mesh(0.35, 0.6, 2.4, 12), mats.stone, Transform3D(Basis(), Vector3(c.x, CURB_H + 1.2, c.y)))
	for k in 34:
		var p := Vector3(_rng.randf_range(r.position.x + 3, r.end.x - 3), CURB_H, _rng.randf_range(r.position.y + 3, r.end.y - 3))
		if absf(p.x - c.x) < 3.5 or absf(p.z - c.y) < 3.5 or Vector2(p.x - c.x, p.z - c.y).length() < 7.0:
			continue
		_tree(p, _rng.randf() < 0.3, _rng.randf_range(0.9, 1.5))
	details.park_extras(r)
	for s in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		_bench(Vector3(c.x + s.x * 10.0 + s.y * 2.4, CURB_H, c.y + s.y * 10.0 + s.x * 2.4), _yaw_of(Vector3(s.y, 0, -s.x)))
		_lamp(Vector3(c.x + s.x * 16.0 - s.y * 2.2, CURB_H, c.y + s.y * 16.0 - s.x * 2.2), Vector3(s.y, 0, s.x), true)

# ------------------------------------------------------------ furniture ---
func _tree(p: Vector3, palm := false, s := 1.0, collide := true) -> void:
	s *= _rng.randf_range(0.85, 1.2)
	var yaw := _rng.randf() * TAU
	if palm:
		var th := 7.5 * s
		_batch("palm_trunk", _cyl_mesh(0.16, 0.24, 1.0, 8), mats.trunk, Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(1, th, 1)), p + Vector3(0, th * 0.5, 0)), 260.0)
		for k in 7:
			var a := TAU * k / 7.0 + yaw
			var b := Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, deg_to_rad(28.0)) * Basis.from_scale(Vector3(0.7, 0.08, 3.4) * s)
			_batch("palm_leaf", _box_mesh(), mats.foliage_palm, Transform3D(b, p + Vector3(0, th, 0) + Vector3(sin(a), -0.35, cos(a)) * 1.4 * s), 200.0)
	else:
		var th := 2.8 * s
		_batch("trunk", _cyl_mesh(0.12, 0.2, 1.0, 7), mats.trunk, Transform3D(Basis.from_scale(Vector3(s, th, s)), p + Vector3(0, th * 0.5, 0)), 260.0)
		var cr := 1.9 * s
		# v65: break the cloned-blob look — two greens, yaw-rotated offsets, jittered crowns
		var fm: Material = (mats.foliage if _rng.randf() < 0.5 else mats.foliage_palm)
		_batch("canopy", _sphere_mesh(1.0, 10), fm, Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(cr * 1.2, cr * 1.0, cr * 1.15)), p + Vector3(0, th + cr * 0.75, 0)), 260.0)
		var rot_y := Basis(Vector3.UP, yaw)
		var o1: Vector3 = rot_y * Vector3(cr * 0.55, 0, cr * 0.2)
		var o2: Vector3 = rot_y * Vector3(-cr * 0.5, 0, -cr * 0.3)
		var r1 := _rng.randf_range(0.8, 1.1)
		var r2 := _rng.randf_range(0.8, 1.1)
		var h1 := th + cr * 1.2 * _rng.randf_range(0.85, 1.1)
		var h2 := th + cr * 1.1 * _rng.randf_range(0.85, 1.1)
		_batch("canopy", _sphere_mesh(1.0, 10), fm, Transform3D(Basis.from_scale(Vector3.ONE * cr * 0.8 * r1), p + Vector3(o1.x, h1, o1.z)), 200.0)
		_batch("canopy", _sphere_mesh(1.0, 10), fm, Transform3D(Basis.from_scale(Vector3.ONE * cr * 0.75 * r2), p + Vector3(o2.x, h2, o2.z)), 200.0)
	_bbox("tree_pit", mats.soil, Vector3(1.4, 0.02, 1.4), p + Vector3(0, 0.012, 0), 0.0, 90.0, false)
	# v36: every tree is solid (some were ghosts you drove through)
	_col_cyl((0.26 if palm else 0.3) * s, 3.0, p + Vector3(0, 1.5, 0))

func _lamp(p: Vector3, toward_road: Vector3, with_light: bool) -> void:
	var yaw := _yaw_of(toward_road)
	_batch("lamp_pole", _cyl_mesh(0.07, 0.11, 8.0, 8), mats.dark_metal, Transform3D(Basis(), p + Vector3(0, 4.0, 0)), 300.0)
	_bbox("lamp_arm", mats.dark_metal, Vector3(0.08, 0.08, 1.8), p + Vector3(0, 7.9, 0) + toward_road * 0.9, yaw, 220.0)
	var head := p + Vector3(0, 7.8, 0) + toward_road * 1.75
	_bbox("lamp_head", mats.dark_metal, Vector3(0.38, 0.14, 0.7), head, yaw, 220.0)
	_bbox("lamp_bulb", lamp_mat, Vector3(0.3, 0.04, 0.58), head - Vector3(0, 0.08, 0), yaw, 400.0, false)
	_col_cyl(0.12, 8.0, p + Vector3(0, 4.0, 0))
	if with_light:
		var l := OmniLight3D.new()
		l.position = head - Vector3(0, 0.5, 0)
		l.omni_range = 18.0
		l.omni_attenuation = 1.2
		l.light_color = Color(1, 0.8, 0.55)
		l.distance_fade_enabled = true
		l.distance_fade_begin = 90.0
		l.distance_fade_length = 30.0
		l.visible = false
		add_child(l)
		lamp_lights.append(l)

func _bench(p: Vector3, yaw: float) -> void:
	_bbox("bench_seat", mats.wood, Vector3(1.8, 0.08, 0.45), p + Vector3(0, 0.45, 0), yaw, 70.0)
	var back := Basis(Vector3.UP, yaw)
	_bbox("bench_seat", mats.wood, Vector3(1.8, 0.4, 0.06), p + back * Vector3(0, 0.72, -0.22), yaw, 70.0)
	for s in [-0.75, 0.75]:
		_bbox("bench_leg", mats.dark_metal, Vector3(0.06, 0.45, 0.45), p + back * Vector3(s, 0.22, 0), yaw, 70.0)

func _bus_stop(p: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	_bbox("bus_roof", mats.metal, Vector3(4.2, 0.1, 1.6), p + Vector3(0, 2.6, 0), yaw, 150.0)
	_bbox("bus_glass", mats.glass, Vector3(4.0, 2.2, 0.04), p + b * Vector3(0, 1.3, -0.7), yaw, 150.0, false)
	for s in [-2.0, 2.0]:
		_bbox("bus_post", mats.dark_metal, Vector3(0.08, 2.6, 0.08), p + b * Vector3(s, 1.3, -0.7), yaw, 150.0)
	_bbox("bench_seat", mats.wood, Vector3(2.6, 0.08, 0.4), p + b * Vector3(0, 0.45, -0.45), yaw, 70.0)
	var lbl := _label("موقف أتوبيس  BUS", p + b * Vector3(0, 2.85, 0.0), 64, Color(1, 1, 1), yaw, false, 60.0)
	lbl.outline_size = 8
	lbl.outline_modulate = Color(0.05, 0.2, 0.5)
	_col_box(Vector3(4.2, 2.6, 0.2), p + b * Vector3(0, 1.3, -0.7), yaw)

# -------------------------------------------------------- traffic lights --
## Phase per intersection parity: axis "x" = traffic moving along x.
func signal_state(i: int, j: int, axis: String) -> String:
	var t := fposmod(_signal_time + (SIGNAL_OFFSET if (i + j) % 2 == 1 else 0.0), LIGHT_CYCLE)
	if axis == "x":
		if t < 12.0: return "g"
		if t < 15.0: return "y"
		return "r"
	if t < 15.0: return "r"
	if t < 27.0: return "g"
	if t < 30.0: return "y"
	return "r"

## v52: true inside an intersection box (between the stop lines).
func in_junction(p: Vector3) -> bool:
	var ix := false
	var iz := false
	for k in NB + 1:
		if absf(p.x - lines[k]) < hw(k) + 1.0: ix = true
		if absf(p.z - lines[k]) < hw(k) + 1.0: iz = true
	return ix and iz

## v52: seconds since this approach turned green (AI waits ~1.6 s so the
## junction clears of late amber runners -- the human "all red" moment).
func green_age(i: int, j: int, axis: String) -> float:
	var t := fposmod(_signal_time + (SIGNAL_OFFSET if (i + j) % 2 == 1 else 0.0), LIGHT_CYCLE)
	return t if axis == "x" else t - 15.0

func _build_signals() -> void:
	for i in NB + 1:
		for j in NB + 1:
			var I := Vector3(lines[i], 0, lines[j])
			for d in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
				# skip approaches that come from outside the grid
				if d.x > 0 and i == 0: continue
				if d.x < 0 and i == NB: continue
				if d.z > 0 and j == 0: continue
				if d.z < 0 and j == NB: continue
				var axis := "x" if absf(d.x) > 0.5 else "z"
				var along := hw(i) if axis == "x" else hw(j)
				var across := hw(j) if axis == "x" else hw(i)
				var r: Vector3 = d.cross(Vector3.UP)
				var pole: Vector3 = I - d * (along + 1.2) + r * (across + 0.9) + Vector3(0, CURB_H, 0)
				var arm_len := across * 0.8
				var yaw := _yaw_of(-d)
				_batch("sig_pole", _cyl_mesh(0.09, 0.12, 6.4, 8), mats.dark_metal, Transform3D(Basis(), pole + Vector3(0, 3.2, 0)), 300.0)
				_bbox("sig_arm", mats.dark_metal, Vector3(0.1, 0.1, arm_len), pole + Vector3(0, 6.2, 0) - r * (arm_len * 0.5), _yaw_of(r), 260.0)
				_col_cyl(0.14, 6.4, pole + Vector3(0, 3.2, 0))
				var p := (i + j) % 2
				for hp in [pole + Vector3(0, 5.6, 0) - r * (arm_len - 0.4), pole + Vector3(0, 3.0, 0) - r * 0.25]:
					_bbox("sig_box", mats.dark_metal, Vector3(0.38, 1.15, 0.3), hp, yaw, 260.0)
					var k := 0
					for c in ["r", "y", "g"]:
						var lp: Vector3 = hp + Vector3(0, 0.36 - k * 0.36, 0) - d * 0.16
						_batch("sig_%d%s%s" % [p, axis, c], _sphere_mesh(0.13, 10), _sig_mats["%d%s%s" % [p, axis, c]], Transform3D(Basis(), lp), 300.0, false)
						_bbox("sig_visor", mats.dark_metal, Vector3(0.34, 0.04, 0.22), lp + Vector3(0, 0.15, 0) - d * 0.1, yaw, 120.0, false)
						k += 1

func _process(dt: float) -> void:
	_signal_time += dt
	for p in 2:
		var i := p
		for axis in ["x", "z"]:
			var st := signal_state(i, 0, axis)
			for c in ["r", "y", "g"]:
				var e := 6.0 if st == c else 0.0
				var sm: StandardMaterial3D = _sig_mats["%d%s%s" % [p, axis, c]]
				if sm.emission_energy_multiplier != e:
					sm.emission_energy_multiplier = e

func _physics_process(_dt: float) -> void:
	if _main_ref == null:
		_main_ref = get_parent()
	var cars = _main_ref.get("traffic") if _main_ref else null
	if cars == null:
		return
	for c in cars:
		if not is_instance_valid(c) or not c.visible:
			continue
		_ai_signal(c)

## Stops AI cars at red/amber lights in front of them.
## v52: looks 48 m ahead and stores the distance to the stop line in the
## "red_light" meta so the driver brakes smoothly instead of slamming / sliding
## into the junction. Amber: go if it is too late to stop comfortably.
func _ai_signal(c: Node3D) -> void:
	var f: Vector3 = c.global_transform.basis.z
	var p: Vector3 = c.global_position
	var stop := false
	var stop_d := 0.0
	var near_d := 999.0
	var axis := "x" if absf(f.x) > absf(f.z) else "z"
	var s := signf(f.x) if axis == "x" else signf(f.z)
	var along_c := p.x if axis == "x" else p.z
	var across_c := p.z if axis == "x" else p.x
	var v: float = c.linear_velocity.length()
	var lj := -1
	for k in NB + 1:
		if absf(across_c - lines[k]) < hw(k) + 0.5:
			lj = k
	if lj >= 0:
		var best := 999.0
		var bk := -1
		for k in NB + 1:
			var dist := (lines[k] - along_c) * s - hw(k) - 4.4 - 2.4
			if dist > -0.5 and dist < 48.0 and dist < best:
				best = dist
				bk = k
		if bk >= 0:
			near_d = best
			var ii := bk if axis == "x" else lj
			var jj := lj if axis == "x" else bk
			var st := signal_state(ii, jj, axis)
			if st == "r":
				stop = true
			elif st == "y" and best > v * v / (2.0 * 5.5) + 1.5:
				stop = true
			elif st == "g" and green_age(ii, jj, axis) < 1.6 and best > 1.0:
				stop = true
			stop_d = best
	c.set_meta("near_jn", near_d)
	if stop:
		c.set_meta("red_light", stop_d)
	elif c.has_meta("red_light"):
		c.remove_meta("red_light")

# ----------------------------------------------------------- road signs ---
func _build_road_signs() -> void:
	for i in NB + 1:
		for j in NB + 1:
			var I := Vector3(lines[i], 0, lines[j])
			for d in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
				# exits that lead outside the grid have no road
				if d.x > 0 and i == NB: continue
				if d.x < 0 and i == 0: continue
				if d.z > 0 and j == NB: continue
				if d.z < 0 and j == 0: continue
				var axis := "x" if absf(d.x) > 0.5 else "z"
				var along := hw(i) if axis == "x" else hw(j)
				var across := hw(j) if axis == "x" else hw(i)
				var road_li := j if axis == "x" else i
				var r: Vector3 = d.cross(Vector3.UP)
				if (i * 3 + j * 5 + int(d.x * 2 + d.z)) % 2 == 0:
					var pos: Vector3 = I + d * (along + 14.0) + r * (across + 0.6) + Vector3(0, CURB_H, 0)
					var limit := 60 if is_avenue(road_li) else 40
					if Vector2i(i, j).distance_to(Vector2i(3, 3)) < 1.5 and not is_avenue(road_li):
						limit = 30
					_speed_sign(pos, _yaw_of(-d), limit)
	# street name plates at block corners
	for i in NB + 1:
		for j in NB + 1:
			if (i + j) % 2 != 0:
				continue
			var p := Vector3(lines[i] + hw(i) + 0.7, CURB_H, lines[j] + hw(j) + 0.7)
			if p.z > CANAL_Z - CANAL_HALF - 2 and p.z < CANAL_Z + CANAL_HALF + 2:
				continue
			if _blocked(p):
				continue
			_batch("name_pole", _cyl_mesh(0.05, 0.05, 3.6, 6), mats.metal, Transform3D(Basis(), p + Vector3(0, 1.8, 0)), 120.0)
			# v19: bilingual plates sized to their text (v18: fixed 1.8 m blue
			# boxes, Arabic only, long names ran off the plate edge). Each line
			# is a PhysSign with plate=true -> folded metal rim + 4 rivets, merged
			# into the per-chunk Signs_* kit meshes. Two arms: along x / along z.
			var nj := j % STREET_NAMES.size()
			var ni := i % STREET_NAMES.size()
			for arm in 2:
				var ar: String = "ش. %s" % STREET_NAMES[nj if arm == 0 else ni]
				var en: String = "%s St." % STREET_NAMES_EN[nj if arm == 0 else ni]
				var y0 := 3.32 if arm == 0 else 2.78
				for k in 2:
					var sgn := 1.0 if k == 0 else -1.0
					var off := Vector3(0, 0, 0.035 * sgn) if arm == 0 else Vector3(0.035 * sgn, 0, 0)
					var yw := PI * k + (0.0 if arm == 0 else PI * 0.5)
					var la := _label(ar, p + Vector3(0, y0 + 0.1, 0) + off, 40, Color(1, 1, 1), yw, false, 70.0)
					la.plate = true
					la.outline_modulate = Color(0.05, 0.22, 0.52)
					var le := _label(en, p + Vector3(0, y0 - 0.1, 0) + off, 30, Color(1, 1, 1), yw, false, 70.0)
					le.plate = true
					le.outline_modulate = Color(0.05, 0.22, 0.52)

func _speed_sign(p: Vector3, yaw: float, limit: int) -> void:
	v18.road_sign("speed", p, Basis(Vector3.UP, yaw) * Vector3(0, 0, 1), "", limit)

func _warning_sign(p: Vector3, yaw: float, text: String) -> void:
	v18.road_sign("bumps", p, Basis(Vector3.UP, yaw) * Vector3(0, 0, 1), text)

# ---------------------------------------------------------- speed bumps ---
func _build_speed_bumps() -> void:
	for i in NB + 1:
		if is_avenue(i):
			continue
		for j in NB:
			if (i + j) % 2 != 0 or j == CANAL_ROW:
				continue
			var z := (lines[j] + lines[j + 1]) * 0.5 - 18.0
			_bump(Vector3(lines[i], 0, z), Vector3(0, 0, 1), hw(i))
	for j in NB + 1:
		if is_avenue(j):
			continue
		for i in NB:
			if (i + j) % 2 != 1:
				continue
			var x := (lines[i] + lines[i + 1]) * 0.5 + 18.0
			_bump(Vector3(x, 0, lines[j]), Vector3(1, 0, 0), hw(j))

func _bump(p: Vector3, along: Vector3, half: float) -> void:
	var across := along.cross(Vector3.UP)
	var b := Basis(across, Vector3.UP, across.cross(Vector3.UP))
	# v59: Egyptian modular rubber bump (reference photos): 50cm modules,
	# alternating yellow/black, herringbone tread + bolt heads, 7cm tall,
	# 50cm deep with gentle ramps, curb to curb.
	var span := half * 2.0
	var meshes := _bump_meshes(span)
	var bm := _bump_mats()
	_batch("bump_y", meshes[0], bm[0], Transform3D(b, p), 160.0, false)
	_batch("bump_b", meshes[1], bm[1], Transform3D(b, p), 160.0, false)
	var cs := CollisionShape3D.new()
	var shp := BoxShape3D.new()
	shp.size = Vector3(span, 0.07, 0.5)
	cs.shape = shp
	cs.transform = Transform3D(b, p + Vector3(0, 0.035, 0))
	_col_bump.add_child(cs)
	for s in [-1.0, 1.0]:
		var sp: Vector3 = p + along * s * 22.0 - across * s * (half + 0.6) + Vector3(0, CURB_H, 0)
		_warning_sign(sp, _yaw_of(along * s), "مطب")

static var _bump_tread_tex: ImageTexture
static var _bump_mat_y: StandardMaterial3D
static var _bump_mat_b: StandardMaterial3D

static func _bump_tread() -> ImageTexture:
	if _bump_tread_tex:
		return _bump_tread_tex
	var img := Image.create(128, 128, false, Image.FORMAT_RGB8)
	for y in 128:
		for x in 128:
			var row := y >> 4
			var ph := x + (y & 15) if (row & 1) == 0 else x + 16 - (y & 15)
			var v := 0.62 if (ph & 15) < 3 else 1.0
			if x < 4 or x > 123 or y < 3 or y > 124:
				v = 0.35
			img.set_pixel(x, y, Color(v, v, v))
	for bp in [Vector2(32, 32), Vector2(96, 32), Vector2(32, 96), Vector2(96, 96)]:
		for dy in range(-5, 6):
			for dx in range(-5, 6):
				if dx * dx + dy * dy <= 25:
					img.set_pixel(int(bp.x) + dx, int(bp.y) + dy, Color(0.12, 0.12, 0.12))
	_bump_tread_tex = ImageTexture.create_from_image(img)
	return _bump_tread_tex

static func _bump_mats() -> Array:
	if _bump_mat_y == null:
		var tex := _bump_tread()
		_bump_mat_y = StandardMaterial3D.new()
		_bump_mat_y.albedo_color = Color(0.85, 0.66, 0.06)
		_bump_mat_y.albedo_texture = tex
		_bump_mat_y.roughness = 0.9
		_bump_mat_y.cull_mode = BaseMaterial3D.CULL_DISABLED
		_bump_mat_b = StandardMaterial3D.new()
		_bump_mat_b.albedo_color = Color(0.07, 0.07, 0.08)
		_bump_mat_b.albedo_texture = tex
		_bump_mat_b.roughness = 0.95
		_bump_mat_b.cull_mode = BaseMaterial3D.CULL_DISABLED
	return [_bump_mat_y, _bump_mat_b]

static func _bump_meshes(span: float) -> Array:
	# Trapezoid profile in the driving direction: 15cm ramp, 20cm plateau,
	# 15cm ramp, 7cm tall. Extruded per 50cm module along the crossing axis.
	var prof := [Vector2(-0.25, 0.0), Vector2(-0.10, 0.07), Vector2(0.10, 0.07), Vector2(0.25, 0.0)]
	var mw := 0.5
	var n := int(ceil(span / mw))
	var out := []
	for parity in 2:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in n:
			if i % 2 != parity:
				continue
			var x0 := -span * 0.5 + i * mw
			var x1 := minf(x0 + mw, span * 0.5)
			for s in 3:
				var a2: Vector2 = prof[s]
				var b2: Vector2 = prof[s + 1]
				var d := (b2 - a2).normalized()
				var nrm := Vector3(0, d.x, -d.y)
				var vs := [
					Vector3(x0, a2.y, a2.x), Vector3(x1, a2.y, a2.x),
					Vector3(x1, b2.y, b2.x), Vector3(x0, b2.y, b2.x),
				]
				var uvs := [
					Vector2(0, (a2.x + 0.25) * 2.0), Vector2((x1 - x0) / mw, (a2.x + 0.25) * 2.0),
					Vector2((x1 - x0) / mw, (b2.x + 0.25) * 2.0), Vector2(0, (b2.x + 0.25) * 2.0),
				]
				for tri in [[0, 1, 2], [0, 2, 3]]:
					for vi in tri:
						st.set_normal(nrm)
						st.set_uv(uvs[vi])
						st.add_vertex(vs[vi])
			# end caps on the outer ends of the whole bump
			if i == 0 or i == n - 1:
				var cx := x0 if i == 0 else x1
				for tri in [[0, 1, 2], [0, 2, 3]]:
					for vi in tri:
						st.set_normal(Vector3(-1 if i == 0 else 1, 0, 0))
						st.set_uv(Vector2((prof[vi].x + 0.25) * 2.0, prof[vi].y / 0.07))
						st.add_vertex(Vector3(cx, prof[vi].y, prof[vi].x))
		out.append(st.commit())
	return out

# --------------------------------------------------------- fuel station ---
func _build_gas_station() -> void:
	var c := Vector3(-30.0, 0.0, -30.0)
	var s := c + Vector3(-2.0, 0, -24.0)
	# all station geometry (canopy, pumps, market, workshop, car wash, tyres,
	# price totem, ARKAB Petroleum HQ) lives in city_details.gd
	details.gas_station()
	var sl := OmniLight3D.new()
	sl.position = s + Vector3(0, 2.5, 7.0)
	sl.omni_range = 10.0
	sl.light_color = Color(0.9, 0.95, 1.0)
	sl.visible = false
	add_child(sl)
	lamp_lights.append(sl)
	for k in 4:
		var gl := OmniLight3D.new()
		gl.position = c + Vector3(-9.0 + k * 6.0, 4.8, 0)
		gl.omni_range = 14.0
		gl.light_color = Color(0.95, 0.97, 1.0)
		gl.visible = false
		add_child(gl)
		lamp_lights.append(gl)
	var g := Vector3(-70.0, 0, -32.0)
	# trigger zones
	var fa := _zone(c, Vector3(28, 4, 14))
	var ga := _zone(g + Vector3(12.0, 0, 0), Vector3(8, 4, 18))
	fuel_areas.append(fa)
	garage_areas.append(ga)
	fuel_area = fa
	garage_area = ga
	# v18: the floating FUEL billboard is gone — lettering is on the canopy fascia

func _zone(c: Vector3, size: Vector3) -> Area3D:
	var a := Area3D.new()
	a.collision_mask = 2
	a.collision_layer = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	a.add_child(cs)
	a.position = c + Vector3(0, size.y * 0.5, 0)
	add_child(a)
	return a

# ------------------------------------------------------------ career lot --
func _build_lot(c: Vector3) -> void:
	lot_center = c
	_lot_floor = _plane(Vector2(BLOCK - 2, BLOCK - 2), c + Vector3(0, 0.0, 0), mats.asphalt_lot)
	# low curb ring with an entrance in the middle of each side
	for s in [-1.0, 1.0]:
		for e in [-1.0, 1.0]:
			_bbox("lot_curb", mats.curb, Vector3(BLOCK * 0.36, 0.16, 0.3), c + Vector3(e * BLOCK * 0.32, 0.08, s * (BLOCK * 0.5)))
			_bbox("lot_curb", mats.curb, Vector3(0.3, 0.16, BLOCK * 0.36), c + Vector3(s * (BLOCK * 0.5), 0.08, e * BLOCK * 0.32))
			_col_box(Vector3(BLOCK * 0.36, 0.16, 0.3), c + Vector3(e * BLOCK * 0.32, 0.08, s * (BLOCK * 0.5)))
			_col_box(Vector3(0.3, 0.16, BLOCK * 0.36), c + Vector3(s * (BLOCK * 0.5), 0.08, e * BLOCK * 0.32))
	var bay_w := 3.0
	for row in [-1.0, 1.0]:
		var zc: float = c.z + row * 11.5
		for k in 9:
			var x := c.x + (k - 4) * bay_w
			_bbox("lot_line", mats.paint, Vector3(0.14, 0.02, 5.6), Vector3(x - bay_w * 0.5, c.y + 0.02, zc), 0.0, 0.0, false)
			_bbox("lot_line", mats.paint, Vector3(3.0, 0.02, 0.14), Vector3(x, c.y + 0.02, zc + row * 2.8), 0.0, 0.0, false)
			var bb := Basis(Vector3.UP, 0.0 if row > 0 else PI)
			bays.append(Transform3D(bb, Vector3(x, c.y + 0.05, zc)))
		_bbox("lot_line", mats.paint, Vector3(0.14, 0.02, 5.6), Vector3(c.x + 4.5 * bay_w, c.y + 0.02, zc), 0.0, 0.0, false)
	for k in 4:
		var z := c.z + (k - 1.5) * 7.0
		bays.append(Transform3D(Basis(), Vector3(c.x - 17.5, c.y + 0.05, z)))
	for k in 5:
		_bbox("lot_yline", mats.yellow, Vector3(2.6, 0.02, 0.14), Vector3(c.x - 17.5, c.y + 0.02, c.z + (k - 2) * 7.0), 0.0, 0.0, false)
	var psign := _label("P", c + Vector3(0, 7.0, BLOCK * 0.5), 512, Color(1, 1, 1), 0.0, true, 0.0)
	psign.outline_size = 32
	psign.outline_modulate = Color(0.1, 0.35, 0.9)
	_batch("lot_pole", _cyl_mesh(0.12, 0.12, 6.0, 8), mats.metal, Transform3D(Basis(), c + Vector3(0, 3.0, BLOCK * 0.5 + 0.4)))
	for s in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var p := c + Vector3(s.x * (BLOCK * 0.5 + 1.5), 0.0, s.y * (BLOCK * 0.5 + 1.5))
		_lamp(p, Vector3(-s.x, 0, -s.y).normalized(), true)
	# landscaping around the lot inside the block
	var r := block_rect(LOT_BLOCK.x, LOT_BLOCK.y)
	for k in 16:
		var a := TAU * k / 16.0
		var p := c + Vector3(cos(a), 0, sin(a)) * 31.0
		if r.has_point(Vector2(p.x, p.z)) and absf(p.x - c.x) > 7.0 and absf(p.z - c.z) > 7.0:
			_tree(p + Vector3(0, 0.01, 0), k % 4 == 0)
	lot_area = _zone(c, Vector3(BLOCK - 6, 4, BLOCK - 6))

# ----------------------------------------------------------------- POIs ---
func _build_pois() -> void:
	for poi in WorldData.POIS:
		if not poi.has("face"):
			continue
		var face: Vector3 = poi.face
		var pos: Vector3 = poi.pos
		var front := pos - face * 2.2
		var yaw := _yaw_of(face)
		var poi_name: String = poi.ar
		_bbox("poi_sign", mats.brand if poi.kind == "food" else mats.wood, Vector3(7.0, 1.2, 0.2), front + Vector3(0, CURB_H + 4.6, 0) + face * 0.12, yaw, 160.0, false)
		var l := _label(poi_name, front + Vector3(0, CURB_H + 4.6, 0) + face * 0.25, 150, Color(1, 1, 1), yaw, false, 160.0)
		l.outline_size = 14
		l.outline_modulate = Color(0.25, 0.05, 0.0)
		# outdoor tables and parasols
		var side := face.cross(Vector3.UP)
		for k in [-2.0, 2.0]:
			var tp: Vector3 = pos + side * k * 1.6 - face * 0.6 + Vector3(0, CURB_H, 0)
			_batch("table", _cyl_mesh(0.45, 0.45, 0.05, 12), mats.white, Transform3D(Basis(), tp + Vector3(0, 0.75, 0)), 70.0)
			_batch("table_leg", _cyl_mesh(0.04, 0.04, 0.75, 6), mats.dark_metal, Transform3D(Basis(), tp + Vector3(0, 0.37, 0)), 70.0)
			_batch("parasol", _cyl_mesh(0.05, 1.3, 0.35, 12), mats.red if poi.kind == "food" else mats.brand, Transform3D(Basis(), tp + Vector3(0, 2.3, 0)), 90.0)
			_batch("table_leg", _cyl_mesh(0.03, 0.03, 2.2, 6), mats.dark_metal, Transform3D(Basis(), tp + Vector3(0, 1.1, 0)), 70.0)

# -------------------------------------------------------------- skyline ---
func _build_skyline() -> void:
	# outer districts: paved blocks on a real street grid (no towers on grass)
	details.outer_city()

func _build_perimeter() -> void:
	# outer sidewalks of the ring road + a hedge so players stay in the city
	var e := lines[NB] + hw(NB)
	var o := e + SW
	for s in [-1.0, 1.0]:
		for part in [[-o, CANAL_Z - CANAL_HALF], [CANAL_Z + CANAL_HALF, o]]:
			var a: float = part[0]
			var b: float = part[1]
			var seg_len := b - a
			_slab(Vector3(SW, CURB_H, seg_len), Vector3(s * (e + SW * 0.5), CURB_H * 0.5, (a + b) * 0.5), mats.paving_grey)
			_curb_line(Vector3(s * e, 0, a), Vector3(s * e, 0, b))
			_bbox("hedge", mats.foliage, Vector3(1.2, 1.3, seg_len), Vector3(s * (o - 0.6), CURB_H + 0.65, (a + b) * 0.5), 0.0, 0.0, false)
			_col_box(Vector3(1.2, 1.3, seg_len), Vector3(s * (o - 0.6), CURB_H + 0.65, (a + b) * 0.5))
			_col_box(Vector3(1.2, 3.0, seg_len), Vector3(s * (o - 0.6), 1.5, (a + b) * 0.5))
		if s < 0.0 and v48:
			# v48: the north side opens into the Sayeda Zeinab district
			v48.north_edge(e, o)
			continue
		_slab(Vector3(o * 2.0, CURB_H, SW), Vector3(0, CURB_H * 0.5, s * (e + SW * 0.5)), mats.paving_grey)
		_curb_line(Vector3(-e, 0, s * e), Vector3(e, 0, s * e))
		_bbox("hedge", mats.foliage, Vector3(o * 2.0, 1.3, 1.2), Vector3(0, CURB_H + 0.65, s * (o - 0.6)), 0.0, 0.0, false)
		_col_box(Vector3(o * 2.0, 1.3, 1.2), Vector3(0, CURB_H + 0.65, s * (o - 0.6)))
		_col_box(Vector3(o * 2.0, 3.0, 1.2), Vector3(0, 1.5, s * (o - 0.6)))
	# canal railings beyond the ring road
	for s in [-1.0, 1.0]:
		for z in [CANAL_Z - CANAL_HALF + 0.3, CANAL_Z + CANAL_HALF - 0.3]:
			_railing(Vector3(s * (e + SW + 0.2), CURB_H, z), Vector3(s * 330.0, CURB_H, z))

# --------------------------------------------------------- parked cars ---
func _build_parked_cars() -> void:
	var ids := ["corolla", "fusion", "mustang", "c8", "gtr35", "centenario"]
	var n := 0
	for i in [1, 2, 4, 5]:
		for j in NB:
			if j == CANAL_ROW or (i + j) % 3 != 0:
				continue
			var z := (lines[j] + lines[j + 1]) * 0.5 + 4.0
			var side := 1.0 if (i + j) % 2 == 0 else -1.0
			_parked_car(ids[n % ids.size()], Vector3(lines[i] + side * 4.75, 0.0, z), 0.0 if side < 0.0 else PI)
			n += 1
	for j in [1, 2, 5]:
		for i in NB:
			if (i + j) % 3 != 1:
				continue
			var x := (lines[i] + lines[i + 1]) * 0.5 - 4.0
			var side := 1.0 if (i + j) % 2 == 0 else -1.0
			_parked_car(ids[n % ids.size()], Vector3(x, 0.0, lines[j] + side * 4.75), PI * 0.5 if side > 0.0 else -PI * 0.5)
			n += 1

func _aabb_of(root: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		if m.mesh == null:
			continue
		var bb: AABB = m.global_transform * m.get_aabb()
		if first:
			out = bb
			first = false
		else:
			out = out.merge(bb)
	return out

## Runtime tweaks of a baked lite car (also re-applied after loading the
## baked city, because instanced sub-scenes are saved without them).
func _setup_parked_lite(lite: Node3D) -> void:
	var st := lite.get_node_or_null("Steer")
	if st:
		st.free()
	var body: GeometryInstance3D = lite.get_node("Body")
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pivots := []
	for k in 4:
		var w := lite.get_node_or_null("W%d" % k)
		if w:
			pivots.append(w)
	var proxy: GeometryInstance3D = lite.get_node_or_null("Proxy")
	Car.apply_hlod([body], pivots, proxy)
	if proxy:
		proxy.visibility_range_end = 180.0

func _parked_car(id: String, p: Vector3, yaw: float) -> void:
	var prof: Dictionary = Save.CARS[id]
	var lite_ps: PackedScene = Car.lite_scene(id)
	if lite_ps:
		# baked light model: body + 4 wheels, no shadows, distance-culled
		var lite: Node3D = lite_ps.instantiate()
		lite.transform = Transform3D(Basis(Vector3.UP, yaw), p)
		add_child(lite)
		_setup_parked_lite(lite)
		var ab: AABB = lite.get_meta("body_aabb")
		_col_box(Vector3(ab.size.x * 0.95, ab.size.y * 0.8, ab.size.z * 0.95), p + Vector3(0, ab.size.y * 0.45, 0), yaw)
		return
	var raw: Node3D = (load(prof.model) as PackedScene).instantiate()
	var holder := Node3D.new()
	add_child(holder)
	holder.add_child(raw)
	var a := _aabb_of(holder)
	var y := float(prof.get("yaw", 0.0))
	if a.size.x > a.size.z:
		y += PI * 0.5
	raw.rotation.y = y
	a = _aabb_of(holder)
	var k := float(prof.get("len", 4.6)) / maxf(a.size.z, 0.01)
	raw.scale *= k
	raw.position *= k
	a = _aabb_of(holder)
	var c := a.get_center()
	raw.position -= Vector3(c.x, a.position.y, c.z)
	holder.transform = Transform3D(Basis(Vector3.UP, yaw), p)
	for mi in raw.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).visibility_range_end = 160.0
	_col_box(Vector3(a.size.x * 0.95, a.size.y * 0.8, a.size.z * 0.95), p + Vector3(0, a.size.y * 0.45, 0), yaw)

# ------------------------------------------------------------- traffic ---
func _build_traffic_paths() -> void:
	var rects := [
		[0, 6, 0, 6], [0, 3, 0, 3], [3, 6, 3, 6], [3, 6, 0, 3], [0, 3, 3, 6],
		[1, 5, 1, 5], [0, 6, 2, 4], [2, 4, 0, 6], [1, 3, 1, 4], [3, 5, 2, 6],
	]
	for r in rects:
		traffic_paths.append(_loop(r[0], r[1], r[2], r[3]))
		traffic_lanes.append(_last_lanes)
	# v27: two-way traffic — the same loops driven the other way round
	for r in rects:
		traffic_paths.append(loop_ccw(r[0], r[1], r[2], r[3]))
		traffic_lanes.append(_last_lanes)

## v52 lane geometry relative to the path line: avenues have two lanes per
## direction (centres 1.95 m and 5.8 m from the centre line, path at 5.3 m);
## streets one moving lane + parking (path at the lane centre).
func _lane_pair(li: int) -> Vector2:
	return Vector2(-3.35, 0.45) if is_avenue(li) else Vector2.ZERO

var _last_lanes := PackedVector2Array()

func loop_ccw(i0: int, i1: int, j0: int, j1: int) -> PackedVector3Array:
	return _loop_pts([Vector2i(i0, j0), Vector2i(i0, j1), Vector2i(i1, j1), Vector2i(i1, j0)])

## Clockwise loop (seen from above, +x right, +z down) on the right-hand lane.
func _loop(i0: int, i1: int, j0: int, j1: int) -> PackedVector3Array:
	return _loop_pts([Vector2i(i0, j0), Vector2i(i1, j0), Vector2i(i1, j1), Vector2i(i0, j1)])

## Right-hand-lane loop through the given intersections (turns either way).
func _loop_pts(corners: Array) -> PackedVector3Array:
	var pts := PackedVector3Array()
	_last_lanes = PackedVector2Array()
	for k in 4:
		var a: Vector2i = corners[k]
		var b: Vector2i = corners[(k + 1) % 4]
		var pa := Vector3(lines[a.x], 0, lines[a.y])
		var pb := Vector3(lines[b.x], 0, lines[b.y])
		var d := (pb - pa).normalized()
		var right := d.cross(Vector3.UP)
		var li := a.y if absf(d.x) > 0.5 else a.x
		var off := 5.3 if is_avenue(li) else 1.8
		var L := pa.distance_to(pb)
		var r0 := 9.0
		var t := r0
		var seg0 := _last_lanes.size()
		while t < L - r0:
			pts.append(pa + d * t + right * off)
			_last_lanes.append(_lane_pair(li))
			t += 9.0
		# v52: merge into the path lane on the last 18 m before the corner
		var nb: Vector2i = corners[(k + 2) % 4]
		var li_next := b.y if absf((Vector3(lines[nb.x], 0, lines[nb.y]) - pb).x) > 0.5 else b.x
		# (every corner is taken single file from the path lane -- side-by-side
		# turning was the main source of junction scrapes)
		for q in range(maxi(seg0, _last_lanes.size() - 2), _last_lanes.size()):
			_last_lanes[q] = Vector2.ZERO
		# ...and split again only once clear of the junction
		if _last_lanes.size() > seg0:
			_last_lanes[seg0] = Vector2.ZERO
		var pn := Vector3(lines[nb.x], 0, lines[nb.y])
		var d2 := (pn - pb).normalized()
		var right2 := d2.cross(Vector3.UP)
		var li2 := b.y if absf(d2.x) > 0.5 else b.x
		var off2 := 5.3 if is_avenue(li2) else 1.8
		var p_in := pb - d * r0 + right * off
		var p_out := pb + d2 * r0 + right2 * off2
		var ctrl := pb + right * off + right2 * off2
		for s in [0.25, 0.5, 0.75]:
			var q := p_in.lerp(ctrl, s).lerp(ctrl.lerp(p_out, s), s)
			pts.append(q)
			_last_lanes.append(Vector2.ZERO)
	return pts

# --------------------------------------------------------- road grid ----
func _drivable_image() -> Image:
	var img := Image.create(WorldData.GRID_W, WorldData.GRID_H, false, Image.FORMAT_L8)
	img.fill(Color(0, 0, 0))
	for r in road_rects + flat_rects:
		var a := world_to_cell(Vector3(r.position.x, 0, r.position.y))
		var b := world_to_cell(Vector3(r.end.x, 0, r.end.y))
		img.fill_rect(Rect2i(a, b - a + Vector2i.ONE), Color(1, 1, 1))
	return img

## Drivable-surface grid (2 m cells) used for GPS routing and teleport snapping.
func _build_road_grid() -> void:
	var img := _drivable_image()
	road_grid = AStarGrid2D.new()
	road_grid.region = Rect2i(0, 0, WorldData.GRID_W, WorldData.GRID_H)
	road_grid.cell_size = Vector2(WorldData.CELL, WorldData.CELL)
	road_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	road_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	road_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	road_grid.update()
	for j in WorldData.GRID_H:
		for i in WorldData.GRID_W:
			if img.get_pixel(i, j).r < 0.5:
				road_grid.set_point_solid(Vector2i(i, j), true)

func _build_map_texture() -> void:
	var px := 2
	var W := int(WorldData.MAP_SIZE.x) * px
	var H := int(WorldData.MAP_SIZE.y) * px
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.17, 0.27, 0.15))
	var to_px := func(r: Rect2) -> Rect2i:
		var a := Vector2i(int((r.position.x - WorldData.MAP_MIN.x) * px), int((r.position.y - WorldData.MAP_MIN.y) * px))
		var b := Vector2i(int((r.end.x - WorldData.MAP_MIN.x) * px), int((r.end.y - WorldData.MAP_MIN.y) * px))
		return Rect2i(a, Vector2i(maxi(b.x - a.x, 1), maxi(b.y - a.y, 1)))
	img.fill_rect(to_px.call(Rect2(-700, CANAL_Z - CANAL_HALF, 1400, CANAL_HALF * 2.0)), Color(0.12, 0.32, 0.42))
	for bz in NB:
		for bx in NB:
			if bz == CANAL_ROW:
				continue
			img.fill_rect(to_px.call(block_rect(bx, bz)), Color(0.62, 0.6, 0.56))
	for r in _park_rects:
		img.fill_rect(to_px.call(r), Color(0.25, 0.45, 0.22))
	for r in flat_rects:
		img.fill_rect(to_px.call(r), Color(0.3, 0.3, 0.32))
	for mr in details.map_rects:
		img.fill_rect(to_px.call(mr.rect), mr.col)
	for r in _bld_rects:
		img.fill_rect(to_px.call(r.grow(-0.4)), Color(0.78, 0.72, 0.62))
	for r in road_rects:
		img.fill_rect(to_px.call(r), Color(0.2, 0.2, 0.22))
	# centre lines
	for i in NB + 1:
		var c := Color(0.9, 0.75, 0.2) if is_avenue(i) else Color(0.55, 0.55, 0.55)
		img.fill_rect(to_px.call(Rect2(lines[i] - 0.4, lines[0], 0.8, lines[NB] - lines[0])), c)
		img.fill_rect(to_px.call(Rect2(lines[0], lines[i] - 0.4, lines[NB] - lines[0], 0.8)), c)
	map_texture = ImageTexture.create_from_image(img)

func world_to_cell(p: Vector3) -> Vector2i:
	return Vector2i(int(floor((p.x - WorldData.GRID_ORIGIN.x) / WorldData.CELL)), int(floor((p.z - WorldData.GRID_ORIGIN.y) / WorldData.CELL)))

func cell_to_world(c: Vector2i) -> Vector3:
	return Vector3(WorldData.GRID_ORIGIN.x + (c.x + 0.5) * WorldData.CELL, 0.0, WorldData.GRID_ORIGIN.y + (c.y + 0.5) * WorldData.CELL)

func is_road_cell(c: Vector2i) -> bool:
	return road_grid.is_in_boundsv(c) and not road_grid.is_point_solid(c)

## Nearest drivable cell to a world point (spiral search up to max_r cells).
func nearest_road_cell(p: Vector3, max_r := 80) -> Vector2i:
	var c := world_to_cell(p)
	if is_road_cell(c):
		return c
	for r in range(1, max_r):
		var best := Vector2i(-1, -1)
		var bd := INF
		for dx in range(-r, r + 1):
			for dz in [-r, r]:
				for q in [Vector2i(c.x + dx, c.y + dz), Vector2i(c.x + dz, c.y + dx)]:
					if is_road_cell(q):
						var d := Vector2(q - c).length()
						if d < bd:
							bd = d
							best = q
		if best.x >= 0:
			return best
	return Vector2i(-1, -1)

## Ground height under a point (ray cast against the world), or NAN.
func ground_y(x: float, z: float, exclude: Array = []) -> float:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 400, z), Vector3(x, -50, z), 1)
	var ex: Array[RID] = []
	for r in exclude:
		ex.append(r)
	q.exclude = ex
	var r := space.intersect_ray(q)
	return float(r.position.y) if r else NAN

## Road cells -> world polyline, simplified.
func route(from: Vector3, to: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	var a := nearest_road_cell(from)
	var b := nearest_road_cell(to)
	if a.x < 0 or b.x < 0:
		return out
	var ids := road_grid.get_id_path(a, b)
	var step := 0
	for c in ids:
		if step % 2 == 0 or c == ids[ids.size() - 1]:
			out.append(cell_to_world(c))
		step += 1
	return out

## Direction of the road at a cell (principal axis of nearby road cells).
func road_yaw(c: Vector2i, toward: Vector3) -> float:
	var sxx := 0.0
	var szz := 0.0
	var sxz := 0.0
	for dx in range(-5, 6):
		for dz in range(-5, 6):
			var q := Vector2i(c.x + dx, c.y + dz)
			if is_road_cell(q):
				sxx += dx * dx
				szz += dz * dz
				sxz += dx * dz
	var ang := 0.5 * atan2(2.0 * sxz, sxx - szz)
	var dir := Vector3(cos(ang), 0, sin(ang))
	var w := cell_to_world(c)
	if dir.dot(toward - w) < 0.0:
		dir = -dir
	return atan2(dir.x, dir.z)

# ------------------------------------------------------------- showroom --
func _build_showroom() -> void:
	var floor_m := _mat(Color(0.12, 0.12, 0.14), 0.25, 0.4)
	_slab(Vector3(40, 1, 40), SHOWROOM + Vector3(0, -0.5, 0), floor_m)
	var disc := CylinderMesh.new()
	disc.top_radius = 4.0
	disc.bottom_radius = 4.0
	disc.height = 0.1
	var mi := MeshInstance3D.new()
	mi.mesh = disc
	mi.material_override = _mat(Color(0.3, 0.3, 0.32), 0.3, 0.7)
	mi.position = SHOWROOM + Vector3(0, 0.05, 0)
	add_child(mi)
	_slab(Vector3(40, 12, 1), SHOWROOM + Vector3(0, 6, -12), _mat(Color(0.18, 0.18, 0.2), 0.8), false)
	for x in [-6.0, 0.0, 6.0]:
		var l := SpotLight3D.new()
		l.position = SHOWROOM + Vector3(x, 8, 4)
		l.rotation_degrees = Vector3(-60, 0, 0)
		l.spot_range = 20
		l.spot_angle = 35
		l.light_energy = 3.0
		l.distance_fade_enabled = true
		l.distance_fade_begin = 50.0
		l.distance_fade_length = 15.0
		add_child(l)

# ------------------------------------------------------------- missions --
func clear_mission_props() -> void:
	for n in _mission_props:
		if is_instance_valid(n):
			n.queue_free()
	_mission_props.clear()

## Parked cars in occupied bays are frozen copies of the game's own cars.
const PARKED_IDS := ["corolla", "fusion", "mustang", "c8", "gtr35", "centenario"]

func setup_mission(target_bay: int, occupied: Array, cones: bool) -> void:
	clear_mission_props()
	for b in occupied:
		var xf: Transform3D = bays[b]
		var yaw := xf.basis.get_euler().y + (PI if _rng.randf() < 0.5 else 0.0)
		var c := Car.new()
		c.setup(PARKED_IDS[_rng.randi() % PARKED_IDS.size()], {"paint": _rng.randi() % Save.PAINTS.size()}, false)
		c.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
		c.freeze = true
		c.collision_layer = 1
		add_child(c)
		c.global_transform = Transform3D(Basis(Vector3.UP, yaw), xf.origin + Vector3.UP * 0.02)
		c.process_mode = Node.PROCESS_MODE_DISABLED
		_mission_props.append(c)
	if cones:
		var t: Transform3D = bays[target_bay]
		for s in [Vector3(-1.7, 0, -3.2), Vector3(1.7, 0, -3.2)]:
			_mission_props.append(_cone(t * s))

func _cone(p: Vector3) -> Node3D:
	var sb := StaticBody3D.new()
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.04
	cm.bottom_radius = 0.22
	cm.height = 0.75
	mi.mesh = cm
	mi.material_override = _mat(Color(1.0, 0.45, 0.05), 0.6)
	mi.position.y = 0.375
	sb.add_child(mi)
	var cs := CollisionShape3D.new()
	var shp := CylinderShape3D.new()
	shp.radius = 0.2
	shp.height = 0.75
	cs.shape = shp
	cs.position.y = 0.375
	sb.add_child(cs)
	sb.position = p
	add_child(sb)
	return sb

# ------------------------------------------------------------ baking ----
## v17: the whole generated city is saved once by tools/bake_city.gd into
## assets/city/city_baked.scn. The script state the game needs at runtime is
## stored as metadata on the root; _ready() restores it instead of rebuilding.
const _BAKE_SKIP := ["_rng", "road_grid", "_main_ref", "_xf", "_merge", "_vc_cache", "_colored_cache",
	"_canon", "_plain", "_bld_specs", "_mission_props", "_signal_time", "_night_f", "v18", "v47", "v48", "_signs"]

var _pack_seen := {}
func bake_state() -> Dictionary:
	_pack_seen.clear()
	return {"city": _pack_props(self, _BAKE_SKIP + ["_pack_seen"]), "version": 18}

func _pack_props(o: Object, skip: Array) -> Dictionary:
	var out := {}
	for pr in o.get_script().get_script_property_list():
		var nm: String = pr.name
		if nm in skip or not (int(pr.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE):
			continue
		if nm == "lamp_budget" or nm == "_material":
			continue
		out[nm] = _pack(o.get(nm))
	return out

func _pack(val):
	match typeof(val):
		TYPE_OBJECT:
			if val == null or not is_instance_valid(val):
				return null
			if val is Node:
				return {"__np": get_path_to(val)}
			if val is Resource:
				return val
			if val is RefCounted and val.get_script() != null:
				if _pack_seen.has(val):
					push_warning("bake: shared object skipped %s" % val)
					return null
				_pack_seen[val] = true
				return {"__obj": (val.get_script() as Script).resource_path, "p": _pack_props(val, ["rng", "chunks"])}
			return null
		TYPE_ARRAY:
			var a := []
			for x in val:
				a.append(_pack(x))
			return a
		TYPE_DICTIONARY:
			var d := {}
			for kk in val:
				if typeof(kk) == TYPE_STRING and kk == "units":
					continue   # building spec -> its units -> spec ... (cycle)
				d[kk] = _pack(val[kk])
			return d
	return val

func _unpack(val):
	match typeof(val):
		TYPE_DICTIONARY:
			if val.has("__np"):
				return get_node_or_null(val.__np)
			if val.has("__obj"):
				var o: Object = load(val.__obj).new()
				_unpack_props(o, val.p)
				return o
			var d := {}
			for kk in val:
				d[kk] = _unpack(val[kk])
			return d
		TYPE_ARRAY:
			var a := []
			for x in val:
				a.append(_unpack(x))
			return a
	return val

func _unpack_props(o: Object, props: Dictionary) -> void:
	for nm in props:
		var v = _unpack(props[nm])
		var cur = o.get(nm)
		if cur is Array and (cur as Array).is_typed() and v is Array:
			(cur as Array).assign(v)
		elif cur is Dictionary and v is Dictionary:
			(cur as Dictionary).merge(v, true)
		else:
			o.set(nm, v)

func _restore_baked() -> void:
	var st: Dictionary = get_meta("bake_state")
	_unpack_props(self, st.city)
	remove_meta("bake_state")
	# v19: adopt the baked kit ShaderMaterial as THE shared kit material, so
	# anything built at runtime (Kit.material()) batches with the baked
	# landmarks and set_night() drives one instance instead of two.
	var fs := get_node_or_null("FireStationV18") as MeshInstance3D
	if fs and fs.material_override is ShaderMaterial:
		KitScript._material = fs.material_override
		mats["kit"] = fs.material_override
	if details: details.C = self
	if landmarks: landmarks.C = self
	if shops: shops.city = self
	for ch in get_children():
		if ch.scene_file_path != "" and ch.has_meta("body_aabb") and ch.get_node_or_null("Body"):
			_setup_parked_lite(ch)
		elif ch.get_class() == "Node3D" and ch.get_child_count() == 1 and ch.get_child(0).scene_file_path != "":
			for mi in ch.get_child(0).find_children("*", "MeshInstance3D", true, false):
				(mi as MeshInstance3D).visibility_range_end = 160.0
	# v52: traffic routes + lane data are cheap -- always rebuild them so an
	# older bake can never leave the lanes missing / out of sync
	if traffic_lanes.size() != traffic_paths.size() or traffic_paths.is_empty():
		traffic_paths.clear()
		traffic_lanes.clear()
		_build_traffic_paths()
	_build_road_grid()
	set_night(_night_f)


## v36: true when p is on the carriageway inside the street grid (outside
## every block footprint incl. sidewalk). Used to keep sign poles off roads.
func on_carriageway(p: Vector3) -> bool:
	if p.x < lines[0] - hw(0) or p.x > lines[NB] + hw(NB) or p.z < lines[0] - hw(0) or p.z > lines[NB] + hw(NB):
		return false
	var bx := clampi(int(floor((p.x - lines[0]) / PITCH)), 0, NB - 1)
	var bz := clampi(int(floor((p.z - lines[0]) / PITCH)), 0, NB - 1)
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			var ix: int = bx + dx
			var iz: int = bz + dz
			if ix < 0 or iz < 0 or ix >= NB or iz >= NB: continue
			if block_rect(ix, iz).grow(0.05).has_point(Vector2(p.x, p.z)):
				return false
	return true

## Moves p onto the nearest sidewalk (0.6 m in from the kerb) if it sits on
## the road; returns Vector3.INF when no sidewalk is close (skip the sign).
func to_sidewalk(p: Vector3) -> Vector3:
	if not on_carriageway(p):
		return p
	var best := Vector3.INF
	var bd := 7.0
	for ix in NB:
		for iz in NB:
			var r := block_rect(ix, iz).grow(-0.6)
			var q := Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.z, r.position.y, r.end.y))
			var d := q.distance_to(Vector2(p.x, p.z))
			if d < bd:
				bd = d
				best = Vector3(q.x, p.y, q.y)
	return best
