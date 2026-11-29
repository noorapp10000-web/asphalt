extends Node
## Autoload "Save" — persistent offline progress, garage config and settings.

const PATH := "user://parking_master_save_v8.json"
## All cars are free and unlocked from the start.
const DEFAULT_CAR := "fusion"

const CARS := {
	# v24: real Sketchfab models (GLB), weakest -> strongest. "bake" tells
	# tools/bake_cars.gd which parts are wheels / steering wheel / lamps.
	# v26: the classic Fiat 500 was replaced by a 2010 Ford Fusion Sport with a
	# full interior (dashboard, gauges, seats, door panels) and real lamp units.
	"fusion": {"paint_mat": ["material_2"], "name": "Ford Fusion Sport (2010)", "model": "res://assets/cars/src/fusion.glb", "price": 0, "len": 4.84, "wheelbase": 2.73, "mass": 1570.0, "kw": 196.0, "torque": 337.0, "rpm": 6500.0, "vmax": 210.0, "drive": "fwd", "grip": 3.0, "brake_g": 1.1, "steer": 0.58, "view_pitch": -0.08, "view_fov": 78.0, "scan": true, "author": "amirbuilds2000", "license": "Sketchfab Free Standard", "url": "https://sketchfab.com/3d-models/b0668868f316497ca5f4f9be6b1f71a7",
		"bake": {"wheels": ["fl wheel_", "fr wheel_", "rl wheel_", "rr wheel_"], "steer": ["steering wheel_"], "head": ["left headlight_108/glass", "right headlight_151/glass"], "tail": ["left tailight_74/", "right taillight_83/"], "ind": [], "glass": ["/glass_"], "mirror": [], "drop": [], "doors": {"DoorFL": ["fl door_"], "DoorFR": ["fr door_"], "DoorRL": ["rl door_"], "DoorRR": ["rr door_"]}}},
	"corolla": {"paint_mat": ["main_paint", "main_paint.001"], "name": "Toyota Corolla 1.6 (2014)", "model": "res://assets/cars/src/corolla.glb", "price": 0, "len": 4.62, "wheelbase": 2.70, "mass": 1260.0, "kw": 97.0, "torque": 160.0, "rpm": 6400.0, "vmax": 195.0, "drive": "fwd", "grip": 2.9, "brake_g": 1.05, "steer": 0.6, "view_pitch": -0.09, "view_fov": 78.0, "scan": true, "author": "armoredwave", "license": "CC BY 4.0", "url": "https://sketchfab.com/3d-models/36f95efb0585464cae43a25a3b3392e8",
		"bake": {"wheels": ["corolla_e180_wheels"], "steer": ["corolla_e180_steering"], "head": ["corolla_e180_frontlights_klosz"], "tail": [], "ind": [], "glass": ["corolla_e180_windows"], "mirror": ["miror"], "drop": [], "door_cut": {"DoorFL": {"x0": 0.60, "x1": 1.20, "y0": 0.37, "y1": 1.42, "z0": -0.34, "z1": 0.72, "keep_out": {"x0": 0.80, "y0": 1.00, "z0": 0.55}, "cut_from": ["corolla_e180_body", "corolla_e180_windows", "corolla_e180_interior1"]}}}},
	"c8": {"paint_mat": ["Body_Color"], "name": "Chevrolet Corvette C8 Stingray", "model": "res://assets/cars/src/c8.glb", "price": 0, "len": 4.63, "wheelbase": 2.72, "mass": 1530.0, "kw": 369.0, "torque": 637.0, "rpm": 6600.0, "vmax": 312.0, "drive": "rwd", "grip": 3.4, "brake_g": 1.3, "steer": 0.56, "eye": Vector3(0.354, 1.02, -0.32), "view_pitch": -0.05, "view_fov": 80.0, "scan": true, "author": "Haris3D", "license": "CC BY 4.0", "url": "https://sketchfab.com/3d-models/790c40ccff6843eab0b7b4bd18421ff8",
		"bake": {"wheels": [" wheel/"], "steer": ["steering wheel"], "head": ["headlights_headlights", "day lights_day"], "tail": ["taillights_taillights", "brake lights_brake"], "ind": ["indicator"], "glass": ["glasses/"], "mirror": ["|mirror|"], "drop": [], "doors": {"DoorFL": ["left door"], "DoorFR": ["right door"]}}},
	"gtr35": {"paint_mat": ["r35_paint"], "name": "Nissan GT-R R35", "model": "res://assets/cars/src/gtr35.glb", "price": 0, "len": 4.71, "wheelbase": 2.78, "mass": 1750.0, "kw": 419.0, "torque": 632.0, "rpm": 7100.0, "vmax": 315.0, "drive": "awd", "grip": 3.5, "brake_g": 1.35, "steer": 0.56, "view_pitch": -0.10, "view_fov": 78.0, "scan": true, "author": "BlackSnow02", "license": "CC BY 4.0", "url": "https://sketchfab.com/3d-models/7b142ea3376e4811a326256c59bbc7a2",
		"bake": {"wheels": ["r35_wheel_05a", "3_wheel"], "wheel_skip": ["caliper"], "steer": ["r35_steer_2017"], "head": ["r35_headlight_"], "tail": ["_r35_taillight_2017_0"], "ind": ["taillight_l_2017_r35_signal_r_2017_0", "taillight_r_2017_r35_signal_r_2017_0"], "glass": ["r35_glass", "windshield", "backlight", "window"], "mirror": ["mirror_l_cf_mirror", "mirror_r_cf_mirror", "intmirror_mirror"], "drop": [], "doors": {"DoorFL": ["r35_door_r_001", "r35_doorglass_l", "r35_doorpanel_l"], "DoorFR": ["r35_door_r", "r35_doorglass_r", "r35_doorpanel_r"]}}},
	"mustang": {"paint_mat": ["carpaint"], "name": "Ford Mustang Shelby GT500", "model": "res://assets/cars/src/mustang.glb", "price": 0, "len": 4.82, "wheelbase": 2.72, "mass": 1916.0, "kw": 565.0, "torque": 847.0, "rpm": 7500.0, "vmax": 290.0, "drive": "rwd", "grip": 3.4, "brake_g": 1.25, "steer": 0.56, "eye": Vector3(0.366, 1.09, -0.30), "view_pitch": -0.06, "view_fov": 80.0, "scan": true, "author": "saitoyang", "license": "CC BY 4.0", "url": "https://sketchfab.com/3d-models/0eaa7a16796540f29461ddae05ecdeb3",
		"bake": {"wheels": ["gt500_wheel_"], "steer": ["gt500_steer_"], "head": ["headlight_l_light", "headlight_r_light"], "tail": ["taillightglass"], "ind": [], "glass": ["glass", "windshield", "backlight"], "mirror": ["mirror_r_mirror", "mirror_l_mirror", "mirror_int_glossblack"], "drop": [], "doors": {"DoorFL": ["gt500_door_l", "gt500_doorglass_l"], "DoorFR": ["gt500_door_r", "gt500_doorglass_r"]}}},
	"centenario": {"paint_mat": ["Body_Colour", "Material.013", "Material"], "name": "Lamborghini Centenario LP 770-4", "model": "res://assets/cars/src/centenario.glb", "price": 0, "len": 4.92, "wheelbase": 2.70, "mass": 1520.0, "kw": 566.0, "torque": 690.0, "rpm": 8600.0, "vmax": 350.0, "drive": "awd", "grip": 3.8, "brake_g": 1.4, "steer": 0.55, "view_pitch": -0.10, "view_fov": 78.0, "scan": true, "author": "Lambo_SC04", "license": "CC BY 4.0", "url": "https://sketchfab.com/3d-models/d679af35b5694301a185c7454a700c73",
		"bake": {"wheels": ["<wheel_0/", "<wheel_003_2/"], "wheel_skip": ["material.003"], "steer": ["movsteer"], "head": ["ligt_blc"], "tail": ["ligt_red"], "ind": [], "glass": ["klm_26/", "|glass", "gls_ar"], "mirror": ["cr_001_12/object_65|", "cr_002_17/object_77|"], "drop": ["<wheel_001_1/", "df_29/", "012_30/"], "scissor": true, "doors": {"DoorFL": ["left door_002_15", "klm_001_13"], "DoorFR": ["left door_001_19", "klm_003_18"]}}},
	# v45: microbus (garage "Microbus" tab, "Microbus driver" mode). Toyota
	# HiAce H200 LWB Combi with a full cabin; 3.0 D-4D (1KD-FTV) turbo diesel
	# like the Cairo microbuses: low-rev pull, heavy, tall (higher centre of
	# mass = more body roll), wide turning circle.
	"hiace": {"van": true, "paint_mat": ["hiace_carpaint"], "name": "Toyota HiAce Microbus (H200)", "model": "res://assets/cars/src/hiace.glb", "price": 0, "len": 4.84, "wheelbase": 2.57, "mass": 2050.0, "kw": 106.0, "torque": 300.0, "rpm": 4400.0, "vmax": 160.0, "com_y": 0.42, "eye": Vector3(0.518, 1.68, 1.17), "eye_head": true, "drive": "rwd", "grip": 2.75, "brake_g": 0.95, "steer": 0.62, "view_pitch": -0.15, "view_yaw": 0.0, "view_fov": 80.0, "scan": true, "author": "niev", "license": "CC BY 4.0", "url": "https://sketchfab.com/3d-models/6d9460544918485c8ce36c07747e1bdd",
		"bake": {"wheels": ["|rim", "|tire", "|brakedisk"], "steer": ["sw_steer_rim"], "head": ["lamp_head_front"], "tail": ["lamp_tail_rear"], "ind": ["lamp_indicator"], "glass": ["|windowglass", "|clearglass", "|redglass", "|orangeglass"], "mirror": ["|mirror"], "drop": [], "door_cut": {"DoorFL": {"x0": 0.60, "x1": 1.20, "y0": 0.42, "y1": 1.72, "z0": 0.75, "z1": 1.85, "depth": 3, "keep_out": {"x0": 1.00, "y0": 1.30, "z0": 1.45, "inner_clip": 0.87, "inner_clip_window": {"z0": 0.80, "z1": 1.85, "y1": 0.98, "clip": 0.915}}, "keep_boxes": [{"x0": 0.40, "x1": 0.82, "y0": 0.30, "y1": 1.80, "z0": 1.05, "z1": 1.95}, {"x0": 0.82, "x1": 1.10, "y0": 0.36, "y1": 0.52, "z0": 1.08, "z1": 1.38}], "ribbon_skip": {"z0": 0.78, "z1": 1.95, "y1": 0.95, "vert_only": true}, "void_boxes": [{"x0": 0.60, "x1": 1.20, "y0": 0.43, "y1": 0.64, "z0": 1.54, "z1": 1.83}], "door_card": {"x": 0.895, "y0": 0.43, "y1": 1.36, "z0": 0.76, "z1": 1.84}, "cut_from": ["object_4", "object_5", "object_6", "object_7", "object_8", "object_9", "object_11", "object_12", "object_13", "object_14", "object_15", "object_16", "object_17", "object_27", "object_28", "object_31"]}}, "well_liners": [{"cx0": 0.50, "cx1": 0.91, "cy": 0.365, "cz": 1.315, "r": 0.54}], "floor_pan": {"y": 0.405, "x0": -0.88, "x1": 0.88, "z0": 0.45, "z1": 1.72}, "floor_pan2": {"y": 0.405, "x0": -0.88, "x1": 0.60, "z0": 1.72, "z1": 1.95}}},
	# v41: motorcycles, weakest -> strongest (garage "Bikes" tab). Real
	# Sketchfab models split by tools/bake_bikes.gd into body / fork / wheels,
	# scaled to the real wheelbase. Physics = 4 hidden narrow wheels.
	"vespa": {"bike": true, "lamp_tex": true, "rider": "scooter", "paint_mat": [], "name": "Vespa 150 Super", "model": "res://assets/bikes/lite/vespa.scn", "price": 0, "len": 1.80, "wheelbase": 1.23, "mass": 105.0, "kw": 6.0, "torque": 10.5, "rpm": 5500.0, "vmax": 92.0, "drive": "rwd", "grip": 2.8, "brake_g": 0.8, "steer": 0.55, "view_pitch": -0.05, "view_fov": 78.0, "author": "sa3d", "license": "CC BY 4.0", "url": "https://sketchfab.com/3d-models/bf3699774a564ecb9671146281859b41"},
	"sonic": {"bike": true, "rider": "naked", "paint_mat": [], "name": "Honda Sonic 150R", "model": "res://assets/bikes/lite/sonic.scn", "price": 0, "len": 1.94, "wheelbase": 1.275, "mass": 114.0, "kw": 11.8, "torque": 13.5, "rpm": 9000.0, "vmax": 135.0, "drive": "rwd", "grip": 3.0, "brake_g": 0.95, "steer": 0.52, "view_pitch": -0.05, "view_fov": 80.0, "author": "revartworks", "license": "Sketchfab Free Standard", "url": "https://sketchfab.com/3d-models/6ec7a35b8dcc4b57942e5d265594c4eb"},
	"mt07": {"bike": true, "rider": "naked", "paint_mat": [], "name": "Yamaha MT-07", "model": "res://assets/bikes/lite/mt07.scn", "price": 0, "len": 2.085, "wheelbase": 1.40, "mass": 184.0, "kw": 54.0, "torque": 67.0, "rpm": 9000.0, "vmax": 214.0, "drive": "rwd", "grip": 3.2, "brake_g": 1.05, "steer": 0.5, "view_pitch": -0.05, "view_fov": 80.0, "author": "Nell_A4", "license": "CC BY 4.0", "url": "https://sketchfab.com/3d-models/5dc9fd1a7d81449e853c12f4f8858972"},
	"cbr600": {"bike": true, "rider": "sport", "paint_mat": [], "name": "Honda CBR600RR", "model": "res://assets/bikes/lite/cbr600.scn", "price": 0, "len": 2.03, "wheelbase": 1.375, "mass": 194.0, "kw": 89.0, "torque": 64.0, "rpm": 13500.0, "vmax": 260.0, "drive": "rwd", "grip": 3.3, "brake_g": 1.12, "steer": 0.5, "view_pitch": -0.05, "view_fov": 80.0, "author": "joan151006", "license": "CC BY 4.0", "url": "https://sketchfab.com/3d-models/c55de4b5e63847e188add3736aed58bf"},
	"busa": {"bike": true, "rider": "sport", "paint_mat": [], "name": "Suzuki Hayabusa", "model": "res://assets/bikes/lite/busa.scn", "price": 0, "len": 2.18, "wheelbase": 1.48, "mass": 264.0, "kw": 140.0, "torque": 150.0, "rpm": 9700.0, "vmax": 299.0, "drive": "rwd", "grip": 3.35, "brake_g": 1.15, "steer": 0.48, "view_pitch": -0.05, "view_fov": 80.0, "author": "JUSTGAME", "license": "CC BY 4.0", "url": "https://sketchfab.com/3d-models/121f40c2c0974fb08823f3bd93c578fe"},
	"panigale": {"bike": true, "rider": "sport", "paint_mat": [], "name": "Ducati Panigale V4", "model": "res://assets/bikes/lite/panigale.scn", "price": 0, "len": 2.10, "wheelbase": 1.469, "mass": 198.0, "kw": 158.0, "torque": 124.0, "rpm": 13000.0, "vmax": 305.0, "drive": "rwd", "grip": 3.4, "brake_g": 1.2, "steer": 0.48, "view_pitch": -0.05, "view_fov": 80.0, "author": "IrfanMuaz", "license": "CC BY 4.0", "url": "https://sketchfab.com/3d-models/3f1067a86c4c4c3bbfddf61ec0232446"},
}

