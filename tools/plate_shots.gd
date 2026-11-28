extends Node3D
## Test helper: renders front/rear close-ups of every car's plates.
## Run: godot res://tools/plate_shots.tscn -- --out=/tmp/dir
var out := "user://"
func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.25, 0.27, 0.3)
	env.environment.ambient_light_color = Color(0.7, 0.7, 0.75)
	env.environment.ambient_light_energy = 0.6
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	add_child(sun)
	var sun2 := DirectionalLight3D.new()
	sun2.rotation_degrees = Vector3(-40, 210, 0)
	sun2.light_energy = 0.7
	add_child(sun2)
	var cam := Camera3D.new()
	add_child(cam)
	cam.make_current()
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--car="): only = a.substr(6)
	for id in Save.CARS.keys():
		if only != "" and id != only: continue
		var c := Car.new()
		c.freeze = true
		add_child(c)
		c.setup(id, {}, false)
		await get_tree().process_frame
		for front in [true, false]:
			var p := c.get_node_or_null("Model/" + ("PlateFront" if front else "PlateRear")) as Node3D
			var tgt: Vector3 = p.global_position if p else c.global_position + Vector3(0, 0.6, 0)
			var dir := 1.0 if front else -1.0
			for far in [false, true]:
				var d := 1.9 if far else 0.75
				cam.global_position = tgt + Vector3(1.1 if far else 0.0, 0.25 if far else 0.05, dir * d)
				cam.look_at(tgt)
				cam.fov = 50.0
				for i in 6: await get_tree().process_frame
				get_viewport().get_texture().get_image().save_png("%s/%s_%s_%s.png" % [out, id, "f" if front else "r", "far" if far else "near"])
		c.queue_free()
		await get_tree().process_frame
	PlateMaker.material("2594", "سج")
	await get_tree().create_timer(0.3).timeout
	for k in PlateMaker._cache.keys():
		(PlateMaker._cache[k][0] as ImageTexture).get_image().save_png("%s/plate_%s.png" % [out, str(k).replace("|", "_")])
	get_tree().quit()
