extends SceneTree
## v41 — motorcycle bake.
##   godot --path . -s tools/bake_bikes.gd -- [--only=id] [--shots=/abs/dir]
## Every raw Sketchfab model (res://assets/bikes/<id>.glb) is split, triangle
## island by triangle island, into the parts that really move on a motorcycle:
##   Body       frame, tank, seat, engine, fairing, swing-arm (static)
##   Fork       everything that turns about the steering-head axis: fork legs,
##              triple clamps, handlebar, grips, levers (+ headlamp on naked
##              bikes / scooters, where it sits on the bars)
##   FrontWheel / RearWheel   tyre + rim + disc (spin about the axle)
## Islands that reach under the tyres (side stand down) are dropped.
## Measured markers are saved with the scene: axles, tyre radius, steering
## axis, the handlebar grip centres (+ bar direction), seat top, foot pegs,
## head / tail lamp lenses and the rear plate bracket.
## Output: res://assets/bikes/lite/<id>.scn

const OUT := "res://assets/bikes/lite/"
const BIKES := {
	"vespa": {"wheelbase": 1.23, "len": 1.80, "yaw": PI, "rake": 24.0, "wb": -0.20, "wf": 0.30, "seat_z": -0.22, "peg": Vector3(0.12, 0.35, 0.12),
		"drop_box": [AABB(Vector3(-0.35, -0.05, -0.12), Vector3(0.7, 0.27, 0.5))],
		"head": ["PHARE_Material"], "tail": [], "tail_box": [AABB(Vector3(0.02, 0.535, -0.82), Vector3(0.13, 0.075, 0.14))],
		"plate": Vector3(0.08, 0.46, 0), "steer_add": ["GUIDON", "POIGNEE", "FREIN", "PHARE", "CADRAN", "KM_", "GRIP", "BOUE"], "body_add": []},
	"sonic": {"wheelbase": 1.275, "len": 1.94, "yaw": PI, "rake": 25.0, "wb": -0.12, "wf": 0.20, "seat_z": -0.20, "peg": Vector3(0.15, 0.31, -0.10),
		"head": [], "head_box": [AABB(Vector3(-0.06, 0.68, 0.52), Vector3(0.12, 0.12, 0.22))], "tail": [], "tail_box": [AABB(Vector3(-0.09, 0.76, -1.05), Vector3(0.18, 0.11, 0.3))], "steer_add": [], "body_add": []},
	"mt07": {"wheelbase": 1.4, "len": 2.085, "yaw": 0.0, "rake": 25.0, "wb": -0.12, "wf": 0.22, "seat_z": -0.22, "peg": Vector3(0.16, 0.34, -0.20),
		"head": ["Light_front"], "tail": ["Rear_Light"], "steer_add": [], "body_add": []},
	"cbr600": {"grip_off": Vector3(0.015, 0.0, -0.068), "wheelbase": 1.375, "len": 2.03, "yaw": 0.0, "rake": 24.0, "wb": -0.12, "wf": 0.12, "seat_z": -0.22, "peg": Vector3(0.16, 0.37, -0.24),
		"head": [], "head_box": [AABB(Vector3(0.09, 0.71, 0.55), Vector3(0.14, 0.09, 0.27)), AABB(Vector3(-0.23, 0.71, 0.55), Vector3(0.14, 0.09, 0.27))],
		"tail": [], "tail_box": [AABB(Vector3(-0.075, 0.9, -1.1), Vector3(0.15, 0.16, 0.25))], "steer_add": [], "body_add": ["cupula"]},
	"busa": {"grip_off": Vector3(0.025, 0.005, -0.078), "wheelbase": 1.48, "len": 2.18, "yaw": 0.0, "rake": 23.0, "wb": -0.12, "wf": 0.12, "seat_z": -0.22, "peg": Vector3(0.16, 0.35, -0.24),
		"head": [], "head_box": [AABB(Vector3(0.10, 0.72, 0.66), Vector3(0.14, 0.12, 0.28)), AABB(Vector3(-0.24, 0.72, 0.66), Vector3(0.14, 0.12, 0.28))],
		"tail": [], "tail_box": [AABB(Vector3(-0.09, 0.75, -1.15), Vector3(0.18, 0.14, 0.32))], "steer_add": [], "body_add": []},
	"panigale": {"grip_off": Vector3(-0.025, 0.028, -0.025), "wheelbase": 1.469, "len": 2.10, "yaw": 0.0, "rake": 24.5, "wb": -0.12, "wf": 0.12, "seat_z": -0.22, "peg": Vector3(0.16, 0.38, -0.26),
		"head": [], "head_box": [AABB(Vector3(0.06, 0.73, 0.6), Vector3(0.14, 0.07, 0.28)), AABB(Vector3(-0.20, 0.73, 0.6), Vector3(0.14, 0.07, 0.28))],
		"tail": [], "tail_box": [AABB(Vector3(-0.1, 0.92, -0.98), Vector3(0.2, 0.15, 0.35))], "steer_add": [], "body_add": []},
}