const UPGRADE_COST := [0, 2500, 6000, 12000]
const PAINTS := [
	Color(1, 1, 1), Color(0.12, 0.12, 0.13), Color(0.75, 0.1, 0.1), Color(0.1, 0.25, 0.7),
	Color(0.95, 0.7, 0.1), Color(0.15, 0.55, 0.25), Color(0.55, 0.55, 0.6), Color(0.95, 0.4, 0.1),
	Color(0.45, 0.15, 0.55), Color(0.1, 0.6, 0.7), Color(0.85, 0.85, 0.75), Color(0.4, 0.25, 0.15),
]

## v31 rim finishes (key -> colour, metallic, roughness)
const RIMS := {"default": [], "dark": [Color(0.04, 0.04, 0.045), 0.6, 0.35], "chrome": [Color(0.92, 0.93, 0.95), 1.0, 0.08], "gold": [Color(0.85, 0.66, 0.25), 1.0, 0.2], "bronze": [Color(0.45, 0.3, 0.16), 0.9, 0.3]}

const NEON := [Color(0.1, 0.6, 1.0), Color(1.0, 0.1, 0.6), Color(0.2, 1.0, 0.3), Color(1.0, 0.5, 0.05), Color(0.6, 0.2, 1.0), Color(1, 1, 1)]

