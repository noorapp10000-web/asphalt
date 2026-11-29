extends VehicleBody3D
class_name Car
## Realistic-ish drivetrain on top of Godot's VehicleBody3D raycast suspension:
## torque curve, 6-speed gearbox (auto/manual), reverse, ABS-like brake,
## handbrake (rear lock + reduced rear grip), speed-sensitive steering,
## aero drag, rolling resistance, downforce, fuel, damage and lights.
## Also hosts a lightweight AI driver for city traffic.

signal crashed(strength: float)

const MODEL_SCALE := 1.0
const STEERING_LOCK := 3.0 * PI
const FINAL_DRIVE := 4.4
const REVERSE_RATIO := 3.3
const RATIOS := [3.5, 2.15, 1.5, 1.16, 0.94, 0.78]

var id := ""
var profile := {}
var is_player := true
var throttle := 0.0
var brake_in := 0.0
var steer_in := 0.0
var handbrake := false
var selector := "D"
var driver_hands: Node3D
var steering_pivot: Node3D
var selector_mesh: Node3D
var _visual_steering := 0.0
var scan_wheel_visuals: Array[Node3D] = []
var scan_wheel_spin := 0.0
var gear := 1
var auto_gear := true
var rpm := 850.0
var speed_kmh := 0.0
var forward_speed := 0.0
var fuel := 100.0
var damage := 0.0
var _bump_cool := [0.0, 0.0]   # front / rear axle jolt cooldowns
var lights_on := false
var engine_on := true
var grip_mult := 1.0
var steer_sens := 1.0

var max_torque := 300.0
var max_rpm := 7000.0
var idle_rpm := 850.0
var brake_force := 28.0
var max_steer := 0.6
var base_grip := 2.8
var wheel_radius_m := 0.5
var power_w := 250000.0
var vmax_kmh := 250.0

var wheels: Array[VehicleWheel3D] = []
var rear_wheels: Array[VehicleWheel3D] = []
var brake_lights: Array[OmniLight3D] = []
var head_lights: Array[SpotLight3D] = []
var reverse_light: OmniLight3D
var paint_mats: Array[ShaderMaterial] = []
var body_aabb := AABB()
var body_color := Color(0.5, 0.5, 0.55)
var cockpit_point := Vector3(0, 1.3, 0.2)
var hood_point := Vector3(0, 1.4, 1.2)
var _shift_cool := 0.0
var _last_vel := Vector3.ZERO

# realism extras
static var skids: SkidMarks
static var _key_cache := {}
const PAINT_SHADER := preload("res://shaders/car_paint.gdshader")
var indicator := 0          # 0 off, -1 left, 1 right, 2 hazard
var blink_on := false
var _blink_t := 0.0
var ind_lights: Array[OmniLight3D] = []   # FL, FR, RL, RR
var tcs_on := true
var tcs_active := false
var abs_active := false
var neon_light: OmniLight3D
var interior: Node3D
## v46: microbus sliding door (kerb side). door_open 0 = shut, 1 = fully back.
var slide_door: Node3D
var slide_door_mesh: MeshInstance3D
var door_nodes: Array[Node3D] = []   # v57: real hinged doors (lite Door* pivots)
var door_open := 0.0
## v54: people hanging on the open sliding door ("متشعلقين"). While > 0 the
## door can NOT be closed.
var door_lock := 0
var van_seats: MeshInstance3D
const DOOR_TRAVEL := 1.10     # m the sliding door rolls back (clear opening ~1.1 m, real HiAce)
var _door_tw: Tween
signal door_moved(opening: bool)
var steer_wheel_mesh: Node3D
var dash_label: Label3D
var smoke: Array[CPUParticles3D] = []
var engine_smoke: CPUParticles3D
var exhaust_smoke: CPUParticles3D   # v57: tailpipe puffs (dark diesel on the microbus)
var _puff_acc := 0.0
var skidding := 0.0
var _mark_last := {}
var wet := false
var std_paint: Array[StandardMaterial3D] = []
var real_steer: Node3D
var _real_steer_basis := Basis()
var _real_steer_axis := Vector3.FORWARD

## Detailed CC0 model (Spectral GT RS): authored +X forward, separate wheel parts.
func _setup_real(cfg: Dictionary, up_susp: int, height_off: float) -> void:
	var model: Node3D = (load(profile.model) as PackedScene).instantiate()
	model.name = "Model"
	model.rotation.y = -PI * 0.5
	add_child(model)
	var paint: Color = Save.PAINTS[int(cfg.get("paint", 0)) % Save.PAINTS.size()]
	body_color = paint
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		for s in m.mesh.get_surface_count():
			var src := m.mesh.surface_get_material(s)
			if src is StandardMaterial3D and String(src.resource_name).contains("Glass") and not String(src.resource_name).contains("Display"):
				var g: StandardMaterial3D = src.duplicate()
				g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				g.albedo_color = Color(0.05, 0.06, 0.08, 0.3)
				g.metallic = 0.6
				g.roughness = 0.04
				m.set_surface_override_material(s, g)
				continue
			if src is StandardMaterial3D and (String(src.resource_name).contains("Clearcoat") or String(src.resource_name).contains("Shadow Panels")):
				var key := String(src.resource_name)
				var mat: StandardMaterial3D = null
				for e in std_paint:
					if e.resource_name == key:
						mat = e
				if mat == null:
					mat = src.duplicate()
					mat.resource_name = key
					mat.albedo_color = paint if key.contains("Clearcoat") else paint.darkened(0.55)
					if key.contains("Clearcoat"):
						std_paint.append(mat)
				m.set_surface_override_material(s, mat)
	var all_parts: Array = []
	var wheel_specs := []
	for prefix in ["Front_Left", "Front_Right", "Rear_Left", "Rear_Right"]:
		var tire: Node3D = model.find_child(prefix + "_Tire", true, false)
		if tire == null:
			continue
		var txf := model.transform * _rel_xf(tire, model)
		var r := 0.36
		if tire is MeshInstance3D:
			r = (tire as MeshInstance3D).get_aabb().size.y * 0.5
		var parts: Array = []
		for n in model.find_children(prefix + "_*", "Node3D", true, false):
			var nm := String(n.name)
			if nm.contains("Brake_Line") or nm.contains("Caliper"):
				continue
			parts.append(n)
		all_parts.append_array(parts)
		wheel_specs.append([prefix, txf.origin, r, parts])
	body_aabb = _calc_aabb(model, all_parts)
	for spec in wheel_specs:
		var center: Vector3 = spec[1]
		var w := VehicleWheel3D.new()
		w.name = spec[0]
		wheel_radius_m = spec[2]
		w.position = Vector3(center.x, center.y + 0.12 - height_off, center.z)
		w.wheel_radius = wheel_radius_m
		w.wheel_rest_length = 0.16 - 0.03 * up_susp
		w.suspension_travel = 0.2
		w.suspension_stiffness = (42.0 + 10.0 * up_susp) * (mass / 1300.0) * 0.7 + 14.0
		w.suspension_max_force = mass * 9.8 * 1.6
		w.damping_compression = 2.4 + 0.4 * up_susp
		w.damping_relaxation = 3.2 + 0.4 * up_susp
		w.wheel_roll_influence = 0.015
		w.wheel_friction_slip = base_grip
		var front := String(spec[0]).begins_with("Front")
		w.use_as_steering = front
		match String(profile.drive):
			"fwd": w.use_as_traction = front
			"rwd": w.use_as_traction = not front
			_: w.use_as_traction = true
		add_child(w)
		var inv := Transform3D(Basis(), -center)
		for part in spec[3]:
			var pxf: Transform3D = inv * model.transform * _rel_xf(part, model)
			part.get_parent().remove_child(part)
			part.owner = null
			w.add_child(part)
			part.transform = pxf
		wheels.append(w)
		if not front:
			rear_wheels.append(w)
	model.position.y = -height_off * 0.5
	var ctrl: Node3D = model.find_child("STEERING_INPUT_CTRL", true, false)
	var ring: Node3D = model.find_child("Steering_Wheel", true, false)
	if ctrl:
		var p := (model.transform * _rel_xf(ctrl, model)).origin
		cockpit_point = Vector3(p.x, p.y + 0.18, p.z - 0.62)
		if ring and ring.get_parent() != ctrl:
			var gx := _rel_xf(ring, model)
			var cx := _rel_xf(ctrl, model)
			ring.get_parent().remove_child(ring)
			ctrl.add_child(ring)
			ring.transform = cx.affine_inverse() * gx
		real_steer = ctrl
		# authored ring faces sideways; turn it to face the driver, with a slight rake
		_real_steer_basis = Basis(Vector3(0, 0, 1), deg_to_rad(-18)) * Basis(Vector3.UP, -PI * 0.5) * ctrl.transform.basis
		ctrl.transform.basis = _real_steer_basis
		var parent_xf := model.transform * _rel_xf(ctrl.get_parent(), model) if ctrl.get_parent() != model else model.transform
		_real_steer_axis = (parent_xf.basis.inverse() * Vector3(0, 0, 1)).normalized()

## Baked light model (tools/bake_cars.gd): one mesh per material + LODs.
static var force_raw := false
static var _lite_cache := {}

static func lite_path(car_id: String) -> String:
	return "res://assets/cars/lite/%s.scn" % car_id

static func lite_scene(car_id: String) -> PackedScene:
	if force_raw:
		return null
	if not _lite_cache.has(car_id):
		var p := lite_path(car_id)
		_lite_cache[car_id] = load(p) if ResourceLoader.exists(p) else null
	return _lite_cache[car_id]

func _setup_lite(cfg: Dictionary, up_susp: int, height_off: float) -> void:
	var lite: Node3D = lite_scene(id).instantiate()
	var model := Node3D.new()
	model.name = "Model"
	add_child(model)
	var body: MeshInstance3D = lite.get_node("Body")
	lite.remove_child(body)
	body.owner = null
	model.add_child(body)
	body_aabb = lite.get_meta("body_aabb")
	var sz := body_aabb.size
	var r: float = lite.get_meta("wheel_radius")
	wheel_radius_m = r
	var wb: float = float(profile.get("wheelbase", sz.z * 0.62)) / (2.0 * sz.z)
	for spec in [["FL", 1, 1], ["FR", -1, 1], ["RL", 1, -1], ["RR", -1, -1]]:
		var w := VehicleWheel3D.new()
		w.name = spec[0]
		w.position = Vector3(spec[1] * sz.x * 0.41, r + 0.12 - height_off, spec[2] * sz.z * wb)
		w.wheel_radius = r
		w.wheel_rest_length = 0.16 - 0.03 * up_susp
		w.suspension_travel = 0.2
		w.suspension_stiffness = (42.0 + 10.0 * up_susp) * (mass / 1300.0) * 0.7 + 14.0
		w.suspension_max_force = mass * 9.8 * 1.6
		w.damping_compression = 2.4 + 0.4 * up_susp
		w.damping_relaxation = 3.2 + 0.4 * up_susp
		w.wheel_roll_influence = 0.015
		w.wheel_friction_slip = base_grip
		var front: bool = spec[2] > 0
		w.use_as_steering = front
		match String(profile.drive):
			"fwd": w.use_as_traction = front
			"rwd": w.use_as_traction = not front
			_: w.use_as_traction = true
		add_child(w)
		wheels.append(w)
		if not front:
			rear_wheels.append(w)
	model.position.y = 0.0
	for k in 4:
		var pv: Node3D = lite.get_node_or_null("W%d" % k)
		if pv == null:
			continue
		lite.remove_child(pv)
		pv.owner = null
		add_child(pv)
		scan_wheel_visuals.append(pv)
		_straighten_wheel(pv)
		_recentre_wheel(k, pv)
	_fit_wheel_hubs(height_off)
	cockpit_point = profile.get("eye", lite.get_meta("eye", Vector3(sz.x * 0.2, sz.y * 0.82, -sz.z * 0.06)))
	head_aabb = lite.get_meta("head_aabb", AABB())
	tail_aabb = lite.get_meta("tail_aabb", AABB())
	for key in ["head_l", "head_r", "tail_l", "tail_r", "ind0", "ind1", "ind2", "ind3"]:
		if lite.has_meta(key):
			lamp_boxes[key] = lite.get_meta(key)
	for k in 3:
		var mn: MeshInstance3D = lite.get_node_or_null("Mir%d" % k)
		if mn == null:
			continue
		lite.remove_child(mn)
		mn.owner = null
		model.add_child(mn)
		if is_player:
			mirror_nodes.append([mn, k])
	for nm in ["Head", "Tail", "Ind0", "Ind1", "Ind2", "Ind3"]:
		var ln: Node3D = lite.get_node_or_null(nm)
		if ln == null:
			continue
		lite.remove_child(ln)
		ln.owner = null
		model.add_child(ln)
		lamp_nodes[nm] = ln
	var st: Node3D = lite.get_node_or_null("Steer")
	if st:
		lite.remove_child(st)
		st.owner = null
		if is_player:
			st.name = "AnimatedSteering"
			add_child(st)
			steering_pivot = st
		else:
			model.add_child(st)
			if car_id_is_hiace() and oem_wheel_on:
				swap_oem_wheel(st, Vector3.ZERO, false)
	# v46 microbus: sliding door (always, else the body has a hole) and the
	# passenger bench rows (player only -- nobody sees inside a traffic van)
	var sd: Node3D = lite.get_node_or_null("SlideDoor")
	if sd:
		lite.remove_child(sd)
		sd.owner = null
		model.add_child(sd)
		slide_door = sd
		slide_door_mesh = sd.get_node_or_null("Mesh") as MeshInstance3D
	# v54: EVERY microbus gets all its bench rows (traffic / rival vans of
	# other colours used to show only the model's own front + 2nd row --
	# "missing seats"). Traffic vans hide them with the detailed body.
	# v57: real hinged doors -- the body shell now has a genuine opening
	for dc in lite.get_children():
		if not String(dc.name).begins_with("Door"):
			continue
		lite.remove_child(dc)
		dc.owner = null
		model.add_child(dc)
		door_nodes.append(dc)
	var seats: MeshInstance3D = lite.get_node_or_null("Seats")
	if seats:
		lite.remove_child(seats)
		seats.owner = null
		model.add_child(seats)
		van_seats = seats
		if not is_player:
			seats.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var proxy: MeshInstance3D = lite.get_node_or_null("Proxy")
	if proxy and not is_player:
		lite.remove_child(proxy)
		proxy.owner = null
		model.add_child(proxy)
	lite.free()
	if is_player:
		_tune_glass(body)
		if slide_door_mesh:
			_tune_glass(slide_door_mesh)
		for dn in door_nodes:
			var dm := dn.get_node_or_null("Mesh") as MeshInstance3D
			if dm:
				_tune_glass(dm)
		var cage := get_node_or_null("Model/Cage/Mesh") as MeshInstance3D
		if cage:
			cage.layers = CAGE_LAYER
		# v25: the rear view now lives in the HUD mirrors (Doctor Driving
		# style). Live glass stays available but off: it would cost three
		# more renders per frame on phones.
		if LIVE_GLASS:
			for mk in mirror_nodes:
				_make_mirror(mk[0], mk[1])
		_calibrate_steering()
		if id == "hiace" and oem_wheel_on:
			swap_oem_wheel(steering_pivot, steer_axis, true)
		_build_cockpit_extras()
	else:
		# traffic: detailed body only up close, one-draw proxy further away
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		apply_hlod([body, van_seats] if van_seats else [body], scan_wheel_visuals, proxy)

## Distance swap shared by traffic and parked cars (hlod_near set by quality).
static var hlod_near := 30.0
## v36: graphics preset (0 low .. 3 ultra) -> dash screen / mirror resolution
static var screen_quality := 1
static func apply_hlod(bodies: Array, wheel_pivots: Array, proxy: GeometryInstance3D) -> void:
	for b in bodies:
		(b as GeometryInstance3D).visibility_range_end = hlod_near
		(b as GeometryInstance3D).visibility_range_end_margin = 2.0
	for pv in wheel_pivots:
		for m in (pv as Node).get_children():
			if m is GeometryInstance3D:
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				m.visibility_range_end = hlod_near
				m.visibility_range_end_margin = 2.0
	if proxy:
		proxy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		proxy.visibility_range_begin = hlod_near
		proxy.visibility_range_begin_margin = 2.0
		proxy.visibility_range_end = 260.0

## Community Sketchfab models (Vivekkk-1/3D-Models): arbitrary scale/orientation.
## Normalised to real length, +Z forward; physics wheels are invisible and the
## model's own wheels stay as part of the body.
func _setup_scan(cfg: Dictionary, up_susp: int, height_off: float) -> void:
	var raw: Node3D = (load(profile.model) as PackedScene).instantiate()
	var model := Node3D.new()
	model.name = "Model"
	add_child(model)
	model.add_child(raw)
	var a := _calc_aabb(raw, [])
	var yaw := float(profile.get("yaw", 0.0))
	if a.size.x > a.size.z:
		yaw += PI * 0.5
	raw.rotation.y = deg_to_rad(0) + yaw
	a = _calc_aabb(model, [])
	var k: float = float(profile.get("len", 4.6)) / max(a.size.z, 0.01)
	raw.scale *= k
	raw.position *= k
	a = _calc_aabb(model, [])
	var c := a.get_center()
	raw.position -= Vector3(c.x, a.position.y, c.z)
	a = _calc_aabb(model, [])
	body_aabb = a
	var sz := a.size
	var r: float = clampf(sz.y * 0.25, 0.3, 0.42)
	wheel_radius_m = r
	var wb: float = float(profile.get("wheelbase", sz.z * 0.62)) / (2.0 * sz.z)
	for spec in [["FL", 1, 1], ["FR", -1, 1], ["RL", 1, -1], ["RR", -1, -1]]:
		var w := VehicleWheel3D.new()
		w.name = spec[0]
		w.position = Vector3(spec[1] * sz.x * 0.41, r + 0.12 - height_off, spec[2] * sz.z * wb + c.z * 0.0)
		w.wheel_radius = r
		w.wheel_rest_length = 0.16 - 0.03 * up_susp
		w.suspension_travel = 0.2
		w.suspension_stiffness = (42.0 + 10.0 * up_susp) * (mass / 1300.0) * 0.7 + 14.0
		w.suspension_max_force = mass * 9.8 * 1.6
		w.damping_compression = 2.4 + 0.4 * up_susp
		w.damping_relaxation = 3.2 + 0.4 * up_susp
		w.wheel_roll_influence = 0.015
		w.wheel_friction_slip = base_grip
		var front: bool = spec[2] > 0
		w.use_as_steering = front
		match String(profile.drive):
			"fwd": w.use_as_traction = front
			"rwd": w.use_as_traction = not front
			_: w.use_as_traction = true
		add_child(w)
		wheels.append(w)
		if not front:
			rear_wheels.append(w)
	model.position.y = -height_off * 0.5
	_extract_scan_wheels(model)
	cockpit_point = profile.get("eye", Vector3(sz.x * 0.2, sz.y * 0.82, -sz.z * 0.06))
	_prepare_scan_details(model)

