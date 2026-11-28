extends Node
var main: Node
func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	run()
func wait(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < sec * 1000.0:
		await get_tree().process_frame
func run() -> void:
	await wait(3.0)
	main._start_micro_mode()
	await wait(1.0)
	main.player.freeze = true
	main.player.global_position = Vector3(-14.0, 0.6, -40.0)
	var R = main.micro_route
	for i in 70:
		await wait(1.0)
		var l := "t=%d" % i
		for c in R.rivals:
			var nm := ""
			var ex := ""
			if c.global_position.distance_to(Vector3(14, 0, -92)) < 40.0:
				# who is ahead?
				var f: Vector3 = c.global_transform.basis.z
				var best = null; var bd := 99.0
				for o in main.traffic + [main.player]:
					if o == c: continue
					var d: Vector3 = o.global_position - c.global_position
					if d.dot(f) > 0 and d.dot(f) < bd and absf(d.dot(f.cross(Vector3.UP))) < 3.0:
						bd = d.dot(f); best = o
				ex = " ahead=%s@%.0f(v%.0f red=%s rival=%s)" % [best.id if best else "-", bd, best.speed_kmh if best else 0.0, best.has_meta("red_light") if best else false, best.has_meta("rival") if best else false]
			l += " | %s v=%.0f red=%s gap=%.1f lk=%.0f jw=%.1f thr=%.1f br=%.1f idx=%d busy=%s stop=%s%s" % [str(Vector2i(c.global_position.x, c.global_position.z)), c.speed_kmh, str(c.get_meta("red_light", "-")).substr(0,4), c.ai_lead_gap, c.ai_lead_kmh, c.ai_jn_wait, c.throttle, c.brake_in, c.ai_index, c.has_meta("busy"), str(c.get_meta("stop_at", "-")).substr(0,4), ex]
		print(l)
	get_tree().quit()
