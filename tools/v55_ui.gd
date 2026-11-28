extends Node
## v55 dev: the touch steering wheel -- Toyota wheel (with horn) for the
## microbus only, the standard wheel for every other car.
var main: Node
func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/v55/ui")
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	run()
func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
func shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/v55/ui/%s.png" % n)
	print("SHOT ", n)
func touch(idx: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = idx; e.position = p; e.pressed = down
	get_viewport().push_input(e, true)
func drag(idx: int, p: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = idx; e.position = p
	get_viewport().push_input(e, true)
func run() -> void:
	await frames(30)
	Save.data.settings["steer_mode"] = "wheel"
	for id in ["hiace", "corolla"]:
		if not Save.CARS.has(id):
			continue
		Save.data.selected = id
		if main.mode != main.Mode.FREE: main.start_free_roam()
		main.spawn_player(main.city.spawn_xform)
		main._layout_hud()
		await frames(40)
		var w = main.touch.wheel
		print("UI %s skin=%s visible=%s" % [id, w.node.skin, w.node.visible])
		await shot("ui_%s" % id)
		if id == "hiace":
			var r: Rect2 = w.rect
			touch(0, r.get_center() + Vector2(-r.size.x * 0.38, 0), true)
			await frames(3)
			drag(0, r.get_center() + Vector2(0, -r.size.y * 0.38))
			await frames(25)
			await shot("ui_hiace_turn")
			touch(0, r.get_center(), false)
			await frames(20)
			touch(1, main.touch.horn.rect.get_center(), true)
			await frames(10)
			print("UI horn sfx=%s horn_on=%s" % [main.sfx.horn, w.node.horn_on])
			await shot("ui_hiace_horn")
			touch(1, main.touch.horn.rect.get_center(), false)
			await frames(10)

	get_tree().quit()
