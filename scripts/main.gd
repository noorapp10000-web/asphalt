extends Node3D
## Parking Master — Open City Edition. Game flow, environment, cameras,
## HUD + multitouch controls, garage, career missions, settings, pause.

const WheelUI := preload("res://scripts/wheel_ui.gd")
const EngineAudio := preload("res://scripts/engine_audio.gd")
const CityScript := preload("res://scripts/city.gd")
const SkidScript := preload("res://scripts/skids.gd")
const MapView := preload("res://scripts/map_view.gd")
const WorldData := preload("res://scripts/world_data.gd")
const Sfx := preload("res://scripts/sfx.gd")
const GaugeUI := preload("res://scripts/gauge.gd")
const People := preload("res://scripts/people.gd")
const WalkerScript := preload("res://scripts/walker.gd")
const FuelSeq := preload("res://scripts/fuel_seq.gd")
const CarDoorScript := preload("res://scripts/car_door.gd")
const MicroLine := preload("res://scripts/micro_line.gd")
var micro_line: MicroLine   # v46: riders, sliding door and voices of the microbus line
const MicroRoute := preload("res://scripts/micro_route.gd")
var micro_route: MicroRoute # v53: the long line, kerbside riders, rival microbuses
var _job_route := PackedVector3Array()   # v53: job route (minimap only)
var _job_route_t := 0.0
var _job_route_tgt := Vector3.INF
const TEX_LOGO := preload("res://assets/ui/asphalt/logo.png")
const TEX_MENU := preload("res://assets/ui/asphalt/menu_bg.jpg")
const CARD_SHADER := preload("res://shaders/ui_card.gdshader")
const PATTERN := preload("res://assets/ui/asphalt/pattern.jpg")
const GOLD := Color(0.86, 0.69, 0.38)
const TEAL := Color(0.12, 0.52, 0.53)
const INK := Color(0.035, 0.04, 0.06)
const GARAGE_DISC_TOP := 0.16
## Traffic uses the lighter models of the line-up.
const SteerBar := preload("res://scripts/steer_bar.gd")
## v51: realistic photo emblem per round HUD button (assets/ui/controls/v51)
const V51_PHOTO := {"map": "map", "pause": "pause", "cam": "cam", "lights": "lights", "mirrors": "mirror", "media": "music", "hazard": "hazard", "ind_l": "left", "ind_r": "right", "left": "left", "right": "right", "door": "door", "wheelie": "wheelie"}
const TRAFFIC_IDS := ["corolla", "fusion", "c8", "mustang", "gtr35", "corolla"]
## v50: busy Cairo-style mix -- microbuses and motorbikes in the traffic too
const TRAFFIC_MIX := ["corolla", "sonic", "hiace", "fusion", "vespa", "corolla", "hiace", "mt07", "c8", "sonic", "mustang", "hiace", "cbr600", "gtr35", "vespa", "corolla"]

enum Mode { MENU, FREE, MISSION, GARAGE }
var mode := Mode.MENU

var city: CityScript
var player: Car
var traffic: Array[Car] = []
# v27: people — pedestrians, the player on foot, the seated driver
var people: Node3D
var walker: CharacterBody3D
var on_foot := false
var _fuel_seq: RefCounted
var driver_body: Node3D
var _grips: Array = []
var _entering := false
var _exiting := false
var _car_door
var _char_idx := 0
var _char_vp: SubViewport
var _char_preview: Node3D
var _char_name_lbl: Label
var cam: Camera3D
var map_cam: Camera3D
var minimap: Control
const MinimapScript := preload("res://scripts/minimap.gd")
var _map_tick := 0
var sun: DirectionalLight3D
var env: Environment
var sky_mat: ShaderMaterial
var rain: CPUParticles3D
var audio: AudioStreamPlayer
var font: FontFile
var theme_ui: Theme
var f_title: FontFile
var f_num: FontFile
var f_sub: FontFile
var sfx: Sfx
var g_speed: Control
var g_rpm: Control
var g_fuel: Control
var garage_room: Node3D
var garage_turntable: Node3D
var garage_tab := ""
var _garage_msg := ""
var _engine_busy := false
var _intro_on := false

var time_of_day := 16.5
var time_speed := 24.0 / 900.0   # a full day every 15 real minutes
var raining := false
var cam_mode := 0
var cam_yaw_off := 0.0
var cam_pitch_off := 0.0
var _cam_smooth_pos := Vector3.ZERO
# v21 camera rig state
var _cam_yaw_s := 0.0        # smoothed heading the chase rigs follow
var _cam_h_s := 0.0          # smoothed rig height
var _cam_dist_s := 0.0       # smoothed boom length (springs in after a wall hit)
var _cam_look_s := Vector3.ZERO
var _cam_vel_prev := Vector3.ZERO
var _cam_g := Vector2.ZERO   # smoothed lateral/longitudinal g (cockpit sway)
var _cam_orbit := 0.0
var _cam_lift := 0.0
var _cam_snap := true
var orbit_yaw := PI * 0.75     # 360° cam angle around the car (kept until the player moves it)
var orbit_pitch := 0.32
var _look_t := 0.0           # seconds left before free-look recentres
const CAM_COUNT := 6

# UI
var ui_root: Control
var hud: Control
var menu_layer: Control
var lbl_speed: Label
var lbl_gear: Label
var lbl_money: Label
var lbl_info: Label
var lbl_toast: Label
var bar_rpm: ProgressBar
var bar_fuel: ProgressBar
var bar_dmg: ProgressBar
var ctx_btn: Button
var mission_panel: PanelContainer
## v25: Doctor-Driving style rear-view mirrors (button toggles L / centre / R)
var mirrors_on := false
var hud_mirrors: Array = []   # {frame, vp, cam, side}
var lbl_mission: Label
var touch := {}          # name -> {rect, node, pressed}
var touch_owner := {}    # touch index -> name
var wheel_start_angle := 0.0
var wheel_angle := 0.0
var key_steer := 0.0
var _toast_t := 0.0

# mission
var levels: Array = []
var cur_level := -1
var m_time := 0.0
var m_hits := 0
var m_hold := 0.0
var m_done := false
var target_marker: MeshInstance3D
var target_mat: StandardMaterial3D
var _ctx := ""

# city jobs (taxi / delivery)
var job := {}
var job_marker: MeshInstance3D
var job_label: Label3D
var lbl_job: Label
## v34: the main-menu mode the player picked ("" | taxi | delivery)
var city_mode := ""
var _job_wait := 0.0

# garage
var garage_car: Car
var garage_sel := ""
var garage_panel: Control
var garage_yaw := 0.0

# map + GPS
var map_view: Control
var has_waypoint := false
var waypoint := Vector3.ZERO
var gps_route := PackedVector3Array()
var gps_mesh: MeshInstance3D
var gps_beacon: MeshInstance3D
var lbl_gps: Label
var _gps_t := 0.0

# test automation (--shot=path --mode=free|menu|garage|mission --t=seconds --drive)
var _shot_path := ""
var _shot_mode := ""
var _shot_t := 5.0
var _shot_drive := false
var _shot_walk := false
var _shot_walk_run := false
var _shot_char := ""
var _shot_view := ""
var _shot_look := ""   # v42 test: --look=skin,hair,outfit,cloth
var joy_vec := Vector2.ZERO
const JoystickUI := preload("res://scripts/joystick_ui.gd")
const FOOT_KEYS := ["joy", "run", "foot_l", "foot_r"]
var _shot_steer := 0.0
var _shot_selector := "D"
var _elapsed := 0.0
var _safe_xf := Transform3D()   # v49: last spot the player stood on the road
var _safe_t := 0.0

func tr2(en: String, ar: String) -> String:
	return Save.t(en, ar)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input()
	_parse_args()
	font = load("res://assets/fonts/Cairo.ttf")
	_build_theme()
	_build_environment()
	var q0 := int(Save.setting("quality"))
	# v26: detailed car bodies only up close (they cost 20-50 draw calls each);
	# the baked one-draw stand-in is now fine enough to take over at ~10 m.
	# v50: swap far away (22 m+) so the colour/shape change is never noticed
	Car.hlod_near = [22.0, 26.0, 32.0, 40.0][q0]
	if Save.low_end():
		Car.hlod_near = minf(Car.hlod_near, 13.0)
	CityScript.lamp_budget = [2, 6, 8, 12][q0]
	# v17: load the pre-baked city (instant); fall back to live generation
	# when the bake is missing or "--live-city" is passed.
	if ResourceLoader.exists(CityScript.BAKED_PATH) and not "--live-city" in OS.get_cmdline_user_args():
		city = (load(CityScript.BAKED_PATH) as PackedScene).instantiate()
	else:
		city = CityScript.new()
	city.name = "City"
	add_child(city)
	cam = Camera3D.new()
	cam.fov = 68
	cam.far = 1400
	add_child(cam)
	cam.make_current()
	audio = EngineAudio.new()
	audio._base_db = linear_to_db(float(Save.setting("vol")) * 0.6 + 0.001) - 6.0
	add_child(audio)
	sfx = Sfx.new()
	sfx.name = "Sfx"
	sfx.master = float(Save.setting("vol"))
	add_child(sfx)
	_build_rain()
	_build_levels()
	_build_target_marker()
	_build_job_marker()
	var sk := SkidScript.new()
	sk.name = "Skids"
	add_child(sk)
	Car.skids = sk
	_build_ui()
	_build_gps()
	_build_garage_room()
	_add_two_way_paths()
	_spawn_traffic(14 if Save.low_end() else [44, 60, 76, 92][int(Save.setting("quality"))])
	_build_people()
	_scale_visibility()
	_merge_city_multimeshes()
	_apply_parked_hlod()
	_apply_quality()
	if _shot_mode == "" or _shot_mode == "intro":
		_show_intro()
	else:
		_show_main_menu()
	for fa in city.fuel_areas:
		fa.body_entered.connect(func(b): if b == player: _ctx_set("fuel"))
		fa.body_exited.connect(func(b): if b == player: _ctx_set(""))
	for ga in city.garage_areas:
		ga.body_entered.connect(func(b): if b == player: _ctx_set("garage"))
		ga.body_exited.connect(func(b): if b == player: _ctx_set(""))
	city.lot_area.body_entered.connect(func(b): if b == player and mode == Mode.FREE: _ctx_set("lot"))
	city.lot_area.body_exited.connect(func(b): if b == player and _ctx == "lot": _ctx_set(""))
	get_viewport().size_changed.connect(_layout_hud)
	match _shot_mode:
		"free": start_free_roam()
		"mission": start_mission(2)
		"garage": open_garage()
		"credits": _show_credits()
		"menu": _show_main_menu()
		"chars": _show_characters()
		"settings": _show_settings()
		"career": _show_career()
		"pause":
			start_free_roam()
			_show_pause()
		"night":
			time_of_day = 21.5
			start_free_roam()
		"rain":
			raining = true
			start_free_roam()
		"seat":
			Save.data["character"] = _shot_char if _shot_char != "" else "m01"
			start_free_roam()
			_seat_driver()
		"onfoot":
			Save.data["character"] = _shot_char if _shot_char != "" else "m01"
			start_free_roam()
			_seat_driver()
			call_deferred("_exit_car_shot")
		"cockpit":
			start_free_roam()
			cam_mode = 3
		"cam0", "cam1", "cam2", "cam3", "cam4", "cam5":
			# v43 test: free roam in a given camera rig
			start_free_roam()
			cam_mode = int(_shot_mode.substr(3))
		"media":
			start_free_roam()
			cam_mode = 3
			Media.play_radio()
			_toggle_media_panel.call_deferred()
		"jobs":
			_start_city_mode("taxi")
		"micro":
			_start_micro_mode()
		"microstop":
			# v46 test: riders on board, then a full stop (door, walkers, voices)
			_start_micro_mode()
			_micro_test.call_deferred()
		"delivery":
			_start_city_mode("delivery")
		"map":
			start_free_roam()
			_set_waypoint(Vector3(-40, 0, -42))
			_open_map()
		"gps":
			start_free_roam()
			_set_waypoint(Vector3(-300, 0, -40))
		"mapgen":
			_make_map_image()
		"career": _show_career()
		"settings": _show_settings()
		"pause":
			start_free_roam()
			_show_pause()
		"controls":
			start_free_roam()
			player.indicator = -1
			player.engine_on = false
		"tp":
			start_free_roam()
			_set_waypoint(Vector3(-40, 0, -42))
			_teleport_to(waypoint)
	if _shot_cam >= 0:
		cam_mode = _shot_cam

var _shot_wheelie := false
var _shot_cam := -1   # v46 test: force a camera rig
var _flycam: Array = []   # v47 test: fixed camera [pos, look]
var _nohud := false      # v47 test: hide the HUD for screenshots

func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="): _shot_path = a.substr(7)
		elif a.begins_with("--mode="): _shot_mode = a.substr(7)
		elif a.begins_with("--t="): _shot_t = float(a.substr(4))
		elif a == "--drive": _shot_drive = true
		elif a == "--wheelie": _shot_wheelie = true
		elif a == "--walk": _shot_walk = true
		elif a == "--run": _shot_walk_run = true
		elif a.begins_with("--char="): _shot_char = a.substr(7)
		elif a.begins_with("--view="): _shot_view = a.substr(7)
		elif a.begins_with("--look="): _shot_look = a.substr(7)
		elif a.begins_with("--car=") and a.substr(6).is_valid_int(): Save.data["selected"] = Save.CARS.keys()[int(a.substr(6)) % Save.CARS.size()]
		elif a.begins_with("--steer="): _shot_steer = float(a.substr(8))
		elif a.begins_with("--cam="): _shot_cam = int(a.substr(6))
		elif a.begins_with("--flycam="):
			var fv := a.substr(9).split(",")
			if fv.size() == 6:
				_flycam = [Vector3(float(fv[0]), float(fv[1]), float(fv[2])), Vector3(float(fv[3]), float(fv[4]), float(fv[5]))]
		elif a == "--nohud": _nohud = true
		elif a.begins_with("--selector="): _shot_selector = a.substr(11)
		elif a.begins_with("--car="):
			var cid := a.substr(6)
			if not cid in Save.data.owned: Save.data.owned.append(cid)
			Save.data.selected = cid

func _setup_input() -> void:
	var map := {
		"throttle": [KEY_W, KEY_UP], "brake": [KEY_S, KEY_DOWN], "left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT],
		"handbrake": [KEY_SPACE], "camera": [KEY_C], "lights": [KEY_L], "horn": [KEY_H], "reset": [KEY_R],
		"pause": [KEY_ESCAPE], "shift_up": [KEY_E], "shift_down": [KEY_Q], "auto": [KEY_M], "action": [KEY_F, KEY_ENTER],
		"ind_l": [KEY_Z], "ind_r": [KEY_X], "hazard": [KEY_G], "engine": [KEY_I], "jobs": [KEY_J], "tcs": [KEY_T],
		"map": [KEY_N, KEY_TAB], "wheelie": [KEY_V],
	}
	for act in map.keys():
		if not InputMap.has_action(act):
			InputMap.add_action(act)
		for k in map[act]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(act, ev)

# ------------------------------------------------------------ environment --
func _build_environment() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	var sky := Sky.new()
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/sky.gdshader")
	sky.sky_material = sky_mat
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 6.0
	env.fog_enabled = true
	env.fog_density = 0.0025
	env.fog_aerial_perspective = 0.4
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_hdr_threshold = 1.2
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.08
	env.adjustment_contrast = 1.05
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.shadow_bias = 0.04
	add_child(sun)

func _update_daylight() -> void:
	var t := time_of_day
	var day := clampf(sin((t - 6.0) / 12.0 * PI), -1.0, 1.0)   # 1 at noon, <0 at night
	var dayf := clampf(day * 1.6 + 0.15, 0.0, 1.0)
	var dusk := clampf(1.0 - absf(day) * 3.0, 0.0, 1.0)
	sun.rotation = Vector3(-maxf(day, 0.08) * PI * 0.45 - 0.08, (t / 24.0) * TAU + 0.6, 0)
	sun.light_energy = lerpf(0.06, 1.35, dayf) * (0.55 if raining else 1.0)
	sun.light_color = Color(1, 0.62, 0.38).lerp(Color(1, 0.97, 0.92), clampf(day * 2.0, 0.0, 1.0))
	if day < 0.0:
		sun.light_color = Color(0.55, 0.65, 0.95)
	var top := Color(0.04, 0.06, 0.14).lerp(Color(0.28, 0.5, 0.86), dayf)
	var hor := Color(0.12, 0.13, 0.2).lerp(Color(0.68, 0.78, 0.9), dayf).lerp(Color(1, 0.55, 0.3), dusk * 0.6)
	if raining:
		top = top.lerp(Color(0.35, 0.38, 0.42) * maxf(dayf, 0.15), 0.8)
		hor = hor.lerp(Color(0.5, 0.52, 0.55) * maxf(dayf, 0.15), 0.8)
	sky_mat.set_shader_parameter("top_col", top)
	sky_mat.set_shader_parameter("hor_col", hor)
	sky_mat.set_shader_parameter("ground_col", hor.darkened(0.55))
	var cloud_c := Color(0.16, 0.18, 0.24).lerp(Color(1, 1, 1), dayf).lerp(Color(1, 0.62, 0.42), dusk * 0.7)
	if raining:
		cloud_c = cloud_c.darkened(0.45)
	sky_mat.set_shader_parameter("cloud_col", cloud_c)
	sky_mat.set_shader_parameter("cloud_cover", 0.92 if raining else 0.42)
	sky_mat.set_shader_parameter("night", clampf(1.0 - dayf * 1.6, 0.0, 1.0))
	if sky_mat.get_shader_parameter("cloud_noise") == null and city:
		sky_mat.set_shader_parameter("cloud_noise", city.cloud_texture())
	env.ambient_light_energy = lerpf(0.9, 1.0, dayf)   # visibility floor at night
	env.ambient_light_sky_contribution = lerpf(0.25, 1.0, dayf)
	env.ambient_light_color = Color(0.38, 0.43, 0.6)
	env.fog_light_color = hor
	env.fog_density = 0.008 if raining else _fog_base
	var night := clampf(1.0 - dayf * 1.4, 0.0, 1.0)
	city.set_night(night)
	city.set_wet(raining)
	var grip := 0.78 if raining else 1.0
	if player:
		player.grip_mult = grip
		if night > 0.6 and not player.lights_on and mode != Mode.GARAGE and _elapsed < 1.0:
			player.lights_on = true
	for c in traffic:
		c.lights_on = night > 0.4
		c.grip_mult = grip

func _build_rain() -> void:
	rain = CPUParticles3D.new()
	rain.amount = 300 if Save.low_end() else 700
	rain.lifetime = 0.9
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(18, 0.5, 18)
	rain.direction = Vector3(0.05, -1, 0)
	rain.spread = 3
	rain.initial_velocity_min = 22
	rain.initial_velocity_max = 28
	rain.gravity = Vector3(0, -9.8, 0)
	var m := BoxMesh.new()
	m.size = Vector3(0.015, 0.5, 0.015)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.8, 0.85, 0.95, 0.45)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material = mat
	rain.mesh = m
	rain.emitting = false
	add_child(rain)

# ---------------------------------------------------------------- spawning --
func spawn_player(xf: Transform3D) -> void:
	_cam_snap = true
	if player and is_instance_valid(player):
		player.queue_free()
	var id := String(Save.data.selected)
	player = Car.new()
	player.name = "Player"
	player.setup(id, Save.car_cfg(id), true)
	add_child(player)
	player.global_transform = xf
	player.select_range(_shot_selector)
	player.auto_gear = true
	player.steer_sens = float(Save.setting("sens"))
	player.crashed.connect(_on_player_crash)
	_set_on_foot(false)
	_seat_driver()
	player.tcs_on = bool(Save.setting("tcs"))
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	audio.car = player
	sfx.set_car(player)
	var dd := sin((time_of_day - 6.0) / 12.0 * PI)
	player.lights_on = dd < 0.1 or raining
	_cam_smooth_pos = xf.origin + xf.basis.z * -7.0 + Vector3.UP * 3.0

func _spawn_traffic(count: int) -> void:
	var ids: Array = TRAFFIC_MIX
	# v56: weak phones recycle a small pool of light models -- every repeat
	# reuses the cached mesh/shaders instead of loading another supercar.
	if Save.low_end():
		ids = ["corolla", "fusion", "hiace", "vespa", "sonic", "corolla", "fusion", "hiace"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for k in count:
		var np := city.traffic_paths.size()
		var pi := (k * 7 + 3) % np
		var path: PackedVector3Array = city.traffic_paths[pi]
		var c := Car.new()
		var id: String = ids[k % ids.size()]
		c.setup(id, {"paint": rng.randi() % Save.PAINTS.size()}, false)
		_assign_path(c, pi)
		c.ai_lane = rng.randi() % 2
		c.ai_index = (rng.randi() % path.size() + (k / np) * (path.size() / 2)) % path.size()
		# never spawn two vehicles on top of each other (loops share lanes)
		for tries in path.size():
			var ok := true
			for o in traffic:
				if o.global_position.distance_to(path[c.ai_index]) < 14.0:
					ok = false
					break
			if ok:
				break
			c.ai_index = (c.ai_index + 3) % path.size()
		_tune_driver(c, rng)
		c.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(c)
		_place_on_path(c, c.ai_index)
		traffic.append(c)
		_seat_ai_driver(c, k)

## v52: Cairo mix of drivers -- slow, normal and fast cars, hurried microbuses,
## racing bikes that weave between cars and calm riders in the middle of the lane.
func _tune_driver(c: Car, rng: RandomNumberGenerator) -> void:
	for m in ["aggr", "runs_red"]:
		if c.has_meta(m): c.remove_meta(m)
	if c.is_bike:
		c.ai_bike_calm = rng.randf() < 0.45
		if c.ai_bike_calm:
			c.ai_target_kmh = rng.randf_range(36, 55)
			c.ai_lat_home = rng.randf_range(-0.25, 0.25)
		else:
			c.ai_target_kmh = rng.randf_range(72, 100)
			c.ai_lat_home = rng.randf_range(-0.6, 0.6)
			c.set_meta("aggr", true)
			if rng.randf() < 0.1: c.set_meta("runs_red", true)
	elif bool(c.profile.get("van", false)):
		c.ai_target_kmh = rng.randf_range(55, 82)
		if rng.randf() < 0.7: c.set_meta("aggr", true)   # microbus drivers: always in a hurry
		if rng.randf() < 0.06: c.set_meta("runs_red", true)
	else:
		var r := rng.randf()
		if r < 0.25:
			c.ai_target_kmh = rng.randf_range(36, 50)      # slow / careful
		elif r < 0.75:
			c.ai_target_kmh = rng.randf_range(52, 68)
		else:
			c.ai_target_kmh = rng.randf_range(70, 90)      # fast
			c.set_meta("aggr", true)
	c.ai_lc_cd = rng.randf_range(2.0, 10.0)

func _assign_path(c: Car, pi: int) -> void:
	c.ai_path = city.traffic_paths[pi]
	c.ai_lanes = city.traffic_lanes[pi] if pi < city.traffic_lanes.size() else PackedVector2Array()

func _place_on_path(c: Car, idx: int) -> void:
	var path := c.ai_path
	var a := path[idx]
	var b := path[(idx + 1) % path.size()]
	var lv: Vector2 = c.ai_lanes[idx] if c.ai_lanes.size() == path.size() else Vector2.ZERO
	var lat: float = lv.x if c.ai_lane == 0 else lv.y
	if c.is_bike:
		lat += c.ai_lat_home
	var side := (b - a).normalized().cross(Vector3.UP)
	c.global_transform = Transform3D(Basis.looking_at(-(b - a).normalized(), Vector3.UP), a + side * lat + Vector3.UP * 0.6)
	c.linear_velocity = (b - a).normalized() * c.ai_target_kmh / 3.6 * 0.5
	c.angular_velocity = Vector3.ZERO
	c.ai_index = (idx + 1) % path.size()
	c.ai_stuck = 0.0
	c.ai_lat = lat
	c.ai_lat_goal = lat

static func _half_l(o: Car) -> float:
	if o.is_bike:
		return 1.05
	return clampf(o.body_aabb.size.z * 0.5, 1.9, 3.2)

static func _half_w(o: Car) -> float:
	if o.is_bike:
		return 0.4
	return clampf(o.body_aabb.size.x * 0.5, 0.85, 1.15)

## v50: every ~0.1 s each active vehicle learns who is ahead in its own lane
## (gap + speed). Cars keep a speed-dependent gap instead of ramming/climbing
## onto each other; bikes see only what is really in their thin line so they
## slip through between the lanes. Flipped / stuck vehicles get put back on
## their route out of the player's sight.
var _brain_t := 0.0
func _traffic_brain(dt: float) -> void:
	_brain_t += dt
	if _brain_t < 0.1 or player == null:
		return
	var step := _brain_t
	_brain_t = 0.0
	var pp := player.global_position
	var act: Array = []
	for c in traffic:
		if c.process_mode != Node.PROCESS_MODE_DISABLED and c.visible:
			act.append(c)
	var others: Array = act.duplicate()
	if is_instance_valid(player) and player.visible:
		others.append(player)
	var fut := {}
	for c in act:
		fut[c] = _future(c)
	for c in act:
		var cx: Transform3D = c.global_transform
		var f := cx.basis.z
		f.y = 0.0
		f = f.normalized()
		var r := f.cross(Vector3.UP)
		var hw_c := _half_w(c)
		var vc: float = maxf(c.linear_velocity.dot(f), 0.0)
		# lateral move still to do (lane change / weaving): look into both bands
		var shift: float = c.ai_lat_goal - c.ai_lat
		var best := 999.0
		var best_raw := 999.0
		var best_kmh := 0.0
		var best_bike := false
		var best_pl := false
		var cap := 999.0
		var hold := false
		var c_in_jn: bool = city.in_junction(cx.origin)
		if c_in_jn and c.speed_kmh < 4.0 and not c.has_meta("red_light"):
			c.ai_jn_wait += step
		else:
			c.ai_jn_wait = 0.0
		for o in others:
			if o == c:
				continue
			var d: Vector3 = o.global_position - cx.origin
			if absf(d.y) > 3.0:
				continue
			var along := d.dot(f)
			if along > 48.0 or along < -14.0:
				continue
			var of: Vector3 = o.global_transform.basis.z
			of.y = 0.0
			of = of.normalized()
			# oriented footprint of the other vehicle in OUR frame (a car
			# standing across our lane is 4-5 m wide for us, not 1.9 m)
			var hw_o := absf(of.dot(r)) * _half_l(o) + absf(of.dot(f)) * _half_w(o)
			var hl_o := absf(of.dot(f)) * _half_l(o) + absf(of.dot(r)) * _half_w(o)
			var lat := d.dot(r)
			var margin := 0.08 if (c.is_bike or o.is_bike) else 0.3
			var wsum := hw_c + hw_o + margin
			var in_now := absf(lat) < wsum
			var in_goal := absf(lat - shift) < wsum
			var vo: float = o.linear_velocity.length()
			if along > 0.0 and (in_now or in_goal):
				if along < best_raw:
					var lead_v: float = maxf(0.0, o.linear_velocity.dot(f)) * 3.6
					if of.dot(f) < -0.5:
						lead_v = 0.0   # oncoming in our lane: stop
					best_raw = along
					best = maxf(along - hl_o - _half_l(c), 0.0)
					best_kmh = lead_v
					best_bike = o.is_bike
					best_pl = o == player
				continue
			# moving sideways into someone who is beside / just behind us
			if absf(shift) > 0.3 and in_goal and not in_now and along > -7.0 and along <= 0.0:
				hold = true   # keep our line until it has passed
				if c.ai_lane_prev != c.ai_lane:
					c.ai_lane = c.ai_lane_prev   # abort the lane change
					c.ai_lc_cd = 2.0
				elif not c.is_bike:
					cap = minf(cap, maxf(0.0, vo * 3.6 - 8.0))   # forced merge: let it pass
			# --- crossing / turning traffic: compare the next ~32 m of both
			# routes; whoever reaches the shared spot first goes, the other waits
			if of.dot(f) > 0.92 or d.length() > 42.0:
				continue
			if o != player and o.has_meta("red_light") and vo < 3.0:
				continue   # waiting at its red light, will not move
			var fc: PackedVector2Array = fut[c]
			var fo: PackedVector2Array = fut[o] if fut.has(o) else _future(o)
			var thr := hw_c + maxf(_half_w(o), _half_l(o) * 0.6) + 0.6
			var thr2 := thr * thr
			var hit_i := -1
			var hit_j := -1
			for i in fc.size():
				var pc := fc[i]
				for j in fo.size():
					if pc.distance_squared_to(fo[j]) < thr2:
						hit_i = i
						hit_j = j
						break
				if hit_i >= 0:
					break
			if hit_i <= 0:
				continue   # no conflict, or already side by side (lead logic handles it)
			if hit_j > 0:
				# (a vehicle already standing on our route is always an obstacle)
				if c_in_jn and vc > 1.5 and not city.in_junction(o.global_position):
					continue   # already crossing: clear the box, the other one waits
				if c.ai_jn_wait > 2.5:
					continue   # standing in the box: creep out (breaks yield loops)
			var t := float(hit_i) * FUT_STEP
			var s := float(hit_j) * FUT_STEP
			# a stopped vehicle that is itself held up (queue / yielding) will
			# not take the spot -- do not wait for it (prevents gridlock)
			if vo < 1.5 and hit_j > 0:
				if o == player or float(o.ai_lead_gap) < s + 3.0:
					continue
			var tc := t / maxf(vc, 2.5)
			var to := s / maxf(vo, 2.5)
			if absf(tc - to) > 2.6:
				continue
			var yield_ := false
			if o == player:
				yield_ = tc > to - 1.0
			elif tc - to > 0.35:
				yield_ = true
			elif absf(tc - to) <= 0.35:
				yield_ = c.get_instance_id() > o.get_instance_id()
			if yield_:
				var g := maxf(0.0, t - _half_l(c) - 1.2)
				if g < best:
					best = g
					best_kmh = 0.0
					best_bike = o.is_bike
					best_pl = o == player
		c.ai_lead_gap = best
		c.ai_lead_kmh = best_kmh
		c.ai_lead_bike = best_bike
		c.ai_lead_player = best_pl
		c.ai_cap_kmh = cap
		c.ai_hold_lat = hold
		c.ai_lc_cd -= step
		if c.ai_lc_cd < 0.0:
			c.ai_lane_prev = c.ai_lane
		# --- Egyptian lane hopping on the avenues ---------------------------
		if c.ai_lc_cd <= 0.0 and absf(shift) < 0.3:
			_try_lane_change(c, others, f, r, hw_c, best, best_kmh)
		# recovery: flipped, climbed onto something, or wedged for long
		var up := cx.basis.y
		var bad := up.y < 0.55
		if c.speed_kmh < 2.0 and not c.has_meta("red_light") and not c.has_meta("ped_block") and best > 12.0:
			c.ai_stuck += step
		elif c.speed_kmh < 2.0 and not c.has_meta("red_light") and not c.has_meta("ped_block"):
			c.ai_stuck += step * (1.0 if c_in_jn else 0.25)   # wedged in a knot: reset (quicker inside a junction)
		elif not bad:
			c.ai_stuck = 0.0
		if bad:
			c.ai_stuck += step * 3.0
		if c.ai_stuck > 6.0 and (cx.origin.distance_to(pp) > 35.0 or (c.ai_stuck > 20.0 and cx.origin.distance_to(pp) > 18.0) or (cam and not cam.is_position_in_frustum(cx.origin) and cx.origin.distance_to(pp) > 12.0)):
			var idx: int = c.ai_index
			for tries in 12:
				var ok := true
				for o in others:
					if o != c and o.global_position.distance_to(c.ai_path[idx]) < 12.0:
						ok = false
						break
				if ok:
					break
				idx = (idx + 4) % c.ai_path.size()
			_place_on_path(c, idx)

const FUT_STEP := 4.0
const FUT_N := 9
## v52: where a vehicle will be over the next ~32 m (every 4 m, 2D), following
## its route + lane. The player (no route) is projected straight ahead.
func _future(c: Car) -> PackedVector2Array:
	var out := PackedVector2Array()
	var p := c.global_position
	var cur := Vector2(p.x, p.z)
	out.append(cur)
	if c.is_player or c.ai_path.is_empty():
		var v := Vector2(c.linear_velocity.x, c.linear_velocity.z)
		var dir := v.normalized() if v.length() > 0.5 else Vector2(c.global_transform.basis.z.x, c.global_transform.basis.z.z).normalized()
		var reach := clampf(v.length() * 2.5, 4.0, FUT_STEP * (FUT_N - 1))
		var k := 1
		while k < FUT_N and float(k) * FUT_STEP <= reach:
			out.append(cur + dir * FUT_STEP * k)
			k += 1
		return out
	var n := c.ai_path.size()
	var idx: int = c.ai_index
	var lanes_ok := c.ai_lanes.size() == n
	var left := FUT_STEP
	var walked := 0
	while out.size() < FUT_N and walked < 8:
		var a3 := c.ai_path[idx % n]
		var b3 := c.ai_path[(idx + 1) % n]
		var seg := Vector2(b3.x - a3.x, b3.z - a3.z)
		var lat := 0.0
		if c.is_bike:
			lat = c.ai_lat_goal
		elif lanes_ok:
			var lv: Vector2 = c.ai_lanes[idx % n]
			lat = lv.x if c.ai_lane == 0 else lv.y
		var side := Vector2(-seg.y, seg.x).normalized() if seg.length() > 0.01 else Vector2.ZERO
		var tgt := Vector2(a3.x, a3.z) + side * lat
		var dv := tgt - cur
		var L := dv.length()
		while L >= left and out.size() < FUT_N:
			cur += dv / L * left
			out.append(cur)
			dv = tgt - cur
			L = dv.length()
			left = FUT_STEP
		left -= L
		cur = tgt
		idx += 1
		walked += 1
	return out

## Change lane when the lane is slow (or just because -- it is Cairo), only if
## the target lane is really free ahead and behind (speed-aware gaps).
func _try_lane_change(c: Car, others: Array, f: Vector3, r: Vector3, hw_c: float, best: float, best_kmh: float) -> void:
	var n := c.ai_lanes.size()
	if n == 0 or n != c.ai_path.size():
		return
	var i0: int = c.ai_index % n
	var i1: int = (c.ai_index + 1) % n
	var l0: Vector2 = c.ai_lanes[i0]
	var l1: Vector2 = c.ai_lanes[i1]
	if absf(l0.y - l0.x) < 1.0 or absf(l1.y - l1.x) < 1.0:
		return   # one-lane street or merge zone
	if float(c.get_meta("near_jn", 999.0)) < 22.0 or c.has_meta("red_light") or absf(c.steer_in) > 0.25:
		return
	var aggr := c.has_meta("aggr")
	var slow_lead := best < 28.0 and best_kmh < c.ai_target_kmh - 8.0
	var whim := randf() < (0.02 if c.is_bike else (0.012 if aggr else 0.006))   # random hop every ~5-20 s
	if not slow_lead and not whim:
		return
	var nl := 1 - c.ai_lane
	var off: float = (l0.y if nl == 1 else l0.x) - c.ai_lat
	var vc: float = c.linear_velocity.length()
	var ahead_free := 999.0
	for o in others:
		if o == c:
			continue
		var d: Vector3 = o.global_position - c.global_position
		if absf(d.y) > 3.0:
			continue
		var along := d.dot(f)
		if along > 60.0 or along < -40.0:
			continue
		var lat := d.dot(r)
		if absf(lat - off) > hw_c + _half_w(o) + (0.25 if c.is_bike else 0.4):
			continue
		var vo: float = o.linear_velocity.dot(f)
		if along >= 0.0:
			if along < 7.0 + maxf(0.0, vc - vo) * 1.2:
				return
			ahead_free = minf(ahead_free, along)
		else:
			if -along < 7.0 + maxf(0.0, vo - vc) * 1.8:
				return
	if slow_lead and not whim and ahead_free < best + 6.0:
		return   # the other lane is no better
	c.ai_lane_prev = c.ai_lane
	c.ai_lane = nl
	c.ai_lc_cd = randf_range(3.0, 6.0) if aggr else randf_range(5.0, 11.0)

func _set_traffic_enabled(on: bool) -> void:
	for c in traffic:
		c.visible = on
		c.process_mode = Node.PROCESS_MODE_PAUSABLE if on else Node.PROCESS_MODE_DISABLED
		c.freeze = not on
		c.collision_layer = 2 if on else 0

# -------------------------------------------------------------- game modes --
func start_free_roam() -> void:
	mode = Mode.FREE
	city_mode = ""
	if micro_route:
		micro_route.clear()
	Bgm.stop()
	cur_level = -1
	_apply_quality()
	city.clear_mission_props()
	target_marker.visible = false
	_set_traffic_enabled(true)
	spawn_player(city.spawn_xform)
	_show_hud(true)
	mission_panel.visible = false

func start_mission(idx: int) -> void:
	_cancel_job()
	city_mode = ""
	Bgm.stop()
	if Car.skids: Car.skids.clear()
	mode = Mode.MISSION
	cur_level = idx
	var L: Dictionary = levels[idx]
	city.setup_mission(L.bay, L.occ, L.get("cones", false))
	_set_traffic_enabled(false)
	if L.has("time_of_day"):
		time_of_day = L.time_of_day
	raining = L.get("rain", false)
	var c: Vector3 = city.lot_center
	var start := Transform3D(Basis(Vector3.UP, L.get("yaw", PI * 0.5)), c + L.start + Vector3.UP * 0.5)
	spawn_player(start)
	var bay: Transform3D = city.bays[L.bay]
	target_marker.global_transform = Transform3D(bay.basis, bay.origin + Vector3.UP * 0.03)
	target_marker.mesh.size = Vector2(2.6, 2.4 if L.mode == "parallel" else 5.2)
	if L.mode == "parallel":
		target_marker.mesh.size = Vector2(2.4, 6.4)
	target_marker.visible = true
	m_time = 0.0
	m_hits = 0
	m_hold = 0.0
	m_done = false
	_show_hud(true)
	mission_panel.visible = true

func _build_levels() -> void:
	var aisle := Vector3(-11, 0, 0)
	levels = [
		{"name": ["First Bay", "أول ركنة"], "bay": 13, "occ": [], "mode": "forward", "start": aisle, "par": 40},
		{"name": ["Between Two", "بين عربيتين"], "bay": 4, "occ": [3, 5], "mode": "forward", "start": aisle, "par": 45},
		{"name": ["Reverse In", "أول خلفي"], "bay": 12, "occ": [11, 13], "mode": "reverse", "start": Vector3(8, 0, 0), "yaw": -PI * 0.5, "par": 55},
		{"name": ["Parallel 101", "ركن موازي"], "bay": 19, "occ": [18, 20], "mode": "parallel", "start": Vector3(-14, 0, -12), "yaw": 0.0, "par": 60},
		{"name": ["Tight Row", "صف ضيق"], "bay": 7, "occ": [6, 8, 2, 3], "mode": "forward", "start": Vector3(10, 0, 0), "yaw": -PI * 0.5, "cones": true, "par": 50},
		{"name": ["Sunset Reverse", "خلفي وقت الغروب"], "bay": 15, "occ": [14, 16, 9, 10], "mode": "reverse", "start": aisle, "par": 55, "time_of_day": 18.6},
		{"name": ["Rainy Parallel", "موازي في المطر"], "bay": 20, "occ": [19, 21], "mode": "parallel", "start": Vector3(-14, 0, -12), "yaw": 0.0, "rain": true, "par": 70},
		{"name": ["Night Precision", "دقة ليلية"], "bay": 1, "occ": [0, 2, 10, 11], "mode": "reverse", "start": Vector3(10, 0, 0), "yaw": -PI * 0.5, "time_of_day": 22.0, "cones": true, "par": 60},
		{"name": ["Full Lot", "جراج زحمة"], "bay": 10, "occ": [0, 1, 2, 3, 9, 11, 12, 13, 14], "mode": "forward", "start": Vector3(10, 0, 0), "yaw": -PI * 0.5, "par": 55},
		{"name": ["Reverse Parallel", "موازي صعب"], "bay": 18, "occ": [19], "mode": "parallel", "start": Vector3(-14, 0, 12), "yaw": PI, "par": 65, "cones": true},
		{"name": ["Storm Night", "عاصفة بالليل"], "bay": 5, "occ": [4, 6, 13, 14, 15], "mode": "reverse", "start": aisle, "time_of_day": 23.0, "rain": true, "par": 70},
		{"name": ["Master Exam", "امتحان المحترف"], "bay": 16, "occ": [15, 17, 7, 8, 6], "mode": "reverse", "start": Vector3(10, 0, 0), "yaw": -PI * 0.5, "cones": true, "par": 50},
	]
	# Pro tier: 12 more procedurally varied exams (deterministic)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var names := [["Downtown Rush", "زحمة وسط البلد"], ["Mall Exit", "خروج المول"], ["Dawn Patrol", "الفجر"], ["Drizzle", "رذاذ"], ["Pro Reverse", "خلفي محترف"], ["Midnight", "نص الليل"], ["Squeeze", "على الضيق"], ["Thunder", "رعد"], ["Valet", "سايس"], ["Inspector", "المفتش"], ["Nightmare", "كابوس"], ["Legend", "أسطورة"]]
	var starts := [[aisle, PI * 0.5], [Vector3(10, 0, 0), -PI * 0.5]]
	for k in 12:
		var par := rng.randi_range(0, 2)
		var md: String = ["forward", "reverse", "parallel"][par if k % 3 != 0 else 1]
		var L := {"name": names[k], "par": 55 - k}
		if md == "parallel":
			var b := 18 + rng.randi_range(0, 3)
			L.merge({"bay": b, "occ": [b - 1, b + 1].filter(func(x): return x >= 18 and x <= 21), "mode": md, "start": Vector3(-14, 0, -12), "yaw": 0.0})
		else:
			var b := rng.randi_range(1, 16)
			if b == 8 or b == 9: b = 10
			var occ := [b - 1, b + 1]
			for e in mini(k / 2, 5):
				var o := rng.randi_range(0, 17)
				if o != b and not occ.has(o): occ.append(o)
			var st: Array = starts[k % 2]
			L.merge({"bay": b, "occ": occ, "mode": md, "start": st[0], "yaw": st[1]})
		L.cones = k >= 4
		if k % 4 == 2: L.time_of_day = 21.0 + rng.randf() * 3.0
		if k % 3 == 1: L.rain = true
		if k == 2: L.time_of_day = 6.2
		levels.append(L)

func _build_job_marker() -> void:
	job_marker = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 3.0
	cm.bottom_radius = 3.0
	cm.height = 6.0
	cm.cap_top = false
	cm.cap_bottom = false
	job_marker.mesh = cm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1, 0.75, 0.15, 0.28)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.emission_enabled = true
	job_marker.material_override = m
	job_label = Label3D.new()
	job_label.font_size = 160
	job_label.position = Vector3(0, 5.5, 0)
	job_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	job_label.no_depth_test = true
	job_label.outline_size = 24
	job_marker.add_child(job_label)
	job_marker.visible = false
	add_child(job_marker)

