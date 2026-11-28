extends Node
## v51 dev: simulated finger on the bike steering bar / throttle / wheelie.
var main: Node
func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	run()
func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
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
	if main.mode != main.Mode.FREE: main.start_free_roam()
	await frames(30)
	var r: Rect2 = main.touch.bsteer.rect
	print("V51T bsteer visible=", main.touch.bsteer.node.visible, " rect=", r, " hud=", main.hud.visible, " mode=", main.mode, " bike=", main.player.is_bike)
	touch(0, r.position + Vector2(r.size.x * 0.1, r.size.y * 0.5), true)
	await frames(20)
	print("V51T left: steer_in=%.2f bar=%.2f" % [main.player.steer_in, main.touch.bsteer.node.value])
	drag(0, r.position + Vector2(r.size.x * 0.85, r.size.y * 0.5))
	await frames(25)
	print("V51T right: steer_in=%.2f bar=%.2f" % [main.player.steer_in, main.touch.bsteer.node.value])
	var g: Rect2 = main.touch.grip_r.rect
	touch(1, g.get_center(), true)
	await frames(60)
	print("V51T gas: throttle=%.2f speed=%.1f" % [main.player.throttle, main.player.speed_kmh])
	touch(1, g.get_center(), false)
	touch(0, r.position, false)
	await frames(25)
	print("V51T release: steer_in=%.2f bar=%.2f" % [main.player.steer_in, main.touch.bsteer.node.value])
	var wr: Rect2 = main.touch.wheelie.rect
	touch(2, wr.get_center(), true)
	await frames(3)
	touch(2, wr.get_center(), false)
	await frames(30)
	print("V51T wheelie spin=%.2f (want %.2f)" % [main.touch.wheelie.node.spin, PI])
	get_tree().quit()
