extends SceneTree
func _init() -> void:
	var ps: PackedScene = load("res://assets/city/city_baked.scn")
	var city := ps.instantiate()
	var with_lods := 0
	var no_lods := 0
	var meshes_seen := {}
	var stack: Array = [city]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D and n.mesh:
			var rid: RID = n.mesh.get_rid()
			if not meshes_seen.has(rid):
				meshes_seen[rid] = true
				var has := false
				for s in n.mesh.get_surface_count():
					if n.mesh.surface_get_lod_count(s) > 1:
						has = true
				if has: with_lods += 1
				else: no_lods += 1
		stack.append_array(n.get_children())
	print("unique_meshes=", meshes_seen.size(), " with_lods=", with_lods, " no_lods=", no_lods)
	quit()
