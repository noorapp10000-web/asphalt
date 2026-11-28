extends Node
## v48 dev: automated gameplay check of the Sayeda Zeinab district.
## Loads scenes/main.tscn (micro mode), drives the microbus from the old
## city north into the district, hits a speed bump and a building, reads the
## traffic lights and takes day / night screenshots.
##   godot --path . res://tools/v48_drive.tscn -- --mode=micro --nohud
var main: Node
const WorldData := preload("res://scripts/world_data.gd")
var out := "/tmp/shots"
func _enter_tree() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
var log_lines: Array = []

func L(s: String) -> void:
	print("V48TEST ", s)

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	run()

func wait(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < sec * 1000.0:
		await get_tree().process_frame

func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func shot(nm: String) -> void:
	await frames(6)
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, nm])
	L("shot " + nm)

func place(p: Vector3, yaw: float) -> void:
	var car: RigidBody3D = main.player
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.global_transform = Transform3D(Basis(Vector3.UP, yaw), p)
	for i in 30: await get_tree().physics_frame

func drive(sec: float, steer := 0.0) -> Dictionary:
	var car: RigidBody3D = main.player
	Input.action_press("throttle")
	if steer < 0.0: Input.action_press("left")
	if steer > 0.0: Input.action_press("right")
	var vmax := 0.0
	var ymin := 99.0
	var ymax := -99.0
	var p0 := car.global_position
	var vlast := 0.0
	var hit := 0.0
	for f in int(sec * 60.0):
		await get_tree().physics_frame
		var v := car.linear_velocity.length()
		if vlast - v > 2.0: hit = maxf(hit, (vlast - v) * 3.6)
		vlast = v
		vmax = maxf(vmax, car.linear_velocity.length())
		ymin = minf(ymin, car.global_position.y)
		ymax = maxf(ymax, car.global_position.y)
	Input.action_release("throttle"); Input.action_release("left"); Input.action_release("right")
	return {"from": p0, "to": car.global_position, "vmax_kmh": vmax * 3.6, "y_range": ymax - ymin, "v_end_kmh": car.linear_velocity.length() * 3.6, "sudden_stop_kmh": hit}

func run() -> void:
	await wait(3.0)
	while main.player == null:
		await frames(5)
	await wait(2.0)
	for cl in main.find_children("*", "CanvasLayer", true, false):
		(cl as CanvasLayer).visible = false
	var city: Node = main.city
	L("player %s at %s mode=%s" % [String(main.player.id), main.player.global_position, main.get("city_mode")])
	L("map_min=%s size=%s grid=%dx%d" % [WorldData.MAP_MIN, WorldData.MAP_SIZE, WorldData.GRID_W, WorldData.GRID_H])
	var nv := 0
	for ch in city.get_children():
		if String(ch.name).begins_with("V48"): nv += 1
	L("v48 nodes in baked city: %d" % nv)
	main.time_of_day = 12.0
	var shots_only := "--shots-only" in OS.get_cmdline_user_args()
	if not shots_only:
		await _drive_tests(city)
	await _shots(city)

