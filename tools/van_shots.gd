extends Node3D
## v45 test helper: exterior / cockpit / steering / lamp views of one car.
##   godot --path . tools/van_shots.tscn -- --car=hiace --out=/tmp
var out := "/tmp"
var only := "hiace"
var cam: Camera3D
var sun: DirectionalLight3D
var env: Environment

func _shot(name: String, frames := 30) -> void:
	for i in frames: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [out, only, name])
	print("SHOT ", name)

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--car="): only = a.substr(6)
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.62, 0.72, 0.85)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.85, 0.9)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 35, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(80, 80)
	g.mesh = pm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.25, 0.25, 0.27); gm.roughness = 0.9
	g.material_override = gm
	add_child(g)
	var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(80, 1, 80)
	cs.shape = bs; cs.position.y = -0.5; sb.add_child(cs); add_child(sb)
	cam = Camera3D.new()
	add_child(cam)
	cam.make_current()
	var c := Car.new()
	add_child(c)
	c.setup(only, {}, true)
	for i in 60: await get_tree().physics_frame
	c.freeze = true
	var xf := c.global_transform
	var L := c.body_aabb.size.z
	# exterior
	cam.fov = 50
	cam.global_position = xf * Vector3(3.6, 1.6, L * 0.95); cam.look_at(xf * Vector3(0, 0.9, 0))
	await _shot("ext_front34")
	cam.global_position = xf * Vector3(-3.6, 1.8, -L * 0.95); cam.look_at(xf * Vector3(0, 0.9, 0))
	await _shot("ext_rear34")
	cam.global_position = xf * Vector3(6.5, 1.1, 0); cam.look_at(xf * Vector3(0, 0.9, 0))
	await _shot("ext_side")
	# front wheel turned
	c.steer_in = 1.0
	for i in 40: await get_tree().process_frame
	cam.global_position = xf * Vector3(2.4, 0.9, L * 0.75); cam.look_at(xf * Vector3(0.8, 0.4, L * 0.27))
	await _shot("wheel_right_lock", 5)
	c.steer_in = 0.0
	for i in 40: await get_tree().process_frame
	# cockpit (driver eye)
	c.set_cabin_view(true)
	if c.interior: c.interior.visible = true
	cam.global_transform = Transform3D(xf.basis * Basis(Vector3.UP, PI), xf * c.cockpit_point)
	cam.rotate_object_local(Vector3.RIGHT, float(c.profile.get("view_pitch", 0.035)))
	cam.fov = float(c.profile.get("view_fov", 76.0)); cam.near = 0.025
	await _shot("cockpit")
	c.steer_in = 1.0
	await _shot("cockpit_right", 40)
	c.steer_in = -1.0
	await _shot("cockpit_left", 40)
	c.steer_in = 0.0
	# cabin from behind the seats
	cam.global_transform = Transform3D(xf.basis * Basis(Vector3.UP, PI), xf * Vector3(0.0, c.cockpit_point.y + 0.05, -L * 0.42))
	cam.fov = 75
	await _shot("cabin_rear")
	c.set_cabin_view(false)
	# night: lamps
	sun.visible = false
	env.ambient_light_energy = 0.08
	env.background_color = Color(0.02, 0.03, 0.06)
	c.lights_on = true
	c.brake_in = 1.0
	cam.fov = 55
	cam.global_position = xf * Vector3(2.8, 1.3, L * 1.15); cam.look_at(xf * Vector3(0, 0.7, L * 0.3))
	await _shot("night_front", 40)
	cam.global_position = xf * Vector3(-2.8, 1.4, -L * 1.15); cam.look_at(xf * Vector3(0, 0.8, -L * 0.3))
	await _shot("night_rear", 20)
	get_tree().quit()
