extends SceneTree

const Save := preload("res://scripts/save.gd")   # autoload alias: -s mode skips autoloads
## Offline car baker (run once on desktop, results ship with the game):
##   godot --headless --path . -s tools/bake_cars.gd
## v24: for every car it loads the source GLB, normalises it (+Z forward,
## real length, ground at y=0), splits wheels / steering wheel / lamps by the
## node patterns in Save.CARS[id].bake, then merges the body into ONE mesh per
## material with automatic LODs. Output: res://assets/cars/lite/<id>.scn
## Runtime then loads this light scene instead of the raw .glb — a car goes
## from up to 1400 draw calls to ~15, and loads in milliseconds.

const OUT := "res://assets/cars/lite/"

func _initialize() -> void:
	call_deferred("run")

func _rel(n: Node3D, root: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = n
	while cur and cur != root:
		xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf

func _visible_in(n: Node, root: Node) -> bool:
	var cur := n
	while cur and cur != root:
		if cur is Node3D and not (cur as Node3D).visible:
			return false
		cur = cur.get_parent()
	return true

## Merges every MeshInstance3D below `src` (skipping `skip` subtrees) into one
## ArrayMesh in the space of `space`, grouped by material, with LODs.
func merge(src: Node, space: Node3D, skip: Array) -> ArrayMesh:
	var groups := {}
	var order := []
	var list: Array = src.find_children("*", "MeshInstance3D", true, false)
	if src is MeshInstance3D:
		list.push_front(src)
	for mi_node in list:
		var mi: MeshInstance3D = mi_node
		if mi.mesh == null or not _visible_in(mi, space):
			continue
		var skipped := false
		for s in skip:
			if s == mi or (s as Node).is_ancestor_of(mi):
				skipped = true
		if skipped:
			continue
		var xf := _rel(mi, space)
		var nb := Transform3D(xf.basis.inverse().transposed(), Vector3.ZERO)
		for si in mi.mesh.get_surface_count():
			if mi.mesh.surface_get_primitive_type(si) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var arr := mi.mesh.surface_get_arrays(si)
			var mat: Material = mi.get_active_material(si)
			if not groups.has(mat):
				groups[mat] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(), "c": PackedColorArray(), "i": PackedInt32Array(), "has_c": false}
				order.append(mat)
			var g: Dictionary = groups[mat]
			var V: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			if V.is_empty():
				continue
			var base: int = (g.v as PackedVector3Array).size()
			g.v.append_array(xf * V)
			var N = arr[Mesh.ARRAY_NORMAL]
			if N is PackedVector3Array and N.size() == V.size():
				var tn: PackedVector3Array = nb * N
				for k in tn.size():
					tn[k] = tn[k].normalized()
				g.n.append_array(tn)
			else:
				var up := PackedVector3Array(); up.resize(V.size()); up.fill(Vector3.UP)
				g.n.append_array(up)
			var UV = arr[Mesh.ARRAY_TEX_UV]
			if UV is PackedVector2Array and UV.size() == V.size():
				g.uv.append_array(UV)
			else:
				var z := PackedVector2Array(); z.resize(V.size())
				g.uv.append_array(z)
			var C = arr[Mesh.ARRAY_COLOR]
			if C is PackedColorArray and C.size() == V.size():
				g.has_c = true
				g.c.append_array(C)
			else:
				var w := PackedColorArray(); w.resize(V.size()); w.fill(Color.WHITE)
				g.c.append_array(w)
			var I = arr[Mesh.ARRAY_INDEX]
			var flip := xf.basis.determinant() < 0.0
			if I is PackedInt32Array and not I.is_empty():
				var o := PackedInt32Array(); o.resize(I.size())
				for k in I.size():
					o[k] = I[k] + base
				if flip:
					for k in range(0, o.size() - 2, 3):
						var t := o[k + 1]; o[k + 1] = o[k + 2]; o[k + 2] = t
				g.i.append_array(o)
			else:
				var o2 := PackedInt32Array(); o2.resize(V.size())
				for k in V.size():
					o2[k] = base + k
				g.i.append_array(o2)
	if order.is_empty():
		return null
	var im := ImporterMesh.new()
	for mat in order:
		var g: Dictionary = groups[mat]
		if (g.v as PackedVector3Array).is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = g.v
		arrays[Mesh.ARRAY_NORMAL] = g.n
		arrays[Mesh.ARRAY_TEX_UV] = g.uv
		if g.has_c:
			arrays[Mesh.ARRAY_COLOR] = g.c
		arrays[Mesh.ARRAY_INDEX] = g.i
		if mat is BaseMaterial3D and (mat as BaseMaterial3D).normal_enabled:
			var st := SurfaceTool.new()
			st.create_from_arrays(arrays)
			st.generate_tangents()
			arrays = st.commit_to_arrays()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, mat)
	im.generate_lods(25.0, 60.0, [])
	return im.get_mesh()

var _img_cache := {}
func _sample(mat: Material, uv: Vector2) -> Color:
	if not (mat is StandardMaterial3D):
		return Color(0.5, 0.5, 0.5)
	var sm: StandardMaterial3D = mat
	var c := sm.albedo_color
	if sm.albedo_texture == null:
		return c
	if not _img_cache.has(sm.albedo_texture):
		var img: Image = sm.albedo_texture.get_image()
		if img and img.is_compressed():
			if img.decompress() != OK:
				img = null
		if img:
			img = img.duplicate()
			img.resize(64, 64, Image.INTERPOLATE_BILINEAR)
		_img_cache[sm.albedo_texture] = img
	var im: Image = _img_cache[sm.albedo_texture]
	if im == null:
		return c
	var px := im.get_pixel(clampi(int(fposmod(uv.x, 1.0) * 64.0), 0, 63), clampi(int(fposmod(uv.y, 1.0) * 64.0), 0, 63))
	return c * px

