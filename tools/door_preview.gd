extends Node3D
## v57 dev: render the door + step-out sequence standalone for self-review.
## godot --path . tools/door_preview.tscn -- --stage=open --out=/tmp/shots/door --car=fusion
const People := preload("res://scripts/people.gd")
const CarDoorScript := preload("res://scripts/car_door.gd")

func _ready() -> void:
	var out := "/tmp/shots/door"
	var stage := "open"
	var car_id := "fusion"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		elif a.begins_with("--stage="): stage = a.substr(8)
		elif a.begins_with("--car="): car_id = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	# ground
	var g := MeshInstance3D.new()
	var gm := PlaneMesh.new()
	gm.size = Vector2(400, 400)
	g.mesh = gm
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.35, 0.34, 0.33)
	g.material_override = gmat
	add_child(g)
	# environment + sun
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var psm := ProceduralSkyMaterial.new()
	psm.sky_horizon_color = Color(0.75, 0.78, 0.85)
	psm.ground_horizon_color = Color(0.75, 0.78, 0.85)
	sky.sky_material = psm
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 1.0
	e.ambient_light_sky_contribution = 1.0
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_white = 6.0
	env.environment = e
	add_child(env)
	# match the game's midday sun (scripts/main.gd _update_daylight at t=12)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-PI * 0.45 - 0.08, PI + 0.6, 0)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 30.0
	add_child(sun)
	# car
	var car: VehicleBody3D = (load("res://scripts/car.gd") as GDScript).new()
	add_child(car)
	car.setup(car_id, {"paint": 2}, false)
	var wbox := AABB(Vector3(0.40, -0.05, 0.90), Vector3(2.2, 1.3, 1.35))
	for mi in car.find_children("*", "MeshInstance3D", true, false):
		var mm: Mesh = mi.mesh
		if mm == null: continue
		var xff: Transform3D = mi.get_global_transform()
		for ss in mm.get_surface_count():
			var arr := mm.surface_get_arrays(ss)
			var V: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var hit := 0
			for p in V:
				if wbox.has_point(xff * p): hit += 1
			if hit > 0:
				print("WVERT ", car.get_path_to(mi), " surf=", ss, " verts=", hit, " vis=", mi.is_visible_in_tree())
	for px in car.find_children("*", "MeshInstance3D", true, false):
		if "roxy" in px.name:
			print("PXY ", car.get_path_to(px), " vis=", px.visible, " b=", px.visibility_range_begin)
	var hide_list := ["Model/Proxy"]
	for a2 in OS.get_cmdline_user_args():
		if a2.begins_with("--hide="):
			for h in a2.substr(7).split(","): hide_list.append(h)
	for pxn in hide_list:
		var px: Node = car.get_node_or_null(pxn)
		if px and px is Node3D:
			(px as Node3D).visible = false
			print("HID ", pxn)
	car.freeze = true
	var bb: AABB = car.body_aabb
	var cp: Vector3 = car.cockpit_point
	var sx := 1.0 if cp.x >= 0.0 else -1.0
	# door
	var door = CarDoorScript.attach(car)
	if stage != "closed":
		door.set_open(1.0)
	# door/out positions identical to main.gd
	var dp := Vector3((bb.end.x + 0.55) * sx, car.global_position.y - 0.4, cp.z + 0.15)
	var side := (dp - Vector3(0, dp.y, 0)).normalized()
	side.y = 0
	side = side.normalized()
	var out_p: Vector3 = dp - side * 0.35
	# character
	var body: Node3D = People.make_player("m01")
	add_child(body)
	if stage == "closed":
		body.queue_free()
	elif stage == "out":
		body.global_position = out_p
		body.rotation.y = atan2(side.x, side.z)
		People.play_idle(body)
		door.set_open(0.0)
	elif stage in ["reach", "swing", "footdown", "half", "rise", "ehandle", "eswing", "efoot", "educk", "esit"]:
		# v58 staged exit solver: same seat solve, then pose_getout per stage
		body.rotation.y = 0.0
		var ap := People.anim_player(body)
		if ap:
			ap.stop()
			ap.active = false
		People.pose_seated(body, Vector3(0, 0, 1), Vector3.UP, Vector3(-1, 0, 0))
		var sk := People.skeleton(body)
		if sk:
			var hd := sk.find_bone("Head")
			if hd >= 0:
				body.global_position += (cp + Vector3(0, -0.06, -0.14)) - People.bone_world(sk, hd)
		# measure: seated hips / pedal feet / rest hip height
		var hips0 := People.bone_world(sk, sk.find_bone("Hips"))
		var pedal_l := People.bone_world(sk, sk.find_bone("LeftFoot"))
		var pedal_r := People.bone_world(sk, sk.find_bone("RightFoot"))
		sk.reset_bone_poses()
		sk.force_update_all_bone_transforms()
		var hips_h := People.bone_world(sk, sk.find_bone("Hips")).y - body.global_position.y
		var dside := "Left" if sx > 0.0 else "Right"
		var out_dir := Vector3(sx, 0, 0)
		# first step lands just outside the sill (not at the walking destination)
		var plant_o := Vector3((bb.end.x + 0.06) * sx, 0.02, cp.z + 0.25)
		var plant_i := Vector3(out_p.x - sx * 0.22, 0.02, out_p.z - 0.12)
		var p := {
			"door_side": dside, "out": out_dir,
			"pedal_o": pedal_l if dside == "Left" else pedal_r,
			"pedal_i": pedal_r if dside == "Left" else pedal_l,
			"plant_o": plant_o, "plant_i": plant_i,
			"handle_p": door.handle_world(), "grip": 0.0, "handle": 0.0,
			"lean": -0.06, "crouch": 0.0, "twist": 0.0,
			"foot_out": 0.0, "foot_in": 0.0, "hips": hips0,
		}
		match stage:
			"reach":
				door.set_open(0.0)
				p.handle = 1.0; p.grip = 0.7; p.twist = 0.12
				p.handle_p = door.handle_world()
			"swing":
				door.set_open(0.55)
				p.handle = 1.0; p.grip = 0.7; p.twist = 0.28; p.lean = -0.02
				p.handle_p = door.handle_world()
			"footdown":
				door.set_open(1.0)
				p.foot_out = 1.0; p.crouch = 0.35; p.lean = 0.24; p.twist = 0.18
				p.hips = hips0 + out_dir * 0.16 + Vector3.UP * 0.05
				p.support = 1.0; p.support_p = door.sill_world()
			"half":
				door.set_open(1.0)
				p.foot_out = 1.0; p.foot_in = 0.3; p.crouch = 1.0; p.lean = 0.55; p.twist = 0.06
				p.hips = hips0 + Vector3.UP * 0.34 + out_dir * 0.34 + Vector3(0, 0, 0.10)
				p.support = 0.8; p.support_p = door.sill_world()
			"rise":
				door.set_open(1.0)
				p.foot_out = 1.0; p.foot_in = 1.0; p.crouch = 0.0; p.lean = 0.02
				p.hips = Vector3(out_p.x, hips_h, out_p.z)   # preview ground is y=0
			# v60 staged ENTRY (mirror of the exit) -- preview of main.gd's phases
			"ehandle":
				door.set_open(0.0)
				p.foot_out = 1.0; p.foot_in = 1.0; p.crouch = 0.0; p.lean = 0.02
				p.hips = Vector3(out_p.x, hips_h, out_p.z)
				p.handle = 1.0; p.grip = 0.7; p.twist = 0.12
				p.handle_p = door.ext_handle_world()
			"eswing":
				door.set_open(0.55)
				p.foot_out = 1.0; p.foot_in = 1.0; p.crouch = 0.0; p.lean = 0.06
				p.hips = Vector3(out_p.x, hips_h, out_p.z)
				p.handle = 1.0; p.grip = 0.7; p.twist = 0.24
				p.handle_p = door.ext_handle_world()
			"efoot":
				door.set_open(1.0)
				p.foot_out = 0.0; p.foot_in = 1.0; p.crouch = 0.4; p.lean = 0.3; p.twist = 0.14
				p.hips = Vector3(out_p.x, hips_h, out_p.z) + out_dir * 0.1 - Vector3.UP * 0.12
				p.support = 1.0; p.support_p = door.sill_world()
			"educk":
				door.set_open(1.0)
				p.foot_out = 0.0; p.foot_in = 0.4; p.crouch = 0.85; p.lean = 0.5; p.twist = 0.06
				p.hips = hips0 + out_dir * 0.12 + Vector3.UP * 0.10
				p.support = 0.7; p.support_p = door.sill_world()
			"esit":
				door.set_open(1.0)
				p.foot_out = 0.0; p.foot_in = 0.0; p.crouch = 0.25; p.lean = 0.05
				p.hips = hips0
		People.pose_getout(body, Vector3(0, 0, 1), Vector3.UP, Vector3(-1, 0, 0), p)
	else:
		# seat solve identical to main.gd _exit_car
		body.rotation.y = 0.0
		var ap := People.anim_player(body)
		if ap:
			ap.stop()
			ap.active = false
		People.pose_seated(body, Vector3(0, 0, 1), Vector3.UP, Vector3(-1, 0, 0))
		var sk := People.skeleton(body)
		if sk:
			var hd := sk.find_bone("Head")
			if hd >= 0:
				body.global_position += (cp + Vector3(0, -0.06, -0.14)) - People.bone_world(sk, hd)
		if stage == "mid":
			body.global_position = body.global_position.lerp(out_p, 0.55)
			body.rotation.y = lerp_angle(0.0, atan2(side.x, side.z), 0.9)
	# camera: driver-side 3/4, plus a close-up of the door hinge area
	var cam := Camera3D.new()
	add_child(cam)
	cam.current = true
	cam.fov = 45
	var look := Vector3(sx * bb.end.x * 0.7, 0.85, cp.z + 0.2)
	var views := [
		[look + Vector3(sx * 2.6, 0.9, 2.4), look],
		[look + Vector3(sx * 1.7, 0.55, -1.6), look + Vector3(0, 0.1, 0)],
		[look + Vector3(sx * 3.4, 1.3, -3.0), look],
		[Vector3(sx * (bb.end.x + 1.15), 0.8, cp.z + 1.1), Vector3(sx * bb.end.x * 0.55, 0.42, cp.z + 0.1)],
		[Vector3(sx * (bb.end.x + 0.85), 1.0, cp.z - 1.15), Vector3(sx * bb.end.x * 0.6, 0.55, cp.z + 0.35)],
	]
	var pixview := 3
	for a0 in OS.get_cmdline_user_args():
		if a0.begins_with("--pixview="):
			pixview = int(a0.trim_prefix("--pixview="))
	var i := 0
	for v in views:
		cam.position = v[0]
		cam.look_at(v[1], Vector3.UP)
		for k in 10: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("%s_%s_%d.png" % [out, stage, i])
		if i == pixview:
			var hits := []
			var targets := [Vector2(782, 410)]
			for a in OS.get_cmdline_user_args():
				if a.begins_with("--pix="):
					var pp: PackedStringArray = a.trim_prefix("--pix=").split(",")
					if targets.size() == 1 and targets[0] == Vector2(782, 410):
						targets.clear()
					targets.append(Vector2(float(pp[0]), float(pp[1])))
			for mi in car.find_children("*", "MeshInstance3D", true, false):
				if not mi.visible: continue
				var mm: Mesh = mi.mesh
				if mm == null: continue
				var xff: Transform3D = mi.get_global_transform()
				for ss in mm.get_surface_count():
					var arr := mm.surface_get_arrays(ss)
					var V: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
					var I2 = arr[Mesh.ARRAY_INDEX]
					var idxs: PackedInt32Array = I2 if I2 is PackedInt32Array and not (I2 as PackedInt32Array).is_empty() else PackedInt32Array(range(V.size()))
					var fwd: Vector3 = -cam.global_transform.basis.z
					for t in range(0, idxs.size() - 2, 3):
						var c: Vector3 = xff * ((V[idxs[t]] + V[idxs[t+1]] + V[idxs[t+2]]) / 3.0)
						if cam.is_position_behind(c): continue
						var sp := cam.unproject_position(c)
						for tg in targets:
							if sp.distance_to(tg) < 40.0:
								var dep: float = (c - cam.global_position).dot(fwd)
								hits.append([dep, car.get_path_to(mi), ss, t / 3, c, mm.surface_get_material(ss), tg])
			for tg in targets:
				var th := []
				for h3 in hits:
					if h3[6] == tg: th.append(h3)
				if th.is_empty(): continue
				th.sort_custom(func(a2, b2): return a2[0] < b2[0])
				var d0: float = th[0][0]
				var n2 := 0
				for h2 in th:
					if h2[0] > d0 + 0.06 or n2 >= 4: break
					n2 += 1
					print("PIX ", tg, " -> ", h2[1], " s", h2[2], " t", h2[3], " @", h2[4], " d=", snappedf(h2[0], 0.001), " mat=", (h2[5].albedo_color if h2[5] is StandardMaterial3D else h2[5]))
		i += 1
	print("SHOTS DONE ", out, " ", stage)
	get_tree().quit()
