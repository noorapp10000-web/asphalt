class_name VanKit
## v46: microbus helpers. Splits triangles out of the merged body mesh by an
## axis-aligned box (sliding door, seat donors) and clones seats into rows.

## Returns [kept_mesh, cut_mesh]. A triangle goes to `cut` when its centroid
## lies inside `box` (and passes `xmax_abs` side test when given).
static func split_box(src: ArrayMesh, box: AABB) -> Array:
	var keep := ArrayMesh.new()
	var cut := ArrayMesh.new()
	for s in src.get_surface_count():
		if src.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var arr := src.surface_get_arrays(s)
		var V: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var I = arr[Mesh.ARRAY_INDEX]
		var idx: PackedInt32Array
		if I is PackedInt32Array and not I.is_empty():
			idx = I
		else:
			idx = PackedInt32Array(); idx.resize(V.size())
			for k in V.size(): idx[k] = k
		var ik := PackedInt32Array()
		var ic := PackedInt32Array()
		for t in range(0, idx.size(), 3):
			var c := (V[idx[t]] + V[idx[t + 1]] + V[idx[t + 2]]) / 3.0
			if box.has_point(c):
				ic.append(idx[t]); ic.append(idx[t + 1]); ic.append(idx[t + 2])
			else:
				ik.append(idx[t]); ik.append(idx[t + 1]); ik.append(idx[t + 2])
		var mat := src.surface_get_material(s)
		for pair in [[keep, ik], [cut, ic]]:
			var ids: PackedInt32Array = pair[1]
			if ids.is_empty():
				continue
			var a2 := _compact(arr, ids)
			var m: ArrayMesh = pair[0]
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a2)
			m.surface_set_material(m.get_surface_count() - 1, mat)
	return [keep, cut]

## Rebuilds vertex arrays holding only the vertices `ids` uses.
static func _compact(arr: Array, ids: PackedInt32Array) -> Array:
	var remap := {}
	var order := PackedInt32Array()
	var ni := PackedInt32Array(); ni.resize(ids.size())
	for k in ids.size():
		var o := ids[k]
		if not remap.has(o):
			remap[o] = order.size()
			order.append(o)
		ni[k] = remap[o]
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	for slot in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_COLOR, Mesh.ARRAY_TANGENT]:
		var src = arr[slot]
		if src == null:
			continue
		var n: int = src.size()
		if slot == Mesh.ARRAY_TANGENT:
			if n == 0: continue
			var t := PackedFloat32Array(); t.resize(order.size() * 4)
			for k in order.size():
				for j in 4: t[k * 4 + j] = src[order[k] * 4 + j]
			out[slot] = t
			continue
		if n == 0:
			continue
		var d = src.duplicate()
		d.resize(order.size())
		for k in order.size(): d[k] = src[order[k]]
		out[slot] = d
	out[Mesh.ARRAY_INDEX] = ni
	return out

## Copies every surface of `m` transformed by `xf` (for seat rows).
static func append_xf(dst: ArrayMesh, m: ArrayMesh, xf: Transform3D) -> void:
	var nb := xf.basis.inverse().transposed()
	for s in m.get_surface_count():
		var arr := m.surface_get_arrays(s)
		arr[Mesh.ARRAY_VERTEX] = xf * (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		if arr[Mesh.ARRAY_NORMAL] is PackedVector3Array:
			var nn: PackedVector3Array = (arr[Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate()
			for k in nn.size(): nn[k] = (nb * nn[k]).normalized()
			arr[Mesh.ARRAY_NORMAL] = nn
		arr[Mesh.ARRAY_TANGENT] = null
		dst.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		dst.surface_set_material(dst.get_surface_count() - 1, m.surface_get_material(s))

## ------------------------------------------------------------ v46 bake
## Microbus (HiAce) layout in body space: +Z forward, +X = driver (left) side.
## The sliding door is on the kerb (right, -X) side.
const DOOR_BOX := AABB(Vector3(-1.25, 0.36, -0.70), Vector3(0.39, 1.59, 1.38))
const BENCH_BOX := AABB(Vector3(-0.66, 0.62, -0.55), Vector3(1.5, 1.0, 0.77))
const BENCH_Z := -0.17          # centre of the model's own 2nd-row bench
const ROW_DZ := [-0.60, -1.20, -1.80]
## Hip points of the 14 passenger places (2 front + 4 rows of 3), body space.
static func seat_points() -> Array:
	var out := [Vector3(-0.50, 1.02, 1.02), Vector3(-0.04, 1.02, 1.02)]
	var hz := BENCH_Z + (-0.33 - BENCH_Z) * 0.92
	for r in 4:
		var dz: float = 0.0 if r == 0 else float(ROW_DZ[r - 1])
		for x in [-0.42, 0.07, 0.56]:
			var xx: float = x
			if r == 3: xx = 0.03 + (x - 0.07) * 1.08
			out.append(Vector3(xx, 0.95, (hz if r > 0 else -0.33) + dz))
	return out

static func bake_van(out: Node3D) -> void:
	var body: MeshInstance3D = out.get_node("Body")
	var parts: Array = split_box(body.mesh, DOOR_BOX)
	body.mesh = relod(parts[0])
	var door := Node3D.new()
	door.name = "SlideDoor"
	out.add_child(door)
	var dm := MeshInstance3D.new()
	dm.name = "Mesh"
	dm.mesh = relod(parts[1])
	door.add_child(dm)
	var bench: ArrayMesh = split_box(parts[0], BENCH_BOX)[1]
	var seats := ArrayMesh.new()
	for r in ROW_DZ.size():
		var last: bool = r == ROW_DZ.size() - 1
		var sx := 1.08 if last else 1.0
		var c := Vector3(0.07, 0.0, BENCH_Z)
		var b := Basis.from_scale(Vector3(sx, 1.0, 0.92))
		var to := Vector3(0.03 if last else 0.07, 0.0, BENCH_Z + float(ROW_DZ[r]))
		append_xf(seats, bench, Transform3D(b, to - b * c))
	var sm := MeshInstance3D.new()
	sm.name = "Seats"
	seats = relod(seats)
	sm.mesh = seats
	out.add_child(sm)
	out.set_meta("door_box", DOOR_BOX)
	print("VAN door tris surfaces=%d seats surfaces=%d" % [(parts[1] as ArrayMesh).get_surface_count(), seats.get_surface_count()])

## Merges surfaces sharing a material and rebuilds automatic LODs.
static func relod(m: ArrayMesh) -> ArrayMesh:
	var groups := {}
	var order := []
	for s in m.get_surface_count():
		var mat := m.surface_get_material(s)
		var arr := m.surface_get_arrays(s)
		if not groups.has(mat):
			groups[mat] = []
			order.append(mat)
		groups[mat].append(arr)
	var im := ImporterMesh.new()
	for mat in order:
		var st := SurfaceTool.new()
		for arr in groups[mat]:
			var one := SurfaceTool.new()
			one.create_from_arrays(arr)
			st.append_from(one.commit(), 0, Transform3D.IDENTITY)
		var a2 := st.commit_to_arrays()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a2, [], {}, mat)
	im.generate_lods(25.0, 60.0, [])
	return im.get_mesh()