## Far-distance stand-in: whole car (body + wheels) as ONE vertex-coloured
## surface (+ one glass surface), decimated to a few thousand triangles.
func make_proxy(car: Node3D, skip: Array) -> ArrayMesh:
	var groups := {"o": {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array()}, "g": {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array()}}
	for mi_node in car.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = mi_node
		if mi.mesh == null or not _visible_in(mi, car):
			continue
		var skipped := false
		for sk in skip:
			if sk and (sk == mi or (sk as Node).is_ancestor_of(mi)):
				skipped = true
		if skipped:
			continue
		var xf := _rel(mi, car)
		var nb := Transform3D(xf.basis.inverse().transposed(), Vector3.ZERO)
		for si in mi.mesh.get_surface_count():
			if mi.mesh.surface_get_primitive_type(si) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var mat := mi.get_active_material(si)
			var glass: bool = mat is BaseMaterial3D and (mat as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
			var g: Dictionary = groups["g" if glass else "o"]
			var arr := mi.mesh.surface_get_arrays(si)
			var V: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			if V.is_empty():
				continue
			var base: int = (g.v as PackedVector3Array).size()
			g.v.append_array(xf * V)
			var N = arr[Mesh.ARRAY_NORMAL]
			if N is PackedVector3Array and N.size() == V.size():
				var tn: PackedVector3Array = nb * N
				for k in tn.size():
					tn[k] = tn[k].normalized()
				g.n.append_array(tn)
			else:
				var up := PackedVector3Array(); up.resize(V.size()); up.fill(Vector3.UP)
				g.n.append_array(up)
			var UV = arr[Mesh.ARRAY_TEX_UV]
			var cols := PackedColorArray(); cols.resize(V.size())
			for k in V.size():
				cols[k] = _sample(mat, UV[k] if (UV is PackedVector2Array and UV.size() == V.size()) else Vector2.ZERO)
			g.c.append_array(cols)
			var I = arr[Mesh.ARRAY_INDEX]
			if I is PackedInt32Array and not I.is_empty():
				var o := PackedInt32Array(); o.resize(I.size())
				for k in I.size():
					o[k] = I[k] + base
				g.i.append_array(o)
			else:
				var o2 := PackedInt32Array(); o2.resize(V.size())
				for k in V.size():
					o2[k] = base + k
				g.i.append_array(o2)
	var opaque := StandardMaterial3D.new()
	opaque.vertex_color_use_as_albedo = true
	opaque.roughness = 0.35
	opaque.metallic = 0.25
	var glass_m := StandardMaterial3D.new()
	glass_m.albedo_color = Color(0.08, 0.1, 0.12, 0.55)
	glass_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_m.roughness = 0.05
	var out := ArrayMesh.new()
	for key in ["o", "g"]:
		var g: Dictionary = groups[key]
		if (g.v as PackedVector3Array).is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = g.v
		arrays[Mesh.ARRAY_NORMAL] = g.n
		arrays[Mesh.ARRAY_COLOR] = g.c
		arrays[Mesh.ARRAY_INDEX] = g.i
		# vertex clustering: snap to a grid, merge, drop collapsed triangles
		var cell := 0.035 if key == "o" else 0.06   # v26: finer, used from ~10 m
		var sv: PackedVector3Array = g.v
		var sn: PackedVector3Array = g.n
		var sc: PackedColorArray = g.c
		var idx: PackedInt32Array = g.i
		var cl := {}
		var acc_p := PackedVector3Array(); var acc_n := PackedVector3Array(); var acc_c := PackedColorArray(); var cnt := PackedInt32Array()
		var vmap := PackedInt32Array(); vmap.resize(sv.size())
		for k in sv.size():
			var q := Vector3i((sv[k] / cell).floor())
			var id2: int
			if cl.has(q):
				id2 = cl[q]
				acc_p[id2] += sv[k]; acc_n[id2] += sn[k]; acc_c[id2] += sc[k]; cnt[id2] += 1
			else:
				id2 = acc_p.size()
				cl[q] = id2
				acc_p.append(sv[k]); acc_n.append(sn[k]); acc_c.append(sc[k]); cnt.append(1)
			vmap[k] = id2
		var seen := {}
		var ni := PackedInt32Array()
		for k in range(0, idx.size() - 2, 3):
			var a := vmap[idx[k]]; var b := vmap[idx[k + 1]]; var c := vmap[idx[k + 2]]
			if a == b or b == c or a == c:
				continue
			var lo := mini(a, mini(b, c)); var hi := maxi(a, maxi(b, c)); var mid := a + b + c - lo - hi
			var tk := Vector3i(lo, mid, hi)
			if seen.has(tk):
				continue
			seen[tk] = true
			ni.append(a); ni.append(b); ni.append(c)
		var nv := PackedVector3Array(); var nn := PackedVector3Array(); var nc := PackedColorArray()
		nv.resize(acc_p.size()); nn.resize(acc_p.size()); nc.resize(acc_p.size())
		for k in acc_p.size():
			var f := 1.0 / float(cnt[k])
			nv[k] = acc_p[k] * f
			nn[k] = acc_n[k].normalized() if acc_n[k].length() > 0.0001 else Vector3.UP
			var col: Color = acc_c[k] * f
			col.a = 1.0
			nc[k] = col
		var fa := []
		fa.resize(Mesh.ARRAY_MAX)
		fa[Mesh.ARRAY_VERTEX] = nv
		fa[Mesh.ARRAY_NORMAL] = nn
		fa[Mesh.ARRAY_COLOR] = nc
		fa[Mesh.ARRAY_INDEX] = ni
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, fa)
		out.surface_set_material(out.get_surface_count() - 1, opaque if key == "o" else glass_m)
		print("  proxy %s tris=%d verts=%d" % [key, ni.size() / 3, nv.size()])
	# v26: automatic LODs so a stand-in 60 m away costs a few hundred
	# triangles instead of tens of thousands
	var im := ImporterMesh.new()
	for si in out.get_surface_count():
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, out.surface_get_arrays(si), [], {}, out.surface_get_material(si))
	im.generate_lods(25.0, 60.0, [])
	return im.get_mesh()

func _own(n: Node, owner: Node) -> void:
	for c in n.get_children():
		c.owner = owner
		_own(c, owner)

func _key(mi: MeshInstance3D, root: Node) -> String:
	var k := String(root.get_path_to(mi)).to_lower() + "|"
	if mi.mesh:
		for s in mi.mesh.get_surface_count():
			var m := mi.get_active_material(s)
			k += (String(m.resource_name).to_lower() if m else "-") + "|"
	return k

func _hit(key: String, pats: Array) -> bool:
	for p in pats:
		if key.contains(String(p).to_lower()):
			return true
	return false

func _box(list: Array, space: Node3D) -> AABB:
	var a := AABB(); var first := true
	for mi in list:
		var b: AABB = _rel(mi, space) * (mi as MeshInstance3D).get_aabb()
		a = b if first else a.merge(b)
		first = false
	return a

## Copies the triangles of `mi` whose centroid (car space) falls in quadrant
## `q` (0 FL +x+z, 1 FR -x+z, 2 RL +x-z, 3 RR -x-z; -1 = all) under `dst`.
func _extract(mi: MeshInstance3D, space: Node3D, dst: Node3D, q: int) -> AABB:
	var xf := _rel(mi, space)
	var out := AABB(); var first := true
	for s in mi.mesh.get_surface_count():
		if mi.mesh.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var arr := mi.mesh.surface_get_arrays(s)
		var V: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var I = arr[Mesh.ARRAY_INDEX]
		var idx: PackedInt32Array = I if I is PackedInt32Array and not (I as PackedInt32Array).is_empty() else PackedInt32Array(range(V.size()))
		var keep := PackedInt32Array()
		for t in range(0, idx.size() - 2, 3):
			var c: Vector3 = xf * ((V[idx[t]] + V[idx[t + 1]] + V[idx[t + 2]]) / 3.0)
			var qq := (0 if c.x > 0.0 else 1) + (0 if c.z > 0.0 else 2)
			if q < 0 or qq == q:
				keep.append(idx[t]); keep.append(idx[t + 1]); keep.append(idx[t + 2])
				for j in 3:
					var p: Vector3 = xf * V[idx[t + j]]
					if first:
						out = AABB(p, Vector3.ZERO); first = false
					else:
						out = out.expand(p)
		if keep.is_empty():
			continue
		# v26: keep ONLY the vertices this part uses. Before, every extracted
		# wheel / lamp carried the full vertex array of its source mesh (all
		# four wheels), so pivots had a car-wide AABB: the tyre re-centring in
		# car.gd bailed out (wheels off their physics hubs on some cars),
		# culling was wrong and the baked files were several times larger.
		var remap := {}
		var ni := PackedInt32Array(); ni.resize(keep.size())
		var order := PackedInt32Array()
		for t2 in keep.size():
			var ov: int = keep[t2]
			if not remap.has(ov):
				remap[ov] = order.size()
				order.append(ov)
			ni[t2] = remap[ov]
		var na := []
		na.resize(Mesh.ARRAY_MAX)
		var NV: PackedVector3Array = PackedVector3Array(); NV.resize(order.size())
		for j2 in order.size(): NV[j2] = V[order[j2]]
		na[Mesh.ARRAY_VERTEX] = NV
		var SN = arr[Mesh.ARRAY_NORMAL]
		if SN is PackedVector3Array and SN.size() == V.size():
			var NN := PackedVector3Array(); NN.resize(order.size())
			for j2 in order.size(): NN[j2] = SN[order[j2]]
			na[Mesh.ARRAY_NORMAL] = NN
		var SU = arr[Mesh.ARRAY_TEX_UV]
		if SU is PackedVector2Array and SU.size() == V.size():
			var NU := PackedVector2Array(); NU.resize(order.size())
			for j2 in order.size(): NU[j2] = SU[order[j2]]
			na[Mesh.ARRAY_TEX_UV] = NU
		var SC = arr[Mesh.ARRAY_COLOR]
		if SC is PackedColorArray and SC.size() == V.size():
			var NC := PackedColorArray(); NC.resize(order.size())
			for j2 in order.size(): NC[j2] = SC[order[j2]]
			na[Mesh.ARRAY_COLOR] = NC
		na[Mesh.ARRAY_INDEX] = ni
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, na)
		am.surface_set_material(0, mi.get_active_material(s))
		var part := MeshInstance3D.new()
		part.mesh = am
		part.transform = xf
		dst.add_child(part)
	return out

## Builds pivot `name` at `centre` holding the merged parts collected in `tmp`.
func _pivot(out: Node3D, name: String, centre: Vector3, tmp: Node3D, vis_end := 0.0) -> Node3D:
	var pv := Node3D.new()
	pv.name = name
	pv.position = centre
	out.add_child(pv)
	if tmp.get_child_count() == 0:
		return pv
	pv.add_child(tmp)
	tmp.position = -centre
	var m := MeshInstance3D.new()
	m.name = "Mesh"
	m.mesh = merge(tmp, pv, [])
	m.visibility_range_end = vis_end
	pv.remove_child(tmp)
	tmp.free()
	pv.add_child(m)
	return pv

