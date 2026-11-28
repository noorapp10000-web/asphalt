extends Node
## v54 dev: rival microbuses on several NEW lines.
##   godot --headless --path . res://tools/v54_race.tscn -- [--lines=4] [--dur=60]
## For each line: player parked on the line, rivals race / pick up / drop off.
## Reports rival contacts, stuck rivals (still > 12 s with no reason) and
## pick-ups.
var main: Node
var contacts := 0
var rival_contacts := 0
var _seen := {}
var hits := []
func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	run()
func wait(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < sec * 1000.0:
		await get_tree().process_frame
func _hit(b: Node, c: Node) -> void:
	if not (b is Car):
		return
	var k := "%d_%d" % [mini(b.get_instance_id(), c.get_instance_id()), maxi(b.get_instance_id(), c.get_instance_id())]
	var now := Time.get_ticks_msec()
	if _seen.has(k) and now - int(_seen[k]) < 4000:
		return
	_seen[k] = now
	contacts += 1
	if c.has_meta("rival") or b.has_meta("rival"):
		rival_contacts += 1
		hits.append("%s%s x %s%s rel=%.0f km/h at %s" % [c.id, "(RIVAL)" if c.has_meta("rival") else "", b.id, "(RIVAL)" if b.has_meta("rival") else "", (c.linear_velocity - b.linear_velocity).length() * 3.6, str(Vector2i(c.global_position.x, c.global_position.z))])
func run() -> void:
	var nl := 4
	var dur := 60
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lines="): nl = int(a.substr(8))
		if a.begins_with("--dur="): dur = int(a.substr(6))
	await wait(3.0)
	main._start_micro_mode()
	await wait(1.0)
	var R = main.micro_route
	for li in nl:
		main._cancel_job()
		await wait(0.3)
		# park off the line so the job puts us on it
		main._start_job("micro")
		await wait(1.0)
		for c in main.traffic:
			if not c.contact_monitor:
				c.contact_monitor = true
				c.max_contacts_reported = 4
			if not c.body_entered.is_connected(_hit.bind(c)):
				c.body_entered.connect(_hit.bind(c))
		main.player.handbrake = true
		var rc0 := rival_contacts
		var still := {}
		var stuck := 0
		var moving_s := 0
		var active_s := 0
		for t in dur:
			await wait(1.0)
			for c in R.rivals:
				if not is_instance_valid(c) or c.process_mode == Node.PROCESS_MODE_DISABLED:
					continue
				active_s += 1
				var reason: bool = c.has_meta("busy") or c.has_meta("red_light") or c.has_meta("safe_gap") or c.ai_lead_gap < 12.0
				if c.speed_kmh > 4.0:
					moving_s += 1
					still[c] = 0
				elif not reason:
					still[c] = int(still.get(c, 0)) + 1
					if int(still[c]) == 12:
						stuck += 1
						print("   STUCK rival at ", Vector2i(c.global_position.x, c.global_position.z), " off line ", snappedf(R.project(c.global_position).y, 0.1))
		print("LINE %d %s (%s, %.0f m): rivals=%d active-moving=%d%% rival contacts=%d stuck=%d groups=%d" % [li, R.line_name_en, R.line_kind, R.length, R.rivals.size(), int(100.0 * moving_s / maxf(active_s, 1)), rival_contacts - rc0, stuck, R.groups.size()])
		main.player.handbrake = false
	for h in hits: print("HIT ", h)
	print("V54 RACE DONE total contacts=%d rival=%d" % [contacts, rival_contacts])
	get_tree().quit()