func _random_road_point(min_dist: float) -> Vector3:
	var best := Vector3.ZERO
	for tries in 40:
		var path: PackedVector3Array = city.traffic_paths[randi() % city.traffic_paths.size()]
		var p := path[randi() % path.size()]
		best = p
		if player == null or p.distance_to(player.global_position) > min_dist:
			return p
	return best

func _show_jobs() -> void:
	hud.visible = false
	var v := _menu_panel(tr2("City Jobs", "شغل في المدينة"), 560)
	var info := Label.new()
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_theme_font_size_override("font_size", 18)
	info.text = tr2("Drive smooth: every hit lowers your pay.", "سوق براحة: كل خبطة بتقلل الأجرة.")
	v.add_child(info)
	_btn(v, tr2("Taxi — pick up a passenger", "تاكسي — وصّل زبون"), func(): _start_job("taxi"))
	_btn(v, tr2("Delivery — beat the clock", "توصيل طلب — قبل الوقت ما يخلص"), func(): _start_job("delivery"))
	_btn(v, tr2("Valet — park at the lot", "سايس — اركن في الجراج"), func(): _start_job("valet"))
	if not job.is_empty():
		_btn(v, tr2("Cancel current job", "الغي الشغلانة الحالية"), func():
			_cancel_job()
			_show_hud(true))
	_btn(v, tr2("Back", "رجوع"), func(): _show_hud(true))

func _start_job(kind: String) -> void:
	_cancel_job()
	job = {"kind": kind, "stage": 0, "hits": 0, "t": 0.0, "limit": 0.0}
	match kind:
		"taxi":
			job.pickup = _random_road_point(60.0)
			job.dest = _random_road_point(200.0)
		"delivery":
			job.dest = _random_road_point(180.0)
			job.stage = 1
		"valet":
			job.dest = city.lot_center + Vector3(0, 0, -11.5)
			job.stage = 1
		"micro":
			# v54: a different line every time (random route on the street grid);
			# riders wait on the kerb
			_micro_attach()
			_micro_route_ready()
			if micro_route.used:
				micro_route.new_line()
			micro_route.used = true
			var pr := micro_route.project(player.global_position)
			if pr.y > 30.0 and player.speed_kmh < 5.0:
				# start on the line itself, in the right-hand lane
				var idx := micro_route._clear_index(pr.x, player)
				var a := micro_route.path[idx]
				var b := micro_route.path[(idx + 1) % micro_route.path.size()]
				player.global_transform = Transform3D(Basis.looking_at(-(b - a).normalized(), Vector3.UP), a + Vector3.UP * 0.6)
				player.linear_velocity = Vector3.ZERO
				player.angular_velocity = Vector3.ZERO
				_cam_snap = true
				pr = micro_route.project(player.global_position)
			job.pax = 0
			job.earned = 0
			job.stage = 1
			job.dest = micro_route.point_at(pr.x)
			micro_route.spawn_rivals()
	var tgt: Vector3 = job.dest if job.stage == 1 else job.pickup
	var dist := player.global_position.distance_to(tgt) if player else 200.0
	job.limit = dist / 8.5 + 35.0 if kind == "delivery" else 0.0
	job.reward = int(300 + dist * 4.0) + (400 if kind == "delivery" else 0)
	_job_wait = 0.0
	if mode == Mode.FREE and not hud.visible:
		_show_hud(true)
	_toast({"taxi": tr2("Go pick up the passenger", "روح هات الزبون"), "delivery": tr2("Deliver the package!", "وصّل الطلب!"), "valet": tr2("Drive to the parking lot", "روح الجراج"), "micro": tr2("%s line: pick up riders from the kerb" % (micro_route.line_name_en if micro_route else ""), "خط %s: لِم الركاب من على الرصيف" % (micro_route.line_name if micro_route else ""))}[kind])

func _cancel_job() -> void:
	var was_micro := String(job.get("kind", "")) == "micro"
	job = {}
	if micro_line and was_micro and String(job.get("kind", "")) == "":
		# end of line / cancelled: everybody is off, door shut
		micro_line.clear_all()
	if was_micro and micro_route:
		micro_route.clear()
	_job_route = PackedVector3Array()
	_job_route_tgt = Vector3.INF
	if job_marker:
		job_marker.visible = false
	if lbl_job:
		lbl_job.text = ""

func _update_job(dt: float) -> void:
	if player == null:
		return
	if job.is_empty():
		# v34: taxi / delivery modes hand out the next order automatically
		if city_mode != "" and mode == Mode.FREE and not on_foot:
			_job_wait += dt
			if lbl_job:
				lbl_job.text = tr2("Next order in %ds…", "الطلب الجاي بعد %d ثانية…") % int(ceil(3.0 - _job_wait))
			if _job_wait >= 3.0:
				_job_wait = 0.0
				_start_job(city_mode)
		return
	job.t = float(job.t) + dt
	if String(job.kind) == "micro":
		_update_micro_line(dt)
		return
	var tgt: Vector3 = job.dest if int(job.stage) == 1 else job.pickup
	_update_job_route(tgt, dt)
	job_marker.visible = true
	job_marker.global_position = tgt + Vector3(0, 3.0, 0)
	job_label.text = tr2("PICK UP", "الزبون") if int(job.stage) == 0 else tr2("DROP OFF", "التوصيل")
	if String(job.kind) == "micro":
		job_label.text = tr2("STOP %d/%d", "موقف %d/%d") % [int(job.idx) + 1, (job.stops as Array).size()]
	var d := player.global_position.distance_to(tgt)
	var local := player.global_transform.affine_inverse() * tgt
	var ang := rad_to_deg(atan2(local.x, local.z))
	var dir_txt := tr2("ahead", "قدامك") if absf(ang) < 25.0 else ((tr2("left", "شمال") if ang > 0.0 else tr2("right", "يمين")) if absf(ang) < 135.0 else tr2("behind", "وراك"))
	var time_txt := ""
	if float(job.limit) > 0.0:
		var left := float(job.limit) - float(job.t)
		time_txt = "  •  %ds" % int(maxf(left, 0.0))
		if left <= 0.0:
			_toast(tr2("Too late! Delivery failed", "اتأخرت! الطلب باظ"))
			_cancel_job()
			return
	# v53: no distance / turn text any more -- the way is drawn on the minimap
	var what := ""
	match String(job.kind):
		"taxi": what = tr2("Taxi: pick up the passenger", "تاكسي: روح هات الزبون") if int(job.stage) == 0 else tr2("Taxi: drive the passenger", "تاكسي: وصّل الزبون")
		"delivery": what = tr2("Delivery", "توصيل طلب")
		"valet": what = tr2("Valet: to the parking lot", "سايس: على الجراج")
		_: what = tr2("Job", "الشغلانة")
	lbl_job.text = "%s%s  •  %s %d" % [what, time_txt, tr2("Hits", "خبطات"), int(job.hits)]
	if String(job.kind) == "micro":
		lbl_job.text = "%s %d/%d: %d m %s  •  %s %d/%d  •  %s %d" % [tr2("Stop", "الموقف"), int(job.idx) + 1, (job.stops as Array).size(), int(d), dir_txt, tr2("Riders", "ركاب"), int(job.pax), MICRO_SEATS, tr2("Hits", "خبطات"), int(job.hits)]
		_micro_attach()
		micro_line.approaching(d, int(job.idx) > 0 and int(job.pax) > 0)
		if d < 6.0 and player.speed_kmh < 5.0 and not micro_line.busy:
			_micro_stop()
		return
	if d < 5.0 and player.speed_kmh < 6.0:
		if int(job.stage) == 0:
			job.stage = 1
			var nd := player.global_position.distance_to(job.dest)
			job.reward = int(job.reward) + int(nd * 3.0)
			_toast(tr2("Passenger in — go to destination", "الزبون ركب — وصّله"))
		else:
			var pay: int = maxi(int(job.reward) - int(job.hits) * 120, 50)
			Save.add_money(pay)
			_toast(tr2("Job done! +%s", "خلصت! +%s") % _fmt_money(pay))
			_cancel_job()

## v45/v46: microbus at a stop — the sliding door opens, some riders get
## off, new ones walk in and pay, then the door closes and the line goes on.
func _micro_attach() -> void:
	if micro_line == null:
		micro_line = MicroLine.new()
		micro_line.name = "MicroLine"
		add_child(micro_line)
		micro_line.setup(self, player)
	elif micro_line.car != player:
		micro_line.attach(player)

func _micro_route_ready() -> void:
	if micro_route == null:
		micro_route = MicroRoute.new()
		micro_route.name = "MicroRoute"
		add_child(micro_route)
		micro_route.setup(self)

## v53: the line -- riders on the kerb, their own stops, rival microbuses.
func _update_micro_line(dt: float) -> void:
	job_marker.visible = false
	_micro_attach()
	_micro_route_ready()
	var L := micro_route.length
	var pr := micro_route.project(player.global_position)
	micro_route.tick(dt)
	micro_line.line_tick(pr.x, L)
	job.pax = micro_line.total()
	# off the line: show the way back to it on the minimap
	if pr.y > 25.0:
		_update_job_route(micro_route.point_at(pr.x), dt)
	else:
		_job_route = PackedVector3Array()
		_job_route_tgt = Vector3.INF
	var hang_txt := ""
	if not micro_line.hang.is_empty():
		hang_txt = tr2(" +%d on the door", " +%d متشعلق") % micro_line.hang.size()
	lbl_job.text = "%s %d/%d%s  •  %s %d" % [tr2("Riders", "ركاب"), micro_line.pax(), MICRO_SEATS, hang_txt, tr2("Hits", "خبطات"), int(job.hits)]
	if micro_line.busy or player.speed_kmh > 4.0 or pr.y > 14.0:
		return
	var g := micro_route.group_at(micro_line.door_world())
	var offs := micro_line.wanting_off(pr.x, L)
	if not g.is_empty() or not offs.is_empty():
		_micro_line_stop(g, offs, pr.x)

func _micro_line_stop(g: Dictionary, offs: Array, s_now: float) -> void:
	var my_job := job
	var people: Array = []
	if not g.is_empty():
		g.taken = player
		people = (g.nodes as Array).duplicate()
		if g.arrow and is_instance_valid(g.arrow):
			(g.arrow as Node).queue_free()
		g.arrow = null
	var paid := [0]
	var res: Array = await micro_line.run_line_stop(offs, people, s_now, micro_route.length, func():
		Save.add_money(MICRO_FARE)
		paid[0] += MICRO_FARE)
	if micro_route and not g.is_empty() and micro_route.groups.has(g):
		var left: Array = (res[1] as Array).filter(func(w): return is_instance_valid(w))
		if left.is_empty():
			micro_route.groups.erase(g)
		else:
			g.nodes = left
			g.ids = left.map(func(w): return String(w.get_meta("ped_id", "m01")))
			g.taken = null
			micro_route.rearm(g)
	if job != my_job or job.is_empty():
		return
	job.earned = int(job.earned) + int(paid[0])
	var on: int = int(res[0])
	var off := offs.size()
	if on > 0 or off > 0:
		_toast(tr2("%d off, %d on (+%s)", "نزل %d وركب %d (+%s)") % [off, on, _fmt_money(int(paid[0]))])
	if not g.is_empty() and on < people.size():
		_toast(tr2("Full! The rest wait for the next one", "مليان! الباقي هيستنى اللي بعدك"))

## v53: the job's way, drawn on the minimap only (rebuilt when you leave it).
func _update_job_route(tgt: Vector3, dt: float) -> void:
	_job_route_t -= dt
	if _job_route_t > 0.0 and tgt.distance_to(_job_route_tgt) < 3.0:
		return
	_job_route_t = 1.0
	var pos := player.global_position
	var off := INF
	for p in _job_route:
		off = minf(off, Vector2(p.x - pos.x, p.z - pos.z).length())
	if _job_route.size() > 1 and off < 18.0 and tgt.distance_to(_job_route_tgt) < 3.0:
		return
	_job_route_tgt = tgt
	_job_route = city.route(pos, tgt)

func _minimap_layers() -> void:
	var L := []
	var M := []
	if not job.is_empty() and String(job.kind) == "micro" and micro_route:
		L.append([micro_route.path, Color(1.0, 0.5, 0.08, 0.95), 4.0, true])
		M = micro_route.map_marks()
		if _job_route.size() > 1:
			L.append([_job_route, Color(1.0, 0.85, 0.3, 0.9), 3.0, false])
	elif not job.is_empty() and _job_route.size() > 1:
		L.append([_job_route, Color(1.0, 0.78, 0.2, 0.95), 4.0, false])
		M.append([_job_route[_job_route.size() - 1], Color(1.0, 0.78, 0.2), 6.0, true])
	minimap.lines = L
	minimap.marks = M

func _micro_test() -> void:
	await get_tree().create_timer(1.5).timeout
	_micro_attach()
	_micro_route_ready()
	micro_line.seat_now(7)
	var pr := micro_route.project(player.global_position)
	micro_line.give_rides(pr.x, micro_route.length)
	job.pax = micro_line.total()
	micro_route.group_here(3)

func _micro_stop() -> void:
	var stops: Array = job.stops
	var last := int(job.idx) >= stops.size() - 1
	var have: int = micro_line.pax()
	var off := have if last else (randi_range(0, have) if int(job.idx) > 0 else 0)
	var on := 0
	if not last:
		var room: int = MICRO_SEATS - (have - off)
		on = randi_range(mini(2, room), mini(room, 6))
	var my_job := job
	var paid := [0]
	var boarded: int = await micro_line.run_stop(off, on, func():
		Save.add_money(MICRO_FARE)
		paid[0] += MICRO_FARE)
	if job != my_job or job.is_empty():
		return   # job cancelled meanwhile
	job.pax = micro_line.pax()
	job.earned = int(job.earned) + int(paid[0])
	if last:
		var bonus: int = maxi(400 - int(job.hits) * 120, 0)
		if bonus > 0: Save.add_money(bonus)
		_toast(tr2("End of the line! +%s (bonus %s)", "آخر الخط! +%s (بونص %s)") % [_fmt_money(int(job.earned) + bonus), _fmt_money(bonus)])
		_cancel_job()
		return
	job.idx = int(job.idx) + 1
	job.dest = stops[int(job.idx)]
	if boarded < on:
		_toast(tr2("You left too early — %d off, %d on (+%s)", "مشيت بدري — نزل %d وركب %d (+%s)") % [off, boarded, _fmt_money(int(paid[0]))])
	else:
		_toast(tr2("%d off, %d on (+%s) — next stop", "نزل %d وركب %d (+%s) — على الموقف الجاي") % [off, boarded, _fmt_money(int(paid[0]))])

func _build_target_marker() -> void:
	target_marker = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2.6, 5.2)
	target_marker.mesh = pm
	target_mat = StandardMaterial3D.new()
	target_mat.albedo_color = Color(0.2, 1, 0.4, 0.35)
	target_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	target_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	target_marker.material_override = target_mat
	var arrow := Label3D.new()
	arrow.text = "P"
	arrow.font_size = 220
	arrow.position = Vector3(0, 3.2, 0)
	arrow.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	arrow.modulate = Color(0.3, 1, 0.5)
	arrow.no_depth_test = true
	target_marker.add_child(arrow)
	target_marker.visible = false
	add_child(target_marker)

func _check_mission(dt: float) -> void:
	if m_done or player == null:
		return
	var L: Dictionary = levels[cur_level]
	m_time += dt
	var bay: Transform3D = city.bays[L.bay]
	var local := bay.affine_inverse() * player.global_position
	# use the car's geometric centre, not its origin
	var centre_off: float = player.body_aabb.get_center().z
	local = bay.affine_inverse() * (player.global_transform * Vector3(0, 0, centre_off))
	var d := player.global_transform.basis.z.dot(bay.basis.z)
	var tol_x := 0.45 if L.mode == "parallel" else 0.5
	var tol_z := 1.1 if L.mode == "parallel" else 0.8
	if L.mode == "parallel":
		tol_x = 0.5
	var aligned := false
	match String(L.mode):
		"forward": aligned = d > 0.97
		"reverse": aligned = d < -0.97
		_: aligned = absf(d) > 0.97
	var inside := absf(local.x) < tol_x and absf(local.z) < tol_z
	var still := player.linear_velocity.length() < 0.4
	var quality := clampf(1.0 - (absf(local.x) + absf(local.z) * 0.5) / 3.0, 0.0, 1.0)
	target_mat.albedo_color = Color(1.0 - quality, 0.4 + quality * 0.6, 0.3, 0.38) if not (inside and aligned) else Color(0.1, 1, 0.3, 0.6)
	if inside and aligned and still:
		m_hold += dt
	else:
		m_hold = 0.0
	var mode_txt: String = {"forward": tr2("Park nose-in", "اركن بالأمامي"), "reverse": tr2("Park in REVERSE", "اركن بالخلفي"), "parallel": tr2("Parallel park", "اركن موازي")}[L.mode]
	lbl_mission.text = "%s  •  %s\n%s %.1fs   %s %d   %s" % [tr2(L.name[0], L.name[1]), mode_txt, tr2("Time", "الوقت"), m_time, tr2("Hits", "خبطات"), m_hits, (tr2("Hold ", "اثبت ") + "%.1f" % (1.5 - m_hold)) if m_hold > 0.0 else ""]
	if m_hold >= 1.5:
		_finish_mission(true)
	elif m_hits >= 5:
		_finish_mission(false)

func _finish_mission(ok: bool) -> void:
	m_done = true
	var L: Dictionary = levels[cur_level]
	var stars := 0
	var reward := 0
	if ok:
		stars = 3 if (m_hits == 0 and m_time <= float(L.par)) else (2 if m_hits <= 1 else 1)
		reward = (400 + cur_level * 200) * stars
		var key := str(cur_level)
		Save.data.stars[key] = max(int(Save.data.stars.get(key, 0)), stars)
		if not Save.data.best.has(key) or m_time < float(Save.data.best[key]):
			Save.data.best[key] = m_time
		Save.add_money(reward)
	_show_result(ok, stars, reward)

func _on_player_crash(strength: float) -> void:
	audio.impact(strength)
	if not job.is_empty():
		job.hits = int(job.hits) + 1
	if mode == Mode.MISSION and not m_done:
		m_hits += 1
		_toast(tr2("Hit! (%d/5)" % m_hits, "خبطة! (%d/5)" % m_hits))
		Input.vibrate_handheld(80)

# ---------------------------------------------------------------- garage --
func open_garage() -> void:
	mode = Mode.GARAGE
	Bgm.play("garage")
	_show_hud(false)
	_set_traffic_enabled(false)
	garage_sel = String(Save.data.selected)
	garage_cat = _veh_cat(garage_sel)
	_garage_spawn()
	_show_garage_ui()

## v42: the garage is split into two shelves — cars only / bikes only — each
## listed in its own order (weakest -> strongest), browsed separately.
var garage_cat := "cars"
var _garage_last := {}
func _garage_ids() -> Array:
	var out := []
	for k in Save.CARS.keys():
		if _veh_cat(k) == garage_cat:
			out.append(k)
	return out

## v45: three shelves — cars / bikes / microbus
func _veh_cat(id: String) -> String:
	var c: Dictionary = Save.CARS[id]
	if bool(c.get("bike", false)): return "bikes"
	if bool(c.get("van", false)): return "vans"
	return "cars"

func _garage_set_cat(cat: String) -> void:
	if cat == garage_cat: return
	_garage_last[garage_cat] = garage_sel
	garage_cat = cat
	var ids := _garage_ids()
	garage_sel = String(_garage_last.get(cat, ids[0]))
	if not ids.has(garage_sel): garage_sel = ids[0]
	garage_tab = ""
	_garage_spawn()
	_show_garage_ui()

func _garage_spawn() -> void:
	if garage_car and is_instance_valid(garage_car):
		garage_car.queue_free()
	garage_car = Car.new()
	garage_car.setup(garage_sel, Save.car_cfg(garage_sel), true)
	garage_car.freeze = true
	garage_car.engine_on = false
	add_child(garage_car)
	garage_room.visible = true
	_place_garage_car()
	if player:
		player.process_mode = Node.PROCESS_MODE_DISABLED
	audio.car = garage_car
	sfx.set_car(null)

func _close_garage() -> void:
	if garage_car:
		garage_car.queue_free()
		garage_car = null
	garage_room.visible = false
	var back := city.spawn_xform
	if player and is_instance_valid(player):
		back = Transform3D(player.global_transform.basis, player.global_position + Vector3.UP * 0.3)
	var keep_mode := city_mode
	start_free_roam()
	player.global_transform = back
	if keep_mode != "":
		city_mode = keep_mode

