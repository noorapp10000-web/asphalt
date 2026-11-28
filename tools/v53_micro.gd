extends Node
## v53 dev: microbus line audit.
##   godot --path . res://tools/v53_micro.tscn -- [--dur=120] [--shots]
## Starts the microbus mode, checks the long line, the kerbside riders and
## the rival microbuses (contacts / overlaps / stuck / pick-ups), then runs a
## real stop beside a group (boarding, full van, men hanging on the door).
var main: Node
var shots := "/tmp/v53/shots"
var contacts := 0
var hit_log := []
var _seen := {}

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(shots)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	run()

func wait(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < sec * 1000.0:
		await get_tree().process_frame

func shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [shots, name])
	print("SHOT ", name)

func _hit(b: Node, c: Node) -> void:
	if not (b is Car):
		return
	var k := "%d_%d" % [mini(b.get_instance_id(), c.get_instance_id()), maxi(b.get_instance_id(), c.get_instance_id())]
	var now := Time.get_ticks_msec()
	if _seen.has(k) and now - int(_seen[k]) < 4000:
		return
	_seen[k] = now
	contacts += 1
	hit_log.append("%s%s x %s%s rel=%.0f at %s" % [c.id, "(RIVAL)" if c.has_meta("rival") else "", b.id, "(RIVAL)" if b.has_meta("rival") else "", (c.linear_velocity - b.linear_velocity).length() * 3.6, str(Vector2i(c.global_position.x, c.global_position.z))])

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var dur := 120
	for a in args:
		if a.begins_with("--dur="): dur = int(a.substr(6))
	await wait(3.0)
	main._start_micro_mode()
	await wait(2.0)
	var R = main.micro_route
	print("LINE length=%.0f m points=%d slots=%d rivals=%d groups=%d" % [R.length, R.path.size(), R.slots.size(), R.rivals.size(), R.groups.size()])
	var north := 0
	for p in R.path:
		if p.z < -280.0: north += 1
	print("LINE points in Sayeda Zeinab district: %d / %d" % [north, R.path.size()])
	print("PLAYER on line: ", R.project(main.player.global_position))
	print("DOOR paint check: ", _door_paint(main.player))
	for c in R.rivals:
		print("RIVAL door paint: ", _door_paint(c))
	await shot("01_start")
	# --- rivals race on their own, player parked on the pavement ---------
	main.player.freeze = true
	main.player.global_position = Vector3(-14.0, 0.6, -40.0)
	for c in main.traffic:
		c.contact_monitor = true
		c.max_contacts_reported = 4
		c.body_entered.connect(_hit.bind(c))
	var taken0 := 0
	var steps := dur / 10
	var s0 := {}
	for c in R.rivals: s0[c] = R.project(c.global_position).x
	var dist := {}
	for c in R.rivals: dist[c] = 0.0
	var boards := [0]
	for i in steps:
		await wait(10.0)
		var line := ""
		for c in R.rivals:
			var sp: float = R.project(c.global_position).x
			var adv := fposmod(sp - float(s0[c]), R.length)
			if adv < R.length * 0.8: dist[c] += adv
			s0[c] = sp
			line += " [%s v=%.0f pax=%d busy=%s off=%.1f red=%s stop=%s gap=%.0f cap=%.0f proc=%s]" % [str(Vector2i(c.global_position.x, c.global_position.z)), c.speed_kmh, int(c.get_meta("pax", 0)), c.has_meta("busy"), R.project(c.global_position).y, c.has_meta("red_light"), str(c.get_meta("stop_at", "-")), c.ai_lead_gap, c.ai_cap_kmh, c.process_mode != Node.PROCESS_MODE_DISABLED]
		var over := 0
		for c in R.rivals:
			for o in main.traffic:
				if o != c and o.process_mode != Node.PROCESS_MODE_DISABLED and o.global_position.distance_to(c.global_position) < 2.2:
					over += 1
		print("T=%ds groups=%d contacts=%d overlaps=%d fps=%d%s" % [(i + 1) * 10, R.groups.size(), contacts, over, Engine.get_frames_per_second(), line])
	for c in R.rivals:
		print("RIVAL drove %.0f m in %ds" % [dist[c], dur])
	for h in hit_log: print("HIT ", h)
	if "--race-only" in args:
		get_tree().quit()
		return
	# --- the player's own stop beside a group -----------------------------
	main.player.freeze = false
	var g: Dictionary = R.groups[0] if not R.groups.is_empty() else {}
	g = {}
	var sl: Dictionary = {}
	for cand in R.slots:
		if float(cand.pull) > 0.5:
			sl = cand
			break
	if sl.is_empty(): sl = R.slots[3]
	g = R._new_group(sl, 3)
	var ids: Array = g.ids
	ids[0] = "m01"
	ids[1] = "f01" if People_has("f01") else "m02"
	ids[2] = "m03"
	var right: Vector3 = sl.right
	var d: Vector3 = sl.dir
	var vp: Vector3 = sl.van
	main.player.global_transform = Transform3D(Basis.looking_at(-d, Vector3.UP), vp + Vector3.UP * 0.7 + d * 0.2)
	main.player.linear_velocity = Vector3.ZERO
	# 13 riders on board: one seat left -> 1 sits, the woman waits, 1 man hangs
	main.micro_line.seat_now(13)
	main.micro_line.give_rides(R.project(vp).x, R.length)
	main.cam_mode = 0
	await wait(1.0)
	main.player.handbrake = true
	await shot("02_group_waiting")
	for k in 9:
		var pr2 = R.project(main.player.global_position)
		print("DBG t=%d pr=%s v=%.1f busy=%s nodes=%d taken=%s has=%s door_d=%.1f" % [k, str(pr2), main.player.speed_kmh, main.micro_line.busy, (g.nodes as Array).size(), str(g.taken), R.groups.has(g), main.micro_line.door_world().distance_to(sl.curb)])
		await wait(1.0)
	await shot("03_boarding")
	await wait(8.0)
	print("AFTER STOP seated=%d hanging=%d group_left=%s" % [main.micro_line.pax(), main.micro_line.hang.size(), str(R.groups.has(g))])
	# riders with their own stop: two of them want off here
	var L2: float = R.length
	var s_here: float = R.project(main.player.global_position).x
	var n_off := 0
	for d2 in main.micro_line.seats:
		if not (d2 as Dictionary).is_empty() and n_off < 2:
			d2.bs = s_here - 400.0
			d2.ride = 410.0
			n_off += 1
	print("WANT OFF: ", main.micro_line.wanting_off(s_here, L2))
	main.player.handbrake = false
	await wait(0.5)
	main.player.handbrake = true
	await wait(10.0)
	print("AFTER ALIGHT seated=%d hanging=%d" % [main.micro_line.pax(), main.micro_line.hang.size()])
	# make sure the second man also hangs
	main.micro_line.hang_now(2, R.project(vp).x, R.length)
	print("HANGING now=%d (max 2)" % main.micro_line.hang.size())
	pass
	await wait(1.0)
	await shot("04_hanging")
	pass
	main.cam_mode = 1
	await wait(1.0)
	await shot("05_hanging_cam1")
	# overhead camera on the door
	var c3 := Camera3D.new()
	add_child(c3)
	var pxf: Transform3D = main.player.global_transform
	var eye: Vector3 = pxf * Vector3(-4.2, 2.0, 0.6)
	c3.global_position = eye
	c3.look_at(pxf * Vector3(-1.0, 1.1, 0.2), Vector3.UP)
	c3.fov = 50
	c3.current = true
	await wait(0.6)
	await shot("06_hang_close")
	c3.global_position = pxf * Vector3(-3.2, 1.5, 3.8)
	c3.look_at(pxf * Vector3(-1.0, 1.1, 0.2), Vector3.UP)
	await wait(0.6)
	await shot("07_hang_front")
	c3.current = false
	main.cam.current = true
	# a rival up close (door colour)
	if not R.rivals.is_empty():
		var rv: Car = R.rivals[0]
		var c4 := Camera3D.new()
		add_child(c4)
		c4.global_position = rv.global_transform * Vector3(-5.0, 2.0, 1.0)
		c4.look_at(rv.global_position + Vector3.UP, Vector3.UP)
		c4.current = true
		await wait(0.6)
		await shot("08_rival")
		c4.current = false
		main.cam.current = true
	print("V53 DONE")
	get_tree().quit()

func People_has(id: String) -> bool:
	return (load("res://scripts/people.gd").ped_ids() as Array).has(id)

func _door_paint(c: Car) -> String:
	if c.slide_door_mesh == null:
		return "no door"
	var out := []
	for si in c.slide_door_mesh.mesh.get_surface_count():
		var m = c.slide_door_mesh.get_surface_override_material(si)
		if m and c.std_paint.has(m):
			out.append("surface %d painted %s" % [si, (m as StandardMaterial3D).albedo_color.to_html(false)])
	return ", ".join(out) if not out.is_empty() else "NOT painted"