var shots := ""
var override := {}

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="): only = a.substr(7)
		if a.begins_with("--shots="): shots = a.substr(8)
		if a.begins_with("--set="):   # --set=key:value (float) override for the --only bike
			var kv := a.substr(6).split(":")
			override[kv[0]] = float(kv[1])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for id in BIKES:
		if only != "" and id != only: continue
		var cfg: Dictionary = BIKES[id].duplicate()
		for k in override: cfg[k] = override[k]
		await bake(id, cfg)
	quit()

# ---------------------------------------------------------------- helpers --
func _aabb(root: Node3D) -> AABB:
	var ab := AABB(); var first := true
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		if m.mesh == null or not m.is_visible_in_tree(): continue
		var a: AABB = (root.global_transform.affine_inverse() * m.global_transform) * m.get_aabb()
		if first: ab = a; first = false
		else: ab = ab.merge(a)
	return ab

func _match(s: String, keys: Array) -> bool:
	for k in keys:
		if s.findn(String(k)) >= 0: return true
	return false

## Triangle islands of one surface (vertices welded by position).
func _islands(V: PackedVector3Array, I: PackedInt32Array) -> Array:
	var weld := {}
	var root := PackedInt32Array(); root.resize(V.size())
	var rep := PackedInt32Array(); rep.resize(V.size())
	for i in V.size():
		var q := Vector3i((V[i] * 2000.0).round())
		if weld.has(q): rep[i] = weld[q]
		else: weld[q] = i; rep[i] = i
		root[i] = i
	var find := func(x: int) -> int:
		while root[x] != x:
			root[x] = root[root[x]]
			x = root[x]
		return x
	for t in range(0, I.size(), 3):
		var a: int = find.call(rep[I[t]])
		var b: int = find.call(rep[I[t + 1]])
		var c: int = find.call(rep[I[t + 2]])
		if a != b: root[b] = a
		if a != c: root[find.call(c)] = a
	var groups := {}
	for t in range(0, I.size(), 3):
		var r: int = find.call(rep[I[t]])
		if not groups.has(r): groups[r] = PackedInt32Array()
		var g: PackedInt32Array = groups[r]
		g.append(t)
		groups[r] = g
	return groups.values()