# --------------------------------------------------------------- process --
var _daylight_t := 0.0
var _daylight_rain := false
func _process(dt: float) -> void:
	_elapsed += dt
	if mode != Mode.MISSION:
		time_of_day = fposmod(time_of_day + time_speed * dt, 24.0)
	# sky / sun / lamps change slowly: refresh twice a second, not every frame
	_daylight_t -= dt
	if _daylight_t <= 0.0 or raining != _daylight_rain:
		_daylight_t = 0.5
		_daylight_rain = raining
		_update_daylight()
		city.update_lamps(cam.global_position)
	if mode == Mode.FREE or mode == Mode.MISSION:
		_dynamic_resolution(dt)
		_update_traffic_lod(dt)
		_traffic_brain(dt)
	_update_camera(dt)
	_update_mirrors()
	if raining and mode != Mode.MENU:
		rain.emitting = true
		rain.global_position = cam.global_position + Vector3(0, 10, 0) - cam.global_transform.basis.z * 8.0
	else:
		rain.emitting = false
	if mode == Mode.FREE or mode == Mode.MISSION:
		_update_controls(dt)
		_update_hud()
		if mode == Mode.MISSION:
			_check_mission(dt)
		else:
			_update_job(dt)
			if micro_line and city_mode == "micro":
				micro_line.tick(dt)
			_update_gps(dt)
	if _char_preview and is_instance_valid(_char_preview):
		_char_spin += dt * 0.25
		_char_preview.rotation.y = _char_spin
	_garage_env(mode == Mode.GARAGE)
	if mode == Mode.GARAGE:
		garage_yaw += dt * 0.22
		if garage_car:
			garage_car.rotation.y = garage_yaw
		if garage_turntable:
			garage_turntable.rotation.y = garage_yaw
	if _toast_t > 0.0:
		_toast_t -= dt
		lbl_toast.modulate.a = clampf(_toast_t, 0.0, 1.0)
	if gps_mesh and mode != Mode.FREE:
		gps_mesh.visible = false
		gps_beacon.visible = false
	if _shot_path != "" and _elapsed >= _shot_t and _shot_mode != "mapgen" and _shot_view == "bkall":
		_shot_path_multi = _shot_path
		_shot_path = ""
		_bike_multi_shot()
	if _shot_path != "" and _elapsed >= _shot_t and _shot_mode != "mapgen":
		if _nohud and not has_meta("v47_hud_hidden"):
			set_meta("v47_hud_hidden", true)
			for cl in find_children("*", "CanvasLayer", true, false):
				(cl as CanvasLayer).visible = false
			_shot_t = _elapsed + 0.3
			return
		var img := get_viewport().get_texture().get_image()
		if img:
			img.save_png(_shot_path)
		if player:
			print("SHOT ok  speed_kmh=%.1f gear=%d rpm=%.0f pos=%s" % [player.speed_kmh, player.gear, player.rpm, player.global_position])
			if player.is_bike:
				# v43 probe: tyre-to-road gap (negative = tyre sunk into the road)
				for nm in ["RearWheel", "Fork/FrontWheel"]:
					var wn := player.bike_model.get_node(nm) as Node3D
					var ax := wn.global_position
					var q := PhysicsRayQueryParameters3D.create(ax + Vector3.UP * 0.5, ax + Vector3.DOWN * 2.0, 1)
					q.exclude = [player.get_rid()]
					var hit := get_world_3d().direct_space_state.intersect_ray(q)
					# baked tyres touch model y=0, so the axle height IS the rolling radius
					var r: float = player.bike_rear_axle_y if nm == "RearWheel" else (player.bike_steer_pv.transform * player.bike_front_pv.position).y
					if not hit.is_empty():
						print("BIKE %s gap=%.3f m  wheelie=%.1f deg" % [nm, ax.y - hit.position.y - r, rad_to_deg(player.wheelie_a)])
		_shot_path = ""
		get_tree().quit()

func _update_controls(dt: float) -> void:
	if player == null:
		return
	if on_foot and walker:
		var f := (1.0 if Input.is_action_pressed("throttle") else 0.0) - (1.0 if Input.is_action_pressed("brake") else 0.0)
		var tr := Input.get_action_strength("right") - Input.get_action_strength("left")
		# v29: joystick moves, arrows turn, RUN sprints
		f -= joy_vec.y
		tr += joy_vec.x * 0.85
		if _tp("foot_l"): tr -= 1.0
		if _tp("foot_r"): tr += 1.0
		if _shot_walk: f = 1.0
		walker.move_fwd = clampf(f, -1.0, 1.0)
		walker.turn = clampf(tr, -1.0, 1.0)
		walker.running = Input.is_action_pressed("handbrake") or _tp("run") or _shot_walk_run
		player.throttle = 0.0
		player.brake_in = 1.0
		player.handbrake = true
		player.wheelie_in = false
		if touch.has("wheelie"):
			touch.wheelie.node.visible = false
		if not touch_owner.values().has("wheel"):
			wheel_angle = move_toward(wheel_angle, 0.0, dt * 10.0)
		_update_foot_ctx()
		return
	_update_foot_ctx()
	var thr := 1.0 if (Input.is_action_pressed("throttle") or _tp("gas")) else 0.0
	var brk := 1.0 if (Input.is_action_pressed("brake") or _tp("brake")) else 0.0
	if player.is_bike:
		var bt := _bike_controls(Input.is_action_pressed("throttle") or _tp("grip_r"), Input.is_action_pressed("brake") or _tp("grip_l") or "--bikerev" in OS.get_cmdline_user_args())
		thr = bt.x
		brk = bt.y
	_bike_hud()
	if _shot_drive:
		thr = 1.0
		key_steer = _shot_steer
	if _shot_view == "bkall":
		key_steer = _shot_steer
	player.throttle = move_toward(player.throttle, thr, dt * 4.0)
	player.brake_in = move_toward(player.brake_in, brk, dt * 6.0)
	player.handbrake = Input.is_action_pressed("handbrake") or _tp("hand")
	if _shot_mode == "microstop": player.handbrake = true   # v46 test: stay at the stop
	# v43: wheelie (bikes only) -- hold it with the throttle
	player.wheelie_in = player.is_bike and (Input.is_action_pressed("wheelie") or _tp("wheelie") or (_shot_wheelie and _elapsed > _shot_t * 0.55))
	if touch.has("wheelie"):
		touch.wheelie.node.visible = player.is_bike
	var ks := Input.get_action_strength("right") - Input.get_action_strength("left")
	if _tp("left"): ks -= 1.0
	if _tp("right"): ks += 1.0
	if player.is_bike and touch.has("bsteer"):
		# v51: touch steering bar instead of tilting the phone
		ks = clampf(ks + float(touch.bsteer.node.value), -1.0, 1.0)
	if not _shot_drive:
		var steer_rate := 5.0 if absf(ks) < absf(key_steer) or signf(ks) != signf(key_steer) else 2.6
		key_steer = move_toward(key_steer, ks, dt * steer_rate)
	var wheel_steer := clampf(wheel_angle / Car.STEERING_LOCK, -1.0, 1.0)
	player.steer_in = clampf(key_steer + wheel_steer, -1.0, 1.0)
	if not touch_owner.values().has("wheel"):
		wheel_angle = move_toward(wheel_angle, key_steer * Car.STEERING_LOCK, dt * 10.0)
	if touch.has("wheel"):
		touch.wheel.node.angle = wheel_angle
		# v55: the microbus has its own Toyota wheel on the touch control
		touch.wheel.node.call("set_skin", "hiace" if player and is_instance_valid(player) and player.id == "hiace" else "")
		touch.wheel.node.queue_redraw()
	sfx.horn = Input.is_action_pressed("horn") or _tp("horn")
	if touch.has("wheel") and touch.wheel.node.horn_on != sfx.horn:
		touch.wheel.node.horn_on = sfx.horn
		touch.wheel.node.queue_redraw()
	# v49: fell under the world (very hard crash into a kerb/island)? Put the
	# car back where it last stood on the road — the old reset only lifted it
	# 1 m, so a car that dropped below the ground stayed stuck under the city.
	var py := player.global_position.y
	if py < -3.0:
		if _safe_xf != Transform3D():
			player.global_transform = _safe_xf
			player.linear_velocity = Vector3.ZERO
			player.angular_velocity = Vector3.ZERO
		else:
			player.reset_upright()
	else:
		_safe_t += dt
		if _safe_t > 0.5 and py > -0.6 and py < 4.0 and player.global_transform.basis.y.y > 0.8:
			_safe_t = 0.0
			var o := player.global_transform.origin
			var yaw := atan2(player.global_transform.basis.z.x, player.global_transform.basis.z.z)
			_safe_xf = Transform3D(Basis(Vector3.UP, yaw), o + Vector3.UP * 0.6)
	Save.data.odometer = float(Save.data.odometer) + player.speed_kmh / 3600.0 * dt

## v44: motorcycle hands. Right grip = throttle. Left grip = brake; held
## once the bike has stopped it engages reverse and backs up. Twisting the
## throttle while rolling backwards brakes first, then goes forward again.
func _bike_controls(right: bool, left: bool) -> Vector2:
	var p := player
	var sel := String(p.selector)
	var thr := 0.0
	var brk := 0.0
	if right:
		if sel == "R":
			if p.speed_kmh > 1.5: brk = 1.0
			else: p.select_range("D")
		else:
			if sel != "D": p.select_range("D")
			thr = 1.0
	elif left:
		if sel == "R": thr = 0.45   # walking-pace reverse
		elif p.speed_kmh > 1.5: brk = 1.0
		else:
			p.select_range("R")
			brk = 1.0
	return Vector2(thr, brk)

const BIKE_HIDE := ["wheel", "gas", "brake", "gear", "hand"]
var _hud_bike := -1

## v44: bikes get handlebar grips instead of wheel / pedals / shifter.
func _bike_hud() -> void:
	if not touch.has("grip_l") or player == null:
		return
	var b := 1 if player.is_bike else 0
	for n in ["grip_l", "grip_r"]:
		var gn: Control = touch[n].node
		gn.modulate = Color(1.25, 1.2, 1.0) if touch[n].pressed else Color.WHITE
	if b == _hud_bike:
		return
	_hud_bike = b
	touch.grip_l.node.visible = b == 1
	touch.grip_r.node.visible = b == 1
	touch.bsteer.node.visible = b == 1
	if b == 1:
		for n in BIKE_HIDE: touch[n].node.visible = false
		var s := get_viewport().get_visible_rect().size
		var u := clampf(s.y / 720.0, 0.7, 2.0)
		# bikes steer by tilting the phone -- no steering buttons
		for n in ["left", "right"]: touch[n].node.visible = false
	else:
		_layout_hud()
		for n in ["gas", "brake", "gear", "hand"]: touch[n].node.visible = true
		_hud_bike = b
	if b == 0 and touch.has("bsteer"):
		touch.bsteer.node.call("release")

## v44: phone-tilt steering for motorcycles. Godot rotates the sensor into
## screen axes, so gravity.x is the left/right tilt in landscape. ~28 deg of
## tilt = full lock, with a small dead zone so a level phone rides straight.
func _tilt_steer() -> float:
	var g := Input.get_gravity()
	if g.length() < 1.0:
		return 0.0   # no sensor (desktop): keyboard arrows still work
	var t := clampf(g.x / g.length(), -1.0, 1.0)
	if absf(t) < 0.05:
		return 0.0
	return clampf((t - signf(t) * 0.05) / 0.42, -1.0, 1.0)

func _tp(name: String) -> bool:
	return touch.has(name) and touch[name].pressed

func _unhandled_input(e: InputEvent) -> void:
	if mode != Mode.FREE and mode != Mode.MISSION:
		return
	if e.is_action_pressed("camera"): _cycle_cam()
	elif e.is_action_pressed("lights"): player.lights_on = not player.lights_on
	elif e.is_action_pressed("reset"): player.reset_upright()
	elif e.is_action_pressed("pause"): _show_pause()
	elif e.is_action_pressed("shift_up"): player.shift_up()
	elif e.is_action_pressed("shift_down"): player.shift_down()
	elif e.is_action_pressed("auto"):
		player.auto_gear = true
		_toast("PRND")
	elif e.is_action_pressed("action"): _do_ctx()
	elif e.is_action_pressed("ind_l"): _toggle_ind(-1)
	elif e.is_action_pressed("ind_r"): _toggle_ind(1)
	elif e.is_action_pressed("hazard"): _toggle_ind(2)
	elif e.is_action_pressed("engine"): _toggle_engine()
	elif e.is_action_pressed("jobs") and mode == Mode.FREE and city_mode != "": _start_job(city_mode)
	elif e.is_action_pressed("map") and mode == Mode.FREE: _open_map()
	elif e.is_action_pressed("tcs"):
		player.tcs_on = not player.tcs_on
		_toast("TCS ON" if player.tcs_on else "TCS OFF")

func _toggle_ind(v: int) -> void:
	if player == null:
		return
	player.indicator = 0 if player.indicator == v else v
	if player.has_meta("ind_armed"):
		player.remove_meta("ind_armed")

func _toggle_engine() -> void:
	if player == null or _engine_busy:
		return
	if player.engine_on:
		player.engine_on = false
		sfx.engine_stop()
		_toast(tr2("Engine OFF", "الموتور اتقفل"))
		return
	_engine_busy = true
	var d := sfx.engine_start()
	await get_tree().create_timer(d).timeout
	_engine_busy = false
	if player and is_instance_valid(player):
		player.engine_on = true
		_toast(tr2("Engine ON", "الموتور اشتغل"))

func _cycle_cam() -> void:
	cam_mode = (cam_mode + 1) % CAM_COUNT
	cam_yaw_off = 0.0
	_cam_snap = true
	var names := [tr2("Chase", "خلفية"), tr2("Far chase", "خلفية بعيدة"), tr2("Hood", "على الكبوت"), tr2("Cockpit", "من جوه"), tr2("Top view", "من فوق"), tr2("360° — drag to rotate", "٣٦٠° — اسحب للف")]
	_toast(names[cam_mode])

func _update_camera(dt: float) -> void:
	if _flycam.size() == 2:   # v47 dev: --flycam=x,y,z,lx,ly,lz (fixed screenshot camera)
		cam.global_position = _flycam[0]
		cam.look_at(_flycam[1])
		return
	var target: Car = player
	if mode == Mode.GARAGE:
		var p := CityScript.SHOWROOM
		if garage_car and is_instance_valid(garage_car) and garage_car.is_bike:
			# v42: bikes are 2 m long — come closer so they fill the stage
			cam.global_position = p + Vector3(0, 1.35, 5.0)
			cam.look_at(p + Vector3(0, 0.62, 0))
		else:
			cam.global_position = p + Vector3(0, 1.75, 8.6)
			cam.look_at(p + Vector3(0, 0.55, 0))
		cam.fov = 40
		return
	if mode == Mode.MENU:
		var a := _elapsed * 0.05
		var c: Vector3 = city.menu_focus
		cam.global_position = c + Vector3(cos(a) * 170.0, 75.0, sin(a) * 170.0)
		cam.look_at(c + Vector3(0, 4, 0))
		cam.fov = 60
		return
	if target == null:
		return
	if on_foot and walker and is_instance_valid(walker):
		_walker_camera(dt)
		if driver_body: driver_body.visible = false
		target.set_cabin_view(false)
		return
	var xf := target.global_transform
	var yaw := atan2(xf.basis.z.x, xf.basis.z.z)
	_rig_camera(target, xf, dt)
	_update_driver_body()
	if target.interior:
		target.interior.visible = cam_mode == 3
	if _shot_view != "" and target == player:
		_shot_camera(xf)
	target.wet = raining
	if minimap and minimap.is_visible_in_tree():
		_map_tick += 1
		if _map_tick % 2 == 0:
			_minimap_layers()
			minimap.update_view(xf.origin, xf.basis.z, gps_route, has_waypoint and mode == Mode.FREE)

## v41 test: several close views of the rider on a bike (one run).
var _shot_path_multi := ""
var _bk_view := ""
func _bike_multi_shot() -> void:
	var views := ["side", "front", "top", "gripL", "gripR", "rear", "steer"]
	if _shot_look == "grips": views = ["gripL", "gripR", "gripFL", "gripFR"]
	if _shot_look == "rear": views = ["rear", "side", "front"]
	for v in views:
		_bk_view = v
		_shot_steer = 0.5 if v == "steer" else 0.0
		for i in 40: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(_shot_path_multi.replace(".png", "_%s.png" % v))
	print("SHOTS ok")
	get_tree().quit()

func _bike_camera(cam: Camera3D) -> void:
	var lx := player.bike_lean.global_transform
	var bm: Node3D = player.bike_model
	var seat: Vector3 = (bm.get_node("Seat") as Node3D).position
	var o := Vector3(2.4, 0.95, seat.z + 0.2)
	var look := Vector3(0, 0.75, seat.z + 0.2)
	cam.fov = 45
	match _bk_view:
		"front": o = Vector3(0.25, 1.1, 2.6); look = Vector3(0, 0.8, 0.2)
		"rear": o = Vector3(1.3, 0.9, -1.5); look = Vector3(0, 0.6, -0.7)
		"top": o = Vector3(0.0, 3.2, seat.z + 0.25); look = Vector3(0, 0.6, seat.z + 0.26)
		"steer": o = Vector3(0.0, 2.6, 0.9); look = Vector3(0, 0.8, 0.3)
		"gripFL", "gripFR":
			# v42 test: grip seen from in front of the bike (fingers side)
			var g2: Node3D = bm.get_node("Fork/Grip" + _bk_view.substr(5))
			var gp2: Vector3 = lx.affine_inverse() * g2.global_position
			o = gp2 + Vector3(signf(gp2.x) * 0.12, 0.05, 0.3)
			look = gp2
			cam.fov = 40
			cam.near = 0.12
		"gripL", "gripR":
			var g: Node3D = bm.get_node("Fork/Grip" + _bk_view.substr(4))
			var gp: Vector3 = lx.affine_inverse() * g.global_position
			var sx := signf(gp.x)
			o = gp + Vector3(sx * 0.32, 0.18, 0.28)
			look = gp
			cam.fov = 40
	cam.global_position = lx * o
	cam.look_at(lx * look, lx.basis.y if _bk_view != "top" else lx.basis.z)

## v29 test views: look at the seated driver from inside / outside.
func _shot_camera(xf: Transform3D) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	if _shot_view == "bkall" and player.is_bike:
		hud.visible = false
		_bike_camera(cam)
		return
	if _shot_view.begins_with("van"):
		# v46 test: microbus from outside (door side) / inside the cabin
		hud.visible = false
		var vo := {"vandoor": [Vector3(-6.0, 1.7, 2.2), Vector3(-0.8, 1.0, -0.2)], "vanrear": [Vector3(0.0, 1.55, -2.1), Vector3(0.0, 1.05, 1.2)], "vanfront": [Vector3(0.45, 1.6, 1.25), Vector3(-0.1, 0.95, -1.6)], "vantop": [Vector3(-3.5, 4.5, 0.0), Vector3(-0.4, 0.8, 0.0)]}
		var pr: Array = vo.get(_shot_view, vo.vandoor)
		if player.interior: player.interior.visible = _shot_view != "vandoor"
		player.set_cabin_view(_shot_view != "vandoor")
		cam.global_position = xf * (pr[0] as Vector3)
		cam.look_at(xf * (pr[1] as Vector3), xf.basis.y)
		cam.fov = 70
		cam.near = 0.03
		return
	if player.interior: player.interior.visible = true
	hud.visible = false
	player.set_cabin_view(true)
	var cp := player.cockpit_point
	var o := Vector3.ZERO
	var look := cp + Vector3(0, -0.35, 0.25)
	match _shot_view:
		"pass": o = Vector3(-cp.x - 0.15, cp.y + 0.05, cp.z - 0.05)
		"hands": o = Vector3(-cp.x * 0.1, cp.y - 0.05, cp.z + 0.05)
		"grip": o = Vector3(cp.x * 0.35, cp.y - 0.2, cp.z + 0.75)
		"side": o = Vector3(cp.x + 1.7, cp.y - 0.25, cp.z + 0.3)
		"bikeside":
			o = Vector3(3.2, 1.2, 1.4)
			look = Vector3(0, 0.6, 0.2)
		"legs": o = Vector3(-cp.x * 0.3, cp.y - 0.45, cp.z + 0.75)
	if _shot_view == "grip":
		look = player.steering_pivot.position if player.steering_pivot else cp + Vector3(0, -0.4, 0.45)
	if _shot_view == "hands":
		look = cp + Vector3(0, -0.4, 0.45)
	if _shot_view == "legs":
		look = cp + Vector3(0, -0.9, 0.2)
	cam.global_position = xf * o
	cam.look_at(xf * look, xf.basis.y)
	if _shot_view == "grip" and player.steering_pivot:
		var sp := player.steering_pivot.global_position
		var fw := xf.basis.z.normalized()
		var side := xf.basis.x.normalized() * (-1.0 if cp.x > 0.0 else 1.0)
		cam.global_position = sp - fw * 0.25 + xf.basis.y * 0.12 + side * 0.62
		cam.look_at(sp - fw * 0.22 - xf.basis.y * 0.08 - side * 0.05, xf.basis.y)
		cam.fov = 78
	if _shot_view == "top" and player.steering_pivot:
		var sp2 := player.steering_pivot.global_position
		cam.global_position = sp2 + xf.basis.y * 0.55 - xf.basis.z * 0.05
		cam.look_at(sp2, xf.basis.z)
		cam.fov = 60
	cam.fov = 70
	cam.near = 0.02
	if _shot_view.begins_with("wheelf") and player.steering_pivot:
		# v42 test: look back at the wheel from inside the dash (near plane
		# cuts the dashboard away) to check the fists around the rim
		var sp3 := player.steering_pivot.global_position
		var fw3 := xf.basis.z.normalized()
		var sd := 0.0 if _shot_view == "wheelf" else (0.2 if _shot_view == "wheelfL" else -0.2)
		cam.global_position = sp3 + fw3 * 0.62 + xf.basis.y * 0.1 + xf.basis.x * sd
		cam.look_at(sp3 + xf.basis.x * sd * 0.9, xf.basis.y)
		cam.near = 0.36
		cam.fov = 50

## v23 camera rig — fixed, professional framing (no speed zoom, no sway):
## 0 chase  1 far chase  2 hood  3 cockpit  4 top-down parking  5 free 360°.
## Every rig keeps a constant distance/height/FOV whatever the speed. Chase
## rigs follow the car's heading with a short constant lag so the car stays
## planted in the frame. Only the 360° camera can be rotated by the player
## (drag the screen); it stays exactly where it was left and never recentres.
func _rig_camera(target: Car, xf: Transform3D, dt: float) -> void:
	var yaw := atan2(xf.basis.z.x, xf.basis.z.z)
	if _cam_snap:
		_cam_yaw_s = yaw
		_cam_dist_s = 0.0
		_cam_lift = 0.0
	_cam_yaw_s = lerp_angle(_cam_yaw_s, yaw, 1.0 - exp(-7.0 * dt))
	cam.near = 0.05
	var length := target.body_aabb.size.z if target.body_aabb.size.z > 0.5 else 4.6
	var height := target.body_aabb.size.y if target.body_aabb.size.y > 0.5 else 1.4
	target.set_cabin_view(cam_mode == 3)
	match cam_mode:
		0, 1, 5:
			var dist := length * 1.05 + 3.1
			var h := height + 1.0
			var yaw_c := _cam_yaw_s
			var pitch := 0.0
			var fov := 58.0
			var look_h := height * 0.62
			if target.is_bike and cam_mode == 0:
				# v43 bike chase: low and tight behind the rider (like a bike game),
				# a touch wider FOV for the sense of speed, lifts with a wheelie
				dist = 3.9
				h = 1.8
				fov = 64.0
				look_h = 1.05 + target.wheelie_frac() * 0.35
			elif target.is_bike and cam_mode == 1:
				dist = 5.6
				h = 2.3
				fov = 58.0
				look_h = 0.95 + target.wheelie_frac() * 0.3
			elif target.is_bike and cam_mode == 5:
				dist = 3.8
				yaw_c = _cam_yaw_s + orbit_yaw
				pitch = orbit_pitch
				h = 0.0
				fov = 55.0
				look_h = 0.8
			elif cam_mode == 1:
				dist = length * 1.45 + 4.2
				h = height * 1.75 + 1.3
				fov = 58.0
				look_h = height * 0.5
			elif cam_mode == 5:
				dist = length * 1.15 + 2.6
				yaw_c = _cam_yaw_s + orbit_yaw
				pitch = orbit_pitch
				h = 0.0
				fov = 60.0
				look_h = height * 0.5
			var back := Vector3(sin(yaw_c), 0, cos(yaw_c))
			var pivot := xf.origin + Vector3.UP * look_h
			var want: Vector3
			if cam_mode == 5:
				want = pivot - back * dist * cos(pitch) + Vector3.UP * dist * sin(pitch)
			else:
				want = xf.origin - back * dist + Vector3.UP * h
			# keep the camera out of walls: pull in instantly, ease back out
			var ray := PhysicsRayQueryParameters3D.create(pivot, want, 1)
			ray.exclude = [target.get_rid()]
			var hit := get_world_3d().direct_space_state.intersect_ray(ray)
			var allowed := 1.0
			if not hit.is_empty():
				allowed = clampf((pivot.distance_to(hit.position) - 0.3) / maxf(pivot.distance_to(want), 0.01), 0.25, 1.0)
			if _cam_dist_s == 0.0 or allowed < _cam_dist_s:
				_cam_dist_s = allowed
			else:
				_cam_dist_s = lerpf(_cam_dist_s, allowed, 1.0 - exp(-2.0 * dt))
			var pos := pivot + (want - pivot) * _cam_dist_s
			if pos.y < xf.origin.y + 0.35: pos.y = xf.origin.y + 0.35
			cam.global_position = pos
			var look := pivot
			if cam_mode != 5:
				look = xf.origin + Vector3.UP * look_h + Vector3(sin(_cam_yaw_s), 0, cos(_cam_yaw_s)) * 1.2
			if pos.distance_to(look) > 0.1:
				cam.look_at(look)
			if target.is_bike and cam_mode != 5:
				# v43: the horizon follows a little of the bike's lean
				cam.rotate_object_local(Vector3.FORWARD, -target._bike_lean_a * 0.22)
			cam.fov = fov
		2:
			# hood cam: rigidly mounted on the bonnet, horizon follows the car
			# (bikes: on the top yoke, just behind the clocks)
			if target.is_bike:
				# v43 bike "tank" cam: on the top yoke behind the clocks, leans
				# and lifts with the bike (wheelie = sky view)
				var bxf := xf * target.bike_pitch_xf()
				var pp := bxf * (target.hood_point + Vector3(0, -0.1, 0.1))
				# view tilts up only half the wheelie angle (road stays in sight)
				var vb := xf.basis * Basis(Vector3.RIGHT, -target.wheelie_a * 0.5) * Basis(Vector3.FORWARD, target._bike_lean_a * 0.6)
				cam.global_transform = Transform3D(vb * Basis(Vector3.UP, PI), pp)
				cam.rotate_object_local(Vector3.RIGHT, -0.08)
				cam.fov = 74.0
				cam.near = 0.03
			else:
				var p := xf * (target.hood_point + Vector3(0, 0.12, -0.15))
				cam.global_transform = Transform3D(xf.basis * Basis(Vector3.UP, PI), p)
				cam.rotate_object_local(Vector3.RIGHT, -0.05)
				cam.fov = 66.0
		3:
			# cockpit: driver's eye, locked to the car (no head sway, no auto-look)
			var eye := xf * target.cockpit_point
			if target.is_bike and driver_body and is_instance_valid(driver_body):
				# v42: rider's own eyes (head folded away), leaning with the bike
				var dsk := People.skeleton(driver_body)
				var hb := dsk.find_bone("Head") if dsk else -1
				if hb >= 0:
					var lb := target.bike_lean.global_transform.basis
					eye = People.bone_world(dsk, hb) + lb.y.normalized() * 0.07 + lb.z.normalized() * 0.1
			elif bool(target.profile.get("eye_head", false)) and driver_body and is_instance_valid(driver_body):
				# v45 microbus: the seat slides far forward to the upright wheel,
				# so the eye follows the seated driver's own head
				var dsk2 := People.skeleton(driver_body)
				var hb2 := dsk2.find_bone("Head") if dsk2 else -1
				if hb2 >= 0:
					eye = People.bone_world(dsk2, hb2) + xf.basis.y.normalized() * 0.07 - xf.basis.z.normalized() * 0.03
			cam.global_transform = Transform3D(xf.basis * Basis(Vector3.UP, PI), eye)
			# v45: microbus looks a touch toward the cabin centre (wheel + dash screen)
			cam.rotate_object_local(Vector3.UP, float(target.profile.get("view_yaw", 0.0)))
			cam.rotate_object_local(Vector3.RIGHT, float(target.profile.get("view_pitch", 0.035)))
			cam.fov = float(target.profile.get("view_fov", 76.0))
			# v60: clip the chest/shoulders right under the chin -- the road
			# must be visible, not the driver's own clothes
			cam.near = 0.12
		4:
			# top-down parking view: constant height, turns with the car
			var back := Vector3(sin(_cam_yaw_s), 0, cos(_cam_yaw_s))
			var hh := (7.0 if target.is_bike else 12.0) + length * 1.1
			cam.global_position = xf.origin - back * (hh * 0.30) + Vector3.UP * hh
			cam.look_at(xf.origin + back * 0.8)
			cam.fov = 52.0
	_cam_snap = false

