extends Node3D
## v57 dev: render the tailpipe smoke standalone for self-review.
## godot --path . tools/smoke_preview.tscn -- --out=/tmp/shots/smoke --car=hiace

var _car: VehicleBody3D
var _t := 0.0
var _out := "/tmp/shots/smoke"
var _stage := "accel"

func _ready() -> void:
	var car_id := "hiace"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): _out = a.substr(6)
		elif a.begins_with("--car="): car_id = a.substr(6)
		elif a.begins_with("--stage="): _stage = a.substr(8)
	DirAccess.make_dir_recursive_absolute(_out.get_base_dir())
	var g := MeshInstance3D.new()
	var gm := PlaneMesh.new()
	gm.size = Vector2(400, 400)
	g.mesh = gm
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.35, 0.34, 0.33)
	g.material_override = gmat
	add_child(g)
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
	add_child(sun)
	_car = (load("res://scripts/car.gd") as GDScript).new()
	add_child(_car)
	_car.setup(car_id, {"paint": 0}, true)
	_car.freeze = true
	_car.engine_on = true
	_car.throttle = 1.0 if _stage == "accel" else 0.0
	# camera: rear 3/4 on the exhaust side
	var bb: AABB = _car.body_aabb
	var cam := Camera3D.new()
	add_child(cam)
	cam.current = true
	cam.fov = 45
	var rear := Vector3(0, 0.55, bb.position.z)
	cam.position = rear + Vector3(-2.6, 1.1, -2.8)
	cam.look_at(rear, Vector3.UP)

func _process(dt: float) -> void:
	_t += dt
	# CPUParticles tick on the render frame even for a frozen body
	if _t > 2.2 and _t < 4.0:
		get_viewport().get_texture().get_image().save_png("%s_%s_%d.png" % [_out, _stage, 0])
		_t = 9.0
	elif _t >= 9.1:
		print("SHOTS DONE ", _out, " ", _stage)
		get_tree().quit()
