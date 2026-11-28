extends SceneTree
func _initialize() -> void:
	for f in OS.get_cmdline_user_args():
		var n: Node = (load("res://assets/cars/src/%s.glb" % f) as PackedScene).instantiate()
		print("=== ", f)
		for m in n.find_children("*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = m
			var mats := []
			for s in mi.mesh.get_surface_count():
				var mt := mi.get_active_material(s)
				mats.append(mt.resource_name if mt else "-")
			print(String(n.get_path_to(mi)), " | ", mats)
		n.free()
	quit(0)
