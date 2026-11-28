extends Node
## v55: renders the Toyota OEM wheel face-on (transparent PNG) for the
## microbus touch steering control: res://assets/ui/controls/wheel_hiace.png
##   godot --path . res://tools/v55_wheel_ui.tscn
const OUT := "res://assets/ui/controls/wheel_hiace.png"
const SZ := 1024
func _ready() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(SZ, SZ)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.85, 0.87, 0.92)
	env.environment.ambient_light_energy = 0.55
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	# reflections from a sky (the background itself stays transparent)
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.55, 0.65, 0.85)
	sm.sky_horizon_color = Color(0.9, 0.9, 0.92)
	sm.ground_bottom_color = Color(0.12, 0.12, 0.13)
	sm.ground_horizon_color = Color(0.5, 0.5, 0.52)
	sky.sky_material = sm
	env.environment.sky = sky
	env.environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	vp.add_child(env)
	var key := DirectionalLight3D.new()
	key.light_energy = 1.35
	vp.add_child(key)
	key.look_at_from_position(Vector3(-1.2, 1.6, 2.0), Vector3.ZERO)
	var fill := DirectionalLight3D.new()
	fill.light_energy = 0.45
	fill.light_color = Color(0.85, 0.9, 1.0)
	vp.add_child(fill)
	fill.look_at_from_position(Vector3(1.5, -0.4, 1.6), Vector3.ZERO)
	var rim := DirectionalLight3D.new()
	rim.light_energy = 0.6
	vp.add_child(rim)
	rim.look_at_from_position(Vector3(0.2, 2.0, -0.6), Vector3.ZERO)
	var holder := Node3D.new()
	vp.add_child(holder)
	var w: Node3D = (load(Car.OEM_WHEEL) as PackedScene).instantiate()
	holder.add_child(w)
	var nmesh := w.find_children("*", "MeshInstance3D", true, false)
	Car._oem_materials(nmesh)
	var pts := Car._pts_of(w, nmesh)
	var n := Car._plane_normal(pts)
	var rimv: Array = Car._rim_of(pts, n, Vector3.UP)
	var logo := Vector3.ZERO
	var lk := 0
	for mi in nmesh:
		var mat: Material = (mi as MeshInstance3D).mesh.surface_get_material(0)
		if mat and String(mat.resource_name).begins_with("chrome"):
			for p in Car._pts_of(w, [mi], 400):
				logo += p; lk += 1
	var back := n
	if lk > 0 and (logo / lk - (rimv[0] as Vector3)).dot(n) > 0.0:
		back = -n
	var up := (Vector3.UP - back * Vector3.UP.dot(back)).normalized()
	var B_new := Basis(up.cross(back).normalized(), up, back)
	var B_cam := Basis(Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1))   # back -> -Z (face to camera)
	var rot := B_cam * B_new.transposed()
	w.transform = Transform3D(rot, -(rot * (rimv[0] as Vector3)))
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var R: float = rimv[1]
	cam.size = R * 2.0 * 1.035
	cam.position = Vector3(0, 0, 2.0)
	cam.near = 0.05
	cam.far = 5.0
	vp.add_child(cam)
	cam.current = true
	for i in 30: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.save_png(ProjectSettings.globalize_path(OUT))
	img.save_png("/tmp/v55/wheel_hiace.png")
	print("WHEEL UI saved R=%.4f size=%d" % [R, SZ])
	get_tree().quit()
