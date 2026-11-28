extends Node
## v52 dev: traffic collision audit. Counts real car-vs-car contacts (contact
## monitor enabled only in this tool), overlaps, flips, speeds, lane changes,
## bike splits. The camera player is parked off the road so it never blocks.
##   godot --path . res://tools/v52_traffic.tscn -- --mode=free --nohud
var main: Node
var shots := "/tmp/v52/shots"
var hits := {}
var hit_log := []
func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(shots)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	run()

func wait(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < sec * 1000.0:
		await get_tree().process_frame

func _hit(b: Node, c: Node) -> void:
	if not (b is Car) or b == main.player: return
	var a := mini(b.get_instance_id(), c.get_instance_id())
	var z := maxi(b.get_instance_id(), c.get_instance_id())
	var k := "%d_%d" % [a, z]
	var now := Time.get_ticks_msec()
	if hits.has(k) and now - int(hits[k]) < 4000: return
	hits[k] = now
	var dv: float = (c.linear_velocity - b.linear_velocity).length() * 3.6
	var fc: Vector3 = c.global_transform.basis.z
	var fb: Vector3 = b.global_transform.basis.z
	hit_log.append("%s(%s) x %s(%s) rel=%.0fkmh at %s | A dir=%s v=%.0f gap=%.1f lane=%d lat=%.1f/%.1f rr=%s | B dir=%s v=%.0f gap=%.1f lane=%d lat=%.1f/%.1f rr=%s" % [c.id, "B" if c.is_bike else "C", b.id, "B" if b.is_bike else "C", dv, str(Vector2i(c.global_position.x, c.global_position.z)),
		str(Vector2(snappedf(fc.x, 0.1), snappedf(fc.z, 0.1))), c.speed_kmh, c.ai_lead_gap, c.ai_lane, c.ai_lat, c.ai_lat_goal, c.has_meta("runs_red"),
		str(Vector2(snappedf(fb.x, 0.1), snappedf(fb.z, 0.1))), b.speed_kmh, b.ai_lead_gap, b.ai_lane, b.ai_lat, b.ai_lat_goal, b.has_meta("runs_red")])

func run() -> void:
	await wait(3.0)
	if main.mode != main.Mode.FREE:
		main.start_free_roam()
	await wait(2.0)
	# park the player on the pavement so it never blocks a lane
	if not "--keep-player" in OS.get_cmdline_user_args():
		main.player.global_position = Vector3(-12.5, 0.6, -42.0)
		main.player.linear_velocity = Vector3.ZERO
		main.player.freeze = true
	var dur := 120
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dur="): dur = int(a.substr(6))
	for c in main.traffic:
		c.contact_monitor = true
		c.max_contacts_reported = 4
		c.body_entered.connect(_hit.bind(c))
	var lanes0 := {}
	for c in main.traffic: lanes0[c] = c.ai_lane
	var lc := 0
	var splits := 0
	var steps := dur / 5
	for i in steps:
		await wait(5.0)
		var act := 0; var sp := 0.0; var stopped := 0; var flips := 0; var over := 0; var reds := 0; var noreason := 0
		for c in main.traffic:
			if c.process_mode == Node.PROCESS_MODE_DISABLED: continue
			act += 1
			sp += c.speed_kmh
			if c.speed_kmh < 5.0:
				stopped += 1
				if c.has_meta("red_light"): reds += 1
				elif float(c.ai_lead_gap) > 12.0:
					noreason += 1
					var rc = c.ai_ray.get_collider() if c.ai_ray and c.ai_ray.is_colliding() else null
					print("FREE %s bike=%s ped=%s ray=%s thr=%.2f brk=%.2f gear=%d sel=%s up=%.2f jw=%.1f pos=%s" % [c.id, c.is_bike, c.get_meta("ped_block", "-"), (rc.name + ":" + rc.get_class()) if rc else "-", c.throttle, c.brake_in, c.gear, c.selector, c.global_transform.basis.y.y, c.ai_jn_wait, str(Vector2i(c.global_position.x, c.global_position.z))])
			if c.global_transform.basis.y.y < 0.55: flips += 1
			if c.ai_lane != lanes0[c]: lc += 1; lanes0[c] = c.ai_lane
			if c.is_bike and not c.ai_bike_calm and c.ai_lead_gap < 22.0: splits += 1
			for o in main.traffic:
				if o != c and o.get_instance_id() > c.get_instance_id() and o.process_mode != Node.PROCESS_MODE_DISABLED and o.global_position.distance_to(c.global_position) < (1.2 if (c.is_bike or o.is_bike) else 2.2):
					over += 1
		print("V52 t=%ds active=%d avg=%.0fkmh stopped=%d(red %d, free %d) flips=%d overlaps=%d contacts=%d lanechg=%d splitting=%d fps=%d" % [(i + 1) * 5, act, sp / maxf(1, act), stopped, reds, noreason, flips, over, hit_log.size(), lc, splits, Engine.get_frames_per_second()])
		if DisplayServer.get_name() != "headless" and i % 4 == 0:
			get_viewport().get_texture().get_image().save_png("%s/t_%d.png" % [shots, i])
	print("PLAYER at ", main.player.global_position, " vis=", main.player.visible)
	for c in main.traffic:
		if c.process_mode == Node.PROCESS_MODE_DISABLED or c.speed_kmh > 3.0: continue
		var f: Vector3 = c.global_transform.basis.z
		print("STOP %s pos=%s dir=%s gap=%.1f lkmh=%.0f pl=%s red=%s jn=%.0f cap=%.0f lat=%.1f/%.1f stuck=%.1f" % [c.id, str(Vector2i(c.global_position.x, c.global_position.z)), str(Vector2(snappedf(f.x, 0.1), snappedf(f.z, 0.1))), c.ai_lead_gap, c.ai_lead_kmh, c.ai_lead_player, c.has_meta("red_light"), float(c.get_meta("near_jn", 999.0)), c.ai_cap_kmh, c.ai_lat, c.ai_lat_goal, c.ai_stuck])
	for h in hit_log: print("HIT ", h)
	print("V52 DONE contacts=%d per_min=%.1f lanechanges=%d" % [hit_log.size(), hit_log.size() * 60.0 / dur, lc])
	get_tree().quit()