# AI
var ai_path: PackedVector3Array = PackedVector3Array()
var ai_index := 0
var ai_target_kmh := 38.0
var ai_ray: RayCast3D

func setup(car_id: String, cfg: Dictionary, player: bool) -> void:
	id = car_id
	is_player = player
	profile = Save.CARS[car_id]
	var up_eng := int(cfg.get("engine", 0))
	var up_brk := int(cfg.get("brakes", 0))
	var up_tire := int(cfg.get("tires", 0))
	var up_susp := int(cfg.get("susp", 0))
	mass = profile.mass
	max_torque = profile.torque * (1.0 + 0.12 * up_eng)
	max_rpm = profile.rpm
	# v24: brake impulse per wheel per physics tick for the car's real
	# deceleration (g): 4 wheels x brake x ticks/s = mass x g x 9.8
	var ticks := float(Engine.physics_ticks_per_second)
	brake_force = mass * float(profile.get("brake_g", 1.0)) * 9.8 / (4.0 * ticks) * 1.15 * (1.0 + 0.08 * up_brk)
	base_grip = profile.grip * (1.0 + 0.07 * up_tire)
	max_steer = float(profile.steer) * 1.22   # v31: ~39-41 deg road-wheel lock
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, float(profile.get("com_y", 0.30)), 0.05)
	# v23: realistic power (kW) and top speed caps
	power_w = float(profile.get("kw", max_torque * max_rpm / 9549.0 * 0.55)) * 1000.0
	vmax_kmh = float(profile.get("vmax", 250.0))
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 4
	# v24: REPLACE so the project default (0.1 /s) does not add a hidden
	# drag of 10% of speed per second -- small cars could not pass 65 km/h
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp = 0.6
	can_sleep = false
	collision_layer = 2
	collision_mask = 1 | 2

	if not is_player:
		# traffic: no contact reports / CCD — big physics saving per car
		continuous_cd = false
		contact_monitor = false
		max_contacts_reported = 0
	var height_off := clampf(float(cfg.get("height", 0.0)), -0.02, 0.08)
	if profile.has("scan") and lite_scene(car_id) != null:
		_setup_lite(cfg, up_susp, height_off)
	elif profile.has("scan"):
		_setup_scan(cfg, up_susp, height_off)
	elif profile.has("real"):
		_setup_real(cfg, up_susp, height_off)
	elif profile.has("bike"):
		_setup_bike(up_susp)
	else:
		var scene: PackedScene = load(profile.model)
		var model: Node3D = scene.instantiate()
		model.name = "Model"
		model.scale = Vector3.ONE * MODEL_SCALE
		add_child(model)

		var paint: Color = Save.PAINTS[int(cfg.get("paint", 0)) % Save.PAINTS.size()]
		body_color = paint
		var wheel_nodes: Array[Node3D] = []
		for c in model.get_children():
			if c is Node3D and String(c.name).begins_with("wheel"):
				wheel_nodes.append(c)
		paint_mats = paint_model(model, String(profile.model), paint)
		body_aabb = _calc_aabb(model, wheel_nodes)

		var wheel_scene: PackedScene = null
		var ws := String(cfg.get("wheels", "default"))
		if ws != "default":
			wheel_scene = load("res://assets/cars/wheel-%s.glb" % ws)
		for wn in wheel_nodes:
			var n := String(wn.name)
			if n == "wheel-back":  # spare tyre on SUVs — keep as decoration
				continue
			var w := VehicleWheel3D.new()
			w.name = n
			var p: Vector3 = wn.position * MODEL_SCALE
			wheel_radius_m = 0.3 * MODEL_SCALE * 0.98
			w.position = Vector3(p.x, p.y + 0.12 - height_off, p.z)
			w.wheel_radius = wheel_radius_m
			w.wheel_rest_length = 0.16 - 0.03 * up_susp
			w.suspension_travel = 0.22
			w.suspension_stiffness = (38.0 + 10.0 * up_susp) * (mass / 1300.0) * 0.7 + 14.0
			w.suspension_max_force = mass * 9.8 * 1.6
			w.damping_compression = 2.2 + 0.4 * up_susp
			w.damping_relaxation = 3.0 + 0.4 * up_susp
			w.wheel_roll_influence = 0.08
			w.wheel_friction_slip = base_grip
			var front := p.z > 0.0
			w.use_as_steering = front
			match String(profile.drive):
				"fwd": w.use_as_traction = front
				"rwd": w.use_as_traction = not front
				_: w.use_as_traction = true
			add_child(w)
			var visual: Node3D
			if wheel_scene:
				visual = wheel_scene.instantiate()
				model.remove_child(wn)
				wn.queue_free()
				if p.x < 0.0:
					visual.rotation.y = PI
			else:
				visual = wn
				model.remove_child(wn)
				visual.transform = Transform3D(wn.transform.basis, Vector3.ZERO)
			visual.owner = null
			visual.scale = Vector3.ONE * MODEL_SCALE
			visual.position = Vector3.ZERO
			w.add_child(visual)
			wheels.append(w)
			if not front:
				rear_wheels.append(w)
		model.position.y = -height_off * 0.5

	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	var bottom := 0.38
	var sz := body_aabb.size
	box.size = Vector3(sz.x * 0.96, max(sz.y - bottom, 0.5), sz.z * 0.98)
	shape.shape = box
	shape.position = Vector3(body_aabb.get_center().x, bottom + box.size.y * 0.5, body_aabb.get_center().z)
	add_child(shape)

	if not profile.has("real") and not profile.has("scan"):
		cockpit_point = Vector3(0.32, body_aabb.end.y * 0.78, body_aabb.get_center().z + sz.z * 0.05)
	hood_point = Vector3(0, body_aabb.end.y * 0.82, body_aabb.get_center().z + sz.z * 0.28)
	# v25: the car's own meshes live on CAR_LAYER, so its brake / indicator
	# glow lights the road around it without painting its own bumper
	var mdl := get_node_or_null("Model")
	if mdl:
		for mi in mdl.find_children("*", "MeshInstance3D", true, false):
			if (mi as MeshInstance3D).layers == 1:
				(mi as MeshInstance3D).layers = CAR_LAYER
	_build_lights(sz)
	_build_fx(sz, cfg)
	_build_plates(sz)
	_apply_cosmetics(cfg)
	if is_bike:
		cockpit_point = Vector3(0, bike_seat_y + 0.85, bike_seat_z)
		hood_point = Vector3(0, bike_seat_y + 0.95, bike_seat_z + 0.35)
	if is_player and not profile.has("real") and not profile.has("scan") and not is_bike:
		_build_interior(sz)
	body_entered.connect(_on_body_entered)
	if not is_player:
		ai_ray = RayCast3D.new()
		ai_ray.position = Vector3(0, 0.8, body_aabb.end.z + 0.3)
		ai_ray.target_position = Vector3(0, 0, 14)
		ai_ray.collision_mask = 2
		add_child(ai_ray)

## Replaces atlas materials with the body-only paint shader. Shared by
## static parked cars in the city.
static func paint_model(model: Node, key_path: String, paint: Color) -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	var key := _detect_body_colour(model, key_path)
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		if _is_wheel_node(mi, model):
			continue
		var m: MeshInstance3D = mi
		for s in m.mesh.get_surface_count():
			var src := m.mesh.surface_get_material(s)
			if src is StandardMaterial3D and src.albedo_texture:
				var sm := ShaderMaterial.new()
				sm.shader = PAINT_SHADER
				sm.set_shader_parameter("tex", src.albedo_texture)
				sm.set_shader_parameter("key_col", Vector3(key.r, key.g, key.b))
				sm.set_shader_parameter("paint", paint)
				m.set_surface_override_material(s, sm)
				out.append(sm)
	return out

static func _is_wheel_node(n: Node, root: Node) -> bool:
	var cur := n
	while cur and cur != root:
		if String(cur.name).begins_with("wheel"):
			return true
		cur = cur.get_parent()
	return false

## Most-used atlas colour across body vertices = factory body colour.
static func _detect_body_colour(model: Node, key_path: String) -> Color:
	if _key_cache.has(key_path):
		return _key_cache[key_path]
	var counts := {}
	var cols := {}
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		if _is_wheel_node(mi, model):
			continue
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		for s in mesh.get_surface_count():
			var mat := mesh.surface_get_material(s)
			if not (mat is StandardMaterial3D) or mat.albedo_texture == null:
				continue
			var img: Image = mat.albedo_texture.get_image()
			if img == null:
				continue
			if img.is_compressed():
				img.decompress()
			var arr := mesh.surface_get_arrays(s)
			var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
			var w := img.get_width()
			var h := img.get_height()
			for uv in uvs:
				var c := img.get_pixel(clampi(int(fposmod(uv.x, 1.0) * w), 0, w - 1), clampi(int(fposmod(uv.y, 1.0) * h), 0, h - 1))
				var k := c.to_html(false)
				counts[k] = int(counts.get(k, 0)) + 1
				cols[k] = c
	var best := ""
	var bn := -1
	for k in counts.keys():
		var c: Color = cols[k]
		var score := int(counts[k]) * (1.0 if c.v > 0.2 else 0.3)
		if score > bn:
			bn = score
			best = k
	var out := Color(1, 1, 1)
	if best != "":
		out = (cols[best] as Color).srgb_to_linear()
	_key_cache[key_path] = out
	return out

func _calc_aabb(model: Node3D, wheel_nodes: Array) -> AABB:
	var out := AABB()
	var first := true
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var skip := false
		for wn in wheel_nodes:
			if wn == mi or wn.is_ancestor_of(mi):
				skip = true
		if skip:
			continue
		var m: MeshInstance3D = mi
		var xf := model.transform * _rel_xf(m, model)
		var a: AABB = xf * m.get_aabb()
		out = a if first else out.merge(a)
		first = false
	if first:
		out = AABB(Vector3(-0.9, 0, -2.2), Vector3(1.8, 1.5, 4.4))
	return out

func _rel_xf(n: Node3D, root: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = n
	while cur and cur != root:
		xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf

var head_aabb := AABB()
var tail_aabb := AABB()
var lamp_nodes := {}
var head_mats: Array[BaseMaterial3D] = []
var tail_mats: Array[BaseMaterial3D] = []
var ind_mats := [[], [], [], []]   # FL, FR, RL, RR

## Model lamp lenses become emissive materials we can switch (headlights,
## tail/brake lights, indicators). Missing indicators get a small amber lens.
func _lamp_mats(n: Node, col: Color, out: Array) -> void:
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = m
		if mi.mesh == null:
			continue
		mi.visibility_range_end = 0.0
		for s in mi.mesh.get_surface_count():
			var src := mi.get_active_material(s)
			var d: BaseMaterial3D = src.duplicate() if src is BaseMaterial3D else StandardMaterial3D.new()
			d.emission_enabled = true
			d.emission = col
			d.emission_energy_multiplier = 0.0
			# v25: textured lamps glow only where the texture is bright (the
			# lens pattern), not across the whole housing / garnish panel
			if d.albedo_texture:
				d.emission_texture = d.albedo_texture
				d.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
			mi.set_surface_override_material(s, d)
			out.append(d)

func _setup_lamps() -> void:
	if lamp_nodes.has("Head"): _lamp_mats(lamp_nodes["Head"], Color(1, 0.97, 0.9), head_mats)
	if lamp_nodes.has("Tail"): _lamp_mats(lamp_nodes["Tail"], Color(1, 0.04, 0.02), tail_mats)
	var sz := body_aabb.size
	var hb := head_aabb if head_aabb.size != Vector3.ZERO else AABB(Vector3(-sz.x * 0.4, sz.y * 0.45, body_aabb.end.z - 0.1), Vector3(sz.x * 0.8, 0.1, 0.1))
	var tb := tail_aabb if tail_aabb.size != Vector3.ZERO else AABB(Vector3(-sz.x * 0.4, sz.y * 0.55, body_aabb.position.z), Vector3(sz.x * 0.8, 0.1, 0.1))
	if tail_aabb.size == Vector3.ZERO:
		# no modelled tail lenses: two red lenses flush with the rear
		var tm := StandardMaterial3D.new()
		tm.albedo_color = Color(0.35, 0.02, 0.02)
		tm.emission_enabled = true
		tm.emission = Color(1, 0.04, 0.02)
		tm.emission_energy_multiplier = 0.0
		tail_mats.append(tm)
		for sx in [-1.0, 1.0]:
			var lens := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.16, 0.07, 0.02)
			lens.mesh = bm
			lens.material_override = tm
			lens.position = Vector3(sx * (sz.x * 0.5 - 0.16), tb.position.y, _rear_surface(sx * (sz.x * 0.5 - 0.16), tb.position.y))
			add_child(lens)
	for k in 4:
		var front := k < 2
		var sx := 1.0 if k % 2 == 0 else -1.0
		if lamp_nodes.has("Ind%d" % k):
			_lamp_mats(lamp_nodes["Ind%d" % k], Color(1, 0.5, 0.02), ind_mats[k])
			var ib: AABB = lamp_boxes.get("ind%d" % k, AABB())
			if ib.size != Vector3.ZERO:
				ind_pos[k] = Vector3(ib.get_center().x, ib.get_center().y, ib.end.z + 0.02 if front else ib.position.z - 0.02)
				continue
		var im := StandardMaterial3D.new()
		im.albedo_color = Color(0.45, 0.25, 0.03)
		im.emission_enabled = true
		im.emission = Color(1, 0.5, 0.02)
		im.emission_energy_multiplier = 0.0
		ind_mats[k].append(im)
		var lens := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.07, 0.045, 0.02)
		lens.mesh = bm
		lens.material_override = im
		var b := hb if front else tb
		var x := sx * maxf(absf(b.position.x), absf(b.end.x)) * 0.94
		var y := b.get_center().y
		lens.position = Vector3(x, y, _front_surface(x, y) if front else _rear_surface(x, y))
		add_child(lens)
		ind_pos[k] = lens.position + Vector3(0, -_model_y(), 0.02 if front else -0.02)

## Z of the body surface at (x, y) seen from the front / rear (ray vs AABB of
## the merged body is too coarse, so probe the body mesh triangles).
func _surface_z(x: float, y: float, front: bool) -> float:
	var body := get_node_or_null("Model/Body") as MeshInstance3D
	var best := body_aabb.end.z if front else body_aabb.position.z
	if body == null or body.mesh == null:
		return best
	var found := false
	for si in body.mesh.get_surface_count():
		var V: PackedVector3Array = body.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
		for v in V:
			if absf(v.x - x) < 0.07 and absf(v.y - y) < 0.07:
				if not found or (front and v.z > best) or (not front and v.z < best):
					best = v.z
					found = true
	return best + (0.012 if front else -0.012)
func _front_surface(x: float, y: float) -> float: return _surface_z(x, y, true)
func _rear_surface(x: float, y: float) -> float: return _surface_z(x, y, false)

## v25: every light starts inside its own lens. Each headlight / tail light
## side has its lens box from the bake (head_l, head_r, tail_l, tail_r), so the
## beam, the red glow on the ground and the visible halo come out of the lamp.
var lamp_boxes := {}
var ind_pos: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var head_halos: Array[MeshInstance3D] = []
var tail_halos: Array[MeshInstance3D] = []
var ind_halos: Array[MeshInstance3D] = []
var head_beams: Array[MeshInstance3D] = []
var _halo_head_mat: StandardMaterial3D
var _halo_tail_mat: StandardMaterial3D
var _halo_ind_mats: Array[StandardMaterial3D] = []
static var _halo_tex: GradientTexture2D

static func _halo_texture() -> GradientTexture2D:
	if _halo_tex == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.12, 0.35, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.75), Color(1, 1, 1, 0.18), Color(1, 1, 1, 0)])
		_halo_tex = GradientTexture2D.new()
		_halo_tex.gradient = g
		_halo_tex.fill = GradientTexture2D.FILL_RADIAL
		_halo_tex.fill_from = Vector2(0.5, 0.5)
		_halo_tex.fill_to = Vector2(0.5, 0.0)
		_halo_tex.width = 64
		_halo_tex.height = 64
	return _halo_tex

static func _halo_material(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = _halo_texture()
	m.albedo_color = col
	m.disable_receive_shadows = true
	m.render_priority = 2
	return m

func _halo(pos: Vector3, size: float, mat: StandardMaterial3D) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	mi.visible = false
	add_child(mi)
	return mi

## Soft additive cone in front of a headlight (visible beam at dusk / night).
func _beam(pos: Vector3) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = 0.09
	cm.bottom_radius = 1.5
	cm.height = 7.0
	cm.radial_segments = 16
	cm.rings = 1
	cm.cap_top = false
	cm.cap_bottom = false
	var sh := ShaderMaterial.new()
	sh.shader = BEAM_SHADER
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = sh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# cylinder axis is Y (narrow end +Y): narrow end at the lens, wide end 7 m ahead, 4 deg down
	mi.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-86.0)), pos) * Transform3D(Basis(), Vector3(0, -3.5, 0))
	mi.visible = false
	add_child(mi)
	return mi

func _model_y() -> float:
	var m := get_node_or_null("Model") as Node3D
	return m.position.y if m else 0.0

## Lens point for one side (sx = +1 left, -1 right) of the head / tail lamps.
func _lamp_point(kind: String, sx: float, front: bool, fallback: Vector3) -> Vector3:
	var b: AABB = lamp_boxes.get(kind + ("_l" if sx > 0.0 else "_r"), AABB())
	if b.size.length() < 0.03:
		return fallback
	var c := b.get_center()
	# a little inside the outer face of the lens, at its brightest spot
	return Vector3(c.x, c.y, b.end.z - minf(0.04, b.size.z * 0.3) if front else b.position.z + minf(0.04, b.size.z * 0.3))

