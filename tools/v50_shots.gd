extends Node
## v50 dev: close-up shots of traffic bikes / microbuses / cars and the
## far-stand-in paint check (just before and after the HLOD swap distance).
##   godot --path . res://tools/v50_shots.tscn -- --mode=free --nohud
var main: Node
var shots := "/tmp/v50/shots"
func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(shots)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	run()

func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [shots, name])
	print("V50SHOT ", name)

func run() -> void:
	await frames(30)
	if main.mode != main.Mode.FREE:
		main.start_free_roam()
	await frames(240)
	print("V50 hlod_near=", Car.hlod_near)
	var cam := Camera3D.new()
	cam.fov = 60
	main.add_child(cam)
	var picks := {"bike": null, "van": null, "car": null}
	var pp: Vector3 = main.player.global_position
	for c in main.traffic:
		if c.process_mode == Node.PROCESS_MODE_DISABLED: continue
		var k := "bike" if c.is_bike else ("van" if bool(c.profile.get("van", false)) else "car")
		if picks[k] == null or c.global_position.distance_to(pp) < picks[k].global_position.distance_to(pp):
			picks[k] = c
	for k in picks:
		var c: Car = picks[k]
		if c == null: continue
		for d in [7.0, Car.hlod_near - 4.0, Car.hlod_near + 6.0]:
			var x := c.global_transform
			var f := x.basis.z; f.y = 0; f = f.normalized()
			cam.global_position = x.origin - f * d + Vector3.UP * (1.8 + d * 0.08) + f.cross(Vector3.UP) * 1.5
			cam.look_at(x.origin + Vector3.UP * 0.6, Vector3.UP)
			cam.make_current()
			main.set_process(false)
			await frames(3)
			await shot("%s_%s_%dm" % [k, c.id, int(d)])
			main.set_process(true)
	get_tree().quit()
