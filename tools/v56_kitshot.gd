extends Node3D
const Kit := preload("res://scripts/city_kit.gd")
const HolyKit := preload("res://scripts/holy_kit.gd")
## v56 dev: render one generated landmark standalone, 3 angles.
## godot --path . tools/v56_kitshot.gd -- --what=mosque --out=/tmp/shots/mosque
var _col: StaticBody3D

# ---- mock-city surface so shops.gd can build standalone ----
var mats := {}
var _noise_a: NoiseTexture2D
var _noise_b: NoiseTexture2D

func _std(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.8
	return m

func _noise_tex(freq: float, octaves: int, size: int, seedv: int) -> NoiseTexture2D:
	var nt := NoiseTexture2D.new()
	nt.width = size
	nt.height = size
	nt.seamless = true
	var fn := FastNoiseLite.new()
	fn.seed = seedv
	fn.frequency = freq
	fn.fractal_octaves = octaves
	nt.noise = fn
	return nt

func _batch(_key: String, mesh: Mesh, mat: Material, xf: Transform3D, _vis_end := 0.0, _shadow := true) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	if mat: mi.material_override = mat
	mi.transform = xf
	add_child(mi)

func _bbox(key: String, mat: Material, size: Vector3, pos: Vector3, yaw := 0.0, vis := 0.0, shadow := true) -> void:
	var b := Basis(Vector3.UP, yaw) * Basis.from_scale(size)
	_batch(key, _box_mesh(), mat, Transform3D(b, pos), vis, shadow)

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

func _street() -> Vector3:
	mats["building"] = _std(Color(0.78, 0.72, 0.62))
	mats["concrete"] = _std(Color(0.55, 0.55, 0.53))
	_noise_a = _noise_tex(0.06, 4, 256, 3)
	_noise_b = _noise_tex(0.012, 5, 256, 11)
	var S = load("res://scripts/shops.gd").new()
	var specs := []
	var x := 4000.0   # far from real POIs so nothing reads as poi-adjacent
	for w in [14.0, 10.0, 16.0, 11.0]:
		var d := 12.0
		var yaw := 0.0
		specs.append({"num": specs.size(), "pos": Vector3(x + w * 0.5, 0, -d * 0.5), "size": Vector3(w, 16.0, d), "h": 16.0, "d": d, "w": w, "front": Vector3(0, 0, 1), "fpos": Vector3(x + w * 0.5, 0, 0), "yaw": yaw, "right": Basis(Vector3.UP, yaw) * Vector3.RIGHT})
		x += w + 0.4
	S.build(self, specs)
	return Vector3(4000.0 + (x - 4000.0) * 0.5, 0, 0)

## city.gd helpers the landmark generators call into
func _col_cyl(r: float, h: float, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var s := CylinderShape3D.new()
	s.radius = r
	s.height = h
	cs.shape = s
	cs.position = pos
	_col.add_child(cs)

func _col_box(size: Vector3, pos: Vector3, yaw := 0.0) -> void:
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	cs.shape = s
	cs.position = pos
	cs.rotation.y = yaw
	_col.add_child(cs)

func _label(text: String, pos: Vector3, size: int, col: Color, yaw := 0.0, billboard := false, vis := 90.0) -> RefCounted:
	var l: RefCounted = load("res://scripts/phys_sign.gd").new()
	l.text = text
	l.font_size = size
	l.modulate = col
	l.position = pos
	l.rotation = Vector3(0, yaw, 0)
	# realize as simple raised text so standalone shots show the signage
	var mi := MeshInstance3D.new()
	var tm := TextMesh.new()
	tm.text = text
	tm.font = load("res://assets/fonts/Almarai-Bold.ttf")
	tm.font_size = size
	tm.pixel_size = 0.005   # match the in-game PhysSign scale exactly
	tm.depth = 0.02
	mi.mesh = tm
	# truthfully preview the baked letter colour (game bakes it per-vertex)
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.45
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 0.35 * 0.6
	mi.material_override = m
	mi.position = pos
	mi.rotation.y = yaw
	add_child(mi)
	return l

func _ready() -> void:
	_col = StaticBody3D.new()
	_col.name = "_col"
	add_child(_col)
	var what := "mosque"
	var out := "/tmp/shots/kit"
	var W := 34.0
	var D := 26.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--what="): what = a.substr(7)
		elif a.begins_with("--out="): out = a.substr(6)
		elif a.begins_with("--w="): W = float(a.substr(4))
		elif a.begins_with("--d="): D = float(a.substr(4))
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	_street_c = _build(what, W, D)
	# ground
	var g := MeshInstance3D.new()
	var gm := PlaneMesh.new()
	gm.size = Vector2(400, 400)
	g.mesh = gm
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.35, 0.34, 0.33)
	g.material_override = gmat
	add_child(g)
	# environment + sun (approximate the game's day look)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var psm := ProceduralSkyMaterial.new()
	psm.sky_horizon_color = Color(0.75, 0.78, 0.85)
	psm.ground_horizon_color = Color(0.75, 0.78, 0.85)
	sky.sky_material = psm
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.6
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -30, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 200.0
	add_child(sun)
	var cam := Camera3D.new()
	add_child(cam)
	cam.current = true
	cam.fov = 50
	var dist := maxf(W, D) * 1.35
	var views := [
		[Vector3(dist * 0.7, dist * 0.45, dist * 0.9), Vector3(0, 6, 0)],
		[Vector3(0, dist * 0.35, dist * 1.15), Vector3(0, 5, 0)],
		[Vector3(-dist * 0.85, dist * 0.5, -dist * 0.7), Vector3(0, 7, 0)],
	]
	if what == "street":
		var cx: float = _street_c.x
		views = [
			[Vector3(cx, 3.2, 13.5), Vector3(cx, 2.2, 0)],
			[Vector3(cx - 16, 4.5, 11.0), Vector3(cx + 2, 2.4, 0)],
			[Vector3(cx - 9, 2.2, 6.5), Vector3(cx - 12, 2.2, 0)],
		]
	elif what == "signs":
		var cx3: float = _street_c.x
		views = [
			[Vector3(cx3, 2.3, 9.0), Vector3(cx3, 1.9, 0)],
			[Vector3(cx3 - 8.5, 2.3, 6.0), Vector3(cx3 - 9, 2.0, 0)],
			[Vector3(cx3 + 4.5, 2.4, 6.5), Vector3(cx3 + 5.5, 1.9, 0)],
		]
	elif what == "carts":
		var cx2: float = _street_c.x
		views = [
			[Vector3(cx2, 2.4, 10.5), Vector3(cx2, 1.2, 0)],
			[Vector3(cx2 - 7, 3.2, 7.5), Vector3(cx2 + 1, 1.1, 0)],
			[Vector3(cx2 + 0.3, 1.9, 4.2), Vector3(cx2 + 0.3, 1.25, 0)],
		]
	var i := 0
	for v in views:
		cam.position = v[0]
		cam.look_at(v[1], Vector3.UP)
		for k in 10: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("%s_%d.png" % [out, i])
		i += 1
	print("SHOTS DONE ", out)
	get_tree().quit()

var _street_c := Vector3.ZERO

# --- city stubs used by landmarks street-kit builders in "signs" shots
const CURB_H := 0.15
const STREET_NAMES := ["التحرير", "رمسيس"]
const STREET_NAMES_EN := ["Tahrir", "Ramses"]
func hw(_i: int) -> float: return 6.0
func _in_canal(_p: Vector3) -> bool: return false
func _blocked(_p: Vector3) -> bool: return false

func _build(what: String, W: float, D: float) -> Vector3:
	var L = load("res://scripts/landmarks.gd").new()
	L.setup(self)
	var L18 = load("res://scripts/landmarks_v18.gd").new()
	if L18.has_method("setup"): L18.setup(self)
	match what:
		"signs":
			var d := Vector3(0, 0, -1)
			L._stop_sign(Vector3(-11, 0, 0), d)
			L._yield_sign(Vector3(-8.5, 0, 0), d)
			L._speed_limit(Vector3(-6, 0, 0), d, 60)
			L._warning_sign(Vector3(-3.5, 0, 0), d, "bump")
			L._warning_sign(Vector3(-1, 0, 0), d, "pedestrian")
			L._warning_sign(Vector3(1.5, 0, 0), d, "crossroads")
			L._warning_sign(Vector3(4, 0, 0), d, "bend")
			L._no_parking(Vector3(6.5, CURB_H, 0), Vector3(0, 0, 1))
			L._street_name_sign(Vector3(19.1, 0, 7.6), 0, 0)
			L.flush_chunks()
			return Vector3(0.4, 0, 0)
		"street":
			return _street()
		"carts":
			var E = load("res://scripts/egypt_v47.gd").new()
			E.setup(self)
			E._kiosk(Vector3(-4.5, 0, 0), 0.0)
			E._cart(Vector3(-0.5, 0, 0), PI * 0.5, "foul")
			E._cart(Vector3(3.0, 0, 0), PI * 0.5, "koshary")
			E._cart(Vector3(6.5, 0, 0), PI * 0.5, "batata")
			E._cart(Vector3(10.0, 0, 0), PI * 0.5, "tin")
			E.flush()
			return Vector3(2.75, 0, 0)
		"mosque":
			L.grand_mosque(Vector3.ZERO, 0.0, W, D)
		"mamluk":
			var k := Kit.new()
			k.frame(Vector3.ZERO, 0.0)
			HolyKit.mamluk_mosque(k, W, D)
			k.instance(self, _col, "ShotMamluk", 0.0, false)
		"church":
			var k2 := Kit.new()
			k2.frame(Vector3.ZERO, 0.0)
			HolyKit.coptic_church(k2, W * 0.8, D * 0.8)
			k2.instance(self, _col, "ShotChurch", 0.0, false)
		"fuel":
			L18.fuel_canopy(Vector3.ZERO)
			if L18.has_method("price_pylon"): L18.price_pylon(Vector3(14, 0, 8), PI * 0.25)
			if L18.has_method("vacuum"): L18.vacuum(Vector3(-14, 0, 6), -PI * 0.5)
		"fire":
			L18.fire_station(Vector3.ZERO, 0.0, W * 0.5, D * 0.5)
		"police":
			L.police_station(Vector3.ZERO, 0.0, W * 0.5, D * 0.5)
		"hospital":
			L.hospital(Vector3.ZERO, 0.0, W * 0.5, D * 0.5)
	return Vector3.ZERO