func _glassify(mi: MeshInstance3D) -> void:
	for s in mi.mesh.get_surface_count():
		var src := mi.get_active_material(s)
		if src is BaseMaterial3D:
			var g: BaseMaterial3D = src.duplicate()
			g.resource_name = String(src.resource_name) + "_glass"
			g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			g.albedo_color.a = minf(g.albedo_color.a, 0.3)
			g.cull_mode = BaseMaterial3D.CULL_DISABLED
			mi.set_surface_override_material(s, g)

## v25: per-side box of lamp triangles (sx = +1 left / -1 right of the car).
func _side_box(list: Array, space: Node3D, sx: float) -> AABB:
	var out := AABB(); var first := true
	for mi_node in list:
		var mi: MeshInstance3D = mi_node
		var xf := _rel(mi, space)
		for s in mi.mesh.get_surface_count():
			if mi.mesh.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var V: PackedVector3Array = mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
			for v in V:
				var p: Vector3 = xf * v
				if p.x * sx <= 0.02:
					continue
				if first:
					out = AABB(p, Vector3.ZERO); first = false
				else:
					out = out.expand(p)
	return out

## v25: real mirrors. Mirror-glass triangles that face backwards are pulled
## out of the body into Mir0 (left door), Mir1 (right door), Mir2 (rear-view)
## with planar UVs; the plane (centre, normal, u, v, size) is stored as meta
## so the game can render a true reflection into them.
## v60: rebuild one triangle surface keeping only the `sel` source indices
## (remapped to a compact vertex set, materials applied by the caller).
func _rebuild_surface(arr: Array, sel: PackedInt32Array) -> Array:
	var V: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var remap := {}
	var ni := PackedInt32Array(); ni.resize(sel.size())
	var order := PackedInt32Array()
	for t2 in sel.size():
		var ov: int = sel[t2]
		if not remap.has(ov):
			remap[ov] = order.size()
			order.append(ov)
		ni[t2] = remap[ov]
	var na := []
	na.resize(Mesh.ARRAY_MAX)
	var NV := PackedVector3Array(); NV.resize(order.size())
	for j2 in order.size(): NV[j2] = V[order[j2]]
	na[Mesh.ARRAY_VERTEX] = NV
	var SN = arr[Mesh.ARRAY_NORMAL]
	if SN is PackedVector3Array and SN.size() == V.size():
		var NN := PackedVector3Array(); NN.resize(order.size())
		for j2 in order.size(): NN[j2] = SN[order[j2]]
		na[Mesh.ARRAY_NORMAL] = NN
	var SU = arr[Mesh.ARRAY_TEX_UV]
	if SU is PackedVector2Array and SU.size() == V.size():
		var NU := PackedVector2Array(); NU.resize(order.size())
		for j2 in order.size(): NU[j2] = SU[order[j2]]
		na[Mesh.ARRAY_TEX_UV] = NU
	var SC = arr[Mesh.ARRAY_COLOR]
	if SC is PackedColorArray and SC.size() == V.size():
		var NC := PackedColorArray(); NC.resize(order.size())
		for j2 in order.size(): NC[j2] = SC[order[j2]]
		na[Mesh.ARRAY_COLOR] = NC
	na[Mesh.ARRAY_INDEX] = ni
	return na

## v61: exact plane-clip helpers for the door cut. _ext_lerp appends a vertex
## interpolated at fraction t (measured from the smaller-index endpoint so
## neighbours dedup) to every parallel array and returns its index.
func _ext_lerp(ext: Dictionary, i0: int, i1: int, t: float) -> int:
	var a: int = mini(i0, i1)
	var b: int = maxi(i0, i1)
	var tt: float = t if a == i0 else 1.0 - t
	if not ext.has("lerp"):
		ext.lerp = {}
	var key := str(a) + "_" + str(b) + "_" + str(int(tt * 1000000.0))
	if ext.lerp.has(key):
		return ext.lerp[key]
	var V: PackedVector3Array = ext.v
	var HP: PackedVector3Array = ext.hp
	var idx := V.size()
	ext.lerp[key] = idx
	V.append(V[a].lerp(V[b], tt))
	HP.append(HP[a].lerp(HP[b], tt))
	var N: PackedVector3Array = ext.n
	if not N.is_empty():
		N.append(N[a].lerp(N[b], tt).normalized())
	var UV: PackedVector2Array = ext.uv
	if not UV.is_empty():
		UV.append(UV[a].lerp(UV[b], tt))
	var C: PackedColorArray = ext.c
	if not C.is_empty():
		C.append(C[a].lerp(C[b], tt))
	return idx

## Clip a holder-space polygon against one half-space (axis, value, is_min),
## returning [inside, outside] index polygons (either may be empty). Both
## sides are convex, so fans triangulate them; order (winding) is preserved.
func _clip_poly_plane(ext: Dictionary, poly: Array, axis: int, value: float, is_min: bool) -> Array:
	var HP: PackedVector3Array = ext.hp
	var inp := []
	var outp := []
	var n := poly.size()
	for k in n:
		var i0: int = poly[k]
		var i1: int = poly[(k + 1) % n]
		var d0: float = HP[i0][axis] - value
		var d1: float = HP[i1][axis] - value
		var in0: bool = d0 >= 0.0 if is_min else d0 <= 0.0
		var in1: bool = d1 >= 0.0 if is_min else d1 <= 0.0
		if in0:
			inp.append(i0)
		if d0 <= 0.0 if is_min else d0 >= 0.0:
			outp.append(i0)
		if in0 != in1:
			var m := _ext_lerp(ext, i0, i1, clampf(d0 / (d0 - d1), 0.0, 1.0))
			inp.append(m)
			outp.append(m)
	return [inp, outp]

## Fan-triangulate a convex index polygon into dst, skipping degenerate slivers.
func _emit_fan(ext: Dictionary, dst: PackedInt32Array, poly: Array) -> void:
	if poly.size() < 3:
		return
	var HP: PackedVector3Array = ext.hp
	for k in range(1, poly.size() - 1):
		var a: Vector3 = HP[poly[0]]
		var b: Vector3 = HP[poly[k]]
		var c: Vector3 = HP[poly[k + 1]]
		if (b - a).cross(c - a).length() < 1e-9:
			continue
		dst.append(poly[0]); dst.append(poly[k]); dst.append(poly[k + 1])

