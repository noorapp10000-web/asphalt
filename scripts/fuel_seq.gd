extends RefCounted
## v59 — gas-station fuelling sequence. Park inside a fuel area, tap the
## context button: the driver gets out, walks to the nearest dispenser,
## pulls the 92 nozzle, opens the car's tank flap and pumps unit by unit.
## Tap again (or wander off) to stop; you pay for what you actually took.
## All animation is tweens + two small runtime meshes — nothing per-frame
## except one hose cylinder while the sequence runs.

const CENTER := Vector3(-30.0, 0.0, -30.0)   # forecourt centre (city_details.gas_station)
const ISLAND_X := [-10.5, -3.5, 3.5, 10.5]
const ISLAND_Z := [-1.25, 1.25]
const RATE := 9.0        # tank units per second
const PRICE := 4.0       # $ per unit (matches the old flat service cost)
const L_PER_UNIT := 0.6  # display litres per unit

var running := false
var cancel := false
var M: Node
var _nozzle: Node3D
var _hose: MeshInstance3D
var _flap: Node3D
var _flap_sx := 1.0

func start(m: Node) -> void:
	if running:
		return
	if m.player == null or m.player.speed_kmh > 3.0:
		m._toast(m.tr2("Stop the car first", "قفّل العربية الأول"))
		return
	cancel = false
	_run(m)   # fire-and-forget coroutine

func _run(m: Node) -> void:
	M = m
	if not M.on_foot:
		M._exit_car()
	running = true
	M._ctx_set("fueling")
	# wait for the exit animation to hand us a walker on the ground
	var tw := 0.0
	while tw < 6.0:
		if M.on_foot and not M._exiting:
			break
		if not M._exiting and M.walker == null:
			break
		await M.get_tree().physics_frame
		tw += M.get_physics_process_delta_time()
	if not _ok():
		_finish(0, 0.0, false)
		return
	var w: CharacterBody3D = M.walker
	# nearest dispenser holster (grade 92 lane) to the car
	var holster := Vector3.ZERO
	var face := Vector3(1, 0, 0)
	var best := 1e18
	for ix in ISLAND_X:
		for iz in ISLAND_Z:
			for s in [-1.0, 1.0]:
				var h: Vector3 = CENTER + Vector3(ix + s * 0.43, 1.22, iz - 0.32)
				var dd: float = h.distance_squared_to(M.player.global_position)
				if dd < best:
					best = dd
					holster = h
					face = Vector3(s, 0, 0)
	# walk to the pump
	var stand_pump: Vector3 = holster + face * 0.62
	stand_pump.y = 0.0
	w.auto_target = stand_pump
	var arrived := await _await_walk(w, stand_pump, 15.0)
	w.auto_target = Vector3.INF
	if not arrived or not _ok():
		_finish(0, 0.0, false)
		return
	var tank := _tank_point()
	w.rotation.y = atan2(tank.x - w.global_position.x, tank.z - w.global_position.z)
	_spawn_nozzle(holster, face)
	_open_flap()
	# pick up the nozzle, carry it to the tank
	await _move_nozzle(_hand_point(w), 0.35)
	var out: Vector3 = (tank - M.player.global_position)
	out.y = 0.0
	out = out.normalized()
	var stand_car: Vector3 = tank + out * 0.62
	stand_car.y = 0.0
	w.auto_target = stand_car
	arrived = await _await_walk(w, stand_car, 15.0)
	w.auto_target = Vector3.INF
	if not arrived or not _ok():
		await _stow(holster)
		_finish(0, 0.0, false)
		return
	w.rotation.y = atan2(-out.x, -out.z)
	_nozzle.rotation.y = atan2(out.x, out.z)
	await _move_nozzle(tank + out * 0.07, 0.4)
	# pump
	var fuel0: float = M.player.fuel
	var spent := 0.0
	while not cancel and M.player.fuel < 100.0:
		var dt: float = M.get_physics_process_delta_time()
		await M.get_tree().physics_frame
		var add := RATE * dt
		if float(Save.data.money) - spent - add * PRICE < 0.0:
			break
		M.player.fuel = minf(100.0, M.player.fuel + add)
		spent += add * PRICE
		_tick_hose(holster)
		M.ctx_btn.text = "⛽ %.1fL — $%d\n%s" % [(M.player.fuel - fuel0) * L_PER_UNIT, int(spent), M.tr2("tap to stop", "اضغط للوقف")]
		if w.global_position.distance_to(tank) > 3.0:
			break
	await _stow(holster)
	_finish(int(round(spent)), (M.player.fuel - fuel0) * L_PER_UNIT, true)

func _ok() -> bool:
	return not cancel and M.walker != null and is_instance_valid(M.walker) and M.player != null

func _await_walk(w: CharacterBody3D, target: Vector3, timeout: float) -> bool:
	var t := 0.0
	while t < timeout and not cancel:
		var d: Vector3 = target - w.global_position
		d.y = 0.0
		if d.length() < 0.3:
			return true
		await M.get_tree().physics_frame
		t += M.get_physics_process_delta_time()
	return false