# ------------------------------------------------------------------- bake --
func bake(id: String, cfg: Dictionary) -> void:
	var t0 := Time.get_ticks_msec()
	var holder := Node3D.new()
	get_root().add_child(holder)
	var model: Node3D = (load("res://assets/bikes/%s.glb" % id) as PackedScene).instantiate()
	holder.add_child(model)
	var ab := _aabb(holder)
	var y := float(cfg.yaw)
	if ab.size.x > ab.size.z: y += PI * 0.5
	model.transform = Transform3D(Basis(Vector3.UP, y), Vector3.ZERO) * model.transform
	ab = _aabb(holder)
	model.transform = Transform3D(Basis.from_scale(Vector3.ONE * float(cfg.len) / ab.size.z), Vector3.ZERO) * model.transform
	ab = _aabb(holder)
	var c := ab.get_center()
	model.position -= Vector3(c.x, ab.position.y, c.z)
	# ---- gather every surface in bike space
	var surfs := []
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		if m.mesh == null or not m.is_visible_in_tree(): continue
		var xf := holder.global_transform.affine_inverse() * m.global_transform
		var nb := xf.basis.inverse().transposed()
		for si in m.mesh.get_surface_count():
			if m.mesh.surface_get_primitive_type(si) != Mesh.PRIMITIVE_TRIANGLES: continue
			var arr: Array = m.mesh.surface_get_arrays(si)
			var V: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var N = arr[Mesh.ARRAY_NORMAL]
			for i in V.size(): V[i] = xf * V[i]
			if N is PackedVector3Array:
				for i in N.size(): N[i] = (nb * N[i]).normalized()
				arr[Mesh.ARRAY_NORMAL] = N
			var T = arr[Mesh.ARRAY_TANGENT]
			if T is PackedFloat32Array and T.size() == V.size() * 4:
				for i in V.size():
					var tv := (xf.basis * Vector3(T[i * 4], T[i * 4 + 1], T[i * 4 + 2])).normalized()
					T[i * 4] = tv.x; T[i * 4 + 1] = tv.y; T[i * 4 + 2] = tv.z
				arr[Mesh.ARRAY_TANGENT] = T
			arr[Mesh.ARRAY_VERTEX] = V
			arr[Mesh.ARRAY_BONES] = null
			arr[Mesh.ARRAY_WEIGHTS] = null
			var I = arr[Mesh.ARRAY_INDEX]
			if not (I is PackedInt32Array) or I.size() == 0:
				I = PackedInt32Array(); for i in V.size(): I.append(i)
				arr[Mesh.ARRAY_INDEX] = I
			var mat := m.get_active_material(si)
			var nm := String(m.name) + "|" + (String(mat.resource_name) if mat else "")
			surfs.append({"arr": arr, "mat": mat, "name": nm})
	# ---- islands
	var isl := []
	for s in surfs:
		var V: PackedVector3Array = s.arr[Mesh.ARRAY_VERTEX]
		var I: PackedInt32Array = s.arr[Mesh.ARRAY_INDEX]
		for tris in _islands(V, I):
			var a := AABB(V[I[tris[0]]], Vector3.ZERO)
			for t in tris:
				for k in 3: a = a.expand(V[I[t + k]])
			isl.append({"s": s, "tris": tris, "ab": a, "cls": "body"})
	# ---- tyres -> axles
	var best := [null, null]
	for it in isl:
		var a: AABB = it.ab
		if a.size.x > 0.36 or a.size.y < 0.36 or a.size.y > 0.8: continue
		if absf(a.size.y - a.size.z) > a.size.y * 0.12: continue
		var k := 0 if a.get_center().z > 0.0 else 1
		if best[k] == null or a.size.y > best[k].ab.size.y: best[k] = it
	if best[0] == null or best[1] == null:
		push_error("%s: tyres not found" % id); return
	var axle := [best[0].ab.get_center(), best[1].ab.get_center()]
	var rad := [best[0].ab.size.y * 0.5, best[1].ab.size.y * 0.5]
	var ground := minf(best[0].ab.position.y, best[1].ab.position.y)
	axle[0].x = 0.0; axle[1].x = 0.0
	# real wheelbase sets the scale (overall length of the models is not exact)
	var wb_now: float = axle[0].z - axle[1].z
	if cfg.has("wheelbase") and absf(wb_now - float(cfg.wheelbase)) > 0.004:
		holder.queue_free()
		cfg.len = float(cfg.len) * float(cfg.wheelbase) / wb_now
		await bake(id, cfg)
		return
	# ---- classify
	var grips := []
	var p0 := Vector3.ZERO
	var rake := deg_to_rad(float(cfg.rake))
	var d := Vector3(0, cos(rake), -sin(rake))
	var f := Vector3(0, sin(rake), cos(rake))
	for pass_i in 4:
		p0 = axle[0] + f * float(cfg.get("offset", 0.0))
		for it in isl:
			var a: AABB = it.ab
			var V: PackedVector3Array = it.s.arr[Mesh.ARRAY_VERTEX]
			var I: PackedInt32Array = it.s.arr[Mesh.ARRAY_INDEX]
			var nm: String = it.s.name
			if a.position.y < ground - 0.015 and a.size.y < 0.6:
				it.cls = "drop"; continue      # side stand down / ground shadow plane
			var done := false
			for k in 2:
				var ak: Vector3 = axle[k]; var rk: float = rad[k]; var cyz := Vector2(a.get_center().y - ak.y, a.get_center().z - ak.z).length()
				var maxr := 0.0
				for t in it.tris:
					for j in 3:
						var v: Vector3 = V[I[t + j]]
						maxr = maxf(maxr, Vector2(v.y - axle[k].y, v.z - axle[k].z).length())
				if maxr > rad[k] * 1.04 or a.size.x > 0.34: continue
				var sym: bool = absf(a.size.y - a.size.z) < maxf(a.size.y, a.size.z) * 0.2 and cyz < rad[k] * 0.15
				var tiny: bool = maxf(a.size.y, a.size.z) < 0.06 and maxr < rad[k] * 0.97
				if sym or tiny:
					it.cls = "fw" if k == 0 else "rw"; done = true; break
			if done: continue
			if a.position.y < ground + 0.03 and a.size.y < 0.6:
				it.cls = "drop"; continue      # side / centre stand resting on the ground
			if _match(nm, cfg.body_add): continue
			if _match(nm, cfg.steer_add) and a.position.z > axle[0].z - 0.6 and a.get_center().y > axle[0].y:
				it.cls = "steer"; continue
			# front mudguard: hugs the front tyre, centred over / ahead of the axle
			var near := true
			for t in it.tris:
				for j in 3:
					var v: Vector3 = V[I[t + j]]
					if Vector2(v.y - axle[0].y, v.z - axle[0].z).length() > rad[0] * 1.3:
						near = false; break
				if not near: break
			if near and (a.get_center() - p0).dot(f) > -0.06 and a.size.x < 0.3:
				it.cls = "steer"; continue
			var ok := true
			var umax := -9.0
			for t in it.tris:
				for j in 3:
					var r: Vector3 = V[I[t + j]] - p0
					r.x = 0.0
					var w := r.dot(f)
					if w < float(cfg.wb) or w > float(cfg.wf):
						ok = false; break
					umax = maxf(umax, r.dot(d))
				if not ok: break
			if ok and a.get_center().z > axle[1].z + 0.5:
				it.cls = "steer"
		if OS.get_cmdline_user_args().has("--list"):
			var agg := {}
			for it in isl:
				var k2: String = it.s.name.split("|")[1] + " [" + it.cls + "]"
				agg[k2] = it.ab if not agg.has(k2) else (agg[k2] as AABB).merge(it.ab)
			for k2 in agg:
				var a2: AABB = agg[k2]
				print("  MAT %-40s c=(%.2f %.2f %.2f) s=(%.2f %.2f %.2f)" % [k2, a2.get_center().x, a2.get_center().y, a2.get_center().z, a2.size.x, a2.size.y, a2.size.z])
		# grips: outermost steer vertices high on the bars
		var sv := []
		var utop := -9.0
		for it in isl:
			if it.cls != "steer": continue
			var V: PackedVector3Array = it.s.arr[Mesh.ARRAY_VERTEX]
			var I: PackedInt32Array = it.s.arr[Mesh.ARRAY_INDEX]
			for t in it.tris:
				for j in 3:
					var v: Vector3 = V[I[t + j]]
					sv.append(v)
		for v in sv: utop = maxf(utop, (v - p0).dot(d))
		grips = []
		for side in [1.0, -1.0]:
			var xe := 0.0
			for v in sv:
				if v.x * side > xe and (v - p0).dot(d) > utop - 0.32: xe = v.x * side
			xe = minf(xe, float(cfg.get("grip_x", 9.0)))
			var acc := Vector3.ZERO; var n := 0
			var inner := Vector3.ZERO; var ni := 0
			for v in sv:
				var ax: float = v.x * side
				if (v - p0).dot(d) < utop - 0.32: continue
				if ax > xe - 0.115 and ax < xe - 0.01: acc += v; n += 1
				if ax > xe - 0.2 and ax < xe - 0.13: inner += v; ni += 1
			var g := acc / maxf(n, 1)
			g.x = side * (xe - 0.055)
			var bar := Vector3(side, 0, 0)
			if ni > 0 and n > 0:
				bar = (acc / n - inner / ni).normalized()
			# the rubber grip itself: the thickest separate part at the bar end
			# (levers are thin plates, mirrors stand higher)
			var gbest = null
			for it in isl:
				if it.cls != "steer": continue
				var ga: AABB = it.ab
				var ox: float = ga.end.x if side > 0 else -ga.position.x
				if ox < xe - 0.03 or ga.size.x > 0.2 or ga.size.x < 0.06: continue
				if ga.get_center().x * side < 0.15: continue
				var thick := minf(ga.size.y, ga.size.z)
				if thick > 0.08: continue
				if gbest == null or thick > minf(gbest.ab.size.y, gbest.ab.size.z): gbest = it
			if gbest != null:
				var Vg: PackedVector3Array = gbest.s.arr[Mesh.ARRAY_VERTEX]
				var Ig: PackedInt32Array = gbest.s.arr[Mesh.ARRAY_INDEX]
				var ga2: AABB = gbest.ab
				var o_acc := Vector3.ZERO; var o_n := 0; var i_acc := Vector3.ZERO; var i_n := 0
				var all := Vector3.ZERO; var a_n := 0
				for t in gbest.tris:
					for j in 3:
						var v: Vector3 = Vg[Ig[t + j]]
						all += v; a_n += 1
						var fx: float = (v.x - ga2.position.x) / maxf(ga2.size.x, 0.001)
						if side < 0: fx = 1.0 - fx
						if fx > 0.75: o_acc += v; o_n += 1
						elif fx < 0.25: i_acc += v; i_n += 1
				g = ga2.get_center()
				if o_n > 0 and i_n > 0:
					bar = (o_acc / o_n - i_acc / i_n).normalized()
					g = (o_acc / o_n + i_acc / i_n) * 0.5
				print("  GRIP %s from part %s" % [side, gbest.s.name])
			# measured correction from textured close-ups (tools/bike_lamp_probe.gd --grip)
			var go: Vector3 = cfg.get("grip_off", Vector3.ZERO)
			g += Vector3(go.x * side, go.y, go.z)
			grips.append([g, bar])

		# the source model may have its bars turned: measure the angle between
		# the grips about the steering axis and turn fork + wheel straight
		var gv: Vector3 = grips[0][0] - grips[1][0]
		gv -= d * gv.dot(d)
		var th := atan2(gv.dot(f), gv.x)
		print("TH ", id, " ", pass_i, " ", th)
		if pass_i == 3 or absf(th) < 0.01:
			break
		print("UNTURN %s %.3f rad" % [id, th])
		var rot := Transform3D(Basis(d, th), Vector3.ZERO)
		rot = Transform3D(Basis(), p0) * rot * Transform3D(Basis(), -p0)
		for s2 in surfs:
			var V2: PackedVector3Array = s2.arr[Mesh.ARRAY_VERTEX]
			var N2 = s2.arr[Mesh.ARRAY_NORMAL]
			var I2: PackedInt32Array = s2.arr[Mesh.ARRAY_INDEX]
			var mark := {}
			for it in isl:
				if it.s != s2 or not (it.cls in ["steer", "fw"]): continue
				for t in it.tris:
					for j in 3: mark[I2[t + j]] = true
			for vi in mark:
				V2[vi] = rot * V2[vi]
				if N2 is PackedVector3Array and N2.size() > vi: N2[vi] = rot.basis * N2[vi]
			s2.arr[Mesh.ARRAY_VERTEX] = V2
			if N2 is PackedVector3Array: s2.arr[Mesh.ARRAY_NORMAL] = N2
		for it in isl:
			var V3: PackedVector3Array = it.s.arr[Mesh.ARRAY_VERTEX]
			var I3: PackedInt32Array = it.s.arr[Mesh.ARRAY_INDEX]
			var a3 := AABB(V3[I3[it.tris[0]]], Vector3.ZERO)
			for t in it.tris:
				for j in 3: a3 = a3.expand(V3[I3[t + j]])
			it.ab = a3
			it.cls = "body"
	if OS.has_environment("GRIPDBG"):
		for it in isl:
			if it.cls == "steer" and absf(it.ab.get_center().x) > 0.18:
				print("GISL %s c=%s s=%s" % [it.s.name, it.ab.get_center() - Vector3(0, ground, 0), it.ab.size])
		print("GRIPS ", grips, " ground ", ground)
	# seat top + lamps
	var seat := Vector3(0, 0, float(cfg.seat_z))
	var lamp_pts := {"head": [], "tail": []}
	var head_in_fork := false
	for it in isl:
		if it.cls == "drop": continue
		var V: PackedVector3Array = it.s.arr[Mesh.ARRAY_VERTEX]
		var I: PackedInt32Array = it.s.arr[Mesh.ARRAY_INDEX]
		if it.cls == "body":
			for t in it.tris:
				for j in 3:
					var v: Vector3 = V[I[t + j]]
					if absf(v.x) < 0.07 and absf(v.z - seat.z) < 0.06 and v.y > seat.y: seat.y = v.y
		# lamp lenses: by material name, or by triangles inside measured boxes
		# that face the right way (front / back)
		var tl := {}
		for t in it.tris:
			var p3 := (V[I[t]] + V[I[t + 1]] + V[I[t + 2]]) / 3.0 - Vector3(0, ground, 0)
			var nz := (V[I[t + 1]] - V[I[t]]).cross(V[I[t + 2]] - V[I[t]]).normalized().z
			var tag := ""
			if _match(it.s.name, cfg.head) or (_in_boxes(p3, cfg.get("head_box", [])) and absf(nz) > 0.25):
				tag = "head"
			elif _match(it.s.name, cfg.tail) or (_in_boxes(p3, cfg.get("tail_box", [])) and absf(nz) > 0.25):
				tag = "tail"
			if OS.has_environment("LAMPDBG") and absf(p3.x) < 0.07 and p3.y > 0.66 and p3.y < 0.8 and nz < -0.25:
				print("CAND z=%.3f y=%.3f nz=%.2f %s" % [p3.z, p3.y, nz, it.s.name])
			if tag == "": continue
			tl[t] = tag
			var lst: Array = lamp_pts[tag]
			lst.append(p3)
			if tag == "head" and it.cls == "steer": head_in_fork = true
		it.tl = tl
	# ---- build scene
	var root := Node3D.new(); root.name = id
	var body := Node3D.new(); body.name = "Body"; root.add_child(body)
	var fork := Node3D.new(); fork.name = "Fork"; fork.position = p0 - Vector3(0, ground, 0); root.add_child(fork)
	var fw := Node3D.new(); fw.name = "FrontWheel"; fw.position = axle[0] - p0; fork.add_child(fw)
	var rw := Node3D.new(); rw.name = "RearWheel"; rw.position = axle[1] - Vector3(0, ground, 0); root.add_child(rw)
	var targets := {"body": [body, Vector3(0, ground, 0)], "steer": [fork, p0], "fw": [fw, axle[0]], "rw": [rw, axle[1]]}
	var counts := {}
	for cls in targets:
		for lamp in ["", "head", "tail"]:
			# one mesh per (class, lamp, material)
			var by_mat := {}
			for it in isl:
				if it.cls != cls: continue
				if lamp != "" and not (it.get("tl", {}) as Dictionary).values().has(lamp): continue
				var key: String = str(it.s.mat.get_instance_id()) if it.s.mat else "none"
				if not by_mat.has(key): by_mat[key] = []
				by_mat[key].append(it)
			if by_mat.is_empty(): continue
			var am := ArrayMesh.new()
			var mats := []
			for key in by_mat:
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				var off: Vector3 = targets[cls][1]
				var nv := 0
				for it in by_mat[key]:
					var A: Array = it.s.arr
					var V: PackedVector3Array = A[Mesh.ARRAY_VERTEX]
					var I: PackedInt32Array = A[Mesh.ARRAY_INDEX]
					var N = A[Mesh.ARRAY_NORMAL]; var UV = A[Mesh.ARRAY_TEX_UV]; var T = A[Mesh.ARRAY_TANGENT]; var C = A[Mesh.ARRAY_COLOR]
					for t in it.tris:
						if _in_boxes((V[I[t]] + V[I[t + 1]] + V[I[t + 2]]) / 3.0 - Vector3(0, ground, 0), cfg.get("drop_box", [])):
							continue
						if String((it.get("tl", {}) as Dictionary).get(t, "")) != lamp:
							continue
						for j in 3:
							var vi: int = I[t + j]
							st.set_normal(N[vi] if N is PackedVector3Array and N.size() > vi else Vector3.UP)
							st.set_uv(UV[vi] if UV is PackedVector2Array and UV.size() > vi else Vector2.ZERO)
							st.add_vertex(V[vi] - off)
							nv += 1
				st.index()
				st.generate_tangents()
				st.commit(am)
				mats.append(by_mat[key][0].s.mat)
				counts[cls] = int(counts.get(cls, 0)) + nv / 3
			var mi := MeshInstance3D.new()
			mi.name = ("Lamp" + lamp.capitalize() if lamp != "" else "Mesh") + "_" + cls
			mi.mesh = am
			for k in mats.size():
				if mats[k]: am.surface_set_material(k, mats[k])
			targets[cls][0].add_child(mi)
	# markers
	var mk := func(parent: Node3D, nm: String, pos_world: Vector3, origin: Vector3) -> Node3D:
		var n := Node3D.new(); n.name = nm; n.position = pos_world - origin; parent.add_child(n); return n
	for k in 2:
		var g: Node3D = mk.call(fork, "GripL" if k == 0 else "GripR", grips[k][0], p0)
		g.set_meta("bar", grips[k][1])
	mk.call(root, "Seat", seat - Vector3(0, ground, 0), Vector3.ZERO)
	var peg: Vector3 = cfg.peg
	mk.call(root, "PegL", Vector3(peg.x, peg.y, peg.z), Vector3.ZERO)
	mk.call(root, "PegR", Vector3(-peg.x, peg.y, peg.z), Vector3.ZERO)
	root.set_meta("r_front", rad[0]); root.set_meta("r_rear", rad[1])
	root.set_meta("rake", rake)
	for tag in ["head", "tail"]:
		var pts: Array = lamp_pts[tag]
		var lens := []
		if pts.size() > 0:
			var xs := []
			for q in pts: xs.append(q.x)
			xs.sort()
			var split := false
			var cut := 0.0
			for k in range(1, xs.size()):
				if xs[k] - xs[k - 1] > 0.06: split = true; cut = (xs[k] + xs[k - 1]) * 0.5
			for side in ([0, 1] if split else [0]):
				var ab2 := AABB(); var first := true
				for q in pts:
					if split and ((q.x > cut) != (side == 0)): continue
					if first: ab2 = AABB(q, Vector3.ZERO); first = false
					else: ab2 = ab2.expand(q)
				var cen := ab2.get_center()
				# light source sits just inside the lens, never outside the body
				cen.z = ab2.end.z - 0.02 if tag == "head" else ab2.position.z + 0.02
				lens.append([cen, ab2.size])
		root.set_meta(tag + "_lens", lens)
		print("  LENS %s %s" % [tag, lens])
	_plate(root, isl, ground, cfg, lamp_pts["tail"])
	root.set_meta("head_in_fork", head_in_fork)
	root.set_meta("ground", ground)
	_own(root, root)
	var ps := PackedScene.new()
	ps.pack(root)
	var err := ResourceSaver.save(ps, OUT + id + ".scn", ResourceSaver.FLAG_COMPRESS)
	print("BAKE %s err=%d islands=%d tris=%s r=%.3f/%.3f axle=%s/%s wb=%.3f seat=%s grips=%s %dms" % [id, err, isl.size(), counts, rad[0], rad[1], axle[0], axle[1], axle[0].z - axle[1].z, seat, grips, Time.get_ticks_msec() - t0])
	holder.queue_free()
	if shots != "":
		await _shots(id, root)
	else:
		root.free()

