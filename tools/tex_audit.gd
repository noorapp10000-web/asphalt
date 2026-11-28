extends SceneTree
## v49: lists every texture the baked city uses, biggest first (RAM/VRAM audit).
var seen := {}
var rows := []
var mrows := []
var meshb := 0

func _tex(t: Texture2D, owner: String) -> void:
	if t == null or seen.has(t): return
	seen[t] = true
	var img := t.get_image()
	var fmt := img.get_format() if img else -1
	var bytes := img.get_data_size() if img else 0
	rows.append([bytes, "%dx%d fmt=%d mips=%s %s path=%s [%s]" % [t.get_width(), t.get_height(), fmt, img.has_mipmaps() if img else false, t.get_class(), t.resource_path, owner]])

func _mat(m: Material, owner: String) -> void:
	if m == null or seen.has(m): return
	seen[m] = true
	for p in m.get_property_list():
		if p.type == TYPE_OBJECT:
			var v = m.get(p.name)
			if v is Texture2D: _tex(v, owner)
	if m is ShaderMaterial and (m as ShaderMaterial).shader:
		for u in (m as ShaderMaterial).shader.get_shader_uniform_list():
			var v = (m as ShaderMaterial).get_shader_parameter(u.name)
			if v is Texture2D: _tex(v, owner)
	if m.next_pass: _mat(m.next_pass, owner)

func _init() -> void:
	var st: Array = []
	for path in OS.get_environment("AUDIT").split(","):
		st.append((load(path) as PackedScene).instantiate())
	while st.size():
		var n: Node = st.pop_back()
		st.append_array(n.get_children())
		if n is GeometryInstance3D:
			_mat((n as GeometryInstance3D).material_override, n.name)
			var mesh: Mesh = null
			if n is MeshInstance3D:
				mesh = n.mesh
				for i in (n as MeshInstance3D).get_surface_override_material_count(): _mat(n.get_surface_override_material(i), n.name)
			elif n is MultiMeshInstance3D and n.multimesh: mesh = n.multimesh.mesh
			if mesh and not seen.has(mesh):
				seen[mesh] = true
				var vb := 0
				for i in mesh.get_surface_count():
					var a := mesh.surface_get_arrays(i)
					vb += (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() * 40 + ((a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() * 4 if a[Mesh.ARRAY_INDEX] != null else 0)
				meshb += vb
				mrows.append([vb, "%s %s" % [n.name, mesh.resource_path]])
				for i in mesh.get_surface_count(): _mat(mesh.surface_get_material(i), n.name)
		if n is Sprite3D: _tex(n.texture, n.name)
		if n is Decal: _tex(n.texture_albedo, n.name)
	rows.sort_custom(func(a, b): return a[0] > b[0])
	var tot := 0
	for r in rows: tot += r[0]
	mrows.sort_custom(func(a, b): return a[0] > b[0])
	print("MESHES=%d approx=%dMB" % [mrows.size(), meshb / 1048576])
	for i in mrows.size(): print("  mesh %6.1fMB %s" % [mrows[i][0] / 1048576.0, mrows[i][1]])
	print("TEXTURES=%d total=%dMB" % [rows.size(), tot / 1048576])
	for i in min(80, rows.size()): print("%7.1fMB %s" % [rows[i][0] / 1048576.0, rows[i][1]])
	quit()
