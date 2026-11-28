extends Node
## v55 dev (from v54_hang): the microbus door hangers ("التشعلق") + seats of coloured vans.
##   godot --path . res://tools/v54_hang.tscn
## Shots of 1 and 2 men hanging (side / front / rear / top / close), checks that
## no head is inside the roof and that the door refuses to close while they
## hang; then a coloured traffic microbus next to it (all bench rows present).
var main: Node
const People2 := preload("res://scripts/people.gd")
var out := "/tmp/v55/hang"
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
		var hpo = h.node.get_meta("hands", null)
		print("HANDS k=%d id=%s idx=%d fing=%d curl=%s mitR=%s" % [int(h.node.get_meta("hang_k", -1)), str(h.get("id", "?")), sk.find_bone("RightHandIndex1"), sk.find_bone("RightFing1"), str(hpo.curl) if hpo else "none", str(sk.get_meta("mit_Right", "-"))])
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
	# body cross-section at the door opening (left side) -> header geometry
	var invc := car.global_transform.affine_inverse()
	var bins := {}
	for mi in car.find_children("*", "MeshInstance3D", true, false):
		var m3: MeshInstance3D = mi
		if m3.mesh == null or m3.get_parent() is Skeleton3D: continue
		var xf3: Transform3D = invc * m3.global_transform
		for si in m3.mesh.get_surface_count():
			var arr = m3.mesh.surface_get_arrays(si)
			if arr.is_empty() or arr[Mesh.ARRAY_VERTEX] == null: continue
			for v in arr[Mesh.ARRAY_VERTEX]:
				var q: Vector3 = xf3 * v
				if q.x < -0.6 and absf(q.z - 0.1) < 0.12 and q.y > 1.55 and q.y < 2.2:
					var yb := int(q.y * 50.0)
					if not bins.has(yb): bins[yb] = []
					bins[yb].append(snappedf(q.x, 0.005))
	var ks := bins.keys(); ks.sort()
	for yb in ks:
		var xs: Array = bins[yb]; xs.sort()
		print("XSEC y=%.2f n=%d xs=%s" % [yb / 50.0, xs.size(), str(xs.slice(0, 3)) + ".." + str(xs.slice(xs.size() - 3))])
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
	for h in main.micro_line.hang:
		var skx: Skeleton3D = main.People.skeleton(h.node)
		var bi := skx.find_bone("RightHandIndex2")
		for f in 4:
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			for sd in ["Left", "Right"]:
				var w := People2.bone_world(skx, skx.find_bone(sd + "Hand"))
				var t := People2.bone_world(skx, skx.find_bone(sd + "HandMiddle3"))
				print("TIPDIST k=%d %s %.3f" % [int(h.node.get_meta("hang_k", -1)), sd, w.distance_to(t)])
			var hpo2 = h.node.get_meta("hands")
			print("HPKIDS ", skx.get_children().map(func(q): return q.name + ":" + q.get_class()))
			print("HPDBG tree=%s active=%s infl=%s paused=%s canproc=%s ready=%s nh=%d mode=%d" % [hpo2.is_inside_tree(), hpo2.active, hpo2.influence, get_tree().paused, skx.can_process(), hpo2._ready_ok, hpo2._hands.size(), skx.modifier_callback_mode_process])
			print("FINGER k=%d f=%d model=%s rot=%s rest=%s" % [int(h.node.get_meta("hang_k", -1)), f, h.node.get_meta("model"), str(skx.get_bone_pose_rotation(bi)), str(skx.get_bone_rest(bi).basis.get_rotation_quaternion())])
	# close-ups: hands on the frame / pillar / door edge, feet on the step
	var x: Transform3D = car.global_transform
	var close := {"hand_top": [Vector3(-1.9, 2.05, 0.45), Vector3(-0.93, 1.84, 0.12)],
		"hand_pillar": [Vector3(-1.75, 1.45, 1.35), Vector3(-0.98, 1.30, 0.62)],
		"hand_door": [Vector3(-1.8, 1.4, -1.0), Vector3(-1.0, 1.28, -0.40)],
		"feet": [Vector3(-2.1, 0.75, 0.35), Vector3(-1.0, 0.45, 0.1)],
		"back": [Vector3(-2.6, 1.5, -0.2), Vector3(-1.2, 1.3, 0.1)],
		"street": [Vector3(-3.6, 1.2, 0.15), Vector3(-1.2, 1.25, 0.1)]}
	for k in close:
		c.fov = 32.0 if k.begins_with("hand") or k == "feet" else 45.0
		c.global_position = x * close[k][0]
		c.look_at(x * close[k][1], Vector3.UP)
		await wait(0.6)
		await shot("close_" + k)
	# extreme close-ups of every hand of the hangers
	for h in main.micro_line.hang:
		var skh: Skeleton3D = People2.skeleton(h.node)
		for sd in ["Left", "Right"]:
			var hp3 := People2.bone_world(skh, skh.find_bone(sd + "HandMiddle1"))
			var vi := 0
			for off in [Vector3(-0.35, 0.05, 0.0), Vector3(-0.2, 0.1, 0.28), Vector3(-0.2, 0.1, -0.28), Vector3(-0.15, 0.32, 0.0)]:
				c.fov = 40.0
				c.global_position = hp3 + x.basis * off
				c.look_at(hp3, Vector3.UP)
				await wait(0.3)
				await shot("xc_k%d_%s_%d" % [int(h.node.get_meta("hang_k", -1)), sd, vi])
				vi += 1
	c.fov = 32.0
	c.global_position = x * close["hand_pillar"][0]
	c.look_at(x * close["hand_pillar"][1], Vector3.UP)
	for h in main.micro_line.hang:
		h.node.get_meta("hands").active = false
	await wait(0.5)
	await shot("dbg_hp_off")
	for h in main.micro_line.hang:
		h.node.get_meta("hands").active = true
		h.node.get_meta("hands").curl = 0.0
		h.node.get_meta("hands").fist = 0.0
	await wait(0.5)
	await shot("dbg_hp_curl0")
	c.fov = 45.0
	# the door must refuse to close
	var d: float = car.set_door(false)
	await wait(1.5)
	print("DOOR LOCK: set_door(false) -> %.2f  door_open=%.2f  lock=%d  %s" % [d, car.door_open, car.door_lock, "STAYS OPEN - OK" if car.door_open > 0.99 else "CLOSED - BUG"])
	get_tree().quit()