var data := {}

func _ready() -> void:
	load_data()

func defaults() -> Dictionary:
	return {
		"money": 5000, "owned": CARS.keys(), "selected": DEFAULT_CAR,
		"cfg": {}, "stars": {}, "best": {}, "odometer": 0.0,
		"settings": {"lang": "ar", "sens": 1.0, "quality": 1, "auto_gear": true, "music": true, "vol": 0.8, "units": "kmh", "tcs": true},
	}

func load_data() -> void:
	data = defaults()
	if FileAccess.file_exists(PATH):
		var f := FileAccess.open(PATH, FileAccess.READ)
		var parsed = JSON.parse_string(f.get_as_text())
		if parsed is Dictionary:
			for k in parsed.keys():
				data[k] = parsed[k]
	data.settings.auto_gear = true
	var d := defaults()
	# every car in the line-up is owned (free); drop cars that no longer exist
	data.owned = CARS.keys()
	if not CARS.has(String(data.get("selected", ""))):
		data.selected = DEFAULT_CAR
	if data.cfg is Dictionary:
		for id in data.cfg.keys():
			if not CARS.has(id):
				data.cfg.erase(id)
	for k in d.settings.keys():
		if not data.settings.has(k):
			data.settings[k] = d.settings[k]
	# v15: phones start on the Low (smooth) graphics preset once
	if not data.settings.has("perf_v15"):
		data.settings.perf_v15 = true
		data.settings.quality = 0 if OS.has_feature("mobile") else 1

