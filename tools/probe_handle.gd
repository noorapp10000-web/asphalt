extends Node3D
const CarScript := preload("res://scripts/car.gd")
const DoorScript := preload("res://scripts/car_door.gd")
func _ready() -> void:
	var c: VehicleBody3D = CarScript.new()
	add_child(c)
	c.setup("corolla", {"paint": 2}, false)
	print("PROBE door_nodes: ", c.door_nodes.size())
	var d = DoorScript.attach(c)
	print("PROBE attach null? ", d == null)
	if d:
		print("PROBE has_handle=", d._has_handle, " handle_local=", d._handle_local, " ext=", d._ext_handle_local)
		print("PROBE pivot=", d._pivot.name, " pos=", d._pivot.position, " children=", d._pivot.get_child_count())
		for ch in d._pivot.get_children():
			print("PROBE child: ", ch.name, " ", ch.get_class())
	get_tree().quit()
