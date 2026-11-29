extends Node3D
## v57 dev: drive over the new Cairo bump profile, print the jolt numbers,
## screenshot mid-crossing. godot --path . tools/bump_test.tscn -- --speed=40

var _speed := 40.0
var _car: VehicleBody3D
var _max_pitch := 0.0
var _max_dy := 0.0
var _y0 := 0.0
var _shot := false
var _max_vy := 0.0
var _honked := false
var _out := "/tmp/shots/bump"

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--speed="): _speed = a.substr(8).to_float()
		elif a.begins_with("--out="): _out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(_out.get_base_dir())
	var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bs := BoxShape3D.new()
	bs.size = Vector2(400, 400).x * Vector3.ONE; bs.size.y = 1.0
	cs.shape = bs; cs.position.y = -0.5; sb.add_child(cs); add_child(sb)
	# the v57 bump: half-cylinder R=1.1, 13cm proud, striped like city.gd
	var R := 0.7
	var c := Vector3(0, 0, 0) - Vector3(0, R - 0.13, 0)
	var b := Basis.looking_at(Vector3.RIGHT, Vector3.UP) * Basis(Vector3.RIGHT, PI * 0.5)
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = R; cm.bottom_radius = R; cm.height = 14.0; cm.radial_segments = 32
	mi.mesh = cm
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.75, 0.6, 0.05)
	mi.material_override = smat
	mi.transform = Transform3D(b, c)
	add_child(mi)
	var sb2 := StaticBody3D.new(); sb2.set_meta("bump", true); var cs2 := CollisionShape3D.new()
	var shp := CylinderShape3D.new(); shp.radius = R; shp.height = 14.0
	cs2.shape = shp; cs2.transform = Transform3D(b, c); sb2.add_child(cs2); add_child(sb2)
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
	cam.position = Vector3(4.5, 1.6, -4.5)
	cam.look_at(Vector3(0, 0.3, 0), Vector3.UP)

func _physics_process(_dt: float) -> void:
	if _car == null:
		return
	_car.throttle = 1.0 if _car.speed_kmh < _speed else 0.0
	if not _honked and _car.speed_kmh > 10.0:
		_honked = true
		_car._beep(0.6)   # v57: exercise the per-car horn path
	var z: float = _car.global_position.z
	if z > -8.0 and z < -4.0:
		_y0 = _car.global_position.y   # steady cruise height just before
	if z > -2.0 and z < 2.0:
		var bx := _car.global_transform.basis.y
		_max_pitch = maxf(_max_pitch, rad_to_deg(acos(clampf(bx.y, -1.0, 1.0))))
		_max_dy = maxf(_max_dy, _car.global_position.y - _y0)
		_max_vy = maxf(_max_vy, absf(_car.linear_velocity.y))
	# mid-crossing shot
	if not _shot and absf(_car.global_position.z) < 0.4 and _car.speed_kmh > _speed * 0.5:
		_shot = true
		await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("%s_%d.png" % [_out, int(_speed)])
	if _car.global_position.z > 12.0:
		print("BUMP %d km/h -> tilt %.1f deg, heave +%.2f m, vy %.1f m/s, exit %.0f km/h" % [_speed, _max_pitch, _max_dy, _max_vy, _car.speed_kmh])
		get_tree().quit()