## v61: exact variant of _emit_region_tri -- boundary triangles are clipped
## ON the six region planes, so the shut line is a dead-straight factory seam
## and vertex growth stays tiny. Door-side tris whose centroid lands in the
## keep-out corner (mirror sail) stay with the body.
func _emit_region_tri_exact(ext: Dictionary, din: PackedInt32Array, keep: PackedInt32Array, i0: int, i1: int, i2: int, box: AABB, ko: Dictionary, kbs: Array, vbs: Array = []) -> void:
	var HP: PackedVector3Array = ext.hp
	var p0: Vector3 = HP[i0]
	var p1: Vector3 = HP[i1]
	var p2: Vector3 = HP[i2]
	# v62c void boxes: drop exposed liner fragments from BOTH door and body
	# (they hang in the open wheel void and read as shards).
	if not vbs.is_empty():
		# strict containment: drop only islands fully inside the void box so
		# boundary triangles never tear into clipped red spikes.
		for vb2 in vbs:
			var A2: AABB = vb2
			if A2.has_point(p0) and A2.has_point(p1) and A2.has_point(p2):
				return
	var b0 := box.has_point(p0)
	var b1 := box.has_point(p1)
	var b2 := box.has_point(p2)
	if b0 and b1 and b2:
		var c := (p0 + p1 + p2) / 3.0
		if _in_ko(c, ko) or _in_kbs(c, kbs):
			keep.append(i0); keep.append(i1); keep.append(i2)
		else:
			# inner_clip: drop torn interior junk inboard of the door card
			# plane (it would otherwise swing out with the door and hang
			# over the wheel arch as black sheets).
			if c.x * float(ko.get("sx", 1.0)) < _iclip(c, ko):
				return
			din.append(i0); din.append(i1); din.append(i2)
		return
	# fast reject: all three corners beyond any single plane => fully out
	if (p0.x < box.position.x and p1.x < box.position.x and p2.x < box.position.x) 		or (p0.x > box.end.x and p1.x > box.end.x and p2.x > box.end.x) 		or (p0.y < box.position.y and p1.y < box.position.y and p2.y < box.position.y) 		or (p0.y > box.end.y and p1.y > box.end.y and p2.y > box.end.y) 		or (p0.z < box.position.z and p1.z < box.position.z and p2.z < box.position.z) 		or (p0.z > box.end.z and p1.z > box.end.z and p2.z > box.end.z):
		keep.append(i0); keep.append(i1); keep.append(i2)
		return
	# straddler: sequential exact clip against the six planes
	var current := [[i0, i1, i2]]
	for pl in [[0, box.position.x, true], [0, box.end.x, false], [1, box.position.y, true], [1, box.end.y, false], [2, box.position.z, true], [2, box.end.z, false]]:
		var nxt := []
		for poly in current:
			var r := _clip_poly_plane(ext, poly, pl[0], pl[1], pl[2])
			var outp: Array = r[1]
			if outp.size() >= 3:
				_emit_fan(ext, keep, outp)
			var inp: Array = r[0]
			if inp.size() >= 3:
				nxt.append(inp)
		current = nxt
		if current.is_empty():
			break
	for poly in current:
		var tmp := PackedInt32Array()
		_emit_fan(ext, tmp, poly)
		for t in range(0, tmp.size() - 2, 3):
			var cc := (HP[tmp[t]] + HP[tmp[t + 1]] + HP[tmp[t + 2]]) / 3.0
			if _in_ko(cc, ko) or _in_kbs(cc, kbs):
				keep.append(tmp[t]); keep.append(tmp[t + 1]); keep.append(tmp[t + 2])
			elif cc.x * float(ko.get("sx", 1.0)) >= _iclip(cc, ko):
				din.append(tmp[t]); din.append(tmp[t + 1]); din.append(tmp[t + 2])


