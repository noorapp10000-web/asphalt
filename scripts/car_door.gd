extends Node3D
## v57 — the driver's door as a real hinged shell.
## The car models are single baked scans with no articulated doors, so the
## door is a curved patch BUILT FROM THE BODY'S OWN VERTICES: a 6x5 grid of
## max-x samples over the door's footprint, edges tucked 3.5cm inboard so the
## seams sink into the body. The result follows the door's real curvature and
## is invisible when closed; it swings open on a front hinge while the
## character steps out. A dark trim copy faces inward for the open state.
## The scan keeps its own glazing, so an open door reads as a rolled-down
## window over a dark cabin.

const OPEN_ANGLE := 1.15   # rad, ~66 deg like a real door swing
const OPEN_T := 0.42
const CLOSE_T := 0.34
const NZ := 5              # z segments
const NY := 4              # y segments
const TUCK := 0.035        # boundary ring sinks into the body

var sx := 1.0              # +1 = driver side is +x, -1 = -x
var _open_yaw := 0.0
var _open_pitch := 0.0     # scissor doors rotate up around the x axis
var _scissor := false
var _pivot: Node3D         # real baked door pivot (null = overlay patch)
var _handle_local := Vector3.ZERO   # interior handle in pivot space (v58)
var _sill_local := Vector3.ZERO     # door-card top, pivot space (v58)
var _has_handle := false

static var _fit_cache := {}

## Grid[(NZ+1)*(NY+1)] of surface points (car-local) over the door area.
static func _sample(car: Node3D, za: float, zb: float, y0: float, y1: float, sx: float) -> Array:
	var key := str(car.get("id"))
	if _fit_cache.has(key):
		return _fit_cache[key]
	var pts := []
	pts.resize((NZ + 1) * (NY + 1))
	var body := car.get_node_or_null("Model/Body") as MeshInstance3D
	var V := PackedVector3Array()
	if body and body.mesh:
		# Body hangs under Model, not directly under the car root: chain the
		# relative transforms (global_transform is invalid pre-tree-entry)
		var rel := Transform3D.IDENTITY
		var n: Node = body
		while n != null and n != car:
			rel = n.transform * rel
			n = n.get_parent()
		var keys: Array = []
		if car.get("profile") != null:
			keys = car.profile.get("paint_mat", [])
		for si in body.mesh.get_surface_count():
			var src := body.mesh.surface_get_material(si)
			if not keys.is_empty() and not (src and String(src.resource_name) in keys):
				continue
			var sv: PackedVector3Array = body.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
			for v in sv:
				V.append(rel * v)
	var lo_z := minf(za, zb)
	var hi_z := maxf(za, zb)
	var cz := (hi_z - lo_z) / NZ
	var cy := (y1 - y0) / NY
	# single pass: bucket every paint vert into its cell, keep the max x
	var cells := []
	cells.resize(NZ * NY)
	cells.fill(0.0)
	for v in V:
		if v.x * sx < 0.1 or v.z < lo_z - cz or v.z > hi_z + cz or v.y < y0 - cy or v.y > y1 + cy:
			continue
		var ci := clampi(int((v.z - lo_z) / cz), 0, NZ - 1)
		var cj := clampi(int((v.y - y0) / cy), 0, NY - 1)
		var b := ci * NY + cj
		cells[b] = maxf(cells[b], v.x * sx)
	# each corner takes the max of its adjacent cells (fills sparse gaps too)
	var fb: float = car.body_aabb.end.x * 0.92
	for i in NZ + 1:
		for j in NY + 1:
			var x := 0.0
			for di in [-1, 0]:
				for dj in [-1, 0]:
					var ci: int = i + di
					var cj: int = j + dj
					if ci < 0 or ci >= NZ or cj < 0 or cj >= NY:
						continue
					x = maxf(x, cells[ci * NY + cj])
			if x < 0.2:
				x = fb
			var edge: bool = i == 0 or i == NZ or j == 0 or j == NY
			pts[i * (NY + 1) + j] = Vector3(sx * (x + (0.0 if edge else 0.004) - (TUCK if edge else 0.0)), y0 + (y1 - y0) * j / NY, za + (zb - za) * i / NZ)
	_fit_cache[key] = pts
	return pts

