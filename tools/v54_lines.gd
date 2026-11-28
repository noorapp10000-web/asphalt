extends Node
## v54 dev: microbus LINES + stops audit.
##   godot --path . res://tools/v54_lines.tscn -- [--race=40] [--lines=40]
## A) builds many random lines (every one checked drivable), prints them and
##    dumps them to /tmp/v54/lines.json (drawn into a map by a script);
## B) starts the microbus job 3 times: a new line each time, rivals race on it;
## C) real stops: get-off-only, get-on-only, a man hangs, a 2nd man hangs
##    beside him, a rider gets off while 2 hang (they step down, one takes the
##    free seat), door stays open while anybody hangs.
var main: Node
var out := "/tmp/v54/lines"
var contacts := 0
var _seen := {}
var R

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	run()

func wait(sec: float) -> void:
	# v55: `-- --slow=N` stretches the waits on a very slow software renderer
	var k := 1.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--slow="): k = float(a.substr(7))
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < sec * 1000.0 * k:
		await get_tree().process_frame

func shot(n: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])
	print("SHOT ", n)

func _hit(b: Node, c: Node) -> void:
	if not (b is Car):
		return
	var k := "%d_%d" % [mini(b.get_instance_id(), c.get_instance_id()), maxi(b.get_instance_id(), c.get_instance_id())]
	var now := Time.get_ticks_msec()
	if _seen.has(k) and now - int(_seen[k]) < 4000:
		return
	_seen[k] = now
	contacts += 1

func ml():
	return main.micro_line

