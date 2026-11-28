extends Node
var main: Node
var out := "/tmp/v53/hang"
func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	run()
func wait(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < sec * 1000.0:
		await get_tree().process_frame
func shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])
	print("SHOT ", n)
func run() -> void:
	await wait(3.0)
	main.start_free_roam()
	Save.data.selected = "hiace"
	main.spawn_player(main.city.spawn_xform)
	await wait(2.0)
	main._micro_attach()
	main.player.handbrake = true
	main.player.freeze = true
	main.hud.visible = false
	main.micro_line.seat_now(14)
	main.micro_line.hang_now(2, 0.0, 1400.0)
	var t0 := Time.get_ticks_msec()
	while main.player.door_open < 0.99 and Time.get_ticks_msec() - t0 < 60000:
		await get_tree().process_frame
	print("door_open=", main.player.door_open)
	await wait(1.0)
	var x: Transform3D = main.player.global_transform
	var c := Camera3D.new()
	add_child(c)
	c.fov = 45
	c.current = true
	var views := {"side": Vector3(-5.0, 1.3, 0.3), "front": Vector3(-3.2, 1.3, 4.0), "rear": Vector3(-3.4, 1.4, -4.0), "top": Vector3(-2.6, 4.5, 0.25)}
	for k in views:
		c.global_position = x * views[k]
		c.look_at(x * Vector3(-1.05, 1.0, 0.2), Vector3.UP)
		await wait(0.8)
		await shot(k)
	get_tree().quit()
