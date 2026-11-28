extends SceneTree
func _init() -> void:
	var ps: PackedScene = load("res://assets/city/city_baked.scn")
	var city := ps.instantiate()
	var parked := 0
	var parked_verts := 0
	var proxy_verts := 0
	var all_verts := 0
	var stack: Array = [city]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D and (n as MeshInstance3D).mesh:
			var v := 0
			var m: Mesh = (n as MeshInstance3D).mesh
			for s in m.get_surface_count():
				var arr: Array = m.surface_get_arrays(s)
				if arr.size() > Mesh.ARRAY_VERTEX and arr[Mesh.ARRAY_VERTEX] != null:
					v += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			all_verts += v
			if n.name == "Body" and n.get_parent() is Node3D and (n.get_parent() as Node).has_meta("body_aabb"):
				parked_verts += v
			if n.name == "Proxy":
				proxy_verts += v
		if n is Node3D and (n as Node).has_meta("body_aabb"):
			parked += 1
		stack.append_array(n.get_children())
	print("parked_cars=", parked, " parked_body_verts=", parked_verts, " proxy_verts=", proxy_verts, " all_verts=", all_verts)
	quit()
