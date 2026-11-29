extends Node3D
## v66: blank world. The old city and all characters were removed on Seif's
## explicit orders (Nov 29) — from the repo and locally — so the world can be
## rebuilt from scratch. The game still boots: loading screen -> this empty
## world (sky, sun, ground). Everything else returns with the new city.

func _ready() -> void:
	# sky + ambient
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.25, 0.5, 0.85)
	sm.sky_horizon_color = Color(0.75, 0.8, 0.9)
	sm.ground_bottom_color = Color(0.25, 0.23, 0.21)
	sm.ground_horizon_color = Color(0.75, 0.8, 0.9)
	sky.sky_material = sm
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.8
	env.environment = e
	add_child(env)
	# sun
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, -30.0, 0.0)
	sun.shadow_enabled = true
	add_child(sun)
	# ground: solid + visible, 2 km square so the car has something to stand on
	var sb := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2000.0, 1.0, 2000.0)
	col.shape = box
	col.position = Vector3(0, -0.5, 0)
	sb.add_child(col)
	add_child(sb)
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2000.0, 2000.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.32, 0.33, 0.35)
	mat.roughness = 0.95
	pm.material = mat
	mi.mesh = pm
	add_child(mi)
	# camera
	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 30.0, 60.0)
	cam.rotation_degrees = Vector3(-25.0, 0.0, 0.0)
	add_child(cam)
	cam.make_current()
