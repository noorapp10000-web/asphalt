extends SceneTree
## Headless audit: loads scenes, counts render/physics cost drivers.

var stats := {
	"MeshInstance3D": 0, "CollisionShape3D": 0, "RigidBody3D": 0,
	"CharacterBody3D": 0, "StaticBody3D": 0, "AnimatableBody3D": 0,
	"AnimationPlayer": 0, "GPUParticles3D": 0, "Light3D": 0,
	"OmniLight3D": 0, "SpotLight3D": 0, "DirectionalLight3D": 0,
	"total_nodes": 0, "vertices": 0, "skin_meshes": 0, "materials": {},
}
var multi_surface := 0
var high_vert_meshes: Array = []

func walk(n: Node) -> void:
	stats.total_nodes += 1
	var t := n.get_class()
	if stats.has(t):
		stats[t] += 1
	if n is MeshInstance3D and n.mesh:
		var verts := 0
		for s in n.mesh.get_surface_count():
			var arr: Array = n.mesh.surface_get_arrays(s)
			if arr.size() > Mesh.ARRAY_VERTEX and arr[Mesh.ARRAY_VERTEX] != null:
				verts += arr[Mesh.ARRAY_VERTEX].size()
			var mat: Material = n.mesh.surface_get_material(s)
			if mat:
				stats.materials[mat.resource_path if mat.resource_path != "" else "builtin"] = true
		if n.mesh.get_surface_count() > 4:
			multi_surface += 1
		stats.vertices += verts
		if n.skin != null:
			stats.skin_meshes += 1
		if verts > 50000:
			high_vert_meshes.append([n.name, verts])
	if n is Light3D:
		stats.Light3D += 1
	for c in n.get_children():
		walk(c)

func audit_scene(path: String) -> void:
	if not ResourceLoader.exists(path):
		print("MISSING: ", path)
		return
	var ps: PackedScene = load(path)
	if not ps:
		print("LOAD FAIL: ", path)
		return
	var inst := ps.instantiate()
	for k in stats:
		if stats[k] is int: stats[k] = 0
		elif stats[k] is Dictionary: stats[k] = {}
	multi_surface = 0
	high_vert_meshes = []
	walk(inst)
	print("\n===== ", path, " =====")
	for k in stats:
		if stats[k] is int and stats[k] > 0:
			print("  ", k, ": ", stats[k])
	print("  multi_surface(>4): ", multi_surface)
	print("  unique_materials: ", stats.materials.size())
	high_vert_meshes.sort_custom(func(a, b): return a[1] > b[1])
	for h in high_vert_meshes.slice(0, 10):
		print("  HIGH_VERT: ", h[0], " = ", h[1])
	inst.free()

func _init() -> void:
	audit_scene("res://scenes/main.tscn")
	audit_scene("res://scenes/boot.tscn")
	audit_scene("res://assets/city/city_baked.scn")
	# sample car scenes
	var dir := DirAccess.open("res://assets/cars/lite")
	if dir:
		for f in dir.get_files():
			if f.ends_with(".scn"):
				audit_scene("res://assets/cars/lite/" + f)
				break
	# people sample
	for p in ["res://assets/people/m01.glb", "res://assets/people/f01.glb"]:
		audit_scene(p)
	quit()
