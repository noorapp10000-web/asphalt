extends SceneTree
func _init() -> void:
	var ps: PackedScene = load("res://assets/city/city_baked.scn")
	var city := ps.instantiate()
	get_root().add_child(city)
	var pt := Vector3(0, 0, -7.5)
	var far := 280.0
	var groups := {}
	var stack: Array = [city]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D and (n as MeshInstance3D).mesh:
			var g := n as GeometryInstance3D
			var d := pt.distance_to((n as Node3D).global_position)
			var r := g.visibility_range_end
			var lim := far if r <= 0.0 else minf(r, far)
			if d < lim:
				var key := String(n.name).split("@")[0].rstrip("0123456789_")
				var v := 0
				var m: Mesh = (n as MeshInstance3D).mesh
				for s in m.get_surface_count():
					var arr: Array = m.surface_get_arrays(s)
					if arr.size() > Mesh.ARRAY_VERTEX and arr[Mesh.ARRAY_VERTEX] != null:
						v += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
				if not groups.has(key): groups[key] = [0, 0, r]
				groups[key][0] += 1
				groups[key][1] += v
		stack.append_array(n.get_children())
	var arr2 := []
	for k in groups: arr2.append([k, groups[k][0], groups[k][1], groups[k][2]])
	arr2.sort_custom(func(a, b): return a[1] > b[1])
	for a in arr2.slice(0, 20):
		print("GRP ", a[0], " count=", a[1], " verts=", a[2], " range_end=", a[3])
	quit()