func _tank_point() -> Vector3:
	var bb: AABB = M.player.body_aabb
	var sx := 1.0 if M.player.cockpit_point.x >= 0.0 else -1.0
	_flap_sx = sx
	var local := Vector3((bb.end.x + 0.01) * sx if sx > 0.0 else bb.position.x - 0.01,
		bb.position.y + bb.size.y * 0.5, bb.end.z - bb.size.z * 0.18)
	return M.player.global_transform * local

func _hand_point(w: CharacterBody3D) -> Vector3:
	var b: Basis = w.global_transform.basis
	return w.global_position + b.x * 0.28 + b.z * 0.22 + Vector3(0, 0.95, 0)

func _spawn_nozzle(holster: Vector3, face: Vector3) -> void:
	# pistol: grip + barrel + spout (one node, three boxes)
	_nozzle = Node3D.new()
	M.add_child(_nozzle)
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0.06, 0.06, 0.07)
	black.roughness = 0.5
	var green := StandardMaterial3D.new()
	green.albedo_color = Color(0.1, 0.55, 0.2)
	green.roughness = 0.5
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.6, 0.62, 0.65)
	steel.metallic = 0.8
	steel.roughness = 0.35
	var grip := MeshInstance3D.new()
	var gb := BoxMesh.new()
	gb.size = Vector3(0.05, 0.16, 0.07)
	grip.mesh = gb
	grip.material_override = green
	grip.position = Vector3(0, -0.06, 0)
	_nozzle.add_child(grip)
	var body := MeshInstance3D.new()
	var bb2 := BoxMesh.new()
	bb2.size = Vector3(0.06, 0.07, 0.2)
	body.mesh = bb2
	body.material_override = black
	body.position = Vector3(0, 0.04, 0.04)
	_nozzle.add_child(body)
	var spout := MeshInstance3D.new()
	var sp := CylinderMesh.new()
	sp.top_radius = 0.014
	sp.bottom_radius = 0.014
	sp.height = 0.22
	spout.mesh = sp
	spout.material_override = steel
	spout.position = Vector3(0, 0.05, 0.2)
	spout.rotation.x = PI * 0.5
	_nozzle.add_child(spout)
	_nozzle.global_position = holster
	_nozzle.rotation.y = atan2(face.x, face.z)
	# hose: one cylinder stretched holster -> nozzle, re-ticked while active
	_hose = MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.028
	hm.bottom_radius = 0.028
	hm.height = 1.0
	_hose.mesh = hm
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color(0.05, 0.05, 0.05)
	hmat.roughness = 0.85
	_hose.material_override = hmat
	M.add_child(_hose)
	_hose_tick(holster)

func _tick_hose(holster: Vector3) -> void:
	_hose_tick(holster)

func _hose_tick(from: Vector3) -> void:
	if _hose == null or _nozzle == null:
		return
	var to: Vector3 = _nozzle.global_position
	var d: Vector3 = to - from
	var dist := d.length()
	if dist < 0.05:
		_hose.visible = false
		return
	_hose.visible = true
	var mid: Vector3 = (from + to) * 0.5 + Vector3(0, -0.08, 0)
	var up := Vector3.UP if absf(d.normalized().y) < 0.98 else Vector3.RIGHT
	var b := Basis.looking_at(d.normalized(), up) * Basis(Vector3.RIGHT, PI * 0.5)
	_hose.global_transform = Transform3D(b.scaled(Vector3(1, dist * 1.04, 1)), mid)

func _move_nozzle(to: Vector3, dur: float) -> void:
	var tw: Tween = M.create_tween()
	tw.tween_property(_nozzle, "global_position", to, dur)
	await tw.finished

func _open_flap() -> void:
	var bb: AABB = M.player.body_aabb
	var sx := _flap_sx
	_flap = Node3D.new()
	M.player.add_child(_flap)
	var hinge := Vector3((bb.end.x + 0.012) * sx if sx > 0.0 else bb.position.x - 0.012,
		bb.position.y + bb.size.y * 0.5, bb.end.z - bb.size.z * 0.18 - 0.08)
	_flap.position = hinge
	var plate := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.012, 0.13, 0.16)
	plate.mesh = pm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.08, 0.08, 0.09)
	mat.roughness = 0.5
	plate.material_override = mat
	plate.position = Vector3(0, 0, 0.08)
	_flap.add_child(plate)
	var tw: Tween = M.create_tween()
	tw.tween_property(_flap, "rotation:y", sx * 1.9, 0.4)

func _close_flap() -> void:
	if _flap == null:
		return
	var tw: Tween = M.create_tween()
	tw.tween_property(_flap, "rotation:y", 0.0, 0.35)
	await tw.finished
	_flap.queue_free()
	_flap = null

func _stow(holster: Vector3) -> void:
	await _move_nozzle(holster, 0.45)
	await _close_flap()
	if _hose:
		_hose.queue_free()
		_hose = null
	if _nozzle:
		_nozzle.queue_free()
		_nozzle = null

func _finish(cost: int, litres: float, pumped: bool) -> void:
	if cost > 0:
		Save.add_money(-cost)
	running = false
	cancel = false
	if pumped:
		M._toast(M.tr2("Tank filled: %.1fL for $%d" % [litres, cost], "اتموّنت: %.1f لتر بـ $%d" % [litres, cost]))
	M._ctx_set("fuel")
