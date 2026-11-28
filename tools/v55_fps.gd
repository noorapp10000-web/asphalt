extends Node
## v55 dev: frame-rate probe, OEM wheel on vs off (-- --no-oem).
var main: Node
func _ready() -> void:
	if OS.get_cmdline_user_args().has("--no-oem"):
		Car.oem_wheel_on = false
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	run()
func run() -> void:
	for i in 60: await get_tree().process_frame
	Save.data.selected = "hiace"
	main.start_free_roam()
	main.spawn_player(main.city.spawn_xform)
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < 4000: await get_tree().process_frame
	var f0 := Engine.get_process_frames()
	t = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < 8000: await get_tree().process_frame
	var fr := float(Engine.get_process_frames() - f0) / 8.0
	print("FPS oem=%s fps=%.2f prims=%d" % [Car.oem_wheel_on, fr, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	get_tree().quit()
