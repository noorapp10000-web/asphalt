extends Node3D
## v55 dev: close-up of a rider's fists (grip 1.0) for each man model.
const People := preload("res://scripts/people.gd")
const HandPose := preload("res://scripts/hand_pose.gd")
func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/v55/hands")
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.8, 0.8, 0.8)
	add_child(env)
	var l := DirectionalLight3D.new(); add_child(l); l.look_at_from_position(Vector3(1, 2, 2), Vector3.ZERO)
	var c := Camera3D.new(); add_child(c); c.current = true; c.fov = 30
	for id in ["m08", "m06", "m01", "m03"]:
		var n := People.make(id)
		add_child(n)
		var ap := People.anim_player(n)
		if ap: ap.stop(); ap.active = false
		var sk := People.skeleton(n)
		sk.reset_bone_poses()
		People.set_grip(n, 1.0, 1.0, 1.0)
		n.get_meta("hands").active = false
		HandPose.apply(sk, HandPose.hands_of(sk), 1.0, 1.0, 1.0)
		var bi := sk.find_bone("RightHandIndex2")
		for sd in ["Left", "Right"]:
			var hr := sk.get_bone_global_rest(sk.find_bone(sd + "Hand"))
			var nn: Vector3 = hr.basis.orthonormalized() * HandPose.palm_normal_local(sk, sd)
			var M1 := sk.get_bone_global_rest(sk.find_bone(sd + "HandMiddle1")).origin
			var M2 := sk.get_bone_global_rest(sk.find_bone(sd + "HandMiddle2")).origin
			var M3 := sk.get_bone_global_rest(sk.find_bone(sd + "HandMiddle3")).origin
			var T3 := sk.get_bone_global_rest(sk.find_bone(sd + "HandThumb3")).origin
			var a := (M2 - M1).normalized()
			var bend := (M3 - M2) - a * (M3 - M2).dot(a)
			print("PALM %s %s n=%s bend=%s thumb_off=%s handpos=%s" % [id, sd, str(nn), str(bend.normalized()), str(T3 - hr.origin), str(hr.origin)])
		print("ISO %s rot=%s rest=%s" % [id, str(sk.get_bone_pose_rotation(bi)), str(sk.get_bone_rest(bi).basis.get_rotation_quaternion())])
		await get_tree().process_frame
		var hp := People.bone_world(sk, sk.find_bone("RightHandMiddle1"))
		for v in [["a", Vector3(0.12, 0.0, 0.22)], ["b", Vector3(0.12, 0.0, -0.22)], ["c", Vector3(0.0, -0.25, 0.02)]]:
			c.global_position = hp + v[1] + Vector3(0.0, 0.0, 0.0)
			c.look_at(hp, Vector3.UP if v[0] != "c" else Vector3.FORWARD)
			for i in 6: await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("/tmp/v55/hands/%s_%s.png" % [id, v[0]])
		n.queue_free()
	print("HANDS DONE")
	get_tree().quit()
