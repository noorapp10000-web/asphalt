extends Node
## v53 dev: screenshots -- men hanging on the door, kerbside riders with
## arrows, rival microbuses, minimap line / job route / GPS (map only).
##   godot --path . res://tools/v53_shots.tscn
var main: Node
var out := "/tmp/v53/shots2"
func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	run()
func wait(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < sec * 1000.0:
		await get_tree().process_frame
func shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])
	print("SHOT ", n)
func cam_at(c: Camera3D, from: Vector3, to: Vector3) -> void:
	c.global_position = from
	c.look_at(to, Vector3.UP)
	c.current = true
	await wait(0.8)
func run() -> void:
	await wait(3.0)
	main._start_micro_mode()
	await wait(2.0)
	var R = main.micro_route
	var sl: Dictionary = {}
	for cand in R.slots:
		if float(cand.pull) > 0.5 and (cand.curb as Vector3).z < -300.0:
			sl = cand
			break
	if sl.is_empty(): sl = R.slots[5]
	var d: Vector3 = sl.dir
	main.player.global_transform = Transform3D(Basis.looking_at(-d, Vector3.UP), (sl.van as Vector3) + Vector3.UP * 0.7 - d * 14.0)
	main.player.linear_velocity = Vector3.ZERO
	var g: Dictionary = R._new_group(sl, 3)
	await wait(2.0)
	main.player.handbrake = true
	await shot("a_kerb_riders_chase")
	var c := Camera3D.new()
	add_child(c)
	c.fov = 55
	var curb: Vector3 = sl.curb
	await cam_at(c, curb + d * 9.0 + (sl.right as Vector3) * 2.5 + Vector3.UP * 2.6, curb + Vector3.UP * 1.4)
	await shot("b_kerb_riders_arrow")
	c.current = false
	main.cam.current = true
	# full van + 2 men hanging on the open door
	main.micro_line.seat_now(14)
	main.micro_line.hang_now(2, R.project(main.player.global_position).x, R.length)
	await wait(1.0)
	var x: Transform3D = main.player.global_transform
	await cam_at(c, x * Vector3(-4.6, 1.7, 0.4), x * Vector3(-1.0, 1.15, 0.2))
	await shot("c_hang_side")
	await cam_at(c, x * Vector3(-3.0, 1.6, 4.6), x * Vector3(-1.0, 1.2, 0.2))
	await shot("d_hang_front")
	await cam_at(c, x * Vector3(-3.4, 1.8, -4.2), x * Vector3(-1.0, 1.2, 0.2))
	await shot("e_hang_rear")
	c.current = false
	main.cam.current = true
	main.player.handbrake = false
	main.player.throttle = 0.0
	await wait(0.5)
	await shot("f_chase_with_hangers")
	# a rival close up (door paint matches the body)
	if not R.rivals.is_empty():
		var rv: Car = R.rivals[0]
		var rx: Transform3D = rv.global_transform
		await cam_at(c, rx * Vector3(-5.5, 2.2, 1.5), rv.global_position + Vector3.UP)
		await shot("g_rival_door")
		c.current = false
		main.cam.current = true
	# taxi job: route on the minimap only, no direction text
	main._start_city_mode("taxi")
	await wait(3.0)
	await shot("h_taxi_minimap")
	# GPS: no ribbon / beacon in the world, route on the minimap
	main._cancel_job()
	main.city_mode = ""
	main._set_waypoint(Vector3(-200, 0, -180))
	await wait(2.0)
	await shot("i_gps_minimap")
	print("SHOTS DONE")
	get_tree().quit()
