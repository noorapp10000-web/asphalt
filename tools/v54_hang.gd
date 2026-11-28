extends Node
## v54 dev: the microbus door hangers ("التشعلق") + seats of coloured vans.
##   godot --path . res://tools/v54_hang.tscn
## Shots of 1 and 2 men hanging (side / front / rear / top / close), checks that
## no head is inside the roof and that the door refuses to close while they
## hang; then a coloured traffic microbus next to it (all bench rows present).
var main: Node
var out := "/tmp/v54/hang"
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
func heads(car: Node3D) -> void:
	var inv := car.global_transform.affine_inverse()
	for h in main.micro_line.hang:
		var sk: Skeleton3D = main.People.skeleton(h.node) if "People" in main else null
		if sk == null:
			sk = (h.node as Node).find_children("*", "Skeleton3D", true, false)[0]
		for bn in ["Head", "head_end", "LeftFoot", "RightFoot", "LeftHand", "RightHand", "Hips"]:
			var b := sk.find_bone(bn)
			if b < 0: continue
			var p: Vector3 = inv * (sk.global_transform * sk.get_bone_global_pose(b).origin)
			print("HANG k=%d %s local=(%.2f, %.2f, %.2f)" % [int(h.node.get_meta("hang_k", -1)), bn, p.x, p.y, p.z])
		var hb := sk.find_bone("Head")
		var hp: Vector3 = inv * (sk.global_transform * sk.get_bone_global_pose(hb).origin)
		var inside_roof := hp.x > -1.02 and hp.y > 1.6
		print("HEAD CHECK k=%d %s" % [int(h.node.get_meta("hang_k", -1)), "INSIDE ROOF!" if inside_roof else "outside the van - OK"])
func views(tag: String, car: Node3D, c: Camera3D) -> void:
	var x: Transform3D = car.global_transform
	var vs := {"side": [Vector3(-5.2, 1.4, 0.2), Vector3(-1.1, 1.2, 0.1)], "front": [Vector3(-3.4, 1.5, 4.2), Vector3(-1.1, 1.2, 0.1)],
		"rear": [Vector3(-3.6, 1.6, -4.2), Vector3(-1.1, 1.2, 0.1)], "top": [Vector3(-2.8, 4.8, 0.1), Vector3(-1.1, 1.0, 0.1)],
		"close": [Vector3(-2.6, 1.9, 1.6), Vector3(-1.05, 1.5, 0.15)], "low": [Vector3(-3.0, 0.5, 0.9), Vector3(-1.0, 1.2, 0.1)]}
	for k in vs:
		c.global_position = x * vs[k][0]
		c.look_at(x * vs[k][1], Vector3.UP)
		await wait(0.6)
		await shot("%s_%s" % [tag, k])
func run() -> void:
	await wait(3.0)
	main.start_free_roam()
	Save.data.selected = "hiace"
	main.spawn_player(main.city.spawn_xform)
	await wait(2.0)
	main._micro_attach()
	main.player.handbrake = true
	main.player.freeze = true
	main.hud.visible = false
	var car: Node3D = main.player
	main.micro_line.seat_now(14)
	var c := Camera3D.new()
	add_child(c)
	c.fov = 45
	c.current = true
	# one man hanging
	main.micro_line.hang_now(1, 0.0, 1400.0)
	var t0 := Time.get_ticks_msec()
	while car.door_open < 0.99 and Time.get_ticks_msec() - t0 < 30000:
		await get_tree().process_frame
	await wait(0.5)
	heads(car)
	await views("one", car, c)
	# a second man squeezes in beside him
	main.micro_line.hang_now(1, 0.0, 1400.0)
	await wait(0.5)
	heads(car)
	await views("two", car, c)
	# the door must refuse to close
	var d: float = car.set_door(false)
	await wait(1.5)
	print("DOOR LOCK: set_door(false) -> %.2f  door_open=%.2f  lock=%d  %s" % [d, car.door_open, car.door_lock, "STAYS OPEN - OK" if car.door_open > 0.99 else "CLOSED - BUG"])
	# coloured traffic microbus next to us: all bench rows
	for paint in [3, 5]:
		var tv: Car = Car.new()
		tv.setup("hiace", {"paint": paint}, false)
		main.add_child(tv)
		tv.freeze = true
		tv.global_transform = car.global_transform.translated_local(Vector3(4.2, 0, 0)) if paint == 3 else car.global_transform.translated_local(Vector3(-5.0, 0, 6.0))
		tv.set_door(true)
		await wait(1.5)
		print("TRAFFIC VAN paint=%d seats node=%s rows=%s" % [paint, str(tv.van_seats != null), str(tv.van_seats.mesh.get_surface_count() if tv.van_seats else 0)])
		var x2: Transform3D = tv.global_transform
		c.global_position = x2 * Vector3(-3.2, 1.7, -0.3)
		c.look_at(x2 * Vector3(0.0, 0.9, -1.0), Vector3.UP)
		await wait(0.8)
		await shot("traffic_van_%d_inside" % paint)
		c.global_position = x2 * Vector3(-6.5, 1.6, 0.0)
		c.look_at(x2 * Vector3(0.0, 1.0, -0.4), Vector3.UP)
		await wait(0.8)
		await shot("traffic_van_%d_side" % paint)
		tv.queue_free()
	get_tree().quit()
