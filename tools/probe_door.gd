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
		if m.mesh == null:
			continue
		var xf: Transform3D = root.global_transform.affine_inverse() * m.global_transform
		for si in m.mesh.get_surface_count():
			var vs: PackedVector3Array = m.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
			for v in vs:
				var lv: Vector3 = xf * v
				bb = AABB(lv, Vector3.ZERO) if first else bb.expand(lv)
				first = false
	return bb

func _initialize() -> void:
	var fus: Node3D = (load("res://assets/cars/lite/fusion.scn") as PackedScene).instantiate()
	var door: Node3D = fus.get_node_or_null("DoorFL")
	print("FUS DoorFL pivot pos: ", door.position)
	print("FUS DoorFL mesh box (pivot-local): ", _box_of(door))
	print("FUS whole box: ", _box_of(fus))
	fus.free()
	var cor: Node3D = (load("res://assets/cars/lite/corolla.scn") as PackedScene).instantiate()
	var body := cor.get_node("Body") as MeshInstance3D
	var bb := _box_of(body)
	print("COR body box: ", bb)
	# side profile: max +x of body verts per z-slice (driver side, door band y)
	var prof := {}
	for si in body.mesh.get_surface_count():
		var vs: PackedVector3Array = body.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
		for v in vs:
			if v.x < 0.5 or v.y < 0.35 or v.y > 1.45:
				continue
			var zi := int(floor(v.z / 0.05))
			prof[zi] = maxf(prof.get(zi, 0.0), v.x)
	var keys := prof.keys()
	keys.sort()
	var line := "COR zprofile(x*100): "
	for k in keys:
		line += "%d:%d " % [k, int(round(prof[k] * 100.0))]
	print(line)
	cor.free()
	quit(0)
