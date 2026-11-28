extends SceneTree
func _init() -> void:
	var ps: PackedScene = load("res://assets/city/city_baked.scn")
	var city := ps.instantiate()
	get_root().add_child(city)
	var groups := {}
	var stack: Array = [city]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MultiMeshInstance3D:
			var key := String(n.name).split("@")[0].rstrip("0123456789_-")
			var mm := (n as MultiMeshInstance3D).multimesh
			var ic := mm.instance_count if mm else 0
			if not groups.has(key): groups[key] = [0, 0]
			groups[key][0] += 1
			groups[key][1] += ic
		stack.append_array(n.get_children())
	var arr := []
	for k in groups: arr.append([k, groups[k][0], groups[k][1]])
	arr.sort_custom(func(a, b): return a[1] > b[1])
	for a in arr.slice(0, 25):
		print("MM ", a[0], " nodes=", a[1], " instances=", a[2])
	quit()