func save() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "\t"))

func car_cfg(id: String) -> Dictionary:
	if not data.cfg.has(id):
		data.cfg[id] = {"paint": -1, "wheels": "default", "engine": 0, "brakes": 0, "tires": 0, "susp": 0, "height": 0.0, "neon": -1, "v31": true}
	var c: Dictionary = data.cfg[id]
	# v31: paint/rims/height now really apply; old saves start on factory paint
	if not c.has("v31"):
		c.v31 = true
		c.paint = -1
		c.height = clampf(float(c.get("height", 0.0)), -0.02, 0.08)
	return c

## v31: Egyptian plate text (shared by the player's cars): up to 4 digits,
## up to 3 Arabic letters. Stored as typed; shown with Arabic-Indic digits.
const PLATE_LETTERS := "ابتثجحخدذرزسشصضطظعغفقكلمنهوىيأإآةء"
func plate() -> Dictionary:
	var p = data.get("plate", null)
	if not (p is Dictionary):
		p = {"num": "1", "let": "سيف"}
		data.plate = p
	return p

static func clean_plate_num(t: String) -> String:
	var out := ""
	for ch in t:
		var c := ch.unicode_at(0)
		if c >= 0x30 and c <= 0x39: out += ch
		elif c >= 0x660 and c <= 0x669: out += char(0x30 + c - 0x660)
		elif c >= 0x6F0 and c <= 0x6F9: out += char(0x30 + c - 0x6F0)
		if out.length() >= 4: break
	return out

