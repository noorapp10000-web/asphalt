extends Node3D
## v55 dev: which way do the fingers fold?  Right arm straight forward,
## palm DOWN; a correct fist folds the fingertips DOWN under the hand.
const People := preload("res://scripts/people.gd")
const HandPose := preload("res://scripts/hand_pose.gd")
func _ready() -> void:
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.8, 0.8, 0.8)
	add_child(env)
	var l := DirectionalLight3D.new(); add_child(l); l.look_at_from_position(Vector3(1, 2, 2), Vector3.ZERO)
	var c := Camera3D.new(); add_child(c); c.current = true; c.fov = 30
	var k := 0
	for fx in [0.0, 1.0]:
		var n := People.make("m08")
		add_child(n)
		n.position = Vector3(k * 3.0, 0, 0)
		var ap := People.anim_player(n)
		if ap: ap.stop(); ap.active = false
		var sk := People.skeleton(n)
		sk.reset_bone_poses()
		n.get_meta("hands").active = false
		var sh := People.bone_world(sk, sk.find_bone("RightArm"))
		var fwd := n.global_transform.basis.z
		People.reach(sk, "Right", sh + fwd * 0.55 - Vector3.UP * 0.05, -Vector3.UP + n.global_transform.basis.x * -0.3)
		People.orient_hand(sk, "Right", fwd, -Vector3.UP)
		HandPose.apply(sk, HandPose.hands_of(sk), fx, fx, fx)
		sk.force_update_all_bone_transforms()
		var hp := People.bone_world(sk, sk.find_bone("RightHandMiddle1"))
		var tip := People.bone_world(sk, sk.find_bone("RightHandMiddle3"))
		print("FOLD fist=%s tip_below_knuckle=%.3f" % [fx, hp.y - tip.y])
		var side := n.global_transform.basis.x
		c.global_position = hp + side * -0.35 + Vector3.UP * 0.02
		c.look_at(hp, Vector3.UP)
		for i in 6: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/v55/fold_%d.png" % k)
		k += 1
	get_tree().quit()
