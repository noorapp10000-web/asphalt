extends Node
## v49: memory/time probe — runs the real boot -> game flow and prints RAM/VRAM.
var t := 0.0
var nxt := 0.0
func _ready() -> void:
	print("FEAT s3tc=", RenderingServer.has_os_feature("s3tc"), " bptc=", RenderingServer.has_os_feature("bptc"), " etc2=", RenderingServer.has_os_feature("etc2"), " astc=", RenderingServer.has_os_feature("astc"), " gpu=", RenderingServer.get_video_adapter_name(), " lowend=", Save.low_end())
	add_child(load("res://scenes/boot.tscn").instantiate())
func _process(dt: float) -> void:
	t += dt
	if t >= nxt:
		nxt += 2.0
		var rss := 0
		var f := FileAccess.open("/proc/self/status", FileAccess.READ)
		if f:
			for l in f.get_as_text().split("\n"):
				if l.begins_with("VmRSS"): rss = int(l.split(":")[1].strip_edges().split(" ")[0]) / 1024
		print("T=%.0fs static=%dMB vram=%dMB tex=%dMB buf=%dMB rss=%dMB objs=%d nodes=%d draws=%d fps=%d" % [t,
			Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576,
			Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576, Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576,
			rss, Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Engine.get_frames_per_second()])
	if t > float(OS.get_environment("PROBE_T") if OS.has_environment("PROBE_T") else "60"):
		get_tree().quit()

var _audited := false
func _physics_process(_d: float) -> void:
	if t > 14.0 and not _audited:
		_audited = true
		var A = load("res://tools/tex_audit.gd")
		var a = A.new() if false else null
		var seen := {}
		var rows := []
		var st: Array = [get_tree().root]
		while st.size():
			var n: Node = st.pop_back()
			st.append_array(n.get_children())
			var mats := []
			if n is GeometryInstance3D:
				mats.append(n.material_override)
				var mesh: Mesh = null
				if n is MeshInstance3D: mesh = n.mesh
				elif n is MultiMeshInstance3D and n.multimesh: mesh = n.multimesh.mesh
				if mesh:
					for i in mesh.get_surface_count(): mats.append(mesh.surface_get_material(i))
				if n is MeshInstance3D:
					for i in n.get_surface_override_material_count(): mats.append(n.get_surface_override_material(i))
			if n is Viewport and n != get_tree().root:
				rows.append([n.size.x * n.size.y * 4 * (2 if n.msaa_3d else 1), "VIEWPORT %s %s upd=%d" % [n.get_path(), n.size, n.render_target_update_mode]])
			for m in mats:
				if m == null or seen.has(m): continue
				seen[m] = true
				var texs := []
				for p in m.get_property_list():
					if p.type == TYPE_OBJECT and m.get(p.name) is Texture2D: texs.append(m.get(p.name))
				if m is ShaderMaterial and m.shader:
					for u in m.shader.get_shader_uniform_list():
						if m.get_shader_parameter(u.name) is Texture2D: texs.append(m.get_shader_parameter(u.name))
				for tx in texs:
					if seen.has(tx): continue
					seen[tx] = true
					var img: Image = tx.get_image()
					rows.append([img.get_data_size() if img else 0, "%s %dx%d fmt=%d %s" % [tx.get_class(), tx.get_width(), tx.get_height(), img.get_format() if img else -1, tx.resource_path]])
		rows.sort_custom(func(x, y): return x[0] > y[0])
		var tot := 0
		for r in rows: tot += r[0]
		print("LIVE TEX total=%dMB n=%d" % [tot / 1048576, rows.size()])
		for i in min(40, rows.size()): print("  %6.1fMB %s" % [rows[i][0] / 1048576.0, rows[i][1]])
