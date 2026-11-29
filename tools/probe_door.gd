extends SceneTree
func _box_of(root: Node3D) -> AABB:
	var bb := AABB()
	var first := true
	var meshes: Array = []
	if root is MeshInstance3D and (root as MeshInstance3D).mesh != null:
		meshes.append(root)
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		meshes.append(mi)
	for mi in meshes:
		var m: MeshInstance3D = mi
		var xf: Transform3D = root.global_transform.affine_inverse() * m.global_transform
		for si in m.mesh.get_surface_count():
			var vs: PackedVector3Array = m.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
			for v in vs:
				var lv: Vector3 = xf * v
				bb = AABB(lv, Vector3.ZERO) if first else bb.expand(lv)
				first = false
	return bb

func _initialize() -> void:
	var cor: Node3D = (load("res://assets/cars/lite/corolla.scn") as PackedScene).instantiate()
	print("COR body box: ", _box_of(cor.get_node("Body") as Node3D))
	var door: Node3D = cor.get_node_or_null("DoorFL")
	if door:
		print("COR DoorFL pivot pos: ", door.position)
		print("COR DoorFL box (pivot-local): ", _box_of(door))
		for c in door.get_children():
			var mi := c as MeshInstance3D
			if mi and mi.mesh:
				for si in mi.mesh.get_surface_count():
					var vs: PackedVector3Array = mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
					var mb := AABB()
					var f := true
					for v in vs:
						mb = AABB(v, Vector3.ZERO) if f else mb.expand(v)
						f = false
					print("  part ", mi.name, " surf ", si, " verts ", vs.size(), " box ", mb)
	cor.free()
	quit(0)
