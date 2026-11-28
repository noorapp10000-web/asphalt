extends SceneTree
func verts_of(m: Mesh) -> int:
	var v := 0
	for s in m.get_surface_count():
		var arr: Array = m.surface_get_arrays(s)
		if arr.size() > Mesh.ARRAY_VERTEX and arr[Mesh.ARRAY_VERTEX] != null:
			v += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	return v
func sample(pt: Vector3, far: float) -> void:
	var draws := 0
	var verts := 0
	var mm_draws := 0
	var stack: Array = [get_root()]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MultiMeshInstance3D:
			var mm := (n as MultiMeshInstance3D).multimesh
			if mm and mm.mesh and pt.distance_to((n as Node3D).global_position) < far:
				mm_draws += 1
				verts += verts_of(mm.mesh) * mm.visible_instance_count
		elif n is MeshInstance3D and (n as MeshInstance3D).mesh:
			var g := n as GeometryInstance3D
			var d := pt.distance_to((n as Node3D).global_position)
			var r := g.visibility_range_end
			var lim := far if r <= 0.0 else minf(r, far)
			if d < lim:
				draws += (n as MeshInstance3D).mesh.get_surface_count()
				verts += verts_of((n as MeshInstance3D).mesh)
		stack.append_array(n.get_children())
	print("AT ", pt, " draws=", draws, " verts=", verts, " multimeshes=", mm_draws)
func _init() -> void:
	var ps: PackedScene = load("res://assets/city/city_baked.scn")
	var city := ps.instantiate()
	get_root().add_child(city)
	var box := AABB()
	var first := true
	var stack: Array = [city]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D and (n as MeshInstance3D).mesh:
			var b: AABB = (n as Node3D).global_transform * (n as MeshInstance3D).get_aabb()
			if first: box = b; first = false
			else: box = box.merge(b)
		stack.append_array(n.get_children())
	print("city_box=", box)
	var c := box.get_center()
	sample(Vector3(c.x, 0, c.z), 280.0)
	sample(Vector3(box.position.x + box.size.x*0.25, 0, box.position.z + box.size.z*0.25), 280.0)
	sample(Vector3(box.end.x - box.size.x*0.25, 0, box.end.z - box.size.z*0.25), 280.0)
	quit()
