extends Node3D
## v59 dev: render the NEW modular rubber bump (city.gd statics) and drive
## over it, print the jolt numbers, screenshots for visual review.
## godot --path . tools/bump_test.tscn -- --speed=40 --out=/tmp/shots/bump

var _speed := 40.0
var _car: VehicleBody3D
var _max_pitch := 0.0
var _max_dy := 0.0
var _y0 := 0.0
var _shot := false
var _still := false
var _max_vy := 0.0
var _honked := false
var _out := "/tmp/shots/bump"
var _t := 0.0

func _ready() -> void:
	var camp := Vector3(4.5, 1.6, -4.5)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--speed="): _speed = a.substr(8).to_float()
		elif a.begins_with("--out="): _out = a.substr(6)
		elif a.begins_with("--cam="):
			var f := a.substr(6).split_floats(",")
			if f.size() == 3: camp = Vector3(f[0], f[1], f[2])
	DirAccess.make_dir_recursive_absolute(_out.get_base_dir())
	# ground: collision + visible asphalt
	var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bs := BoxShape3D.new()
	bs.size = Vector3(400, 1, 400)
	cs.shape = bs; cs.position.y = -0.5; sb.add_child(cs); add_child(sb)
	var gnd := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(400, 400)
	gnd.mesh = pm
	var gmat := StandardMaterial3D.new(); gmat.albedo_color = Color(0.16, 0.16, 0.17); gmat.roughness = 1.0
	gnd.material_override = gmat; add_child(gnd)
	# the v59 bump straight from city.gd (the real code under test)
	var City: GDScript = load("res://scripts/city.gd")
	var span := 14.0
	var meshes: Array = City._bump_meshes(span)
	var mats: Array = City._bump_mats()
	# car drives +z, so along = +z, across = +x (same basis math as _bump)
	var along := Vector3(0, 0, 1)
	var across := along.cross(Vector3.UP)
	var b := Basis(across, Vector3.UP, across.cross(Vector3.UP))
	for k in 2:
		var mi := MeshInstance3D.new()
		mi.mesh = meshes[k]
		mi.material_override = mats[k]
		mi.transform = Transform3D(b, Vector3.ZERO)
		add_child(mi)
	var sb2 := StaticBody3D.new(); sb2.set_meta("bump", true)
	var cs2 := CollisionShape3D.new()
	var shp := BoxShape3D.new(); shp.size = Vector3(span, 0.07, 0.5)
	cs2.shape = shp; cs2.transform = Transform3D(b, Vector3(0, 0.035, 0))
	sb2.add_child(cs2); add_child(sb2)
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new(); var psm := ProceduralSkyMaterial.new(); sky.sky_material = psm; e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; e.ambient_light_energy = 0.7
	env.environment = e; add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, -35, 0); add_child(sun)
	_car = (load("res://scripts/car.gd") as GDScript).new()
	add_child(_car)
	_car.setup("fusion", {}, true)
	_car.global_position = Vector3(0, 0.3, -30)
	var cam := Camera3D.new(); add_child(cam); cam.current = true; cam.fov = 45
	cam.position = camp
	cam.look_at(Vector3(0, 0.1, 0), Vector3.UP)

func _physics_process(dt: float) -> void:
	_t += dt
	# early clean still of the bump itself for the visual review
	if not _still and _t > 1.0:
		_still = true
		get_viewport().get_texture().get_image().save_png("%s_still.png" % _out)
	if _car == null:
		return
	_car.throttle = 1.0 if _car.speed_kmh < _speed else 0.0
	if not _honked and _car.speed_kmh > 10.0:
		_honked = true
		_car._beep(0.6)
	var z: float = _car.global_position.z
	if z > -8.0 and z < -4.0:
		_y0 = _car.global_position.y
	if z > -2.0 and z < 2.0:
		var bx := _car.global_transform.basis.y
		_max_pitch = maxf(_max_pitch, rad_to_deg(acos(clampf(bx.y, -1.0, 1.0))))
		_max_dy = maxf(_max_dy, _car.global_position.y - _y0)
		_max_vy = maxf(_max_vy, absf(_car.linear_velocity.y))
	if not _shot and absf(_car.global_position.z) < 0.4 and _car.speed_kmh > _speed * 0.5:
		_shot = true
		await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("%s_%d.png" % [_out, int(_speed)])
	if _car.global_position.z > 12.0:
		print("BUMP %d km/h -> tilt %.1f deg, heave +%.2f m, vy %.1f m/s, exit %.0f km/h" % [_speed, _max_pitch, _max_dy, _max_vy, _car.speed_kmh])
		get_tree().quit()