func _build_lights(sz: Vector3) -> void:
	if not is_player:
		return  # traffic uses no real lights (each light costs a render pass on mobile)
	if is_bike:
		_build_bike_lights()
		return
	_setup_lamps()
	var front_z := body_aabb.end.z - 0.1
	var back_z := body_aabb.position.z + 0.05
	var y := body_aabb.position.y + sz.y * 0.42
	if head_aabb.size != Vector3.ZERO:
		front_z = head_aabb.end.z - 0.03
		y = head_aabb.get_center().y
	var ty := tail_aabb.get_center().y if tail_aabb.size != Vector3.ZERO else body_aabb.position.y + sz.y * 0.55
	_halo_head_mat = _halo_material(Color(1.0, 0.95, 0.85, 0.0))
	_halo_tail_mat = _halo_material(Color(1.0, 0.06, 0.03, 0.0))
	var model_y := _model_y()
	for sx in [1.0, -1.0]:
		var hx: float = sx * (head_aabb.size.x * 0.36 if head_aabb.size.x > 0.5 else sz.x * 0.32)
		var hp := _lamp_point("head", sx, true, Vector3(hx, y, front_z)) + Vector3(0, model_y, 0)
		var hl := SpotLight3D.new()
		hl.position = hp
		hl.rotation_degrees = Vector3(-5, 180, 0)
		hl.spot_range = 55.0
		hl.spot_angle = 30.0
		hl.spot_attenuation = 0.8
		hl.spot_angle_attenuation = 1.6
		hl.light_energy = 0.0
		hl.light_color = Color(1, 0.96, 0.85)
		hl.light_specular = 0.6
		hl.shadow_enabled = false
		add_child(hl)
		head_lights.append(hl)
		head_halos.append(_halo(hp + Vector3(0, 0, 0.07), 0.62, _halo_head_mat))
		head_beams.append(_beam(hp + Vector3(0, 0, 0.05)))
		var tx: float = sx * sz.x * 0.36
		var tp := _lamp_point("tail", sx, false, Vector3(tx, ty, back_z)) + Vector3(0, model_y, 0)
		var bl := OmniLight3D.new()
		# v25: the red light spills onto the road behind, not onto the
		# bumper (close to the lens it painted the whole rear red)
		bl.position = tp + Vector3(0, -0.10, -0.35)
		bl.omni_range = 2.6
		bl.light_cull_mask = 1   # road / walls only, not this car's paint
		bl.omni_attenuation = 1.4
		bl.light_color = Color(1, 0.05, 0.02)
		bl.light_energy = 0.0
		add_child(bl)
		brake_lights.append(bl)
		tail_halos.append(_halo(tp + Vector3(0, 0, -0.06), 0.42, _halo_tail_mat))
	# indicators: FL, FR, RL, RR (amber), each at its own lens
	for k in 4:
		var front := k < 2
		var sx := 1.0 if k % 2 == 0 else -1.0
		var p: Vector3 = ind_pos[k]
		if p == Vector3.ZERO:
			p = Vector3(sx * sz.x * 0.46, y if front else ty, front_z + 0.05 if front else back_z - 0.05)
		p += Vector3(0, model_y, 0)
		var il := OmniLight3D.new()
		il.position = p + Vector3(0, -0.05, 0.35 if front else -0.35)
		il.omni_range = 2.0
		il.light_cull_mask = 1
		il.light_color = Color(1, 0.55, 0.05)
		il.light_energy = 0.0
		add_child(il)
		ind_lights.append(il)
		var im := _halo_material(Color(1.0, 0.5, 0.04, 0.0))
		_halo_ind_mats.append(im)
		ind_halos.append(_halo(p + Vector3(0, 0, 0.04 if front else -0.04), 0.34, im))
	reverse_light = OmniLight3D.new()
	reverse_light.position = Vector3(0, ty + model_y, back_z - 0.25)
	reverse_light.omni_range = 3.5
	reverse_light.light_energy = 0.0
	add_child(reverse_light)

## Called whenever the light state changes (see _physics_process).
func _apply_lamp_fx(braking: bool) -> void:
	var inside := _cabin == 1
	_halo_head_mat.albedo_color.a = 0.85 if lights_on else 0.0
	for h in head_halos:
		h.visible = lights_on and not inside
	for b in head_beams:
		b.visible = lights_on and not inside
	var ta := 1.0 if braking else (0.45 if lights_on else 0.0)
	_halo_tail_mat.albedo_color.a = ta
	for h in tail_halos:
		h.visible = ta > 0.0
		(h.mesh as QuadMesh).size = Vector2.ONE * (0.5 if braking else 0.38)
	for k in ind_halos.size():
		var left := k % 2 == 0
		var lit := (indicator == 2 or (indicator == -1 and left) or (indicator == 1 and not left)) and blink_on
		_halo_ind_mats[k].albedo_color.a = 0.95 if lit else 0.0
		ind_halos[k].visible = lit

# --- v25 real mirrors ----------------------------------------------------
## Each mirror glass from the bake gets its own camera. The camera sits at
## the eye position reflected through the mirror plane and uses an off-axis
## (frustum) projection whose near plane IS the glass, so the picture is the
## exact reflection seen from wherever the player's camera is (driver's eye in
## the cockpit). Door mirrors are slightly convex (wider view) like real ones.
const MIRROR_LAYER := 1 << 19
const LIVE_GLASS := false
const CAR_LAYER := 1 << 1
## roll cage: drawn for the driver, skipped by the mirror cameras so the
## rear-view mirror is not just a close-up of the cage bar behind it
const CAGE_LAYER := 1 << 18
const MIRROR_SHADER := preload("res://shaders/car_mirror.gdshader")
const BEAM_SHADER := preload("res://shaders/headlight_beam.gdshader")
var mirrors: Array = []
var mirror_nodes: Array = []
var _mir_t := 0.0

## Like a real driver, set each mirror before driving: the glass plane is
## turned so that, from the driver's eye, the door mirrors look straight back
## along the car's flanks and the rear-view mirror through the rear window.
## The glass UVs are re-projected onto that plane.
func _adjust_mirror(mn: MeshInstance3D, k: int) -> Dictionary:
	var c: Vector3 = mn.get_meta("c")
	var eye := cockpit_point - Vector3(0, _model_y(), 0)   # model space
	var to_eye := (eye - c).normalized()
	var to_target: Vector3
	if k < 2:
		to_target = Vector3(signf(c.x) * 0.10, -0.03, -1.0).normalized()
	else:
		to_target = (_rear_window_centre(eye) - c).normalized()
	var n := (to_eye + to_target).normalized()
	if OS.has_environment("MIRDBG"):
		print("MIRADJ ", k, " c=", c, " eye=", eye, " tgt=", to_target, " n=", n)
	var v := (Vector3.UP - n * n.y).normalized()
	var u := n.cross(v)
	var am: ArrayMesh = mn.mesh
	var arr := am.surface_get_arrays(0)
	var V: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var u0 := INF; var u1 := -INF; var v0 := INF; var v1 := -INF
	for p in V:
		var d := p - c
		u0 = minf(u0, d.dot(u)); u1 = maxf(u1, d.dot(u))
		v0 = minf(v0, d.dot(v)); v1 = maxf(v1, d.dot(v))
	var w := maxf(u1 - u0, 0.01); var h := maxf(v1 - v0, 0.01)
	var uv := PackedVector2Array()
	for p in V:
		var d := p - c
		uv.append(Vector2((d.dot(u) - u0) / w, 1.0 - (d.dot(v) - v0) / h))
	arr[Mesh.ARRAY_TEX_UV] = uv
	var nm := ArrayMesh.new()
	nm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mn.mesh = nm
	return {"c": c + u * (u0 + u1) * 0.5 + v * (v0 + v1) * 0.5, "n": n, "u": u, "v": v, "size": Vector2(w, h)}

## Middle of the rear window (glass behind the driver), so the rear-view
## mirror is aimed through it; falls back to a point level with the eye.
func _rear_window_centre(eye: Vector3) -> Vector3:
	var body := get_node_or_null("Model/Body") as MeshInstance3D
	var acc := Vector3.ZERO
	var n := 0
	if body and body.mesh:
		for si in body.mesh.get_surface_count():
			var m := body.get_active_material(si)
			if not (m in _glass_mats):
				continue
			for v in (body.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				if v.z < eye.z - 0.45 and absf(v.x) < 0.45 and v.y > eye.y - 0.45:
					acc += v
					n += 1
	if n > 20:
		return acc / float(n)
	return Vector3(0.0, eye.y, body_aabb.position.z)

func _make_mirror(mn: MeshInstance3D, k: int) -> void:
	var plane := _adjust_mirror(mn, k)
	var size: Vector2 = plane.size
	var vp := SubViewport.new()
	vp.name = "MirrorView%d" % k
	var h := 150 if k < 2 else 120
	vp.size = Vector2i(clampi(int(round(h * size.x / size.y)), 64, 640), h)
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.positional_shadow_atlas_size = 0
	vp.handle_input_locally = false
	vp.gui_disable_input = true
	add_child(vp)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_FRUSTUM
	cam.cull_mask = 0xFFFFF & ~MIRROR_LAYER & ~CAGE_LAYER
	cam.far = 260.0
	vp.add_child(cam)
	cam.current = true
	mn.layers = MIRROR_LAYER
	mn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sm := ShaderMaterial.new()
	sm.shader = MIRROR_SHADER
	sm.set_shader_parameter("view", vp.get_texture())
	sm.set_shader_parameter("live", 0.0)
	mn.material_override = sm
	mirrors.append({"mesh": mn, "vp": vp, "cam": cam, "mat": sm, "side": k < 2, "live": false,
		"c": plane.c, "n": plane.n, "u": plane.u, "v": plane.v, "size": size,
		"aspect": float(vp.size.x) / float(vp.size.y)})

func _process(dt: float) -> void:
	if mirrors.is_empty():
		return
	var vcam := get_viewport().get_camera_3d()
	if vcam == null:
		return
	var eye := vcam.global_position
	var inside := _cabin == 1
	_mir_t += dt
	var tick := _mir_t > 0.12
	if tick:
		_mir_t = 0.0
	for m in mirrors:
		var mn: MeshInstance3D = m.mesh
		var xf := mn.global_transform
		var C: Vector3 = xf * (m.c as Vector3)
		var N: Vector3 = (xf.basis * (m.n as Vector3)).normalized()
		var V: Vector3 = (xf.basis * (m.v as Vector3)).normalized()
		var U := N.cross(V)
		var d := (eye - C).dot(N)
		var vp: SubViewport = m.vp
		var near_enough := eye.distance_to(C) < (60.0 if inside else 14.0)
		var active: bool = d > 0.03 and near_enough and (inside or m.side)
		if not active:
			vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
			continue
		if not inside and not tick:
			continue   # outside: refresh door mirrors ~8x a second
		var ep := eye - 2.0 * d * N
		var cam: Camera3D = m.cam
		cam.global_transform = Transform3D(Basis(U, V, -N), ep)
		var conv := 1.3 if m.side else 1.0
		var sz: Vector2 = m.size
		var hgt := sz.y * conv
		# keep the glass's width / height ratio exact in the picture
		if absf(m.aspect - sz.x / sz.y) > 0.01:
			hgt = sz.x / float(m.aspect) * conv
		# near plane a few cm past the glass: the glass is re-aimed, so its own
		# housing pokes through the ideal plane and would block the view
		var clip := 0.06 if m.side else 0.16   # rear-view housings are deeper
		var grow := (d + clip) / d
		cam.set_frustum(hgt * grow, Vector2((C - ep).dot(U), (C - ep).dot(V)) * grow, d + clip, 260.0)
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if inside else SubViewport.UPDATE_ONCE
		if not m.live:
			m.live = true
			(m.mat as ShaderMaterial).set_shader_parameter("live", 1.0)

func _build_fx(sz: Vector3, cfg: Dictionary) -> void:
	var neon := int(cfg.get("neon", -1))
	if neon >= 0:
		neon_light = OmniLight3D.new()
		neon_light.light_color = Save.NEON[neon % Save.NEON.size()]
		neon_light.light_energy = 2.5
		neon_light.omni_range = 3.6
		neon_light.position = Vector3(0, 0.25, body_aabb.get_center().z)
		add_child(neon_light)
	if not is_player:
		return
	# v57: the exhaust uses a soft radial-gradient quad (no sphere facets)
	exhaust_smoke = null
	var sm := QuadMesh.new()
	sm.size = Vector2(0.7, 0.7)
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.85, 0.85, 0.85, 0.22)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	smat.albedo_texture = _puff_texture()
	sm.material = smat
	for k in 2:
		var p := CPUParticles3D.new()
		p.mesh = sm
		p.amount = 24
		p.lifetime = 1.2
		p.emitting = false
		p.local_coords = false
		p.direction = Vector3(0, 1, 0)
		p.spread = 50
		p.initial_velocity_min = 0.6
		p.initial_velocity_max = 1.8
		p.gravity = Vector3(0, 0.4, 0)
		p.scale_amount_min = 0.5
		p.scale_amount_max = 1.6
		smoke.append(p)
		add_child(p)
	engine_smoke = CPUParticles3D.new()
	var em := sm.duplicate()
	var emat: StandardMaterial3D = smat.duplicate()
	emat.albedo_color = Color(0.15, 0.15, 0.15, 0.35)
	em.material = emat
	engine_smoke.mesh = em
	engine_smoke.amount = 20
	engine_smoke.lifetime = 1.6
	engine_smoke.local_coords = false
	engine_smoke.direction = Vector3(0, 1, 0)
	engine_smoke.spread = 20
	engine_smoke.initial_velocity_min = 1.0
	engine_smoke.initial_velocity_max = 2.0
	engine_smoke.gravity = Vector3(0, 0.6, 0)
	engine_smoke.emitting = false
	engine_smoke.position = Vector3(0, body_aabb.end.y * 0.7, body_aabb.end.z - sz.z * 0.2)
	add_child(engine_smoke)
	# v57: tailpipe smoke. Petrol cars breathe a faint grey haze under
	# throttle; the microbus is a Cairo diesel -- it PUFFS black on pull-away
	var diesel := car_id_is_hiace()
	exhaust_smoke = CPUParticles3D.new()
	var xm := QuadMesh.new()
	xm.size = Vector2(0.8, 0.8)
	var xmat: StandardMaterial3D = smat.duplicate()
	xmat.albedo_texture = _puff_texture()
	xmat.albedo_color = Color(0.12, 0.11, 0.1, 0.26) if diesel else Color(0.62, 0.62, 0.64, 0.09)
	xm.material = xmat
	exhaust_smoke.mesh = xm
	exhaust_smoke.amount = 26 if diesel else 16
	exhaust_smoke.lifetime = 0.8 if diesel else 0.6
	exhaust_smoke.local_coords = false
	exhaust_smoke.direction = Vector3(0, 0.45, -1.0)   # out the back, drifting up
	exhaust_smoke.spread = 12
	exhaust_smoke.initial_velocity_min = 1.1
	exhaust_smoke.initial_velocity_max = 2.0 if diesel else 1.5
	exhaust_smoke.gravity = Vector3(0, 0.9, 0)
	exhaust_smoke.scale_amount_min = 0.12
	exhaust_smoke.scale_amount_max = 0.55 if diesel else 0.4
	# the pipe sits low at one rear corner of the bumper
	var xs := -1.0 if cockpit_point.x >= 0.0 else 1.0
	exhaust_smoke.position = Vector3(xs * sz.x * 0.30, 0.24, body_aabb.position.z + 0.03)
	exhaust_smoke.emitting = false
	add_child(exhaust_smoke)

## Dashboard, steering wheel and digital gauge seen from the cockpit camera.
func _build_interior(sz: Vector3) -> void:
	interior = Node3D.new()
	interior.name = "Interior"
	interior.visible = false
	add_child(interior)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.07, 0.07, 0.08)
	dark.roughness = 0.75
	var trim := StandardMaterial3D.new()
	trim.albedo_color = Color(0.25, 0.25, 0.27)
	trim.metallic = 0.6
	trim.roughness = 0.35
	var cp := cockpit_point
	var dash := MeshInstance3D.new()
	var db := BoxMesh.new()
	db.size = Vector3(sz.x * 0.86, 0.28, 0.55)
	dash.mesh = db
	dash.material_override = dark
	dash.position = Vector3(0, cp.y - 0.42, cp.z + 0.85)
	interior.add_child(dash)
	var hood := MeshInstance3D.new()
	var hb := BoxMesh.new()
	hb.size = Vector3(0.5, 0.12, 0.25)
	hood.mesh = hb
	hood.material_override = dark
	hood.position = Vector3(cp.x, cp.y - 0.24, cp.z + 0.68)
	interior.add_child(hood)
	var strip := MeshInstance3D.new()
	var sb := BoxMesh.new()
	sb.size = Vector3(sz.x * 0.84, 0.02, 0.02)
	strip.mesh = sb
	strip.material_override = trim
	strip.position = Vector3(0, cp.y - 0.27, cp.z + 0.6)
	interior.add_child(strip)
	# steering wheel
	var col := Node3D.new()
	col.position = Vector3(cp.x, cp.y - 0.34, cp.z + 0.48)
	col.rotation_degrees.x = 62.0
	interior.add_child(col)
	steer_wheel_mesh = Node3D.new()
	col.add_child(steer_wheel_mesh)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.15
	tm.outer_radius = 0.185
	tm.rings = 24
	ring.mesh = tm
	ring.material_override = dark
	steer_wheel_mesh.add_child(ring)
	for a in [0.0, PI * 0.5 + PI * 0.5, PI * 1.5]:
		var sp := MeshInstance3D.new()
		var spb := BoxMesh.new()
		spb.size = Vector3(0.16, 0.02, 0.03)
		sp.mesh = spb
		sp.material_override = trim
		sp.position = Vector3(cos(a) * 0.08, 0, sin(a) * 0.08)
		sp.rotation.y = -a
		steer_wheel_mesh.add_child(sp)
	var hub := MeshInstance3D.new()
	var hc := CylinderMesh.new()
	hc.top_radius = 0.05
	hc.bottom_radius = 0.06
	hc.height = 0.04
	hub.mesh = hc
	hub.material_override = trim
	steer_wheel_mesh.add_child(hub)
	var top_mark := MeshInstance3D.new()
	var tmb := BoxMesh.new()
	tmb.size = Vector3(0.025, 0.03, 0.04)
	top_mark.mesh = tmb
	var tmm := StandardMaterial3D.new()
	tmm.albedo_color = Color(1, 0.6, 0.1)
	top_mark.material_override = tmm
	top_mark.position = Vector3(0, 0.01, 0.168)
	steer_wheel_mesh.add_child(top_mark)
	# digital gauge
	dash_label = Label3D.new()
	dash_label.font_size = 48
	dash_label.pixel_size = 0.0014
	dash_label.modulate = Color(0.55, 0.9, 1.0)
	dash_label.outline_size = 0
	dash_label.rotation_degrees = Vector3(-18, 180, 0)
	dash_label.position = Vector3(cp.x, cp.y - 0.22, cp.z + 0.72)
	interior.add_child(dash_label)

