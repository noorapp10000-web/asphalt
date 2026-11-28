extends Node
## v54 dev: microbus geometry probe (door opening, sill, roof edge).
var main: Node
func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	run()
func wait(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < sec * 1000.0:
		await get_tree().process_frame
func run() -> void:
	await wait(3.0)
	main.start_free_roam()
	Save.data.selected = "hiace"
	main.spawn_player(main.city.spawn_xform)
	await wait(1.0)
	var car: Node3D = main.player
	var inv := car.global_transform.affine_inverse()
	for mi in car.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null: continue
		var a: AABB = (inv * m.global_transform) * m.mesh.get_aabb()
		print("MESH ", car.get_path_to(m), " ", a)
	var body := car.get_node_or_null("Model/Body") as MeshInstance3D
	if body == null:
		for mi in car.find_children("Body", "MeshInstance3D", true, false): body = mi
	var xf := inv * body.global_transform
	var bins := {}
	for s in body.mesh.get_surface_count():
		var V: PackedVector3Array = body.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		for v0 in V:
			var v := xf * v0
			if v.z < -0.75 or v.z > 0.75: continue
			var yb := int(floor(v.y * 10.0))
			if not bins.has(yb): bins[yb] = [INF, -INF]
			bins[yb][0] = minf(bins[yb][0], v.x)
			bins[yb][1] = maxf(bins[yb][1], v.x)
	var ks := bins.keys(); ks.sort()
	for k in ks:
		print("Y %.1f  minx %.3f maxx %.3f" % [k / 10.0, bins[k][0], bins[k][1]])
	print("seat_points ", VanKit.seat_points())
	get_tree().quit()
