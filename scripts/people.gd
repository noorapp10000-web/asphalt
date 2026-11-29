extends Node3D
## v40 — people of ARKAB.
## 30 photoreal, fully rigged humans (Microsoft Rocketbox, MIT licence, real
## motion-capture walk / run / idle, five-finger hands) in two outfits each =
## 60 selectable characters. This node also runs the city's
## pedestrians: they walk the sidewalks around every block, wait at the curb
## and cross on the zebra only while the cars they cross have a red light,
## can be knocked down by a car and stop the traffic in front of them.
## The character the player picked never appears as a pedestrian.

const MODELS := ["m01", "m02", "m03", "m04", "m05", "m06", "m07", "m08", "m09", "m10",
	"m11", "m12", "m13", "m14", "m15", "f01", "f02", "f03", "f04", "f05", "f06", "f07", "f08",
	"f09", "f10", "f11", "f12", "f13", "f14", "f15"]
## two outfits per person: look 0 = original clothes, look 1 = second outfit
## (res://assets/people/<id>_b.jpg, skin and face untouched)
const NAMES := {
	"m01": ["Karim", "كريم"], "m02": ["Hesham", "هشام"], "m03": ["Amr", "عمرو"], "m04": ["Tarek", "طارق"],
	"m05": ["Adel", "عادل"], "m06": ["Mahmoud", "محمود"], "m07": ["Sayed", "سيد"], "m08": ["Fathy", "فتحي"],
	"m09": ["Ahmed", "أحمد"], "m10": ["Youssef", "يوسف"], "m11": ["Hassan", "حسن"], "m12": ["Ali", "علي"],
	"m13": ["Khaled", "خالد"], "m14": ["Tamer", "تامر"], "m15": ["Ibrahim", "إبراهيم"],
	"f01": ["Mariam", "مريم"], "f02": ["Nada", "ندى"], "f03": ["Salma", "سلمى"], "f04": ["Rana", "رنا"],
	"f05": ["Nour", "نور"], "f06": ["Laila", "ليلى"], "f07": ["Hana", "هنا"], "f08": ["Sara", "سارة"],
	"f09": ["Mona", "منى"], "f10": ["Dina", "دينا"], "f11": ["Reem", "ريم"], "f12": ["Yasmin", "ياسمين"],
	"f13": ["Farida", "فريدة"], "f14": ["Habiba", "حبيبة"], "f15": ["Malak", "ملك"],
}
const NAMES_B := {
	"m01": ["Omar", "عمر"], "m02": ["Sherif", "شريف"], "m03": ["Hany", "هاني"], "m04": ["Wael", "وائل"],
	"m05": ["Mostafa", "مصطفى"], "m06": ["Ragab", "رجب"], "m07": ["Hamdy", "حمدي"], "m08": ["Saber", "صابر"],
	"m09": ["Ziad", "زياد"], "m10": ["Samy", "سامي"], "m11": ["Mazen", "مازن"], "m12": ["Ramy", "رامي"],
	"m13": ["Hossam", "حسام"], "m14": ["Walid", "وليد"], "m15": ["Ashraf", "أشرف"],
	"f01": ["Aya", "آية"], "f02": ["Heba", "هبة"], "f03": ["Shahd", "شهد"], "f04": ["Noha", "نهى"],
	"f05": ["Jana", "جنى"], "f06": ["Amira", "أميرة"], "f07": ["Rahma", "رحمة"], "f08": ["Esraa", "إسراء"],
	"f09": ["Marwa", "مروة"], "f10": ["Doaa", "دعاء"], "f11": ["Nesma", "نسمة"], "f12": ["Lamia", "لمياء"],
	"f13": ["Ghada", "غادة"], "f14": ["Sahar", "سحر"], "f15": ["Jomana", "جمانة"],
}
const NO_DRIVE := []
const HandPose := preload("res://scripts/hand_pose.gd")
const LOOK_COUNT := 2
const WALK_SPEED := 1.35        # m/s — real adult pace
const CROSS_SPEED := 1.7
const WALK_REF := 1.1           # ground speed the walk clip was captured at (m/s)
const RUN_REF := 3.1
const INSET := 2.2              # sidewalk line = zebra line (city.gd puts zebras 2.2 m in)
const DEFAULT_ID := "m01"

static var _scenes := {}
static var _idle_t := {}
static var _look_mats := {}

## ---------------------------------------------------------------- catalogue
## v42: 30 selectable people (one id each). The second outfit is no longer a
## separate character: it is an option in the clothes shop, together with
## skin tone, hair colour and clothes colour (see LOOK_* below).
static func all_ids() -> Array:
	var out := []
	for m in MODELS:
		if m in NO_DRIVE: continue
		out.append(m)
	return out

## Pedestrians still use both outfits so the crowd looks varied.
static func ped_ids() -> Array:
	var out := []
	for m in MODELS:
		for v in LOOK_COUNT:
			out.append("%s:%d" % [m, v])
	return out

static func base_id(id: String) -> String:
	var m := id.split(":")[0]
	return m if MODELS.has(m) else "m01"

static func display_name(id: String, ar: bool) -> String:
	var n: Array = NAMES.get(base_id(id), ["?", "?"])
	return n[1] if ar else n[0]

## ------------------------------------------------------- v42 clothes shop
## index 0 of every list = "as the model ships".
const SKIN_TONES := [Color(0, 0, 0, 0), Color(0.86, 0.70, 0.59), Color(0.80, 0.62, 0.49),
	Color(0.72, 0.53, 0.39), Color(0.62, 0.44, 0.30), Color(0.50, 0.34, 0.23),
	Color(0.38, 0.25, 0.17), Color(0.27, 0.17, 0.12)]
const HAIR_COLORS := [Color(0, 0, 0, 0), Color(0.05, 0.045, 0.045), Color(0.22, 0.13, 0.07),
	Color(0.42, 0.26, 0.13), Color(0.80, 0.64, 0.38), Color(0.55, 0.20, 0.08),
	Color(0.62, 0.62, 0.64), Color(0.45, 0.10, 0.12)]
const CLOTH_COLORS := [Color(0, 0, 0, 0), Color(0.08, 0.08, 0.09), Color(0.92, 0.92, 0.9),
	Color(0.10, 0.18, 0.42), Color(0.55, 0.08, 0.08), Color(0.12, 0.35, 0.18),
	Color(0.62, 0.52, 0.36), Color(0.45, 0.45, 0.47), Color(0.85, 0.55, 0.12), Color(0.30, 0.55, 0.80)]
