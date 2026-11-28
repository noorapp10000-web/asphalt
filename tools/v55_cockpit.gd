extends Node3D
## v55 dev: microbus steering wheel -- old model wheel vs Toyota OEM wheel,
## same camera views (driver's eye, passenger side, over the shoulder,
## from the door). godot --path . res://tools/v55_cockpit.tscn
var out := "/tmp/v55/cockpit"
func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.65, 0.8)
	env.environment.ambient_light_color = Color(0.8, 0.8, 0.85)
	env.environment.ambient_light_energy = 0.7
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 20, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var cam := Camera3D.new()
	add_child(cam)
	cam.make_current()
	cam.near = 0.02
	for tag in ["old", "new"]:
		Car.oem_wheel_on = tag == "new"
		var c := Car.new()
		c.freeze = true
		add_child(c)
		c.setup("hiace", {}, true)
		c.set_cabin_view(true)
		if c.interior: c.interior.visible = true
		await get_tree().process_frame
		print(tag, " pivot=", c.steering_pivot.position, " axis=", c.steer_axis, " oem=", Car.oem_last)
		var xf := c.global_transform
		var sp := c.steering_pivot.position
		var views := {
			"eye": [c.cockpit_point, c.cockpit_point + Vector3(0, -0.05, 1.0), 76.0],
			"wheel_eye": [c.cockpit_point, sp, 50.0],
			"passenger": [Vector3(-0.35, 1.45, 1.35), sp, 55.0],
			"shoulder": [Vector3(0.75, 1.75, 0.7), sp, 50.0],
			"door": [Vector3(1.6, 1.45, 1.25), sp, 45.0],
			"low": [Vector3(0.2, 1.05, 1.0), sp + Vector3(0, 0.05, 0), 60.0],
		}
		for k in views:
			cam.fov = float(views[k][2])
			cam.global_position = xf * (views[k][0] as Vector3)
			cam.look_at(xf * (views[k][1] as Vector3), xf.basis.y)
			for i in 20: await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [out, tag, k])
		# turn the wheel 90 deg (right) to check it spins on its own column
		c.steer_in = 1.0
		for i in 60: await get_tree().process_frame
		cam.fov = 50.0
		cam.global_position = xf * c.cockpit_point
		cam.look_at(xf * sp, xf.basis.y)
		for i in 10: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s_turned.png" % [out, tag])
		c.queue_free()
		await get_tree().process_frame
	get_tree().quit()
