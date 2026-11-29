extends Node3D
## v60 — the driver's door is ALWAYS the car model's own door mesh.
## Cars whose source carries door sub-meshes get them hinged at bake
## (bake_cars.gd "doors"); single-shell scans (Corolla) get the real door
## CUT out of the body at bake (bake_cars.gd "door_cut") — same original
## vertices, same spot, hinged on the door's own front edge. No overlay,
## no duplicate, no fake door is ever built: if a car has no real door
## node, attach() returns null and the enter/exit flow skips the swing.

const OPEN_ANGLE := 1.15   # rad, ~66 deg like a real door swing
const OPEN_T := 0.42
const CLOSE_T := 0.34

var sx := 1.0              # +1 = driver side is +x, -1 = -x
var _open_yaw := 0.0
var _open_pitch := 0.0     # scissor doors rotate up around the x axis
var _scissor := false
var _pivot: Node3D         # the car's real baked door pivot
var _handle_local := Vector3.ZERO   # interior handle in pivot space (v58)
var _sill_local := Vector3.ZERO     # door-card top, pivot space (v58)
var _ext_handle_local := Vector3.ZERO   # exterior pull handle, pivot space (v60)
var _has_handle := false

static func attach(car: Node3D) -> Node3D:
	var cp: Vector3 = car.cockpit_point
	var sx := 1.0 if cp.x >= 0.0 else -1.0
	# which way is the nose? lamp boxes know; both current car paths face +z
	var front_sign := 1.0
	var ha: AABB = car.head_aabb
	var ta: AABB = car.tail_aabb
	if ha.size.length() > 0.01 and ta.size.length() > 0.01:
		front_sign = signf(ha.get_center().z - ta.get_center().z)
		if front_sign == 0.0:
			front_sign = 1.0
	# the lite scene carries the car's REAL door as a baked pivot -- drive
	# that. If the model has no real door, no door: never fake one.
	var best: Node3D = null
	var best_z := -INF
	for dn in car.door_nodes:
		if signf((dn as Node3D).position.x) != sx:
			continue
		var zz: float = (dn as Node3D).position.z * front_sign
		if zz > best_z:
			best_z = zz
			best = dn
	if best == null:
		return null
	var d: Node3D = (load("res://scripts/car_door.gd") as GDScript).new()
	d.sx = sx
	d._pivot = best
	d._scissor = best.has_meta("scissor")
	if d._scissor:
		d._open_pitch = 0.98
	else:
		d._open_yaw = -sx * front_sign * OPEN_ANGLE
	# v58: interior handle rides the door -- rear edge, just under the sill,
	# on the cabin face; measured from the door's own local box
	var db := AABB()
	var first := true
	for mi in best.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		if m.mesh == null:
			continue
		for si in m.mesh.get_surface_count():
			var vs: PackedVector3Array = m.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
			var xf := best.global_transform.affine_inverse() * m.global_transform
			for v in vs:
				var lv: Vector3 = xf * v
				db = AABB(lv, Vector3.ZERO) if first else db.expand(lv)
				first = false
	if not first:
		# pivot space: hinge front = z 0, door extends to -z (rear)
		d._handle_local = Vector3(db.get_center().x - sx * db.size.x * 0.35, db.position.y + db.size.y * 0.62, db.position.z + db.size.z * 0.25)
		d._sill_local = Vector3(db.get_center().x - sx * db.size.x * 0.15, db.position.y + db.size.y * 0.68, db.position.z + db.size.z * 0.5)
		# v60: exterior pull handle -- outer skin, belt line, rear third
		d._ext_handle_local = Vector3(db.get_center().x + sx * db.size.x * 0.5, db.position.y + db.size.y * 0.45, db.position.z + db.size.z * 0.28)
		d._has_handle = true
	car.add_child(d)
	return d

## v58: world position of the interior handle (moves with the door swing).
func handle_world() -> Vector3:
	if _has_handle and _pivot != null:
		return _pivot.global_transform * _handle_local
	return global_position

## v60: world position of the exterior pull handle (moves with the swing).
func ext_handle_world() -> Vector3:
	if _has_handle and _pivot != null:
		return _pivot.global_transform * _ext_handle_local
	return global_position

## v58: top of the door card midway back — where a hand pushes off.
func sill_world() -> Vector3:
	if _has_handle and _pivot != null:
		return _pivot.global_transform * _sill_local
	return global_position

func set_open(f: float) -> void:
	var n: Node3D = _pivot if _pivot != null else self
	if _scissor:
		n.rotation.x = _open_pitch * f
	else:
		n.rotation.y = _open_yaw * f

func open_door() -> void:
	var tw := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_method(set_open, 0.0, 1.0, OPEN_T)
	await tw.finished

func close_door() -> void:
	var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_method(set_open, 1.0, 0.0, CLOSE_T)
	await tw.finished