## average sRGB luma of skin / hair / clothes in each model's own textures
## (measured from the source atlases) so a new colour keeps the same shading.
const TONE_REF := {"f01": [0.498, 0.479, 0.17, 0.257], "f02": [0.436, 0.09, 0.436, 0.041], "f03": [0.46, 0.065, 0.16, 0.179], "f04": [0.561, 0.59, 0.084, 0.11], "f05": [0.452, 0.081, 0.233, 0.33], "f06": [0.497, 0.831, 0.043, 0.19], "f07": [0.411, 0.086, 0.137, 0.063], "f08": [0.35, 0.139, 0.257, 0.234], "f09": [0.355, 0.199, 0.144, 0.123], "f10": [0.437, 0.069, 0.077, 0.078], "f11": [0.475, 0.082, 0.072, 0.071], "f12": [0.4, 0.134, 0.151, 0.092], "f13": [0.546, 0.587, 0.175, 0.175], "f14": [0.381, 0.227, 0.143, 0.255], "f15": [0.367, 0.253, 0.176, 0.203],
	"m01": [0.429, 0.111, 0.324, 0.397], "m02": [0.474, 0.102, 0.083, 0.081], "m03": [0.453, 0.416, 0.177, 0.169], "m04": [0.353, 0.104, 0.185, 0.159], "m05": [0.45, 0.133, 0.123, 0.1], "m06": [0.389, 0.162, 0.224, 0.163], "m07": [0.429, 0.06, 0.186, 0.079], "m08": [0.415, 0.131, 0.353, 0.392], "m09": [0.526, 0.07, 0.195, 0.079], "m10": [0.456, 0.048, 0.142, 0.147], "m11": [0.463, 0.1, 0.196, 0.193], "m12": [0.239, 0.1, 0.291, 0.219], "m13": [0.382, 0.1, 0.239, 0.228], "m14": [0.449, 0.1, 0.3, 0.272], "m15": [0.377, 0.1, 0.676, 0.515]}
const LookShader := preload("res://shaders/person_look.gdshader")

static func default_look() -> Dictionary:
	return {"skin": 0, "hair": 0, "outfit": 0, "cloth": 0}

## The Save autoload, resolved at runtime so this script also parses
## headless (-s tool scripts, where autoloads are absent).
static func _save() -> Node:
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		return ml.root.get_node_or_null("Save")
	return null

## The look the player saved for this person in the clothes shop.
static func saved_look(id: String) -> Dictionary:
	var d := default_look()
	var s := _save()
	if s == null:
		return d
	var looks = s.data.get("looks", {})
	var m := base_id(id)
	if looks is Dictionary and looks.has(m) and looks[m] is Dictionary:
		for k in d.keys():
			d[k] = int(looks[m].get(k, 0))
	return d

static func save_look(id: String, look: Dictionary) -> void:
	var s := _save()
	if s == null:
		return
	if not (s.data.get("looks") is Dictionary):
		s.data["looks"] = {}
	s.data["looks"][base_id(id)] = look.duplicate()

## The player's character, dressed the way they chose in the shop.
static func make_player(id: String) -> Node3D:
	var lk := saved_look(id)
	return make("%s:%d" % [base_id(id), lk.outfit], lk)

## Re-dress an existing person (used live by the shop preview).
static func apply_look(n: Node3D, look: Dictionary) -> void:
	var model := String(n.get_meta("model", "m01"))
	var ref: Array = TONE_REF.get(model, [0.45, 0.12, 0.2, 0.2])
	var outfit := clampi(int(look.get("outfit", 0)), 0, LOOK_COUNT - 1)
	var sk := clampi(int(look.get("skin", 0)), 0, SKIN_TONES.size() - 1)
	var hr := clampi(int(look.get("hair", 0)), 0, HAIR_COLORS.size() - 1)
	var cl := clampi(int(look.get("cloth", 0)), 0, CLOTH_COLORS.size() - 1)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		if m.mesh == null: continue
		for s in m.mesh.get_surface_count():
			var src := m.mesh.surface_get_material(s)
			if not (src is BaseMaterial3D): continue
			var nm := String(src.resource_name)
			var kind := 2 if nm.ends_with("_opacity") else (1 if nm.ends_with("_head") else 0)
			var sm := ShaderMaterial.new()
			sm.shader = LookShader
			sm.resource_name = nm
			var tex: Texture2D = src.albedo_texture
			if kind == 0 and outfit == 1:
				var tb = load("res://assets/people/%s_b.jpg" % model)
				if tb: tex = tb
			sm.set_shader_parameter("albedo_tex", tex)
			if kind != 2 and src.normal_enabled and src.normal_texture:
				sm.set_shader_parameter("normal_tex", src.normal_texture)
				sm.set_shader_parameter("use_normal", true)
			sm.set_shader_parameter("kind", kind)
			if kind == 0:
				var mk = load("res://assets/people/%s_skinmask.png" % model)
				if mk:
					sm.set_shader_parameter("skin_mask", mk)
					sm.set_shader_parameter("use_mask", true)
			sm.set_shader_parameter("use_alpha", kind == 2)
			sm.set_shader_parameter("rough", 0.85 if kind == 2 else 0.68)
			sm.set_shader_parameter("skin_on", sk > 0)
			sm.set_shader_parameter("skin_col", Vector3(SKIN_TONES[sk].r, SKIN_TONES[sk].g, SKIN_TONES[sk].b))
			sm.set_shader_parameter("skin_ref", ref[0])
			sm.set_shader_parameter("hair_on", hr > 0)
			sm.set_shader_parameter("hair_col", Vector3(HAIR_COLORS[hr].r, HAIR_COLORS[hr].g, HAIR_COLORS[hr].b))
			sm.set_shader_parameter("hair_ref", ref[1])
			sm.set_shader_parameter("cloth_on", cl > 0)
			sm.set_shader_parameter("cloth_col", Vector3(CLOTH_COLORS[cl].r, CLOTH_COLORS[cl].g, CLOTH_COLORS[cl].b))
			sm.set_shader_parameter("cloth_ref", ref[3] if outfit == 1 else ref[2])
			m.set_surface_override_material(s, sm)

static func make(id: String, custom := {}) -> Node3D:
	var p := id.split(":")
	var model: String = p[0] if MODELS.has(p[0]) else "m01"
	var look := clampi(int(p[1]) if p.size() > 1 else 0, 0, LOOK_COUNT - 1)
	if not _scenes.has(model):
		_scenes[model] = load("res://assets/people/%s.glb" % model)
	var n: Node3D = (_scenes[model] as PackedScene).instantiate()
	n.set_meta("model", model)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		if m.mesh == null: continue
		for s in m.mesh.get_surface_count():
			var src := m.get_active_material(s)
			if not (src is BaseMaterial3D): continue
			var key := "%s_%d_%d" % [model, s, look]
			if not _look_mats.has(key):
				var d: BaseMaterial3D = src.duplicate()
				var nm := String(src.resource_name)
				if look == 1 and nm.ends_with("_body"):
					var tex = load("res://assets/people/%s_b.jpg" % model)
					if tex: d.albedo_texture = tex
				if nm.ends_with("_opacity"):
					# eyelashes / hair strands: alpha-clipped, double sided
					d.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
					d.alpha_scissor_threshold = 0.4
					d.cull_mode = BaseMaterial3D.CULL_BACK   # back faces of the strand cards light up white
					d.normal_enabled = false     # the source wires the strand mask as a normal map
					d.normal_texture = null
				else:
					d.cull_mode = BaseMaterial3D.CULL_BACK
				d.roughness = 0.85 if nm.ends_with("_opacity") else 0.68
				d.metallic = 0.0
				d.metallic_specular = 0.35
				_look_mats[key] = d
			m.set_surface_override_material(s, _look_mats[key])
	n.set_meta("s", 1.0)
	var sk0 := skeleton(n)
	if sk0 and sk0.find_bone("LeftHandIndex1") < 0 and sk0.find_bone("LeftHand") >= 0:
		_mitten(n, sk0, model)
	if sk0 and (sk0.find_bone("LeftHandIndex1") >= 0 or sk0.find_bone("LeftFing1") >= 0):
		var hp := HandPose.new()
		hp.name = "HandPose"
		sk0.add_child(hp)
		n.set_meta("hands", hp)
	var ap := anim_player(n)
	if ap:
		for a in ["walk", "run", "idle"]:
			if ap.has_animation(a):
				ap.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	var lk: Dictionary = custom
	if not lk.is_empty() and (int(lk.get("skin", 0)) > 0 or int(lk.get("hair", 0)) > 0 or int(lk.get("cloth", 0)) > 0):
		apply_look(n, lk)
	# v57: Cairo street -- about 40% of the women wear hijab, colour by model
	var hj := int(lk.get("hijab", -1))
	if hj < 0:
		# f06/f10 wear textured hijabs already; f03 is sleeveless, which a
		# hijabi would not wear, so she stays bareheaded.
		hj = (int(model.substr(1)) % 10) % HIJAB_COLS.size() + 1 if model.begins_with("f") and (int(model.substr(1)) % 10) < 4 and model != "f10" and model != "f03" else 0
	if hj > 0 and model.begins_with("f"):
		_add_hijab(n, hj - 1)
	return n