## Curved quad strip over the sampled grid, normals from the grid slope.
static func _patch(pts: Array, mat: Material, sx: float, flip: bool, inboard := 0.0) -> MeshInstance3D:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var idx := PackedInt32Array()
	for i in NZ + 1:
		for j in NY + 1:
			var p: Vector3 = pts[i * (NY + 1) + j]
			verts.append(p - Vector3(sx * inboard, 0, 0))
			# central differences for the surface normal
			var pa: Vector3 = pts[maxi(i - 1, 0) * (NY + 1) + j]
			var pb: Vector3 = pts[mini(i + 1, NZ) * (NY + 1) + j]
			var pc: Vector3 = pts[i * (NY + 1) + maxi(j - 1, 0)]
			var pd: Vector3 = pts[i * (NY + 1) + mini(j + 1, NY)]
			var n := (pb - pa).cross(pd - pc)
			if n.x * sx < 0.0:
				n = -n
			normals.append(n.normalized() * (-1.0 if flip else 1.0))
	for i in NZ:
		for j in NY:
			var a := i * (NY + 1) + j
			var b := (i + 1) * (NY + 1) + j
			if flip:
				idx.append_array([a, a + 1, b, b, a + 1, b + 1])
			else:
				idx.append_array([a, b, a + 1, b, b + 1, a + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = normals
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	return mi

static func attach(car: Node3D) -> Node3D:
	var bb: AABB = car.body_aabb
	var cp: Vector3 = car.cockpit_point
	var sx := 1.0 if cp.x >= 0.0 else -1.0
	var paint: Color = car.body_color
	# which way is the nose? lamp boxes know; both current car paths face +z
	var front_sign := 1.0
	var ha: AABB = car.head_aabb
	var ta: AABB = car.tail_aabb
	if ha.size.length() > 0.01 and ta.size.length() > 0.01:
		front_sign = signf(ha.get_center().z - ta.get_center().z)
		if front_sign == 0.0:
			front_sign = 1.0
	# v57b: the lite scene carries the car's REAL door as a baked pivot --
	# drive that instead of the overlay patch whenever it exists
	var best: Node3D = null
	var best_z := -INF
	for dn in car.door_nodes:
		if signf((dn as Node3D).position.x) != sx:
			continue
		var zz: float = (dn as Node3D).position.z * front_sign
		if zz > best_z:
			best_z = zz
			best = dn
	if best != null:
		var d2: Node3D = (load("res://scripts/car_door.gd") as GDScript).new()
		d2.sx = sx
		d2._pivot = best
		d2._scissor = best.has_meta("scissor")
		if d2._scissor:
			d2._open_pitch = 0.98
		else:
			d2._open_yaw = -sx * front_sign * OPEN_ANGLE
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
			d2._handle_local = Vector3(db.get_center().x - sx * db.size.x * 0.35, db.position.y + db.size.y * 0.62, db.position.z + db.size.z * 0.25)
			d2._sill_local = Vector3(db.get_center().x - sx * db.size.x * 0.15, db.position.y + db.size.y * 0.68, db.position.z + db.size.z * 0.5)
			d2._has_handle = true
		car.add_child(d2)
		return d2
	var ext := -front_sign   # the panel extends from the hinge toward the rear
	# vertical: rocker to the window sill
	var y0 := bb.position.y + 0.15
	var y1 := cp.y - 0.26
	var len := clampf(bb.size.z * 0.23, 0.85, 1.05)
	var hinge := clampf(cp.z + front_sign * 0.55, bb.position.z + 0.32 + (len if ext < 0.0 else 0.0), bb.end.z - 0.32 - (len if ext > 0.0 else 0.0))
	var pts := _sample(car, hinge, hinge + ext * len, y0, y1, sx)
	# materials
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = paint
	body_mat.metallic = 0.55
	body_mat.roughness = 0.32
	# drawn from both sides: an open door shows its painted inner shell (a
	# separate trim skin would punch through the curving body when closed)
	body_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = Color(0.09, 0.09, 0.1)
	trim_mat.roughness = 0.85
	# hinge pin on the door plane at the front edge, mid height
	var px: float = (pts[0 * (NY + 1) + 2] as Vector3).x
	var d: Node3D = (load("res://scripts/car_door.gd") as GDScript).new()
	d.sx = sx
	d._open_yaw = -sx * front_sign * OPEN_ANGLE
	d.position = Vector3(px, 0.0, hinge)
	var outer := _patch(pts, body_mat, sx, false)
	outer.position.x = -px
	d.add_child(outer)
	# door handle near the rear edge, just under the sill line
	var hp: Vector3 = pts[4 * (NY + 1) + 3]
	var handle := MeshInstance3D.new()
	var hb := BoxMesh.new()
	hb.size = Vector3(0.035, 0.032, 0.15)
	handle.mesh = hb
	handle.material_override = trim_mat
	handle.position = Vector3(hp.x + sx * 0.018 - px, hp.y - 0.05, hp.z + ext * 0.12)
	d.add_child(handle)
	for mi in d.find_children("*", "MeshInstance3D", true, false):
		(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	car.add_child(d)
	return d

## v58: world position of the interior handle (moves with the door swing).
func handle_world() -> Vector3:
	if _has_handle and _pivot != null:
		return _pivot.global_transform * _handle_local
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
