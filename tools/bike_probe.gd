extends SceneTree
## v41: orthographic side/front/top renders of a raw bike model with a 10 cm grid
##   godot --path . -s tools/bike_probe.gd -- --bike=vespa --len=1.9 --yaw=0 --out=/abs/dir
var vp: SubViewport
func _initialize() -> void:
	call_deferred("run")

func aabb_of(root: Node3D) -> AABB:
	var ab := AABB(); var first := true
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		if m.mesh == null: continue
		var a: AABB = (root.global_transform.affine_inverse() * m.global_transform) * m.get_aabb()
		if first: ab = a; first = false
		else: ab = ab.merge(a)
	return ab

func run() -> void:
	var bike := "vespa"; var L := 2.0; var yaw := 0.0; var out := "/tmp/shots"; var scn := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bike="): bike = a.substr(7)
		if a.begins_with("--len="): L = float(a.substr(6))
		if a.begins_with("--yaw="): yaw = float(a.substr(6))
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--scn="): scn = a.substr(6)
	vp = SubViewport.new(); vp.size = Vector2i(1400, 1000); vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(vp)
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.85, 0.87, 0.9)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.7, 0.7, 0.7); e.ambient_light_energy = 0.9
	we.environment = e; vp.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.8, 0.6, 0); vp.add_child(sun)
	var holder := Node3D.new(); vp.add_child(holder)
	var model: Node3D
	if scn != "":
		model = (load(scn) as PackedScene).instantiate(); holder.add_child(model)
	else:
		model = (load("res://assets/bikes/%s.glb" % bike) as PackedScene).instantiate()
		holder.add_child(model)
		var ab := aabb_of(holder)
		var y := yaw
		if ab.size.x > ab.size.z: y += PI * 0.5
		model.transform = Transform3D(Basis(Vector3.UP, y), Vector3.ZERO) * model.transform
		ab = aabb_of(holder)
		var s := L / ab.size.z
		model.transform = Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3.ZERO) * model.transform
		ab = aabb_of(holder)
		var c := ab.get_center()
		model.position -= Vector3(c.x, ab.position.y, c.z)
	var ab2 := aabb_of(holder)
	print("AABB ", ab2)
	# grid
	var gm := ImmediateMesh.new()
	var mat := StandardMaterial3D.new(); mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mat.albedo_color = Color(1, 0, 0, 0.5)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mat.no_depth_test = true
	gm.surface_begin(Mesh.PRIMITIVE_LINES, mat)
	for i in range(-15, 16):
		var v := i * 0.1
		gm.surface_add_vertex(Vector3(0, v + 0.0, -1.5)); gm.surface_add_vertex(Vector3(0, v, 1.5))
		gm.surface_add_vertex(Vector3(0, -0.2, v)); gm.surface_add_vertex(Vector3(0, 1.6, v))
		gm.surface_add_vertex(Vector3(v, -0.2, 0)); gm.surface_add_vertex(Vector3(v, 1.6, 0))
		gm.surface_add_vertex(Vector3(-1.5, v, 0)); gm.surface_add_vertex(Vector3(1.5, v, 0))
		gm.surface_add_vertex(Vector3(v, 0, -1.5)); gm.surface_add_vertex(Vector3(v, 0, 1.5))
		gm.surface_add_vertex(Vector3(-1.5, 0, v)); gm.surface_add_vertex(Vector3(1.5, 0, v))
	gm.surface_end()
	var gi := MeshInstance3D.new(); gi.mesh = gm; vp.add_child(gi)
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; vp.add_child(cam); cam.current = true
	var views := {"side": [Vector3(5, 0.7, 0), Vector3(0, 0.7, 0), 2.4], "front": [Vector3(0, 0.7, 5), Vector3(0, 0.7, 0), 1.7], "top": [Vector3(0, 5, 0.001), Vector3(0, 0, 0), 2.4], "persp": [Vector3(2.6, 1.6, 2.6), Vector3(0, 0.6, 0), 0]}
	for k in views:
		var vv: Array = views[k]
		if vv[2] == 0:
			cam.projection = Camera3D.PROJECTION_PERSPECTIVE; cam.fov = 40
		else:
			cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = vv[2]
		cam.position = vv[0]
		cam.look_at(vv[1], Vector3.UP if k != "top" else Vector3.FORWARD)
		for f in 4: await process_frame
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png("%s/%s_%s.png" % [out, bike, k])
	quit()