## v58: a soft-shell hijab on the Head bone. One closed hood around the
## skull with a clean-cut face oval (quads skipped, not twisted bridges),
## a darker inner shell behind the opening for cloth thickness, a cape that
## sags over chest and back and rests on the shoulders, folds, a wavy hem,
## and baked vertex shading (dark under the chin and in the fold valleys).
const HIJAB_COLS := [Color(0.10, 0.09, 0.10), Color(0.16, 0.18, 0.30), Color(0.55, 0.46, 0.36), Color(0.75, 0.72, 0.66)]
static var _hijab_m := {}
static var _hijab_mat: StandardMaterial3D

static func _hijab_mesh(ck: int) -> ArrayMesh:
	ck = ck % HIJAB_COLS.size()
	if _hijab_m.has(ck):
		return _hijab_m[ck]
	var base: Color = HIJAB_COLS[ck]
	# Snug hood (hair surface is hidden under it) flowing into a shoulder cape.
	var rings := [
		[0.235, 0.014], [0.220, 0.062], [0.195, 0.100], [0.155, 0.122],
		[0.100, 0.132], [0.045, 0.128], [-0.010, 0.118], [-0.065, 0.110],
		[-0.120, 0.132], [-0.185, 0.152], [-0.245, 0.172], [-0.310, 0.192],
	]
	# Darker under the chin and around the neck, lighter again at the hem.
	var shades := [1.00, 1.00, 0.99, 0.98, 0.97, 0.95, 0.88, 0.80, 0.80, 0.82, 0.85, 0.88]
	# Heads are elliptical: narrower across, deeper front-to-back. The cape
	# flips that: wide over the shoulders, shallow over chest and back.
	var exs := [0.90, 0.88, 0.88, 0.88, 0.88, 0.90, 0.92, 0.95, 1.00, 1.05, 1.08, 1.10]
	var ezs := [1.00, 1.02, 1.02, 1.02, 1.02, 1.00, 0.99, 0.98, 1.10, 1.08, 1.02, 0.90]
	# Face opening: rows 3..5 (brow to chin), half-angles per row.
	var open_rows := {3: 32.0, 4: 29.0, 5: 23.0}
	var seg := 24
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var idx := PackedInt32Array()
	# layer = 0 outer shell, 1 = darker inner shell (smaller, pulled back;
	# its wider opening leaves a visible fold edge around the face).
	for layer in 2:
		var inner := layer == 1
		var base_v := verts.size()
		for ri in rings.size():
			var y: float = rings[ri][0]
			var r: float = rings[ri][1]
			var shade: float = shades[ri]
			var t: float = clampf(float(ri - 7) / 4.0, 0.0, 1.0)
			if inner:
				r *= 0.93
				shade *= 0.55
			for k in seg + 1:
				var a := deg_to_rad(90.0 + 15.0 * k)
				var nx := cos(a)
				var nz := sin(a)
				var sag: float = (0.050 if nz >= 0.0 else 0.045) * nz * nz * t * t
				var yy: float = y - sag
				var rr: float = r + 0.020 * t * nx * nx
				var fold := sin(a * 3.0 + ri * 1.7)
				rr += 0.007 * t * fold
				var sh: float = shade * (1.0 - 0.08 * t * (0.5 - 0.5 * fold))
				if ri == rings.size() - 1:
					yy += 0.010 * sin(a * 5.0 + 0.6)
				var zz: float = nz * rr * ezs[ri] - (0.004 if inner else 0.0)
				verts.append(Vector3(nx * rr * exs[ri], yy, zz))
				normals.append(Vector3(nx, 0.35, nz).normalized())
				colors.append(Color(base.r * sh, base.g * sh, base.b * sh).srgb_to_linear())
		for ri in rings.size() - 1:
			for k in seg:
				if open_rows.has(ri):
					var ha: float = open_rows[ri] + (5.0 if inner else 0.0)
					var da := absf(wrapf(15.0 * (k + 0.5), -180.0, 180.0))
					if da < ha:
						continue
				var qa := base_v + ri * (seg + 1) + k
				var qb := qa + seg + 1
				idx.append_array([qa, qb, qa + 1, qa + 1, qb, qb + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = normals
	arr[Mesh.ARRAY_COLOR] = colors
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_hijab_m[ck] = m
	return m

static var _hijab_mats := {}
static var _hair_hide_mat: StandardMaterial3D

static func _add_hijab(n: Node3D, col_idx: int) -> void:
	var sk := skeleton(n)
	if sk == null:
		return
	# Hide the hair surface: the rigs keep hair on the only alpha-blended
	# ("opacity") material. Under a scarf nothing of it should show, so
	# override that surface with a fully transparent material.
	if _hair_hide_mat == null:
		_hair_hide_mat = StandardMaterial3D.new()
		_hair_hide_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_hair_hide_mat.albedo_color = Color(0.0, 0.0, 0.0, 0.0)
		_hair_hide_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_hair_hide_mat.no_depth_test = true
	var stack: Array[Node] = [n]
	while not stack.is_empty():
		var c: Node = stack.pop_back()
		stack.append_array(c.get_children())
		var hmi := c as MeshInstance3D
		if hmi == null or hmi.mesh == null:
			continue
		for si in hmi.mesh.get_surface_count():
			var sm := hmi.mesh.surface_get_material(si)
			if sm and (sm.resource_name.findn("opacity") >= 0 or sm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED):
				hmi.set_surface_override_material(si, _hair_hide_mat)
	var hb := -1
	for cand in ["Head", "head"]:
		hb = sk.find_bone(cand)
		if hb >= 0:
			break
	if hb < 0:
		if OS.has_environment("HIJAB_DEBUG"):
			print("HIJAB no Head bone: ", n.get_meta("model", "?"))
		return
	if OS.has_environment("HIJAB_DEBUG"):
		var gp := sk.get_bone_global_pose(hb)
		print("HIJAB attached: ", n.get_meta("model", "?"), " col ", col_idx, " scale ", gp.basis.get_scale(), " origin ", gp.origin)
	var ba := BoneAttachment3D.new()
	ba.bone_idx = hb
	sk.add_child(ba)
	var mi := MeshInstance3D.new()
	# The rigs are authored in centimetres with rotated bone axes (head bone
	# ~60 units up, rest pose not model-up). Conjugate the bone pose away:
	# the shell keeps the MODEL's axes and metre scale, centred on the bone.
	var acc := Transform3D.IDENTITY
	var p: Node3D = sk
	while p and p != n:
		acc = p.transform * acc
		p = p.get_parent()
	var m := (acc * sk.get_bone_global_pose(hb)).affine_inverse()
	m.origin = Vector3.ZERO
	mi.transform = m
	var ck := col_idx % HIJAB_COLS.size()
	mi.mesh = _hijab_mesh(ck)
	if _hijab_mat == null:
		_hijab_mat = StandardMaterial3D.new()
		_hijab_mat.vertex_color_use_as_albedo = true
		_hijab_mat.roughness = 0.92
		_hijab_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = _hijab_mat
	# The drape must throw a contact shadow on the chest and shoulders,
	# otherwise it reads as floating.
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	ba.add_child(mi)

## v29: these rigs ship without finger bones (the fingers are skinned to
## the hand). Give every hand two knuckle bones and move the finger vertices
## onto them so the hand can close around the wheel / relax while walking.
static var _mitten_cache := {}
const MIT_K1 := 0.46     # knuckles, fraction of hand length
const MIT_K2 := 0.72     # middle joints
static func _mitten(n: Node3D, sk: Skeleton3D, model: String) -> void:
	for side in ["Left", "Right"]:
		var h := sk.find_bone(side + "Hand")
		var f1 := sk.get_bone_count()
		sk.add_bone(side + "Fing1")
		sk.set_bone_parent(f1, h)
		var f2 := sk.get_bone_count()
		sk.add_bone(side + "Fing2")
		sk.set_bone_parent(f2, f1)
	var mis := n.find_children("*", "MeshInstance3D", true, false)
	for mi in mis:
		var m: MeshInstance3D = mi
		if m.mesh == null or m.skin == null:
			continue
		var key := "%s/%s" % [model, m.name]
		if not _mitten_cache.has(key):
			_mitten_cache[key] = _mitten_mesh(m.mesh as ArrayMesh, m.skin, sk)
		var c: Array = _mitten_cache[key]
		if c.is_empty():
			continue
		m.mesh = c[0]
		m.skin = c[1]
	for side in ["Left", "Right"]:
		var L: float = n.get_meta("hl_" + side, 0.0)
		if L <= 0.0:
			for k in _mitten_cache.keys():
				if k.begins_with(model + "/") and _mitten_cache[k].size() > 2:
					L = _mitten_cache[k][2].get(side, 0.0)
					if L > 0.0: break
		if L <= 0.0: L = 18.0
		var f1 := sk.find_bone(side + "Fing1")
		var f2 := sk.find_bone(side + "Fing2")
		sk.set_bone_rest(f1, Transform3D(Basis(), Vector3(0, L * MIT_K1, 0)))
		sk.set_bone_rest(f2, Transform3D(Basis(), Vector3(0, L * (MIT_K2 - MIT_K1), 0)))
		sk.reset_bone_pose(f1)
		sk.reset_bone_pose(f2)
		# which way is "toward the palm" for this hand: palms face down in
		# the rest pose, so pick the bend that moves the finger tips down
		var hb := sk.get_bone_global_rest(sk.find_bone(side + "Hand")).basis.orthonormalized()
		var tip := hb * (Basis(Vector3.RIGHT, 0.6) * Vector3.UP) - hb * Vector3.UP
		sk.set_meta("mit_" + side, -1.0 if tip.y < 0.0 else 1.0)
		print("MITSIGN ", model, " ", side, " ", sk.get_meta("mit_" + side)) if OS.get_cmdline_user_args().has("--dbg") else null

static func _mitten_mesh(mesh: ArrayMesh, skin: Skin, sk: Skeleton3D) -> Array:
	if mesh == null:
		return []
	var sk2: Skin = skin.duplicate()
	var hb := {}
	var lens := {}
	for side in ["Left", "Right"]:
		for b in sk2.get_bind_count():
			var nm := sk2.get_bind_name(b)
			var bi := sk2.get_bind_bone(b)
			if nm == side + "Hand" or (nm == "" and bi >= 0 and sk.get_bone_name(bi) == side + "Hand"):
				hb[side] = b
	if hb.is_empty():
		return []
	# hand length from the vertices that follow the hand
	var surfs := []
	for s in mesh.get_surface_count():
		surfs.append(mesh.surface_get_arrays(s))
	for side in hb.keys():
		var bind: Transform3D = sk2.get_bind_pose(hb[side])
		var mx := 0.0
		for a in surfs:
			var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var Bn = a[Mesh.ARRAY_BONES]
			var W = a[Mesh.ARRAY_WEIGHTS]
			if Bn == null or W == null or V.size() == 0: continue
			var per: int = Bn.size() / V.size()
			for i in V.size():
				for j in per:
					if Bn[i * per + j] == hb[side] and W[i * per + j] > 0.6:
						mx = maxf(mx, (bind * V[i]).y)
		lens[side] = mx
	var newb := {}
	for side in hb.keys():
		var bind: Transform3D = sk2.get_bind_pose(hb[side])
		var L: float = lens[side]
		var b1 := sk2.get_bind_count()
		sk2.add_named_bind(side + "Fing1", Transform3D(Basis(), Vector3(0, -L * MIT_K1, 0)) * bind)
		var b2 := sk2.get_bind_count()
		sk2.add_named_bind(side + "Fing2", Transform3D(Basis(), Vector3(0, -L * MIT_K2, 0)) * bind)
		newb[side] = [b1, b2]
	var out := ArrayMesh.new()
	for s in surfs.size():
		var a: Array = surfs[s]
		var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var Bn = a[Mesh.ARRAY_BONES]
		var W = a[Mesh.ARRAY_WEIGHTS]
		var fl := 0
		if Bn != null and W != null and V.size() > 0:
			var per: int = Bn.size() / V.size()
			if per == 8: fl = Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
			var Bi := PackedInt32Array(Bn)
			var Wf := PackedFloat32Array(W)
			for side in hb.keys():
				var bind: Transform3D = sk2.get_bind_pose(hb[side])
				var L: float = lens[side]
				if L <= 0.0: continue
				for i in V.size():
					var o := i * per
					var hw := 0.0
					for j in per:
						if Bi[o + j] == hb[side]: hw += Wf[o + j]
					if hw < 0.6: continue
					var y := (bind * V[i]).y
					var t1 := smoothstep(L * (MIT_K1 - 0.06), L * (MIT_K1 + 0.04), y)
					if t1 <= 0.0: continue
					var t2 := smoothstep(L * (MIT_K2 - 0.05), L * (MIT_K2 + 0.04), y)
					for j in per:
						Bi[o + j] = 0
						Wf[o + j] = 0.0
					Bi[o] = hb[side]; Wf[o] = 1.0 - t1
					Bi[o + 1] = newb[side][0]; Wf[o + 1] = t1 * (1.0 - t2)
					Bi[o + 2] = newb[side][1]; Wf[o + 2] = t1 * t2
			a[Mesh.ARRAY_BONES] = Bi
			a[Mesh.ARRAY_WEIGHTS] = Wf
		var bs := mesh.surface_get_blend_shape_arrays(s)
		out.add_surface_from_arrays(mesh.surface_get_primitive_type(s), a, bs, {}, fl)
		out.surface_set_material(s, mesh.surface_get_material(s))
		out.surface_set_name(s, mesh.surface_get_name(s))
	for k in mesh.get_blend_shape_count():
		pass
	return [out, sk2, lens]

## v40: first-person driving — hide the face and hair surfaces (they would sit
## on the camera) while the arms and hands stay in shot.
static var _invisible: StandardMaterial3D
static func hide_head(n: Node3D, hide: bool) -> void:
	if _invisible == null:
		_invisible = StandardMaterial3D.new()
		_invisible.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_invisible.albedo_color = Color(0, 0, 0, 0)
		_invisible.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		if m.mesh == null: continue
		for s in m.mesh.get_surface_count():
			var src := m.mesh.surface_get_material(s)
			var nm := String(src.resource_name) if src else ""
			if not (nm.ends_with("_head") or nm.ends_with("_opacity")): continue
			if hide:
				if not m.has_meta("keep_%d" % s):
					m.set_meta("keep_%d" % s, m.get_surface_override_material(s))
				m.set_surface_override_material(s, _invisible)
			elif m.has_meta("keep_%d" % s):
				m.set_surface_override_material(s, m.get_meta("keep_%d" % s))
				m.remove_meta("keep_%d" % s)

static func anim_player(n: Node) -> AnimationPlayer:
	var l := n.find_children("*", "AnimationPlayer", true, false)
	return l[0] if l.size() > 0 else null

static func skeleton(n: Node) -> Skeleton3D:
	var l := n.find_children("*", "Skeleton3D", true, false)
	return l[0] if l.size() > 0 else null

## Standing pose: the captured idle (breathing, weight shifts).
static func play_idle(n: Node3D) -> void:
	var ap := anim_player(n)
	if ap == null:
		return
	if ap.has_animation("idle"):
		if ap.current_animation != "idle" or not ap.is_playing():
			ap.play("idle", 0.25)
			ap.speed_scale = 1.0
			ap.seek(fmod(float(n.get_instance_id() % 997) * 0.37, ap.get_animation("idle").length), true)
		return
	if not ap.has_animation("walk"):
		return
	var model: String = n.get_meta("model", "m01")
	if not _idle_t.has(model):
		_idle_t[model] = _find_idle_time(n, ap)
	if ap.current_animation != "walk":
		ap.play("walk")
	ap.seek(_idle_t[model], true)
	ap.pause()

static func _find_idle_time(n: Node3D, ap: AnimationPlayer) -> float:
	var sk := skeleton(n)
	if sk == null:
		return 0.0
	var lf := sk.find_bone("LeftFoot")
	var rf := sk.find_bone("RightFoot")
	if lf < 0 or rf < 0:
		return 0.0
	ap.play("walk")
	var L := ap.get_animation("walk").length
	var best := 0.0
	var best_d := INF
	for k in 40:
		var t := L * k / 40.0
		ap.seek(t, true)
		var d := absf(sk.get_bone_global_pose(lf).origin.z - sk.get_bone_global_pose(rf).origin.z)
		if d < best_d:
			best_d = d
			best = t
	return best

static func play_walk(n: Node3D, speed: float) -> void:
	var ap := anim_player(n)
	if ap == null:
		return
	var run := speed > 2.6
	var a := "run" if run else "walk"
	if ap.current_animation != a or not ap.is_playing():
		ap.play(a, 0.2)
	ap.speed_scale = speed / (RUN_REF if run else WALK_REF)

## ------------------------------------------------------------ seated pose
## Turns `b` so that its child bone points along `want_world`.
static func aim_bone(sk: Skeleton3D, b: int, child: int, want_world: Vector3) -> void:
	if b < 0 or child < 0:
		return
	var want := (sk.global_transform.basis.inverse() * want_world).normalized()
	var gp := sk.get_bone_global_pose(b)
	var cp := sk.get_bone_global_pose(child)
	var cur := (cp.origin - gp.origin).normalized()
	if cur.length() < 0.5 or want.length() < 0.5 or cur.dot(want) > 0.99999:
		return
	var q := Quaternion(cur, want)
	var ng := Basis(q) * gp.basis
	var par := sk.get_bone_parent(b)
	var pb := sk.get_bone_global_pose(par).basis if par >= 0 else Basis()
	sk.set_bone_pose_rotation(b, (pb.inverse() * ng).get_rotation_quaternion())
	sk.force_update_all_bone_transforms()   # next aim must see this one

static func bone_world(sk: Skeleton3D, b: int) -> Vector3:
	return sk.global_transform * sk.get_bone_global_pose(b).origin

## Sitting in a car seat: thighs forward, shins down to the pedals.
## `fwd`/`up`/`right` are the car axes in world space.
static func pose_seated(n: Node3D, fwd: Vector3, up: Vector3, right: Vector3) -> void:
	var sk := skeleton(n)
	if sk == null:
		return
	sk.reset_bone_poses()
	sk.force_update_all_bone_transforms()
	var B := func(nm: String) -> int: return sk.find_bone(nm)
	# upright torso, slightly reclined into the seat back. The spine bones of
	# these rigs are not named in hierarchy order, so walk the real chain
	# from the neck down to the hips.
	var chain := []
	var cur: int = B.call("neck")
	while cur >= 0:
		chain.push_front(cur)
		if cur == B.call("Hips"): break
		cur = sk.get_bone_parent(cur)
	# v40: the pelvis keeps its rest orientation (its child joint sits almost
	# on top of it, aiming it would spin the hips); spine bones line up the back
	for k in range(1, chain.size() - 1):
		aim_bone(sk, chain[k], chain[k + 1], up - fwd * 0.06)
	# head level, eyes on the road (not tipped back against the rest)
	aim_bone(sk, B.call("neck"), B.call("Head"), up + fwd * 0.12)
	aim_bone(sk, B.call("Head"), B.call("head_end"), up + fwd * 0.04)
	for side in ["Left", "Right"]:
		var s := -1.0 if side == "Left" else 1.0   # left = -right
		aim_bone(sk, B.call(side + "UpLeg"), B.call(side + "Leg"), fwd + up * 0.1 + right * s * 0.1)
		aim_bone(sk, B.call(side + "Leg"), B.call(side + "Foot"), -up + fwd * 0.3)
		aim_bone(sk, B.call(side + "Foot"), B.call(side + "ToeBase"), fwd - up * 0.35)
		aim_bone(sk, B.call(side + "Arm"), B.call(side + "ForeArm"), -up + right * s * 0.35 + fwd * 0.5)
		aim_bone(sk, B.call(side + "ForeArm"), B.call(side + "Hand"), fwd + up * 0.2 - right * s * 0.2)

## v58: staged car exit/entry pose. One solver, driven every frame with a
## parameter dict `p` (all floats 0..1 unless noted) so main can tween each
## phase separately and the body never slides in a frozen pose:
##   hips     Vector3 world target for the pelvis (root follows it)
##   lean     spine lean rad: negative = reclined in the seat, + = forward
##   crouch   0 = legs extended standing, 1 = deep half-stand crouch
##   twist    torso yaw toward the door (rad)
##   foot_out door-side foot: 0 on the pedal, 1 planted outside on the ground
##   foot_in  inner foot: 0 on the pedal, 1 planted outside
##   handle   door-side arm: 0 relaxed at the wheel/lap, 1 on the door handle
##   door_side "Left"/"Right"  out = unit vector from the car toward the door
##   pedal_o/pedal_i  world foot positions while seated (pedals)
##   plant_o/plant_i  world foot targets on the ground outside
##   handle_p  world position of the interior door handle (rides the door)
##   grip     finger curl once the hand is on the handle
static func pose_getout(n: Node3D, fwd: Vector3, up: Vector3, right: Vector3, p: Dictionary) -> void:
	var sk := skeleton(n)
	if sk == null:
		return
	var ds: String = p.get("door_side", "Left")
	var ins := "Right" if ds == "Left" else "Left"
	var out: Vector3 = p.get("out", right * (-1.0 if ds == "Left" else 1.0))
	sk.reset_bone_poses()
	sk.force_update_all_bone_transforms()
	var B := func(nm: String) -> int: return sk.find_bone(nm)
	# root follows the hips target: measure the rest hip offset, shift the
	# model so the pelvis lands exactly on p.hips, then solve on top
	if p.has("hips"):
		var hb: int = B.call("Hips")
		if hb >= 0:
			var off := bone_world(sk, hb) - n.global_position
			n.global_position = (p["hips"] as Vector3) - off
	# spine: walk the real chain, lean blended per bone (lower back least)
	var lean: float = p.get("lean", 0.0)
	var twist: float = p.get("twist", 0.0)
	var chain := []
	var cur: int = B.call("neck")
	while cur >= 0:
		chain.push_front(cur)
		if cur == B.call("Hips"): break
		cur = sk.get_bone_parent(cur)
	for k in range(1, chain.size() - 1):
		var t := float(k) / maxf(chain.size() - 2, 1)
		var l2 := lean * (0.7 + 0.5 * t)
		var dir := (up * cos(l2) + fwd * sin(l2)).normalized()
		if twist != 0.0:
			dir = dir.rotated(up, twist * t)
		aim_bone(sk, chain[k], chain[k + 1], dir)
	var hd_dir := (up * cos(lean * 0.4) + fwd * sin(lean * 0.4)).normalized()
	if twist != 0.0:
		hd_dir = hd_dir.rotated(up, twist * 0.6)
	aim_bone(sk, B.call("neck"), B.call("Head"), hd_dir + out * p.get("handle", 0.0) * 0.25)
	aim_bone(sk, B.call("Head"), B.call("head_end"), up + fwd * 0.06)
	# legs: pedal <-> ground blend, crouch shortens the reach
	var crouch: float = p.get("crouch", 0.0)
	var fo: float = p.get("foot_out", 0.0)
	var fi: float = p.get("foot_in", 0.0)
	var hips_p: Vector3 = p.get("hips", n.global_position)
	var t_o: Vector3 = (p.get("pedal_o", hips_p) as Vector3).lerp(p.get("plant_o", hips_p) as Vector3, fo)
	var t_i: Vector3 = (p.get("pedal_i", hips_p) as Vector3).lerp(p.get("plant_i", hips_p) as Vector3, fi)
	# in a crouch the knees give: pull the targets a little toward the hips
	t_o = t_o.lerp(hips_p, crouch * 0.18 * fo)
	t_i = t_i.lerp(hips_p, crouch * 0.18 * fi)
	var toe_o := (fwd - up * 0.35).lerp(fwd, fo).normalized()
	var toe_i := (fwd - up * 0.35).lerp(fwd, fi).normalized()
	reach_leg(sk, ds, t_o, fwd * 0.8 + out * 0.6 + up * 0.2, toe_o)
	reach_leg(sk, ins, t_i, fwd * 0.9 - out * 0.2 + up * 0.2, toe_i)
	# door-side arm: lap/wheel <-> interior handle (handle rides the open door)
	var hnd: float = p.get("handle", 0.0)
	var sup: float = p.get("support", 0.0)
	var lap := hips_p + fwd * 0.22 + up * -0.05 + out * 0.12
	if hnd > 0.001 and p.has("handle_p"):
		reach(sk, ds, lap.lerp(p["handle_p"] as Vector3, hnd), -up * 0.4 + out * 0.7)
	elif sup > 0.001 and p.has("support_p"):
		# pushing off the door sill / seat edge while rising
		reach(sk, ds, lap.lerp(p["support_p"] as Vector3, sup), -up * 0.6 + fwd * 0.2 + out * 0.3)
	else:
		aim_bone(sk, B.call(ds + "Arm"), B.call(ds + "ForeArm"), -up + out * 0.3 + fwd * 0.35)
		aim_bone(sk, B.call(ds + "ForeArm"), B.call(ds + "Hand"), fwd * 0.6 - up * 0.5)
	# inner arm relaxed on the lap/wheel side
	aim_bone(sk, B.call(ins + "Arm"), B.call(ins + "ForeArm"), -up - out * 0.25 + fwd * 0.45)
	aim_bone(sk, B.call(ins + "ForeArm"), B.call(ins + "Hand"), fwd * 0.7 - up * 0.35)
	if p.get("grip", 0.0) > 0.001:
		set_grip(n, p["grip"], p["grip"] * 0.8)

## v41: astride a motorcycle. Spine leans forward by `lean` (rad) from the
## hips (scooter upright, naked bike a little, sport bike tucked), neck and
## head lift so the eyes stay on the road. Legs / arms are placed after with
## reach_leg() / reach() onto the pegs and grips.
static func pose_rider(n: Node3D, fwd: Vector3, up: Vector3, right: Vector3, lean: float) -> void:
	var sk := skeleton(n)
	if sk == null:
		return
	sk.reset_bone_poses()
	sk.force_update_all_bone_transforms()
	var B := func(nm: String) -> int: return sk.find_bone(nm)
	var chain := []
	var cur: int = B.call("neck")
	while cur >= 0:
		chain.push_front(cur)
		if cur == B.call("Hips"): break
		cur = sk.get_bone_parent(cur)
	var back := (up * cos(lean) + fwd * sin(lean)).normalized()
	for k in range(1, chain.size() - 1):
		# lower back bends less than the upper back (natural curve)
		var t := float(k) / maxf(chain.size() - 2, 1)
		var l2 := lean * (0.75 + 0.4 * t)
		aim_bone(sk, chain[k], chain[k + 1], (up * cos(l2) + fwd * sin(l2)).normalized())
	aim_bone(sk, B.call("neck"), B.call("Head"), (up * cos(lean * 0.45) + fwd * sin(lean * 0.45)).normalized())
	aim_bone(sk, B.call("Head"), B.call("head_end"), up + fwd * 0.1)
	for side in ["Left", "Right"]:
		var s := -1.0 if side == "Left" else 1.0
		aim_bone(sk, B.call(side + "Arm"), B.call(side + "ForeArm"), fwd - up * 0.5 + right * s * 0.25)
	n.set_meta("back_dir", back)

## Two-bone leg IK: hip -> knee -> ankle onto `target` (world), knee toward `bend`.
static func reach_leg(sk: Skeleton3D, side: String, target: Vector3, bend: Vector3, toe_dir: Vector3) -> void:
	var a := sk.find_bone(side + "UpLeg")
	var f := sk.find_bone(side + "Leg")
	var h := sk.find_bone(side + "Foot")
	if a < 0 or f < 0 or h < 0:
		return
	var S := bone_world(sk, a)
	var la := S.distance_to(bone_world(sk, f))
	var lb := bone_world(sk, f).distance_to(bone_world(sk, h))
	var to := target - S
	var d := clampf(to.length(), 0.05, (la + lb) * 0.995)
	var dir := to.normalized()
	var ca := clampf((la * la + d * d - lb * lb) / (2.0 * la * d), -1.0, 1.0)
	var perp := (bend - dir * bend.dot(dir)).normalized()
	var E := S + dir * la * ca + perp * la * sqrt(1.0 - ca * ca)
	aim_bone(sk, a, f, E - S)
	aim_bone(sk, f, h, (S + dir * d) - E)
	aim_bone(sk, h, sk.find_bone(side + "ToeBase"), toe_dir)

## Two-bone arm IK: shoulder -> elbow -> hand reaching `target` (world).
static func reach(sk: Skeleton3D, side: String, target: Vector3, bend: Vector3) -> void:
	var a := sk.find_bone(side + "Arm")
	var f := sk.find_bone(side + "ForeArm")
	var h := sk.find_bone(side + "Hand")
	if a < 0 or f < 0 or h < 0:
		return
	var S := bone_world(sk, a)
	var la := S.distance_to(bone_world(sk, f))
	var lb := bone_world(sk, f).distance_to(bone_world(sk, h))
	var to := target - S
	var d := clampf(to.length(), 0.05, (la + lb) * 0.999)
	var dir := to.normalized()
	var ca := clampf((la * la + d * d - lb * lb) / (2.0 * la * d), -1.0, 1.0)
	var perp := (bend - dir * bend.dot(dir)).normalized()
	var E := S + dir * la * ca + perp * la * sqrt(1.0 - ca * ca)
	aim_bone(sk, a, f, E - S)
	aim_bone(sk, f, h, (S + dir * d) - E)

## Centre of the closed fist (where a held rim sits), world space.
static func palm_point(sk: Skeleton3D, side: String) -> Vector3:
	var h := sk.find_bone(side + "Hand")
	var m := sk.find_bone(side + "HandMiddle1")
	var mit := m < 0
	if mit: m = sk.find_bone(side + "Fing1")
	if h < 0 or m < 0:
		return bone_world(sk, h)
	var H := bone_world(sk, h)
	var M := bone_world(sk, m)
	# palm side = where the curled finger tips actually went (no rig axis
	# assumptions, works for mirrored left/right hands)
	var tipb := sk.find_bone(side + ("Fing2" if mit else "HandMiddle3"))
	var T := bone_world(sk, tipb) if tipb >= 0 else M
	var dir := (M - H).normalized()
	var n := (T - M) - dir * (T - M).dot(dir)
	n = n.normalized() if n.length() > 1e-4 else Vector3.ZERO
	if not mit:
		# v40: real five-finger hands — the fist closes later in the frame
		# (HandPose modifier), so use the measured palm normal, not the
		# current (still open) finger tips.
		var hb := (sk.global_transform.basis * sk.get_bone_global_pose(h).basis).orthonormalized()
		n = (hb * HandPose.palm_normal_local(sk, side)).normalized()
	var L := H.distance_to(M)
	return H + (M - H) * (1.0 if mit else 0.85) + n * L * 0.32

static func set_grip(n: Node3D, fingers: float, thumb: float, fist := 0.0) -> void:
	var hp = n.get_meta("hands", null)
	if hp:
		hp.curl = fingers
		hp.thumb_curl = thumb
		hp.fist = fist

## Turns the hand so the fingers run along `fdir` and the palm faces `palm_to`.
static func orient_hand(sk: Skeleton3D, side: String, fdir: Vector3, palm_to: Vector3) -> void:
	var h := sk.find_bone(side + "Hand")
	var m := sk.find_bone(side + "HandMiddle1")
	var mit := m < 0
	if mit: m = sk.find_bone(side + "Fing1")
	if h < 0 or m < 0:
		return
	aim_bone(sk, h, m, fdir)
	var hg := sk.get_bone_global_pose(h)
	var rest_n := HandPose.palm_normal_local(sk, side)
	if mit: rest_n = Vector3(0, 0, float(sk.get_meta("mit_" + side, HandPose.MIT_SIGN)))
	var skb := sk.global_transform.basis.orthonormalized()
	var d := (skb.inverse() * fdir).normalized()
	var n := (hg.basis.orthonormalized() * rest_n)
	var want := (skb.inverse() * palm_to)
	n = (n - d * n.dot(d)).normalized()
	want = (want - d * want.dot(d)).normalized()
	if n.length() < 0.5 or want.length() < 0.5:
		return
	var ang := n.signed_angle_to(want, d)
	var ng := Basis(d, ang) * hg.basis
	var par := sk.get_bone_parent(h)
	var pb := sk.get_bone_global_pose(par).basis if par >= 0 else Basis()
	sk.set_bone_pose_rotation(h, (pb.inverse() * ng).get_rotation_quaternion())
	sk.force_update_all_bone_transforms()

## ----------------------------------------------------- pedestrian manager
var city: Node
var main: Node
var peds: Array = []        # Dictionary per pedestrian
var exclude_id := ""
var _tick := 0.0
var _rng := RandomNumberGenerator.new()

func build(c: Node, m: Node, count: int, player_char: String) -> void:
	city = c
	main = m
	exclude_id = player_char
	_rng.seed = 27
	var ids := ped_ids()
	for v in LOOK_COUNT:
		ids.erase("%s:%d" % [base_id(player_char), v])
	for i in range(ids.size() - 1, 0, -1):
		var j := _rng.randi() % (i + 1)
		var t0 = ids[i]; ids[i] = ids[j]; ids[j] = t0
	var blocks := _walk_blocks()
	for k in count:
		var bk: Vector2i = blocks[(k * 7 + 3) % blocks.size()]
		var id: String = ids[k % ids.size()]
		var n := make(id)
		n.name = "Ped%d" % k
		add_child(n)
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var g: GeometryInstance3D = mi
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			g.visibility_range_end = 55.0
		var p := {"node": n, "id": id, "block": bk, "corner": _rng.randi() % 4,
			"dir": 1 if _rng.randf() < 0.5 else -1, "inset": INSET + _rng.randf_range(-0.35, 0.35),
			"speed": WALK_SPEED * _rng.randf_range(0.85, 1.12), "state": "walk", "t": 0.0,
			"from": Vector3.ZERO, "to": Vector3.ZERO, "axis": "", "line": Vector2i.ZERO, "down": 0.0}
		var cs := _corners(bk, p.inset)
		var a: Vector3 = cs[p.corner]
		var b: Vector3 = cs[(p.corner + p.dir + 4) % 4]
		n.global_position = a.lerp(b, _rng.randf_range(0.1, 0.9))
		p.corner = (p.corner + p.dir + 4) % 4
		peds.append(p)

func is_walk_block(b: Vector2i) -> bool:
	if b.x < 0 or b.y < 0 or b.x >= city.NB or b.y >= city.NB:
		return false
	if b.y == city.CANAL_ROW:
		return false
	return not (b == city.GAS_BLOCK or b == city.LOT_BLOCK or b == city.FLYOVER_BLOCK)

func _walk_blocks() -> Array:
	var out := []
	for bz in city.NB:
		for bx in city.NB:
			if is_walk_block(Vector2i(bx, bz)):
				out.append(Vector2i(bx, bz))
	return out

## NW, NE, SE, SW sidewalk corners of a block (on the zebra lines).
func _corners(b: Vector2i, inset: float) -> Array:
	var r: Rect2 = city.block_rect(b.x, b.y).grow(-inset)
	var y: float = city.CURB_H
	return [Vector3(r.position.x, y, r.position.y), Vector3(r.end.x, y, r.position.y),
		Vector3(r.end.x, y, r.end.y), Vector3(r.position.x, y, r.end.y)]

## Seconds of red left for cars travelling along `axis` at intersection (i, j).
func red_left(i: int, j: int, axis: String) -> float:
	var t := fposmod(float(city._signal_time) + (city.SIGNAL_OFFSET if (i + j) % 2 == 1 else 0.0), city.LIGHT_CYCLE)
	if axis == "x":
		return 30.0 - t if t >= 15.0 else 0.0
	return 15.0 - t if t < 15.0 else 0.0

func _physics_process(dt: float) -> void:
	if city == null:
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	var cp := cam.global_position if cam else Vector3.ZERO
	for p in peds:
		_step(p, dt, cp)
	_tick += dt
	if _tick >= 0.1:
		_tick = 0.0
		_cars_vs_people()

func _step(p: Dictionary, dt: float, cam_pos: Vector3) -> void:
	var n: Node3D = p.node
	var near := n.global_position.distance_to(cam_pos) < 90.0
	var ap := anim_player(n)
	if ap:
		ap.active = near
	if p.state == "down":
		p.down -= dt
		if p.down <= 0.0:
			p.state = "walk"
			var tw := n.create_tween()
			tw.tween_property(n, "rotation:x", 0.0, 0.8)
		return
	if p.state == "wait":
		var need: float = p.from.distance_to(p.to) / CROSS_SPEED + 1.5
		var rl := red_left(p.line.x, p.line.y, p.axis)
		if rl > need or (rl > 0.0 and p.t > 40.0):
			p.state = "cross"
		else:
			p.t += dt
			if near: play_idle(n)
			_face(n, p.to - p.from, dt)
			return
	var spd: float = CROSS_SPEED if p.state == "cross" else p.speed
	var target: Vector3 = p.to if p.state == "cross" else _corners(p.block, p.inset)[p.corner]
	var pos := n.global_position
	var to := target - pos
	to.y = 0.0
	if to.length() < 0.15:
		_arrive(p)
		return
	var step := to.normalized() * minf(spd * dt, to.length())
	var np := pos + step
	np.y = 0.0 if p.state == "cross" and _on_road(np) else city.CURB_H
	n.global_position = np
	_face(n, step, dt)
	if near: play_walk(n, spd)

func _on_road(q: Vector3) -> bool:
	var bx := clampi(int(floor((q.x - city.lines[0]) / city.PITCH)), 0, city.NB - 1)
	var bz := clampi(int(floor((q.z - city.lines[0]) / city.PITCH)), 0, city.NB - 1)
	return not city.block_rect(bx, bz).has_point(Vector2(q.x, q.z))

func _face(n: Node3D, d: Vector3, dt: float) -> void:
	if d.length() < 0.001:
		return
	var yaw := atan2(d.x, d.z)
	n.rotation.y = lerp_angle(n.rotation.y, yaw, 1.0 - exp(-8.0 * dt))

func _arrive(p: Dictionary) -> void:
	if p.state == "cross":
		p.block = p.next_block
		p.corner = p.next_corner
		p.state = "walk"
		return
	# at a corner: walk on, or cross to the neighbouring block on the zebra
	var b: Vector2i = p.block
	var c: int = p.corner
	if _rng.randf() < 0.45:
		var opts := []
		# corner -> [outward x step, outward z step]
		var ox: int = [-1, 1, 1, -1][c]
		var oz: int = [-1, -1, 1, 1][c]
		if is_walk_block(b + Vector2i(ox, 0)): opts.append("x")
		if is_walk_block(b + Vector2i(0, oz)): opts.append("z")
		if opts.size() > 0:
			var walk_axis: String = opts[_rng.randi() % opts.size()]
			var nb: Vector2i = b + (Vector2i(ox, 0) if walk_axis == "x" else Vector2i(0, oz))
			# mirrored corner on the other block
			var nc: int = [[1, 0, 3, 2], [3, 2, 1, 0]][0 if walk_axis == "x" else 1][c]
			var here: Vector3 = _corners(b, p.inset)[c]
			var there: Vector3 = _corners(nb, p.inset)[nc]
			# curb points (just on the sidewalk edge)
			var out := (there - here)
			out.y = 0
			out = out.normalized()
			var edge: float = p.inset - 0.35
			p.from = here + out * edge
			p.to = there - out * edge
			p.next_block = nb
			p.next_corner = nc
			# the road crossed is the line between the blocks; cars on it move
			# perpendicular to the pedestrian.
			p.axis = "z" if walk_axis == "x" else "x"
			var li := (b.x + (1 if ox > 0 else 0)) if walk_axis == "x" else (b.y + (1 if oz > 0 else 0))
			var lj := (b.y + (1 if oz > 0 else 0)) if walk_axis == "x" else (b.x + (1 if ox > 0 else 0))
			p.line = Vector2i(li, lj) if walk_axis == "x" else Vector2i(lj, li)
			p.state = "wait"
			p.t = 0.0
			(p.node as Node3D).global_position = p.from
			return
	p.corner = (c + p.dir + 4) % 4

## Knock-downs + make the traffic yield to anyone standing in front of it.
func _cars_vs_people() -> void:
	var cars: Array = []
	if main.get("traffic"):
		cars.append_array(main.traffic)
	if main.get("player") and is_instance_valid(main.player):
		cars.append(main.player)
	var bodies := []   # [pos, node or null, dict or null]
	for p in peds:
		bodies.append([(p.node as Node3D).global_position, p])
	var w = main.get("walker")
	if w and is_instance_valid(w) and w.visible:
		bodies.append([w.global_position, w])
	for c in cars:
		if not is_instance_valid(c) or not c.visible:
			continue
		var inv: Transform3D = c.global_transform.affine_inverse()
		var bb: AABB = c.body_aabb
		var block := 99.0
		var spd: float = c.linear_velocity.length()
		for e in bodies:
			var l: Vector3 = inv * e[0]
			if absf(l.y) > 3.0:
				continue
			# ahead of the bumper in our lane
			if l.z > bb.end.z - 0.2 and l.z < bb.end.z + 11.0 and absf(l.x) < 1.7:
				block = minf(block, l.z - bb.end.z)
			# contact
			if spd > 1.8 and l.x > bb.position.x - 0.3 and l.x < bb.end.x + 0.3 and l.z > bb.position.z - 0.3 and l.z < bb.end.z + 0.4:
				_knock(e[1], c.linear_velocity)
		if not c.is_player:
			if block < 99.0:
				c.set_meta("ped_block", block)
			elif c.has_meta("ped_block"):
				c.remove_meta("ped_block")

func _knock(who, vel: Vector3) -> void:
	if who is Dictionary:
		var p: Dictionary = who
		if p.state == "down":
			return
		p.state = "down"
		p.down = 5.0
		var n: Node3D = p.node
		var ap := anim_player(n)
		if ap: ap.pause()
		n.rotation.y = atan2(-vel.x, -vel.z)
		var tw := n.create_tween().set_parallel()
		tw.tween_property(n, "rotation:x", -PI * 0.5, 0.45).set_ease(Tween.EASE_IN)
		tw.tween_property(n, "global_position", n.global_position + vel.normalized() * minf(vel.length() * 0.25, 4.0), 0.5)
	elif who.has_method("knock"):
		who.knock(vel)