## v62: duplicate a material once per bake with backface culling disabled, so
## the cut shell's inner faces render as painted metal/trim, not voids.
func _ds_mat(mat: Material, cache: Dictionary) -> Material:
	if mat == null:
		return null
	if cache.has(mat):
		return cache[mat]
	var m2: Material = mat
	if mat is StandardMaterial3D and (mat as StandardMaterial3D).cull_mode != BaseMaterial3D.CULL_DISABLED:
		m2 = (mat as StandardMaterial3D).duplicate()
		(m2 as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	cache[mat] = m2
	return m2

## v62: one quad of the shut-face ribbon between seam verts a and b, appended
## to the keep stream (body side). Faces outward (+x*side in holder space).
func _emit_ribbon_quad(ext: Dictionary, keep: PackedInt32Array, a: int, b: int, off_l: Vector3, nrm_l: Vector3, off_h: Vector3, nrm_h: Vector3) -> void:
	var V: PackedVector3Array = ext.v
	var HP: PackedVector3Array = ext.hp
	if HP[a].distance_squared_to(HP[b]) < 1e-8:
		return
	var N: PackedVector3Array = ext.n
	var UV: PackedVector2Array = ext.uv
	var C: PackedColorArray = ext.c
	var i0 := V.size()
	V.append(V[a]); V.append(V[b]); V.append(V[b] + off_l); V.append(V[a] + off_l)
	HP.append(HP[a]); HP.append(HP[b]); HP.append(HP[b] + off_h); HP.append(HP[a] + off_h)
	if not N.is_empty():
		for q in 4: N.append(nrm_l)
	if not UV.is_empty():
		for q2 in 4: UV.append(Vector2.ZERO)
	if not C.is_empty():
		for q3 in 4: C.append(Color.WHITE)
	var n: Vector3 = (HP[i0 + 1] - HP[i0]).cross(HP[i0 + 3] - HP[i0])
	if n.dot(nrm_h) < 0.0:
		keep.append_array(PackedInt32Array([i0, i0 + 3, i0 + 2, i0, i0 + 2, i0 + 1]))
	else:
		keep.append_array(PackedInt32Array([i0, i0 + 1, i0 + 2, i0, i0 + 2, i0 + 3]))

## v62: weld a painted shut-face ribbon along the body's side of the cut, so
## the open doorway shows a stamped-metal jamb instead of a black slit. The
## door's own double-sided inner skin covers the door's edge, so only the
## keep side gets the ribbon; it reaches inward (-x*side) from the seam.
func _shut_ribbon(ext: Dictionary, din: PackedInt32Array, keep: PackedInt32Array, xf: Transform3D, sx: float, depth: float = 0.035, rskip: Dictionary = {}) -> PackedInt32Array:
	var dark := PackedInt32Array()
	if din.is_empty() or keep.is_empty():
		return dark
	var dset := {}
	for t in range(0, din.size() - 2, 3):
		for e2 in [[din[t], din[t + 1]], [din[t + 1], din[t + 2]], [din[t + 2], din[t]]]:
			dset[str(mini(e2[0], e2[1])) + "_" + str(maxi(e2[0], e2[1]))] = true
	var ecount := {}
	var eedge := {}
	for t in range(0, keep.size() - 2, 3):
		for e2 in [[keep[t], keep[t + 1]], [keep[t + 1], keep[t + 2]], [keep[t + 2], keep[t]]]:
			var k2 := str(mini(e2[0], e2[1])) + "_" + str(maxi(e2[0], e2[1]))
			ecount[k2] = int(ecount.get(k2, 0)) + 1
			eedge[k2] = e2
	var adj := {}
	for k2 in ecount.keys():
		if int(ecount[k2]) != 1 or not dset.has(k2):
			continue
		var e3: Array = eedge[k2]
		var a: int = mini(e3[0], e3[1])
		var b: int = maxi(e3[0], e3[1])
		if not adj.has(a): adj[a] = []
		if not adj.has(b): adj[b] = []
		(adj[a] as Array).append(b)
		(adj[b] as Array).append(a)
	if adj.is_empty():
		return dark
	var quads_before := keep.size()
	var off_h := Vector3(-sx * depth, 0.0, 0.0)
	var off_l: Vector3 = xf.basis.inverse() * off_h
	var nrm_h := Vector3(sx, 0.0, 0.0)
	var nrm_l: Vector3 = (xf.basis.inverse() * nrm_h).normalized()
	var visited := {}
	for start in adj.keys():
		var cur: int = start
		while true:
			var nx := -1
			for nb in (adj[cur] as Array):
				var ek2 := str(mini(cur, nb)) + "_" + str(maxi(cur, nb))
				if not visited.has(ek2):
					visited[ek2] = true
					nx = nb
					break
			if nx == -1:
				break
			if not rskip.is_empty():
				var HP: PackedVector3Array = ext.hp
				var rm: Vector3 = (HP[cur] + HP[nx]) * 0.5
				var rdir: Vector3 = (HP[nx] - HP[cur]).normalized()
				var rvert_ok := true
				if bool(rskip.get("vert_only", false)) and absf(rdir.y) < 0.35:
					rvert_ok = false
				if rvert_ok and rm.z >= float(rskip.get("z0", 1.0e9)) and rm.z <= float(rskip.get("z1", -1.0e9)) and rm.y <= float(rskip.get("y1", -1.0e9)):
					# wheel-arch window: emit the shut-face in a separate dark
					# material so the gap closes as wheel-well shadow, not a
					# hanging painted strip or an open black wound.
					_emit_ribbon_quad(ext, dark, cur, nx, off_l, nrm_l, off_h, nrm_h)
					cur = nx
					continue
			_emit_ribbon_quad(ext, keep, cur, nx, off_l, nrm_l, off_h, nrm_h)
			cur = nx
	print("  v62 ribbon: ", (keep.size() - quads_before) / 3, " tris +", dark.size() / 3, " dark")
	return dark


## v60: midpoint helper for the boundary subdivision below. Appends the
## interpolated vertex to the soup and returns its index.
func _ext_mid(ext: Dictionary, i0: int, i1: int) -> int:
	# v60b: share midpoints along a soup edge -- adjacent triangles used to
	# each append their own copy, doubling the refined vertex count.
	if not ext.has("edges"):
		ext.edges = {}
	var ekey := str(mini(i0, i1)) + "_" + str(maxi(i0, i1))
	if ext.edges.has(ekey):
		return ext.edges[ekey]
	var V: PackedVector3Array = ext.v
	var idx := V.size()
	ext.edges[ekey] = idx
	V.append((V[i0] + V[i1]) * 0.5)
	var HP: PackedVector3Array = ext.hp
	HP.append((HP[i0] + HP[i1]) * 0.5)
	var N: PackedVector3Array = ext.n
	if not N.is_empty():
		N.append(((N[i0] + N[i1]) * 0.5).normalized())
	var UV: PackedVector2Array = ext.uv
	if not UV.is_empty():
		UV.append((UV[i0] + UV[i1]) * 0.5)
	var C: PackedColorArray = ext.c
	if not C.is_empty():
		C.append((C[i0] + C[i1]) * 0.5)
	return idx

func _in_kbs(p: Vector3, kbs: Array) -> bool:
	for kb in kbs:
		if (kb as AABB).has_point(p):
			return true
	return false

## v63: inner clip plane, raised inside an optional window (the wheel-arch
## band) so the torn scan rim there dies while the arch crown skin survives.
func _iclip(c: Vector3, ko: Dictionary) -> float:
	var base := float(ko.get("inner_clip", -1.0e9))
	var w: Dictionary = ko.get("inner_clip_window", {})
	if w.is_empty():
		return base
	if c.z >= float(w.get("z0", 1.0e9)) and c.z <= float(w.get("z1", -1.0e9)) and c.y <= float(w.get("y1", -1.0e9)):
		return maxf(base, float(w.get("clip", base)))
	return base

func _in_ko(p: Vector3, ko: Dictionary) -> bool:
	if ko.is_empty():
		return false
	return p.x * float(ko.get("sx", 1.0)) > float(ko.get("x0", INF)) and p.y > float(ko.get("y0", INF)) and p.z > float(ko.get("z0", INF))

## v60: assign one soup triangle to door or keep. Triangles fully inside the
## region move to the door; fully outside stay; boundary-straddlers split at
## edge midpoints (depth-limited, then centroid) so the cut edge follows the
## region crisply -- no spikes on the door, no painted leftovers in the
## doorway. `ko` keep-out corner: fully beyond x0*sx / y0 / z0 = stays.
func _emit_region_tri(ext: Dictionary, din: PackedInt32Array, keep: PackedInt32Array, i0: int, i1: int, i2: int, box: AABB, ko: Dictionary, depth: int, max_depth: int) -> void:
	var V: PackedVector3Array = ext.hp
	if depth >= max_depth:
		var c := (V[i0] + V[i1] + V[i2]) / 3.0
		if box.has_point(c) and not _in_ko(c, ko):
			din.append(i0); din.append(i1); din.append(i2)
		else:
			keep.append(i0); keep.append(i1); keep.append(i2)
		return
	var b0 := box.has_point(V[i0])
	var b1 := box.has_point(V[i1])
	var b2 := box.has_point(V[i2])
	var k0 := _in_ko(V[i0], ko)
	var k1 := _in_ko(V[i1], ko)
	var k2 := _in_ko(V[i2], ko)
	if b0 and b1 and b2 and not (k0 and k1 and k2):
		din.append(i0); din.append(i1); din.append(i2)
		return
	if not b0 and not b1 and not b2:
		keep.append(i0); keep.append(i1); keep.append(i2)
		return
	var m01 := _ext_mid(ext, i0, i1)
	var m12 := _ext_mid(ext, i1, i2)
	var m20 := _ext_mid(ext, i2, i0)
	_emit_region_tri(ext, din, keep, i0, m01, m20, box, ko, depth + 1, max_depth)
	_emit_region_tri(ext, din, keep, m01, i1, m12, box, ko, depth + 1, max_depth)
	_emit_region_tri(ext, din, keep, m20, m12, i2, box, ko, depth + 1, max_depth)
	_emit_region_tri(ext, din, keep, m01, m12, m20, box, ko, depth + 1, max_depth)

## v60: cut a REAL door out of a single-shell scan body (the Corolla source
## has no door sub-meshes, so there is nothing to hinge). Every triangle whose
## holder-space centroid lies inside `box` leaves its body mesh and joins a
## new node that the normal door path hinges at its front-outer corner -- the
## door IS the original geometry, in its original spot, on its real edge.
## `ko` is a keep-out corner for the mirror sail: a centroid beyond ALL of
## x0 (times sx) / y0 / z0 stays in the body, so the door mirror keeps working.
func _split_by_region(mis: Array, space: Node3D, box: AABB, ko: Dictionary, label: String, max_depth: int = 5, kbs: Array = [], rskip: Dictionary = {}, vbs: Array = []) -> Array:
	var made := []
	var count := 0
	for mi_node in mis:
		var mi: MeshInstance3D = mi_node
		if mi.mesh == null:
			continue
		var xf := _rel(mi, space)
		var door_mesh := ArrayMesh.new()
		var keep_mesh := ArrayMesh.new()
		var door_mats := []
		var keep_mats := []
		var ds_cache: Dictionary = mi.get_meta("ds_cache", {})
		if not mi.has_meta("ds_cache"):
			mi.set_meta("ds_cache", ds_cache)
		for s in mi.mesh.get_surface_count():
			if mi.mesh.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
				keep_mesh.add_surface_from_arrays(mi.mesh.surface_get_primitive_type(s), mi.mesh.surface_get_arrays(s))
				keep_mats.append(_ds_mat(mi.get_active_material(s), ds_cache))
				continue
			var arr := mi.mesh.surface_get_arrays(s)
			var V: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var I = arr[Mesh.ARRAY_INDEX]
			var idxs: PackedInt32Array = I if I is PackedInt32Array and not (I as PackedInt32Array).is_empty() else PackedInt32Array(range(V.size()))
			# vertex soup stays in MI-LOCAL space (so the rebuilt keep mesh drops
			# straight back into mi and the door node inherits mi's transform);
			# a parallel holder-space copy (hp) is what the region tests read.
			var ext := {"v": PackedVector3Array(), "hp": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(), "c": PackedColorArray()}
			# NOTE: a cast access like (ext.v as PackedVector3Array) is a TEMPORARY
			# -- appending to it writes nothing. Bind to a var first (shared ref).
			var ev: PackedVector3Array = ext.v
			ev.append_array(V)
			var eh: PackedVector3Array = ext.hp
			eh.append_array(xf * V)
			var SN = arr[Mesh.ARRAY_NORMAL]
			if SN is PackedVector3Array and SN.size() == V.size():
				var en: PackedVector3Array = ext.n
				en.append_array(SN)
			var SU = arr[Mesh.ARRAY_TEX_UV]
			if SU is PackedVector2Array and SU.size() == V.size():
				var eu: PackedVector2Array = ext.uv
				eu.append_array(SU)
			var SC = arr[Mesh.ARRAY_COLOR]
			if SC is PackedColorArray and SC.size() == V.size():
				var ec: PackedColorArray = ext.c
				ec.append_array(SC)
			var din := PackedInt32Array()
			var keep := PackedInt32Array()
			for t in range(0, idxs.size() - 2, 3):
				_emit_region_tri_exact(ext, din, keep, idxs[t], idxs[t + 1], idxs[t + 2], box, ko, kbs, vbs)
			var darkidx: PackedInt32Array = _shut_ribbon(ext, din, keep, xf, float(ko.get("sx", 1.0)), 0.035, rskip)
			var arrx := []
			arrx.resize(Mesh.ARRAY_MAX)
			arrx[Mesh.ARRAY_VERTEX] = ext.v
			if not (ext.n as PackedVector3Array).is_empty():
				arrx[Mesh.ARRAY_NORMAL] = ext.n
			if not (ext.uv as PackedVector2Array).is_empty():
				arrx[Mesh.ARRAY_TEX_UV] = ext.uv
			if not (ext.c as PackedColorArray).is_empty():
				arrx[Mesh.ARRAY_COLOR] = ext.c
			if not din.is_empty():
				door_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _rebuild_surface(arrx, din))
				door_mats.append(_ds_mat(mi.get_active_material(s), ds_cache))
			if not keep.is_empty():
				keep_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _rebuild_surface(arrx, keep))
				keep_mats.append(_ds_mat(mi.get_active_material(s), ds_cache))
			if not darkidx.is_empty():
				keep_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _rebuild_surface(arrx, darkidx))
				if not ds_cache.has("#dark"):
					var dkm := StandardMaterial3D.new()
					dkm.albedo_color = Color(0.035, 0.035, 0.04)
					dkm.roughness = 0.95
					ds_cache["#dark"] = dkm
					mi.set_meta("ds_cache", ds_cache)
				keep_mats.append(ds_cache["#dark"])
		if door_mesh.get_surface_count() == 0:
			continue
		for s2 in door_mesh.get_surface_count():
			door_mesh.surface_set_material(s2, door_mats[s2])
		var dn := MeshInstance3D.new()
		dn.name = "%s_cut%d" % [label, count]
		count += 1
		dn.mesh = door_mesh
		dn.transform = mi.transform
		mi.get_parent().add_child(dn)
		if keep_mesh.get_surface_count() == 0:
			mi.visible = false
			mi.mesh = null
		else:
			for s2 in keep_mesh.get_surface_count():
				keep_mesh.surface_set_material(s2, keep_mats[s2])
			mi.mesh = keep_mesh
		made.append(dn)
	return made