func set_paint(c: Color) -> void:
	if c.a <= 0.0:
		for m in std_paint:
			if m.has_meta("factory"):
				m.albedo_color = m.get_meta("factory")
				body_color = m.albedo_color
				break
		var px := get_node_or_null("Model/Proxy") as MeshInstance3D
		if px and _proxy_src.has(id):
			px.mesh = _proxy_src[id]
		return
	body_color = c
	for m in std_paint:
		m.albedo_color = c
	for m in paint_mats:
		m.set_shader_parameter("paint", c)
	_tint_proxy(c)

## v50: the far stand-in (Proxy) has the factory paint baked into its vertex
## colours, so a yellow taxi turned green when it swapped to the real body.
## Recolour the vertices that carry the factory paint to the chosen paint.
## One mesh per model+colour is built once and shared (no per-car CPU cost).
static var _proxy_src := {}     # car id -> original proxy ArrayMesh
static var _proxy_cache := {}   # "id|rrggbb" -> tinted ArrayMesh
func _tint_proxy(c: Color) -> void:
	var px := get_node_or_null("Model/Proxy") as MeshInstance3D
	if px == null or px.mesh == null or not (px.mesh is ArrayMesh):
		return
	if not _proxy_src.has(id):
		_proxy_src[id] = px.mesh
	var src: ArrayMesh = _proxy_src[id]
	var factory: Array = []
	for m in std_paint:
		if m.has_meta("factory"):
			factory.append(m.get_meta("factory"))
	if factory.is_empty():
		return
	var key := "%s|%s" % [id, c.to_html(false)]
	if _proxy_cache.has(key):
		px.mesh = _proxy_cache[key]
		return
	var out := ArrayMesh.new()
	for si in src.get_surface_count():
		var arr := src.surface_get_arrays(si)
		var cols = arr[Mesh.ARRAY_COLOR]
		if cols is PackedColorArray and not (cols as PackedColorArray).is_empty():
			var pc: PackedColorArray = cols
			for k in pc.size():
				var v: Color = pc[k]
				for f in factory:
					var fc: Color = f
					if absf(v.r - fc.r) + absf(v.g - fc.g) + absf(v.b - fc.b) < 0.3:
						# keep the baked light/dark ratio of the texture
						var fl := maxf(fc.get_luminance(), 0.02)
						var kf := clampf(v.get_luminance() / fl, 0.5, 1.5)
						pc[k] = Color(clampf(c.r * kf, 0.0, 1.0), clampf(c.g * kf, 0.0, 1.0), clampf(c.b * kf, 0.0, 1.0), v.a)
						break
			arr[Mesh.ARRAY_COLOR] = pc
		out.add_surface_from_arrays(src.surface_get_primitive_type(si), arr)
		out.surface_set_material(si, src.surface_get_material(si))
	_proxy_cache[key] = out
	px.mesh = out

func set_neon(idx: int) -> void:
	if neon_light:
		neon_light.queue_free()
		neon_light = null
	if idx >= 0:
		_build_fx(body_aabb.size, {"neon": idx})

var _age := 0.0
var _light_key := -1

func _on_body_entered(_b: Node) -> void:
	var dv := (_last_vel - linear_velocity).length()
	if dv > 1.2 and _age > 1.5:
		damage = min(100.0, damage + dv * 1.5)
		crashed.emit(dv)
		for m in paint_mats:
			m.set_shader_parameter("damage", damage / 100.0)

func _physics_process(dt: float) -> void:
	_age += dt
	_animate_scan_wheels(dt)
	if not is_player:
		_ai_drive(dt)
	var fwd := global_transform.basis.z
	forward_speed = linear_velocity.dot(fwd)
	speed_kmh = absf(forward_speed) * 3.6

	# --- gearbox ---------------------------------------------------------
	var eff_throttle := throttle
	var eff_brake := brake_in
	_shift_cool = maxf(0.0, _shift_cool - dt)
	if auto_gear:
		if selector == "R":
			gear = -1
		elif selector == "N" or selector == "P":
			gear = 0
			eff_throttle = 0.0
			if selector == "P": eff_brake = 1.0
		else:
			gear = maxi(gear, 1)
			if _shift_cool <= 0.0:
				if rpm > max_rpm * 0.88 and gear < RATIOS.size():
					gear += 1
					_shift_cool = 0.35
				elif rpm < max_rpm * 0.32 and gear > 1:
					gear -= 1
					_shift_cool = 0.35
	var ratio := 0.0
	if gear > 0:
		ratio = RATIOS[gear - 1]
	elif gear < 0:
		ratio = REVERSE_RATIO

	# --- engine ----------------------------------------------------------
	var wheel_rpm := absf(forward_speed) / wheel_radius_m / TAU * 60.0
	var target_rpm := idle_rpm + eff_throttle * (max_rpm * 0.55)
	if ratio > 0.0:
		var driven := wheel_rpm * ratio * FINAL_DRIVE
		target_rpm = maxf(driven, idle_rpm + eff_throttle * 1400.0 * clampf(1.0 - speed_kmh / 15.0, 0.0, 1.0))
	if _shift_cool > 0.3:
		target_rpm *= 0.75
	rpm = lerpf(rpm, clampf(target_rpm, idle_rpm, max_rpm * 1.02), 1.0 - exp(-10.0 * dt))
	if not engine_on or fuel <= 0.0:
		rpm = lerpf(rpm, 0.0, 1.0 - exp(-3.0 * dt))
		eff_throttle = 0.0

	var n := clampf(rpm / max_rpm, 0.0, 1.0)
	var torque := max_torque * (0.55 + 0.45 * sin(n * PI * 0.95)) * eff_throttle
	torque *= 1.0 - clampf((damage - 50.0) / 100.0, 0.0, 0.45)   # damaged engine loses power
	if rpm >= max_rpm or _shift_cool > 0.3:
		torque = 0.0
	var drive_force := torque * ratio * FINAL_DRIVE / wheel_radius_m * 0.88
	# v23: progressive pedal, power-limited at speed, tyre-limited off the line
	drive_force *= lerpf(1.0, eff_throttle, 0.35) if eff_throttle > 0.0 else 0.0
	drive_force *= 0.8   # v36: calmer, more realistic acceleration
	drive_force = minf(drive_force, power_w * 0.9 / maxf(absf(forward_speed), 4.0))
	var axle_share: float = {"awd": 1.0, "rwd": 0.8, "fwd": 0.62}.get(String(profile.get("drive", "rwd")), 0.8)
	drive_force = minf(drive_force, mass * 9.8 * axle_share * 0.95)
	if speed_kmh > vmax_kmh or (gear < 0 and speed_kmh > 30.0):
		drive_force = 0.0

	# --- traction control: cut power when driven wheels spin --------------
	var traction_count := 0
	var min_skid := 1.0
	for w in wheels:
		if w.use_as_traction:
			traction_count += 1
			if w.is_in_contact():
				min_skid = minf(min_skid, w.get_skidinfo())
	traction_count = max(traction_count, 1)
	tcs_active = tcs_on and min_skid < 0.55 and eff_throttle > 0.3 and not handbrake
	if tcs_active:
		drive_force *= lerpf(0.35, 1.0, min_skid)
	var dir := -1.0 if gear < 0 else 1.0
	engine_force = dir * drive_force / float(traction_count) if gear != 0 else 0.0

	# --- brakes (ABS pulses when wheels would lock at speed) --------------
	var b := eff_brake * brake_force
	abs_active = false
	if speed_kmh > 8.0 and eff_brake > 0.6:
		b *= 0.96 + 0.04 * sin(Time.get_ticks_msec() * 0.06)
		abs_active = true
	if (gear > 0 and forward_speed < -0.5) or (gear < 0 and forward_speed > 0.5):
		b = maxf(b, eff_throttle * brake_force)
	if selector == "P":
		b = brake_force * 2.0
	if selector != "P" and eff_throttle < 0.02 and eff_brake < 0.02 and speed_kmh < 1.5:
		b = 4.0  # creep hold
	brake = b
	# v36: tyres bite harder so the car turns instead of sliding sideways
	var grip_now := base_grip * grip_mult * 1.35
	for w in wheels:
		w.wheel_friction_slip = grip_now
		w.brake = b
	if handbrake:
		for w in rear_wheels:
			w.brake = brake_force * 1.6
			w.wheel_friction_slip = grip_now * 0.42

	# --- steering --------------------------------------------------------
	# speed-sensitive lock + rate, faster self-centring, like a real rack
	var speed_factor := clampf(speed_kmh / 130.0, 0.0, 1.0)
	# v31: sharper rack -- full lock at parking speed, only mild reduction at speed
	var lim := lerpf(max_steer, max_steer * 0.24, pow(speed_factor, 0.8))
	if is_bike:
		# v57: a bike's bar moves centimetres, not lock-to-lock -- far less
		# road-wheel angle, and the whole thing comes in gentler, so the
		# bike carves instead of darting.
		lim *= lerpf(0.45, 0.65, speed_factor) * lerpf(1.0, 0.25, wheelie_frac())
	var centring := absf(steer_in) < 0.01 or signf(-steer_in) != signf(steering)
	var rate := lerpf(4.2, 1.8, speed_factor) * (1.5 if centring else 1.0) * steer_sens
	if is_bike:
		rate *= 0.5
	steering = move_toward(steering, -steer_in * lim, rate * dt)
	# yaw stability: damp oversteer wobble at speed unless drifting on purpose
	if is_bike:
		_bike_anim(dt)
	if not handbrake and speed_kmh > 25.0:
		var yaw_rate := angular_velocity.dot(global_transform.basis.y)
		# v57: bikes get much stronger yaw damping -- a light frame on two
		# patches otherwise spins like a top.
		var yaw_damp := 1.8 if is_bike else 0.35
		apply_torque(-global_transform.basis.y * yaw_rate * mass * yaw_damp * speed_factor)
	_stabilise()
	# v36: lateral tyre force -- kill sideways skating (realistic cornering).
	# Grounded, not drifting on the handbrake: the car follows its wheels.
	if not handbrake:
		var grounded := 0
		for w in wheels:
			if w.is_in_contact(): grounded += 1
		if grounded >= 3:
			var side := global_transform.basis.x
			var vl := linear_velocity.dot(side)
			var lat := clampf(-vl * mass * 6.0, -mass * 9.8 * 0.95, mass * 9.8 * 0.95)
			apply_central_force(side * lat)

	# --- aero ------------------------------------------------------------
	var v := linear_velocity
	var spd := v.length()
	if spd > 0.1:
		apply_central_force(-v * spd * 0.5 - v.normalized() * mass * 0.014 * 9.8)
	apply_central_force(-global_transform.basis.y * spd * spd * 0.9)

	# --- fuel / lights ---------------------------------------------------
	if is_player and engine_on:
		fuel = maxf(0.0, fuel - (0.002 + eff_throttle * n * 0.05) * dt)
	var braking := eff_brake > 0.05 or handbrake
	_blink_t += dt
	if _blink_t > 0.38:
		_blink_t = 0.0
		blink_on = not blink_on
	# v57: Cairo bump feel -- the suspension alone swallows a 13cm bump, so a
	# wheel touching a bump-tagged body kicks the chassis: sharp jolt, worse
	# with speed, scrape damage when taken recklessly fast
	for k in 2:
		_bump_cool[k] = maxf(0.0, _bump_cool[k] - dt)
	for w in wheels:
		var k := 0 if w.use_as_steering else 1
		if _bump_cool[k] > 0.0 or not w.is_in_contact():
			continue
		var cb := w.get_contact_body()
		if cb == null or not cb.has_meta("bump"):
			continue
		_bump_cool[k] = 0.45
		if speed_kmh > 8.0:
			var kick := clampf(speed_kmh * 0.045, 0.35, 2.4)
			linear_velocity.y += kick * (1.0 if k == 0 else 0.85)
			angular_velocity += global_transform.basis.x * kick * (0.35 if k == 0 else -0.3)
			linear_velocity *= 0.985
			if speed_kmh > 55.0 and is_player:
				damage = minf(100.0, damage + (speed_kmh - 55.0) * 0.05)
	if is_player:
		var light_key := (1 if braking else 0) | (2 if lights_on else 0) | (4 if gear < 0 else 0) | (8 if blink_on else 0) | ((indicator + 2) << 4)
		if light_key != _light_key:
			_light_key = light_key
			for bl in brake_lights:
				bl.light_energy = 1.6 if braking else (0.4 if lights_on else 0.0)
				bl.visible = bl.light_energy > 0.0
			for m in head_mats:
				m.emission_energy_multiplier = 7.0 if lights_on else 0.0
			for m in tail_mats:
				m.emission_energy_multiplier = 6.0 if braking else (1.6 if lights_on else 0.0)
			for k in 4:
				var lft := k % 2 == 0
				var on := (indicator == 2 or (indicator == -1 and lft) or (indicator == 1 and not lft)) and blink_on
				for m in ind_mats[k]:
					m.emission_energy_multiplier = 6.0 if on else 0.0
			if _halo_head_mat:
				_apply_lamp_fx(braking)
			for hl in head_lights:
				hl.light_energy = 5.0 if lights_on else 0.0
				hl.visible = lights_on
			if reverse_light:
				reverse_light.light_energy = 1.5 if gear < 0 else 0.0
				reverse_light.visible = gear < 0
			for k in ind_lights.size():
				var left := k % 2 == 0   # k 0/2 sit on +X = the car's left (car faces +Z)
				var lit := indicator == 2 or (indicator == -1 and left) or (indicator == 1 and not left)
				ind_lights[k].light_energy = 1.1 if (lit and blink_on) else 0.0
				ind_lights[k].visible = lit and blink_on
	# auto-cancel indicator after completing a turn
	if indicator == -1 or indicator == 1:
		if absf(steer_in) > 0.5 and signf(steer_in) == float(indicator):
			set_meta("ind_armed", true)
		elif has_meta("ind_armed") and absf(steer_in) < 0.1:
			remove_meta("ind_armed")
			indicator = 0
	_last_vel = linear_velocity
	if is_player:
		_update_fx()
		_update_driver(dt)

func _update_fx() -> void:
	skidding = 0.0
	var k := 0
	for w in wheels:
		var slide := 0.0
		if w.is_in_contact():
			slide = clampf((0.7 - w.get_skidinfo()) * 2.0, 0.0, 1.0)
			if handbrake and not w.use_as_steering and speed_kmh > 6.0:
				slide = maxf(slide, 0.8)
			if brake_in > 0.9 and speed_kmh > 35.0 and not abs_active:
				slide = maxf(slide, 0.6)
		slide *= clampf(speed_kmh / 8.0, 0.0, 1.0)
		skidding = maxf(skidding, slide)
		var gp := w.global_position - Vector3.UP * (w.wheel_radius - _hub_sink(wheels.find(w)) - 0.02)
		if slide > 0.25 and skids:
			if _mark_last.has(w):
				var last: Vector3 = _mark_last[w]
				if last.distance_to(gp) > 0.35:
					skids.add_segment(last, gp)
					_mark_last[w] = gp
			else:
				_mark_last[w] = gp
		else:
			_mark_last.erase(w)
		if not w.use_as_steering and k < smoke.size():
			smoke[k].global_position = gp + Vector3.UP * 0.2
			smoke[k].emitting = slide > 0.45 and not wet
			k += 1
	if engine_smoke:
		engine_smoke.emitting = damage > 65.0 and engine_on
	if exhaust_smoke:
		# idle = a thin wisp, throttle = full puff. CPUParticles3D has no
		# rate control, so duty-cycle the emitter with an accumulator
		var puff := clampf(throttle, 0.0, 1.0)
		var on := engine_on and (puff > 0.05 or speed_kmh < 4.0)
		_puff_acc += 0.12 + 0.88 * puff
		var emit := on and _puff_acc >= 1.0
		if emit:
			_puff_acc -= 1.0
		elif _puff_acc > 1.0:
			_puff_acc = 1.0
		exhaust_smoke.emitting = emit
	if real_steer:
		real_steer.transform.basis = Basis(_real_steer_axis, steering / maxf(max_steer, 0.01) * PI * 0.75) * _real_steer_basis
	if interior and interior.visible:
		steer_wheel_mesh.rotation.y = steering / maxf(max_steer, 0.01) * PI * 0.75
		var g := "R" if gear < 0 else ("N" if gear == 0 else str(gear))
		dash_label.text = "%d km/h  %s\n%s%s %d rpm" % [int(speed_kmh), g, ("<  " if indicator == -1 or indicator == 2 else "") if blink_on else "", ("  >" if indicator == 1 or indicator == 2 else "") if blink_on else "", int(rpm)]

func select_range(value: String) -> bool:
	if value not in ["P", "R", "N", "D"]: return false
	if value != "N" and value != selector and speed_kmh > 2.0: return false
	if value == selector: return true
	selector = value
	auto_gear = true
	gear = -1 if value == "R" else (1 if value == "D" else 0)
	_shift_cool = 0.35
	return true

func shift_up() -> void:
	select_range("D")

func shift_down() -> void:
	select_range("R")