# -------------------------------------------------------------------- UI --
func _build_theme() -> void:
	f_title = load("res://assets/fonts/Lalezar-Regular.ttf")
	f_num = load("res://assets/fonts/Rajdhani-Bold.ttf")
	f_sub = load("res://assets/fonts/ReemKufi_wght.ttf")
	for ff in [f_title, f_sub, font]:
		ff.fallbacks = [f_num]
	pass
	theme_ui = Theme.new()
	theme_ui.default_font = font
	theme_ui.default_font_size = 24
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(INK, 0.92)
	sb.set_corner_radius_all(24)
	sb.set_content_margin_all(24)
	sb.border_color = Color(GOLD, 0.5)
	sb.set_border_width_all(1)
	sb.border_width_top = 4
	sb.shadow_color = Color(0, 0, 0, 0.55)
	sb.shadow_size = 24
	theme_ui.set_stylebox("panel", "PanelContainer", sb)
	theme_ui.set_stylebox("panel", "Panel", sb)
	var bn := StyleBoxFlat.new()
	bn.bg_color = Color(0.075, 0.085, 0.115, 0.94)
	bn.set_corner_radius_all(10)
	bn.border_color = Color(GOLD, 0.45)
	bn.border_width_bottom = 3
	bn.border_width_left = 1
	bn.border_width_right = 1
	bn.border_width_top = 1
	bn.content_margin_left = 20
	bn.content_margin_right = 20
	bn.content_margin_top = 8
	bn.content_margin_bottom = 8
	bn.anti_aliasing = true
	var bh := bn.duplicate()
	bh.bg_color = Color(0.12, 0.13, 0.17, 0.96)
	bh.border_color = GOLD
	var bp := bn.duplicate()
	bp.bg_color = GOLD
	bp.border_color = GOLD.lightened(0.3)
	var bd := bn.duplicate()
	bd.bg_color = Color(0.06, 0.06, 0.07, 0.7)
	bd.border_color = Color(1, 1, 1, 0.08)
	theme_ui.set_stylebox("normal", "Button", bn)
	theme_ui.set_stylebox("hover", "Button", bh)
	theme_ui.set_stylebox("pressed", "Button", bp)
	theme_ui.set_stylebox("hover_pressed", "Button", bp)
	theme_ui.set_stylebox("disabled", "Button", bd)
	theme_ui.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	theme_ui.set_color("font_color", "Button", Color(0.95, 0.94, 0.9))
	theme_ui.set_color("font_hover_color", "Button", GOLD.lightened(0.35))
	theme_ui.set_color("font_pressed_color", "Button", INK)
	theme_ui.set_color("font_hover_pressed_color", "Button", INK)
	theme_ui.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.3))
	theme_ui.set_color("font_color", "Label", Color(0.96, 0.95, 0.92))
	theme_ui.set_color("font_outline_color", "Label", Color(0, 0, 0, 0.75))
	theme_ui.set_constant("outline_size", "Label", 4)
	var pbg := StyleBoxFlat.new()
	pbg.bg_color = Color(0, 0, 0, 0.5)
	pbg.set_corner_radius_all(6)
	var pfg := StyleBoxFlat.new()
	pfg.bg_color = GOLD
	pfg.set_corner_radius_all(6)
	theme_ui.set_stylebox("background", "ProgressBar", pbg)
	theme_ui.set_stylebox("fill", "ProgressBar", pfg)
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0, 0, 0, 0.6)
	track.set_corner_radius_all(6)
	track.content_margin_top = 4
	track.content_margin_bottom = 4
	var fill := track.duplicate()
	fill.bg_color = GOLD
	theme_ui.set_stylebox("slider", "HSlider", track)
	theme_ui.set_stylebox("grabber_area", "HSlider", fill)
	theme_ui.set_stylebox("grabber_area_highlight", "HSlider", fill)
	var grab := Image.create(28, 28, false, Image.FORMAT_RGBA8)
	for y in 28:
		for x in 28:
			var d := Vector2(x - 13.5, y - 13.5).length()
			grab.set_pixel(x, y, Color(1, 0.93, 0.78, clampf(12.5 - d, 0.0, 1.0)) if d < 9 else Color(GOLD, clampf(13.5 - d, 0.0, 1.0)))
	var gt := ImageTexture.create_from_image(grab)
	theme_ui.set_icon("grabber", "HSlider", gt)
	theme_ui.set_icon("grabber_highlight", "HSlider", gt)
	theme_ui.set_constant("separation", "VBoxContainer", 12)
	theme_ui.set_constant("separation", "HBoxContainer", 12)
	var sc := StyleBoxFlat.new()
	sc.bg_color = Color(GOLD, 0.5)
	sc.set_corner_radius_all(4)
	theme_ui.set_stylebox("grabber", "VScrollBar", sc)
	var scb := StyleBoxFlat.new()
	scb.bg_color = Color(1, 1, 1, 0.05)
	scb.set_corner_radius_all(4)
	scb.content_margin_left = 4
	theme_ui.set_stylebox("scroll", "VScrollBar", scb)

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	ui_root = Control.new()
	ui_root.theme = theme_ui
	ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui_root)
	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(hud)
	menu_layer = Control.new()
	menu_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(menu_layer)

	# instrument cluster: analogue gauges (photo bezel + drawn needles)
	var cluster := Control.new()
	cluster.name = "Cluster"
	cluster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(cluster)
	g_rpm = GaugeUI.new()
	g_rpm.title = "RPM"
	g_rpm.unit = "x1000"
	g_rpm.max_v = 8000.0
	g_rpm.major = 1000.0
	g_rpm.minor_div = 2
	g_rpm.num_scale = 0.001
	g_rpm.digital = false
	g_speed = GaugeUI.new()
	g_speed.title = "km/h"
	g_speed.max_v = 280.0
	g_speed.major = 40.0
	g_speed.minor_div = 4
	g_fuel = GaugeUI.new()
	g_fuel.title = tr2("FUEL", "بنزين")
	g_fuel.max_v = 100.0
	g_fuel.major = 50.0
	g_fuel.minor_div = 4
	g_fuel.labels = ["E", "½", "F"]
	g_fuel.low_red_to = 12.0
	g_fuel.digital = false
	g_fuel.start_deg = 150.0
	g_fuel.sweep_deg = 240.0
	for g in [g_rpm, g_speed, g_fuel]:
		g.num_font = f_num
		g.label_font = f_sub
		g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cluster.add_child(g)
	lbl_speed = Label.new()
	lbl_gear = Label.new()

	lbl_money = Label.new()
	lbl_money.position = Vector2(20, 12)
	lbl_money.add_theme_font_override("font", f_num)
	lbl_money.add_theme_font_size_override("font_size", 32)
	lbl_money.add_theme_color_override("font_color", GOLD)
	hud.add_child(lbl_money)
	lbl_info = Label.new()
	lbl_info.position = Vector2(20, 48)
	lbl_info.add_theme_font_size_override("font_size", 17)
	lbl_info.modulate = Color(1, 1, 1, 0.75)
	hud.add_child(lbl_info)

	mission_panel = PanelContainer.new()
	mission_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(mission_panel)
	lbl_mission = Label.new()
	lbl_mission.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_mission.add_theme_font_size_override("font_size", 22)
	mission_panel.add_child(lbl_mission)

	lbl_job = Label.new()
	lbl_job.position = Vector2(20, 76)
	lbl_job.add_theme_font_size_override("font_size", 20)
	lbl_job.add_theme_color_override("font_color", Color(1, 0.8, 0.3))
	hud.add_child(lbl_job)
	lbl_gps = Label.new()
	lbl_gps.position = Vector2(20, 104)
	lbl_gps.add_theme_font_size_override("font_size", 20)
	lbl_gps.add_theme_color_override("font_color", Color(0.45, 0.9, 1.0))
	hud.add_child(lbl_gps)

	lbl_toast = Label.new()
	lbl_toast.add_theme_font_override("font", f_title)
	lbl_toast.add_theme_font_size_override("font_size", 38)
	lbl_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	lbl_toast.modulate.a = 0.0
	hud.add_child(lbl_toast)

	ctx_btn = Button.new()
	ctx_btn.add_theme_font_size_override("font_size", 26)
	ctx_btn.visible = false
	ctx_btn.pressed.connect(_do_ctx)
	hud.add_child(ctx_btn)

	# minimap (v26: 2D baked map image instead of a second 3D render)
	var mframe := Panel.new()
	mframe.name = "MapFrame"
	mframe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mfs := StyleBoxFlat.new()
	mfs.bg_color = Color(0, 0, 0, 0.4)
	mfs.border_color = Color(GOLD, 0.7)
	mfs.set_border_width_all(2)
	mfs.set_corner_radius_all(14)
	mfs.shadow_color = Color(0, 0, 0, 0.5)
	mfs.shadow_size = 10
	mframe.add_theme_stylebox_override("panel", mfs)
	hud.add_child(mframe)
	minimap = MinimapScript.new()
	minimap.name = "Map"
	minimap.custom_minimum_size = Vector2(190, 190)
	minimap.size = Vector2(190, 190)
	minimap.tex = city.map_texture
	hud.add_child(minimap)

	# touch controls
	for n in ["wheel", "left", "right", "gas", "brake", "hand", "cam", "lights", "horn", "pause", "gear", "look", "ind_l", "ind_r", "hazard", "engine", "jobs", "map", "mirrors", "media", "wheelie", "door"]:
		var w := WheelUI.new()
		w.font = font
		w.mouse_filter = Control.MOUSE_FILTER_IGNORE
		w.font = f_num
		w.kind = {"wheel": "wheel", "gas": "pedal", "brake": "pedal", "gear": "selector", "engine": "engine"}.get(n, "button")
		w.label = {"left": "<", "right": ">", "gas": "gas", "brake": "brake", "hand": "P", "horn": "", "gear": "D", "jobs": "JOB"}.get(n, "")
		w.icon = {"left": "left", "right": "right", "ind_l": "left", "ind_r": "right", "hazard": "hazard", "cam": "cam", "lights": "lights", "pause": "pause", "map": "map", "mirrors": "mirror", "media": "music", "door": "door_out"}.get(n, "")
		if n == "look":
			w.visible = false
		# v51: one realistic photo style for every round button
		var ph: String = V51_PHOTO.get(n, "")
		if ph != "":
			w.photo = load("res://assets/ui/controls/v51/%s.png" % ph)
		if n == "door":
			w.visible = false   # v44: shown by _ctx_set (get in / get out)
		hud.add_child(w)
		touch[n] = {"rect": Rect2(), "node": w, "pressed": false}
	# v44: motorcycle handlebar controls -- right grip = throttle,
	# left grip = brake (and reverse once stopped)
	# v51: bike controls -- right thumb: throttle + brake buttons (no text),
	# left thumb: touch steering bar (replaces phone-tilt steering)
	for n in ["grip_l", "grip_r"]:
		var gb := WheelUI.new()
		gb.kind = "button"
		gb.font = f_num
		gb.photo = load("res://assets/ui/controls/v51/%s.png" % ("brake" if n == "grip_l" else "throttle"))
		gb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gb.visible = false
		hud.add_child(gb)
		touch[n] = {"rect": Rect2(), "node": gb, "pressed": false}
	var sb := SteerBar.new()
	sb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sb.visible = false
	hud.add_child(sb)
	touch["bsteer"] = {"rect": Rect2(), "node": sb, "pressed": false}
	for n in FOOT_KEYS:
		var fw: Control
		if n == "joy":
			fw = JoystickUI.new()
		else:
			var wb := WheelUI.new()
			wb.font = f_num
			wb.kind = "button"
			wb.label = {"run": "RUN"}.get(n, "")
			wb.icon = {"foot_l": "left", "foot_r": "right"}.get(n, "")
			fw = wb
		fw.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fw.visible = false
		hud.add_child(fw)
		touch[n] = {"rect": Rect2(), "node": fw, "pressed": false}
	_build_mirrors()
	_layout_hud()
	hud.visible = false

func _bar(parent: Node, cap: String) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	parent.add_child(b)
	return b

func _layout_hud() -> void:
	if hud == null:
		return
	var s := get_viewport().get_visible_rect().size
	var u := clampf(s.y / 720.0, 0.7, 2.0)
	var wheel_mode := String(Save.setting("steer_mode") if Save.setting("steer_mode") != null else "wheel")
	var top := 12 * u
	var bs := 70 * u
	var gap := 10 * u
	# v21: phone-sized photo controls. Wheel bottom-left, pedal box bottom-right
	# (brake left of gas, like a real footwell), shifter gate above the brake.
	var wsz := 300 * u
	var rects := {
		"wheel": Rect2(22 * u, s.y - wsz - 16 * u, wsz, wsz),
		"left": Rect2(30 * u, s.y - 170 * u, 140 * u, 140 * u),
		"right": Rect2(190 * u, s.y - 170 * u, 140 * u, 140 * u),
		"gas": Rect2(s.x - 118 * u, s.y - 226 * u, 100 * u, 200 * u),
		"brake": Rect2(s.x - 318 * u, s.y - 142 * u, 196 * u, 116 * u),
		"gear": Rect2(s.x - 300 * u, s.y - 452 * u, 124 * u, 290 * u),
		# v44: engine + handbrake in one column next to the shifter
		"engine": Rect2(s.x - 412 * u, s.y - 402 * u, 96 * u, 96 * u),
		"hand": Rect2(s.x - 404 * u, s.y - 290 * u, 80 * u, 80 * u),
		# v44: get in / get out -- a door icon on the driver's (left) side
		"door": Rect2(22 * u, 104 * u, 88 * u, 88 * u),
		# v43: bikes only -- right thumb, next to the throttle
		"wheelie": Rect2(s.x - 160 * u, s.y - 318 * u, 124 * u, 124 * u),
		# v51 bikes: medium round buttons, brake left of the throttle
		"grip_l": Rect2(s.x - 318 * u, s.y - 150 * u, 128 * u, 128 * u),
		"grip_r": Rect2(s.x - 172 * u, s.y - 178 * u, 152 * u, 152 * u),
		"bsteer": Rect2(26 * u, s.y - 170 * u, 440 * u, 140 * u),
		"pause": Rect2(s.x - 14 * u - bs, top, bs, bs),
		"cam": Rect2(s.x - 14 * u - gap - bs * 2, top, bs, bs),
		"lights": Rect2(s.x - 14 * u - gap * 2 - bs * 3, top, bs, bs),
		"map": Rect2(s.x - 14 * u - gap * 3 - bs * 4, top, bs, bs),
		"jobs": Rect2(-1000, -1000, 1, 1),   # v34: jobs moved to the main menu
		"mirrors": Rect2(s.x - 14 * u - gap * 4 - bs * 5, top, bs, bs),
		"media": Rect2(s.x - 14 * u - gap * 5 - bs * 6, top, bs, bs),
		"horn": Rect2(0, 0, 10, 10),
		"look": Rect2(s.x * 0.24, 90 * u, s.x * 0.52, s.y * 0.58),
		"ind_l": Rect2(30 * u, s.y - wsz - 104 * u, 78 * u, 78 * u),
		"hazard": Rect2(22 * u + wsz * 0.5 - 39 * u, s.y - wsz - 104 * u, 78 * u, 78 * u),
		"ind_r": Rect2(22 * u + wsz - 86 * u, s.y - wsz - 104 * u, 78 * u, 78 * u),
	}
	for n in rects.keys():
		var r: Rect2 = rects[n]
		touch[n].rect = r
		var w: Control = touch[n].node
		w.position = r.position
		w.size = r.size
	var js := 250 * u
	rects["joy"] = Rect2(36 * u, s.y - js - 30 * u, js, js)
	rects["run"] = Rect2(s.x - 170 * u, s.y - 190 * u, 140 * u, 140 * u)
	rects["foot_l"] = Rect2(s.x - 400 * u, s.y - 130 * u, 100 * u, 100 * u)
	rects["foot_r"] = Rect2(s.x - 290 * u, s.y - 130 * u, 100 * u, 100 * u)
	if touch.has("joy"):
		for n in FOOT_KEYS:
			touch[n].rect = rects[n]
			touch[n].node.position = rects[n].position
			touch[n].node.size = rects[n].size
	touch.horn.rect = Rect2(rects.wheel.get_center() - Vector2.ONE * wsz * 0.17, Vector2.ONE * wsz * 0.34)
	touch.horn.node.visible = false
	touch.wheel.node.visible = wheel_mode == "wheel"
	touch.left.node.visible = wheel_mode != "wheel"
	touch.right.node.visible = wheel_mode != "wheel"
	# instrument cluster: tach • speedo • fuel, top centre
	var big := 196.0 * u
	var sm := 140.0 * u
	g_rpm.size = Vector2(sm, sm)
	g_speed.size = Vector2(big, big)
	g_fuel.size = Vector2(sm, sm)
	var cx := s.x * 0.5
	g_speed.position = Vector2(cx - big * 0.5, 6 * u)
	g_rpm.position = Vector2(cx - big * 0.5 - sm * 0.92, 6 * u + big - sm - 4 * u)
	g_fuel.position = Vector2(cx + big * 0.5 - sm * 0.08, 6 * u + big - sm - 4 * u)
	var cl: Control = hud.get_node("Cluster")
	cl.position = Vector2.ZERO
	var mp: Control = hud.get_node("Map")
	mp.custom_minimum_size = Vector2(170, 170) * u
	mp.size = Vector2(170, 170) * u
	mp.position = Vector2(s.x - 186 * u, top + bs + 12 * u)
	var frame: Control = hud.get_node("MapFrame")
	frame.position = mp.position - Vector2(4, 4)
	frame.size = mp.size + Vector2(8, 8)
	mission_panel.reset_size()
	mission_panel.custom_minimum_size = Vector2(520, 0)
	mission_panel.position = Vector2(s.x * 0.5 - 260, 6 * u + big + 10)
	lbl_toast.position = Vector2(s.x * 0.5 - 300, s.y * 0.30)
	lbl_toast.size = Vector2(600, 60)
	ctx_btn.position = Vector2(s.x * 0.5 - 170, s.y * 0.62)
	ctx_btn.size = Vector2(340, 64)
	_layout_mirrors(s, u, 6 * u + big)
	_hud_bike = -1   # v44: re-apply the bike / car control set next frame
	_foot_hud()

func _exit_car_shot() -> void:
	await get_tree().create_timer(0.6).timeout
	_exit_car()

## v29: on foot only the joystick, RUN and the turn arrows (plus the top bar).
func _foot_hud() -> void:
	if hud == null or not touch.has("joy"):
		return
	for n in FOOT_KEYS:
		touch[n].node.visible = on_foot
	if on_foot:
		for n in ["wheel", "left", "right", "gas", "brake", "hand", "gear", "engine", "ind_l", "ind_r", "hazard", "horn", "wheelie", "grip_l", "grip_r", "bsteer"]:
			touch[n].node.visible = false
		_hud_bike = -1

func _input(ev: InputEvent) -> void:
	if not hud.visible:
		return
	if ev is InputEventScreenTouch:
		var e := ev as InputEventScreenTouch
		if e.pressed:
			if ctx_btn.visible and Rect2(ctx_btn.position, ctx_btn.size).has_point(e.position):
				return
			if media_panel and is_instance_valid(media_panel) and media_panel.get_global_rect().has_point(e.position):
				return
			for n in ["horn"] + touch.keys().filter(func(key): return key != "horn"):
				var w: Control = touch[n].node
				var r: Rect2 = touch[n].rect
				if (w.visible or n == "look" or n == "horn") and r.has_point(e.position):
					touch_owner[e.index] = n
					touch[n].pressed = true
					w.set("pressed", true)
					w.queue_redraw()
					if n == "joy":
						_joy_at(e.position)
					if n == "wheel":
						wheel_start_angle = (e.position - r.get_center()).angle()
					if n == "bsteer":
						w.call("set_from_x", e.position.x - r.position.x)
					if n == "gear":
						_gear_to(int(w.call("row_at", e.position.y - r.position.y)))
					else: _on_touch_tap(n)
					break
		elif touch_owner.has(e.index):
			var n: String = touch_owner[e.index]
			touch[n].pressed = false
			if n == "joy":
				joy_vec = Vector2.ZERO
				touch.joy.node.knob = Vector2.ZERO
			if n == "bsteer":
				touch.bsteer.node.call("release")
			touch[n].node.set("pressed", false)
			touch[n].node.queue_redraw()
			touch_owner.erase(e.index)
	elif ev is InputEventScreenDrag:
		var d := ev as InputEventScreenDrag
		if not touch_owner.has(d.index):
			return
		var n: String = touch_owner[d.index]
		var r: Rect2 = touch[n].rect
		if n == "joy":
			_joy_at(d.position)
		elif n == "bsteer":
			touch.bsteer.node.call("set_from_x", d.position.x - r.position.x)
		elif n == "wheel":
			var now_angle := (d.position-r.get_center()).angle()
			var delta := wrapf(now_angle-wheel_start_angle,-PI,PI)
			wheel_angle = clampf(wheel_angle+delta*1.7,-Car.STEERING_LOCK,Car.STEERING_LOCK)   # v31: quicker touch wheel
			wheel_start_angle = now_angle
		elif n == "gear":
			var gw = touch.gear.node
			var row: int = gw.row_at(d.position.y - r.position.y)
			if ["P","R","N","D"][row] != player.selector:
				_gear_to(row)
		elif n == "look" and cam_mode == 5:
			orbit_yaw = wrapf(orbit_yaw - d.relative.x * 0.008, -PI, PI)
			orbit_pitch = clampf(orbit_pitch + d.relative.y * 0.005, -0.05, 1.25)

func _joy_at(p: Vector2) -> void:
	var r: Rect2 = touch.joy.rect
	var v := (p - r.get_center()) / (r.size.x * 0.5 * 0.6)
	if v.length() > 1.0: v = v.normalized()
	if v.length() < 0.12: v = Vector2.ZERO
	joy_vec = v
	touch.joy.node.knob = v
	touch.joy.node.queue_redraw()

func _gear_to(row: int) -> void:
	var want: String = ["P","R","N","D"][row]
	if want == player.selector:
		return
	if not player.select_range(want):
		_toast(tr2("Stop before shifting", "قف قبل تغيير الفتيس"))
	else:
		touch.gear.node.label = player.selector
		touch.gear.node.queue_redraw()

func _on_touch_tap(n: String) -> void:
	match n:
		"cam": _cycle_cam()
		"door": _do_ctx()
		"lights": player.lights_on = not player.lights_on
		"pause": _show_pause()
		"ind_l": _toggle_ind(-1)
		"ind_r": _toggle_ind(1)
		"hazard": _toggle_ind(2)
		"engine": _toggle_engine()
		"jobs":
			pass
		"map":
			if mode == Mode.FREE:
				_open_map()
		"mirrors": _toggle_mirrors()
		"media": _toggle_media_panel()

func _show_hud(on: bool) -> void:
	hud.visible = on
	for c in menu_layer.get_children():
		c.queue_free()
	if on:
		_layout_hud()

var _hud_money := -1
var _hud_info_t := 0.0
func _update_hud() -> void:
	if player == null:
		return
	g_speed.value = player.speed_kmh
	g_rpm.value = player.rpm
	g_rpm.max_v = ceilf(player.max_rpm / 1000.0) * 1000.0
	g_rpm.red_from = player.max_rpm * 0.88
	g_rpm.lamp = player.selector + ("" if player.gear <= 0 else str(player.gear))
	g_rpm.lamp_on = false
	g_fuel.value = player.fuel
	g_fuel.lamp = tr2("ENGINE", "الموتور")
	g_fuel.lamp_on = player.damage > 65.0 or not player.engine_on
	if touch.gear.node.label != player.selector:
		touch.gear.node.label = player.selector
		touch.gear.node.queue_redraw()
	# v56: Arabic text shaping is expensive on weak CPUs -- only re-rasterize
	# these labels when their content really changes / 4x a second.
	var money_now := int(Save.data.money)
	if money_now != _hud_money:
		_hud_money = money_now
		lbl_money.text = _fmt_money(money_now)
	_hud_info_t -= get_process_delta_time()
	if _hud_info_t <= 0.0:
		_hud_info_t = 0.25
		var hh := int(time_of_day)
		var mm := int((time_of_day - hh) * 60)
		var flags := []
		if player.tcs_active: flags.append("TCS")
		if player.abs_active: flags.append("ABS")
		if not player.engine_on: flags.append(tr2("ENGINE OFF", "الموتور مقفول"))
		if player.damage > 65.0: flags.append(tr2("ENGINE DAMAGE", "عطل موتور"))
		lbl_info.text = "%02d:%02d   %s  %.1f km   %s" % [hh, mm, (tr2("Rain", "مطر") if raining else ""), float(Save.data.odometer), "  ".join(flags)]
	for nm in ["ind_l", "ind_r", "hazard"]:
		var want: int = {"ind_l": -1, "ind_r": 1, "hazard": 2}[nm]
		var act: bool = player.indicator == want and player.blink_on
		if touch[nm].node.active != act:
			touch[nm].node.active = act
			touch[nm].node.queue_redraw()
	touch.lights.node.active = player.lights_on
	touch.mirrors.node.active = mirrors_on
	if touch.engine.node.engine_on != player.engine_on:
		touch.engine.node.engine_on = player.engine_on
		touch.engine.node.queue_redraw()
	touch.jobs.node.visible = false
	touch.map.node.visible = mode == Mode.FREE
	if player.fuel < 10.0 and int(_elapsed) % 4 == 0 and _toast_t <= 0.0:
		_toast(tr2("Low fuel — find the gas station", "البنزين قرب يخلص — روح البنزينة"))

func _fmt_money(v: int) -> String:
	var s := str(v)
	var out := ""
	var c := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		c += 1
		if c % 3 == 0 and i > 0:
			out = "," + out
	return "$" + out

func _toast(t: String) -> void:
	lbl_toast.text = t
	_toast_t = 2.2

func _ctx_set(c: String) -> void:
	_ctx = c
	ctx_btn.visible = c != ""
	match c:
		"fuel": ctx_btn.text = tr2("Fill up — pump it yourself", "تموين — املأ بنفسك")
		"fueling": pass   # the sequence rewrites the button every frame
		"garage": ctx_btn.text = tr2("Open garage", "افتح الجراج")
		"lot": ctx_btn.text = tr2("Parking challenges", "تحديات الركن")
		"exit", "enter": ctx_btn.visible = false
	if touch.has("door"):
		var dn: Control = touch.door.node
		dn.visible = c == "exit" or c == "enter"
		var want := "door_in" if c == "enter" else "door_out"
		if dn.get("icon") != want:
			dn.set("icon", want)
			dn.queue_redraw()

func _service_cost() -> int:
	if player == null:
		return 0
	return int((100.0 - player.fuel) * 4.0 + player.damage * 10.0)

func _do_ctx() -> void:
	match _ctx:
		"fuel":
			if player.fuel >= 99.0:
				_toast(tr2("Tank is already full", "التانك مليان أصلاً"))
				_ctx_set("fuel")
			elif int(Save.data.money) < 10:
				_toast(tr2("Not enough money", "الفلوس مش كفاية"))
				_ctx_set("fuel")
			else:
				if _fuel_seq == null:
					_fuel_seq = FuelSeq.new()
				_fuel_seq.start(self)
		"fueling":
			if _fuel_seq != null:
				_fuel_seq.cancel = true
		"garage":
			_ctx_set("")
			open_garage()
		"lot":
			_ctx_set("")
			_show_career()
		"exit":
			_exit_car()
		"enter":
			_enter_car()

# ---------------------------------------------------------------- menus --
func _clear_menu() -> void:
	for c in menu_layer.get_children():
		c.queue_free()

const MENU_SUBS := {
	"Settings": "Sound, controls and graphics — your way", "الإعدادات": "ظبط الصوت والتحكم والجرافيك على مزاجك",
	"Credits & Licenses": "Thanks to everyone who made this game", "الحقوق والتراخيص": "شكر لكل اللي ساهم في اللعبة",
	"Paused": "Take a breath — the car is waiting", "إيقاف مؤقت": "خد نفسك… العربية مستنياك",
	"Choose your character": "Who's driving today?", "اختار شخصيتك": "اختار مين هيسوق النهارده",
	"Parking Career": "Park it right, collect the stars", "مراحل الركن": "اركن صح واجمع النجوم",
}

## v34 (ع الأسفلت): every menu page = decorated side banner (logo, title,
## subtitle, mashrabiya pattern) + content card. Returns the content VBox.
func _menu_panel(title: String, width := 520.0) -> VBoxContainer:
	_clear_menu()
	var vs := get_viewport().get_visible_rect().size
	var u := clampf(vs.y / 620.0, 0.75, 2.0)
	var en := tr2("en", "ar") == "en"
	if mode == Mode.MENU:
		var bgm := TextureRect.new()
		bgm.texture = TEX_MENU
		bgm.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bgm.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bgm.set_anchors_preset(Control.PRESET_FULL_RECT)
		menu_layer.add_child(bgm)
	var dim := TextureRect.new()
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	var dk := Color(0.01, 0.012, 0.03)
	gr.colors = PackedColorArray([Color(dk, 0.9 if en else 0.55), Color(dk, 0.62), Color(dk, 0.55 if en else 0.9)])
	gt.gradient = gr
	gt.fill_to = Vector2(1, 0)
	dim.texture = gt
	dim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dim.stretch_mode = TextureRect.STRETCH_SCALE
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_layer.add_child(dim)
	var pat := TextureRect.new()
	pat.texture = PATTERN
	pat.stretch_mode = TextureRect.STRETCH_TILE
	pat.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pat.set_anchors_preset(Control.PRESET_FULL_RECT)
	pat.modulate = Color(1, 1, 1, 0.045)
	pat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_layer.add_child(pat)
	var mg := MarginContainer.new()
	mg.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		mg.add_theme_constant_override("margin_" + side, int(16 * u))
	menu_layer.add_child(mg)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(18 * u))
	mg.add_child(row)
	# ---- side banner ----
	var bw := clampf(vs.x * 0.25, 200.0 * u, 330.0 * u)
	var ban := PanelContainer.new()
	ban.custom_minimum_size = Vector2(bw, 0)
	ban.clip_contents = true
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = Color(0.03, 0.03, 0.045, 0.88)
	bsb.set_corner_radius_all(int(22 * u))
	bsb.border_color = Color(GOLD, 0.65)
	bsb.set_border_width_all(1)
	if en:
		bsb.border_width_right = int(4 * u)
	else:
		bsb.border_width_left = int(4 * u)
	bsb.shadow_color = Color(0, 0, 0, 0.55)
	bsb.shadow_size = int(18 * u)
	ban.add_theme_stylebox_override("panel", bsb)
	var bpat := TextureRect.new()
	bpat.texture = PATTERN
	bpat.stretch_mode = TextureRect.STRETCH_TILE
	bpat.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bpat.modulate = Color(1, 1, 1, 0.13)
	bpat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ban.add_child(bpat)
	var bglow := TextureRect.new()
	var gt2 := GradientTexture2D.new()
	var gr2 := Gradient.new()
	gr2.colors = PackedColorArray([Color(0.02, 0.02, 0.03, 0.35), Color(0.02, 0.02, 0.03, 0.96)])
	gt2.gradient = gr2
	gt2.fill = GradientTexture2D.FILL_RADIAL
	gt2.fill_from = Vector2(0.5, 0.42)
	gt2.fill_to = Vector2(1.1, 1.1)
	bglow.texture = gt2
	bglow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bglow.stretch_mode = TextureRect.STRETCH_SCALE
	bglow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ban.add_child(bglow)
	var bv := VBoxContainer.new()
	bv.alignment = BoxContainer.ALIGNMENT_CENTER
	bv.add_theme_constant_override("separation", int(10 * u))
	var bm := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		bm.add_theme_constant_override("margin_" + side, int(18 * u))
	ban.add_child(bm)
	bm.add_child(bv)
	var lg := TextureRect.new()
	lg.texture = TEX_LOGO
	lg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	lg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	lg.custom_minimum_size = Vector2(0, minf(bw * 0.5, 130.0 * u))
	bv.add_child(lg)
	_gold_rule(bv, bw * 0.7)
	var tl := _lbl(title, f_title, int(clampf(46.0 * u, 30.0, 70.0)), GOLD)
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	tl.add_theme_constant_override("outline_size", 10)
	bv.add_child(tl)
	var sub := _lbl(String(MENU_SUBS.get(title, tr2("Drive • Deliver • The city is yours", "سوق • وصّل • المدينة مدينتك"))), font, int(18 * u), Color(0.95, 0.9, 0.8, 0.85))
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bv.add_child(sub)
	var chip := _lbl("  " + _fmt_money(int(Save.data.money)) + "  ", f_num, int(22 * u), GOLD)
	var csb := StyleBoxFlat.new()
	csb.bg_color = Color(GOLD, 0.1)
	csb.border_color = Color(GOLD, 0.5)
	csb.set_border_width_all(1)
	csb.set_corner_radius_all(int(20 * u))
	csb.set_content_margin_all(6 * u)
	chip.add_theme_stylebox_override("normal", csb)
	var cc := CenterContainer.new()
	cc.add_child(chip)
	bv.add_child(cc)
	# ---- content card ----
	var p := PanelContainer.new()
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var avail := vs.x - bw - 60.0 * u
	p.custom_minimum_size = Vector2(minf(maxf(width, 520.0) * minf(u, 1.25), avail), 0)
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.035, 0.038, 0.05, 0.93)
	psb.set_corner_radius_all(int(22 * u))
	psb.border_color = Color(GOLD, 0.35)
	psb.set_border_width_all(1)
	psb.border_width_top = int(4 * u)
	psb.shadow_color = Color(0, 0, 0, 0.6)
	psb.shadow_size = int(24 * u)
	psb.set_content_margin_all(22 * u)
	p.add_theme_stylebox_override("panel", psb)
	if en:
		row.add_child(ban)
		row.add_child(p)
	else:
		row.add_child(p)
		row.add_child(ban)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p.add_child(sc)
	_touch_scroll(sc)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", int(12 * u))
	sc.add_child(v)
	v.resized.connect(func():
		if is_instance_valid(sc):
			sc.custom_minimum_size.y = minf(v.size.y, vs.y - 32.0 * u - 44.0 * u))
	_pop_in(p)
	ban.modulate.a = 0.0
	var tw := ban.create_tween()
	tw.tween_property(ban, "modulate:a", 1.0, 0.3)
	sfx.play_ui(true)
	return v

## card-styled row used by settings
func _row_card(parent: Node) -> HBoxContainer:
	var pc := PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.045)
	sb.border_color = Color(GOLD, 0.2)
	sb.set_border_width_all(1)
	if tr2("en", "ar") == "en":
		sb.border_width_left = 4
	else:
		sb.border_width_right = 4
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	pc.add_theme_stylebox_override("panel", sb)
	parent.add_child(pc)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	pc.add_child(h)
	return h

func _btn(parent: Node, text: String, cb: Callable, size_px := 26) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size_px)
	b.custom_minimum_size = Vector2(0, 56)
	b.pressed.connect(func(): sfx.play_ui())
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

func _intro_done() -> void:
	if _intro_on and mode == Mode.MENU:
		_show_main_menu()