func _split_mirrors(list: Array, space: Node3D, eye: Vector3, half_w: float, out: Node3D) -> void:
	var acc := []
	for r in 3:
		acc.append({"v": PackedVector3Array(), "n": PackedVector3Array(), "area_n": Vector3.ZERO, "cen": Vector3.ZERO, "area": 0.0})
	for mi_node in list:
		var mi: MeshInstance3D = mi_node
		var xf := _rel(mi, space)
		var nb := xf.basis.inverse().transposed()
		var rest := ArrayMesh.new()
		var took := false
		var before := [acc[0].area, acc[1].area, acc[2].area]
		for s in mi.mesh.get_surface_count():
			if mi.mesh.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var arr := mi.mesh.surface_get_arrays(s)
			var V: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var N = arr[Mesh.ARRAY_NORMAL]
			var I = arr[Mesh.ARRAY_INDEX]
			var idx: PackedInt32Array = I if I is PackedInt32Array and not (I as PackedInt32Array).is_empty() else PackedInt32Array(range(V.size()))
			var keep := PackedInt32Array()
			for t in range(0, idx.size() - 2, 3):
				var a: Vector3 = xf * V[idx[t]]
				var b: Vector3 = xf * V[idx[t + 1]]
				var c: Vector3 = xf * V[idx[t + 2]]
				var cen := (a + b + c) / 3.0
				var fn := Vector3.ZERO
				if N is PackedVector3Array and N.size() == V.size():
					fn = (nb * (N[idx[t]] + N[idx[t + 1]] + N[idx[t + 2]])).normalized()
				else:
					fn = (c - a).cross(b - a).normalized()
				var reg := -1
				if fn.z < -0.3:
					if absf(cen.x) < 0.32 and cen.y > eye.y - 0.25 and cen.z > eye.z + 0.1 and cen.z < eye.z + 1.5:
						reg = 2
					elif absf(cen.x) > half_w * 0.6 and cen.z > eye.z - 0.4 and cen.z < eye.z + 2.0 and cen.y > eye.y - 0.8 and cen.y < eye.y + 0.3:
						reg = 0 if cen.x > 0.0 else 1
				if reg < 0:
					keep.append(idx[t]); keep.append(idx[t + 1]); keep.append(idx[t + 2])
					continue
				took = true
				var g: Dictionary = acc[reg]
				var area := (b - a).cross(c - a).length() * 0.5
				g.v.append(a); g.v.append(b); g.v.append(c)
				g.n.append(fn); g.n.append(fn); g.n.append(fn)
				g.area_n += fn * area
				g.cen += cen * area
				g.area += area
			if not keep.is_empty():
				var na := []
				na.resize(Mesh.ARRAY_MAX)
				for ch in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_COLOR]:
					na[ch] = arr[ch]
				na[Mesh.ARRAY_INDEX] = keep
				rest.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, na)
				rest.surface_set_material(rest.get_surface_count() - 1, mi.get_active_material(s))
		if took and OS.has_environment("MIRDBG"):
			var dbg := []
			for r in 3:
				dbg.append("%.4f" % (acc[r].area - before[r]))
			print("    MESH ", _key(mi, space), " cum areas ", dbg)
		if took:
			var sib := MeshInstance3D.new()
			sib.transform = mi.transform
			if rest.get_surface_count() > 0:
				sib.mesh = rest
				mi.get_parent().add_child(sib)
			mi.visible = false
	for r in 3:
		var g: Dictionary = acc[r]
		if g.area < 0.0015:
			print("  mirror %d: none (area %.4f)" % [r, g.area])
			continue
		var n: Vector3 = (g.area_n as Vector3).normalized()
		var c0: Vector3 = g.cen / g.area
		var vv := (Vector3.UP - n * n.y).normalized()
		var uu := n.cross(vv)
		var u0 := INF; var u1 := -INF; var v0 := INF; var v1 := -INF
		for p in (g.v as PackedVector3Array):
			var d: Vector3 = p - c0
			u0 = minf(u0, d.dot(uu)); u1 = maxf(u1, d.dot(uu))
			v0 = minf(v0, d.dot(vv)); v1 = maxf(v1, d.dot(vv))
		var w := u1 - u0; var h := v1 - v0
		var uv := PackedVector2Array()
		for p in (g.v as PackedVector3Array):
			var d: Vector3 = p - c0
			uv.append(Vector2((d.dot(uu) - u0) / w, 1.0 - (d.dot(vv) - v0) / h))
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = g.v
		arrays[Mesh.ARRAY_NORMAL] = g.n
		arrays[Mesh.ARRAY_TEX_UV] = uv
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var gm := StandardMaterial3D.new()
		gm.albedo_color = Color(0.55, 0.6, 0.65)
		gm.metallic = 1.0
		gm.roughness = 0.05
		am.surface_set_material(0, gm)
		var m := MeshInstance3D.new()
		m.name = "Mir%d" % r
		m.mesh = am
		m.set_meta("c", c0 + uu * (u0 + u1) * 0.5 + vv * (v0 + v1) * 0.5)
		m.set_meta("n", n)
		m.set_meta("u", uu)
		m.set_meta("v", vv)
		m.set_meta("size", Vector2(w, h))
		out.add_child(m)
		print("  mirror %d: tris=%d size=%.3fx%.3f c=%s n=%s" % [r, (g.v as PackedVector3Array).size() / 3, w, h, m.get_meta("c"), n])

