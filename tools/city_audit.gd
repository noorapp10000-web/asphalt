extends Node3D
## City audit harness: generates the LIVE city (no main.tscn, no player/HUD),
## matches the game's midday lighting, and shoots each requested landmark from
## 4 angles (two elevated 3/4, one street-level, one wide context).
##   xvfb-run godot --path . tools/city_audit.tscn -- --only=Mosque --out=/tmp/cityaudit
var out_dir := "/tmp/cityaudit"
var mcam := []
var only: PackedStringArray = []

func wait(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < sec * 1000.0:
		await get_tree().process_frame

func shot(n: String) -> void:
	var t0 := Time.get_ticks_msec()
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out_dir, n])
	print("SHOT ", n, " ms=", Time.get_ticks_msec() - t0)

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out_dir = a.trim_prefix("--out=")
		elif a.begins_with("--only="): only = a.trim_prefix("--only=").split(",", false)
		elif a.begins_with("--cam="):
			for grp in a.trim_prefix("--cam=").split(";", false):
				var v := grp.split(",", false)
				if v.size() == 6:
					mcam.append([Vector3(v[0].to_float(), v[1].to_float(), v[2].to_float()), Vector3(v[3].to_float(), v[4].to_float(), v[5].to_float())])
	DirAccess.make_dir_recursive_absolute(out_dir)
	# environment: match scripts/main.gd midday (ambient sky 1.0, filmic w6,
	# sun energy 1.35 nearly overhead) so flaws read as they do in game.
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var psm := ProceduralSkyMaterial.new()
	psm.sky_top_color = Color(0.28, 0.5, 0.86)
	psm.sky_horizon_color = Color(0.68, 0.78, 0.9)
	psm.ground_bottom_color = Color(0.3, 0.3, 0.3)
	psm.ground_horizon_color = Color(0.68, 0.78, 0.9)
	sky.sky_material = psm
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 1.0
	e.ambient_light_sky_contribution = 1.0
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_white = 6.0
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-PI * 0.45 - 0.08, PI + 0.6, 0)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 160.0
	add_child(sun)
	var ground := MeshInstance3D.new()
	var gp := PlaneMesh.new()
	gp.size = Vector2(4000, 4000)
	ground.mesh = gp
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.42, 0.40, 0.38)
	ground.material_override = gm
	ground.position = Vector3(0, -0.06, -300)
	add_child(ground)
	# load the fresh bake; --live forces generation (same call the bake makes)
	var t0 := Time.get_ticks_msec()
	var city: Node3D
	if ResourceLoader.exists("res://assets/city/city_baked.scn") and not "--live" in OS.get_cmdline_user_args():
		city = (load("res://assets/city/city_baked.scn") as PackedScene).instantiate()
		print("AUDIT loaded baked scn ms=", Time.get_ticks_msec() - t0)
	else:
		city = (load("res://scripts/city.gd") as GDScript).new()
		city.name = "City"
		add_child(city)
		await get_tree().process_frame
		print("AUDIT gen_ms=", Time.get_ticks_msec() - t0)
	if city.get_parent() == null:
		add_child(city)
	await wait(2.0)
	var cam := Camera3D.new()
	cam.fov = 55
	add_child(cam)
	# pick targets among the city's direct children
	var targets: Array[Node3D] = []
	for ch in city.get_children():
		if not (ch is Node3D): continue
		var nm := String(ch.name)
		if only.is_empty():
			targets.append(ch)
		else:
			for o in only:
				if nm.to_lower().contains(o.to_lower()):
					targets.append(ch)
					break
	print("AUDIT targets=", targets.map(func(t): return t.name))
	# llvmpipe compiles every shader on the first real frame — absorb it once
	cam.global_position = Vector3(0, 120, -250)
	cam.look_at(Vector3(0, 0, -300), Vector3.UP)
	cam.current = true
	await wait(6.0)
	print("AUDIT warmup done")
	for t in targets:
		await shoot_node(cam, t)
	print("AUDIT done")

func _merged_aabb(n: Node) -> AABB:
	var box := AABB()
	var first := true
	var stack: Array = [n]
	while not stack.is_empty():
		var nd: Node = stack.pop_back()
		stack.append_array(nd.get_children())
		if nd is MeshInstance3D and nd.mesh:
			var mi := nd as MeshInstance3D
			var xf: Transform3D = mi.get_global_transform()
			var b: AABB = mi.mesh.get_aabb()
			var wb := xf * b
			if first:
				box = wb
				first = false
			else:
				box = box.merge(wb)
	return box

func shoot_node(cam: Camera3D, t: Node3D) -> void:
	var ta := Time.get_ticks_msec()
	var b := _merged_aabb(t)
	print("AUDIT aabb ", t.name, " ms=", Time.get_ticks_msec() - ta, " center=", b.get_center(), " size=", b.size)
	if b.size.length() < 0.01:
		print("AUDIT skip (no meshes) ", t.name)
		return
	var c := b.get_center()
	var r: float = maxf(b.get_longest_axis_size() * 0.5, 6.0)
	var base := String(t.name).replace("@", "_")
	var look := c + Vector3(0, -b.size.y * 0.15, 0)
	var spots := [
		["a", c + Vector3(r * 1.5, r * 0.9, r * 1.5), look],
		["b", c + Vector3(-r * 1.5, r * 0.9, -r * 1.4), look],
		["street", Vector3(c.x + r * 1.7, b.position.y + 1.9, c.z + r * 1.7), Vector3(c.x, b.position.y + b.size.y * 0.35, c.z)],
	]
	for s in spots:
		cam.global_position = s[1]
		cam.look_at(s[2], Vector3.UP)
		cam.current = true
		await wait(0.4)
		await shot("%s_%s" % [base, s[0]])
	var mi := 0
	for mc in mcam:
		mi += 1
		cam.global_position = mc[0]
		cam.look_at(mc[1], Vector3.UP)
		cam.current = true
		await wait(0.4)
		await shot("%s_front%d" % [base, mi])
