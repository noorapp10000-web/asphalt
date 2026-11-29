extends Node3D
## Dev-only harness: runs the real fuel_seq against a stub car + real walker.
const FuelSeq := preload("res://scripts/fuel_seq.gd")
const WalkerScript := preload("res://scripts/walker.gd")
const StubPlayer := preload("res://tools/test_stub_player.gd")

var walker: CharacterBody3D
var on_foot := false
var player: Node3D
var ctx_btn: Button
var _fuel_seq: RefCounted
var _entering := false
var _exiting := false
var _ctx := ""
var _t := 0.0
var _last_print := -2.0

func _ready() -> void:
	var floor_body := StaticBody3D.new()
	var fs := CollisionShape3D.new()
	var fb := BoxShape3D.new()
	fb.size = Vector3(120, 1, 120)
	fs.shape = fb
	floor_body.add_child(fs)
	floor_body.position = Vector3(-30, -0.5, -30)
	floor_body.collision_layer = 1
	add_child(floor_body)
	player = StubPlayer.new()
	add_child(player)
	player.global_position = Vector3(-30, 0, -30) + Vector3(-1.0, 0, 2.6)
	player.global_rotation.y = PI * 0.5
	ctx_btn = Button.new()
	add_child(ctx_btn)
	_fuel_seq = FuelSeq.new()
	print("TEST start, fuel=", player.fuel)
	_fuel_seq.start(self)

func _exit_car() -> void:
	if on_foot:
		return
	walker = WalkerScript.new()
	add_child(walker)
	walker.setup("m01")
	walker.global_position = player.global_position + Vector3(1.2, 0, 0.6)
	_exiting = true   # mirror main.gd: the door + slide-out play first
	get_tree().create_timer(0.9).timeout.connect(func():
		_exiting = false
		on_foot = true)
	print("TEST exited car")

func _ctx_set(c: String) -> void:
	_ctx = c
	print("TEST ctx=", c)

func _toast(t: String) -> void:
	print("TEST toast: ", t)

func tr2(en: String, ar: String) -> String:
	return en + " | " + ar

func _process(_dt: float) -> void:
	_t += _dt
	if _t - _last_print >= 3.0:
		_last_print = _t
		var wp := Vector3.ZERO
		if walker and is_instance_valid(walker): wp = walker.global_position
		print("TEST t=", int(_t), " running=", _fuel_seq.running, " fuel=", snappedf(player.fuel, 0.1), " walker=", wp, " btn=", ctx_btn.text)
	if _t > 45.0:
		print("TEST DONE fuel=", player.fuel, " money=", Save.data.money)
		get_tree().quit()