func reset_upright() -> void:
	var xf := global_transform
	var yaw := atan2(xf.basis.z.x, xf.basis.z.z)
	global_transform = Transform3D(Basis(Vector3.UP, yaw), xf.origin + Vector3.UP * 1.0)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO

# ---------------------------------------------------------------- AI ----
## v52 lane value of path point i for our lane (0 inner / 1 outer).
func _lane_at(i: int) -> Vector2:
	if ai_lanes.size() != ai_path.size() or ai_lanes.is_empty():
		return Vector2.ZERO
	return ai_lanes[i % ai_lanes.size()]

func _ai_drive(dt: float) -> void:
	if ai_path.is_empty():
		throttle = 0.0
		brake_in = 1.0
		return
	var pos := global_position
	var target := ai_path[ai_index]
	var reach := 9.0 if speed_kmh > 45.0 else 7.0
	if pos.distance_to(target) < reach:
		ai_index = (ai_index + 1) % ai_path.size()
		target = ai_path[ai_index]
	# v27: look a little further ahead for smoother, human-like lines
	var nxt := ai_path[(ai_index + 1) % ai_path.size()]
	var bl := clampf(1.0 - pos.distance_to(target) / 12.0, 0.0, 0.6)
	var aim := target.lerp(nxt, bl)
	# v52: real lanes. Cars keep (or change to) their lane; bikes either ride
	# calmly in the middle of a lane or race and thread the gap between cars.
	var lp := _lane_at(ai_index).lerp(_lane_at(ai_index + 1), bl)
	var lane_c := lp.x if ai_lane == 0 else lp.y
	if is_bike:
		var wob := 0.18 * sin(_age * 0.9 + float(get_instance_id() % 97))
		var goal := lane_c + ai_lat_home + wob
		var in_corner := lp.length() < 0.01 and absf(lp.y - lp.x) < 0.01 and _lane_at(ai_index).length() < 0.01
		if in_corner:
			goal = ai_lat_home * 0.3   # corners: follow the line, no weaving
		elif not ai_bike_calm and ai_lead_gap < 22.0 and not ai_lead_bike and float(get_meta("near_jn", 999.0)) > 12.0:
			# split: between the two lanes on avenues, along the centre line on streets
			goal = (lp.x + lp.y) * 0.5 if absf(lp.y - lp.x) > 1.0 else lp.x - 1.2
		ai_lat_goal = goal
		if not ai_hold_lat:
			ai_lat = move_toward(ai_lat, ai_lat_goal, dt * (2.4 if not ai_bike_calm else 1.2))
	else:
		ai_lat_goal = lane_c
		if not ai_hold_lat:
			ai_lat = move_toward(ai_lat, ai_lat_goal, dt * (1.5 if has_meta("aggr") else 1.1))
	var seg := (nxt - target)
	seg.y = 0.0
	ai_curb = move_toward(ai_curb, float(get_meta("curb_pull", 0.0)), dt * 0.9)
	if seg.length() > 0.1:
		aim += seg.normalized().cross(Vector3.UP) * (ai_lat + ai_curb)
	var local := global_transform.affine_inverse() * aim
	var ang := atan2(local.x, local.z)
	var turn_ahead := absf(atan2((global_transform.affine_inverse() * nxt).x, (global_transform.affine_inverse() * nxt).z))
	steer_in = lerpf(steer_in, clampf(-ang * (1.8 if is_bike else 1.5), -1.0, 1.0), 0.4)
	# signal before corners / lane changes like a real driver
	indicator = (1 if ang < -0.3 else (-1 if ang > 0.3 else 0))
	if not is_bike and absf(ai_lat_goal - ai_lat) > 0.6:
		indicator = 1 if ai_lat_goal > ai_lat else -1
	var want := ai_target_kmh
	# v52: brake early for the corner (tight right turns are ~4 m radius,
	# left turns ~14 m) -- running wide into the kerb / signal poles caused knots
	var fwd2 := Vector2(global_transform.basis.z.x, global_transform.basis.z.z).normalized()
	var np := ai_path.size()
	for k in 4:
		var p0 := ai_path[(ai_index + k) % np]
		var p1 := ai_path[(ai_index + k + 1) % np]
		var sd := Vector2(p1.x - p0.x, p1.z - p0.z)
		if sd.length() < 0.1:
			continue
		var turn := fwd2.angle_to(sd.normalized())
		if absf(turn) > 0.5:
			# Godot: facing +z, left is +x -> positive angle_to in x/z = right turn
			var right_turn := (fwd2.x * sd.y - fwd2.y * sd.x) > 0.0
			var vcorner := (22.0 if is_bike else 17.0) if right_turn else (30.0 if is_bike else 26.0)
			var dcorner := maxf(0.0, Vector2(p0.x - pos.x, p0.z - pos.z).length() - 2.0)
			want = minf(want, sqrt(pow(vcorner / 3.6, 2.0) + 2.0 * 4.5 * dcorner) * 3.6)
			break
	if absf(ang) > 0.45 or turn_ahead > 0.6:
		want = minf(want, 30.0 if is_bike else 24.0)   # in the corner itself
	var aggr := has_meta("aggr")
	# keep a speed-dependent gap to whoever is ahead in our lane / crossing our way
	var vms := speed_kmh / 3.6
	var gap_min := (2.0 if is_bike else (2.2 if aggr else 3.0)) + vms * (0.45 if aggr else 0.7)
	if ai_lead_gap < 80.0:
		# physically reachable speed: v^2 = v_lead^2 + 2 a (gap - gap_min)
		var dec := 3.5
		var vl := ai_lead_kmh / 3.6
		var room := ai_lead_gap - gap_min
		var allowed := 0.0
		if room > 0.0:
			allowed = sqrt(vl * vl + 2.0 * dec * room) * 3.6
		else:
			allowed = maxf(0.0, ai_lead_kmh + room * 6.0)
		want = minf(want, allowed)
	want = minf(want, ai_cap_kmh)
	var blocked := ai_ray and ai_ray.is_colliding()
	if blocked and not (is_bike and absf(ai_lat - lane_c) > 0.7):
		var d := ai_ray.global_position.distance_to(ai_ray.get_collision_point())
		var gap := 2.2 if aggr else 3.2
		want = minf(want, sqrt(2.0 * 3.5 * maxf(0.0, d - gap)) * 3.6)
	# v53 line rivals: extra safety bubble (crossing / turning traffic ahead)
	if has_meta("safe_gap"):
		var sg := float(get_meta("safe_gap"))
		want = minf(want, sqrt(2.0 * 4.5 * maxf(0.0, sg - 1.2)) * 3.6)
	# v53 microbus line: pull in to the kerb and stop beside waiting riders
	if has_meta("stop_at"):
		var sa := float(get_meta("stop_at"))
		want = minf(want, sqrt(2.0 * 3.2 * maxf(0.0, sa - 0.6)) * 3.6)
	if has_meta("ped_block"):
		var pd := float(get_meta("ped_block"))
		want = minf(want, maxf(0.0, (pd - 3.5) * 4.0))
	if has_meta("red_light"):
		var rd := float(get_meta("red_light"))
		if has_meta("runs_red"):
			want = minf(want, 24.0)   # Cairo: some bikes / microbuses roll through (yielding)
		else:
			# smooth stop on the line: v = sqrt(2 a d)
			want = minf(want, sqrt(2.0 * 4.5 * maxf(0.0, rd - 0.8)) * 3.6)
	if want < 3.0:
		# stopping / holding: never creep into the car ahead
		throttle = 0.0
		brake_in = 1.0 if speed_kmh > 0.5 else 0.0
	elif speed_kmh < want - 2.0:
		throttle = clampf((want - speed_kmh) / 10.0, 0.2, 1.0 if aggr or is_bike else 0.85)
		brake_in = 0.0
	elif speed_kmh > want + 1.5:
		throttle = 0.0
		brake_in = clampf((speed_kmh - want) / 8.0, 0.25, 1.0)
	else:
		throttle = 0.25
		brake_in = 0.0
	if want < 1.0 and speed_kmh < 1.0:
		brake_in = 0.0  # hold without flipping into reverse
		throttle = 0.0
	auto_gear = true
	selector = "D"
	if gear < 1:
		gear = 1
	_ai_horn(dt, want)

# ------------------------------------------------------- v50 traffic ----
var ai_lead_gap := 999.0     # metres to the vehicle ahead in our lane (set by main)
var ai_lead_kmh := 0.0
var ai_lead_bike := false
var ai_lead_player := false
var ai_lat := 0.0            # bikes: sideways offset from the lane centre
var ai_lat_home := 0.6
var ai_lat_side := 1.0
var ai_stuck := 0.0
var ai_lanes := PackedVector2Array()   # v52: lane offsets per path point (from city)
var ai_lane := 0                       # 0 inner / 1 outer
var ai_lane_prev := 0
var ai_lat_goal := 0.0
var ai_cap_kmh := 999.0                # set by main (merges / yielding)
var ai_jn_wait := 0.0                  # seconds standing inside a junction box
var ai_hold_lat := false               # set by main: someone beside -> keep the line
var ai_bike_calm := false              # calm rider: middle of the lane, no weaving
var ai_lc_cd := 0.0                    # lane-change cooldown
var ai_curb := 0.0                     # v53: extra sideways pull toward the kerb (microbus stops)
var _horn_cd := 0.0
var _horn_on := 0.0
var _horn_beeps := 0
var _horn_gap := 0.0
var _horn_wait := 0.0
var _horn_p: AudioStreamPlayer3D
static var horn_streams := {}   # car id -> its baked horn wav

## Egyptian-style honking: tap-tap when someone blocks the lane (especially
## the player), random friendly beeps while cruising.
func _ai_horn(dt: float, _want: float) -> void:
	_horn_cd -= dt
	if _horn_on > 0.0:
		_horn_on -= dt
		if _horn_on <= 0.0:
			if _horn_p: _horn_p.stop()
			_horn_gap = 0.12
	elif _horn_beeps > 0:
		_horn_gap -= dt
		if _horn_gap <= 0.0:
			_horn_beeps -= 1
			_beep(randf_range(0.14, 0.3) if _horn_beeps > 0 else randf_range(0.2, 0.7))
		return
	var held := ai_lead_gap < 14.0 and ai_target_kmh - speed_kmh > 15.0 and not has_meta("red_light")
	_horn_wait = _horn_wait + dt if held else 0.0
	if _horn_cd > 0.0 or _horn_on > 0.0:
		return
	if (_horn_wait > (0.6 if ai_lead_player else 1.6)) or (speed_kmh > 25.0 and randf() < dt * 0.025):
		_horn_beeps = randi_range(1, 3)
		_horn_gap = 0.0
		_horn_cd = randf_range(3.5, 9.0)
		_horn_wait = 0.0

func _beep(t: float) -> void:
	# v57: every model has its OWN baked horn (tools/horn_gen.py) -- a
	# mustang growls low, a panigale bip-bips, the microbus is all truck
	if not horn_streams.has(id):
		var hp := "res://assets/audio/horns/%s.wav" % id
		horn_streams[id] = load(hp) if ResourceLoader.exists(hp) else load("res://assets/audio/horn.ogg")
	if _horn_p == null:
		_horn_p = AudioStreamPlayer3D.new()
		_horn_p.unit_size = 7.0
		_horn_p.max_distance = 70.0
		_horn_p.volume_db = -4.0
		_horn_p.position = Vector3(0, 0.8, body_aabb.end.z)
		add_child(_horn_p)
	_horn_p.stream = horn_streams[id]
	_horn_p.pitch_scale = randf_range(0.98, 1.03)
	_horn_p.play()
	_horn_on = t

## Keep imported materials and extract only triangles belonging to the wheel ring.
func _prepare_scan_details(model: Node3D) -> void:
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_node: MeshInstance3D = mi
		if mesh_node.mesh == null: continue
		for surface in mesh_node.mesh.get_surface_count():
			var source = mesh_node.mesh.surface_get_material(surface)
			if not source is StandardMaterial3D: continue
			var name_lower := String(source.resource_name).to_lower()
			if ("window" in name_lower or "glass" in name_lower) and not ("light" in name_lower or "mirror" in name_lower or "surround" in name_lower or "red" in name_lower):
				var glass: StandardMaterial3D = source.duplicate()
				glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				glass.albedo_color = Color(0.75, 0.86, 0.9, 0.12)
				glass.albedo_texture = null
				glass.metallic = 0.0
				glass.roughness = 0.08
				glass.cull_mode = BaseMaterial3D.CULL_DISABLED
				mesh_node.set_surface_override_material(surface, glass)
	if not is_player: return
	steering_pivot = Node3D.new()
	steering_pivot.name = "AnimatedSteering"
	steering_pivot.position = profile.get("steering_center", Vector3(0.38, 0.9, 0.25))
	add_child(steering_pivot)
	_extract_steering(model)
	_build_cockpit_extras()

## Cabin fill light (player car only).
func _build_cockpit_extras() -> void:
	# v24: real cabins only -- no procedural hands or gear lever
	var fill := OmniLight3D.new()
	fill.position = (steering_pivot.position if steering_pivot else cockpit_point) + Vector3(0, 0.30, -0.30)
	fill.omni_range = 1.4
	fill.light_energy = 1.6
	fill.light_color = Color(0.94, 0.96, 1.0)
	add_child(fill)
	_build_media_screen()
	apply_screen_quality()

func _extract_steering(model: Node3D) -> void:
	var center: Vector3 = profile.get("steering_center", Vector3(0.38, 0.9, 0.25))
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		if m.mesh == null: continue
		var xf := _rel_xf(m, self)
		var a := xf * m.get_aabb()
		if not a.intersects(AABB(center - Vector3(0.22,0.22,0.15),Vector3(0.44,0.44,0.30))): continue
		var remaining := ArrayMesh.new()
		for s in m.mesh.get_surface_count():
			var arrays := m.mesh.surface_get_arrays(s)
			for channel in [Mesh.ARRAY_CUSTOM0,Mesh.ARRAY_CUSTOM1,Mesh.ARRAY_CUSTOM2,Mesh.ARRAY_CUSTOM3]: arrays[channel] = null
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			if indices.is_empty():
				for k in vertices.size(): indices.append(k)
			var keep := PackedInt32Array()
			var selected := PackedInt32Array()
			for k in range(0,indices.size()-2,3):
				var c := xf * ((vertices[indices[k]]+vertices[indices[k+1]]+vertices[indices[k+2]])/3.0)
				var delta := c-center
				var belongs := delta.x*delta.x + delta.y*delta.y < 0.205*0.205 and absf(delta.z) < 0.13
				for idx in [indices[k], indices[k+1], indices[k+2]]:
					var edge: Vector3 = xf * vertices[idx] - center
					if edge.length() > 0.30: belongs = false
				if belongs:
					selected.append(indices[k]); selected.append(indices[k+1]); selected.append(indices[k+2])
				else:
					keep.append(indices[k]); keep.append(indices[k+1]); keep.append(indices[k+2])
			var material := m.get_active_material(s)
			if not keep.is_empty():
				var retained := arrays.duplicate()
				retained[Mesh.ARRAY_INDEX] = keep
				remaining.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,retained)
				remaining.surface_set_material(remaining.get_surface_count()-1,material)
			if not selected.is_empty():
				var rotated := arrays.duplicate()
				rotated[Mesh.ARRAY_INDEX] = selected
				var part := ArrayMesh.new()
				part.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,rotated)
				part.surface_set_material(0,material)
				var visual := MeshInstance3D.new()
				visual.mesh = part
				steering_pivot.add_child(visual)
				visual.transform = Transform3D(Basis(),-center)*xf
		m.mesh = remaining if remaining.get_surface_count()>0 else null

func _update_driver(dt: float) -> void:
	# v23: turning right (steer_in > 0) turns the rim clockwise as the driver
	# sees it, around the real column axis; follows the road wheels' angle.
	var want := steer_in * STEERING_LOCK
	_visual_steering = move_toward(_visual_steering, want, dt * 14.0)
	# v51: on bikes steering_pivot IS the fork (turned by _bike_anim about the
	# steering head). Spinning it like a car's steering wheel (up to ~2.5 rad
	# about the column axis) folded the bars, forks and front tyre into the road.
	if steering_pivot and not is_bike:
		steering_pivot.transform.basis = Basis(steer_axis, _visual_steering) * steer_rest
	if selector_mesh:
		selector_mesh.rotation.x = lerpf(selector_mesh.rotation.x, {"P":-0.25,"R":-0.08,"N":0.08,"D":0.25}.get(selector,0.0),1.0-exp(-9.0*dt))

func _extract_scan_wheels(model: Node3D) -> void:
	for wheel in wheels:
		var center := Vector3(wheel.position.x,wheel.wheel_radius,wheel.position.z)
		var pivot := Node3D.new()
		pivot.position = center
		add_child(pivot)
		scan_wheel_visuals.append(pivot)
		for mi in model.find_children("*","MeshInstance3D",true,false):
			var m: MeshInstance3D = mi
			if m.mesh == null: continue
			var xf := _rel_xf(m,self)
			var radius := wheel.wheel_radius*1.18
			if not (xf*m.get_aabb()).intersects(AABB(center-Vector3(0.24,radius,radius),Vector3(0.48,radius*2,radius*2))): continue
			var remaining := ArrayMesh.new()
			for s in m.mesh.get_surface_count():
				var arrays := m.mesh.surface_get_arrays(s)
				for channel in [Mesh.ARRAY_CUSTOM0,Mesh.ARRAY_CUSTOM1,Mesh.ARRAY_CUSTOM2,Mesh.ARRAY_CUSTOM3]: arrays[channel]=null
				var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
				if indices.is_empty():
					for k in vertices.size(): indices.append(k)
				var keep := PackedInt32Array()
				var selected := PackedInt32Array()
				var material := m.get_active_material(s)
				var material_name := String(material.resource_name).to_lower() if material else ""
				var wheel_material := "wheel" in material_name or "rim" in material_name or "tire" in material_name or "tyre" in material_name or "rubber" in material_name
				for k in range(0,indices.size()-2,3):
					var c := xf*((vertices[indices[k]]+vertices[indices[k+1]]+vertices[indices[k+2]])/3.0)
					var d := c-center
					if wheel_material and absf(d.x)<0.25 and d.y*d.y+d.z*d.z<radius*radius:
						selected.append(indices[k]);selected.append(indices[k+1]);selected.append(indices[k+2])
					else:
						keep.append(indices[k]);keep.append(indices[k+1]);keep.append(indices[k+2])
				if not keep.is_empty():
					var retained := arrays.duplicate();retained[Mesh.ARRAY_INDEX]=keep
					remaining.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,retained)
					remaining.surface_set_material(remaining.get_surface_count()-1,material)
				if not selected.is_empty():
					var rotated := arrays.duplicate();rotated[Mesh.ARRAY_INDEX]=selected
					var mesh := ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,rotated);mesh.surface_set_material(0,material)
					var visual := MeshInstance3D.new();visual.mesh=mesh;pivot.add_child(visual)
					visual.transform=Transform3D(Basis(),-center)*xf
			m.mesh=remaining if remaining.get_surface_count()>0 else null

