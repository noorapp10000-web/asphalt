extends Node3D
## Dev-only stub of car.gd's API surface used by fuel_seq.
var fuel := 20.0
var damage := 0.0
var speed_kmh := 0.0
var handbrake := true
var body_aabb := AABB(Vector3(-1.0, -0.2, -2.3), Vector3(2.0, 1.6, 4.6))
var cockpit_point := Vector3(0.45, 1.3, 0.2)
func select_range(_r: String) -> void: pass