func _show_main_menu() -> void:
	_intro_on = false
	mode = Mode.MENU
	city_mode = ""
	_cancel_job()
	hud.visible = false
	Bgm.play("menu")
	if garage_car and is_instance_valid(garage_car):
		garage_car.queue_free()
		garage_car = null
	if garage_room:
		garage_room.visible = false
	_set_traffic_enabled(true)
	if player and is_instance_valid(player):
		player.queue_free()
		player = null
	sfx.set_car(null)
	_clear_menu()
	var s := get_viewport().get_visible_rect().size
	var bg := TextureRect.new()
	bg.texture = TEX_MENU
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_layer.add_child(bg)
	# slow "ken burns" drift on the background
	bg.pivot_offset = s * 0.5
	var bt := bg.create_tween().set_loops()
	bt.tween_property(bg, "scale", Vector2(1.06, 1.06), 14.0).set_trans(Tween.TRANS_SINE)
	bt.tween_property(bg, "scale", Vector2.ONE, 14.0).set_trans(Tween.TRANS_SINE)
	var shade := TextureRect.new()
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	gr.colors = PackedColorArray([Color(0.01, 0.012, 0.03, 0.82), Color(0.01, 0.012, 0.03, 0.35), Color(0.01, 0.012, 0.03, 0.9)])
	gt.gradient = gr
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	shade.texture = gt
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_layer.add_child(shade)
	var u := clampf(s.y / 620.0, 0.75, 2.0)
	var root := MarginContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		root.add_theme_constant_override("margin_" + side, int((14 if side == "top" else 22) * u))
	menu_layer.add_child(root)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", int(12 * u))
	root.add_child(col)
	# --- top bar: logo • money • settings • credits ---
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", int(12 * u))
	col.add_child(top)
	var logo := TextureRect.new()
	logo.texture = TEX_LOGO
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(250, 110) * u
	top.add_child(logo)
	var tag := _lbl(tr2("Drive • Deliver • Own the city", "سوق • وصّل • المدينة مدينتك"), f_sub, int(20 * u), Color(1, 0.88, 0.62, 0.9), HORIZONTAL_ALIGNMENT_LEFT)
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(tag)
	var chip := PanelContainer.new()
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var csb := StyleBoxFlat.new()
	csb.bg_color = Color(INK, 0.78)
	csb.border_color = Color(GOLD, 0.6)
	csb.set_border_width_all(1)
	csb.set_corner_radius_all(int(28 * u))
	csb.content_margin_left = 18 * u
	csb.content_margin_right = 18 * u
	csb.content_margin_top = 6 * u
	csb.content_margin_bottom = 6 * u
	chip.add_theme_stylebox_override("panel", csb)
	top.add_child(chip)
	var ch := HBoxContainer.new()
	chip.add_child(ch)
	ch.add_child(_lbl(_fmt_money(int(Save.data.money)), f_num, int(28 * u), GOLD))
	ch.add_child(_lbl("•", f_num, int(22 * u), Color(1, 1, 1, 0.4)))
	ch.add_child(_lbl(Save.CARS[Save.data.selected].name, f_num, int(22 * u)))
	var sb := _icon_btn(top, "gear", tr2("Settings", "الإعدادات"), _show_settings, u)
	sb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var cb := _icon_btn(top, "info", tr2("Credits & Licenses", "الحقوق والتراخيص"), _show_credits, u)
	cb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# --- main area: 4 mode cards + garage / character tiles ---
	var mid := HBoxContainer.new()
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", int(14 * u))
	col.add_child(mid)
	var side := VBoxContainer.new()
	side.custom_minimum_size.x = clampf(s.x * 0.25, 230.0, 360.0 * u)
	side.add_theme_constant_override("separation", int(14 * u))
	mid.add_child(side)
	var stars_got := 0
	for k in Save.data.stars.keys():
		stars_got += int(Save.data.stars[k])
	var cards := HBoxContainer.new()
	cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards.add_theme_constant_override("separation", int(14 * u))
	mid.add_child(cards)
	var modes := [
		["mode_delivery", tr2("Delivery", "دليفري"), tr2("Deliver before the clock runs out", "وصّل الطلب قبل الوقت ما يخلص"), func(): _start_city_mode("delivery"), Color(0.95, 0.35, 0.25)],
		["mode_taxi", tr2("Taxi Driver", "سواق تاكسي"), tr2("Pick up passengers and earn", "وصّل الزباين واكسب فلوس"), func(): _start_city_mode("taxi"), Color(0.98, 0.82, 0.25)],
		["mode_micro", tr2("Microbus Driver", "سواق ميكروباص"), tr2("Run the line, fill the seats", "لِم الركاب على الخط واكسب"), _start_micro_mode, Color(0.3, 0.6, 1.0)],
		["mode_free", tr2("Free Roam", "تجوّل في المدينة"), tr2("Cruise the streets of Cairo", "لف في شوارع القاهرة براحتك"), start_free_roam, Color(0.25, 0.85, 0.65)],
	]
	if tr2("en", "ar") == "en":
		modes.reverse()
	var i := 0
	for m in modes:
		var c := _image_card(cards, load("res://assets/ui/asphalt/%s.jpg" % m[0]), m[1], m[2], m[3], m[4], u, true)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_card_enter(c, i)
		i += 1
	if tr2("en", "ar") == "en":
		mid.move_child(side, 1)
	var g := _image_card(side, load("res://assets/ui/asphalt/tile_garage.jpg"), tr2("Garage", "الجراج"), tr2("Mechanic shop — upgrade & paint", "ورشة الميكانيكي — طوّر عربيتك"), open_garage, GOLD, u, false)
	g.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_card_enter(g, 4)
	# v40: character picker is back, right under the garage (60 real people)
	var chc := _image_card(side, load("res://assets/ui/asphalt/tile_chars.jpg"), tr2("Characters", "الشخصيات"), tr2("%d people — dress your driver", "%d شخصية — لبّس السواق على ذوقك") % People.all_ids().size(), _show_characters, Color(0.3, 0.75, 1.0), u, false)
	chc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_card_enter(chc, 5)

## v34: menu helpers --------------------------------------------------------
## v45: microbus line — always driven in the microbus
const MICRO_ID := "hiace"
const MICRO_SEATS := 14
const MICRO_FARE := 90
func _start_micro_mode() -> void:
	if Save.CARS.has(MICRO_ID):
		if not MICRO_ID in Save.data.owned: Save.data.owned.append(MICRO_ID)
		Save.data.selected = MICRO_ID
		Save.save()
	_start_city_mode("micro")

func _start_city_mode(kind: String) -> void:
	start_free_roam()
	city_mode = kind
	_start_job(kind)

func _card_enter(c: Control, i: int) -> void:
	c.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_interval(0.06 * i)
	tw.tween_property(c, "modulate:a", 1.0, 0.35)

func _image_card(parent: Node, tex: Texture2D, title: String, sub: String, cb: Callable, accent: Color, u: float, tall: bool) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.flat = true
	for st in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.custom_minimum_size = Vector2(120, 140) * u
	b.clip_contents = true
	parent.add_child(b)
	var img := ColorRect.new()
	img.set_anchors_preset(Control.PRESET_FULL_RECT)
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = CARD_SHADER
	mat.set_shader_parameter("photo", tex)
	mat.set_shader_parameter("tex_size", tex.get_size())
	mat.set_shader_parameter("radius", 18.0 * u)
	mat.set_shader_parameter("accent", accent)
	mat.set_shader_parameter("fade_from", 0.45 if tall else 0.3)
	img.material = mat
	b.add_child(img)
	img.resized.connect(func(): mat.set_shader_parameter("rect_size", img.size))
	# colour strip + title + subtitle at the bottom
	var box := VBoxContainer.new()
	box.anchor_left = 0.0
	box.anchor_right = 1.0
	box.anchor_top = 1.0
	box.anchor_bottom = 1.0
	box.offset_left = 12 * u
	box.offset_right = -12 * u
	box.offset_top = -(100 if tall else 96) * u
	box.offset_bottom = -10 * u
	box.alignment = BoxContainer.ALIGNMENT_END
	box.add_theme_constant_override("separation", int(2 * u))
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(box)
	var strip := ColorRect.new()
	strip.color = accent
	strip.custom_minimum_size = Vector2(46, 4) * u
	strip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if tall else (Control.SIZE_SHRINK_END if tr2("en", "ar") == "ar" else Control.SIZE_SHRINK_BEGIN)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(strip)
	var al := HORIZONTAL_ALIGNMENT_CENTER if tall else (HORIZONTAL_ALIGNMENT_RIGHT if tr2("en", "ar") == "ar" else HORIZONTAL_ALIGNMENT_LEFT)
	var t := _lbl(title, f_title, int((34 if tall else 30) * u), Color(1, 0.97, 0.9), al)
	t.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	t.add_theme_constant_override("outline_size", int(8 * u))
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(t)
	var st := _lbl(sub, font, int(15 * u), Color(1, 1, 1, 0.8), al)
	st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	st.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(st)
	var hv := func(on: bool):
		var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_method(func(x): mat.set_shader_parameter("hover", x), 1.0 - float(on), float(on), 0.25)
	b.mouse_entered.connect(hv.bind(true))
	b.mouse_exited.connect(hv.bind(false))
	b.button_down.connect(func():
		b.pivot_offset = b.size * 0.5
		create_tween().tween_property(b, "scale", Vector2(0.97, 0.97), 0.08))
	b.button_up.connect(func(): create_tween().tween_property(b, "scale", Vector2.ONE, 0.12))
	b.pressed.connect(func(): sfx.play_ui(true))
	b.pressed.connect(cb)
	return b

func _icon_btn(parent: Node, kind: String, text: String, cb: Callable, u: float) -> Button:
	var b := _btn(parent, "", cb, int(19 * u))
	b.text = text
	b.custom_minimum_size = Vector2(0, 52 * u)
	for stn in ["normal", "hover", "pressed", "hover_pressed"]:
		var pl := _pill(Color(INK, 0.8) if stn == "normal" else (Color(0.12, 0.12, 0.16, 0.95) if stn == "hover" else GOLD), GOLD if stn != "normal" else Color(GOLD, 0.55), u)
		pl.content_margin_left = 50 * u
		b.add_theme_stylebox_override(stn, pl)
	var ic := Control.new()
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.position = Vector2(12, 12) * u
	ic.size = Vector2(28, 28) * u
	ic.draw.connect(func():
		var r := ic.size.x * 0.5
		var m := ic.size * 0.5
		if kind == "gear":
			for k in 8:
				var a := TAU * k / 8.0
				ic.draw_line(m + Vector2(cos(a), sin(a)) * r * 0.55, m + Vector2(cos(a), sin(a)) * r * 0.98, GOLD, r * 0.32)
			ic.draw_circle(m, r * 0.68, GOLD)
			ic.draw_circle(m, r * 0.3, INK)
		else:
			ic.draw_arc(m, r * 0.9, 0, TAU, 32, GOLD, 2.5 * u, true)
			ic.draw_circle(m + Vector2(0, -r * 0.42), r * 0.13, GOLD)
			ic.draw_line(m + Vector2(0, -r * 0.12), m + Vector2(0, r * 0.5), GOLD, r * 0.22))
	b.add_child(ic)
	return b

func _pill(bgc: Color, bc: Color, u: float) -> StyleBoxFlat:
	var p := StyleBoxFlat.new()
	p.bg_color = bgc
	p.border_color = bc
	p.set_border_width_all(1)
	p.border_width_bottom = 3
	p.set_corner_radius_all(int(26 * u))
	p.content_margin_left = 16 * u
	p.content_margin_right = 18 * u
	p.anti_aliasing = true
	return p

func _show_credits() -> void:
	var v := _menu_panel(tr2("Credits & Licenses", "الحقوق والتراخيص"), 900)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, maxf(200.0, get_viewport().get_visible_rect().size.y - 230.0))
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	_touch_scroll(sc)
	var l := RichTextLabel.new()
	l.fit_content = true
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_override("bold_font", f_title)
	l.add_theme_color_override("default_color", Color(0.93, 0.9, 0.84))
	l.add_theme_constant_override("line_separation", 6)
	l.bbcode_enabled = true
	var t := tr2("[b]3D car models belong to their original authors.[/b] Used here for personal, offline, non-commercial play only.\nCollection: github.com/Vivekkk-1/3D-Models\n\n", "[b]موديلات العربيات ملك أصحابها الأصليين.[/b] مستخدمة هنا للعب الشخصي أوفلاين وغير تجاري فقط.\nالمجموعة: github.com/Vivekkk-1/3D-Models\n\n")
	for id in Save.CARS:
		var c: Dictionary = Save.CARS[id]
		if c.has("author"):
			t += "[color=#e0b45a]◆[/color] [b]%s[/b] — %s  [color=#9aa]( %s, Sketchfab )[/color]\n" % [c.name, c.author, c.license]
	t += "\n• " + tr2("City: procedural downtown (roads, signals, buildings, canal & bridges) — original work", "المدينة: وسط البلد مبني بالكامل بالكود (طرق، إشارات، مباني، ترعة وكباري) — شغل أصلي") + "\n• Engine: Godot Engine — MIT"
	t += "\n• " + tr2("Logo, menu art, mode cards and garage backdrop: original artwork made for ع الأسفلت", "اللوجو وصور القوائم وكروت الأنماط وخلفية الورشة: رسومات أصلية معمولة لـ ع الأسفلت")
	t += "\n• " + tr2("Music (loading, menu, garage, results): original oriental tracks (maqam Hijaz / Kurd / Rast) composed for ع الأسفلت", "الموسيقى (التحميل، الرئيسية، الجراج، النتيجة): مقطوعات شرقية أصلية (مقام حجاز / كرد / راست) معمولة لـ ع الأسفلت")
	t += "\n• " + tr2("Fonts: Cairo, Lalezar, Reem Kufi, Rajdhani — SIL Open Font License", "الخطوط: Cairo و Lalezar و Reem Kufi و Rajdhani — رخصة SIL المفتوحة")
	t += "\n• " + tr2("Radio: Holy Quran Radio, Cairo (live stream)", "الراديو: إذاعة القرآن الكريم من القاهرة (بث مباشر)") + "\n\n"
	t += tr2("Models marked BY-NC may not be used in any commercial or sold product.", "الموديلات المكتوب عليها NC ممنوع استخدامها في أي منتج تجاري أو بيعها.")
	l.text = t
	sc.add_child(l)
	var cbk := _btn(v, tr2("Back", "رجوع"), _show_main_menu)
	cbk.add_theme_stylebox_override("normal", _hero_box())
	cbk.add_theme_color_override("font_color", INK)

func _show_career() -> void:
	var prev_mode := mode
	if prev_mode == Mode.FREE:
		hud.visible = false
	var v := _menu_panel(tr2("Parking Career", "مراحل الركن"), 900)
	var scr := ScrollContainer.new()
	scr.custom_minimum_size = Vector2(0, minf(420.0, get_viewport().get_visible_rect().size.y - 280.0))
	scr.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scr)
	_touch_scroll(scr)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scr.add_child(grid)
	for i in levels.size():
		var L: Dictionary = levels[i]
		var st := int(Save.data.stars.get(str(i), 0))
		var unlocked := i == 0 or int(Save.data.stars.get(str(i - 1), 0)) > 0
		var b := Button.new()
		b.custom_minimum_size = Vector2(198, 118)
		b.disabled = not unlocked
		b.pressed.connect(func(): sfx.play_ui())
		b.pressed.connect(start_mission.bind(i))
		grid.add_child(b)
		var num := _lbl(str(i + 1), f_num, 40, GOLD if unlocked else Color(1, 1, 1, 0.25), HORIZONTAL_ALIGNMENT_LEFT)
		num.position = Vector2(14, 4)
		num.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(num)
		var nm := _lbl(tr2(L.name[0], L.name[1]) if unlocked else tr2("Locked", "مقفولة"), font, 17, Color(1, 1, 1, 0.92 if unlocked else 0.35))
		nm.position = Vector2(8, 52)
		nm.size = Vector2(182, 28)
		nm.clip_text = true
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(nm)
		var stars := Control.new()
		stars.position = Vector2(54, 84)
		stars.size = Vector2(90, 24)
		stars.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stars.draw.connect(_draw_stars.bind(stars, st, 11.0))
		b.add_child(stars)
	_btn(v, tr2("Back", "رجوع"), func():
		if prev_mode == Mode.FREE:
			_show_hud(true)
		else:
			_show_main_menu())

func _show_settings() -> void:
	var v0 := _menu_panel(tr2("Settings", "الإعدادات"), 980)
	var st: Dictionary = Save.data.settings
	var v := GridContainer.new()
	v.columns = 2
	v.add_theme_constant_override("h_separation", 34)
	v.add_theme_constant_override("v_separation", 14)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v0.add_child(v)
	_setting_row(v, tr2("Language", "اللغة"), tr2("English", "عربي"), func():
		st.lang = "en" if st.lang == "ar" else "ar"
		Save.save()
		_show_settings())
	var sm := String(st.get("steer_mode", "wheel"))
	_setting_row(v, tr2("Steering", "التوجيه"), (tr2("Wheel", "دركسيون") if sm == "wheel" else tr2("Arrows", "أسهم")), func():
		st.steer_mode = "buttons" if sm == "wheel" else "wheel"
		Save.save()
		_show_settings())
	_setting_row(v, tr2("Traction control", "التحكم في الجر"), (tr2("On", "شغال") if st.get("tcs", true) else tr2("Off", "مقفول")), func():
		st.tcs = not st.get("tcs", true)
		Save.save()
		_show_settings())
	_setting_row(v, tr2("Graphics", "الجرافيك"), [tr2("Low", "ضعيف"), tr2("Medium", "متوسط"), tr2("High", "عالي"), tr2("Ultra", "فائق")][clampi(int(st.quality), 0, 3)], func():
		st.quality = (int(st.quality) + 1) % 4
		_apply_quality()
		Save.save()
		_show_settings())
	_slider_row(v, tr2("Steering sensitivity", "حساسية الدركسيون"), 0.5, 2.0, 0.1, float(st.sens), func(x):
		st.sens = x
		Save.save())
	_slider_row(v, tr2("Sound effects", "صوت المؤثرات"), 0.0, 1.0, 0.05, float(st.vol), func(x):
		st.vol = x
		sfx.master = x
		audio._base_db = linear_to_db(x * 0.6 + 0.001) - 6.0
		Save.save())
	_setting_row(v, tr2("Music", "الموسيقى"), (tr2("On", "شغالة") if st.get("music", true) else tr2("Off", "مقفولة")), func():
		st.music = not st.get("music", true)
		Save.save()
		Bgm.refresh_volume()
		_show_settings())
	_slider_row(v, tr2("Music volume", "صوت الموسيقى"), 0.0, 1.0, 0.05, float(st.get("music_vol", 0.7)), func(x):
		st.music_vol = x
		Bgm.refresh_volume()
		Save.save())
	var bk := _btn(v0, tr2("Back", "رجوع"), _show_main_menu)
	bk.add_theme_stylebox_override("normal", _hero_box())
	bk.add_theme_color_override("font_color", INK)

## Graphics presets. Low = phones (default on mobile), Medium, High.
var _fog_base := 0.0022
var _res_max := 1.0
func _apply_quality() -> void:
	var q := clampi(int(Save.setting("quality")), 0, 3)
	var mobile := OS.has_feature("mobile")
	sun.shadow_enabled = q > 0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if q < 2 else (DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if q == 2 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS)
	sun.directional_shadow_max_distance = [30.0, 45.0, 110.0, 180.0][q]
	sun.shadow_blur = [1.0, 1.0, 1.2, 1.5][q]
	env.glow_enabled = q >= 2
	env.adjustment_enabled = q > 0
	env.ssao_enabled = q == 3 and not mobile
	env.ssil_enabled = false
	env.sdfgi_enabled = false
	_res_max = ([0.55, 0.72, 0.9, 1.0] if mobile else [0.7, 0.88, 1.0, 1.0])[q]
	get_viewport().scaling_3d_scale = _res_max
	get_viewport().msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][q]
	get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if q == 1 else Viewport.SCREEN_SPACE_AA_DISABLED
	get_viewport().use_debanding = q == 3
	# sharper textures (dash screen, plates, signs) on high presets
	get_viewport().texture_mipmap_bias = [0.0, 0.0, -0.4, -0.8][q]
	get_viewport().mesh_lod_threshold = [8.0, 3.0, 1.0, 0.5][q]
	cam.far = [320.0, 520.0, 1000.0, 1400.0][q]
	_fog_base = [0.0062, 0.0038, 0.0022, 0.0018][q]
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 4096, 8192 if not mobile else 4096][q], true)
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][q])
	CityScript.lamp_budget = [2, 6, 8, 12][q]
	if Save.low_end() and q == 0:
		# v49 weak phones: lower render scale, shorter view, no shadows/fog-glow
		_res_max = 0.58
		get_viewport().scaling_3d_scale = _res_max
		# v56: swap mesh LODs much earlier -- biggest vertex saver on old GPUs
		get_viewport().mesh_lod_threshold = 14.0
		# v50: view distance back to 320 m with a light fog veil at the edge
		cam.far = 280.0
		env.fog_enabled = true
		_fog_base = 0.0055
		env.fog_density = _fog_base
		sun.shadow_enabled = false
		env.adjustment_enabled = false
		CityScript.lamp_budget = 1
	Car.screen_quality = q
	if player and player.has_method("apply_screen_quality"):
		player.apply_screen_quality()
	_daylight_t = 0.0

## Shrinks every detail draw distance on lower presets (done once at start).
func _scale_visibility() -> void:
	var f: float = [0.5, 0.8, 1.0, 1.25][clampi(int(Save.setting("quality")), 0, 3)]
	if Save.low_end():
		f = minf(f, 0.32)
	if is_equal_approx(f, 1.0):
		return
	var stack: Array = [city]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is GeometryInstance3D and (n as GeometryInstance3D).visibility_range_end > 0.0 and not (n is Car):
			var g := n as GeometryInstance3D
			# v50: big buildings / facades / shop fronts (>= 150 m) are never
			# shrunk -- they popped in right next to the player on weak phones.
			# Small details keep at least 60 m.
			if g.visibility_range_begin <= 0.0 and g.visibility_range_end < 150.0:
				g.visibility_range_end = maxf(g.visibility_range_end * f, 45.0 if Save.low_end() else 60.0)
		stack.append_array(n.get_children())

## v26: parked cars in the baked city kept the bake-time swap distance (and
## _scale_visibility shrank their bodies but not their stand-ins, leaving a
## gap where parked cars vanished). Re-apply the quality's swap distance.

## v56: the bake scatters thousands of tiny MultiMeshInstance3D nodes (one per
## building per prop type -- ~5k draw calls downtown). Merge them by
## (mesh, material, range, 150 m cell) so identical props render in a handful
## of draws while culling stays local.
func _merge_city_multimeshes() -> void:
	var t0 := Time.get_ticks_msec()
	var groups := {}
	var stack: Array = [city]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MultiMeshInstance3D:
			var mmi := n as MultiMeshInstance3D
			var mm := mmi.multimesh
			if mm == null or mm.mesh == null or mm.use_custom_data or mm.instance_count == 0:
				continue
			var mat_id := 0
			if mm.mesh.get_surface_count() > 0 and mm.mesh.surface_get_material(0):
				mat_id = mm.mesh.surface_get_material(0).get_instance_id()
			var o := mmi.global_position
			var key := "%s|%s|%s|%s|%s|%d|%d" % [
				mm.mesh.get_instance_id(), mm.use_colors, mat_id,
				mmi.material_override.get_instance_id() if mmi.material_override else 0,
				mmi.visibility_range_end, int(floor(o.x / 150.0)), int(floor(o.z / 150.0))]
			if not groups.has(key):
				groups[key] = {"mesh": mm.mesh, "colors": mm.use_colors, "mat": mmi.material_override, "range": mmi.visibility_range_end, "xf": [], "col": [], "nodes": []}
			var g: Dictionary = groups[key]
			var base := mmi.global_transform
			for i in mm.instance_count:
				(g.xf as Array).append(base * mm.get_instance_transform(i))
				if mm.use_colors:
					(g.col as Array).append(mm.get_instance_color(i))
			(g.nodes as Array).append(mmi)
		else:
			stack.append_array(n.get_children())
	var merged := 0
	var removed := 0
	for key in groups:
		var g: Dictionary = groups[key]
		var gnodes: Array = g.nodes
		if gnodes.size() < 2:
			continue
		var mm2 := MultiMesh.new()
		mm2.transform_format = MultiMesh.TRANSFORM_3D
		mm2.use_colors = g.colors
		mm2.mesh = g.mesh
		var xfs: Array = g.xf
		mm2.instance_count = xfs.size()
		var cols: Array = g.col
		for i in xfs.size():
			mm2.set_instance_transform(i, xfs[i])
			if g.colors:
				mm2.set_instance_color(i, cols[i])
		var host := MultiMeshInstance3D.new()
		host.name = "MMMerged"
		host.multimesh = mm2
		if g.mat:
			host.material_override = g.mat
		var r: float = g.range
		# tiny props with no range cap (windows) would now span a whole cell;
		# on weak phones they are sub-pixel past ~140 m anyway.
		if r <= 0.0 and Save.low_end():
			r = 140.0
		host.visibility_range_end = r
		city.add_child(host)
		merged += 1
		removed += gnodes.size() - 1
		for old in gnodes:
			(old as Node).queue_free()
	print("v56 mm-merge: %d merged nodes, %d originals removed, %d ms" % [merged, removed, Time.get_ticks_msec() - t0])

func _apply_parked_hlod() -> void:
	var stack: Array = [city]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Node3D and n.has_meta("body_aabb") and not (n is Car):
			var body := n.get_node_or_null("Body") as GeometryInstance3D
			if body:
				var pivots := []
				for k in 4:
					var w := n.get_node_or_null("W%d" % k)
					if w: pivots.append(w)
				var proxy := n.get_node_or_null("Proxy") as GeometryInstance3D
				Car.apply_hlod([body], pivots, proxy)
				if proxy:
					proxy.visibility_range_end = 180.0
			continue
		stack.append_array(n.get_children())

## Dynamic resolution: if the phone can't hold ~55 fps the 3D image gets a
## little softer instead of stuttering; recovers when there is headroom.
var _fps_t := 0.0
var _fps_frames := 0
func _dynamic_resolution(dt: float) -> void:
	_fps_t += dt
	_fps_frames += 1
	if _fps_t < 1.0:
		return
	var fps := _fps_frames / _fps_t
	_fps_t = 0.0
	_fps_frames = 0
	var vp := get_viewport()
	if fps < 50.0:
		vp.scaling_3d_scale = maxf(0.45 if Save.low_end() else 0.5, vp.scaling_3d_scale - 0.05)
	elif fps > 58.0 and vp.scaling_3d_scale < _res_max:
		vp.scaling_3d_scale = minf(_res_max, vp.scaling_3d_scale + 0.025)

## Traffic far from the player sleeps (no physics); it wakes up when near.
var _traffic_t := 0.0
func _update_traffic_lod(dt: float) -> void:
	_traffic_t += dt
	if _traffic_t < 0.5 or player == null:
		return
	_traffic_t = 0.0
	var pp := player.global_position
	for c in traffic:
		if not c.visible and c.collision_layer == 0:
			continue   # traffic disabled (missions)
		var far := c.global_position.distance_to(pp) > 170.0
		# v50: the city never calms down -- a vehicle that drove far away is
		# moved to a road 60-150 m from the player (out of sight) instead of
		# going to sleep, so the streets around you stay busy.
		if c.has_meta("rival"):
			# v53 line rivals stay on their line (put back near the player)
			if far and micro_route and micro_route.recycle_rival(c, pp):
				far = false
		elif far and _recycle_traffic(c, pp):
			far = false
		if far and c.process_mode != Node.PROCESS_MODE_DISABLED:
			c.freeze = true
			c.process_mode = Node.PROCESS_MODE_DISABLED
		elif not far and c.process_mode == Node.PROCESS_MODE_DISABLED:
			c.freeze = false
			c.process_mode = Node.PROCESS_MODE_PAUSABLE

func _recycle_traffic(c: Car, pp: Vector3) -> bool:
	var np: int = city.traffic_paths.size()
	if np == 0:
		return false
	var cf := cam.global_transform.basis.z if cam else Vector3.ZERO
	for tries in 6:
		var pi := randi() % np
		var path: PackedVector3Array = city.traffic_paths[pi]
		var n := path.size()
		var st := randi() % n
		for j in n:
			var idx := (st + j) % n
			var p := path[idx]
			var d := p.distance_to(pp)
			if d < 60.0 or d > 150.0:
				continue
			# behind the camera or far enough not to see it appear
			if d < 110.0 and (p - pp).normalized().dot(-cf) > 0.3:
				continue
			var ok := true
			for o in traffic:
				if o != c and o.global_position.distance_to(p) < 14.0:
					ok = false
					break
			if not ok:
				continue
			_assign_path(c, pi)
			c.ai_lane = randi() % 2
			c.freeze = false
			c.process_mode = Node.PROCESS_MODE_PAUSABLE
			_place_on_path(c, idx)
			return true
	return false

func _show_pause() -> void:
	get_tree().paused = true
	Bgm.play("menu")
	process_mode = Node.PROCESS_MODE_ALWAYS
	hud.visible = false
	sfx.horn = false
	var v := _menu_panel(tr2("Paused", "إيقاف مؤقت"), 560)
	var resume := func():
		get_tree().paused = false
		Bgm.stop()
		_show_hud(true)
	var rb := _btn(v, tr2("Resume", "كمّل"), resume, 30)
	rb.add_theme_font_override("font", f_title)
	rb.add_theme_stylebox_override("normal", _hero_box())
	rb.add_theme_color_override("font_color", INK)
	var h := HBoxContainer.new()
	v.add_child(h)
	var b1 := _btn(h, tr2("Weather: %s", "الجو: %s") % (tr2("Rain", "مطر") if raining else tr2("Clear", "صافي")), func():
		raining = not raining
		_show_pause(), 21)
	b1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b2 := _btn(h, tr2("Time %02d:00 (+3h)", "الوقت %02d:00 (+3)") % int(time_of_day), func():
		time_of_day = fposmod(time_of_day + 3.0, 24.0)
		_show_pause(), 21)
	b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn(v, tr2("Reset car", "عدّل العربية"), func():
		player.reset_upright()
		resume.call())
	if mode == Mode.MISSION:
		_btn(v, tr2("Restart level", "أعد المرحلة"), func():
			get_tree().paused = false
			start_mission(cur_level))
	var h2 := HBoxContainer.new()
	v.add_child(h2)
	var b3 := _btn(h2, tr2("Settings", "الإعدادات"), func():
		_show_settings_ingame(), 22)
	b3.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b4 := _btn(h2, tr2("Radio & music", "الراديو والموسيقى"), func():
		get_tree().paused = false
		_show_hud(true)
		_toggle_media_panel(), 22)
	b4.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn(v, tr2("Main menu", "القائمة الرئيسية"), func():
		get_tree().paused = false
		Save.save()
		_show_main_menu())

func _show_result(ok: bool, stars: int, reward: int) -> void:
	hud.visible = false
	Bgm.play("result")
	var v := _menu_panel(tr2("PARKED!", "ركنت!") if ok else tr2("FAILED", "فشلت"), 520)
	if ok:
		var sc := CenterContainer.new()
		v.add_child(sc)
		var st := Control.new()
		st.custom_minimum_size = Vector2(190, 56)
		st.draw.connect(_draw_stars.bind(st, stars, 26.0))
		sc.add_child(st)
		v.add_child(_lbl("%s %.1fs     %s %d" % [tr2("Time", "الوقت"), m_time, tr2("Hits", "خبطات"), m_hits], font, 24))
		v.add_child(_lbl("+ " + _fmt_money(reward), f_num, 40, GOLD))
	else:
		v.add_child(_lbl(tr2("Too many hits", "خبطات كتير"), font, 28, Color(1, 0.45, 0.4)))
	if ok and cur_level + 1 < levels.size():
		var nb := _btn(v, tr2("Next level", "المرحلة الجاية"), start_mission.bind(cur_level + 1), 28)
		nb.add_theme_stylebox_override("normal", _hero_box())
		nb.add_theme_color_override("font_color", INK)
	var h := HBoxContainer.new()
	v.add_child(h)
	for it in [[tr2("Retry", "تاني"), start_mission.bind(cur_level)], [tr2("Levels", "المراحل"), _show_career], [tr2("Free roam", "المدينة"), start_free_roam]]:
		var b := _btn(h, it[0], it[1], 21)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL

