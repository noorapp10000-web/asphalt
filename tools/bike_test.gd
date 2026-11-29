extends Node3D
## Bike dynamics probe: circle, slalom, standstill. Prints roll/yaw/tip numbers.
var id := "vespa"
func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--car="): id = a.substr(6)
	var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(4000, 1, 4000)
	cs.shape = bs; cs.position.y = -0.5; sb.add_child(cs); add_child(sb)
	var c := Car.new()
	add_child(c)
	c.setup(id, {}, true)
	for i in 90: await get_tree().physics_frame
	# standstill: does it stay up?
	var tip0 := rad_to_deg(acos(clampf(c.global_transform.basis.y.y, -1, 1)))
	print("BIKE %s standstill tip=%.1f deg" % [id, tip0])
	# circle at ~55 km/h, steer 0.5
	while c.speed_kmh < 55:
		await get_tree().physics_frame
		c.throttle = 1.0
	var maxroll := 0.0; var maxtip := 0.0; var i := 0
	while i < 300:
		await get_tree().physics_frame
		c.throttle = 0.3; c.steer_in = 0.5
		i += 1
		var b := c.global_transform.basis
		var roll := rad_to_deg(asin(clampf(b.x.y, -1, 1)))
		var tip := rad_to_deg(acos(clampf(b.y.y, -1, 1)))
		maxroll = maxf(maxroll, roll); maxtip = maxf(maxtip, tip)
		if i % 60 == 0:
			print("BIKE %s circle t=%.1fs v=%.0f kmh yaw=%.2f roll=%.1f tip=%.1f leanvis=%.2f" % [id, i/60.0, c.speed_kmh, c.angular_velocity.y, roll, tip, c._bike_lean_a])
	# slalom at ~50
	c.steer_in = 0.0
	maxtip = 0.0
	var dir := 1.0; var j := 0
	while j < 480:
		await get_tree().physics_frame
		c.throttle = 0.3
		if j % 60 == 0: dir = -dir
		c.steer_in = 0.65 * dir
		j += 1
		var tip2 := rad_to_deg(acos(clampf(c.global_transform.basis.y.y, -1, 1)))
		maxtip = maxf(maxtip, tip2)
	print("BIKE %s slalom maxtip=%.1f deg upright=%s" % [id, maxtip, c.global_transform.basis.y.y > 0.7])
	get_tree().quit()
