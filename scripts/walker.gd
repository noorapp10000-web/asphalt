extends CharacterBody3D
## v27 — the player on foot (third person). Same throttle/brake/steer inputs
## as the car: forward/back walks, left/right turns, handbrake = run.
## Feet follow the ground (sidewalk curbs included) with a downward ray; the
## capsule sits above the ankles so it never snags on curbs but still bumps
## into walls, poles and cars.

const People := preload("res://scripts/people.gd")

var char_id := "m01"
var model: Node3D
var move_fwd := 0.0
var turn := 0.0
var running := false
var speed := 0.0
var knocked := 0.0
var auto_target := Vector3.INF   # scripted walk (to a car door)

func setup(id: String) -> void:
	char_id = id
	model = People.make_player(id)
	add_child(model)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.28
	cap.height = 1.25
	cs.shape = cap
	cs.position.y = 0.55 + 0.625
	add_child(cs)
	collision_layer = 8
	collision_mask = 1 | 2
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	People.play_idle(model)

func knock(vel: Vector3) -> void:
	if knocked > 0.0:
		return
	knocked = 3.5
	var ap := People.anim_player(model)
	if ap: ap.pause()
	model.rotation.y = atan2(-vel.x, -vel.z) - rotation.y
	var tw := create_tween().set_parallel()
	tw.tween_property(model, "rotation:x", -PI * 0.5, 0.4)
	tw.tween_property(self, "global_position", global_position + vel.normalized() * minf(vel.length() * 0.25, 4.0), 0.5)
	if get_parent().has_method("_on_walker_hit"):
		get_parent()._on_walker_hit(vel.length())

func _physics_process(dt: float) -> void:
	if knocked > 0.0:
		knocked -= dt
		if knocked <= 0.0:
			var tw := create_tween()
			tw.tween_property(model, "rotation", Vector3.ZERO, 0.7)
		_snap_ground(dt)
		return
	var want := 0.0
	if auto_target != Vector3.INF:
		var d := auto_target - global_position
		d.y = 0
		if d.length() < 0.12:
			want = 0.0
		else:
			rotation.y = lerp_angle(rotation.y, atan2(d.x, d.z), 1.0 - exp(-10.0 * dt))
			want = minf(1.3, d.length() * 3.0)
	else:
		rotation.y -= turn * 2.6 * dt
		want = move_fwd * (4.6 if running and move_fwd > 0.0 else 1.5)
		if move_fwd < 0.0:
			want = move_fwd * 0.9
	speed = move_toward(speed, want, dt * 6.0)
	var fwd := global_transform.basis.z
	velocity = fwd * speed
	move_and_slide()
	_snap_ground(dt)
	if absf(speed) > 0.08:
		People.play_walk(model, absf(speed))
		var ap := People.anim_player(model)
		if ap and speed < 0.0:
			ap.speed_scale = -ap.speed_scale
	else:
		People.play_idle(model)

func _snap_ground(dt: float) -> void:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.0, global_position + Vector3.DOWN * 3.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		global_position.y = lerpf(global_position.y, hit.position.y, 1.0 - exp(-18.0 * dt))