# ------------------------------------------------------------- garage UI --
func _show_garage_ui() -> void:
	_clear_menu()
	var ids: Array = _garage_ids()
	var car: Dictionary = Save.CARS[garage_sel]
	var owned: bool = Save.data.owned.has(garage_sel)
	var cfg := Save.car_cfg(garage_sel)
	# v31: swipe left/right anywhere on the car to change car (phone style)
	var swipe := Control.new()
	swipe.name = "GarageSwipe"
	swipe.set_anchors_preset(Control.PRESET_FULL_RECT)
	swipe.mouse_filter = Control.MOUSE_FILTER_STOP
	swipe.gui_input.connect(_garage_swipe_input)
	menu_layer.add_child(swipe)
	# vignette top/bottom so text reads over the 3D garage
	for top in [true, false]:
		var tr := TextureRect.new()
		var gt := GradientTexture2D.new()
		var gr := Gradient.new()
		gr.set_color(0, Color(0, 0, 0, 0.75))
		gr.set_color(1, Color(0, 0, 0, 0))
		gt.gradient = gr
		gt.fill_from = Vector2(0, 0) if top else Vector2(0, 1)
		gt.fill_to = Vector2(0, 1) if top else Vector2(0, 0)
		tr.texture = gt
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_SCALE
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.anchor_right = 1.0
		if top:
			tr.anchor_bottom = 0.0
			tr.offset_bottom = 130
		else:
			tr.anchor_top = 1.0
			tr.anchor_bottom = 1.0
			tr.offset_top = -300
		menu_layer.add_child(tr)
	# top bar
	var back := _btn(menu_layer, tr2("‹  Back", "رجوع  ›"), func():
		garage_tab = ""
		if player and is_instance_valid(player):
			_close_garage()
		else:
			garage_room.visible = false
			_show_main_menu(), 22)
	back.position = Vector2(24, 20)
	back.size = Vector2(150, 52)
	var title := _lbl(tr2("MECHANIC GARAGE", "ورشة الميكانيكي"), f_title, 44, GOLD)
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	title.add_theme_constant_override("outline_size", 8)
	title.anchor_left = 0.5
	title.anchor_right = 0.5
	title.offset_left = -200
	title.offset_right = 200
	title.offset_top = 10
	menu_layer.add_child(title)
	var money := PanelContainer.new()
	money.anchor_left = 1.0
	money.anchor_right = 1.0
	money.offset_left = -230
	money.offset_right = -24
	money.offset_top = 18
	money.offset_bottom = 74
	menu_layer.add_child(money)
	var mrow := _lbl(_fmt_money(int(Save.data.money)), f_num, 30, GOLD)
	money.add_child(mrow)
	# side arrows
	var la := _arrow_btn(-1)
	la.anchor_top = 0.5
	la.anchor_bottom = 0.5
	la.offset_left = 22
	la.offset_top = -110
	menu_layer.add_child(la)
	var ra := _arrow_btn(1)
	ra.anchor_left = 1.0
	ra.anchor_right = 1.0
	ra.anchor_top = 0.5
	ra.anchor_bottom = 0.5
	ra.offset_left = -98
	ra.offset_top = -110
	menu_layer.add_child(ra)
	# name plate
	var plate := VBoxContainer.new()
	plate.anchor_left = 0.5
	plate.anchor_right = 0.5
	plate.anchor_top = 1.0
	plate.anchor_bottom = 1.0
	plate.offset_left = -360
	plate.offset_right = 360
	plate.offset_top = -292
	plate.add_theme_constant_override("separation", 0)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_layer.add_child(plate)
	plate.add_child(_lbl("%d / %d" % [ids.find(garage_sel) + 1, ids.size()], f_num, 20, Color(GOLD, 0.8)))
	# v42: cars only / bikes only switch
	var cats := HBoxContainer.new()
	cats.anchor_left = 0.5
	cats.anchor_right = 0.5
	cats.offset_left = -345
	cats.offset_right = 345
	cats.offset_top = 82
	cats.alignment = BoxContainer.ALIGNMENT_CENTER
	cats.add_theme_constant_override("separation", 10)
	menu_layer.add_child(cats)
	for cat in ["cars", "bikes", "vans"]:
		var n_in := 0
		for k in Save.CARS.keys():
			if _veh_cat(k) == cat: n_in += 1
		var cat_txt: String = {"cars": tr2("Cars only", "عربيات فقط"), "bikes": tr2("Bikes only", "مكن فقط"), "vans": tr2("Microbus", "ميكروباص")}[cat]
		var cb := _btn(cats, cat_txt + "  (%d)" % n_in, _garage_set_cat.bind(cat), 20)
		cb.custom_minimum_size = Vector2(210, 50)
		if cat == garage_cat:
			cb.add_theme_stylebox_override("normal", _hero_box())
			cb.add_theme_stylebox_override("hover", _hero_box())
			cb.add_theme_color_override("font_color", INK)
			cb.add_theme_color_override("font_hover_color", INK)
	plate.add_child(_lbl(String(car.name).to_upper(), f_num, 44))
	var stats := "%s %d Nm   •   %s %d kg   •   %s %s   •   %s %.1f" % [tr2("Torque", "العزم"), int(car.torque * (1 + 0.12 * cfg.engine)), tr2("Mass", "الوزن"), int(car.mass), tr2("Drive", "الدفع"), String(car.drive).to_upper(), tr2("Grip", "التماسك"), car.grip * (1 + 0.07 * cfg.tires)]
	plate.add_child(_lbl(stats, font, 17, Color(1, 1, 1, 0.75)))
	# bottom upgrade bar
	var bar := PanelContainer.new()
	bar.anchor_top = 1.0
	bar.anchor_bottom = 1.0
	bar.anchor_right = 1.0
	bar.offset_top = -168
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = Color(INK, 0.88)
	bsb.border_color = Color(GOLD, 0.45)
	bsb.border_width_top = 2
	bsb.content_margin_top = 12
	bsb.content_margin_bottom = 12
	bar.add_theme_stylebox_override("panel", bsb)
	menu_layer.add_child(bar)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	bar.add_child(row)
	var names := {"engine": tr2("Engine", "الموتور"), "brakes": tr2("Brakes", "الفرامل"), "tires": tr2("Tyres", "الكاوتش"), "susp": tr2("Suspension", "العفشة"), "paint": tr2("Paint", "الدهان"), "rims": tr2("Rims", "الجنوط"), "neon": tr2("Neon", "النيون"), "height": tr2("Height", "الارتفاع"), "plate": tr2("Plate", "النمرة")}
	for part in ["engine", "brakes", "tires", "susp", "paint", "rims", "neon", "height", "plate"]:
		var is_up: bool = part in ["engine", "brakes", "tires", "susp"]
		var lvl := int(cfg[part]) if is_up else 0
		var t := Button.new()
		t.custom_minimum_size = Vector2(122, 142)
		t.toggle_mode = not is_up
		t.button_pressed = garage_tab == part
		row.add_child(t)
		var ic := TextureRect.new()
		ic.texture = load("res://assets/ui/egypt_plate.png") if part == "plate" else load("res://assets/ui/arkab/icon_%s.png" % part)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.position = Vector2(24, 6)
		ic.size = Vector2(80, 70)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.add_child(ic)
		var nl := _lbl(names[part], font, 17, Color(1, 1, 1, 0.95))
		nl.position = Vector2(0, 74)
		nl.size = Vector2(128, 26)
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.add_child(nl)
		var sub := ""
		var sub_col := GOLD
		if is_up:
			var pips := Control.new()
			pips.position = Vector2(34, 104)
			pips.size = Vector2(60, 8)
			pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pips.draw.connect(func():
				for k in 3:
					pips.draw_rect(Rect2(Vector2(k * 21, 0), Vector2(17, 6)), GOLD if k < lvl else Color(1, 1, 1, 0.18)))
			t.add_child(pips)
			if lvl >= 3:
				sub = "MAX"
				t.disabled = true
			else:
				var cost: int = Save.UPGRADE_COST[lvl + 1]
				sub = _fmt_money(cost)
				if int(Save.data.money) < cost or not owned:
					sub_col = Color(1, 0.4, 0.35)
				t.pressed.connect(func():
					if int(Save.data.money) < cost:
						sfx.play_ui()
						_garage_toast(tr2("Not enough money", "الفلوس مش كفاية"))
						return
					sfx.play_ui(true)
					Save.add_money(-cost)
					cfg[part] = lvl + 1
					Save.save()
					_garage_spawn()
					_show_garage_ui())
		else:
			sub = "•••"
			t.pressed.connect(func():
				sfx.play_ui()
				garage_tab = "" if garage_tab == part else part
				_show_garage_ui())
		var sl := _lbl(sub, f_num, 19, sub_col)
		sl.position = Vector2(0, 112)
		sl.size = Vector2(128, 26)
		sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.add_child(sl)
	# drive button
	var is_bk: bool = bool(car.get("bike", false))
	var is_van: bool = bool(car.get("van", false))
	var drive := _btn(menu_layer, tr2("RIDE", "سوق المكنة") if is_bk else (tr2("DRIVE", "سوق الميكروباص") if is_van else tr2("DRIVE", "سوق العربية")), func():
		Save.data.selected = garage_sel
		Save.save()
		garage_tab = ""
		_close_garage(), 30)
	drive.add_theme_font_override("font", f_title)
	drive.add_theme_stylebox_override("normal", _hero_box())
	drive.add_theme_color_override("font_color", INK)
	drive.anchor_left = 1.0
	drive.anchor_right = 1.0
	drive.anchor_top = 1.0
	drive.anchor_bottom = 1.0
	drive.offset_left = -270
	drive.offset_right = -28
	drive.offset_top = -250
	drive.offset_bottom = -182
	if garage_tab != "":
		_garage_popup(cfg)
	if _garage_msg != "":
		var gm := _lbl(_garage_msg, font, 24, Color(1, 0.5, 0.4))
		gm.anchor_right = 1.0
		gm.offset_top = 86
		menu_layer.add_child(gm)
		_garage_msg = ""

func _lbl(text: String, fnt: Font, size_px: int, col := Color(0.96, 0.95, 0.92), align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", fnt)
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", col)
	l.horizontal_alignment = align
	return l

func _gold_rule(parent: Node, w := 260.0) -> void:
	var cc := CenterContainer.new()
	parent.add_child(cc)
	var r := Control.new()
	r.custom_minimum_size = Vector2(w, 10)
	r.draw.connect(func():
		var y := 5.0
		r.draw_line(Vector2(0, y), Vector2(w * 0.42, y), Color(GOLD, 0.7), 1.5, true)
		r.draw_line(Vector2(w * 0.58, y), Vector2(w, y), Color(GOLD, 0.7), 1.5, true)
		var c := Vector2(w * 0.5, y)
		r.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -5), c + Vector2(7, 0), c + Vector2(0, 5), c + Vector2(-7, 0)]), TEAL.lightened(0.2))
		r.draw_arc(c, 9, 0, TAU, 20, Color(GOLD, 0.8), 1.2, true))
	cc.add_child(r)

func _pop_in(c: Control) -> void:
	c.modulate.a = 0.0
	c.pivot_offset = c.size * 0.5
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "modulate:a", 1.0, 0.28)

func _show_intro() -> void:
	mode = Mode.MENU
	hud.visible = false
	_clear_menu()
	Bgm.play("menu")
	var bg := TextureRect.new()
	bg.texture = load("res://assets/ui/asphalt/loading_bg.jpg")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.modulate = Color(0.32, 0.32, 0.36)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_layer.add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_layer.add_child(center)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(v)
	var logo := TextureRect.new()
	logo.texture = TEX_LOGO
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(720, 380)
	v.add_child(logo)
	var tag := _lbl(tr2("DRIVE • DELIVER • OWN THE CITY", "سوق • وصّل • المدينة مدينتك"), f_title, 32, Color(1.0, 0.86, 0.55, 0.95))
	tag.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	tag.add_theme_constant_override("outline_size", 8)
	v.add_child(tag)
	v.modulate.a = 0.0
	logo.pivot_offset = Vector2(360, 190)
	logo.scale = Vector2(0.86, 0.86)
	sfx.play_intro()
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(v, "modulate:a", 1.0, 1.1)
	tw.tween_property(logo, "scale", Vector2.ONE, 2.4)
	var t2 := create_tween()
	t2.tween_interval(3.1)
	t2.tween_property(bg, "modulate:a", 0.0, 0.5)
	t2.parallel().tween_property(v, "modulate:a", 0.0, 0.5)
	_intro_on = true
	t2.tween_callback(_intro_done)

func _hero_box() -> StyleBoxFlat:
	var h := StyleBoxFlat.new()
	h.bg_color = GOLD
	h.set_corner_radius_all(10)
	h.border_color = GOLD.lightened(0.35)
	h.set_border_width_all(1)
	h.border_width_bottom = 4
	h.shadow_color = Color(GOLD, 0.35)
	h.shadow_size = 14
	h.content_margin_left = 20
	h.content_margin_right = 20
	return h

func _draw_stars(c: Control, n: int, r: float) -> void:
	for k in 3:
		var ctr := Vector2(r + k * r * 2.6, r + 1)
		var pts := PackedVector2Array()
		for j in 10:
			var a := -PI * 0.5 + j * PI / 5.0
			var rr := r if j % 2 == 0 else r * 0.45
			pts.append(ctr + Vector2(cos(a), sin(a)) * rr)
		c.draw_colored_polygon(pts, GOLD if k < n else Color(1, 1, 1, 0.14))

func _setting_row(parent: Node, cap: String, val: String, cb: Callable) -> void:
	var h := _row_card(parent)
	var l := _lbl(cap, f_title, 22, Color(0.98, 0.93, 0.82), HORIZONTAL_ALIGNMENT_LEFT)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	var b := _btn(h, val, cb, 21)
	b.custom_minimum_size = Vector2(190, 50)

func _slider_row(parent: Node, cap: String, mn: float, mx: float, stp: float, val: float, cb: Callable) -> HSlider:
	var h := _row_card(parent)
	var l := _lbl(cap, f_title, 22, Color(0.98, 0.93, 0.82), HORIZONTAL_ALIGNMENT_LEFT)
	l.custom_minimum_size = Vector2(170, 0)
	h.add_child(l)
	var sl := HSlider.new()
	sl.min_value = mn
	sl.max_value = mx
	sl.step = stp
	sl.value = val
	sl.custom_minimum_size = Vector2(0, 36)
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sl.value_changed.connect(cb)
	h.add_child(sl)
	return sl

func _show_settings_ingame() -> void:
	var v := _menu_panel(tr2("Settings", "الإعدادات"), 600)
	var st: Dictionary = Save.data.settings
	_slider_row(v, tr2("Volume", "الصوت"), 0.0, 1.0, 0.05, float(st.vol), func(x):
		st.vol = x
		sfx.master = x
		audio._base_db = linear_to_db(x * 0.6 + 0.001) - 6.0
		Save.save())
	_slider_row(v, tr2("Steering sensitivity", "حساسية الدركسيون"), 0.5, 2.0, 0.1, float(st.sens), func(x):
		st.sens = x
		if player: player.steer_sens = x
		Save.save())
	_slider_row(v, tr2("Music volume", "صوت الموسيقى"), 0.0, 1.0, 0.05, float(st.get("music_vol", 0.7)), func(x):
		st.music_vol = x
		Bgm.refresh_volume()
		Save.save())
	_slider_row(v, tr2("Radio volume", "صوت الراديو"), 0.0, 1.0, 0.05, float(Media.volume), func(x):
		Media.set_volume(x))
	_btn(v, tr2("Back", "رجوع"), _show_pause)

func _build_garage_room() -> void:
	var p := CityScript.SHOWROOM
	garage_room = Node3D.new()
	garage_room.name = "ArkabGarage"
	add_child(garage_room)
	# back wall: photographic panel whose painted floor line sits on the real floor
	var wall := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(26, 14.73)
	wall.mesh = q
	var wm := StandardMaterial3D.new()
	wm.albedo_texture = load("res://assets/ui/asphalt/garage_wall.jpg")
	wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wm.albedo_color = Color(0.92, 0.9, 0.88)
	wall.material_override = wm
	wall.position = p + Vector3(0, 14.73 * 0.5 - 14.73 * 0.41, -7.0)
	garage_room.add_child(wall)
	# polished floor
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 40)
	fl.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_texture = load("res://assets/ui/arkab/floor.jpg")
	fm.albedo_color = Color(0.36, 0.33, 0.3)
	fm.uv1_scale = Vector3(3, 2.2, 1)
	fm.roughness = 0.18
	fm.metallic = 0.0
	fm.metallic_specular = 0.8
	fl.material_override = fm
	fl.position = p + Vector3(0, 0.012, 12.0)
	garage_room.add_child(fl)
	# side walls + ceiling
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.07, 0.06, 0.055)
	dark.roughness = 0.6
	for sx in [-1.0, 1.0]:
		var sw := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.4, 10, 22)
		sw.mesh = bm
		sw.material_override = dark
		sw.position = p + Vector3(sx * 13.0, 5, 3.5)
		garage_room.add_child(sw)
	var ceil_m := MeshInstance3D.new()
	var cb := BoxMesh.new()
	cb.size = Vector3(26.4, 0.3, 22)
	ceil_m.mesh = cb
	ceil_m.material_override = dark
	ceil_m.position = p + Vector3(0, 7.6, 3.5)
	garage_room.add_child(ceil_m)
	var strip := StandardMaterial3D.new()
	strip.albedo_color = Color(0.9, 0.62, 0.28)
	strip.emission_enabled = true
	strip.emission = Color(1.0, 0.66, 0.3)
	strip.emission_energy_multiplier = 1.6
	for k in 3:
		var st := MeshInstance3D.new()
		var sbm := BoxMesh.new()
		sbm.size = Vector3(0.12, 0.05, 14)
		st.mesh = sbm
		st.material_override = strip
		st.position = p + Vector3((k - 1) * 3.2, 7.42, 2.0)
		garage_room.add_child(st)
	# turntable with a gold LED edge
	garage_turntable = Node3D.new()
	garage_turntable.position = p
	garage_room.add_child(garage_turntable)
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 3.6
	cm.bottom_radius = 3.65
	cm.height = 0.16
	cm.radial_segments = 96
	disc.mesh = cm
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.09, 0.09, 0.1)
	dm.metallic = 0.25
	dm.roughness = 0.35
	disc.material_override = dm
	disc.position = Vector3(0, 0.08, 0)
	garage_turntable.add_child(disc)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 3.6
	tm.outer_radius = 3.68
	tm.rings = 96
	ring.mesh = tm
	ring.material_override = strip
	ring.position = Vector3(0, 0.15, 0)
	garage_turntable.add_child(ring)
	# soft contact shadow under the car (grounds it on the turntable)
	var sh := MeshInstance3D.new()
	var sq := PlaneMesh.new()
	sq.size = Vector2(2.6, 5.4)
	sh.mesh = sq
	var shm := StandardMaterial3D.new()
	var gtx := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0.85))
	g.set_color(1, Color(0, 0, 0, 0))
	gtx.gradient = g
	gtx.fill = GradientTexture2D.FILL_RADIAL
	gtx.fill_from = Vector2(0.5, 0.5)
	gtx.fill_to = Vector2(0.5, 0.0)
	shm.albedo_texture = gtx
	shm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sh.material_override = shm
	sh.position = Vector3(0, GARAGE_DISC_TOP + 0.006, 0)
	sh.name = "ContactShadow"
	garage_turntable.add_child(sh)
	# lights: key from above, warm rims, front fill
	var key := SpotLight3D.new()
	key.position = p + Vector3(0, 7.2, 1.2)
	key.rotation_degrees = Vector3(-80, 0, 0)
	key.spot_range = 14
	key.spot_angle = 42
	key.light_energy = 5.0
	key.light_color = Color(1.0, 0.95, 0.88)
	key.shadow_enabled = true
	garage_room.add_child(key)
	for sx in [-1.0, 1.0]:
		var rim := OmniLight3D.new()
		rim.position = p + Vector3(sx * 5.5, 2.4, -2.5)
		rim.omni_range = 9
		rim.light_energy = 2.2
		rim.light_color = Color(1.0, 0.75, 0.42)
		garage_room.add_child(rim)
	var fill := OmniLight3D.new()
	fill.position = p + Vector3(0, 2.8, 7.5)
	fill.omni_range = 12
	fill.light_energy = 1.4
	fill.light_color = Color(0.85, 0.9, 1.0)
	garage_room.add_child(fill)
	_build_mechanic_props(p)
	garage_room.visible = false

func _place_garage_car() -> void:
	if garage_car == null:
		return
	# sit the car's lowest point exactly on the turntable surface
	var low := _lowest_point(garage_car)
	var base := CityScript.SHOWROOM + Vector3.UP * 0.35
	garage_car.global_transform = Transform3D(Basis(Vector3.UP, garage_yaw), base)
	low = _lowest_point(garage_car)
	if low < 1e8:
		base.y += (CityScript.SHOWROOM.y + GARAGE_DISC_TOP) - low
	garage_car.global_transform = Transform3D(Basis(Vector3.UP, garage_yaw), base)
	var sh: Node3D = garage_turntable.get_node("ContactShadow")
	var L := float(Save.CARS[garage_sel].get("len", 4.7))
	sh.scale = Vector3(1.0, 1.0, L / 4.7)

func _lowest_point(n: Node) -> float:
	var low := 1e9
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if not mi.is_visible_in_tree() or mi.mesh == null:
			continue
		var ab := mi.get_aabb()
		var xf := mi.global_transform
		for k in 8:
			low = minf(low, (xf * ab.get_endpoint(k)).y)
	return low

var _env_saved := {}
func _garage_env(on: bool) -> void:
	if env == null:
		return
	if on:
		if _env_saved.is_empty():
			_env_saved = {"amb": env.ambient_light_source, "col": env.ambient_light_color, "en": env.ambient_light_energy, "ref": env.reflected_light_source}
		env.ambient_light_sky_contribution = 0.0
		sun.light_energy = 0.0
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.32, 0.27, 0.22)
		env.ambient_light_energy = 0.6
		env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	elif not on and not _env_saved.is_empty():
		env.ambient_light_source = _env_saved.amb
		env.ambient_light_color = _env_saved.col
		env.ambient_light_energy = _env_saved.en
		env.reflected_light_source = _env_saved.ref
		_env_saved = {}

var _swipe_from := Vector2.INF
func _garage_swipe_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := ev as InputEventMouseButton
		if mb.pressed:
			_swipe_from = mb.position
		elif _swipe_from != Vector2.INF:
			var d := mb.position - _swipe_from
			_swipe_from = Vector2.INF
			if absf(d.x) > 70.0 and absf(d.x) > absf(d.y) * 1.3:
				# finger moves left -> next car (like a phone gallery)
				_garage_cycle(1 if d.x < 0.0 else -1)

## v31: phone-style lists -- no desktop scrollbar, drag with the finger
## anywhere (also on top of buttons) to scroll.
func _touch_scroll(sc: ScrollContainer) -> void:
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	if sc.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	sc.scroll_deadzone = 10
	sc.child_entered_tree.connect(func(_n): _pass_mouse.call_deferred(sc))
	_pass_mouse.call_deferred(sc)
	sc.gui_input.connect(func(ev: InputEvent): _scroll_drag(sc, ev))

func _pass_mouse(sc: ScrollContainer) -> void:
	if not is_instance_valid(sc):
		return
	for c in sc.find_children("*", "Control", true, false):
		var cc := c as Control
		if cc.mouse_filter == Control.MOUSE_FILTER_STOP:
			cc.mouse_filter = Control.MOUSE_FILTER_PASS

func _scroll_drag(sc: ScrollContainer, ev: InputEvent) -> void:
	# phones: Godot's own ScrollContainer finger-drag handles it (children PASS)
	if DisplayServer.is_touchscreen_available():
		return
	if ev is InputEventMouseMotion and ((ev as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		var acc := float(sc.get_meta("acc", 0.0)) + (ev as InputEventMouseMotion).relative.y
		sc.set_meta("acc", acc)
		if absf(acc) > 10.0 or bool(sc.get_meta("dragging", false)):
			sc.set_meta("dragging", true)
			sc.scroll_vertical -= int((ev as InputEventMouseMotion).relative.y)
	elif ev is InputEventMouseButton and not ev.pressed:
		sc.set_meta("acc", 0.0)
		sc.set_meta("dragging", false)

func _garage_cycle(dirn: int) -> void:
	var ids: Array = _garage_ids()
	var i := ids.find(garage_sel)
	garage_sel = String(ids[posmod(i + dirn, ids.size())])
	garage_tab = ""
	sfx.play_ui(true)
	_garage_spawn()
	_show_garage_ui()

func _arrow_btn(dirn: int) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(76, 116)
	var e := StyleBoxFlat.new()
	e.bg_color = Color(INK, 0.55)
	e.set_corner_radius_all(14)
	e.border_color = Color(GOLD, 0.5)
	e.set_border_width_all(1)
	var eh := e.duplicate()
	eh.bg_color = Color(GOLD, 0.25)
	eh.border_color = GOLD
	b.add_theme_stylebox_override("normal", e)
	b.add_theme_stylebox_override("hover", eh)
	b.add_theme_stylebox_override("pressed", eh)
	b.draw.connect(func():
		var c := b.size * 0.5
		var sx := float(dirn)
		var pts := PackedVector2Array([c + Vector2(-sx * 12, -26), c + Vector2(sx * 14, 0), c + Vector2(-sx * 12, 26)])
		b.draw_polyline(pts, GOLD.lightened(0.2), 6.0, true))
	b.pressed.connect(_garage_cycle.bind(dirn))
	return b

func _garage_toast(t: String) -> void:
	_garage_msg = t
	_show_garage_ui()

func _garage_popup(cfg: Dictionary) -> void:
	var pp := PanelContainer.new()
	pp.anchor_left = 0.5
	pp.anchor_right = 0.5
	pp.anchor_top = 1.0
	pp.anchor_bottom = 1.0
	pp.offset_left = -400
	pp.offset_right = 400
	pp.offset_top = -270
	pp.offset_bottom = -180
	menu_layer.add_child(pp)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	pp.add_child(h)
	match garage_tab:
		"paint":
			for k in range(-1, Save.PAINTS.size()):
				var sw := Button.new()
				sw.custom_minimum_size = Vector2(46, 46)
				var sb := StyleBoxFlat.new()
				sb.bg_color = Color(0.2, 0.2, 0.22) if k < 0 else Save.PAINTS[k]
				if k < 0:
					sw.text = tr2("F", "أصلي")
					sw.add_theme_font_size_override("font_size", 12)
				sb.set_corner_radius_all(20)
				sb.border_color = GOLD if int(cfg.paint) == k else Color(1, 1, 1, 0.2)
				sb.set_border_width_all(3 if int(cfg.paint) == k else 1)
				for st in ["normal", "hover", "pressed"]:
					sw.add_theme_stylebox_override(st, sb)
				sw.pressed.connect(func():
					sfx.play_ui()
					cfg.paint = k
					Save.save()
					garage_car.set_paint(Color(0, 0, 0, 0) if k < 0 else Save.PAINTS[k])
					_show_garage_ui())
				h.add_child(sw)
		"neon":
			for k in range(-1, Save.NEON.size()):
				var nb := Button.new()
				nb.custom_minimum_size = Vector2(44, 44)
				var nsb := StyleBoxFlat.new()
				nsb.bg_color = Color(0.15, 0.15, 0.17) if k < 0 else Save.NEON[k]
				nsb.set_corner_radius_all(22)
				nsb.border_color = GOLD if int(cfg.get("neon", -1)) == k else Color(1, 1, 1, 0.2)
				nsb.set_border_width_all(3 if int(cfg.get("neon", -1)) == k else 1)
				if k >= 0:
					nsb.shadow_color = Color(Save.NEON[k], 0.6)
					nsb.shadow_size = 8
				for st in ["normal", "hover", "pressed"]:
					nb.add_theme_stylebox_override(st, nsb)
				nb.text = "x" if k < 0 else ""
				nb.pressed.connect(func():
					sfx.play_ui()
					cfg.neon = k
					Save.save()
					garage_car.set_neon(k)
					_show_garage_ui())
				h.add_child(nb)
		"rims":
			# v31: rim finishes work on every car (live, no respawn)
			for ws in ["default", "dark", "chrome", "gold", "bronze"]:
				var wb := _btn(h, {"default": tr2("Stock", "أصلي"), "dark": tr2("Black", "أسود"), "chrome": tr2("Chrome", "كروم"), "gold": tr2("Gold", "دهبي"), "bronze": tr2("Bronze", "برونز")}[ws], func():
					cfg.wheels = ws
					Save.save()
					garage_car.set_rims(ws)
					_show_garage_ui(), 20)
				wb.custom_minimum_size = Vector2(112, 56)
				if String(cfg.get("wheels", "default")) == ws:
					wb.add_theme_color_override("font_color", GOLD)
		"plate":
			var pd: Dictionary = Save.plate()
			h.add_theme_constant_override("separation", 10)
			h.add_child(_lbl(tr2("Letters", "الحروف"), font, 20))
			var le := LineEdit.new()
			le.text = String(pd.let)
			le.max_length = 3
			le.custom_minimum_size = Vector2(150, 56)
			le.add_theme_font_size_override("font_size", 28)
			le.alignment = HORIZONTAL_ALIGNMENT_CENTER
			le.placeholder_text = "س ي ف"
			h.add_child(le)
			h.add_child(_lbl(tr2("Numbers", "الأرقام"), font, 20))
			var ne := LineEdit.new()
			ne.text = String(pd.num)
			ne.max_length = 4
			ne.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
			ne.custom_minimum_size = Vector2(130, 56)
			ne.add_theme_font_size_override("font_size", 28)
			ne.alignment = HORIZONTAL_ALIGNMENT_CENTER
			ne.placeholder_text = "1234"
			h.add_child(ne)
			var apply := func():
				var n := Save.clean_plate_num(ne.text)
				var l := Save.clean_plate_let(le.text)
				if n == "" or l == "":
					_garage_toast(tr2("1-4 digits and 1-3 Arabic letters", "من ١ لـ ٤ أرقام ومن ١ لـ ٣ حروف عربي"))
					return
				pd.num = n
				pd.let = l
				Save.save()
				garage_car.set_plate_text(n, l)
				garage_tab = ""
				_show_garage_ui()
			_btn(h, tr2("Save", "حفظ"), apply, 22).custom_minimum_size = Vector2(110, 56)
		"height":
			var hl := _lbl(tr2("Ride height", "ارتفاع العربية"), font, 20)
			h.add_child(hl)
			var hsl := HSlider.new()
			hsl.min_value = -0.02
			hsl.max_value = 0.08
			hsl.step = 0.01
			hsl.value = float(cfg.height)
			hsl.custom_minimum_size = Vector2(380, 36)
			hsl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			hsl.drag_ended.connect(func(_c):
				cfg.height = hsl.value
				Save.save()
				_garage_spawn())
			h.add_child(hsl)

# ------------------------------------------------------------ map + GPS --
func _build_gps() -> void:
	gps_mesh = MeshInstance3D.new()
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color(0.25, 0.85, 1.0, 0.85)
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.cull_mode = BaseMaterial3D.CULL_DISABLED
	gps_mesh.material_override = rm
	gps_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gps_mesh.visible = false
	add_child(gps_mesh)
	gps_beacon = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.2
	cyl.bottom_radius = 1.2
	cyl.height = 80.0
	gps_beacon.mesh = cyl
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(1, 0.25, 0.3, 0.45)
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	gps_beacon.material_override = bm
	gps_beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lab := Label3D.new()
	lab.text = "GPS"
	lab.font_size = 200
	lab.position = Vector3(0, -32.0, 0)
	lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lab.no_depth_test = true
	lab.modulate = Color(1, 0.35, 0.4)
	lab.outline_size = 24
	gps_beacon.add_child(lab)
	gps_beacon.visible = false
	add_child(gps_beacon)

func _set_waypoint(p: Vector3) -> void:
	# snap the destination onto the nearest drivable cell
	var c := city.nearest_road_cell(p)
	var w := city.cell_to_world(c) if c.x >= 0 else p
	var y := city.ground_y(w.x, w.z)
	w.y = 0.0 if is_nan(y) else y
	waypoint = w
	has_waypoint = true
	_gps_t = 0.0
	_rebuild_route()

func _clear_waypoint() -> void:
	has_waypoint = false
	gps_route = PackedVector3Array()
	gps_mesh.visible = false
	gps_beacon.visible = false
	if lbl_gps:
		lbl_gps.text = ""

func _rebuild_route() -> void:
	if not has_waypoint:
		return
	var from := player.global_position if player else city.spawn_xform.origin
	var r: PackedVector3Array = city.route(from, waypoint)
	var ex: Array = [player.get_rid()] if player else []
	for i in r.size():
		var y := city.ground_y(r[i].x, r[i].z, ex)
		r[i].y = (waypoint.y if is_nan(y) else y) + 0.25
	gps_route = r
	# ribbon mesh along the route (also shows on the minimap)
	var im := ImmediateMesh.new()
	if r.size() > 1:
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in r.size():
			var a := r[maxi(i - 1, 0)]
			var b := r[mini(i + 1, r.size() - 1)]
			var d := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
			var side := Vector3(-d.z, 0, d.x) * 0.9
			im.surface_add_vertex(r[i] + side)
			im.surface_add_vertex(r[i] - side)
		im.surface_end()
	gps_mesh.mesh = im
	# v53: the GPS lives on the minimap only -- no ribbon / beacon in the world
	gps_mesh.visible = false
	gps_beacon.global_position = waypoint + Vector3(0, 40.0, 0)
	gps_beacon.visible = false

func _route_length() -> float:
	var d := 0.0
	for i in range(1, gps_route.size()):
		d += gps_route[i - 1].distance_to(gps_route[i])
	return d

func _update_gps(dt: float) -> void:
	if not has_waypoint or player == null:
		return
	gps_beacon.visible = false
	gps_mesh.visible = false
	var pos := player.global_position
	var flat := Vector2(pos.x - waypoint.x, pos.z - waypoint.z).length()
	if flat < 12.0:
		_toast(tr2("You have arrived!", "وصلت!"))
		_clear_waypoint()
		return
	_gps_t += dt
	# re-route when the player leaves the line (checked twice a second)
	if _gps_t > 0.5:
		_gps_t = 0.0
		var off := INF
		for p in gps_route:
			off = minf(off, Vector2(p.x - pos.x, p.z - pos.z).length())
		if off > 18.0:
			_rebuild_route()
	# direction to the next route point ~25 m ahead
	var tgt := waypoint
	for p in gps_route:
		if Vector2(p.x - pos.x, p.z - pos.z).length() > 25.0:
			tgt = p
			break
		tgt = p
	var nearest_i := 0
	var nd := INF
	for i in gps_route.size():
		var d := Vector2(gps_route[i].x - pos.x, gps_route[i].z - pos.z).length()
		if d < nd:
			nd = d
			nearest_i = i
	for i in range(nearest_i, gps_route.size()):
		tgt = gps_route[i]
		if Vector2(tgt.x - pos.x, tgt.z - pos.z).length() > 25.0:
			break
	var local := player.global_transform.affine_inverse() * tgt
	var ang := rad_to_deg(atan2(local.x, local.z))
	var dir_txt := tr2("ahead", "على طول") if absf(ang) < 25.0 else ((tr2("turn left", "لف شمال") if ang > 0.0 else tr2("turn right", "لف يمين")) if absf(ang) < 135.0 else tr2("turn around", "ارجع ورا"))
	var left := _route_length()
	if gps_route.size() > 1:
		left = 0.0
		for i in range(nearest_i + 1, gps_route.size()):
			left += gps_route[i - 1].distance_to(gps_route[i])
		left += nd
	lbl_gps.text = ""   # v53: no turn-by-turn text, the route is on the minimap

func _open_map() -> void:
	if mode != Mode.FREE or player == null:
		return
	get_tree().paused = true
	hud.visible = false
	_clear_menu()
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.04, 0.06, 0.96)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_layer.add_child(bg)
	var root := HBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 0)
	menu_layer.add_child(root)
	var mv: Control = MapView.new()
	map_view = mv
	mv.tex = city.map_texture
	mv.font = font
	mv.lang_ar = Save.data.settings.lang == "ar"
	mv.player_pos = player.global_position
	var xf := player.global_transform
	mv.player_yaw = atan2(xf.basis.z.x, xf.basis.z.z)
	mv.has_waypoint = has_waypoint
	mv.waypoint = waypoint
	mv.route = gps_route
	mv.places = city.places
	mv.shops = city.shops.slots
	mv.buildings = city.details.buildings
	mv.labels = city.details.map_labels
	mv.street_lines = city.lines
	mv.street_ar = city.STREET_NAMES
	mv.street_en = city.STREET_NAMES_EN
	mv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(mv)
	mv.focus(player.global_position)
	mv.picked.connect(func(w: Vector3):
		_set_waypoint(w)
		mv.has_waypoint = true
		mv.waypoint = waypoint
		mv.route = gps_route
		mv.queue_redraw()
		_refresh_map_panel())
	var side := PanelContainer.new()
	side.name = "Side"
	side.custom_minimum_size = Vector2(330, 0)
	root.add_child(side)
	_refresh_map_panel()

