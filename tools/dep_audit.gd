extends SceneTree
## v49: prints every res:// file reachable at runtime (dependency closure of
## the game scenes, the baked city, the light car/bike models and every file
## matched by a dynamic path pattern used in the scripts).
var seen := {}

func _walk(p: String) -> void:
	if seen.has(p): return
	seen[p] = true
	for d in ResourceLoader.get_dependencies(p):
		var dp := String(d).get_slice("::", 2) if String(d).contains("::") else String(d)
		if dp.begins_with("uid://"):
			dp = ResourceUID.get_id_path(ResourceUID.text_to_id(dp))
		if dp != "": _walk(dp)

func _init() -> void:
	for r in OS.get_environment("ROOTS").split(",", false):
		_walk(r)
	var f := FileAccess.open("/tmp/reachable.txt", FileAccess.WRITE)
	for k in seen.keys(): f.store_line(k)
	print("REACHABLE=", seen.size())
	quit()