## Rear plate (0.18 x 0.09 m) under the tail lamp: flush on the body when a
## surface is right there (scooter), otherwise on a short bracket (sport bikes).
func _plate(root: Node3D, isl: Array, ground: float, cfg: Dictionary, tail_pts: Array) -> void:
	var tc := Vector3(0, 0.75, -0.9)
	var tb := AABB()
	if tail_pts.size() > 0:
		tb = AABB(tail_pts[0], Vector3.ZERO)
		for q in tail_pts: tb = tb.expand(q)
		tc = tb.get_center()
	var pos: Vector3 = cfg.get("plate", Vector3(tc.x, tb.position.y - 0.085, 0.0))
	var hx := 0.085; var hy := 0.04
	var best := 9.0
	for it in isl:
		if it.cls != "body": continue
		var V: PackedVector3Array = it.s.arr[Mesh.ARRAY_VERTEX]
		var I: PackedInt32Array = it.s.arr[Mesh.ARRAY_INDEX]
		for t in it.tris:
			for j in 3:
				var v: Vector3 = V[I[t + j]] - Vector3(0, ground, 0)
				if absf(v.x - pos.x) < hx and absf(v.y - pos.y) < hy and v.z < best: best = v.z
	var flush := best < tb.position.z + 0.12
	var pz := best - 0.004 if flush else tb.position.z + 0.05
	var pl := Node3D.new(); pl.name = "Plate"; root.add_child(pl)
	pl.position = Vector3(pos.x, pos.y, pz)
	pl.rotation.x = 0.0 if flush else deg_to_rad(-12.0)
	pl.set_meta("bracket", 0.0 if flush else maxf(0.0, tb.position.y - (pos.y + 0.045)) + 0.03)
	print("  PLATE pos=%s flush=%s" % [pl.position, flush])