var _wheel_base_y: Array[float] = []
var _wheel_ref_y: Array[float] = []

var _spin := [0.0, 0.0, 0.0, 0.0]
func _animate_scan_wheels(dt: float) -> void:
	var roll := forward_speed / maxf(wheel_radius_m, 0.1) * dt
	scan_wheel_spin += roll
	var match_phys := wheels.size() == scan_wheel_visuals.size()
	for i in scan_wheel_visuals.size():
		var pivot := scan_wheel_visuals[i]
		var front := i < 2
		# a locked rear axle (handbrake) stops turning
		if not (handbrake and not front):
			_spin[i % 4] = fmod(_spin[i % 4] + roll, TAU)
		pivot.rotation = Vector3(_spin[i % 4], steering if front else 0.0, 0)
		if freeze and i < _hub_rest_y.size():
			# v31: frozen (garage/showroom) -- no suspension solve runs, so the
			# physics wheel stays at its hardpoint; draw the tyre at its rest hub.
			pivot.position.y = _hub_rest_y[i]
		elif match_phys:
			# hub follows the physics wheel (suspension travel included), plus
			# the v26 correction for Godot's ray-length bug so the tyre sits
			# ON the road instead of 3-8 cm inside it.
			pivot.position.y = wheels[i].position.y + _hub_sink(i)


# ------------------------------------------------------------- v26 ----
## Godot 4.3 VehicleBody3D casts each wheel ray from (hardpoint - radius) but
## converts the hit with `param * (rest + radius)`, so the reported suspension
## length is too long by `radius * (1 - param)`: the physics hub sits that much
## too low and every tyre sank into the asphalt (and the whole body rode low,
## tyres pushed up into the arches). We (1) place the hardpoints so that at
## rest the *true* hub lands exactly on the baked tyre centre, and (2) draw the
## tyre at the true hub every frame.
var _conn_y: Array[float] = []

func _hub_sink(i: int) -> float:
	if i >= _conn_y.size():
		return 0.0
	var w := wheels[i]
	var r := w.wheel_radius
	var raylen := w.wheel_rest_length + r
	var s_g := _conn_y[i] - w.position.y          # Godot's suspension length
	var param := (s_g + r) / maxf(raylen, 0.01)
	return clampf(r * (1.0 - param), 0.0, r)

var _hub_rest_y: Array[float] = []
func _fit_wheel_hubs(height_off: float) -> void:
	_conn_y.clear()
	_hub_rest_y.clear()
	var g := float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)) * gravity_scale
	for k in wheels.size():
		var w := wheels[k]
		var target := w.position.y
		if k < scan_wheel_visuals.size():
			# v31: ride height lifts the BODY; the tyre keeps its baked place
			# in the arch (lift drops it out, lowering is clamped small) so it
			# never pushes up into the bodywork.
			target = scan_wheel_visuals[k].position.y - height_off
			scan_wheel_visuals[k].position.y = target
		_hub_rest_y.append(target)
		var r := w.wheel_radius
		var raylen := w.wheel_rest_length + r
		# static spring compression (force = k * diff * mass, 4 wheels share g)
		var s_g := w.wheel_rest_length - g / (4.0 * maxf(w.suspension_stiffness, 1.0))
		s_g = clampf(s_g, w.wheel_rest_length - w.suspension_travel, w.wheel_rest_length)
		var param := (s_g + r) / raylen
		var true_len := param * (raylen + r) - 2.0 * r   # hardpoint -> true hub
		w.position.y = target + true_len
		_conn_y.append(w.position.y)


# ------------------------------------------------------------- v23 ----
## Wheel pivots were baked around an estimated centre, so the tyres wobbled
## (eccentric spin/steer) and did not sit exactly on the physics wheels.
## Re-centre every pivot on the real tyre geometry and move the physics wheel
## to that exact point with the measured radius.
func _recentre_wheel(k: int, pv: Node3D) -> void:
	var a := AABB(); var first := true
	for m in pv.get_children():
		if m is MeshInstance3D and (m as MeshInstance3D).mesh:
			var bb: AABB = (m as MeshInstance3D).transform * (m as MeshInstance3D).get_aabb()
			a = bb if first else a.merge(bb)
			first = false
	if first or k >= wheels.size():
		return
	var off := a.get_center()
	if off.length() > 0.25:
		return
	for m in pv.get_children():
		if m is Node3D:
			(m as Node3D).position -= off
	pv.position += off
	var w := wheels[k]
	w.position.x = pv.position.x
	w.position.z = pv.position.z
	var r := maxf(a.size.y, a.size.z) * 0.5
	if r > 0.24 and r < 0.48:
		w.position.y += r - w.wheel_radius
		w.wheel_radius = r
		wheel_radius_m = r

