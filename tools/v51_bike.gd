extends Node
## v51 dev: bike steering visual check. godot --path . res://tools/v51_bike.tscn -- --mode=free --car=sonic
var main: Node
var shots := "/tmp/v50/shots51"
var steer := 0.0
var tag := "x"
func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(shots)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tag="): tag = a.substr(6)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	run()
func _process(_d: float) -> void:
	if main and main.player:
		main.key_steer = steer
func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [shots, name])
	print("V51SHOT ", name)
func run() -> void:
	await frames(30)
	if main.mode != main.Mode.FREE:
		main.start_free_roam()
	await frames(60)
	await shot(tag + "_hud")
	var cam := Camera3D.new()
	main.add_child(cam)
	for s in [0.0, 1.0, -1.0]:
		steer = s
		await frames(40)
		var p: Car = main.player
		print("V51 steer_in=", p.steer_in, " steering=", p.steering)
		for v in [["side", Vector3(2.6, 1.0, 0.6)], ["front", Vector3(0.4, 1.3, 3.0)]]:
			var x := p.global_transform
			cam.global_position = x * v[1]
			cam.look_at(x * Vector3(0, 0.5, 0.4), Vector3.UP)
			cam.make_current()
			await frames(2)
			await shot("%s_%s_%d" % [tag, v[0], int(s)])
	get_tree().quit()
