extends SceneTree
## v48 dev: renders every Sketchfab model in assets/city/v48/models from the
## front (+Z looking -Z) and from above, prints its size / triangle count.
##   godot --path . -s tools/v48_model_shots.gd -- out_dir
func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var out := "/tmp/v48_models"
	for a in OS.get_cmdline_user_args():
		out = a
	DirAccess.make_dir_recursive_absolute(out)
	var vp := SubViewport.new()
	vp.size = Vector2i(512, 384)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.6, 0.65)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.7, 0.7)
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	vp.add_child(sun)
	var cam := Camera3D.new()
	vp.add_child(cam)
	var d := DirAccess.open("res://assets/city/v48/models")
	for f in d.get_files():
		if not f.ends_with(".glb"):
			continue
		var ps: PackedScene = load("res://assets/city/v48/models/" + f)
		var n: Node3D = ps.instantiate()
		vp.add_child(n)
		var box := AABB()
		var first := true
		var tris := 0
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var m: Mesh = mi.mesh
			if m == null: continue
			for s in m.get_surface_count():
				var arr := m.surface_get_arrays(s)
				tris += (arr[Mesh.ARRAY_INDEX].size() if arr[Mesh.ARRAY_INDEX] != null else arr[Mesh.ARRAY_VERTEX].size()) / 3
			var bb: AABB = mi.global_transform * m.get_aabb()
			box = bb if first else box.merge(bb)
			first = false
		var c := box.get_center()
		var r := box.size.length() * 0.75
		print("MODEL ", f, " size=", box.size, " tris=", tris)
		for view in ["front", "top", "side"]:
			if view == "front":
				cam.look_at_from_position(c + Vector3(0, box.size.y * 0.15, r * 1.1), c, Vector3.UP)
			elif view == "side":
				cam.look_at_from_position(c + Vector3(r * 1.1, box.size.y * 0.15, 0), c, Vector3.UP)
			else:
				cam.look_at_from_position(c + Vector3(0, r * 1.3, 0.01), c, Vector3.FORWARD)
			for i in 4:
				await process_frame
			vp.get_texture().get_image().save_png("%s/%s_%s.png" % [out, f.get_basename(), view])
		n.queue_free()
		await process_frame
	quit(0)
