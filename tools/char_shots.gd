extends SceneTree
## v40: one portrait per selectable character (30 people x 2 outfits).
##   godot --path . -s tools/char_shots.gd -- --out=/abs/dir
const People := preload("res://scripts/people.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var out := "user://char_shots"
	var only := ""
	var yaw := 0.18
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--only="): only = a.substr(7)
		if a.begins_with("--yaw="): yaw = deg_to_rad(a.substr(6).to_float())
	DirAccess.make_dir_recursive_absolute(out)
	var vp := SubViewport.new()
	vp.size = Vector2i(600, 900)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(vp)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.19, 0.2, 0.23)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.62, 0.64, 0.7)
	e.ambient_light_energy = 0.85
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = e
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.6, 0.5, 0)
	sun.light_energy = 1.7
	sun.shadow_enabled = true
	vp.add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.rotation = Vector3(-0.3, PI + 0.6, 0)
	rim.light_energy = 0.7
	vp.add_child(rim)
	var floor := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(8, 8)
	floor.mesh = pm
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.32, 0.32, 0.34); fm.roughness = 0.9
	floor.material_override = fm
	vp.add_child(floor)
	var cam := Camera3D.new()
	cam.fov = 30
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(1.2, 1.25, 4.3), Vector3(0, 0.9, 0))
	cam.current = true
	var ids := People.all_ids()
	for i in ids.size():
		var id: String = ids[i]
		if only != "" and not id.begins_with(only): continue
		var n := People.make(id)
		vp.add_child(n)
		n.rotation.y = yaw
		People.play_idle(n)
		for f in 8:
			await process_frame
		var img := vp.get_texture().get_image()
		img.save_png("%s/%02d_%s.png" % [out, i + 1, id.replace(":", "_")])
		print("SHOT ", i + 1, " ", id, " ", People.display_name(id, false))
		n.queue_free()
		await process_frame
	quit()
