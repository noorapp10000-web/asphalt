extends SceneTree
## v41: textured close-ups of a baked bike with a 5 cm grid (lamp / plate placement)
var vp: SubViewport
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var id := ""; var out := "/tmp/shots"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bike="): id = a.substr(7)
		if a.begins_with("--out="): out = a.substr(6)
	vp = SubViewport.new(); vp.size = Vector2i(1000, 1000); vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(vp)
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.5, 0.55, 0.6)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.8, 0.8, 0.8)
	we.environment = e; vp.add_child(we)
	var root: Node3D = (load("res://assets/bikes/lite/%s.scn" % id) as PackedScene).instantiate()
	vp.add_child(root)
	var gm := ImmediateMesh.new()
	var mat := StandardMaterial3D.new(); mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mat.no_depth_test = true
	gm.surface_begin(Mesh.PRIMITIVE_LINES, mat)
	for i in range(-30, 31):
		var v := i * 0.05
		var col := Color(1, 0, 0, 0.75) if i % 2 == 0 else Color(1, 1, 0, 0.35)
		if i == 0: col = Color(0, 1, 0, 1)
		for seg in [[Vector3(-1.5, v + 0.75, 0), Vector3(1.5, v + 0.75, 0)], [Vector3(v, -0.1, 0), Vector3(v, 1.6, 0)], [Vector3(0, v + 0.75, -1.5), Vector3(0, v + 0.75, 1.5)], [Vector3(0, -0.1, v), Vector3(0, 1.6, v)]]:
			gm.surface_set_color(col); gm.surface_add_vertex(seg[0]); gm.surface_set_color(col); gm.surface_add_vertex(seg[1])
	gm.surface_end()
	var gi := MeshInstance3D.new(); gi.mesh = gm; vp.add_child(gi)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.9, 0.5, 0); vp.add_child(sun)
	var gl := root.get_node("Fork/GripL") as Node3D
	for nm in ["GripL", "GripR"]:
		var gn := root.get_node("Fork/" + nm) as Node3D
		var sm := MeshInstance3D.new(); var sp := SphereMesh.new(); sp.radius = 0.008; sp.height = 0.016; sm.mesh = sp
		var mm := StandardMaterial3D.new(); mm.albedo_color = Color(1, 0, 1); mm.no_depth_test = true; mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; sm.material_override = mm
		gn.add_child(sm)
		var ln := MeshInstance3D.new(); var bx := BoxMesh.new(); bx.size = Vector3(0.002, 0.002, 0.002); ln.mesh = bx
	var G := gl.global_position
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; vp.add_child(cam); cam.current = true
	var only_grip := OS.get_cmdline_user_args().has("--grip")
	var views := {"gtop": [G + Vector3(0, 2, 0.001), G, 0.3], "gside": [G + Vector3(2, 0, 0), G, 0.3], "gback": [G + Vector3(0, 0, -2), G, 0.3]} if only_grip else {"lfront": [Vector3(0, 0.75, 6), Vector3(0, 0.75, 0), 1.2], "lrear": [Vector3(0, 0.75, -6), Vector3(0, 0.75, 0), 1.2], "lsidef": [Vector3(6, 0.8, 0.55), Vector3(0, 0.8, 0.55), 0.9], "lsider": [Vector3(6, 0.75, -0.55), Vector3(0, 0.75, -0.55), 0.9]}
	for k in views:
		var vv: Array = views[k]
		cam.size = vv[2]; cam.position = vv[0]; cam.look_at(vv[1], Vector3.FORWARD if k == "gtop" else Vector3.UP)
		for f in 3: await process_frame
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png("%s/%s_%s.png" % [out, id, k])
	quit()
