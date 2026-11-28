extends Node
## v55 dev: the Toyota OEM steering wheel model -- tree, size, plane, render.
var out := "/tmp/v55/probe"
func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	var w: Node3D = (load("res://assets/cars/src/hiace_wheel/toyota_steering_oem.glb") as PackedScene).instantiate()
	add_child(w)
	_dump(w, 0)
	var pts := PackedVector3Array()
	var aabb := AABB()
	var first := true
	for m in w.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = m
		var xf := w.global_transform.affine_inverse() * mi.global_transform
		var a: AABB = xf * mi.mesh.get_aabb()
		print("MESH ", w.get_path_to(mi), " aabb=", a, " surfaces=", mi.mesh.get_surface_count())
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s)
			print("   surf ", s, " mat=", mat.resource_name if mat else "null", " ", (mat as BaseMaterial3D).albedo_color if mat is BaseMaterial3D else "", " tex=", (mat as BaseMaterial3D).albedo_texture != null if mat is BaseMaterial3D else "")
		aabb = a if first else aabb.merge(a)
		first = false
	print("TOTAL aabb=", aabb, " size=", aabb.size)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.3, 0.32, 0.36)
	env.environment.ambient_light_color = Color(1, 1, 1)
	env.environment.ambient_light_energy = 0.6
	add_child(env)
	var l := DirectionalLight3D.new()
	add_child(l)
	l.rotation_degrees = Vector3(-40, 30, 0)
	var c := Camera3D.new()
	add_child(c)
	c.current = true
	var ctr := aabb.get_center()
	var r := aabb.size.length()
	for v in [["px", Vector3(1, 0, 0)], ["nx", Vector3(-1, 0, 0)], ["py", Vector3(0, 1, 0)], ["ny", Vector3(0, -1, 0)], ["pz", Vector3(0, 0, 1)], ["nz", Vector3(0, 0, -1)]]:
		c.global_position = ctr + (v[1] as Vector3) * r * 1.3
		var upv := Vector3.UP if absf((v[1] as Vector3).y) < 0.5 else Vector3.FORWARD
		c.look_at(ctr, upv)
		for i in 6: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, v[0]])
	get_tree().quit()
func _dump(n: Node, d: int) -> void:
	var extra := ""
	if n is Node3D: extra = " pos=%s rot=%s scale=%s" % [str((n as Node3D).position), str((n as Node3D).rotation_degrees), str((n as Node3D).scale)]
	print("  ".repeat(d), n.name, " [", n.get_class(), "]", extra)
	for c in n.get_children(): _dump(c, d + 1)
