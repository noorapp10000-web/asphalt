extends Node3D
const VanKit = preload("res://scripts/van_kit.gd")
var cam: Camera3D
func shot(n: String, pos: Vector3, look: Vector3, up := Vector3.UP, size := 3.0) -> void:
	cam.size = size
	cam.global_position = pos; cam.look_at(look, up)
	for i in 12: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/shots/probe_%s.png" % n)
func _ready() -> void:
	var we := WorldEnvironment.new(); var env := Environment.new()
	env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.9, 0.95, 1.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color.WHITE; env.ambient_light_energy = 0.8
	we.environment = env; add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, -70, 0); add_child(sun)
	var lite: Node3D = load("res://assets/cars/lite/hiace.scn").instantiate()
	var body: MeshInstance3D = lite.get_node("Body")
	var a = OS.get_cmdline_user_args()
	var box := AABB(Vector3(-0.66, 0.62, -0.55), Vector3(1.5, 0.83, 0.77))
	var door := AABB(Vector3(-1.25, 0.36, -0.70), Vector3(0.39, 1.59, 1.38))
	var b: Array = VanKit.split_box(body.mesh, box)
	var d: Array = VanKit.split_box(body.mesh, door)
	var mb := MeshInstance3D.new(); mb.mesh = b[1]; add_child(mb)
	var md := MeshInstance3D.new(); md.mesh = d[1]; add_child(md); md.position.y = 2.2
	print("bench aabb ", (b[1] as ArrayMesh).get_aabb(), " door aabb ", (d[1] as ArrayMesh).get_aabb())
	cam = Camera3D.new(); add_child(cam); cam.make_current()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	await shot("p_side", Vector3(-6, 2.2, 0), Vector3(0, 2.2, 0), Vector3.UP, 4.4)
	await shot("p_inside", Vector3(6, 2.2, 0), Vector3(0, 2.2, 0), Vector3.UP, 4.4)
	await shot("p_front", Vector3(0, 1.0, 6), Vector3(0, 1.0, 0), Vector3.UP, 2.5)
	get_tree().quit()