var _glass_mats: Array[StandardMaterial3D] = []
## Clear, dark-tinted glass. From outside it keeps a subtle reflection; from
## the cockpit it is almost invisible (set_cabin_view) so the road is clear.
func _tune_glass(body: MeshInstance3D) -> void:
	if body == null or body.mesh == null:
		return
	for sidx in body.mesh.get_surface_count():
		var src := body.mesh.surface_get_material(sidx)
		if src is BaseMaterial3D and (src as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			var nm := String(src.resource_name).to_lower()
			# lamp lenses keep their look; "backlight" is the rear WINDOW (v25)
			if ("light" in nm and not "backlight" in nm) or "lamp" in nm or "red" in nm or "badge" in nm or "symbol" in nm or "logo" in nm:
				continue
			var g := StandardMaterial3D.new()
			g.resource_name = "v23_glass"
			g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			g.cull_mode = BaseMaterial3D.CULL_DISABLED
			g.albedo_color = Color(0.03, 0.04, 0.05, 0.28)
			g.metallic = 0.0
			g.metallic_specular = 0.35
			g.roughness = 0.05
			body.set_surface_override_material(sidx, g)
			_glass_mats.append(g)
	set_cabin_view(false)

var _cabin := -1
func set_cabin_view(inside: bool) -> void:
	if _cabin == int(inside):
		return
	_cabin = int(inside)
	_light_key = -1
	if media_vp:
		media_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if inside else SubViewport.UPDATE_ONCE
	for g in _glass_mats:
		if inside:
			g.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			g.albedo_color = Color(0.02, 0.025, 0.03, 0.05)
		else:
			g.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
			g.albedo_color = Color(0.03, 0.04, 0.05, 0.28)

var steer_axis := Vector3.BACK
var steer_rest := Basis()
## The rim is raked toward the driver. Measure the real wheel plane (smallest
## spread of its vertices) and its centre so it turns around its own column
## instead of wobbling around the car's Z axis.
func _calibrate_steering() -> void:
	if steering_pivot == null:
		return
	var pts := PackedVector3Array()
	for m in steering_pivot.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = m
		if mi.mesh == null: continue
		var xf := mi.transform
		for sidx in mi.mesh.get_surface_count():
			var v: PackedVector3Array = mi.mesh.surface_get_arrays(sidx)[Mesh.ARRAY_VERTEX]
			var step := maxi(1, v.size() / 1500)
			for i in range(0, v.size(), step):
				pts.append(xf * v[i])
	if pts.size() < 30:
		return
	var mean := Vector3.ZERO
	for p in pts: mean += p
	mean /= pts.size()
	var cxx := 0.0; var cyy := 0.0; var czz := 0.0; var cxy := 0.0; var cxz := 0.0; var cyz := 0.0
	for p in pts:
		var d := p - mean
		cxx += d.x * d.x; cyy += d.y * d.y; czz += d.z * d.z
		cxy += d.x * d.y; cxz += d.x * d.z; cyz += d.y * d.z
	var tr := cxx + cyy + czz
	# power iteration on (tr*I - C): its largest eigenvector = C's smallest
	var n := Vector3(0, 0.3, 1).normalized()
	for it in 40:
		var cn := Vector3(cxx * n.x + cxy * n.y + cxz * n.z, cxy * n.x + cyy * n.y + cyz * n.z, cxz * n.x + cyz * n.y + czz * n.z)
		var nn := n * tr - cn
		if nn.length() < 1e-9: break
		n = nn.normalized()
	if n.z < 0.0: n = -n
	# plausible rake only (wheel faces the driver, tilted 0..40 deg)
	if rad_to_deg(n.angle_to(Vector3.BACK)) > 40.0:
		n = Vector3.BACK
	# centre = middle of the rim's extent inside the wheel plane
	var u := n.cross(Vector3.UP).normalized()
	if u.length() < 0.5: u = Vector3.RIGHT
	var vv := n.cross(u).normalized()
	var umin := 1e9; var umax := -1e9; var vmin := 1e9; var vmax := -1e9; var nmean := 0.0
	for p in pts:
		var q := p - mean
		umin = minf(umin, q.dot(u)); umax = maxf(umax, q.dot(u))
		vmin = minf(vmin, q.dot(vv)); vmax = maxf(vmax, q.dot(vv))
		nmean += q.dot(n)
	var centre := mean + u * (umin + umax) * 0.5 + vv * (vmin + vmax) * 0.5
	if centre.length() < 0.08:
		for c in steering_pivot.get_children():
			if c is Node3D: (c as Node3D).position -= centre
		steering_pivot.position += centre
	steer_axis = n
	steer_rest = steering_pivot.transform.basis
	var rim := (umax - umin + vmax - vmin) * 0.25
	steer_rim_radius = clampf(rim * 0.93, 0.15, 0.2)

var steer_rim_radius := 0.175

## ---------------------------------------------------------------- v55
## The microbus gets the real Toyota OEM steering wheel (Sketchfab
## "Toyota Steering Wheel OEM" by Asadawut.Kaewma, CC-BY). It replaces the
## model's own wheel EXACTLY where that one was: same column axis, same rim
## plane, same rim size, 12 o'clock up -- so it sits on the column in front of
## the dashboard like the factory part (the hands still find the rim).
const OEM_WHEEL := "res://assets/cars/src/hiace_wheel/toyota_steering_oem.glb"
static var oem_wheel_on := true
static var oem_last := {}           # measurements of the last swap (tests)

## Factory look: black-grey grained urethane rim (the model's normal map
## keeps the grain), satin silver spoke trims, chrome emblem. (The imported
## spec/gloss materials came out shiny like metal.)
static var _oem_mats := {}
static func _oem_materials(meshes: Array) -> void:
	for m in meshes:
		var mi: MeshInstance3D = m
		for si in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(si)
			var key := String(src.resource_name) if src else "none"
			if not _oem_mats.has(key):
				var mat := StandardMaterial3D.new()
				var sb := src as BaseMaterial3D
				if sb and sb.normal_enabled and sb.normal_texture:
					mat.normal_enabled = true
					mat.normal_texture = sb.normal_texture
					mat.normal_scale = 0.35
					mat.uv1_scale = sb.uv1_scale
				if key.begins_with("chrome"):
					mat.albedo_color = Color(0.86, 0.87, 0.9)
					mat.metallic = 1.0
					mat.roughness = 0.12
				elif key.begins_with("int_plastic"):
					mat.albedo_color = Color(0.075, 0.075, 0.08)
					mat.metallic = 0.0
					mat.roughness = 0.72
				else:
					mat.albedo_color = Color(0.52, 0.53, 0.55)
					mat.metallic = 0.55
					mat.roughness = 0.42
				_oem_mats[key] = mat
			mi.set_surface_override_material(si, _oem_mats[key])

func car_id_is_hiace() -> bool:
	return id == "hiace"

## Transform of `n` in `root` space (works before the car is in the tree).
static func _rel_in(root: Node, n: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var c: Node = n
	while c != null and c != root:
		if c is Node3D:
			xf = (c as Node3D).transform * xf
		c = c.get_parent()
	return xf

static func _pts_of(root: Node3D, meshes: Array, max_n := 6000) -> PackedVector3Array:
	var pts := PackedVector3Array()
	for m in meshes:
		var mi: MeshInstance3D = m
		if mi.mesh == null: continue
		var xf := _rel_in(root, mi)
		for si in mi.mesh.get_surface_count():
			var v: PackedVector3Array = mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
			var step := maxi(1, v.size() / max_n)
			for i in range(0, v.size(), step):
				pts.append(xf * v[i])
	return pts

## Smallest-spread direction (wheel plane normal).
static func _plane_normal(pts: PackedVector3Array) -> Vector3:
	var mean := Vector3.ZERO
	for p in pts: mean += p
	mean /= maxf(pts.size(), 1)
	var cxx := 0.0; var cyy := 0.0; var czz := 0.0; var cxy := 0.0; var cxz := 0.0; var cyz := 0.0
	for p in pts:
		var d := p - mean
		cxx += d.x * d.x; cyy += d.y * d.y; czz += d.z * d.z
		cxy += d.x * d.y; cxz += d.x * d.z; cyz += d.y * d.z
	var tr := cxx + cyy + czz
	var n := Vector3(0.1, 0.3, 1).normalized()
	for it in 60:
		var cn := Vector3(cxx * n.x + cxy * n.y + cxz * n.z, cxy * n.x + cyy * n.y + cyz * n.z, cxz * n.x + cyz * n.y + czz * n.z)
		var nn := n * tr - cn
		if nn.length() < 1e-9: break
		n = nn.normalized()
	return n

## [rim centre, outer rim radius, plane u, plane v] for a wheel with normal n.
static func _rim_of(pts: PackedVector3Array, n: Vector3, up_hint: Vector3) -> Array:
	var v := (up_hint - n * up_hint.dot(n)).normalized()
	var u := v.cross(n).normalized()
	var umin := 1e9; var umax := -1e9; var vmin := 1e9; var vmax := -1e9
	for p in pts:
		umin = minf(umin, p.dot(u)); umax = maxf(umax, p.dot(u))
		vmin = minf(vmin, p.dot(v)); vmax = maxf(vmax, p.dot(v))
	var cu := (umin + umax) * 0.5
	var cv := (vmin + vmax) * 0.5
	# outer radius: 97th percentile of the in-plane distance (stalks ignored)
	var rs := PackedFloat32Array()
	for p in pts:
		rs.append(Vector2(p.dot(u) - cu, p.dot(v) - cv).length())
	rs.sort()
	var R := rs[int(rs.size() * 0.97)]
	# rim plane depth: mean of the outer ring along the normal
	var dn := 0.0
	var k := 0
	for p in pts:
		if Vector2(p.dot(u) - cu, p.dot(v) - cv).length() > R * 0.82:
			dn += p.dot(n)
			k += 1
	dn /= maxf(k, 1)
	return [u * cu + v * cv + n * dn, R, u, v]

## Replaces the wheel meshes inside `holder` (the turning pivot for the
## player, the static "Steer" node for traffic) by the Toyota OEM wheel.
## `axis` points from the driver toward the column (car +Z side).
func swap_oem_wheel(holder: Node3D, axis: Vector3, player_car: bool) -> void:
	if holder == null or not ResourceLoader.exists(OEM_WHEEL):
		return
	var old_meshes := holder.find_children("*", "MeshInstance3D", true, false)
	if old_meshes.is_empty():
		return
	var up_l := (_rel_in(self, holder).basis.inverse() * Vector3.UP).normalized()
	var opts := _pts_of(holder, old_meshes)
	var n_old := axis.normalized() if axis.length() > 0.5 else _plane_normal(opts)
	if n_old.z < 0.0: n_old = -n_old
	var rim_o: Array = _rim_of(opts, n_old, up_l)
	var w: Node3D = (load(OEM_WHEEL) as PackedScene).instantiate()
	w.name = "ToyotaWheel"
	holder.add_child(w)
	w.transform = Transform3D.IDENTITY
	var nmesh := w.find_children("*", "MeshInstance3D", true, false)
	var npts := _pts_of(w, nmesh)
	var n_new := _plane_normal(npts)
	var rim_n: Array = _rim_of(npts, n_new, Vector3.UP)
	# driver side of the new wheel = the side the Toyota emblem is on
	var logo := Vector3.ZERO
	var lk := 0
	for mi in nmesh:
		var mat: Material = (mi as MeshInstance3D).mesh.surface_get_material(0)
		if mat and String(mat.resource_name).begins_with("chrome"):
			for p in _pts_of(w, [mi], 400):
				logo += p
				lk += 1
	var back_new := n_new
	if lk > 0 and (logo / lk - (rim_n[0] as Vector3)).dot(n_new) > 0.0:
		back_new = -n_new      # emblem toward +n -> the column is on -n
	var up_new := (Vector3.UP - back_new * Vector3.UP.dot(back_new)).normalized()
	var up_old := (up_l - n_old * up_l.dot(n_old)).normalized()
	var B_old := Basis(up_old.cross(n_old).normalized(), up_old, n_old)
	var B_new := Basis(up_new.cross(back_new).normalized(), up_new, back_new)
	var sc: float = float(rim_o[1]) / maxf(float(rim_n[1]), 0.01)
	var rot := B_old * B_new.transposed()
	var basis := rot.scaled(Vector3.ONE * sc)
	var origin: Vector3 = (rim_o[0] as Vector3) - basis * (rim_n[0] as Vector3)
	w.transform = Transform3D(basis, origin)
	# old wheel out (the new one is the only wheel in the pivot now)
	for m in old_meshes:
		(m as Node).get_parent().remove_child(m)
		(m as Node).queue_free()
	_oem_materials(nmesh)
	for mi in nmesh:
		var g := mi as GeometryInstance3D
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if player_car else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if not player_car:
			g.visibility_range_end = 18.0
	oem_last = {"old_R": rim_o[1], "new_R": rim_n[1], "scale": sc, "old_c": rim_o[0], "axis": n_old}
	if player_car:
		steer_rim_radius = clampf(float(rim_o[1]) * 0.93, 0.15, 0.2)


## v23 anti-roll / anti-pitch: real cars roll a few degrees, they do not tip
## over in a normal corner. Spring + damper pull the body toward the road
## surface normal (so ramps and the flyover still work). Only a violent crash
## that already rolled the car past ~70 deg, or a long jump, can flip it.
func _stabilise() -> void:
	var up := global_transform.basis.y
	var touching := 0
	for w in wheels:
		if w.is_in_contact():
			touching += 1
	# road plane from the four tyre contact points (hub - radius along up)
	var ground := Vector3.UP
	if touching >= 3 and wheels.size() == 4:
		var cp: Array[Vector3] = []
		for w in wheels:
			cp.append(w.global_position - up * w.wheel_radius)
		var fwd_v := (cp[0] + cp[1]) * 0.5 - (cp[2] + cp[3]) * 0.5
		var left_v := (cp[0] + cp[2]) * 0.5 - (cp[1] + cp[3]) * 0.5
		var gn := left_v.cross(fwd_v).normalized()
		if gn.dot(up) < 0.0: gn = -gn
		if gn.is_finite() and gn.length() > 0.5:
			ground = gn
	var tilt := rad_to_deg(up.angle_to(ground))
	if tilt > 70.0:
		return
	var axis := up.cross(ground)
	var ang := asin(clampf(axis.length(), 0.0, 1.0))
	var strength := 1.0 if touching >= 2 else 0.25
	var inertia := mass * 0.55
	var w_rel := angular_velocity - up * angular_velocity.dot(up)   # roll + pitch rates
	var k_spring := 140.0 * strength
	var k_damp := 18.0 * strength
	var t := Vector3.ZERO
	if axis.length() > 0.0001:
		t += axis.normalized() * ang * inertia * k_spring
	t -= w_rel * inertia * k_damp
	apply_torque(t)


# ------------------------------------------------------------- v33 ----
## Egyptian private-car plates (35 x 17.5 cm). The face is rendered by
## PlateMaker (albedo + normal map -> raised characters) and sits on a thin
## dark backing plate so it reads as a real pressed-metal plate on the car.
## Placement: per-car "plate_f"/"plate_r" = [y, x] offsets from the body
## bottom (tuned by eye on each car), z found on the body mesh surface.
const PLATE_SIZE := Vector2(0.35, 0.175)
const PLATE_SPOTS := {
	"fusion":     {"f": 0.36, "r": 0.80},
	"corolla":    {"f": 0.30, "r": 0.61},
	"c8":         {"f": 0.27, "r": 0.635},
	"gtr35":      {"f": 0.30, "r": 0.50},
	"mustang":    {"f": 0.27, "r": 0.56},
	"centenario": {"f": 0.22, "r": 0.50},
}
static var _plate_back_mat: StandardMaterial3D
static var _plate_back_mesh: BoxMesh
static var _plate_quad: QuadMesh
var plate_labels: Array[Label3D] = []
var plate_num := ""
var plate_let := ""

func _build_plates(sz: Vector3) -> void:
	if is_bike:
		_build_bike_plate()
		return
	var mdl := get_node_or_null("Model") as Node3D
	if mdl == null:
		return
	if _plate_quad == null:
		_plate_quad = QuadMesh.new()
		_plate_quad.size = PLATE_SIZE
		_plate_back_mesh = BoxMesh.new()
		_plate_back_mesh.size = Vector3(PLATE_SIZE.x + 0.008, PLATE_SIZE.y + 0.008, 0.006)
		_plate_back_mat = StandardMaterial3D.new()
		_plate_back_mat.albedo_color = Color(0.05, 0.05, 0.055)
		_plate_back_mat.metallic = 0.6
		_plate_back_mat.roughness = 0.45
	var pd: Dictionary = Save.plate() if is_player else {"num": str([1, 7, 12, 25, 48, 113, 250, 777, 1024, 2594, 3610, 5182, 7349, 8016].pick_random()), "let": ["سجع", "مصر", "بجد", "رعو", "طهن", "سيف", "لمق", "نهب"].pick_random()}
	plate_num = String(pd.num)
	plate_let = String(pd.let)
	var mat := PlateMaker.material(plate_num, plate_let)
	var spot: Dictionary = PLATE_SPOTS.get(id, {"f": sz.y * 0.30, "r": sz.y * 0.47})
	var bottom := body_aabb.position.y
	var cx := body_aabb.get_center().x
	for front in [true, false]:
		var y := bottom + float(spot["f" if front else "r"])
		var z := _plate_surface_z(cx, y, front)
		var p := MeshInstance3D.new()
		p.name = "PlateFront" if front else "PlateRear"
		p.mesh = _plate_quad
		p.material_override = mat
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.layers = CAR_LAYER
		p.position = Vector3(cx, y, z)
		if not front:
			p.rotation.y = PI
		var back := MeshInstance3D.new()
		back.name = "Backing"
		back.mesh = _plate_back_mesh
		back.material_override = _plate_back_mat
		back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		back.layers = CAR_LAYER
		back.position = Vector3(0, 0, -0.0035)
		p.add_child(back)
		if not is_player:
			p.visibility_range_end = 45.0
			back.visibility_range_end = 45.0
		mdl.add_child(p)

## The plate must sit flush on the bumper: take the outermost body vertex in
## the whole plate footprint (not a single point) so no corner sinks in.
func _plate_surface_z(x: float, y: float, front: bool) -> float:
	var body := get_node_or_null("Model/Body") as MeshInstance3D
	var best := body_aabb.end.z if front else body_aabb.position.z
	if body == null or body.mesh == null:
		return best
	var found := false
	# whole footprint (a hair inside the edge so recess walls just outside
	# the plate don't push it out): the plate can never sink into the body
	var hx := PLATE_SIZE.x * 0.47
	var hy := PLATE_SIZE.y * 0.47
	for si in body.mesh.get_surface_count():
		var V: PackedVector3Array = body.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
		for v in V:
			if absf(v.x - x) < hx and absf(v.y - y) < hy:
				if (front and v.z < body_aabb.get_center().z) or (not front and v.z > body_aabb.get_center().z):
					continue
				if not found or (front and v.z > best) or (not front and v.z < best):
					best = v.z
					found = true
	return best + (0.009 if front else -0.009)

func set_plate_text(num: String, let: String) -> void:
	plate_num = num
	plate_let = let
	var mat := PlateMaker.material(num, let)
	for nm in ["Model/PlateFront", "Model/PlateRear"]:
		var p := get_node_or_null(nm) as MeshInstance3D
		if p:
			p.material_override = mat


## v31: paint (lite cars), rim finish.
func _apply_cosmetics(cfg: Dictionary) -> void:
	var body := get_node_or_null("Model/Body") as MeshInstance3D
	var keys: Array = profile.get("paint_mat", [])
	if body and body.mesh and not keys.is_empty():
		for si in body.mesh.get_surface_count():
			var src := body.mesh.surface_get_material(si)
			if src is StandardMaterial3D and String(src.resource_name) in keys:
				var m := (src as StandardMaterial3D).duplicate() as StandardMaterial3D
				m.set_meta("factory", m.albedo_color)
				body.set_surface_override_material(si, m)
				std_paint.append(m)
		# v53: the microbus sliding door is a separate mesh split off the body
		# -- give it the same paint material so it follows the van's colour
		if slide_door_mesh and slide_door_mesh.mesh:
			for si in slide_door_mesh.mesh.get_surface_count():
				var src2 := slide_door_mesh.mesh.surface_get_material(si)
				if src2 is StandardMaterial3D and String(src2.resource_name) in keys:
					var shared: StandardMaterial3D = null
					for e in std_paint:
						if e.resource_name == src2.resource_name:
							shared = e
					if shared == null:
						shared = (src2 as StandardMaterial3D).duplicate() as StandardMaterial3D
						shared.set_meta("factory", shared.albedo_color)
						std_paint.append(shared)
					slide_door_mesh.set_surface_override_material(si, shared)
		# v57: hinged doors share the paint material with the body
		for dn in door_nodes:
			var dm2 := dn.get_node_or_null("Mesh") as MeshInstance3D
			if dm2 == null or dm2.mesh == null:
				continue
			for si in dm2.mesh.get_surface_count():
				var src3 := dm2.mesh.surface_get_material(si)
				if src3 is StandardMaterial3D and String(src3.resource_name) in keys:
					var shared2: StandardMaterial3D = null
					for e in std_paint:
						if e.resource_name == src3.resource_name:
							shared2 = e
					if shared2 == null:
						shared2 = (src3 as StandardMaterial3D).duplicate() as StandardMaterial3D
						shared2.set_meta("factory", shared2.albedo_color)
						std_paint.append(shared2)
					dm2.set_surface_override_material(si, shared2)
		var pi := int(cfg.get("paint", -1))
		if pi >= 0:
			set_paint(Save.PAINTS[pi % Save.PAINTS.size()])
		elif not std_paint.is_empty() and std_paint[0].has_meta("factory"):
			body_color = std_paint[0].get_meta("factory")
	set_rims(String(cfg.get("wheels", "default")))

static var _puff_tex: Texture2D

## Soft radial-gradient sprite for smoke particles (no mesh facets).
static func _puff_texture() -> Texture2D:
	if _puff_tex:
		return _puff_tex
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var d := Vector2(x - 31.5, y - 31.5).length() / 31.5
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a * (3.0 - 2.0 * a)   # smoothstep falloff
			img.set_pixel(x, y, Color(1, 1, 1, a))
	_puff_tex = ImageTexture.create_from_image(img)
	return _puff_tex

func set_rims(kind: String) -> void:
	var spec: Array = Save.RIMS.get(kind, [])
	for pv in scan_wheel_visuals:
		for mi in pv.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			if m.mesh == null:
				continue
			for si in m.mesh.get_surface_count():
				var src := m.mesh.surface_get_material(si)
				if spec.is_empty():
					m.set_surface_override_material(si, null)
					continue
				if not (src is StandardMaterial3D):
					continue
				var sm := src as StandardMaterial3D
				var nm := String(sm.resource_name).to_lower()
				var lum := sm.albedo_color.get_luminance()
				if "tire" in nm or "tyre" in nm or "rubber" in nm or "brake" in nm or "caliper" in nm or "disc" in nm:
					continue
				if lum < 0.12 and sm.albedo_texture == null:
					continue   # tyre rubber
				var r := StandardMaterial3D.new()
				r.albedo_color = spec[0]
				r.metallic = spec[1]
				r.roughness = spec[2]
				m.set_surface_override_material(si, r)

## v31: some baked wheels carry a camber / toe tilt in the mesh, so they look
## leaned and wobble while spinning. Find the real axle (the thin axis of the
## tyre vertices) and rotate the wheel meshes so it lines up with the car's X.
func _straighten_wheel(pv: Node3D) -> void:
	var pts := PackedVector3Array()
	for c in pv.get_children():
		var mi := c as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for si in mi.mesh.get_surface_count():
			var V: PackedVector3Array = mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
			var step := maxi(1, V.size() / 3000)
			for k in range(0, V.size(), step):
				pts.append(mi.transform * V[k])
	if pts.size() < 50:
		return
	var mean := Vector3.ZERO
	for p in pts: mean += p
	mean /= pts.size()
	var cxx := 0.0; var cyy := 0.0; var czz := 0.0; var cxy := 0.0; var cxz := 0.0; var cyz := 0.0
	for p in pts:
		var d := p - mean
		cxx += d.x * d.x; cyy += d.y * d.y; czz += d.z * d.z
		cxy += d.x * d.y; cxz += d.x * d.z; cyz += d.y * d.z
	var tr := cxx + cyy + czz
	# power iteration on (tr*I - C) -> eigenvector of the SMALLEST eigenvalue
	var a := Vector3(1, 0, 0)
	for it in 40:
		var n := Vector3(tr * a.x - (cxx * a.x + cxy * a.y + cxz * a.z),
			tr * a.y - (cxy * a.x + cyy * a.y + cyz * a.z),
			tr * a.z - (cxz * a.x + cyz * a.y + czz * a.z))
		if n.length() < 1e-9:
			return
		a = n.normalized()
	if a.x < 0.0:
		a = -a
	var ang := a.angle_to(Vector3.RIGHT)
	if ang < deg_to_rad(1.0) or ang > deg_to_rad(40.0):   # GT-R / Centenario fronts were baked steered ~30 deg
		return
	var axis := a.cross(Vector3.RIGHT).normalized()
	var rot := Transform3D(Basis(axis, ang), Vector3.ZERO)
	var piv := Transform3D(Basis(), mean)
	for c in pv.get_children():
		if c is Node3D:
			(c as Node3D).transform = piv * rot * piv.affine_inverse() * (c as Node3D).transform
	set_meta("wheel_fix_deg", float(get_meta("wheel_fix_deg", 0.0)) + rad_to_deg(ang))

## Letters are laid out right-to-left by hand (first letter on the right,
## like a real plate) -- Label3D draws isolated spaced letters left-to-right.
static func _spaced(t: String) -> String:
	var out := ""
	for ch in t:
		out = ch + (" " if out != "" else "") + out
	return out


# ------------------------------------------------------------- v33 ----
## Floating infotainment screen standing on top of the dashboard centre
## (like a modern 12.3" display): glossy black bezel, slim chrome edge,
## a short stalk into the dash, and the live MediaScreen UI on its glass.
## Per car: centre offset from the cabin centre line / eye and back tilt.
const SCREEN_SPOTS := {
	"fusion":     {"y": -0.20, "z": 0.64, "tilt": 14.0, "w": 0.26},
	"corolla":    {"y": -0.18, "z": 0.62, "tilt": 14.0, "w": 0.26},
	"c8":         {"y": -0.15, "z": 0.62, "tilt": 16.0, "w": 0.24},
	"gtr35":      {"y": -0.15, "z": 0.64, "tilt": 12.0, "w": 0.25},
	"mustang":    {"y": -0.15, "z": 0.64, "tilt": 12.0, "w": 0.25},
	"centenario": {"y": -0.20, "z": 0.58, "tilt": 16.0, "w": 0.24},
	"hiace":      {"y": -0.12, "z": 0.70, "tilt": 10.0, "w": 0.30},
}
var media_vp: SubViewport
var media_screen: Node3D

func _build_media_screen() -> void:
	var sp: Dictionary = SCREEN_SPOTS.get(id, {"y": -0.20, "z": 0.62, "tilt": 14.0, "w": 0.25})
	media_vp = SubViewport.new()
	media_vp.name = "MediaVP"
	media_vp.size = _screen_px()
	media_vp.size_2d_override = Vector2i(1280, 480)
	media_vp.size_2d_override_stretch = true
	media_vp.disable_3d = true
	media_vp.transparent_bg = false
	media_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var ui := MediaScreen.new()
	ui.size = Vector2(1280, 480)
	media_vp.add_child(ui)
	add_child(media_vp)
	var w := float(sp.w)
	var h := w * 480.0 / 1280.0
	var root := Node3D.new()
	root.name = "MediaScreen"
	var cx := body_aabb.get_center().x
	var sz_z := cockpit_point.z + float(sp.z)
	# stand the screen on the real dashboard top: highest cabin vertex under
	# its foot (below the windscreen line), so it never floats or sinks in.
	# heights are tuned per cabin by eye (the merged cabin mesh has no
	# separate dash part to probe reliably)
	var y := cockpit_point.y + float(sp.y)
	root.position = Vector3(cx, y, sz_z)
	root.rotation_degrees = Vector3(-float(sp.tilt), 180.0, 0.0)
	add_child(root)
	media_screen = root
	# bezel (glossy piano black) + thin satin edge
	var bez := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(w + 0.018, h + 0.018, 0.014)
	bez.mesh = bm
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.015, 0.015, 0.018)
	bmat.metallic = 0.2
	bmat.roughness = 0.12
	bmat.clearcoat_enabled = true
	bez.material_override = bmat
	bez.position.z = -0.0075
	root.add_child(bez)
	var edge := MeshInstance3D.new()
	var em := BoxMesh.new()
	em.size = Vector3(w + 0.024, h + 0.024, 0.008)
	edge.mesh = em
	var emat := StandardMaterial3D.new()
	emat.albedo_color = Color(0.32, 0.33, 0.35)
	emat.metallic = 0.9
	emat.roughness = 0.3
	edge.material_override = emat
	edge.position.z = -0.012
	root.add_child(edge)
	# stalk down into the dash top
	var st := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(w * 0.22, 0.05, 0.018)
	st.mesh = sm
	st.material_override = bmat
	st.position = Vector3(0, -h * 0.5 - 0.012, -0.024)
	root.add_child(st)
	# glass with the live UI (emissive so it reads at night like a real LCD)
	var gl := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(w, h)
	gl.mesh = q
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.albedo_texture = media_vp.get_texture()
	gm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	gl.material_override = gm
	gl.position.z = 0.0006
	root.add_child(gl)
	for mi in [bez, edge, st, gl]:
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(mi as MeshInstance3D).layers = CAR_LAYER

func _dash_top(x: float, z: float, max_y: float) -> float:
	var body := get_node_or_null("Model/Body") as MeshInstance3D
	if body == null or body.mesh == null:
		return -INF
	var best := -INF
	for si in body.mesh.get_surface_count():
		var V: PackedVector3Array = body.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
		for v in V:
			if absf(v.x - x) < 0.06 and absf(v.z - z) < 0.05 and v.y < max_y and v.y > max_y - 0.6:
				best = maxf(best, v.y)
	return best


## v36: dashboard screen pixels per graphics preset (UI is always laid out at
## 1280x480 and stretched, so Low saves fill-rate and Ultra is razor sharp).
func _screen_px() -> Vector2i:
	return [Vector2i(640, 240), Vector2i(960, 360), Vector2i(1600, 600), Vector2i(2560, 960)][clampi(screen_quality, 0, 3)]

func apply_screen_quality() -> void:
	if media_vp:
		media_vp.size = _screen_px()
		media_vp.msaa_2d = Viewport.MSAA_4X if screen_quality >= 2 else Viewport.MSAA_DISABLED
		media_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	for c in get_children():
		if c is SubViewport and String(c.name).begins_with("MirrorView"):
			var vp := c as SubViewport
			if not vp.has_meta("base_size"): vp.set_meta("base_size", vp.size)
			var bs: Vector2i = vp.get_meta("base_size")
			var f: float = [0.7, 1.0, 1.5, 2.0][clampi(screen_quality, 0, 3)]
			vp.size = Vector2i(int(bs.x * f), int(bs.y * f))


# ------------------------------------------------------------ v36 bikes --
var is_bike := false
var bike_lean: Node3D
var bike_steer_pv: Node3D
var bike_front_pv: Node3D
var bike_rear_pv: Node3D
var bike_seat_y := 0.75
var bike_seat_z := -0.1
var _bike_spin := 0.0
var _bike_lean_a := 0.0
const BIKE_RAKE := 0.45   # ~26 deg steering-head angle

func _bike_aabb(meshes: Array, root: Node3D) -> AABB:
	var ab := AABB()
	var first := true
	for mi in meshes:
		var m: MeshInstance3D = mi
		if m.mesh == null: continue
		var a: AABB = _rel_xf(m, root) * m.get_aabb()
		if first: ab = a; first = false
		else: ab = ab.merge(a)
	return ab

func _setup_bike(up_susp: int) -> void:
	# v41: baked bike (tools/bake_bikes.gd): Body / Fork (+FrontWheel) /
	# RearWheel split from the real model, with measured grips, seat, pegs,
	# lamp lenses and the plate bracket. Only the fork assembly (bars, forks,
	# front wheel, mudguard, and the headlamp where it is bar-mounted) turns.
	is_bike = true
	var holder := Node3D.new()
	holder.name = "Model"
	add_child(holder)
	bike_lean = Node3D.new()
	bike_lean.name = "Lean"
	holder.add_child(bike_lean)
	var model: Node3D = (load(profile.model) as PackedScene).instantiate()
	model.name = "Bike"
	bike_lean.add_child(model)
	bike_model = model
	var meshes: Array = model.find_children("*", "MeshInstance3D", true, false)
	var ab := _bike_aabb(meshes, bike_lean)
	bike_rake = float(model.get_meta("rake", BIKE_RAKE))
	bike_steer_pv = model.get_node("Fork")
	bike_front_pv = model.get_node("Fork/FrontWheel")
	bike_rear_pv = model.get_node("RearWheel")
	var rf := float(model.get_meta("r_front", 0.3))
	var rr := float(model.get_meta("r_rear", 0.3))
	wheel_radius_m = rr
	var zf: float = bike_steer_pv.position.z + bike_front_pv.position.z
	var zr: float = bike_rear_pv.position.z
	var seat: Vector3 = (model.get_node("Seat") as Node3D).position
	bike_seat_y = seat.y
	bike_seat_z = seat.z
	body_aabb = ab
	center_of_mass = Vector3(0, 0.45, (zf + zr) * 0.5)
	# the rider's hands hold these (they turn with the bars)
	steering_pivot = bike_steer_pv
	bike_zr = zr
	bike_rear_axle_y = bike_rear_pv.position.y
	bike_zf = zf
	bike_rr = rr
	var rest := 0.14 - 0.02 * up_susp
	var stiff := 38.0 + 8.0 * up_susp
	# v43: the suspension sags under the bike's weight (Godot: force =
	# stiffness x compression x mass, shared by 4 rays -> sag = g / 4k).
	# Mount the rays so that, AT REST, each tyre just touches the road
	# (before, the bike sat ~10 cm deep in the asphalt).
	var sag := 9.8 / (4.0 * stiff)
	for spec in [["FL", 1, zf, rf], ["FR", -1, zf, rf], ["RL", 1, zr, rr], ["RR", -1, zr, rr]]:
		var w := VehicleWheel3D.new()
		w.name = spec[0]
		w.position = Vector3(spec[1] * 0.17, float(spec[3]) + rest - sag + BIKE_GROUND_FIX, spec[2])
		w.wheel_radius = float(spec[3])
		w.wheel_rest_length = rest
		w.suspension_travel = 0.18
		w.suspension_stiffness = stiff
		w.suspension_max_force = mass * 9.8 * 2.0
		w.damping_compression = 2.2
		w.damping_relaxation = 3.0
		w.wheel_roll_influence = 0.0
		w.wheel_friction_slip = base_grip
		var front: bool = spec[2] == zf
		w.use_as_steering = front
		w.use_as_traction = not front
		add_child(w)
		wheels.append(w)
		if not front:
			rear_wheels.append(w)

var bike_model: Node3D
var bike_rake := BIKE_RAKE
var bike_zr := -0.6
var bike_zf := 0.6
var bike_rr := 0.3
var bike_rear_axle_y := 0.3
const BIKE_GROUND_FIX := -0.042   # extra lift (m) measured in-game, see CHANGES_V43
# ------------------------------------------------------------ v43 wheelie --
## Real technique: roll at 10-60 km/h, hold WHEELIE (clutch pop / weight
## back) together with the throttle -> the front wheel lifts. Throttle keeps
## it up (more throttle = higher, past the balance point it loops so the
## game caps it), easing off brings it down, a touch of brake slams it down.
## While the front is up the bike barely steers.
var wheelie_in := false
var wheelie_a := 0.0          # pitch (rad) about the rear contact patch
var _wheelie_v := 0.0
var _ground_lift := 0.0
const WHEELIE_MAX := 0.72     # ~41 deg, just under the balance point
const WHEELIE_MIN_V := 2.8    # m/s (~10 km/h)
const WHEELIE_MAX_V := 33.0   # m/s (~120 km/h): wheelies stop working above

func wheelie_frac() -> float:
	return clampf(wheelie_a / WHEELIE_MAX, 0.0, 1.0)

## Model-space transform of the pitched bike (camera hood mount uses it).
## Pivot = rear axle, the rear tyre keeps its contact patch.
func bike_pitch_xf() -> Transform3D:
	var pv := Vector3(0, bike_rear_axle_y, bike_zr)   # about the rear axle: rear tyre stays planted
	return Transform3D(Basis(Vector3.RIGHT, -wheelie_a), pv) * Transform3D(Basis(), -pv)

func _wheelie_step(dt: float) -> void:
	var rear_down := false
	for w in rear_wheels:
		if w.is_in_contact(): rear_down = true
	var v := forward_speed
	var lift := wheelie_in and rear_down and engine_on_ok() and v > WHEELIE_MIN_V and v < WHEELIE_MAX_V and throttle > 0.25
	var target := 0.0
	if lift:
		target = WHEELIE_MAX * clampf((throttle - 0.25) / 0.75, 0.0, 1.0) * clampf((v - WHEELIE_MIN_V) / 3.0, 0.3, 1.0)
	var k := 26.0 if lift else 34.0
	if brake_in > 0.2: k = 90.0; target = 0.0
	_wheelie_v += (k * (target - wheelie_a) - 7.0 * _wheelie_v) * dt
	wheelie_a += _wheelie_v * dt
	if wheelie_a < 0.0:
		wheelie_a = 0.0
		_wheelie_v = -_wheelie_v * 0.15 if _wheelie_v < -1.5 else 0.0   # small bounce on the fork
	if wheelie_a > WHEELIE_MAX:
		wheelie_a = WHEELIE_MAX
		_wheelie_v = minf(_wheelie_v, 0.0)
	var holder := get_node_or_null("Model") as Node3D
	if holder:
		holder.transform = bike_pitch_xf()
		if is_player:
			# v43: under hard throttle the rear spring squats and the (rigid)
			# baked tyre would sink into the asphalt -> lift the visual bike
			# so the rear tyre always sits ON the road surface
			var up := global_transform.basis.y.normalized()
			var ax := bike_rear_pv.global_position
			var q := PhysicsRayQueryParameters3D.create(ax + up * 0.4, ax - up * 1.2, 1)
			q.exclude = [get_rid()]
			var hit := get_world_3d().direct_space_state.intersect_ray(q)
			var want := 0.0
			if not hit.is_empty():
				var gap_raw: float = (ax - hit.position).dot(up) - bike_rear_axle_y   # holder was just reset: no lift in ax
				want = clampf(-gap_raw, 0.0, 0.12)
			_ground_lift = lerpf(_ground_lift, want, 1.0 - exp(-25.0 * dt))
			holder.transform.origin += Vector3.UP * _ground_lift
	# weight on the rear: front tyre unloaded -> almost no steering grip
	var f := wheelie_frac()
	for w in wheels:
		if w.use_as_steering:
			w.wheel_friction_slip *= lerpf(1.0, 0.15, f)

func engine_on_ok() -> bool:
	return engine_on
const BIKE_PLATE := Vector2(0.18, 0.09)   # Egyptian motorcycle plate, rear only

## Lamp lens triangles of the baked bike glow (head white, tail red); the
## light sources sit inside their lens and are parented to the part the
## lamp is on (bar-mounted headlamps turn with the bars).
func _build_bike_lights() -> void:
	var m := bike_model
	var tex := bool(profile.get("lamp_tex", false))
	for mi in m.find_children("Lamp*", "MeshInstance3D", true, false):
		var lm: MeshInstance3D = mi
		var head := String(lm.name).begins_with("LampHead")
		for si in lm.mesh.get_surface_count():
			var src := lm.get_active_material(si)
			var d: BaseMaterial3D = src.duplicate() if src is BaseMaterial3D else StandardMaterial3D.new()
			d.emission_enabled = true
			d.emission = Color(1, 0.97, 0.9) if head else Color(1, 0.04, 0.02)
			d.emission_energy_multiplier = 0.0
			if tex and d.albedo_texture:
				d.emission_texture = d.albedo_texture
				d.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
			elif not head:
				d.albedo_color = Color(0.45, 0.03, 0.02)
			lm.set_surface_override_material(si, d)
			(head_mats if head else tail_mats).append(d)
	var fork_head := bool(m.get_meta("head_in_fork", false))
	_halo_head_mat = _halo_material(Color(1.0, 0.95, 0.85, 0.0))
	_halo_tail_mat = _halo_material(Color(1.0, 0.06, 0.03, 0.0))
	var heads: Array = m.get_meta("head_lens", [])
	var tails: Array = m.get_meta("tail_lens", [])
	if heads.is_empty(): heads = [[Vector3(0, ab_y(0.7), body_aabb.end.z - 0.05), Vector3(0.1, 0.08, 0.05)]]
	if tails.is_empty(): tails = [[Vector3(0, ab_y(0.6), body_aabb.position.z + 0.05), Vector3(0.1, 0.05, 0.05)]]
	var hpar: Node3D = bike_steer_pv if fork_head else m
	for L in heads:
		var p: Vector3 = L[0]
		var sz: Vector3 = L[1]
		var lp := p - (bike_steer_pv.position if fork_head else Vector3.ZERO)
		var hl := SpotLight3D.new()
		hl.position = lp
		hl.rotation_degrees = Vector3(-4, 180, 0)
		hl.spot_range = 50.0
		hl.spot_angle = 26.0
		hl.spot_attenuation = 0.8
		hl.spot_angle_attenuation = 1.6
		hl.light_energy = 0.0
		hl.light_color = Color(1, 0.96, 0.85)
		hl.light_cull_mask = 1   # lights the road, not the bike's own nose
		hl.shadow_enabled = false
		hpar.add_child(hl)
		head_lights.append(hl)
		var halo := _halo(lp, clampf(maxf(sz.x, sz.y) * 1.6, 0.12, 0.3), _halo_head_mat)
		halo.reparent(hpar, false)
		head_halos.append(halo)
		var bm := _beam(lp + Vector3(0, 0, 0.02))
		bm.reparent(hpar, false)
		head_beams.append(bm)
	for L in tails:
		var p: Vector3 = L[0]
		var sz: Vector3 = L[1]
		var bl := OmniLight3D.new()
		bl.position = p + Vector3(0, -0.1, -0.3)
		bl.omni_range = 2.2
		bl.light_cull_mask = 1
		bl.omni_attenuation = 1.4
		bl.light_color = Color(1, 0.05, 0.02)
		bl.light_energy = 0.0
		m.add_child(bl)
		brake_lights.append(bl)
		var th := _halo(p, clampf(maxf(sz.x, sz.y) * 1.4, 0.1, 0.24), _halo_tail_mat)
		th.reparent(m, false)
		tail_halos.append(th)
	# indicators flash at the outer edge of the head / tail lenses
	var hb := _lens_box(heads)
	var tb := _lens_box(tails)
	for k in 4:
		var front := k < 2
		var sx := 1.0 if k % 2 == 0 else -1.0
		var b := hb if front else tb
		var p := Vector3(sx * maxf(absf(b.position.x), absf(b.end.x)), b.get_center().y, b.end.z if front else b.position.z)
		var par: Node3D = hpar if front else m
		if front and fork_head: p -= bike_steer_pv.position
		var il := OmniLight3D.new()
		il.position = p + Vector3(0, -0.05, 0.3 if front else -0.3)
		il.omni_range = 1.6
		il.light_cull_mask = 1
		il.light_color = Color(1, 0.55, 0.05)
		il.light_energy = 0.0
		par.add_child(il)
		ind_lights.append(il)
		var im := _halo_material(Color(1.0, 0.5, 0.04, 0.0))
		_halo_ind_mats.append(im)
		var ih := _halo(p, 0.14, im)
		ih.reparent(par, false)
		ind_halos.append(ih)
	reverse_light = OmniLight3D.new()
	reverse_light.position = tb.get_center() + Vector3(0, 0, -0.3)
	reverse_light.omni_range = 2.0
	reverse_light.light_energy = 0.0
	m.add_child(reverse_light)

func ab_y(f: float) -> float:
	return body_aabb.position.y + body_aabb.size.y * f

func _lens_box(lens: Array) -> AABB:
	var b := AABB()
	for k in lens.size():
		var L: Array = lens[k]
		var lb := AABB(L[0] - L[1] * 0.5, L[1])
		b = lb if k == 0 else b.merge(lb)
	return b

## One rear plate on the bracket measured by the bake, sized like a real
## motorcycle plate; flush on scooters, on a short black hanger on sport bikes.
func _build_bike_plate() -> void:
	var mk := bike_model.get_node_or_null("Plate") as Node3D
	if mk == null:
		return
	var pd: Dictionary = Save.plate() if is_player else {"num": str(randi_range(1, 9999)), "let": "سيف"}
	plate_num = String(pd.num)
	plate_let = String(pd.let)
	var q := QuadMesh.new()
	q.size = BIKE_PLATE
	var p := MeshInstance3D.new()
	p.name = "PlateRear"
	p.mesh = q
	p.material_override = PlateMaker.material(plate_num, plate_let)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.layers = CAR_LAYER
	var br := float(mk.get_meta("bracket", 0.0))
	p.position = mk.position
	p.rotation = Vector3(0.18 if br > 0.0 else 0.0, PI, 0)
	bike_model.add_child(p)
	var back := MeshInstance3D.new()
	var bb := BoxMesh.new()
	bb.size = Vector3(BIKE_PLATE.x + 0.006, BIKE_PLATE.y + 0.006, 0.005)
	back.mesh = bb
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.05, 0.05, 0.055)
	bmat.metallic = 0.5
	bmat.roughness = 0.5
	back.material_override = bmat
	back.position = Vector3(0, 0, -0.003)
	back.layers = CAR_LAYER
	p.add_child(back)
	if br > 0.0:
		# hanger from the tail down to the top of the plate
		var h := MeshInstance3D.new()
		var hb := BoxMesh.new()
		hb.size = Vector3(0.05, br, 0.012)
		h.mesh = hb
		h.material_override = bmat
		h.position = Vector3(0, BIKE_PLATE.y * 0.5 + br * 0.5 - 0.01, -0.006)
		h.layers = CAR_LAYER
		p.add_child(h)