func _in_boxes(p: Vector3, boxes: Array) -> bool:
	for b in boxes:
		if (b as AABB).has_point(p): return true
	return false

func _own(n: Node, o: Node) -> void:
	for ch in n.get_children():
		ch.owner = o
		_own(ch, o)

## Debug renders: parts tinted by class, bars turned 0.45 rad.
func _shots(id: String, root: Node3D) -> void:
	var vp := SubViewport.new(); vp.size = Vector2i(1200, 900); vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(vp)
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.85, 0.87, 0.9)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.75, 0.75, 0.75)
	we.environment = e; vp.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.8, 0.6, 0); vp.add_child(sun)
	vp.add_child(root)
	var tint := {"Body": Color(0.6, 0.6, 0.6), "Fork": Color(0.2, 0.4, 1), "FrontWheel": Color(0.1, 0.8, 0.2), "RearWheel": Color(0.9, 0.2, 0.1)}
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		var p := m.get_parent()
		var col: Color = tint.get(String(p.name), Color.WHITE)
		if String(m.name).begins_with("Lamp"): col = Color(1, 1, 0)
		var sm := StandardMaterial3D.new(); sm.albedo_color = col
		m.material_override = sm
	for nm in ["GripL", "GripR", "Seat", "PegL", "PegR"]:
		var n := root.find_child(nm, true, false) as Node3D
		var s := MeshInstance3D.new(); var sp := SphereMesh.new(); sp.radius = 0.025; sp.height = 0.05; s.mesh = sp
		var sm := StandardMaterial3D.new(); sm.albedo_color = Color(1, 0, 1); sm.no_depth_test = true; s.material_override = sm
		n.add_child(s)
	var fork := root.get_node("Fork") as Node3D
	var rake: float = root.get_meta("rake")
	var cam := Camera3D.new(); vp.add_child(cam); cam.current = true
	for view in ["side", "front", "persp", "persp_turn", "top_turn"]:
		fork.transform.basis = Basis(Vector3(0, cos(rake), -sin(rake)), 0.45 if view.ends_with("turn") else 0.0)
		match view:
			"side":
				cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 1.6; cam.position = Vector3(5, 0.65, 0); cam.look_at(Vector3(0, 0.65, 0))
			"front":
				cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 1.4; cam.position = Vector3(0, 0.65, 5); cam.look_at(Vector3(0, 0.65, 0))
			"top_turn":
				cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 2.4; cam.position = Vector3(0, 5, 0.01); cam.look_at(Vector3.ZERO, Vector3.FORWARD)
			_:
				cam.projection = Camera3D.PROJECTION_PERSPECTIVE; cam.fov = 40; cam.position = Vector3(2.4, 1.5, 2.6); cam.look_at(Vector3(0, 0.6, 0.1))
		for fr in 3: await process_frame
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png("%s/%s_%s.png" % [shots, id, view])
	vp.queue_free()
