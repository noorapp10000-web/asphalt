extends Node3D
const Kit := preload("res://scripts/city_kit.gd")
const HolyKit := preload("res://scripts/holy_kit.gd")
## v56 dev: render one generated landmark standalone, 3 angles.
## godot --path . tools/v56_kitshot.gd -- --what=mosque --out=/tmp/shots/mosque
var _col: StaticBody3D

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
	tm.font_size = mini(size, 64)
	tm.depth = 0.02
	mi.mesh = tm
	mi.material_override = (load("res://scripts/city_kit.gd") as GDScript).material()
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
	_build(what, W, D)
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
	var i := 0
	for v in views:
		cam.position = v[0]
		cam.look_at(v[1], Vector3.UP)
		for k in 10: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("%s_%d.png" % [out, i])
		i += 1
	print("SHOTS DONE ", out)
	get_tree().quit()

func _build(what: String, W: float, D: float) -> void:
	var L = load("res://scripts/landmarks.gd").new()
	L.setup(self)
	var L18 = load("res://scripts/landmarks_v18.gd").new()
	if L18.has_method("setup"): L18.setup(self)
	match what:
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