func bake_car(id: String) -> void:
	var t0 := Time.get_ticks_msec()
	var prof: Dictionary = Save.CARS[id]
	var cfg: Dictionary = prof.bake
	var holder := Node3D.new()
	root.add_child(holder)
	var raw: Node3D = (load(prof.model) as PackedScene).instantiate()
	holder.add_child(raw)
	await process_frame
	# skinned parts (e.g. the GT500 rig): freeze the rest pose into plain meshes
	for n in raw.find_children("*", "MeshInstance3D", true, false):
		var sk: MeshInstance3D = n
		if sk.mesh and sk.skin and sk.get_node_or_null(sk.skeleton) is Skeleton3D:
			var baked: ArrayMesh = sk.bake_mesh_from_current_skeleton_pose()
			for si in sk.mesh.get_surface_count():
				baked.surface_set_material(si, sk.get_active_material(si))
			sk.skin = null
			sk.skeleton = NodePath()
			sk.mesh = baked
	# bone-attached parts: place them at their bone (headless never runs the
	# BoneAttachment3D update), then detach so nothing overrides it later
	for n in raw.find_children("*", "BoneAttachment3D", true, false):
		var ba: BoneAttachment3D = n
		var skel := ba.get_parent() as Skeleton3D
		if skel and ba.bone_idx >= 0:
			var xf := skel.get_bone_global_pose(ba.bone_idx)
			var holder2 := Node3D.new()
			holder2.transform = xf
			skel.add_child(holder2)
			for ch in ba.get_children():
				ba.remove_child(ch)
				holder2.add_child(ch)
	var cat := {"wheel": [], "steer": [], "head": [], "tail": [], "ind": [], "mir": [], "cage": [], "body": []}
	for n in raw.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		if mi.mesh == null or mi.mesh.get_surface_count() == 0:
			continue
		var k := _key(mi, raw)
		if _hit(k, cfg.get("drop", [])):
			mi.visible = false
			continue
		if _hit(k, cfg.get("glass", [])):
			_glassify(mi)
		if _hit(k, cfg.steer):
			cat.steer.append(mi)
		elif _hit(k, cfg.wheels) and not _hit(k, cfg.get("wheel_skip", [])):
			cat.wheel.append(mi)
		elif _hit(k, cfg.head):
			cat.head.append(mi)
		elif _hit(k, cfg.tail):
			cat.tail.append(mi)
		elif _hit(k, cfg.ind):
			cat.ind.append(mi)
		elif _hit(k, cfg.get("cage", ["rollcage"])):
			cat.cage.append(mi)   # v25: own node so mirrors can look past it
		elif _hit(k, cfg.get("mirror", [])):
			cat.mir.append(mi)
			cat.body.append(mi)
		else:
			var dl := ""
			for label in cfg.get("doors", {}).keys():
				if _hit(k, cfg.doors[label]):
					dl = label
					break
			if dl != "":
				if not cat.has(dl):
					cat[dl] = []
				cat[dl].append(mi)
			else:
				cat.body.append(mi)
	# orientation: length along Z, headlights toward +Z
	var wb := _box(cat.wheel, holder)
	if wb.size.x > wb.size.z:
		raw.rotation.y += PI * 0.5
	var fz := _box(cat.head, holder).get_center().z if not cat.head.is_empty() else _box(cat.steer, holder).get_center().z
	if fz < _box(cat.wheel, holder).get_center().z:
		raw.rotation.y += PI
	# real length, centred, tyres on y = 0
	var all: Array = cat.body + cat.cage + cat.wheel + cat.steer + cat.head + cat.tail + cat.ind
	var a := _box(all, holder)
	var s: float = float(prof.len) / a.size.z
	raw.scale *= s
	raw.position *= s
	a = _box(all, holder)
	wb = _box(cat.wheel, holder)
	var r_est := wb.size.z * 0.0  # placeholder, refined below
	raw.position -= Vector3(a.get_center().x, 0.0, a.get_center().z)
	# tyre radius from the front-left tyre's horizontal extent
	var probe := Node3D.new()
	var pb := AABB(); var pf := true
	for mi in cat.wheel:
		var b := _extract(mi, holder, probe, 0)
		if b.size != Vector3.ZERO:
			pb = b if pf else pb.merge(b)
			pf = false
	probe.free()
	r_est = pb.size.z * 0.5
	raw.position.y -= pb.end.y - 2.0 * r_est
	var out := Node3D.new()
	out.name = "CarLite"
	# mirrors need the driver's eye: same formula as the "eye" meta below
	var pre_eye := _box(cat.steer, holder).get_center() + Vector3(0.0, 0.29, -0.52)
	if prof.has("eye"):
		pre_eye = prof.eye
	_split_mirrors(cat.mir, holder, pre_eye, a.size.x * 0.5, out)
	print("PH mirrors ms=", Time.get_ticks_msec() - t0)
	# v60: cut real doors out of single-shell scans (Corolla; its source has
	# no door sub-meshes) -- AFTER orientation/scale so the region is plain
	# CarLite space, and AFTER mirrors so the reflective glass is already
	# extracted (the mirror sail itself is protected by keep_out). Only
	# cut_from meshes are touched, so seats / dash / furniture stay whole.
	var dcut: Dictionary = cfg.get("door_cut", {})
	for label in dcut.keys():
		var rc: Dictionary = dcut[label]
		var side := 1.0 if _box(cat.steer, holder).get_center().x >= 0.0 else -1.0
		var x0 := float(rc.x0) * side
		var x1 := float(rc.x1) * side
		var rbox := AABB(Vector3(minf(x0, x1), float(rc.y0), float(rc.z0)), Vector3(absf(x1 - x0), float(rc.y1) - float(rc.y0), float(rc.z1) - float(rc.z0)))
		var ko: Dictionary = (rc.get("keep_out", {}) as Dictionary).duplicate()
		ko["sx"] = side
		var kbs := []
		for kb2 in rc.get("keep_boxes", []):
			var bx0: float = float(kb2.x0) * side
			var bx1: float = float(kb2.x1) * side
			kbs.append(AABB(Vector3(minf(bx0, bx1), float(kb2.y0), float(kb2.z0)), Vector3(absf(bx1 - bx0), float(kb2.y1) - float(kb2.y0), float(kb2.z1) - float(kb2.z0))))
		var from: Array = []
		for mi in cat.body:
			if _hit(_key(mi, raw), rc.get("cut_from", [])):
				from.append(mi)
		var vbs := []
		for vb in rc.get("void_boxes", []):
			var vx0: float = float(vb.x0) * side
			var vx1: float = float(vb.x1) * side
			vbs.append(AABB(Vector3(minf(vx0, vx1), float(vb.y0), float(vb.z0)), Vector3(absf(vx1 - vx0), float(vb.y1) - float(vb.y0), float(vb.z1) - float(vb.z0))))
		var made := _split_by_region(from, holder, rbox, ko, label, int(rc.get("depth", 5)), kbs, rc.get("ribbon_skip", {}), vbs)
		if not made.is_empty():
			cat[label] = made
		print("v60 door_cut ", label, ": ", made.size(), " meshes moved (side ", side, ")")
	print("PH doorcut ms=", Time.get_ticks_msec() - t0)
	var body := MeshInstance3D.new()
	body.name = "Body"
	var skip: Array = cat.wheel + cat.steer + cat.head + cat.tail + cat.ind + cat.cage
	for ck in cat.keys():
		if String(ck).begins_with("Door"):
			skip += cat[ck]
	body.mesh = merge(holder, holder, skip)
	print("PH bodymerge ms=", Time.get_ticks_msec() - t0)
	out.add_child(body)
	# wheels by quadrant
	var radius := 0.0
	var wheel_pos := []
	for q in 4:
		var tmp := Node3D.new()
		var box := AABB(); var first := true
		for mi in cat.wheel:
			var b := _extract(mi, holder, tmp, q)
			if b.size != Vector3.ZERO:
				box = b if first else box.merge(b)
				first = false
		radius += box.size.z * 0.125
		var wc := Vector3(box.get_center().x, box.end.y - box.size.z * 0.5, box.get_center().z)
		wheel_pos.append(wc)
		_pivot(out, "W%d" % q, wc, tmp)
	print("PH wheels ms=", Time.get_ticks_msec() - t0)
	# steering wheel
	var st_tmp := Node3D.new()
	var sb := AABB(); var sf := true
	for mi in cat.steer:
		var b := _extract(mi, holder, st_tmp, -1)
		sb = b if sf else sb.merge(b)
		sf = false
	_pivot(out, "Steer", sb.get_center(), st_tmp, 40.0)
	if not cat.cage.is_empty():
		var cg_tmp := Node3D.new()
		for mi in cat.cage:
			_extract(mi, holder, cg_tmp, -1)
		_pivot(out, "Cage", Vector3.ZERO, cg_tmp, 60.0)
	print("PH steer ms=", Time.get_ticks_msec() - t0)
	# lamps
	for nm in ["head", "tail"]:
		var tmp := Node3D.new()
		var lb := AABB(); var lf := true
		for mi in cat[nm]:
			var b := _extract(mi, holder, tmp, -1)
			lb = b if lf else lb.merge(b)
			lf = false
		_pivot(out, nm.capitalize(), Vector3.ZERO, tmp, 60.0)
		out.set_meta(nm + "_aabb", lb if not lf else AABB())
		# v25: each side's lens on its own, so the light sits inside the lamp
		out.set_meta(nm + "_l", _side_box(cat[nm], holder, 1.0))
		out.set_meta(nm + "_r", _side_box(cat[nm], holder, -1.0))
	for q in 4:
		var tmp := Node3D.new()
		var ib := AABB(); var inf := true
		for mi in cat.ind:
			var b := _extract(mi, holder, tmp, q)
			if b.size != Vector3.ZERO:
				ib = b if inf else ib.merge(b)
				inf = false
		if not inf:
			_pivot(out, "Ind%d" % q, Vector3.ZERO, tmp, 60.0)
			out.set_meta("ind%d" % q, ib)
	print("PH lamps ms=", Time.get_ticks_msec() - t0)
	# v57: real opening doors -- one pivot per door, hinge pin at the
	# front-outer corner of the door's own box (bake orients nose to +Z)
	for ck in cat.keys():
		if not String(ck).begins_with("Door"):
			continue
		var dtmp := Node3D.new()
		var db := AABB(); var dfirst := true
		for mi in cat[ck]:
			var b := _extract(mi, holder, dtmp, -1)
			if b.size != Vector3.ZERO:
				db = b if dfirst else db.merge(b)
				dfirst = false
		if dfirst:
			dtmp.free()
			continue
		var hx: float = db.end.x if db.get_center().x >= 0.0 else db.position.x
		var pv := _pivot(out, ck, Vector3(hx, db.get_center().y, db.end.z), dtmp)
		if bool(cfg.get("scissor", false)):
			pv.set_meta("scissor", true)
		# v62c: clean procedural door card — the hiace scan's door interior is
		# jagged raw geometry; a flat card + armrest + pull rides the hinge and
		# occludes it, so the open door reads finished from every angle.
		var rc2: Dictionary = (cfg.get("door_cut", {}) as Dictionary).get(ck, {})
		if rc2.has("door_card"):
			var dc: Dictionary = rc2.door_card
			var ds2: float = signf(hx) if hx != 0.0 else 1.0
			var cmat := StandardMaterial3D.new()
			cmat.albedo_color = Color(0.13, 0.13, 0.14)
			cmat.roughness = 0.88
			var amat := StandardMaterial3D.new()
			amat.albedo_color = Color(0.21, 0.21, 0.22)
			amat.roughness = 0.8
			var cx: float = float(dc.x) * ds2
			var cy0 := float(dc.y0); var cy1 := float(dc.y1)
			var cz0 := float(dc.z0); var cz1 := float(dc.z1)
			var boxes := [
				["Card", Vector3(cx, (cy0 + cy1) * 0.5, (cz0 + cz1) * 0.5), Vector3(0.02, cy1 - cy0, cz1 - cz0), cmat],
				["CardTop", Vector3(cx - ds2 * 0.005, cy1 + 0.01, (cz0 + cz1) * 0.5), Vector3(0.035, 0.045, cz1 - cz0), amat],
				["Armrest", Vector3(cx - ds2 * 0.045, cy0 + (cy1 - cy0) * 0.42, (cz0 + cz1) * 0.5 - 0.05), Vector3(0.07, 0.08, (cz1 - cz0) * 0.42), amat],
				["Pull", Vector3(cx - ds2 * 0.05, cy0 + (cy1 - cy0) * 0.55, cz0 + (cz1 - cz0) * 0.22), Vector3(0.04, 0.13, 0.045), cmat],
			]
			for bdef in boxes:
				var bi := MeshInstance3D.new()
				bi.name = "DC_" + String(bdef[0])
				var bxm := BoxMesh.new()
				bxm.size = bdef[2]
				bi.mesh = bxm
				bi.position = (bdef[1] as Vector3) - pv.position
				bi.material_override = bdef[3]
				pv.add_child(bi)
				_own(out, bi)
	print("PH doorpivot ms=", Time.get_ticks_msec() - t0)
	# v62b: solid cab floor pan — scanned vans ship sparse mat sheets with
	# gaps that read as voids through the doorway; a low dark pan under the
	# cab footprint makes the floor read as one finished surface.
	for fpk in ["floor_pan", "floor_pan2"]:
		if not cfg.has(fpk):
			continue
		var fp: Dictionary = cfg[fpk]
		var pan := MeshInstance3D.new()
		pan.name = "FloorPan" if fpk == "floor_pan" else "FloorPan2"
		var bm := BoxMesh.new()
		bm.size = Vector3(float(fp.x1) - float(fp.x0), 0.02, float(fp.z1) - float(fp.z0))
		pan.mesh = bm
		pan.position = Vector3((float(fp.x0) + float(fp.x1)) * 0.5, float(fp.y), (float(fp.z0) + float(fp.z1)) * 0.5)
		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = Color(0.045, 0.045, 0.05)
		pmat.roughness = 0.95
		pan.material_override = pmat
		out.add_child(pan)
		_own(out, pan)
	# v63: procedural wheel-well liner — a dark shell hugging the tire so the
	# open arch reads as a finished fender liner at normal viewing distance.
	for wl in cfg.get("well_liners", []):
		var lcx0 := float(wl.cx0); var lcx1 := float(wl.cx1)
		var lcy := float(wl.cy); var lcz := float(wl.cz); var lr := float(wl.r)
		var la0 := deg_to_rad(float(wl.get("a0", -100.0)))
		var la1 := deg_to_rad(float(wl.get("a1", 100.0)))
		var lst := SurfaceTool.new()
		lst.begin(Mesh.PRIMITIVE_TRIANGLES)
		var NA2 := 28; var NX2 := 6
		for i2 in NA2:
			var aA := la0 + (la1 - la0) * float(i2) / NA2
			var aB := la0 + (la1 - la0) * float(i2 + 1) / NA2
			for j2 in NX2:
				var xA := lcx0 + (lcx1 - lcx0) * float(j2) / NX2
				var xB := lcx0 + (lcx1 - lcx0) * float(j2 + 1) / NX2
				var p00 := Vector3(xA, lcy + lr * cos(aA), lcz + lr * sin(aA))
				var p10 := Vector3(xB, lcy + lr * cos(aA), lcz + lr * sin(aA))
				var p01 := Vector3(xA, lcy + lr * cos(aB), lcz + lr * sin(aB))
				var p11 := Vector3(xB, lcy + lr * cos(aB), lcz + lr * sin(aB))
				lst.set_normal(Vector3(0.0, -cos(aA), -sin(aA)))
				lst.add_vertex(p00); lst.add_vertex(p10); lst.add_vertex(p11)
				lst.add_vertex(p00); lst.add_vertex(p11); lst.add_vertex(p01)
		var lmesh := lst.commit()
		var li := MeshInstance3D.new()
		li.name = "WellLiner_" + str(int(round(lcx1 * 100.0)))
		li.mesh = lmesh
		var lmat := StandardMaterial3D.new()
		lmat.albedo_color = Color(0.05, 0.05, 0.055)
		lmat.roughness = 0.95
		lmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		li.material_override = lmat
		out.add_child(li)
		_own(out, li)
	# v46: microbus -- separate sliding door + passenger bench rows
	if bool(Save.CARS[id].get("van", false)):
		preload("res://scripts/van_kit.gd").bake_van(out)
	print("PH vankit ms=", Time.get_ticks_msec() - t0)
	var proxy := MeshInstance3D.new()
	proxy.name = "Proxy"
	proxy.mesh = make_proxy(out, [])
	out.add_child(proxy)
	print("PH proxy ms=", Time.get_ticks_msec() - t0)
	var bab: AABB = body.mesh.get_aabb() if body.mesh else a
	out.set_meta("body_aabb", bab)
	out.set_meta("wheel_radius", radius)
	out.set_meta("model_y", 0.0)
	out.set_meta("steer_centre", sb.get_center())
	var eye := sb.get_center() + Vector3(0.0, 0.29, -0.52)
	eye.y = minf(eye.y, bab.end.y - 0.13)
	out.set_meta("eye", eye)
	_own(out, out)
	print("PH prepsave ms=", Time.get_ticks_msec() - t0)
	if OS.get_cmdline_user_args().has("--no-save"):
		print("NO-SAVE: done")
		holder.queue_free()
		out.free()
		return
	var ps := PackedScene.new()
	ps.pack(out)
	var err := ResourceSaver.save(ps, OUT + id + ".scn", ResourceSaver.FLAG_COMPRESS)
	print("BAKED %s err=%d size=%s r=%.3f wheels=%s steer=%s eye=%s head=%s tail=%s ind=%d ms=%d" % [id, err, bab.size, radius, wheel_pos, sb, eye, out.get_meta("head_aabb"), out.get_meta("tail_aabb"), cat.ind.size(), Time.get_ticks_msec() - t0])
	holder.queue_free()
	out.free()

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var ids: Array = []
	for a2 in OS.get_cmdline_user_args():
		if not String(a2).begins_with("--"):
			ids.append(a2)
	if ids.is_empty():
		ids = Save.CARS.keys()
	for id in ids:
		if bool(Save.CARS[id].get("bike", false)): continue   # v42: bikes have their own baker
		await bake_car(id)
		await process_frame
	print("BAKE DONE")
	quit(0)
