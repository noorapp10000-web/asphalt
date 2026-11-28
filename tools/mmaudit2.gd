extends SceneTree
func _init() -> void:
	var ps: PackedScene = load("res://assets/city/city_baked.scn")
	var city := ps.instantiate()
	get_root().add_child(city)
	var bymesh := {}
	var stack: Array = [city]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MultiMeshInstance3D and String(n.name).split("@")[0].rstrip("0123456789_-") == "":
			var mm := (n as MultiMeshInstance3D).multimesh
			if mm and mm.mesh:
				var key := str(mm.mesh.get_instance_id())
				if not bymesh.has(key):
					var v := 0
					for s in mm.mesh.get_surface_count():
						var arr: Array = mm.mesh.surface_get_arrays(s)
						if arr.size() > Mesh.ARRAY_VERTEX and arr[Mesh.ARRAY_VERTEX] != null:
							v += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
					var mat: Material = null
					if mm.mesh.get_surface_count() > 0:
						mat = mm.mesh.surface_get_material(0)
					bymesh[key] = [mm.mesh.resource_path, v, 0, 0, mat.resource_path if mat else "?", (n as GeometryInstance3D).visibility_range_end]
				bymesh[key][2] += 1
				bymesh[key][3] += mm.instance_count
		stack.append_array(n.get_children())
	print("distinct unnamed meshes: ", bymesh.size())
	for k in bymesh:
		var b: Array = bymesh[k]
		print("MESH path=", b[0], " verts=", b[1], " mminstances=", b[2], " total_instances=", b[3], " mat=", b[4], " range_end=", b[5])
	quit()