func _refresh_map_panel() -> void:
	var side: PanelContainer = menu_layer.find_child("Side", true, false)
	if side == null:
		return
	for c in side.get_children():
		c.queue_free()
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side.add_child(sc)
	_touch_scroll(sc)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(v)
	var t := Label.new()
	t.text = tr2("City Map", "خريطة المدينة")
	t.add_theme_font_size_override("font_size", 32)
	t.add_theme_color_override("font_color", Color(1, 0.75, 0.2))
	v.add_child(t)
	var hint := Label.new()
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 16)
	hint.modulate = Color(1, 1, 1, 0.75)
	hint.text = tr2("Tap anywhere on the map to set your destination. Drag to move, pinch or +/- to zoom.", "دوس على أي مكان في الخريطة عشان تحدد وجهتك. اسحب عشان تتحرك، وكبّر بصباعين أو بزرار + و -.")
	v.add_child(hint)
	if has_waypoint:
		var info := Label.new()
		info.add_theme_font_size_override("font_size", 19)
		info.add_theme_color_override("font_color", Color(0.45, 0.9, 1.0))
		info.text = tr2("Destination: %d m by road", "الوجهة: %d متر بالطريق") % int(_route_length())
		v.add_child(info)
	var zr := HBoxContainer.new()
	v.add_child(zr)
	var zin := _btn(zr, "+", func(): map_view.set_zoom(map_view.zoom * 1.4), 30)
	zin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var zout := _btn(zr, "-", func(): map_view.set_zoom(map_view.zoom / 1.4), 30)
	zout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var me := _btn(zr, tr2("Me", "أنا"), func(): map_view.focus(player.global_position), 20)
	me.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if has_waypoint:
		_btn(v, tr2("Go (start GPS)", "يلا بينا (شغّل GPS)"), _close_map, 22)
		_btn(v, tr2("Teleport there", "انتقل للمكان فوراً"), func():
			_teleport_to(waypoint)
			_close_map(), 22)
		_btn(v, tr2("Clear destination", "امسح الوجهة"), func():
			_clear_waypoint()
			map_view.has_waypoint = false
			map_view.route = PackedVector3Array()
			map_view.queue_redraw()
			_refresh_map_panel(), 20)
	var pl := Label.new()
	pl.text = tr2("Places", "أماكن")
	pl.add_theme_font_size_override("font_size", 20)
	v.add_child(pl)
	var all_places: Array = []
	for cpl in city.places:
		all_places.append(cpl)
	for poi in WorldData.POIS:
		if poi.kind != "fuel":
			all_places.append(poi)
	for poi in all_places:
		var p: Vector3 = poi.pos
		_btn(v, (poi.ar if Save.data.settings.lang == "ar" else poi.en), func():
			_set_waypoint(p)
			map_view.has_waypoint = true
			map_view.waypoint = waypoint
			map_view.route = gps_route
			map_view.focus(p)
			_refresh_map_panel(), 18)
	_btn(v, tr2("Close map", "اقفل الخريطة"), _close_map, 22)

func _close_map() -> void:
	get_tree().paused = false
	map_view = null
	_show_hud(true)

## Moves the player to the nearest road at a world point, facing along the road.
func _teleport_to(p: Vector3) -> void:
	_cam_snap = true
	if player == null:
		return
	var c := city.nearest_road_cell(p)
	if c.x < 0:
		_toast(tr2("Can't drive there", "مينفعش تروح هناك"))
		return
	var w := city.cell_to_world(c)
	var y := city.ground_y(w.x, w.z, [player.get_rid()])
	if is_nan(y):
		_toast(tr2("Can't drive there", "مينفعش تروح هناك"))
		return
	var yaw := city.road_yaw(c, waypoint if has_waypoint else w + Vector3(0, 0, 1))
	player.global_transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(w.x, y + 0.8, w.z))
	player.linear_velocity = Vector3.ZERO
	player.angular_velocity = Vector3.ZERO
	_cam_smooth_pos = player.global_position - player.global_transform.basis.z * 7.0 + Vector3.UP * 3.0
	if has_waypoint and Vector2(w.x - waypoint.x, w.z - waypoint.z).length() < 12.0:
		_clear_waypoint()
		_toast(tr2("You have arrived!", "وصلت!"))
	else:
		_rebuild_route()

## Dev tool (--mode=mapgen --shot=path): renders the top-down city map that
## the in-game map uses. Bounds come from WorldData.MAP_MIN / MAP_SIZE.
func _make_map_image() -> void:
	mode = Mode.MENU
	hud.visible = false
	_clear_menu()
	_set_traffic_enabled(false)
	time_of_day = 12.5
	time_speed = 0.0
	env.fog_enabled = false
	var px := 1.6
	var vp := SubViewport.new()
	vp.size = Vector2i(int(WorldData.MAP_SIZE.x * px), int(WorldData.MAP_SIZE.y * px))
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_4X
	add_child(vp)
	var mc := Camera3D.new()
	mc.projection = Camera3D.PROJECTION_ORTHOGONAL
	mc.keep_aspect = Camera3D.KEEP_HEIGHT
	mc.size = WorldData.MAP_SIZE.y
	mc.near = 1.0
	mc.far = 600.0
	vp.add_child(mc)
	mc.global_position = Vector3(WorldData.MAP_MIN.x + WorldData.MAP_SIZE.x * 0.5, 450.0, WorldData.MAP_MIN.y + WorldData.MAP_SIZE.y * 0.5)
	mc.rotation = Vector3(-PI * 0.5, 0, 0)
	mc.current = true
	for i in 30:
		await get_tree().process_frame
	var img := vp.get_texture().get_image()
	img.save_png(_shot_path if _shot_path != "" else "user://city_map.png")
	print("MAP saved ", img.get_size())
	_shot_path = ""
	get_tree().quit()


# ------------------------------------------------------------- v25 mirrors --
## Three screen mirrors like Doctor Driving: left door, centre rear-view,
## right door. Each is a small live camera on the player's car; the picture
## is flipped left-right like a real mirror. Off by default (button toggles).
func _build_mirrors() -> void:
	for side in [-1, 0, 1]:
		var frame := Panel.new()
		frame.name = "Mirror%s" % ["L", "C", "R"][side + 1]
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.03, 0.03, 0.04)
		st.border_color = Color(0.10, 0.10, 0.12)
		st.set_border_width_all(6)
		st.set_corner_radius_all(26 if side != 0 else 12)
		if side != 0:
			# door mirrors: rounder on the outer edge
			st.corner_radius_top_left = 40 if side < 0 else 16
			st.corner_radius_bottom_left = 40 if side < 0 else 16
			st.corner_radius_top_right = 16 if side < 0 else 40
			st.corner_radius_bottom_right = 16 if side < 0 else 40
		st.shadow_color = Color(0, 0, 0, 0.45)
		st.shadow_size = 8
		frame.add_theme_stylebox_override("panel", st)
		frame.visible = false
		hud.add_child(frame)
		var vp := SubViewport.new()
		vp.size = Vector2i(300, 130) if side != 0 else Vector2i(420, 110)
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		vp.positional_shadow_atlas_size = 0
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		vp.handle_input_locally = false
		frame.add_child(vp)
		var mcam := Camera3D.new()
		mcam.fov = 34.0 if side != 0 else 26.0
		mcam.near = 0.05
		mcam.far = 300.0
		mcam.cull_mask = 0xFFFFF & ~(1 << 18) & ~(1 << 19)   # no roll cage / mirror glass
		vp.add_child(mcam)
		var tr := TextureRect.new()
		tr.texture = vp.get_texture()
		tr.flip_h = true              # mirror image
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		tr.offset_left = 6; tr.offset_top = 6; tr.offset_right = -6; tr.offset_bottom = -6
		frame.add_child(tr)
		# glass sheen
		var sheen := ColorRect.new()
		sheen.color = Color(1, 1, 1, 0.05)
		sheen.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sheen.set_anchors_preset(Control.PRESET_TOP_WIDE)
		sheen.offset_bottom = 18
		frame.add_child(sheen)
		hud_mirrors.append({"frame": frame, "vp": vp, "cam": mcam, "side": side})

func _layout_mirrors(s: Vector2, u: float, cluster_bottom: float) -> void:
	# side mirrors sit between the money label / gauges / minimap; on narrow
	# screens where they would cover the gauges they drop below the centre one
	var side_sz := Vector2(200, 96) * u
	var gauges_l := s.x * 0.5 - 98 * u - 129 * u
	var gauges_r := s.x * 0.5 + 98 * u + 129 * u
	var right_x := s.x - 196 * u - side_sz.x
	var low := right_x < gauges_r + 6 * u or 14 * u + side_sz.x > gauges_l - 6 * u
	for m in hud_mirrors:
		var f: Control = m.frame
		var side: int = m.side
		if side == 0:
			f.size = Vector2(380, 100) * u
			f.position = Vector2(s.x * 0.5 - f.size.x * 0.5, cluster_bottom + 6 * u)
		else:
			f.size = side_sz
			var y := cluster_bottom + 114 * u if low else 86.0 * u
			f.position = Vector2(14 * u, y) if side < 0 else Vector2((s.x - 14 * u - side_sz.x) if low else right_x, y)
		var vp: SubViewport = m.vp
		var want := Vector2i(int(f.size.x * 0.9), int(f.size.y * 0.9)).clamp(Vector2i(160, 64), Vector2i(480, 240))
		if vp.size != want:
			vp.size = want

func _toggle_mirrors() -> void:
	mirrors_on = not mirrors_on
	_toast(tr2("Mirrors on", "المرايات شغالة") if mirrors_on else tr2("Mirrors off", "المرايات مقفولة"))

## where each mirror camera sits on the car, in car space (+Z = forward)
func mirror_mount(car: Node3D, side: int) -> Transform3D:
	var bb: AABB = car.body_aabb
	var eye: Vector3 = car.cockpit_point
	var pos: Vector3
	var look: Vector3
	if side == 0:
		# centre mirror: at eye height just behind the bumper, so spoilers,
		# roll cages and small rear windows never block the road behind
		pos = Vector3(0.0, eye.y + 0.05, bb.position.z - 0.08)
		look = Vector3(0.0, -0.06, -1.0)
	else:
		# door mirror: outside the A-pillar, a little ahead of the driver.
		# Car left = +X (forward is +Z), right = -X.
		var x := (bb.end.x if side < 0 else bb.position.x) + (0.06 if side < 0 else -0.06)
		pos = Vector3(x, eye.y - 0.12, eye.z + 0.45)
		look = Vector3(0.20 if side < 0 else -0.20, -0.05, -1.0)
	return Transform3D(Basis.looking_at(look.normalized(), Vector3.UP), pos)

func _update_mirrors() -> void:
	var show := mirrors_on and hud != null and hud.visible and player != null and (mode == Mode.FREE or mode == Mode.MISSION)
	for m in hud_mirrors:
		var f: Control = m.frame
		var vp: SubViewport = m.vp
		f.visible = show
		if not show:
			vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
			continue
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		var c: Camera3D = m.cam
		c.global_transform = player.global_transform * mirror_mount(player, m.side)
		c.current = true


# ============================================================ v27 people ==
func _char_id() -> String:
	var raw := String(Save.data.get("character", "m01"))
	var id := People.base_id(raw)
	# v42: old saves stored "m05:1" (second outfit) -> person m05 wearing outfit 2
	if raw.contains(":") and not (Save.data.get("looks") is Dictionary and Save.data.looks.has(id)):
		var lk := People.default_look()
		lk.outfit = clampi(int(raw.split(":")[1]), 0, People.LOOK_COUNT - 1)
		People.save_look(id, lk)
	if raw != id:
		Save.data["character"] = id
	return id

func _build_people() -> void:
	if people and is_instance_valid(people):
		people.queue_free()
	people = People.new()
	people.name = "People"
	people.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(people)
	people.build(city, self, 8 if Save.low_end() else [36, 56, 80, 110][clampi(int(Save.setting("quality")), 0, 3)], _char_id())

func _add_two_way_paths() -> void:
	if city.traffic_paths.size() > 10:
		return   # new bake already has both directions
	var rects := [[0, 6, 0, 6], [0, 3, 0, 3], [3, 6, 3, 6], [3, 6, 0, 3], [0, 3, 3, 6],
		[1, 5, 1, 5], [0, 6, 2, 4], [2, 4, 0, 6], [1, 3, 1, 4], [3, 5, 2, 6]]
	for r in rects:
		city.traffic_paths.append(city.loop_ccw(r[0], r[1], r[2], r[3]))

## The chosen character sits in the driver's seat: thighs on the cushion,
## feet on the pedals, both hands on the rim at 9 and 3 (they turn with it).
func _seat_driver() -> void:
	if driver_body and is_instance_valid(driver_body):
		driver_body.queue_free()
	_grips.clear()
	if player == null:
		return
	driver_body = People.make_player(_char_id())
	driver_body.name = "Driver"
	player.add_child(driver_body)
	if player.is_bike:
		# v41: rider astride the seat (leans with the bike), hands on the
		# grips measured by the bike bake (they turn with the bars)
		player.remove_child(driver_body)
		player.bike_lean.add_child(driver_body)
		driver_body.rotation = Vector3.ZERO
		for nm in ["GripL", "GripR"]:
			_grips.append(player.bike_model.get_node("Fork/" + nm))
		return
	if player.steering_pivot:
		# v29: measure the real rim of this car's wheel so the fists close
		# around it (not just touch it): grip centre = on the rim tube.
		var sp: Node3D = player.steering_pivot
		var inv := sp.global_transform.affine_inverse()
		# rim radius from the wheel's own vertices around its spin axis
		# (median of the outer ring; stalks/column are ignored as outliers)
		var ax := player.steer_axis.normalized()
		var cen := Vector3.ZERO
		var rs := PackedFloat32Array()
		for mi in sp.find_children("*", "MeshInstance3D", true, false):
			var m: MeshInstance3D = mi
			if m.mesh == null: continue
			var to_sp := inv * m.global_transform
			for si in m.mesh.get_surface_count():
				var V: PackedVector3Array = m.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
				var stp := maxi(1, V.size() / 4000)
				for vi in range(0, V.size(), stp):
					var p: Vector3 = to_sp * V[vi]
					p -= ax * p.dot(ax)
					var d := p.length()
					if d > 0.11 and d < 0.26: rs.append(d)
		var r := 0.185
		if rs.size() > 30:
			rs.sort()
			# v40: outer edge of the rim minus half the tube = rim centre line
			r = rs[int(rs.size() * 0.95)] - 0.014
		r = clampf(r, 0.15, 0.22)
		var b := player.global_transform.basis
		var ax_w := (sp.global_transform.basis * player.steer_axis).normalized()
		for sx in [1.0, -1.0]:   # +x = driver's left
			var g := Node3D.new()
			sp.add_child(g)
			var side: Vector3 = b.x * sx
			side = (side - ax_w * side.dot(ax_w)).normalized()
			g.global_position = sp.global_transform * cen + side * r
			_grips.append(g)
			if _shot_view != "": print("GRIP r=%.3f n=%d" % [r, rs.size()])

func _update_driver_body() -> void:
	if driver_body == null or not is_instance_valid(driver_body) or player == null:
		return
	# v40: the driver is also drawn in the interior (first-person) camera so
	# the hands on the wheel are in shot; only the head is folded away there
	# (it would sit right on the lens).
	var show := not on_foot and not _exiting and not _entering and mode != Mode.GARAGE
	driver_body.visible = show
	if not show:
		return
	_pose_driver(player, driver_body, _grips)
	var fp := cam_mode == 3   # v42: bikes too (camera sits in the rider's eyes)
	var sk := People.skeleton(driver_body)
	if sk and fp:
		var hb := sk.find_bone("Head")
		if hb >= 0:
			sk.set_bone_pose_scale(hb, Vector3.ONE * 0.001)
		# v60: the neck and shirt collar still filled the bottom of the
		# cockpit view -- fold the neck away with the head
		var nb := sk.find_bone("Neck")
		if nb >= 0:
			sk.set_bone_pose_scale(nb, Vector3.ONE * 0.001)
		# v46: from the driver's eyes only the arms belong in shot -- fold the
		# legs away (the lap filled the bottom of the cockpit view)
		if not player.is_bike:
			for bn in ["LeftUpLeg", "RightUpLeg"]:
				var lb := sk.find_bone(bn)
				if lb >= 0:
					sk.set_bone_pose_scale(lb, Vector3.ONE * 0.001)
	if bool(driver_body.get_meta("fp_hidden", false)) != fp:
		driver_body.set_meta("fp_hidden", fp)
		People.hide_head(driver_body, fp)

## Seated driver pose for any car: upright back, thighs on the cushion, feet
## on the pedals, elbows bent down and out, hands at 9 and 3 on the rim.
## v41: motorcycle rider. Hips on the seat top, feet on the pegs (scooter:
## flat on the floorboard), back leaned like a real rider of that bike, and
## each fist closed round its grip: fingers over the top and front of the
## bar, thumb underneath, palm centre exactly on the bar.
## v42: measured from front close-ups of each bike: how far the fist centre
## sits outboard along the bar (x) / below the measured grip point (y) so the
## rubber grip is inside the closed fingers.
const GRIP_SHIFT := {"vespa": Vector2(0.018, 0.008), "sonic": Vector2(0.02, 0.008), "mt07": Vector2(0.02, 0.008),
	"cbr600": Vector2(0.02, 0.008), "busa": Vector2(0.08, -0.03), "panigale": Vector2(0.02, 0.008)}
const RIDER_LEAN := {"scooter": 0.10, "naked": 0.34, "sport": 0.88}
func _pose_rider(car: Car, body: Node3D, grips: Array) -> void:
	var bm: Node3D = car.bike_model
	var lx := car.bike_lean.global_transform
	var fwd := lx.basis.z.normalized()
	var up := lx.basis.y.normalized()
	var left := lx.basis.x.normalized()
	body.transform = Transform3D(Basis.from_scale(Vector3.ONE * float(body.get_meta("s", 1.0))), Vector3.ZERO)
	var kind := String(car.profile.get("rider", "naked"))
	People.pose_rider(body, fwd, up, -left, float(RIDER_LEAN.get(kind, 0.3)))
	var sk := People.skeleton(body)
	if sk == null:
		return
	var hips := sk.find_bone("Hips")
	var seat := bm.global_transform * (bm.get_node("Seat") as Node3D).position
	# pelvis bone sits ~10 cm above the cushion it rests on
	body.global_position += seat + up * 0.095 - People.bone_world(sk, hips)
	# legs: knees forward and hugging the tank, feet on the pegs
	for k in 2:
		var side := "Left" if k == 0 else "Right"
		var sx := 1.0 if k == 0 else -1.0
		var peg := bm.global_transform * (bm.get_node("PegL" if k == 0 else "PegR") as Node3D).position
		var bend := (fwd + up * (0.6 if kind == "scooter" else 0.25) + left * sx * 0.22).normalized()
		var toe := (fwd * 0.95 - up * (0.05 if kind == "scooter" else 0.25) + left * sx * 0.12).normalized()
		People.reach_leg(sk, side, peg + up * 0.04, bend, toe)
	if grips.size() != 2:
		return
	var fdirs := []
	var palms := []
	var targets := []
	var gps := []
	for k in 2:
		var g: Node3D = grips[k]
		var bar: Vector3 = (g.get_parent() as Node3D).global_transform.basis * (g.get_meta("bar", Vector3(1 if k == 0 else -1, 0, 0)) as Vector3)
		bar = bar.normalized()
		# v42: fist centred on the rubber (not on the switch block) and the
		# bar sits inside the curled fingers, not under the palm
		var gsh: Vector2 = GRIP_SHIFT.get(car.id, Vector2(0.018, 0.008))
		var gp := g.global_position + bar * gsh.x - up * gsh.y
		# fingers run from the wrist over the bar: forward/down, square to it
		var fd := (fwd * 0.8 - up * 0.45)
		fd = (fd - bar * fd.dot(bar)).normalized()
		var palm := (-up * 0.75 + fwd * 0.55)
		palm = (palm - bar * palm.dot(bar)).normalized()
		fdirs.append(fd)
		palms.append(palm)
		gps.append(gp)
		targets.append(gp - fd * 0.075)
	var outw := [left, -left]
	for it in 4:
		for k in 2:
			var side := "Left" if k == 0 else "Right"
			# elbows slightly out and down, like a relaxed real rider
			People.reach(sk, side, targets[k], -up * 0.7 + outw[k] * 0.8 - fwd * 0.15)
			People.orient_hand(sk, side, fdirs[k], palms[k])
		var worst := 0.0
		for k in 2:
			var pp := People.palm_point(sk, "Left" if k == 0 else "Right")
			var err: Vector3 = (gps[k] as Vector3) - pp
			worst = maxf(worst, err.length())
			targets[k] += err
		if worst < 0.005: break
	if _shot_view != "" and Engine.get_process_frames() % 60 == 0:
		for k in 2:
			var pp := People.palm_point(sk, "Left" if k == 0 else "Right")
			var sh := People.bone_world(sk, sk.find_bone("LeftArm" if k == 0 else "RightArm"))
			print("RIDER palm_err=%.3f reach=%.3f" % [pp.distance_to(grips[k].global_position), sh.distance_to(grips[k].global_position)])
	People.set_grip(body, 1.0, 0.95)

func _pose_driver(car: Car, body: Node3D, grips: Array) -> void:
	if car.is_bike:
		_pose_rider(car, body, grips)
		return
	var xf := car.global_transform
	var fwd := xf.basis.z.normalized()
	var up := xf.basis.y.normalized()
	var right := -xf.basis.x.normalized()
	body.transform = Transform3D(Basis.from_scale(Vector3.ONE * float(body.get_meta("s", 1.0))), Vector3.ZERO)
	People.pose_seated(body, fwd, up, right)
	var sk := People.skeleton(body)
	if sk == null:
		return
	var head := sk.find_bone("Head")
	if head >= 0:
		var want := xf * (car.cockpit_point + Vector3(0, -0.06, -0.14))
		body.global_position += want - People.bone_world(sk, head)
	# v29: slide the "seat" so the wheel is at a natural reach (elbows bent
	# ~120 deg) for this body on this car — every rig and every car.
	# v60: measure against the grips' NEUTRAL (un-steered) positions. The
	# grips ride the spinning wheel, so live positions change with every
	# steer input and slid the whole torso fore/aft on the seat; only the
	# arms may follow the wheel, the torso stays seated.
	if grips.size() == 2:
		var la := sk.find_bone("LeftArm")
		var lf := sk.find_bone("LeftForeArm")
		var lh := sk.find_bone("LeftHand")
		if la >= 0 and lf >= 0 and lh >= 0:
			var neutral := []
			var sp := car.steering_pivot
			if sp and sp.get_parent() is Node3D:
				var pgt: Transform3D = (sp.get_parent() as Node3D).global_transform
				var ngt := pgt * Transform3D(car.steer_rest, sp.position)
				for k in 2:
					neutral.append(ngt * (grips[k] as Node3D).position)
			else:
				for k in 2:
					neutral.append((grips[k] as Node3D).global_position)
			var arm := People.bone_world(sk, la).distance_to(People.bone_world(sk, lf)) + People.bone_world(sk, lf).distance_to(People.bone_world(sk, lh))
			var want_d := arm * 0.78
			for it in 3:
				var tot := 0.0
				for k in 2:
					var shp := People.bone_world(sk, sk.find_bone("LeftArm" if k == 0 else "RightArm"))
					tot += ((neutral[k] as Vector3) - shp).length()
				var cur := tot * 0.5
				var shift := clampf(cur - want_d, -0.3, 0.3)
				body.global_position += fwd * shift
	var targets := []
	if grips.size() == 2:
		targets = [grips[0].global_position, grips[1].global_position]
	else:
		var c := xf * (car.cockpit_point + Vector3(0, -0.36, 0.42))
		targets = [c + xf.basis.x * 0.19, c - xf.basis.x * 0.19]
	# keep the grips below the shoulders and an arm's reach ahead of them,
	# so the hands never fold back into the face/chest
	var inv := xf.affine_inverse()
	for k in (0 if grips.size() == 2 else 2):
		var sh := inv * People.bone_world(sk, sk.find_bone("LeftArm" if k == 0 else "RightArm"))
		var t: Vector3 = inv * targets[k]
		t.y = minf(t.y, sh.y - 0.3)
		t.z = maxf(t.z, sh.z + 0.34)
		t.x = sh.x + clampf(t.x - sh.x, -0.12, 0.12)
		targets[k] = xf * t
	# v29: the wrist sits just outside/behind the rim so the palm closes on
	# it; fingers wrap over the front of the rim, thumb around the inside.
	var wc: Vector3 = (grips[0].global_position + grips[1].global_position) * 0.5 if grips.size() == 2 else (targets[0] + targets[1]) * 0.5
	var fdirs := []
	var palms := []
	for k in 2:
		var g: Vector3 = targets[k]
		var outw: Vector3 = g - wc
		outw = (outw - fwd * outw.dot(fwd)).normalized()
		if outw.length() < 0.5:
			outw = xf.basis.x * (1.0 if k == 0 else -1.0)
		var fd: Vector3 = (fwd * 0.6 + up * 0.6 - outw * 0.25).normalized()
		fdirs.append(fd)
		palms.append((-outw * 0.85 + fwd * 0.25 - up * 0.1).normalized())
		targets[k] = g - fd * 0.08 + outw * 0.035 - fwd * 0.01
	People.reach(sk, "Left", targets[0], -up * 0.8 + xf.basis.x * 1.0 - fwd * 0.2)
	People.reach(sk, "Right", targets[1], -up * 0.8 - xf.basis.x * 1.0 - fwd * 0.2)
	People.orient_hand(sk, "Left", fdirs[0], palms[0])
	People.orient_hand(sk, "Right", fdirs[1], palms[1])
	# closed loop: measure where the palm really is and correct the wrist
	# until the rim sits inside the fist (every rig x every car).
	if grips.size() == 2:
		for it in 3:
			var worst := 0.0
			for k in 2:
				var sd: String = "Left" if k == 0 else "Right"
				var pp := People.palm_point(sk, sd)
				var err: Vector3 = grips[k].global_position - pp
				worst = maxf(worst, err.length())
				targets[k] += err
			if worst < 0.006: break
			People.reach(sk, "Left", targets[0], -up * 0.8 + xf.basis.x * 1.0 - fwd * 0.2)
			People.reach(sk, "Right", targets[1], -up * 0.8 - xf.basis.x * 1.0 - fwd * 0.2)
			People.orient_hand(sk, "Left", fdirs[0], palms[0])
			People.orient_hand(sk, "Right", fdirs[1], palms[1])
		if _shot_view != "":
			for k in 2:
				var pp2 := People.palm_point(sk, "Left" if k == 0 else "Right")
				print("PALM_ERR %s %s %.4f grip=%s palm=%s piv=%s" % [_char_id(), "L" if k == 0 else "R", pp2.distance_to(grips[k].global_position), inv * grips[k].global_position, inv * pp2, inv * car.steering_pivot.global_position])
	People.set_grip(body, 1.0, 0.9)

func _seat_ai_driver(c: Car, k: int) -> void:
	var ids := People.all_ids()
	ids.erase(_char_id())
	var body := People.make(ids[(k * 5 + 2) % ids.size()])
	var grips := []
	if c.is_bike:
		# v50: traffic riders sit astride and lean with the bike
		c.bike_lean.add_child(body)
		for nm in ["GripL", "GripR"]:
			var gp := c.bike_model.get_node_or_null("Fork/" + nm)
			if gp: grips.append(gp)
		if grips.size() != 2: grips = []
	else:
		c.add_child(body)
	for mi in body.find_children("*", "MeshInstance3D", true, false):
		var g: GeometryInstance3D = mi
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# only rendered up close: 1 draw call each (bike riders are in plain sight)
		g.visibility_range_end = 90.0 if c.is_bike else 22.0
	_pose_driver(c, body, grips)
	var ap := People.anim_player(body)
	if ap:
		ap.stop()
		ap.active = false   # static pose, no animation cost

