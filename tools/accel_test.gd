extends Node3D
## v45 dev: full-throttle run on a flat pad, prints 0-60/0-100, top speed,
## braking 100-0 and a full-lock circle. godot --headless --path . tools/accel_test.tscn -- --car=hiace
var id := "hiace"
func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--car="): id = a.substr(6)
	var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(4000, 1, 4000)
	cs.shape = bs; cs.position.y = -0.5; sb.add_child(cs); add_child(sb)
	var c := Car.new()
	add_child(c)
	c.setup(id, {}, true)
	for i in 90: await get_tree().physics_frame
	# 1) 0-100 then full brake
	var t := 0.0; var t60 := -1.0; var t100 := -1.0
	while t < 40.0 and c.speed_kmh < 100.0:
		await get_tree().physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
		c.throttle = 1.0
		if t60 < 0 and c.speed_kmh >= 60: t60 = t
	t100 = t
	c.throttle = 0.0; c.brake_in = 1.0
	var p0 := c.global_position; var tb := 0.0
	while c.speed_kmh > 0.5 and tb < 20.0:
		await get_tree().physics_frame
		tb += 1.0 / Engine.physics_ticks_per_second
	print("ACCEL %s 0-60=%.1fs 0-100=%.1fs | BRAKE 100-0: %.1f m %.1fs" % [id, t60, t100, c.global_position.distance_to(p0), tb])
	c.brake_in = 0.0
	# 2) full-lock circle at ~12 km/h
	c.steer_in = 1.0
	var mn := Vector3(1e9, 0, 1e9); var mx := Vector3(-1e9, 0, -1e9)
	for i in 900:
		await get_tree().physics_frame
		c.steer_in = 1.0
		c.throttle = 0.3 if c.speed_kmh < 12 else 0.0
		if i > 300:
			var p := c.global_position
			mn = Vector3(minf(mn.x, p.x), 0, minf(mn.z, p.z)); mx = Vector3(maxf(mx.x, p.x), 0, maxf(mx.z, p.z))
	print("TURN %s circle ~%.1f m" % [id, maxf(mx.x - mn.x, mx.z - mn.z)])
	# 3) cornering at 60 km/h: body roll
	c.steer_in = 0.0
	while c.speed_kmh < 60:
		await get_tree().physics_frame
		c.throttle = 1.0
	var roll := 0.0
	for i in 240:
		await get_tree().physics_frame
		c.throttle = 0.35; c.steer_in = 0.45
		var bx := c.global_transform.basis.x
		roll = maxf(roll, rad_to_deg(asin(clampf(absf(bx.y), 0, 1))))
	print("ROLL %s at 60 km/h: %.1f deg, still %.0f km/h, upright=%s" % [id, roll, c.speed_kmh, c.global_transform.basis.y.y > 0.8])
	# 4) top speed
	c.steer_in = 0.0
	c.global_position = Vector3(0, 0.5, -1500); c.linear_velocity = Vector3.ZERO; c.global_rotation = Vector3.ZERO
	var top := 0.0; t = 0.0
	while t < 75.0:
		await get_tree().physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
		c.throttle = 1.0
		top = maxf(top, c.speed_kmh)
	print("TOP %s %.0f km/h" % [id, top])
	get_tree().quit()