func state(tag: String) -> void:
	print("%s: seated=%d hanging=%d door_open=%.2f door_lock=%d" % [tag, ml().pax(), ml().hang.size(), main.player.door_open, main.player.door_lock])

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var race := 40
	var nlines := 40
	for a in args:
		if a.begins_with("--race="): race = int(a.substr(7))
		if a.begins_with("--lines="): nlines = int(a.substr(8))
	await wait(3.0)
	main._start_micro_mode()
	await wait(2.0)
	R = main.micro_route
	# ---------------------------------------------------------------- A
	var dump := []
	var names := {}
	var kinds := {}
	for i in nlines:
		R.new_line()
		names[R.line_name] = true
		kinds[R.line_kind] = int(kinds.get(R.line_kind, 0)) + 1
		var pts := []
		for p in R.path: pts.append([snappedf(p.x, 0.1), snappedf(p.z, 0.1)])
		var sl := []
		for s in R.slots: sl.append([snappedf((s.curb as Vector3).x, 0.1), snappedf((s.curb as Vector3).z, 0.1)])
		dump.append({"name": R.line_name_en, "name_ar": R.line_name, "kind": R.line_kind, "len": R.length, "corners": R.corners.map(func(v): return [v.x, v.y]), "path": pts, "slots": sl})
	var f := FileAccess.open("/tmp/v54/lines.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(dump))
	f.close()
	print("LINES built=%d distinct names=%d kinds=%s" % [nlines, names.size(), str(kinds)])
	# ---------------------------------------------------------------- B
	for c in main.traffic:
		c.contact_monitor = true
		c.max_contacts_reported = 4
		c.body_entered.connect(_hit.bind(c))
	var prev := ""
	for j in (0 if "--noB" in args else 3):
		main._cancel_job()
		await wait(0.5)
		main._start_job("micro")
		await wait(1.5)
		var sig: String = R._last_sig
		print("JOB %d line=%s / %s kind=%s len=%.0f slots=%d rivals=%d groups=%d different_from_last=%s player_off_line=%.1f" % [j, R.line_name_en, R.line_name, R.line_kind, R.length, R.slots.size(), R.rivals.size(), R.groups.size(), str(sig != prev), R.project(main.player.global_position).y]); print("   player at ", main.player.global_position)
		prev = sig
		for c in R.rivals:
			if not c.body_entered.is_connected(_hit.bind(c)):
				c.contact_monitor = true
				c.max_contacts_reported = 4
				c.body_entered.connect(_hit.bind(c))
		main.hud.visible = true
		await wait(1.0)
		await shot("job%d_start" % j)
		if race > 0:
			main.player.handbrake = true
			var s0 := {}
			var dist := {}
			for c in R.rivals:
				s0[c] = R.project(c.global_position).x
				dist[c] = 0.0
			var c0 := contacts
			for t in race / 10:
				await wait(10.0)
				for c in R.rivals:
					if not is_instance_valid(c): continue
					var sp: float = R.project(c.global_position).x
					var adv: float = fposmod(sp - float(s0[c]), R.length)
					if adv < R.length * 0.8: dist[c] += adv
					s0[c] = sp
			var dl := []
			for c in R.rivals:
				if is_instance_valid(c): dl.append(int(dist[c]))
			main.player.handbrake = false
			print("JOB %d rivals drove %s m in %ds wall, fps=%d, contacts=%d, groups now=%d" % [j, str(dl), race, Engine.get_frames_per_second(), contacts - c0, R.groups.size()])
	# ---------------------------------------------------------------- C
	main.player.freeze = false
	var c3 := Camera3D.new()
	add_child(c3)
	c3.fov = 50
	var sl0: Dictionary = {}
	for cand in R.slots:
		if float(cand.pull) > 0.5 and (cand.curb as Vector3).distance_to(main.player.global_position) > 30.0:
			sl0 = cand
			break
	if sl0.is_empty(): sl0 = R.slots[R.slots.size() / 2]
	for g0 in R.groups.duplicate(): R.remove_group(g0)
	var vp: Vector3 = sl0.van
	var d: Vector3 = sl0.dir
	main.player.global_transform = Transform3D(Basis.looking_at(-d, Vector3.UP), vp + Vector3.UP * 0.7 + d * 0.2)
	main.player.linear_velocity = Vector3.ZERO
	await wait(1.5)
	main.player.handbrake = true
	main.player.freeze = true
	var s_here: float = R.project(main.player.global_position).x
	var L: float = R.length
	ml().clear_all()
	ml().seat_now(12)
	ml().give_rides(s_here, L)
	for dd in ml().seats:
		if not (dd as Dictionary).is_empty():
			dd.bs = s_here; dd.ride = 600.0; dd.asked = true
	state("START (12 seated)")
	var cam_at := func(v: Vector3, at: Vector3):
		var x: Transform3D = main.player.global_transform
		c3.global_position = x * v
		c3.look_at(x * at, Vector3.UP)
		c3.current = true
	# C1: two get off, nobody waiting
	var offs := []
	for i in ml().seats.size():
		if not (ml().seats[i] as Dictionary).is_empty() and offs.size() < 2: offs.append(i)
	await main._micro_line_stop({}, offs, s_here)
	state("C1 get-off only (2 off, 0 on)")
	# C2: three get on (nobody off) -> 13 seated
	var g := _group(sl0, ["m02", "f03", "m04"])
	await main._micro_line_stop(g, [], s_here)
	state("C2 get-on only (3 waiting)")
	# C3: van has 1 seat; 2 men waiting -> 1 sits, 1 hangs
	g = _group(sl0, ["m05", "m06"])
	await main._micro_line_stop(g, [], s_here)
	state("C3 full: 2 men (1 sits, 1 hangs)")
	cam_at.call(Vector3(-5.0, 1.6, 1.4), Vector3(-1.0, 1.2, 0.1))
	await wait(0.8)
	await shot("c3_one_hanging")
	# C3b: try to close the door with a man on it
	main.player.set_door(false)
	await wait(1.5)
	state("C3b door close refused?")
	# C4: another man comes -> hangs beside the first
	g = _group(sl0, ["m07"])
	await main._micro_line_stop(g, [], s_here)
	state("C4 second man hangs beside him")
	await wait(0.6)
	await shot("c4_two_hanging")
	# C5: a woman waits while it is full -> she stays on the kerb
	g = _group(sl0, ["f05"])
	await main._micro_line_stop(g, [], s_here)
	state("C5 woman waits for the next one (full)")
	# C6: one seated rider gets off while 2 hang -> they step down, he gets out,
	# one hanger takes his seat, the other gets back on the step
	var one := -1
	for i in ml().seats.size():
		if not (ml().seats[i] as Dictionary).is_empty(): one = i
	cam_at.call(Vector3(-5.5, 1.7, 1.0), Vector3(-1.4, 1.0, 0.1))
	main._micro_line_stop({}, [one], s_here)
	await wait(1.4)
	await shot("c6_hangers_stepped_down")
	await wait(9.0)
	state("C6 rider off while 2 hang -> 1 seat freed")
	await shot("c6_after")
	# C7: a hanger's own stop -> he jumps down, the door stays open for the
	# other one (the game's own stop logic does it: we only stand still)
	if not ml().hang.is_empty():
		ml().hang[0].bs = s_here - 500.0
		ml().hang[0].ride = 505.0
		print("C7 want off: ", ml().wanting_off(s_here, L))
		await wait(7.0)
	state("C7 hanger got off at his stop")
	await shot("c7_after")
	# C8: a seat comes free -> the last hanger sits -> door finally closes
	var ok8 := false
	for i in ml().seats.size():
		var dd: Dictionary = ml().seats[i]
		if not dd.is_empty() and not ok8:
			dd.bs = s_here - 500.0
			dd.ride = 505.0
			ok8 = true
	await wait(9.0)
	state("C8 seat freed, nobody hanging -> door shut")
	await shot("c8_after")
	print("V54 LINES DONE")
	get_tree().quit()

func _group(sl: Dictionary, ids: Array) -> Dictionary:
	for g0 in R.groups.duplicate(): R.remove_group(g0)
	var g: Dictionary = R._new_group(sl, ids.size())
	g.ids = ids.duplicate()
	R._show_group(g, true)
	return g
