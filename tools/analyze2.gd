extends SceneTree
## Audit 2: visibility ranges, lights, shadows in the baked city.

func _init() -> void:
	var ps: PackedScene = load("res://assets/city/city_baked.scn")
	var city := ps.instantiate()
	var with_range := 0
	var without_range := 0
	var verts_with := 0
	var verts_without := 0
	var lights := 0
	var lights_shadow := 0
	var lights_big_range := 0
	var big_no_range: Array = []
	var stack: Array = [city]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is GeometryInstance3D:
			var g := n as GeometryInstance3D
			var verts := 0
			if n is MeshInstance3D and n.mesh:
				for s in n.mesh.get_surface_count():
					var arr: Array = n.mesh.surface_get_arrays(s)
					if arr.size() > Mesh.ARRAY_VERTEX and arr[Mesh.ARRAY_VERTEX] != null:
						verts += arr[Mesh.ARRAY_VERTEX].size()
			if g.visibility_range_end > 0.0:
				with_range += 1
				verts_with += verts
			else:
				without_range += 1
				verts_without += verts
				if verts > 20000:
					big_no_range.append([n.name, verts])
		if n is OmniLight3D or n is SpotLight3D:
			lights += 1
			var l := n as Light3D
			if l.shadow_enabled:
				lights_shadow += 1
			var rng := 0.0
			if n is OmniLight3D: rng = (n as OmniLight3D).omni_range
			if n is SpotLight3D: rng = (n as SpotLight3D).spot_range
			if rng > 15.0:
				lights_big_range += 1
		stack.append_array(n.get_children())
	print("with_range=", with_range, " verts_with=", verts_with)
	print("without_range=", without_range, " verts_without=", verts_without)
	print("pos_lights=", lights, " with_shadow=", lights_shadow, " range>15m=", lights_big_range)
	big_no_range.sort_custom(func(a, b): return a[1] > b[1])
	for b in big_no_range.slice(0, 15):
		print("NO_RANGE_BIG: ", b[0], " verts=", b[1])
	city.free()
	quit()
