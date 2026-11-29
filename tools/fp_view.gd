extends Node3D
const People := preload("res://scripts/people.gd")
const CarScript := preload("res://scripts/car.gd")
## v60 test: what the player actually sees in the first-person cockpit cam.
## Replicates main.gd's driver seat positioning + fp bone folds so the shot
## carries the neck/chest that --check the real issue.
## godot --path . tools/fp_view.tscn -- --car=corolla --near=0.12 --foldneck=1 --out=/tmp/shots/fp
func _ready() -> void:
	var car_id := "corolla"
	var near := 0.025
	var foldneck := false
	var out := "/tmp/shots/fp"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--car="): car_id = a.substr(6)
		elif a.begins_with("--near="): near = float(a.substr(7))
		elif a.begins_with("--foldneck="): foldneck = a.substr(11) == "1"
		elif a.begins_with("--out="): out = a.substr(6)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.65, 0.8)
	env.environment.ambient_light_color = Color(0.85, 0.85, 0.9)
	env.environment.ambient_light_energy = 0.8
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 20, 0)
	add_child(sun)
	var c: VehicleBody3D = CarScript.new()
	c.freeze = true
	add_child(c)
	c.setup(car_id, {}, true)
	c.set_cabin_view(true)
	if c.interior: c.interior.visible = true
	var xf := c.global_transform
	# driver, seated and positioned exactly like _pose_driver's head slide
	var body: Node3D = People.make_player("m01")
	c.add_child(body)
	body.transform = Transform3D(Basis.from_scale(Vector3.ONE * float(body.get_meta("s", 1.0))), Vector3.ZERO)
	People.pose_seated(body, xf.basis.z.normalized(), xf.basis.y.normalized(), -xf.basis.x.normalized())
	var sk := People.skeleton(body)
	if sk:
		var head := sk.find_bone("Head")
		if head >= 0:
			var want: Vector3 = xf * (c.cockpit_point + Vector3(0, -0.06, -0.14))
			body.global_position += want - People.bone_world(sk, head)
		for i in 3: await get_tree().process_frame
		# v40/v60 fp folds: head (always in fp), legs, and optionally neck
		var hb := sk.find_bone("Head")
		if hb >= 0: sk.set_bone_pose_scale(hb, Vector3.ONE * 0.001)
		for bn in ["LeftUpLeg", "RightUpLeg"]:
			var lb: int = sk.find_bone(bn)
			if lb >= 0: sk.set_bone_pose_scale(lb, Vector3.ONE * 0.001)
		if foldneck:
			var nb: int = sk.find_bone("Neck")
			if nb >= 0: sk.set_bone_pose_scale(nb, Vector3.ONE * 0.001)
		People.hide_head(body, true)
	# camera: exact mode-3 rig placement (incl. the v45 eye-head variant)
	var cam := Camera3D.new()
	add_child(cam)
	cam.make_current()
	var eye: Vector3 = xf * c.cockpit_point
	if bool(c.profile.get("eye_head", false)) and sk:
		var hbx: int = sk.find_bone("Head")
		if hbx >= 0:
			eye = People.bone_world(sk, hbx) + xf.basis.y.normalized() * 0.07 - xf.basis.z.normalized() * 0.03
	cam.global_transform = Transform3D(xf.basis * Basis(Vector3.UP, PI), eye)
	cam.rotate_object_local(Vector3.UP, float(c.profile.get("view_yaw", 0.0)))
	cam.rotate_object_local(Vector3.RIGHT, float(c.profile.get("view_pitch", 0.035)))
	cam.fov = float(c.profile.get("view_fov", 76.0))
	cam.near = near
	for i in 45: await get_tree().process_frame
	var suffix := "_fold" if foldneck else "_base"
	get_viewport().get_texture().get_image().save_png("%s_%s%s.png" % [out, car_id, suffix])
	print("FPVIEW saved near=", near, " foldneck=", foldneck)
	get_tree().quit()
