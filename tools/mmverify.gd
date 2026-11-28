extends Node
## Counts MultiMesh nodes/instances after the real main scene ran its merge.
func _ready() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	for i in 30: await get_tree().process_frame
	var nodes := 0
	var inst := 0
	var stack: Array = [main]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MultiMeshInstance3D:
			nodes += 1
			var mm := (n as MultiMeshInstance3D).multimesh
			if mm: inst += mm.instance_count
		stack.append_array(n.get_children())
	print("AFTER_MERGE mm_nodes=", nodes, " instances=", inst)
	get_tree().quit()