## Spin both wheels, turn fork + front wheel on the rake axis, lean into turns.
func _bike_anim(dt: float) -> void:
	if bike_lean == null: return
	_bike_spin = fmod(_bike_spin + forward_speed / maxf(wheel_radius_m, 0.1) * dt, TAU)
	bike_front_pv.transform.basis = Basis(Vector3.RIGHT, _bike_spin)
	bike_rear_pv.transform.basis = Basis(Vector3.RIGHT, _bike_spin)
	var axis := Vector3(0, cos(bike_rake), -sin(bike_rake))
	bike_steer_pv.transform.basis = Basis(axis, steering)
	_wheelie_step(dt)
	var yaw_rate := angular_velocity.dot(global_transform.basis.y)
	# v57: the body itself rolls ~10-20 deg into a corner; the Lean node now
	# only adds what the physics body is missing to reach the natural total
	# (capped at ~32 deg -- the old 40 deg peg made pegs scrape at 25 km/h).
	var total := clampf(atan(yaw_rate * absf(forward_speed) / 9.8), -0.56, 0.56)
	var body_roll := asin(clampf(global_transform.basis.x.y, -1.0, 1.0))
	var want := clampf(total - body_roll, -0.5, 0.5)
	_bike_lean_a = lerpf(_bike_lean_a, want, 1.0 - exp(-5.0 * dt))
	bike_lean.transform.basis = Basis(Vector3.FORWARD, _bike_lean_a)


## v46: slide the microbus door. It first steps out of the body (like the
## real HiAce roller track), then rolls back along the side. Returns the
## time the move takes.
func set_door(open: bool) -> float:
	if slide_door == null:
		return 0.0
	if not open and door_lock > 0:
		return 0.0   # somebody is hanging on the door step -- it stays open
	var want := 1.0 if open else 0.0
	if is_equal_approx(door_open, want) and (_door_tw == null or not _door_tw.is_running()):
		return 0.0
	if _door_tw and _door_tw.is_running():
		_door_tw.kill()
	var dur := 1.1 * absf(want - door_open) + 0.05
	_door_tw = create_tween()
	_door_tw.tween_method(_door_pose, door_open, want, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	door_moved.emit(open)
	return dur

func _door_pose(t: float) -> void:
	door_open = t
	# 0..0.2: out 7.5 cm  •  0.2..1: back DOOR_TRAVEL (stays outside the body)
	var out := clampf(t / 0.2, 0.0, 1.0)
	var back := clampf((t - 0.2) / 0.8, 0.0, 1.0)
	slide_door.position = Vector3(-0.075 * out, 0.0, -DOOR_TRAVEL * back)