func _door_point() -> Vector3:
	var bb := player.body_aabb
	var sx := 1.0 if player.cockpit_point.x >= 0.0 else -1.0
	var x := (bb.end.x + 0.55) if sx > 0 else (bb.position.x - 0.55)
	var p := player.global_transform * Vector3(x, 0, player.cockpit_point.z + 0.15)
	p.y = player.global_position.y - 0.4
	return p

func _set_on_foot(v: bool) -> void:
	on_foot = v
	_layout_hud()
	if not v and walker and is_instance_valid(walker):
		walker.queue_free()
		walker = null

func _player_door():
	if _car_door == null or not is_instance_valid(_car_door) or _car_door.get_parent() != player:
		_car_door = CarDoorScript.attach(player)
	return _car_door

func _exit_car() -> void:
	if player == null or on_foot or _exiting or player.speed_kmh > 3.0:
		return
	if _fuel_seq != null and _fuel_seq.running:
		return
	_exiting = true
	_ctx_set("")
	player.select_range("P")
	player.handbrake = true
	walker = WalkerScript.new()
	walker.name = "Walker"
	walker.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(walker)
	walker.setup(_char_id())
	var dp := _door_point()
	var side := dp - player.global_position
	side.y = 0
	side = side.normalized()
	var out_p: Vector3 = dp - side * 0.35
	if player.is_bike:
		# no door on a bike: step straight off
		walker.global_position = out_p
		walker.rotation.y = atan2(side.x, side.z)
	else:
		# sit at the wheel, door swings open, legs out, stand, door shuts
		walker.collision_layer = 0
		walker.collision_mask = 0
		var xf := player.global_transform
		walker.global_position = xf * player.cockpit_point
		walker.rotation.y = xf.basis.get_euler().y
		var ap := People.anim_player(walker.model)
		if ap:
			ap.stop()
			ap.active = false
		# same seat solve as the driving pose: head just under the eye point
		People.pose_seated(walker.model, xf.basis.z.normalized(), xf.basis.y.normalized(), -xf.basis.x.normalized())
		var wsk := People.skeleton(walker.model)
		if wsk:
			var hd := wsk.find_bone("Head")
			if hd >= 0:
				walker.global_position += xf * (player.cockpit_point + Vector3(0, -0.06, -0.14)) - People.bone_world(wsk, hd)
		if driver_body and is_instance_valid(driver_body):
			driver_body.visible = false
		# v58: staged, bone-driven exit — hand to the interior handle, door
		# swings (hand rides it), one foot steps down, half-stand pause, full
		# rise. No sliding: every frame is a full-body IK solve.
		var door = _player_door()
		var wsk2 := People.skeleton(walker.model)
		var sx2 := 1.0 if player.cockpit_point.x >= 0.0 else -1.0
		var dside := "Left" if sx2 > 0.0 else "Right"
		var out_dir := (xf.basis.x * sx2).normalized()
		var hips0 := People.bone_world(wsk2, wsk2.find_bone("Hips"))
		var pedal_l := People.bone_world(wsk2, wsk2.find_bone("LeftFoot"))
		var pedal_r := People.bone_world(wsk2, wsk2.find_bone("RightFoot"))
		wsk2.reset_bone_poses()
		wsk2.force_update_all_bone_transforms()
		var hips_h: float = People.bone_world(wsk2, wsk2.find_bone("Hips")).y - walker.model.global_position.y
		People.pose_seated(walker.model, xf.basis.z.normalized(), xf.basis.y.normalized(), -xf.basis.x.normalized())
		var sill_p: Vector3 = xf * Vector3((player.body_aabb.end.x + 0.06) * sx2, 0.0, player.cockpit_point.z + 0.25)
		sill_p.y = out_p.y + 0.02
		_exit_p = {
			"door_side": dside, "out": out_dir,
			"pedal_o": pedal_l if dside == "Left" else pedal_r,
			"pedal_i": pedal_r if dside == "Left" else pedal_l,
			"plant_o": sill_p,
			"plant_i": out_p + Vector3(0, 0.02, 0) - out_dir * 0.22 - xf.basis.z.normalized() * 0.12,
			"handle_p": door.handle_world(), "grip": 0.0, "handle": 0.0,
			"support": 0.0, "support_p": door.sill_world(),
			"lean": -0.06, "crouch": 0.0, "twist": 0.0,
			"foot_out": 0.0, "foot_in": 0.0, "hips": hips0,
		}
		_exit_basis = [xf.basis.z.normalized(), xf.basis.y.normalized(), -xf.basis.x.normalized()]
		var hips_half: Vector3 = hips0 + xf.basis.y.normalized() * 0.34 + out_dir * 0.34 + xf.basis.z.normalized() * 0.10
		var hips_stand := Vector3(out_p.x, out_p.y + hips_h + 0.02, out_p.z)
		# A: hand to the interior handle and grip it
		await _exit_run({"handle": 1.0, "twist": 0.12, "grip": 0.7}, 0.45)
		# B: the pull — door swings on its hinge, hand rides the handle
		await _exit_run({"twist": 0.28, "lean": -0.02}, 0.45, func(t: float): door.set_open(t))
		# C: hand to the door card, outside foot steps down to the ground
		await _exit_run({"foot_out": 1.0, "crouch": 0.35, "lean": 0.24, "twist": 0.18, "handle": 0.0, "grip": 0.0, "support": 1.0, "hips": hips0 + out_dir * 0.16 + xf.basis.y.normalized() * 0.05}, 0.5)
		# D: half-stand — weight onto the planted foot, torso out, brief hold
		await _exit_run({"crouch": 1.0, "lean": 0.55, "foot_in": 0.3, "twist": 0.06, "hips": hips_half, "support": 0.8}, 0.55)
		await get_tree().create_timer(0.22).timeout
		# E: full rise, second foot steps out, turn to face out
		var te := create_tween()
		te.tween_property(walker, "rotation:y", atan2(side.x, side.z), 0.5)
		await _exit_run({"crouch": 0.0, "lean": 0.02, "foot_in": 1.0, "support": 0.0, "hips": hips_stand}, 0.55)
		walker.global_position = Vector3(out_p.x, out_p.y, out_p.z)
		walker.model.position = Vector3.ZERO
		if walker and is_instance_valid(walker):
			var ap2 := People.anim_player(walker.model)
			if ap2:
				ap2.active = true
			var sk := People.skeleton(walker.model)
			if sk:
				sk.reset_bone_poses()
			People.play_idle(walker.model)
		walker.collision_layer = 8
		walker.collision_mask = 1 | 2
		door.close_door()
	on_foot = true
	_layout_hud()
	_cam_snap = true
	_exiting = false
	_toast(tr2("On foot — walk with ↑↓, turn with ←→, run with handbrake", "ماشي على رجلك — ↑↓ للمشي، ←→ للف، الفرامل اليد للجري"))

## v58: one staged-exit phase — lerp every listed pose param from its value
## at phase start to the target over `dur`, re-solving the whole body IK each
## frame. `extra` runs per frame too (the door swing rides along in phase B).
var _exit_p := {}
var _exit_basis := [Vector3.FORWARD, Vector3.UP, Vector3.LEFT]

func _exit_run(targets: Dictionary, dur: float, extra := Callable()) -> void:
	var from := {}
	for k in targets:
		from[k] = _exit_p.get(k, 0.0)
	var tw := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw.tween_method(func(t: float):
		for k in targets:
			var a = from[k]
			var b = targets[k]
			_exit_p[k] = (a as Vector3).lerp(b as Vector3, t) if a is Vector3 else lerpf(float(a), float(b), t)
		if extra.is_valid():
			extra.call(t)
		_exit_pose_apply(), 0.0, 1.0, dur)
	await tw.finished

func _exit_pose_apply() -> void:
	if walker == null or not is_instance_valid(walker):
		return
	if _car_door and is_instance_valid(_car_door):
		if _exit_p.get("handle", 0.0) > 0.001:
			_exit_p["handle_p"] = _car_door.ext_handle_world() if _exit_p.get("ext_handle", false) else _car_door.handle_world()
		if _exit_p.get("support", 0.0) > 0.001:
			_exit_p["support_p"] = _car_door.sill_world()
	People.pose_getout(walker.model, _exit_basis[0], _exit_basis[1], _exit_basis[2], _exit_p)

func _enter_car() -> void:
	if not on_foot or walker == null or _entering:
		return
	if _fuel_seq != null and _fuel_seq.running:
		_toast(tr2("Finish fuelling first", "خلّص التموين الأول"))
		return
	_entering = true
	_ctx_set("")
	walker.auto_target = _door_point()
	var t := 0.0
	while t < 4.0 and walker and walker.global_position.distance_to(walker.auto_target) > 0.2:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	if walker and not player.is_bike:
		# v60: staged, bone-driven entry — the exact mirror of the v58 exit.
		# Stand at the door, hand to the handle, door swings (hand rides),
		# near foot into the footwell, duck, hips onto the seat, second foot
		# in, pull the door shut from inside. No teleporting.
		var door = _player_door()
		var xf := player.global_transform
		var to_car := player.global_position - walker.global_position
		walker.auto_target = Vector3.INF
		var rtw := create_tween()
		rtw.tween_property(walker, "rotation:y", atan2(-to_car.x, -to_car.z), 0.3)
		await rtw.finished
		# measure the seated reference pose (same solve the exit used)
		var stand_p := walker.global_position
		walker.collision_layer = 0
		walker.collision_mask = 0
		var ap := People.anim_player(walker.model)
		if ap:
			ap.stop()
			ap.active = false
		walker.global_position = xf * player.cockpit_point
		People.pose_seated(walker.model, xf.basis.z.normalized(), xf.basis.y.normalized(), -xf.basis.x.normalized())
		var wsk := People.skeleton(walker.model)
		var sx2 := 1.0 if player.cockpit_point.x >= 0.0 else -1.0
		var dside := "Left" if sx2 > 0.0 else "Right"
		var out_dir := (xf.basis.x * sx2).normalized()
		var hips0 := People.bone_world(wsk, wsk.find_bone("Hips"))
		var pedal_l := People.bone_world(wsk, wsk.find_bone("LeftFoot"))
		var pedal_r := People.bone_world(wsk, wsk.find_bone("RightFoot"))
		wsk.reset_bone_poses()
		wsk.force_update_all_bone_transforms()
		var hips_h: float = People.bone_world(wsk, wsk.find_bone("Hips")).y - walker.model.global_position.y
		walker.global_position = stand_p
		var sill_p: Vector3 = xf * Vector3((player.body_aabb.end.x + 0.06) * sx2, 0.0, player.cockpit_point.z + 0.25)
		sill_p.y = stand_p.y + 0.02
		var hips_stand := Vector3(stand_p.x, stand_p.y + hips_h + 0.02, stand_p.z)
		_exit_p = {
			"door_side": dside, "out": out_dir,
			"pedal_o": pedal_l if dside == "Left" else pedal_r,
			"pedal_i": pedal_r if dside == "Left" else pedal_l,
			"plant_o": sill_p,
			"plant_i": stand_p + Vector3(0, 0.02, 0) - out_dir * 0.22 - xf.basis.z.normalized() * 0.12,
			"handle_p": door.ext_handle_world() if door else Vector3.ZERO, "grip": 0.0, "handle": 0.0, "ext_handle": true,
			"support": 0.0, "support_p": door.sill_world() if door else Vector3.ZERO,
			"lean": 0.02, "crouch": 0.0, "twist": 0.0,
			"foot_out": 1.0, "foot_in": 1.0, "hips": hips_stand,
		}
		_exit_basis = [xf.basis.z.normalized(), xf.basis.y.normalized(), -xf.basis.x.normalized()]
		_exit_pose_apply()
		if door:
			# A': hand to the handle and grip it
			await _exit_run({"handle": 1.0, "twist": 0.12, "grip": 0.7}, 0.4)
			# B': the pull — door starts to swing, hand rides it (halfway:
			# the panel sweeps past where he stands, so it finishes opening
			# WHILE he steps in behind it in C')
			await _exit_run({"twist": 0.24, "lean": 0.06}, 0.45, func(tt: float): door.set_open(tt * 0.5))
			# C': hand to the door card, near foot steps into the footwell,
			# door completes its swing as he ducks in behind it
			await _exit_run({"foot_out": 0.0, "crouch": 0.4, "lean": 0.3, "twist": 0.14, "handle": 0.0, "grip": 0.0, "support": 1.0, "hips": hips_stand + out_dir * 0.1 - xf.basis.y.normalized() * 0.12}, 0.5, func(tt: float): door.set_open(0.5 + tt * 0.5))
		else:
			# no door (hiace until its cut): straight staged sit-in
			await _exit_run({"foot_out": 0.0, "crouch": 0.4, "lean": 0.3, "twist": 0.14, "hips": hips_stand + out_dir * 0.1 - xf.basis.y.normalized() * 0.12}, 0.5)
		# D': duck deep, hips slide over the seat cushion
		await _exit_run({"crouch": 0.85, "lean": 0.5, "foot_in": 0.4, "twist": 0.06, "hips": hips0 + out_dir * 0.12 + xf.basis.y.normalized() * 0.10, "support": 0.7}, 0.5)
		# E': settle into the seat, second foot comes in
		await _exit_run({"crouch": 0.25, "lean": 0.05, "foot_in": 0.0, "support": 0.0, "hips": hips0}, 0.5)
		if door:
			# F': hand to the interior handle, pull the door shut, let go
			_exit_p["ext_handle"] = false
			await _exit_run({"handle": 1.0, "grip": 0.7, "twist": 0.05}, 0.3)
			await _exit_run({"lean": -0.02}, 0.4, func(tt: float): door.set_open(1.0 - tt))
			await _exit_run({"handle": 0.0, "grip": 0.0, "crouch": 0.0, "lean": -0.06, "twist": 0.0}, 0.25)
		else:
			await _exit_run({"crouch": 0.0, "lean": -0.06, "twist": 0.0}, 0.25)
	elif walker:
		# bikes: no door — simple swing a leg over
		if not player.is_bike and _player_door() != null:
			await _player_door().open_door()
		var to_car2 := player.global_position - walker.global_position
		walker.auto_target = Vector3.INF
		var tw := create_tween()
		tw.tween_property(walker, "rotation:y", atan2(-to_car2.x, -to_car2.z), 0.3)
		tw.tween_property(walker, "global_position", walker.global_position.lerp(player.global_position, 0.35) + Vector3.UP * 0.1, 0.45)
		await tw.finished
		if not player.is_bike and _car_door and is_instance_valid(_car_door):
			_car_door.close_door()
	_set_on_foot(false)
	_entering = false
	player.handbrake = false
	player.select_range("D")
	_cam_snap = true
	_toast(tr2("Ready to drive", "جاهز للسواقة"))

func _update_foot_ctx() -> void:
	if mode != Mode.FREE or player == null or _entering or _exiting:
		return
	if _fuel_seq != null and _fuel_seq.running:
		return
	if on_foot:
		var near := walker and walker.global_position.distance_to(_door_point()) < 2.6
		if near and _ctx == "":
			_ctx_set("enter")
		elif not near and _ctx == "enter":
			_ctx_set("")
	else:
		var can := player.speed_kmh < 2.0
		if can and _ctx == "":
			_ctx_set("exit")
		elif not can and _ctx == "exit":
			_ctx_set("")

func _on_walker_hit(strength: float) -> void:
	audio.impact(strength)
	Input.vibrate_handheld(120)
	_toast(tr2("A car hit you!", "عربية خبطتك!"))

var _wcam_yaw := 0.0
func _walker_camera(dt: float) -> void:
	var yaw := walker.rotation.y
	if _cam_snap:
		_wcam_yaw = yaw
		_cam_snap = false
	_wcam_yaw = lerp_angle(_wcam_yaw, yaw, 1.0 - exp(-5.0 * dt))
	var back := Vector3(sin(_wcam_yaw), 0, cos(_wcam_yaw))
	var pivot := walker.global_position + Vector3.UP * 1.55
	var want := pivot - back * 3.4 + Vector3.UP * 0.55
	var ray := PhysicsRayQueryParameters3D.create(pivot, want, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		want = pivot + (want - pivot) * clampf((pivot.distance_to(hit.position) - 0.3) / pivot.distance_to(want), 0.2, 1.0)
	cam.near = 0.05
	cam.global_position = cam.global_position.lerp(want, 1.0 - exp(-12.0 * dt)) if cam.global_position.distance_to(want) < 6.0 else want
	cam.look_at(pivot + back * 1.5)
	cam.fov = 64.0
	if minimap and minimap.is_visible_in_tree():
		_map_tick += 1
		if _map_tick % 2 == 0:
			_minimap_layers()
			minimap.update_view(walker.global_position, walker.global_transform.basis.z, gps_route, has_waypoint and mode == Mode.FREE)

## v42 clothes shop: 30 people, each one can be dressed — skin tone, hair
## colour, outfit (2 styles) and clothes colour — with a full 3D preview you
## can spin with a finger and zoom to the face.
var _char_look := {}
var _char_spin := 0.35
var _char_zoom := false
var _char_cam: Camera3D
var _char_ui: VBoxContainer
func _show_characters() -> void:
	var ids := People.all_ids()
	_char_idx = maxi(0, ids.find(_char_id()))
	_char_zoom = false
	_clear_menu()
	var vs := get_viewport().get_visible_rect().size
	var bg := TextureRect.new()
	bg.texture = load("res://assets/ui/asphalt/char_shop_bg.jpg")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.modulate = Color(0.86, 0.86, 0.86)
	menu_layer.add_child(bg)
	# ---- 3D preview (left 56%) ----
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.anchor_bottom = 1.0
	svc.anchor_right = 0.56
	menu_layer.add_child(svc)
	svc.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseMotion and (ev.button_mask & MOUSE_BUTTON_MASK_LEFT):
			_char_spin += ev.relative.x * 0.012
		elif ev is InputEventScreenDrag:
			_char_spin += ev.relative.x * 0.012)
	_char_vp = SubViewport.new()
	_char_vp.transparent_bg = true
	_char_vp.own_world_3d = true
	_char_vp.msaa_3d = Viewport.MSAA_4X
	svc.add_child(_char_vp)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.62, 0.6, 0.58)
	e.ambient_light_energy = 0.85
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = e
	_char_vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation = Vector3(-0.55, 0.55, 0)
	key.light_energy = 1.7
	key.light_color = Color(1.0, 0.93, 0.82)
	key.shadow_enabled = true
	_char_vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation = Vector3(-0.25, PI + 0.6, 0)
	rim.light_energy = 1.0
	rim.light_color = Color(1.0, 0.8, 0.55)
	_char_vp.add_child(rim)
	var fill := DirectionalLight3D.new()
	fill.rotation = Vector3(-0.2, -0.9, 0)
	fill.light_energy = 0.45
	_char_vp.add_child(fill)
	var floor_m := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.75
	cyl.bottom_radius = 0.8
	cyl.height = 0.08
	floor_m.mesh = cyl
	var fm := StandardMaterial3D.new()
	# v43: light polished-concrete plinth to match the bright modern shop photo
	fm.albedo_color = Color(0.58, 0.57, 0.55)
	fm.roughness = 0.3
	fm.emission_enabled = true
	fm.emission = Color(0.9, 0.88, 0.84)
	fm.emission_energy_multiplier = 0.02
	floor_m.material_override = fm
	floor_m.position.y = -0.04
	_char_vp.add_child(floor_m)
	_char_cam = Camera3D.new()
	_char_cam.fov = 30
	_char_vp.add_child(_char_cam)
	_char_cam.current = true
	_char_frame_cam()
	# ---- right side: the shop counter ----
	var side := PanelContainer.new()
	side.anchor_left = 0.56
	side.anchor_right = 1.0
	side.anchor_bottom = 1.0
	side.offset_left = 6
	side.offset_right = -14
	side.offset_top = 12
	side.offset_bottom = -12
	var ssb := StyleBoxFlat.new()
	ssb.bg_color = Color(INK, 0.84)
	ssb.border_color = Color(GOLD, 0.55)
	ssb.set_border_width_all(1)
	ssb.set_corner_radius_all(16)
	ssb.content_margin_left = 14
	ssb.content_margin_right = 14
	ssb.content_margin_top = 10
	ssb.content_margin_bottom = 10
	side.add_theme_stylebox_override("panel", ssb)
	menu_layer.add_child(side)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side.add_child(sc)
	_touch_scroll(sc)
	_char_ui = VBoxContainer.new()
	_char_ui.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_char_ui.add_theme_constant_override("separation", 6)
	sc.add_child(_char_ui)
	# top-left back / zoom buttons over the preview
	var back := _btn(menu_layer, tr2("‹  Back", "رجوع  ›"), _show_main_menu, 22)
	back.position = Vector2(16, 14)
	back.size = Vector2(140, 50)
	var zb := _btn(menu_layer, tr2("Zoom face", "قرّب على الوش"), func():
		_char_zoom = not _char_zoom
		_char_frame_cam(), 20)
	zb.position = Vector2(16, 72)
	zb.size = Vector2(170, 46)
	_char_step(0)

func _char_frame_cam() -> void:
	if _char_cam == null or not is_instance_valid(_char_cam): return
	if _char_zoom:
		_char_cam.fov = 22
		_char_cam.position = Vector3(0, 1.62, 1.55)
		_char_cam.look_at(Vector3(0, 1.55, 0))
	else:
		_char_cam.fov = 30
		_char_cam.position = Vector3(0, 1.05, 4.3)
		_char_cam.look_at(Vector3(0, 0.9, 0))

func _char_step(d: int) -> void:
	var ids := People.all_ids()
	_char_idx = (_char_idx + d + ids.size()) % ids.size()
	_char_look = People.saved_look(ids[_char_idx])
	if _shot_look != "":
		var q := _shot_look.split(",")
		if _shot_char != "": _char_idx = maxi(0, ids.find(People.base_id(_shot_char)))
		_char_look = {"skin": int(q[0]), "hair": int(q[1]), "outfit": int(q[2]), "cloth": int(q[3])}
		_char_spin = 0.0
		_char_zoom = q.size() > 4
		_char_frame_cam()
	_char_rebuild_preview()
	_char_build_ui()

func _char_rebuild_preview() -> void:
	var ids := People.all_ids()
	if _char_preview and is_instance_valid(_char_preview):
		_char_preview.queue_free()
	_char_preview = People.make("%s:%d" % [ids[_char_idx], int(_char_look.outfit)])
	People.apply_look(_char_preview, _char_look)
	_char_vp.add_child(_char_preview)
	_char_preview.rotation.y = _char_spin
	People.play_idle(_char_preview)

func _char_build_ui() -> void:
	for c in _char_ui.get_children():
		c.queue_free()
	var ids := People.all_ids()
	var id: String = ids[_char_idx]
	var ar: bool = Save.setting("lang") == "ar"
	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", 8)
	_char_ui.add_child(top)
	_btn(top, "  ‹  ", func(): _char_step(-1), 30).custom_minimum_size = Vector2(64, 50)
	var nm := VBoxContainer.new()
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.add_theme_constant_override("separation", -4)
	top.add_child(nm)
	nm.add_child(_lbl(People.display_name(id, ar), f_title, 30))
	var mark := ("  • " + tr2("current", "الحالية")) if id == _char_id() else ""
	nm.add_child(_lbl("%d / %d%s" % [_char_idx + 1, ids.size(), mark], f_num, 16, Color(GOLD, 0.85)))
	_btn(top, "  ›  ", func(): _char_step(1), 30).custom_minimum_size = Vector2(64, 50)
	_gold_rule(_char_ui, 300)
	_char_swatches(tr2("Skin tone", "لون البشرة"), "skin", People.SKIN_TONES)
	_char_swatches(tr2("Hair colour", "لون الشعر"), "hair", People.HAIR_COLORS)
	_char_ui.add_child(_lbl(tr2("Outfit", "اللبس"), font, 18, Color(1, 1, 1, 0.85), HORIZONTAL_ALIGNMENT_LEFT if not ar else HORIZONTAL_ALIGNMENT_RIGHT))
	var orow := HBoxContainer.new()
	orow.add_theme_constant_override("separation", 8)
	_char_ui.add_child(orow)
	for k in People.LOOK_COUNT:
		var ob := _btn(orow, tr2("Outfit %d", "طقم %d") % (k + 1), func():
			_char_look.outfit = k
			_char_rebuild_preview()
			_char_build_ui(), 18)
		ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ob.custom_minimum_size.y = 44
		if int(_char_look.outfit) == k:
			ob.add_theme_stylebox_override("normal", _hero_box())
			ob.add_theme_color_override("font_color", INK)
	_char_swatches(tr2("Clothes colour", "لون الهدوم"), "cloth", People.CLOTH_COLORS)
	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 8)
	_char_ui.add_child(brow)
	var rb := _btn(brow, tr2("Reset", "زي ما كان"), func():
		_char_look = People.default_look()
		_char_rebuild_preview()
		_char_build_ui(), 18)
	rb.custom_minimum_size = Vector2(120, 52)
	var bs := _btn(brow, tr2("Wear & play", "البس والعب"), _char_pick, 24)
	bs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bs.add_theme_font_override("font", f_title)
	bs.add_theme_stylebox_override("normal", _hero_box())
	bs.add_theme_color_override("font_color", INK)

func _char_swatches(cap: String, key: String, cols: Array) -> void:
	var ar: bool = Save.setting("lang") == "ar"
	_char_ui.add_child(_lbl(cap, font, 18, Color(1, 1, 1, 0.85), HORIZONTAL_ALIGNMENT_RIGHT if ar else HORIZONTAL_ALIGNMENT_LEFT))
	var g := HFlowContainer.new()
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	_char_ui.add_child(g)
	for k in cols.size():
		var b := Button.new()
		b.custom_minimum_size = Vector2(44, 44)
		var sb := StyleBoxFlat.new()
		var c: Color = cols[k]
		sb.bg_color = Color(0.2, 0.2, 0.22) if k == 0 else Color(c, 1.0)
		sb.set_corner_radius_all(22)
		var sel := int(_char_look.get(key, 0)) == k
		sb.border_color = GOLD if sel else Color(1, 1, 1, 0.25)
		sb.set_border_width_all(4 if sel else 1)
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, sb)
		if k == 0:
			b.text = "↺"
			b.tooltip_text = tr2("Original", "الأصلي")
			b.add_theme_font_size_override("font_size", 20)
		b.pressed.connect(func():
			sfx.play_ui()
			_char_look[key] = k
			if _char_preview and is_instance_valid(_char_preview):
				People.apply_look(_char_preview, _char_look)
			_char_build_ui())
		g.add_child(b)

func _char_pick() -> void:
	var ids := People.all_ids()
	Save.data["character"] = ids[_char_idx]
	People.save_look(ids[_char_idx], _char_look)
	Save.save()
	_build_people()   # the chosen one is never a pedestrian
	if player and is_instance_valid(player) and driver_body and is_instance_valid(driver_body):
		_seat_driver()
	_toast(tr2("Character selected", "تم اختيار الشخصية"))
	_char_build_ui()


# ------------------------------------------------------------ v33 media --
## Radio / music picker. Only one source plays at a time (Media autoload).
var media_panel: MediaPanel
func _toggle_media_panel() -> void:
	if media_panel and is_instance_valid(media_panel):
		media_panel.queue_free()
		media_panel = null
		return
	media_panel = MediaPanel.new()
	media_panel.font = font
	media_panel.f_num = f_num
	hud.add_child(media_panel)


# ------------------------------------------------- v34 mechanic workshop --
## 3D props in front of the workshop photo so the garage reads as a real
## Egyptian mechanic shop (ورشة): two-post lift, tool chests, tyre stacks,
## oil drums, yellow safety lines and hanging work lamps.
func _build_mechanic_props(p: Vector3) -> void:
	var props := Node3D.new()
	props.name = "MechanicProps"
	garage_room.add_child(props)
	var blue: StandardMaterial3D = _pmat(Color(0.1, 0.25, 0.6), 0.45, 0.3)
	var yellow: StandardMaterial3D = _pmat(Color(0.95, 0.75, 0.1), 0.5, 0.2)
	var red: StandardMaterial3D = _pmat(Color(0.62, 0.07, 0.05), 0.35, 0.4)
	var steel: StandardMaterial3D = _pmat(Color(0.7, 0.7, 0.72), 0.3, 0.9)
	var rubber: StandardMaterial3D = _pmat(Color(0.04, 0.04, 0.045), 0.85)
	# two-post lift (posts either side of the turntable, arms folded on the floor)
	for sx in [-1.0, 1.0]:
		_pbox(props, p, Vector3(0.42, 3.6, 0.42), Vector3(sx * 4.7, 1.8, -2.4), blue)
		_pbox(props, p, Vector3(0.9, 0.08, 0.9), Vector3(sx * 4.7, 0.04, -2.4), blue)
		_pbox(props, p, Vector3(0.12, 3.0, 0.08), Vector3(sx * 4.48, 1.9, -2.18), steel)
		var arm: MeshInstance3D = _pbox(props, p, Vector3(1.7, 0.1, 0.18), Vector3(sx * 3.9, 0.22, -1.7), yellow)
		arm.rotation.y = sx * 0.5
	_pbox(props, p, Vector3(9.8, 0.3, 0.3), Vector3(0, 3.75, -2.4), blue)
	# tool chests
	for e in [[-6.6, -4.2], [6.9, -4.6]]:
		_pbox(props, p, Vector3(1.5, 1.05, 0.65), Vector3(e[0], 0.55, e[1]), red)
		for k in 4:
			_pbox(props, p, Vector3(1.3, 0.025, 0.02), Vector3(e[0], 0.25 + k * 0.22, e[1] + 0.335), steel)
		_pbox(props, p, Vector3(1.55, 0.05, 0.7), Vector3(e[0], 1.1, e[1]), steel)
	# tyre stacks
	for e in [[-7.4, -2.0, 4], [7.6, -2.6, 3], [-8.4, -3.4, 5]]:
		for k in int(e[2]):
			var t := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 0.22
			tm.outer_radius = 0.38
			tm.rings = 24
			tm.ring_segments = 12
			t.mesh = tm
			t.scale = Vector3(1, 0.9, 1)
			t.material_override = rubber
			t.position = p + Vector3(e[0], 0.13 + k * 0.25, e[1])
			props.add_child(t)
	# oil drums
	for e in [[5.8, -5.2, Color(0.15, 0.3, 0.6)], [6.6, -5.6, Color(0.6, 0.12, 0.05)]]:
		var d := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.32
		cm.bottom_radius = 0.32
		cm.height = 0.95
		d.mesh = cm
		d.material_override = _pmat(e[2], 0.5, 0.5)
		d.position = p + Vector3(e[0], 0.475, e[1])
		props.add_child(d)
	# yellow safety lines round the bay
	var line: StandardMaterial3D = _pmat(Color(0.9, 0.7, 0.08), 0.7)
	for sx in [-1.0, 1.0]:
		_pbox(props, p, Vector3(0.14, 0.01, 10.0), Vector3(sx * 4.1, 0.02, 1.5), line)
	_pbox(props, p, Vector3(8.34, 0.01, 0.14), Vector3(0, 0.02, -3.5), line)
	# hanging work lamps (warm glow)
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.85, 0.55)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.78, 0.45)
	glow.emission_energy_multiplier = 3.0
	for sx in [-1.0, 1.0]:
		_pbox(props, p, Vector3(0.02, 1.6, 0.02), Vector3(sx * 2.6, 6.6, -1.0), steel)
		var lamp: MeshInstance3D = _pbox(props, p, Vector3(1.6, 0.08, 0.22), Vector3(sx * 2.6, 5.8, -1.0), glow)
		var ol := OmniLight3D.new()
		ol.position = lamp.position + Vector3(0, -0.4, 0)
		ol.omni_range = 7.0
		ol.light_energy = 1.2
		ol.light_color = Color(1.0, 0.82, 0.55)
		props.add_child(ol)

func _pmat(c: Color, rough := 0.5, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m

func _pbox(props: Node3D, p: Vector3, size: Vector3, pos: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = p + pos
	props.add_child(mi)
	return mi