static func clean_plate_let(t: String) -> String:
	var out := ""
	for ch in t:
		if ch in PLATE_LETTERS: out += ch
		if out.length() >= 3: break
	return out

static func arabic_digits(t: String) -> String:
	var out := ""
	for ch in t:
		var c := ch.unicode_at(0)
		out += char(0x660 + c - 0x30) if c >= 0x30 and c <= 0x39 else ch
	return out

func setting(key: String):
	return data.settings.get(key)

## v49: weak phones (<= 3 GB RAM or an old GPU such as Adreno 3xx-5xx,
## Mali-T / Mali-G51/G52/G71/G72, PowerVR) get the extra-light profile:
## no full-city warm-up render, fewer cars/people, lower resolution and a
## shorter draw distance. "--lowend" forces it on desktop for testing.
var _low_end := -1
func low_end() -> bool:
	if _low_end < 0:
		var on := "--lowend" in OS.get_cmdline_user_args()
		if OS.has_feature("mobile"):
			var mem: Dictionary = OS.get_memory_info()
			var ram := int(mem.get("physical", -1))
			if ram > 0 and ram < 3_700_000_000:
				on = true
			var gpu := RenderingServer.get_video_adapter_name().to_lower()
			var re := RegEx.new()
			re.compile("adreno[^0-9]*[1-5][0-9][0-9]\\b|mali-t|mali-g(31|51|52|71|72)\\b|mali-4|powervr|sgx")
			if re.search(gpu) != null:
				on = true
		_low_end = 1 if on else 0
	return _low_end == 1

func add_money(v: int) -> void:
	data.money = int(data.money) + v
	save()

func t(en: String, ar: String) -> String:
	return ar if data.settings.lang == "ar" else en