func _drive_tests(city: Node) -> void:
	# 1) drive from the old city north across the ring road into the district (main axis x = 0)
	await place(Vector3(4.0, 0.3, -230.0), PI)   # facing -Z (north)
	var r := await drive(16.0)
	L("drive old->district %s" % [r])
	L("fell_through=%s" % [main.player.global_position.y < -1.0])
	await shot("01_drive_into_district")
	for k in 4:
		await place(Vector3(3.5 + (k % 3) * 3.5, 0.3, -230.0), PI)
		r = await drive(16.0)
		L("repeat %d high-speed run into the square: %s fell_through=%s" % [k, r, main.player.global_position.y < -1.0])
		# 2) GPS: route from the old city to the square
	var path: PackedVector2Array = []
	if city.road_grid:
		var a: Vector2i = city.world_to_cell(Vector3(0, 0, -100))
		var b: Vector2i = city.world_to_cell(Vector3(0, 0, -600))
		path = city.road_grid.get_point_path(a, b)
	L("gps path old city -> district points=%d" % path.size())
	# 3) speed bump: find bump colliders in the district and drive over one
	var bumps := []
	await get_tree().physics_frame
	var space: PhysicsDirectSpaceState3D = main.player.get_world_3d().direct_space_state
	for sx in [-270.0, -180.0, 180.0, 270.0]:
		var z := -300.0
		while z > -630.0:
			var q := PhysicsRayQueryParameters3D.create(Vector3(sx + 2.0, 3.0, z), Vector3(sx + 2.0, -1.0, z))
			q.exclude = [main.player.get_rid()]
			var h: Dictionary = space.intersect_ray(q)
			if h and h.position.y > 0.06 and h.position.y < 0.2:
				bumps.append(Vector3(sx + 2.0, h.position.y, z))
				z -= 4.0
			z -= 0.25
	L("v48 bump colliders found by raycast on side streets: %d first=%s" % [bumps.size(), bumps[0] if bumps.size() > 0 else null])
	if bumps.size() > 0:
		var bp: Vector3 = bumps[0]
		await place(Vector3(bp.x, 0.3, bp.z + 25.0), PI)
		r = await drive(6.0)
		L("over bump at %s: %s" % [bp, r])
	await place(Vector3(-140.0, 0.3, -367.0), PI * 0.5)
	r = await drive(10.0)
	L("east street run (bumps) %s" % [r])
	# 4) building collision: drive into the block south of the square from the street
	await place(Vector3(-140.0, 0.3, -372.0), PI)   # north, straight into the row-1 block
	r = await drive(8.0)
	L("drive into block/buildings %s" % [r])
	# 5) traffic lights
	var seen := {}
	for k in 32:
		seen[city.signal_state(0, 0, "z")] = true
		await wait(1.0)
	L("signal states seen in 32s: %s" % [seen.keys()])
func _shots(city: Node) -> void:
	# traffic light cycle (shared city timing, v48 lights use the same materials)
	var cyc := []
	var t0: float = city.get("_signal_time")
	for k in 60:
		city.set("_signal_time", t0 + k * 1.0)
		cyc.append(city.signal_state(0, 0, "z"))
	city.set("_signal_time", t0)
	L("signal cycle (1 s steps): %s" % ["".join(PackedStringArray(cyc))])
	# 6) landmark screenshots (fixed camera via main flycam)
	var cams := [["02_square", Vector3(30, 14, -430), Vector3(0, 2, -460)], ["03_axis", Vector3(6, 6, -300), Vector3(0, 3, -420)],
		["04_mosque", Vector3(133.75, 16.2, -237.5), Vector3(133.75, 14.2, -343.0)], ["05_hawari", Vector3(-132.25, 1.9, -462), Vector3(-133.75, 2.6, -505)],
		["06_roofs", Vector3(-98.75, 32, -436), Vector3(-133.75, 8, -505)], ["07_footbridge", Vector3(6, 2.5, -370), Vector3(0, 5, -415)],
		["08_corniche", Vector3(40, 3, -644), Vector3(0, 1.5, -655)], ["09_hospital", Vector3(133.75, 12.2, -336), Vector3(133.75, 8.2, -436.3)],
		["10_police", Vector3(95, 45, -46), Vector3(135, 4, -46)], ["11_church", Vector3(-135, 8, 105.5), Vector3(-135, 8, 63.4)],
		["12_aerial", Vector3(0, 160, -200), Vector3(0, 0, -480)]]
	for c in cams:
		main.set("_flycam", [c[1], c[2]])
		await place(c[1] + Vector3(0, -200, 0), 0.0)
		await wait(2.5)
		await shot(String(c[0]) + "_day")
	# 7) night
	main.time_of_day = 21.5
	main._update_daylight()
	city.update_lamps(Vector3(0, 2, -460))
	await wait(3.0)
	L("night factor %s" % [city.get("_night_f")])
	for c in [cams[0], cams[1], cams[3], cams[5]]:
		main.set("_flycam", [c[1], c[2]])
		await wait(2.5)
		await shot(String(c[0]) + "_night")
	L("DONE")
	get_tree().quit()
