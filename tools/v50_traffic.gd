extends Node
## v50 dev: traffic sanity check (overlaps, flips, speeds, bikes, horns).
##   godot --path . res://tools/v50_traffic.tscn -- --mode=free --nohud
var main: Node
var shots := "/tmp/v50/shots"
func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(shots)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	run()

func wait(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < sec * 1000.0:
		await get_tree().process_frame

func run() -> void:
	await wait(3.0)
	if main.mode != main.Mode.FREE:
		main.start_free_roam()
	await wait(2.0)
	var pos0 := {}
	var flips_tot := 0
	var over_tot := 0
	for i in 8:
		await wait(5.0)
		var tr: Array = main.traffic
		var flips := 0; var over := 0; var sp := 0.0; var bsp := 0.0; var nb := 0; var vsp := 0.0; var nv := 0; var horns := 0; var act := 0; var slow_red := 0; var slow_lead := 0; var slow_other := 0
		for c in tr:
			if c.process_mode == Node.PROCESS_MODE_DISABLED: continue
			act += 1
			if c.global_transform.basis.y.y < 0.55: flips += 1
			if c._horn_p and c._horn_p.playing: horns += 1
			if c.speed_kmh < 5.0:
				if c.has_meta("red_light"): slow_red += 1
				elif c.ai_lead_gap < 10.0: slow_lead += 1
				else: slow_other += 1
			if c.is_bike: bsp += c.speed_kmh; nb += 1
			elif bool(c.profile.get("van", false)): vsp += c.speed_kmh; nv += 1
			else: sp += c.speed_kmh
			for o in tr:
				if o != c and o.get_instance_id() > c.get_instance_id() and o.global_position.distance_to(c.global_position) < (1.6 if (c.is_bike or o.is_bike) else 2.8):
					over += 1
		flips_tot += flips; over_tot += over
		var ncar: int = act - nb - nv
		var screen := get_viewport().get_texture()
		print("V50 t=%ds active=%d cars=%.0fkmh vans=%.0fkmh(n%d) bikes=%.0fkmh(n%d) flipped=%d overlaps=%d horns=%d fps=%d slow red/lead/other=%d/%d/%d" % [(i + 1) * 5, act, sp / maxf(1, ncar), vsp / maxf(1, nv), nv, bsp / maxf(1, nb), nb, flips, over, horns, Engine.get_frames_per_second(), slow_red, slow_lead, slow_other])
		if DisplayServer.get_name() != "headless" and screen:
			screen.get_image().save_png("%s/traffic_%d.png" % [shots, i])
	print("V50 DONE flips_total=%d overlaps_total=%d" % [flips_tot, over_tot])
	get_tree().quit()
