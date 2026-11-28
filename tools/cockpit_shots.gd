extends Node3D
## Test helper: driver's-eye view of every car with the media screen.
var out := "/tmp"
func _ready() -> void:
	var only := ""
	var src := "radio"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--car="): only = a.substr(6)
		if a.begins_with("--src="): src = a.substr(6)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.65, 0.8)
	env.environment.ambient_light_color = Color(0.8, 0.8, 0.85)
	env.environment.ambient_light_energy = 0.7
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 20, 0)
	add_child(sun)
	var cam := Camera3D.new()
	add_child(cam)
	cam.make_current()
	if src == "radio":
		Media.play_radio()
	elif src == "music":
		Media.play_music()
	for id in Save.CARS.keys():
		if only != "" and id != only: continue
		var c := Car.new()
		c.freeze = true
		add_child(c)
		c.setup(id, {}, true)
		c.set_cabin_view(true)
		if c.interior: c.interior.visible = true
		var xf := c.global_transform
		cam.global_transform = Transform3D(xf.basis * Basis(Vector3.UP, PI), xf * c.cockpit_point)
		cam.rotate_object_local(Vector3.RIGHT, float(c.profile.get("view_pitch", 0.035)))
		cam.fov = float(c.profile.get("view_fov", 76.0))
		cam.near = 0.025
		for i in 90: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("%s/cockpit_%s.png" % [out, id])
		c.queue_free()
		await get_tree().process_frame
	print("MEDIA status=", Media.status, " src=", Media.source)
	get_tree().quit()
