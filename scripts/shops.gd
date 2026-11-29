extends RefCounted
## Ground-floor shops of the open city.
##
## Every building frontage is split into shop units. Units get one of the
## 236 real sign artworks (scripts/shop_catalog.gd) with an interior that
## matches the trade: pharmacies, ahwas, koshary/foul counters, bakeries,
## markets spilling crates onto the pavement, fashion with mannequins, tech
## with lit screens, barbers, gyms... Each shop mixes its own wall, floor,
## frame, front type, awning and props so no two look alike, and the same
## trade is never put next to itself. Units beyond the 236 signs are shown as
## closed shutters, "for rent" or "for sale" with a phone number.
##
## Geometry goes through the city's MultiMesh batches (cheap); only the sign
## boards are individual meshes because each carries its own texture.

const Catalog := preload("res://scripts/shop_catalog.gd")
const WorldData := preload("res://scripts/world_data.gd")
const GF := 4.6          # ground-floor height (matches building shader)
const DEPTH := 4.2       # visible shop depth behind the glass
const VIS := 70.0        # interior detail draw distance
const VIS_OUT := 95.0    # pavement props draw distance
const TARGET_EXTRA := 0.13   # share of empty units (closed / rent / sale)
## trades that make sense in a wide (> 11 m) frontage
const BIG := ["market", "resto", "ahwa", "fashion", "tech", "gym", "bakery", "grill", "fabric", "shoes", "electric", "books", "office", "auto", "sweets"]

var city: Node3D
var M := {}
var rng := RandomNumberGenerator.new()
var sign_mats: Array[StandardMaterial3D] = []
var light_mats: Array[StandardMaterial3D] = []
var glow_mats: Array[Material] = []
var slots: Array = []        # final placed units (also read by tests)
var stats := {}

var _o := Vector3.ZERO
var _r := Vector3.RIGHT
var _f := Vector3.BACK
var _yaw := 0.0
var _ch := 0.15

# ============================================================== entry ====
func build(c: Node3D, specs: Array) -> void:
	city = c
	rng.seed = 7_236_2026
	_make_mats()
	_plan(specs)
	_assign()
	for s in specs:
		_building(s)
	for sl in slots:
		_unit(sl)
	_stats()

func set_night(f: float) -> void:
	for m in sign_mats:
		m.emission_energy_multiplier = 0.06 + 0.42 * f
	for m in light_mats:
		m.emission_energy_multiplier = 1.0 + 2.2 * f
	for m in glow_mats:
		if m is StandardMaterial3D:
			(m as StandardMaterial3D).emission_energy_multiplier = 0.8 + 2.0 * f
		elif m is ShaderMaterial:
			(m as ShaderMaterial).set_shader_parameter("glow", 0.35 + 1.1 * f)

# ============================================================ planning ===
## Splits frontages into units; keeps POI frontages untouched.
func _plan(specs: Array) -> void:
	var pois: Array[Vector3] = []
	for poi in WorldData.POIS:
		if poi.has("face"):
			pois.append(poi.pos)
	var raw: Array = []
	for s in specs:
		s["units"] = []
		var near_poi := false
		for p in pois:
			if Vector2(p.x - s.fpos.x, p.z - s.fpos.z).length() < s.w * 0.5 + 3.0:
				near_poi = true
		s["shops"] = not near_poi
		if near_poi:
			continue
		var w: float = s.w
		# typical downtown frontage: a narrow building entrance at one end
		# and one or two shops filling the rest
		var ew := 2.6 if w >= 9.0 else 0.0
		var rw := w - ew
		var n := clampi(int(ceil(rw / 11.0)), 1, 3)
		var uw := rw / n
		# entrance always on the same side along a row (or between two
		# shops) so two building entrances never end up side by side
		var mid := n >= 2 and rng.randf() < 0.5
		var cur := -w * 0.5
		if ew > 0.0 and not mid:
			s.units.append({"spec": s, "k": -1, "uw": ew, "lx": cur + ew * 0.5, "kind": "lobby"})
			cur += ew
		for k in n:
			var u := {"spec": s, "k": k, "uw": uw, "lx": cur + uw * 0.5, "kind": "shop"}
			s.units.append(u)
			raw.append(u)
			cur += uw
			if mid and k == 0:
				s.units.append({"spec": s, "k": -1, "uw": ew, "lx": cur + ew * 0.5, "kind": "lobby"})
				cur += ew
	# trim to ~236 signs + a realistic share of empty units: the extra
	# frontage becomes residential entrances (عمارة) on the wider buildings
	var n_signs: int = Catalog.SIGNS.size()
	var target := int(round(n_signs / (1.0 - TARGET_EXTRA)))
	var over := raw.size() - target
	var multi: Array = []
	for s in specs:
		if s.shops and s.units.size() >= 3:
			multi.append(s)
	_shuffle(multi)
	# first: two-shop buildings become one big shop
	for s in multi:
		if over <= 0:
			break
		var shops_u: Array = []
		for u in s.units:
			if u.kind == "shop":
				shops_u.append(u)
		var a0: Dictionary = shops_u[0]
		var a1: Dictionary = shops_u[1]
		if float(a0.uw) + float(a1.uw) > 16.0 or shops_u.size() > 2:
			continue
		var w: float = s.w
		var lob_w := w - float(a0.uw) - float(a1.uw)
		for u in s.units:
			if u.kind == "lobby":
				u.lx = -w * 0.5 + lob_w * 0.5
		a0.uw = float(a0.uw) + float(a1.uw)
		a0.lx = -w * 0.5 + lob_w + float(a0.uw) * 0.5
		s.units.erase(a1)
		raw.erase(a1)
		over -= 1
	if over > 0:
		# then whole residential frontages (wide entrance hall, no shop)
		var singles: Array = []
		for s in specs:
			if s.shops and s.w < 17.0:
				singles.append(s)
		_shuffle(singles)
		var i := 0
		var max_res := int(singles.size() * 0.6)
		while over > 0 and i < max_res:
			var s: Dictionary = singles[i]
			for u in s.units:
				if u.kind == "shop":
					raw.erase(u)
					over -= 1
			s.units = [{"spec": s, "k": 0, "uw": s.w, "lx": 0.0, "kind": "lobby"}]
			i += 1
	for u in raw:
		var s: Dictionary = u.spec
		u["pos"] = s.fpos + s.right * float(u.lx)
		slots.append(u)
	# lobbies are built too (closing the ground floor), keep them as slots
	for s in specs:
		for u in s.units:
			if u.kind == "lobby":
				u["pos"] = s.fpos + s.right * float(u.lx)
				slots.append(u)

func _shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t

## Gives every unit a sign (or an empty state) so the same trade never
## sits next to itself and trades are spread across the whole city.
func _assign() -> void:
	var pool := {}
	for e in Catalog.SIGNS:
		var a: String = e[1]
		if not pool.has(a):
			pool[a] = []
		pool[a].append(e)
	for a in pool.keys():
		_shuffle(pool[a])
	var shop_slots: Array = []
	for sl in slots:
		if sl.kind == "shop":
			shop_slots.append(sl)
	var n_signs: int = Catalog.SIGNS.size()
	var extra := maxi(shop_slots.size() - n_signs, 0)
	_shuffle(shop_slots)
	# empty units: spread out, never two side by side
	var empties: Array = []
	for sl in shop_slots:
		if empties.size() >= extra:
			break
		var ok := true
		for e in empties:
			if (e.pos as Vector3).distance_to(sl.pos) < 26.0:
				ok = false
				break
		if ok:
			empties.append(sl)
	for sl in shop_slots:
		if empties.size() >= extra:
			break
		if not sl in empties:
			empties.append(sl)
	var kinds := ["closed", "rent", "closed", "sale", "rent", "closed", "sale", "closed_old"]
	for i in empties.size():
		empties[i].kind = kinds[i % kinds.size()]
	var placed: Array = []
	for sl in shop_slots:
		if sl.kind != "shop":
			continue
		var best := ""
		for radius in [70.0, 45.0, 28.0, 14.0, 0.0]:
			var cands: Array = []
			var total := 0
			for a in pool.keys():
				if pool[a].is_empty():
					continue
				if float(sl.uw) > 11.0 and not a in BIG and radius > 0.0:
					continue
				var clash := false
				for p in placed:
					if p.arch == a and (p.pos as Vector3).distance_to(sl.pos) < radius:
						clash = true
						break
				if not clash:
					cands.append(a)
					total += pool[a].size()
			if cands.is_empty():
				continue
			# weighted pick: big trades are placed more often, small ones too
			var r := rng.randi_range(0, total - 1)
			for a in cands:
				r -= pool[a].size()
				if r < 0:
					best = a
					break
			break
		if best == "":
			sl.kind = "closed"
			continue
		var e: Array = pool[best].pop_back()
		sl["sign"] = e
		sl["arch"] = best
		placed.append(sl)
	# leftover signs (fewer units than expected): reopen empties
	for a in pool.keys():
		while not pool[a].is_empty():
			var done := false
			for sl in shop_slots:
				if sl.kind != "shop" and sl.kind != "lobby":
					var e: Array = pool[a].pop_back()
					sl.kind = "shop"
					sl["sign"] = e
					sl["arch"] = a
					done = true
					break
			if not done:
				pool[a].clear()
	_fix_neighbours()

## Final guarantee: shops closer than 24 m never share a trade.
func _fix_neighbours() -> void:
	var shops: Array = []
	for sl in slots:
		if sl.kind == "shop":
			shops.append(sl)
	for pass_i in 6:
		var changed := false
		for a in shops:
			for b in shops:
				if a == b or a.arch != b.arch:
					continue
				if (a.pos as Vector3).distance_to(b.pos) > 24.0:
					continue
				# swap b with a far shop of a different trade
				for c in shops:
					if c.arch == a.arch:
						continue
					if _arch_near(c.arch, b.pos, 24.0, [b]) or _arch_near(b.arch, c.pos, 24.0, [c]):
						continue
					var ts = b.sign
					var ta = b.arch
					b.sign = c.sign
					b.arch = c.arch
					c.sign = ts
					c.arch = ta
					changed = true
					break
		if not changed:
			break

func _arch_near(arch: String, p: Vector3, r: float, ignore: Array) -> bool:
	for sl in slots:
		if sl.kind == "shop" and sl.arch == arch and not sl in ignore and (sl.pos as Vector3).distance_to(p) < r:
			return true
	return false

func _stats() -> void:
	var c := {}
	for sl in slots:
		c[sl.kind] = int(c.get(sl.kind, 0)) + 1
	stats = c
	print("SHOPS ", c)

# ============================================================ materials ==
func _m(col: Color, rough := 0.7, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m

func _em(col: Color, energy := 1.0, light := true) -> StandardMaterial3D:
	var m := _m(col * 0.6, 0.4)
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	if light:
		light_mats.append(m)
	else:
		glow_mats.append(m)
	return m

func _goods(params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/goods.gdshader")
	for k in params.keys():
		m.set_shader_parameter(k, params[k])
	if params.has("glow"):
		glow_mats.append(m)
	return m

func _tiles(a: Color, b: Color, g: Color, size: float, checker := 0.0, gloss := 0.5) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/tiles.gdshader")
	m.set_shader_parameter("col_a", a)
	m.set_shader_parameter("col_b", b)
	m.set_shader_parameter("grout", g)
	m.set_shader_parameter("tile", size)
	m.set_shader_parameter("checker", checker)
	m.set_shader_parameter("gloss", gloss)
	m.set_shader_parameter("noise_a", city._noise_a)
	return m

func _shut(col: Color, rust: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/shutter.gdshader")
	m.set_shader_parameter("col", col)
	m.set_shader_parameter("rust", rust)
	m.set_shader_parameter("noise_a", city._noise_a)
	m.set_shader_parameter("noise_b", city._noise_b)
	return m

func _make_mats() -> void:
	M.walls = [_m(Color(0.93, 0.93, 0.9)), _m(Color(0.9, 0.85, 0.72)), _m(Color(0.72, 0.86, 0.78)), _m(Color(0.74, 0.83, 0.9)),
		_m(Color(0.95, 0.85, 0.55)), _m(Color(0.92, 0.7, 0.62)), _m(Color(0.7, 0.7, 0.7)), _m(Color(0.42, 0.28, 0.17), 0.6),
		_m(Color(0.16, 0.16, 0.17)), _m(Color(0.12, 0.32, 0.22)), _m(Color(0.5, 0.1, 0.1)), _m(Color(0.1, 0.16, 0.32)),
		_m(Color(0.86, 0.78, 0.86)), _m(Color(0.62, 0.52, 0.38), 0.85)]
	M.tile_walls = [_tiles(Color(0.95, 0.95, 0.94), Color(0.9, 0.9, 0.88), Color(0.7, 0.7, 0.7), 0.25, 0.0, 0.8),
		_tiles(Color(0.2, 0.45, 0.6), Color(0.25, 0.55, 0.7), Color(0.85, 0.85, 0.85), 0.15, 0.0, 0.8),
		_tiles(Color(0.15, 0.45, 0.3), Color(0.2, 0.55, 0.35), Color(0.9, 0.9, 0.85), 0.12, 0.0, 0.8),
		_tiles(Color(0.9, 0.85, 0.7), Color(0.6, 0.35, 0.2), Color(0.5, 0.45, 0.4), 0.2, 1.0, 0.6)]
	M.floors = [_tiles(Color(0.9, 0.89, 0.86), Color(0.85, 0.84, 0.8), Color(0.6, 0.6, 0.58), 0.6, 0.0, 0.8),
		_tiles(Color(0.82, 0.74, 0.6), Color(0.76, 0.68, 0.55), Color(0.5, 0.45, 0.4), 0.4),
		_tiles(Color(0.92, 0.92, 0.9), Color(0.1, 0.1, 0.1), Color(0.4, 0.4, 0.4), 0.4, 1.0, 0.7),
		_tiles(Color(0.62, 0.32, 0.2), Color(0.55, 0.28, 0.18), Color(0.4, 0.35, 0.3), 0.3, 0.0, 0.3),
		_tiles(Color(0.45, 0.45, 0.47), Color(0.38, 0.38, 0.4), Color(0.25, 0.25, 0.25), 0.6, 0.0, 0.6),
		_tiles(Color(0.55, 0.37, 0.22), Color(0.5, 0.33, 0.2), Color(0.35, 0.22, 0.12), 0.9, 0.0, 0.5),
		_tiles(Color(0.85, 0.82, 0.75), Color(0.7, 0.6, 0.45), Color(0.55, 0.5, 0.45), 0.35, 1.0, 0.6)]
	M.floor_dark = _tiles(Color(0.12, 0.12, 0.13), Color(0.1, 0.1, 0.11), Color(0.05, 0.05, 0.05), 1.0, 0.0, 0.1)
	M.floor_garage = _tiles(Color(0.35, 0.34, 0.33), Color(0.3, 0.29, 0.28), Color(0.25, 0.25, 0.25), 2.0, 0.0, 0.2)
	M.frames = [_m(Color(0.07, 0.07, 0.08), 0.15, 0.2), _m(Color(0.9, 0.88, 0.84), 0.25), _m(Color(0.7, 0.72, 0.74), 0.3, 0.85),
		_m(Color(0.28, 0.2, 0.12), 0.35, 0.6), _m(Color(0.36, 0.22, 0.12), 0.6), _m(Color(0.6, 0.1, 0.08), 0.4),
		_m(Color(0.1, 0.35, 0.22), 0.4), _m(Color(0.08, 0.2, 0.45), 0.4), _m(Color(0.78, 0.7, 0.55), 0.6),
		_m(Color(0.25, 0.25, 0.26), 0.3, 0.6), _m(Color(0.55, 0.45, 0.2), 0.3, 0.8)]
	M.ceil = _m(Color(0.92, 0.92, 0.9), 0.9)
	M.ceil_dark = _m(Color(0.12, 0.12, 0.12), 0.9)
	M.light_warm = _em(Color(1.0, 0.85, 0.62), 1.2)
	M.light_cool = _em(Color(0.9, 0.96, 1.0), 1.3)
	M.light_neutral = _em(Color(1.0, 0.95, 0.88), 1.2)
	M.glass = _m(Color(0.55, 0.68, 0.72, 0.16), 0.03, 0.2)
	M.glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	M.glass_case = _m(Color(0.7, 0.85, 0.9, 0.25), 0.05, 0.1)
	M.glass_case.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	M.steel = _m(Color(0.75, 0.76, 0.78), 0.25, 0.9)
	M.chrome = _m(Color(0.9, 0.9, 0.92), 0.08, 1.0)
	M.mirror = _m(Color(0.85, 0.88, 0.9), 0.02, 1.0)
	M.black = _m(Color(0.05, 0.05, 0.05), 0.5)
	M.dark = _m(Color(0.15, 0.15, 0.16), 0.6)
	M.white = _m(Color(0.95, 0.95, 0.94), 0.5)
	M.wood = _m(Color(0.45, 0.3, 0.17), 0.7)
	M.wood_light = _m(Color(0.72, 0.56, 0.36), 0.7)
	M.wood_dark = _m(Color(0.25, 0.15, 0.08), 0.6)
	M.crate = _m(Color(0.62, 0.48, 0.28), 0.95)
	M.plastic_red = _m(Color(0.75, 0.08, 0.06), 0.45)
	M.plastic_blue = _m(Color(0.1, 0.3, 0.7), 0.45)
	M.plastic_green = _m(Color(0.1, 0.5, 0.2), 0.45)
	M.plastic_white = _m(Color(0.92, 0.92, 0.9), 0.45)
	M.plastic_yellow = _m(Color(0.95, 0.75, 0.1), 0.45)
	M.leather = _m(Color(0.3, 0.05, 0.05), 0.4)
	M.leather_black = _m(Color(0.07, 0.07, 0.07), 0.35)
	M.rubber = _m(Color(0.06, 0.06, 0.06), 0.9)
	M.gold = _m(Color(1.0, 0.78, 0.35), 0.2, 1.0)
	M.copper = _m(Color(0.75, 0.42, 0.22), 0.3, 0.9)
	M.brass = _m(Color(0.8, 0.65, 0.3), 0.3, 0.9)
	M.skin = _m(Color(0.86, 0.84, 0.82), 0.4)
	M.mannequin_black = _m(Color(0.1, 0.1, 0.1), 0.3)
	M.cloth_red = _m(Color(0.75, 0.15, 0.12), 0.9)
	M.cloth_check = _tiles(Color(0.85, 0.1, 0.1), Color(0.95, 0.95, 0.95), Color(0.85, 0.1, 0.1), 0.15, 1.0, 0.1)
	M.textiles = [_m(Color(0.75, 0.12, 0.15), 0.9), _m(Color(0.12, 0.2, 0.5), 0.9), _m(Color(0.9, 0.9, 0.88), 0.9), _m(Color(0.1, 0.1, 0.1), 0.9),
		_m(Color(0.85, 0.65, 0.2), 0.9), _m(Color(0.25, 0.45, 0.3), 0.9), _m(Color(0.6, 0.45, 0.65), 0.9), _m(Color(0.75, 0.6, 0.5), 0.9),
		_m(Color(0.3, 0.35, 0.55), 0.9), _m(Color(0.9, 0.5, 0.6), 0.9)]
	M.fruits = [_m(Color(0.95, 0.5, 0.05), 0.5), _m(Color(0.8, 0.08, 0.08), 0.4), _m(Color(0.95, 0.85, 0.15), 0.5), _m(Color(0.35, 0.6, 0.12), 0.5),
		_m(Color(0.4, 0.12, 0.35), 0.4), _m(Color(0.9, 0.3, 0.15), 0.5)]
	M.flowers = [_m(Color(0.95, 0.3, 0.55), 0.6), _m(Color(0.85, 0.05, 0.1), 0.6), _m(Color(0.98, 0.85, 0.2), 0.6), _m(Color(0.97, 0.97, 0.95), 0.6), _m(Color(0.55, 0.25, 0.75), 0.6)]
	M.leaf = _m(Color(0.15, 0.4, 0.12), 0.8)
	M.bread = _m(Color(0.78, 0.55, 0.28), 0.9)
	M.bread_dark = _m(Color(0.6, 0.38, 0.18), 0.9)
	M.meat = _m(Color(0.55, 0.25, 0.12), 0.6)
	M.sack = _m(Color(0.75, 0.66, 0.5), 1.0)
	M.spice = [_m(Color(0.85, 0.5, 0.1), 1.0), _m(Color(0.6, 0.15, 0.05), 1.0), _m(Color(0.9, 0.8, 0.4), 1.0), _m(Color(0.35, 0.3, 0.12), 1.0), _m(Color(0.95, 0.95, 0.9), 1.0)]
	M.paper = _m(Color(0.97, 0.97, 0.95), 0.9)
	M.awnings = [[_m(Color(0.8, 0.1, 0.08), 0.8), _m(Color(0.95, 0.95, 0.92), 0.8)], [_m(Color(0.1, 0.45, 0.2), 0.8), _m(Color(0.95, 0.95, 0.92), 0.8)],
		[_m(Color(0.08, 0.25, 0.6), 0.8), _m(Color(0.95, 0.95, 0.92), 0.8)], [_m(Color(0.95, 0.55, 0.05), 0.8), _m(Color(0.95, 0.55, 0.05), 0.8)],
		[_m(Color(0.35, 0.2, 0.12), 0.8), _m(Color(0.85, 0.75, 0.55), 0.8)], [_m(Color(0.1, 0.1, 0.1), 0.7), _m(Color(0.1, 0.1, 0.1), 0.7)],
		[_m(Color(0.6, 0.05, 0.15), 0.8), _m(Color(0.6, 0.05, 0.15), 0.8)], [_m(Color(0.95, 0.8, 0.1), 0.8), _m(Color(0.1, 0.4, 0.15), 0.8)]]
	M.shutters = [_shut(Color(0.58, 0.59, 0.6), 0.15), _shut(Color(0.2, 0.42, 0.3), 0.35), _shut(Color(0.2, 0.3, 0.55), 0.3),
		_shut(Color(0.5, 0.48, 0.45), 0.7), _shut(Color(0.65, 0.66, 0.66), 0.05), _shut(Color(0.55, 0.2, 0.15), 0.45)]
	# lit things
	M.screen_blue = _em(Color(0.35, 0.6, 1.0), 1.4, false)
	M.screen_multi = _goods({"cell_w": 0.5, "cell_h": 0.32, "sat": 0.7, "val": 1.0, "gap": 0.08, "gloss": 1.0, "glow": 0.6})
	M.neon_pink = _em(Color(1.0, 0.2, 0.7), 2.0, false)
	M.neon_cyan = _em(Color(0.2, 0.9, 1.0), 2.0, false)
	M.green_cross = _em(Color(0.1, 1.0, 0.35), 2.2, false)
	M.oven_glow = _em(Color(1.0, 0.45, 0.1), 2.2, false)
	M.coal = _em(Color(1.0, 0.3, 0.05), 1.6, false)
	M.fridge_glow = _em(Color(0.9, 0.97, 1.0), 1.4, false)
	M.fridge_red = _m(Color(0.75, 0.05, 0.05), 0.35)
	M.fridge_blue = _m(Color(0.05, 0.2, 0.55), 0.35)
	M.menu_board = _goods({"cell_w": 0.6, "cell_h": 0.14, "sat": 0.2, "val": 0.95, "gap": 0.05, "gloss": 0.2, "glow": 0.5, "hue_lo": 0.05, "hue_hi": 0.12})
	M.pendant = _em(Color(1.0, 0.8, 0.5), 2.0)
	# merchandise
	M.g_market = _goods({"cell_w": 0.11, "cell_h": 0.36, "sat": 0.85, "val": 0.9})
	M.g_pharma = _goods({"cell_w": 0.08, "cell_h": 0.26, "sat": 0.35, "val": 0.97, "gap": 0.15})
	M.g_books = _goods({"cell_w": 0.035, "cell_h": 0.34, "sat": 0.5, "val": 0.6, "gap": 0.05})
	M.g_textile = _goods({"cell_w": 0.32, "cell_h": 0.12, "sat": 0.45, "val": 0.75, "gap": 0.04})
	M.g_bottles = _goods({"cell_w": 0.07, "cell_h": 0.3, "sat": 0.6, "val": 0.95, "gap": 0.35, "gloss": 1.0, "glow": 0.25})
	M.g_drinks = _goods({"cell_w": 0.08, "cell_h": 0.38, "sat": 0.9, "val": 0.95, "gap": 0.18, "gloss": 1.0, "glow": 0.4})
	M.g_shoes = _goods({"cell_w": 0.3, "cell_h": 0.3, "sat": 0.4, "val": 0.5, "gap": 0.2, "gloss": 0.6, "hue_lo": 0.02, "hue_hi": 0.12})
	M.g_tools = _goods({"cell_w": 0.15, "cell_h": 0.25, "sat": 0.6, "val": 0.7, "gap": 0.3, "gloss": 0.5, "hue_lo": 0.0, "hue_hi": 0.18})
	M.g_bread = _goods({"cell_w": 0.22, "cell_h": 0.2, "sat": 0.6, "val": 0.8, "gap": 0.1, "hue_lo": 0.06, "hue_hi": 0.1})
	M.g_sweets = _goods({"cell_w": 0.25, "cell_h": 0.18, "sat": 0.65, "val": 0.9, "gap": 0.06, "hue_lo": 0.02, "hue_hi": 0.14, "gloss": 0.7, "glow": 0.3})
	M.g_jewel = _goods({"cell_w": 0.1, "cell_h": 0.2, "sat": 0.5, "val": 1.0, "gap": 0.4, "gloss": 1.0, "glow": 0.5, "hue_lo": 0.1, "hue_hi": 0.15})
	M.g_tech = _goods({"cell_w": 0.16, "cell_h": 0.28, "sat": 0.25, "val": 0.4, "gap": 0.25, "gloss": 0.9, "glow": 0.2})
	M.g_spice = _goods({"cell_w": 0.2, "cell_h": 0.3, "sat": 0.8, "val": 0.75, "gap": 0.1, "hue_lo": 0.0, "hue_hi": 0.15})
	M.g_paper = _goods({"cell_w": 0.25, "cell_h": 0.3, "sat": 0.15, "val": 0.95, "gap": 0.1})
	_make_v20_mats()

func _pick(a: Array):
	return a[rng.randi() % a.size()]

# ===================================================== geometry helpers ==
func _frame_at(s: Dictionary, lx: float) -> void:
	_f = s.front
	_r = s.right
	_yaw = s.yaw
	_o = s.fpos + _r * lx

func P(lx: float, ly: float, lz: float) -> Vector3:
	return _o + _r * lx + Vector3(0, _ch + ly, 0) + _f * lz

func bx(mat: Material, sx: float, sy: float, sz: float, lx: float, ly: float, lz: float, vis := VIS, shadow := false) -> void:
	var key := "sh_b_%d_%d_%d" % [mat.get_instance_id(), int(vis), int(shadow)]
	var b := Basis(Vector3.UP, _yaw) * Basis.from_scale(Vector3(sx, sy, sz))
	city._batch(key, city._box_mesh(), mat, Transform3D(b, P(lx, ly, lz)), vis, shadow)

## Box rotated around the local X axis (tilted awnings, slanted crates).
func bxt(mat: Material, sx: float, sy: float, sz: float, lx: float, ly: float, lz: float, tilt: float, vis := VIS_OUT, shadow := true) -> void:
	var key := "sh_b_%d_%d_%d" % [mat.get_instance_id(), int(vis), int(shadow)]
	var b := Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, tilt) * Basis.from_scale(Vector3(sx, sy, sz))
	city._batch(key, city._box_mesh(), mat, Transform3D(b, P(lx, ly, lz)), vis, shadow)

func cy(mat: Material, rt: float, rb: float, h: float, lx: float, ly: float, lz: float, seg := 10, vis := VIS, shadow := false, rot := Basis()) -> void:
	var mesh: Mesh = city._cyl_mesh(rt, rb, h, seg)
	var key := "sh_c_%d_%d_%d_%d" % [mat.get_instance_id(), mesh.get_instance_id(), int(vis), int(shadow)]
	city._batch(key, mesh, mat, Transform3D(Basis(Vector3.UP, _yaw) * rot, P(lx, ly, lz)), vis, shadow)

func sp(mat: Material, r: float, lx: float, ly: float, lz: float, seg := 8, vis := VIS) -> void:
	var mesh: Mesh = city._sphere_mesh(r, seg)
	var key := "sh_s_%d_%d_%d" % [mat.get_instance_id(), mesh.get_instance_id(), int(vis)]
	city._batch(key, mesh, mat, Transform3D(Basis(Vector3.UP, _yaw), P(lx, ly, lz)), vis, false)

func _text(t: String, lx: float, ly: float, lz: float, size: int, col: Color, outline := Color(0, 0, 0, 0), vis := 60.0) -> RefCounted:
	var l: RefCounted = city._label(t, P(lx, ly, lz), size, col, _yaw, false, vis)
	if outline.a > 0.0:
		l.outline_size = 8
		l.outline_modulate = outline
	return l

# ========================================================== buildings ====
## Shop buildings: the upper floors stay full depth while the ground floor
## core is pushed back so the shop interiors fit underneath.
func _building(s: Dictionary) -> void:
	var h: float = s.h
	var pos: Vector3 = s.pos
	var size: Vector3 = s.size
	if not s.shops:
		city._bbox("bld", city.mats.building, Vector3(size.x - 0.2, h, size.z - 0.2), pos, 0.0, 0.0, true)
		return
	var up_h := h - GF
	city._bbox("bld", city.mats.building, Vector3(size.x - 0.2, up_h, size.z - 0.2), Vector3(pos.x, _ch + GF + up_h * 0.5, pos.z), 0.0, 0.0, true)
	var f: Vector3 = s.front
	var d: float = s.d
	var core_d := d - DEPTH
	var csize := Vector3(size.x - 0.2, GF, size.z - 0.2) - Vector3(absf(f.x), 0, absf(f.z)) * DEPTH
	var cpos := Vector3(pos.x, _ch + GF * 0.5, pos.z) - f * (DEPTH * 0.5)
	if core_d > 1.0:
		city._bbox("bld_core", city.mats.concrete, csize, cpos, 0.0, 0.0, true)
	# a thin plaster band where upper floors meet the shop fronts
	_frame_at(s, 0.0)
	bx(city.mats.concrete, s.w - 0.1, 0.22, 0.2, 0.0, GF + 0.02, -0.08, 0.0, true)

# ============================================================== units ====
func _unit(sl: Dictionary) -> void:
	var s: Dictionary = sl.spec
	_frame_at(s, sl.lx)
	var uw: float = sl.uw
	match String(sl.kind):
		"lobby":
			_lobby(uw)
		"shop":
			_shop(sl, uw)
		_:
			_empty(sl, uw)

## Shell shared by every unit: floor, walls, ceiling, side piers.
func _shell(uw: float, wall: Material, floor_m: Material, light: Material, pier: Material, dark_ceiling := false) -> void:
	var iw := uw - 0.1
	bx(floor_m, iw, 0.05, DEPTH, 0, 0.025, -DEPTH * 0.5)
	bx(wall, iw, GF, 0.1, 0, GF * 0.5, -DEPTH + 0.05)
	bx(wall, 0.1, GF, DEPTH, -uw * 0.5 + 0.1, GF * 0.5, -DEPTH * 0.5)
	bx(wall, 0.1, GF, DEPTH, uw * 0.5 - 0.1, GF * 0.5, -DEPTH * 0.5)
	bx(M.ceil_dark if dark_ceiling else M.ceil, iw, 0.06, DEPTH, 0, 3.42, -DEPTH * 0.5)
	# ceiling lights: strips or square panels
	if rng.randf() < 0.5:
		for k in 2:
			bx(light, iw * 0.7, 0.03, 0.12, 0, 3.38, -0.9 - k * 1.7)
	else:
		var n := maxi(int(iw / 1.6), 1)
		for i in n:
			for k in 2:
				bx(light, 0.55, 0.03, 0.55, -iw * 0.5 + (i + 0.5) * iw / n, 3.38, -1.0 - k * 1.8)
	# piers between units
	bx(pier, 0.32, 3.5, 0.4, -uw * 0.5 + 0.16, 1.75, -0.05, VIS_OUT, true)
	bx(pier, 0.32, 3.5, 0.4, uw * 0.5 - 0.16, 1.75, -0.05, VIS_OUT, true)

## Shop front types: "glass" (door + window), "open" (roller fully up,
## goods spill out), "split" (bulkhead + big window + side door).
func _front(kind: String, uw: float, frame: Material, shutter: Material) -> void:
	var gw := uw - 0.64
	var housing_col := frame
	bx(housing_col, gw, 0.28, 0.32, 0, 3.32, -0.12, VIS_OUT)   # roller housing
	match kind:
		"open":
			# roller shutter rolled up, a few ribs visible
			bx(shutter, gw, 0.18 + rng.randf() * 0.35, 0.03, 0, 3.1, -0.22, VIS_OUT)
			bx(M.steel, 0.05, 3.2, 0.06, -gw * 0.5 + 0.03, 1.6, -0.22, VIS)
			bx(M.steel, 0.05, 3.2, 0.06, gw * 0.5 - 0.03, 1.6, -0.22, VIS)
		"glass":
			var door_w := 1.0 if gw > 3.0 else 0.9
			var door_x := 0.0 if rng.randf() < 0.5 else (gw * 0.5 - door_w * 0.5 - 0.1) * (1 if rng.randf() < 0.5 else -1)
			bx(M.glass, gw, 3.0, 0.03, 0, 1.55, -0.25, VIS_OUT)
			bx(frame, gw, 0.08, 0.08, 0, 0.06, -0.25, VIS)
			bx(frame, gw, 0.07, 0.08, 0, 3.05, -0.25, VIS)
			bx(frame, gw, 0.05, 0.06, 0, 2.45, -0.25, VIS)
			for e in [-1.0, 1.0]:
				bx(frame, 0.06, 3.0, 0.08, door_x + e * door_w * 0.5, 1.5, -0.24, VIS)
			bx(M.chrome, 0.03, 0.6, 0.05, door_x + door_w * 0.3, 1.1, -0.2, VIS)
			# open hours sticker
			bx(M.paper, 0.2, 0.28, 0.01, door_x - door_w * 0.25, 1.5, -0.23, 40.0)
			# shutter rolled almost fully up, sometimes half down at night shops
			bx(shutter, gw, 0.15, 0.03, 0, 3.12, -0.15, VIS_OUT)
		_:
			var bulk := 0.55
			bx(frame, gw, bulk, 0.18, 0, bulk * 0.5, -0.25, VIS_OUT, true)
			bx(M.glass, gw, 3.05 - bulk, 0.03, 0, bulk + (3.05 - bulk) * 0.5, -0.25, VIS_OUT)
			var n := maxi(int(gw / 1.7), 1)
			for i in n + 1:
				bx(frame, 0.06, 3.05 - bulk, 0.08, -gw * 0.5 + i * gw / n, bulk + (3.05 - bulk) * 0.5, -0.25, VIS)
			bx(frame, gw, 0.07, 0.08, 0, 3.05, -0.25, VIS)
			bx(shutter, gw, 0.15, 0.03, 0, 3.12, -0.15, VIS_OUT)

## The real sign board, with frame variations, plus optional blade sign.
func _sign_board(e: Array, uw: float, frame: Material) -> void:
	var tex: Texture2D = load("res://assets/signs/%s.webp" % e[0])
	var aspect: float = e[3]
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.roughness = 0.45
	mat.emission_enabled = true
	mat.emission_texture = tex
	mat.emission = Color(1, 1, 1)
	mat.emission_energy_multiplier = 0.1
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	sign_mats.append(mat)
	var max_w := uw - 0.5
	var max_h := 1.0
	var sw := max_w
	var sh := sw / aspect
	if sh > max_h:
		sh = max_h
		sw = sh * aspect
	var cy_ := 3.98
	var style := rng.randi() % 3
	if uw > 9.0:
		style = 2   # wide shops carry a full-length fascia band
	var z := 0.12
	match style:
		0:   # flat panel on a frame
			bx(frame, sw + 0.12, sh + 0.12, 0.08, 0, cy_, 0.06, VIS_OUT * 1.4, true)
		1:   # lightbox
			bx(M.dark, sw + 0.06, sh + 0.06, 0.28, 0, cy_, 0.0, VIS_OUT * 1.4, true)
			z = 0.15
		_:   # fascia band across the whole unit
			bx(frame, uw - 0.1, 1.1, 0.12, 0, cy_, 0.0, VIS_OUT * 1.4, true)
			z = 0.07
	var q := QuadMesh.new()
	q.size = Vector2(sw, sh)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.transform = Transform3D(Basis(Vector3.UP, _yaw), P(0, cy_, z))
	mi.visibility_range_end = 230.0
	city.add_child(mi)
	# blade sign sticking out from the pier on some shops
	if rng.randf() < 0.3 and uw > 4.5:
		var bw := 0.9
		var bh := bw / aspect
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var bq := QuadMesh.new()
		bq.size = Vector2(bw, bh)
		for face in [1.0, -1.0]:
			var b := MeshInstance3D.new()
			b.mesh = bq
			b.material_override = mat
			b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var yaw2: float = _yaw + side * float(face) * PI * 0.5
			b.transform = Transform3D(Basis(Vector3.UP, yaw2), P(side * (uw * 0.5 - 0.16) + side * float(face) * 0.03, 2.9, 0.75))
			b.visibility_range_end = 120.0
			city.add_child(b)
		bx(M.steel, 0.04, 0.04, 0.9, side * (uw * 0.5 - 0.16), 2.9 + bh * 0.5 + 0.05, 0.6, VIS)

func _awning(uw: float, ly := 3.25) -> void:
	var pair: Array = _pick(M.awnings)
	var n := maxi(int((uw - 0.6) / 0.45), 4)
	var aw := (uw - 0.6) / n
	var depth := rng.randf_range(1.1, 1.6)
	var tilt := deg_to_rad(rng.randf_range(16.0, 26.0))
	var x0 := -(uw - 0.6) * 0.5
	for i in n:
		var m: Material = pair[i % 2]
		bxt(m, aw + 0.005, 0.03, depth, x0 + (i + 0.5) * aw, ly - sin(tilt) * depth * 0.5, cos(tilt) * depth * 0.5, tilt)
	# valance with a contrasting bottom trim
	var vy := ly - sin(tilt) * depth - 0.1
	var vz := cos(tilt) * depth
	for i in n:
		var m2: Material = pair[i % 2]
		bx(m2, aw + 0.005, 0.26, 0.02, x0 + (i + 0.5) * aw, vy, vz, VIS_OUT, true)
	bx(pair[0], uw - 0.55, 0.05, 0.03, 0, vy - 0.14, vz + 0.005, VIS_OUT, true)
	# side cheeks closing the awning ends
	for e in [-1.0, 1.0]:
		bxt(pair[0], 0.03, 0.02, depth, e * (uw - 0.6) * 0.5, ly - sin(tilt) * depth * 0.5, cos(tilt) * depth * 0.5, tilt, VIS_OUT, true)
		bx(pair[0], 0.03, sin(tilt) * depth * 0.5, 0.03, e * (uw - 0.6) * 0.5, ly - sin(tilt) * depth * 0.25, cos(tilt) * depth * 0.5, VIS_OUT, true)
	# deep awnings stand on steel poles like real تند
	if depth > 1.32:
		for e in [-1.0, 1.0]:
			cy(M.steel, 0.025, 0.025, vy - 0.15, e * ((uw - 0.6) * 0.5 - 0.1), (vy - 0.15) * 0.5, vz - 0.06, 6, VIS_OUT, true)
	# warm light strip under the awning edge
	bx(M.light_warm, uw - 0.7, 0.03, 0.03, 0, ly - 0.12, 0.18, VIS)

func _ac(uw: float) -> void:
	var x := rng.randf_range(-uw * 0.3, uw * 0.3)
	bx(M.plastic_white, 0.8, 0.55, 0.3, x, 4.85, 0.2, VIS_OUT, true)
	bx(M.dark, 0.6, 0.35, 0.02, x, 4.85, 0.36, VIS)

# =========================================================== shop types ==
func _shop(sl: Dictionary, uw: float) -> void:
	var e: Array = sl.sign
	var arch: String = sl.arch
	var tag: String = e[2]
	var frame: Material = _pick(M.frames)
	var shutter: Material = _pick(M.shutters)
	var wall: Material = _pick(M.walls)
	var floor_m: Material = _pick(M.floors)
	var light: Material = _pick([M.light_warm, M.light_cool, M.light_neutral])
	var front := "glass" if rng.randf() < 0.5 else "split"
	var awning := rng.randf() < 0.45
	var dark_ceiling := false
	match arch:
		"pharmacy":
			wall = M.walls[0] if rng.randf() < 0.6 else M.walls[3]
			floor_m = M.floors[0]
			light = M.light_cool
			awning = false
		"ahwa":
			front = "open"
			wall = _pick([M.walls[1], M.walls[2], M.walls[7], M.tile_walls[3], M.walls[4]])
			floor_m = _pick([M.floors[2], M.floors[1], M.floors[3], M.floors[6]])
			light = M.light_warm if rng.randf() < 0.6 else M.light_cool
			awning = rng.randf() < 0.65
		"fastfood", "grill":
			front = "open" if rng.randf() < 0.75 else "glass"
			wall = _pick(M.tile_walls)
			floor_m = _pick([M.floors[4], M.floors[3], M.floors[2]])
			awning = rng.randf() < 0.5
		"resto":
			front = _pick(["glass", "split", "open"])
			wall = _pick([M.walls[1], M.walls[7], M.walls[5], M.walls[10], M.walls[13], M.tile_walls[1]])
			floor_m = _pick([M.floors[5], M.floors[6], M.floors[1], M.floors[3]])
			light = M.light_warm
			awning = rng.randf() < 0.45
		"bakery":
			front = "open"
			wall = _pick([M.tile_walls[0], M.walls[1], M.walls[13]])
			floor_m = _pick([M.floors[3], M.floors[4]])
			light = M.light_warm
		"market", "attara":
			front = "open" if rng.randf() < 0.7 else "glass"
			wall = _pick([M.walls[0], M.walls[6], M.walls[3]])
			floor_m = _pick([M.floors[0], M.floors[4], M.floors[1]])
			light = M.light_cool
			awning = rng.randf() < 0.55
		"juice":
			front = "open"
			wall = _pick([M.tile_walls[2], M.tile_walls[1], M.walls[4]])
			awning = rng.randf() < 0.5
		"gym", "gaming":
			wall = _pick([M.walls[8], M.walls[11], M.walls[10]])
			floor_m = M.floor_dark
			dark_ceiling = true
			front = "glass"
		"auto":
			front = "open"
			wall = _pick([M.walls[6], M.walls[8]])
			floor_m = M.floor_garage
			light = M.light_cool
		"jewel", "perfume":
			wall = _pick([M.walls[8], M.walls[7], M.walls[0], M.walls[11]])
			floor_m = _pick([M.floors[0], M.floors[5]])
			frame = _pick([M.frames[0], M.frames[3], M.frames[10]])
			light = M.light_neutral
			front = "split"
		"fashion", "shoes", "fabric":
			front = _pick(["split", "glass"])
			floor_m = _pick([M.floors[0], M.floors[5], M.floors[6]])
	_shell(uw, wall, floor_m, light, frame, dark_ceiling)
	_front(front, uw, frame, shutter)
	_sign_board(e, uw, frame)
	if awning and arch != "pharmacy":
		_awning(uw)
	if rng.randf() < 0.35:
		_ac(uw)
	var iw := uw - 0.7
	match arch:
		"pharmacy": _i_pharmacy(iw, uw)
		"ahwa": _i_ahwa(iw, uw)
		"resto": _i_resto(iw, uw, tag)
		"fastfood": _i_fastfood(iw, uw, tag, front == "open")
		"grill": _i_grill(iw, uw, tag)
		"bakery": _i_bakery(iw, uw)
		"sweets": _i_sweets(iw, uw, tag)
		"juice": _i_juice(iw, uw)
		"market": _i_market(iw, uw, front == "open")
		"attara": _i_attara(iw, uw)
		"fashion": _i_fashion(iw, uw, tag)
		"shoes": _i_shoes(iw, uw)
		"fabric": _i_fabric(iw, uw)
		"tech": _i_tech(iw, uw, tag)
		"gaming": _i_gaming(iw, uw)
		"barber": _i_barber(iw, uw)
		"salon": _i_salon(iw, uw)
		"gym": _i_gym(iw, uw)
		"jewel": _i_jewel(iw, uw, tag)
		"perfume": _i_perfume(iw, uw)
		"books": _i_books(iw, uw, tag)
		"laundry": _i_laundry(iw, uw)
		"tailor": _i_tailor(iw, uw)
		"auto": _i_auto(iw, uw, tag)
		"flowers": _i_flowers(iw, uw)
		"electric": _i_electric(iw, uw)
		_: _i_office(iw, uw)


# ================================================= v20: real products ====
## Goods on shelves are individual products (boxes with label bands, cans,
## bottles with necks and caps, jars, chips bags, shoes, books, folded
## clothes, medicine packs...). Plain colours are canonicalised by the city
## batcher into ONE material with per-instance colour, so thousands of
## products cost a handful of MultiMesh draw calls.
func _make_v20_mats() -> void:
	var brand := [Color(0.85, 0.08, 0.08), Color(0.95, 0.75, 0.05), Color(0.1, 0.35, 0.75), Color(0.1, 0.55, 0.25),
		Color(0.95, 0.45, 0.05), Color(0.98, 0.98, 0.96), Color(0.6, 0.1, 0.45), Color(0.08, 0.08, 0.1),
		Color(0.45, 0.25, 0.12), Color(0.2, 0.7, 0.85), Color(0.9, 0.85, 0.65), Color(0.75, 0.15, 0.3),
		Color(0.3, 0.6, 0.1), Color(0.95, 0.6, 0.65), Color(0.15, 0.2, 0.45), Color(0.7, 0.55, 0.2)]
	M.prod = []
	for c in brand:
		M.prod.append(_m(c, 0.45))
	M.prod_gloss = []
	for c in brand:
		M.prod_gloss.append(_m(c, 0.2, 0.0))
	M.prod_pharma = [_m(Color(0.97, 0.97, 0.96), 0.5), _m(Color(0.95, 0.95, 0.98), 0.5), _m(Color(0.9, 0.95, 0.92), 0.5),
		_m(Color(0.98, 0.94, 0.9), 0.5)]
	M.prod_band = [_m(Color(0.1, 0.45, 0.8), 0.5), _m(Color(0.85, 0.12, 0.12), 0.5), _m(Color(0.1, 0.6, 0.35), 0.5),
		_m(Color(0.95, 0.6, 0.1), 0.5), _m(Color(0.5, 0.2, 0.6), 0.5), _m(Color(0.05, 0.6, 0.65), 0.5)]
	M.can_top = _m(Color(0.78, 0.78, 0.8), 0.25, 1.0)
	M.bottle_clear = _m(Color(0.75, 0.85, 0.9, 0.45), 0.05, 0.0)
	M.bottle_clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	M.water = _m(Color(0.6, 0.8, 0.95), 0.1)
	M.cap_blue = _m(Color(0.1, 0.3, 0.8), 0.4)
	M.shoe_cols = [_m(Color(0.08, 0.08, 0.08), 0.35), _m(Color(0.35, 0.2, 0.1), 0.35), _m(Color(0.95, 0.95, 0.95), 0.5),
		_m(Color(0.55, 0.35, 0.2), 0.5), _m(Color(0.75, 0.1, 0.1), 0.45), _m(Color(0.15, 0.25, 0.55), 0.5),
		_m(Color(0.8, 0.7, 0.55), 0.6), _m(Color(0.6, 0.6, 0.62), 0.5)]
	M.sole = _m(Color(0.9, 0.9, 0.88), 0.7)
	M.price = _m(Color(0.98, 0.95, 0.2), 0.6)
	M.price_w = _m(Color(0.97, 0.97, 0.97), 0.6)
	# lobby stone
	M.granite_k = _m(Color(0.06, 0.06, 0.07), 0.08, 0.1)
	M.granite_r = _m(Color(0.42, 0.2, 0.17), 0.12, 0.05)
	M.marble_w = _m(Color(0.92, 0.91, 0.88), 0.12)
	M.marble_b = _m(Color(0.84, 0.76, 0.62), 0.15)
	M.stone_l = _m(Color(0.78, 0.72, 0.6), 0.6)
	M.iron = _m(Color(0.06, 0.06, 0.06), 0.4, 0.6)
	M.iron_green = _m(Color(0.08, 0.2, 0.14), 0.4, 0.5)
	M.bronze = _m(Color(0.32, 0.22, 0.12), 0.3, 0.8)
	M.navy = _m(Color(0.05, 0.15, 0.45), 0.4)
	M.lift_red = _em(Color(1.0, 0.15, 0.05), 2.0, false)
	M.lobby_checker = _tiles(Color(0.92, 0.92, 0.9), Color(0.08, 0.08, 0.08), Color(0.4, 0.4, 0.4), 0.4, 1.0, 0.85)
	M.lobby_marble = _tiles(Color(0.9, 0.88, 0.84), Color(0.84, 0.8, 0.74), Color(0.6, 0.55, 0.5), 0.6, 1.0, 0.9)
	M.cushion = _m(Color(0.6, 0.12, 0.1), 0.9)
	M.stock = {}
	for pr in [["g_market", "market"], ["g_pharma", "pharma"], ["g_books", "books"], ["g_shoes", "shoes"],
			["g_drinks", "drinks"], ["g_bottles", "bottles"], ["g_textile", "textile"], ["g_tech", "tech"],
			["g_spice", "jars"], ["g_paper", "paper"], ["g_tools", "tools"], ["g_bread", "bread"]]:
		M.stock[(M[pr[0]] as Material).get_instance_id()] = pr[1]

func cyu(mat: Material, r: float, h: float, lx: float, ly: float, lz: float, vis := VIS, seg := 8) -> void:
	var mesh: Mesh = city._cyl_mesh(0.5, 0.5, 1.0, seg)
	city._batch("sh_cu", mesh, mat, Transform3D(Basis(Vector3.UP, _yaw) * Basis.from_scale(Vector3(r * 2.0, h, r * 2.0)), P(lx, ly, lz)), vis, false)

## Box whose size is given along the run (u), up (h) and depth (d);
## along_x = the run follows the facade, otherwise it follows the depth.
func _pb(mat: Material, along_x: bool, u: float, h: float, d: float, x: float, y: float, z: float) -> void:
	if along_x:
		bx(mat, u, h, d, x, y, z)
	else:
		bx(mat, d, h, u, x, y, z)

## Fills one shelf level with real products.
## (cx, cz) centre of the shelf front row, run = length, y = shelf top,
## lh = clear height, d = shelf depth, along_x = run direction.
func _stock(kind: String, along_x: bool, cx: float, cz: float, run: float, y: float, lh: float, d: float) -> void:
	var u := -run * 0.5 + 0.03
	var fam := rng.randi() % 16
	var guard := 0
	while u < run * 0.5 - 0.04 and guard < 300:
		guard += 1
		var w := 0.1
		var hgt := 0.2
		var typ := "box"
		match kind:
			"market":
				typ = _pick(["box", "box", "can", "bottle", "bag", "jar", "box"])
				match typ:
					"box": w = rng.randf_range(0.08, 0.22); hgt = rng.randf_range(0.14, 0.32)
					"can": w = 0.075; hgt = 0.12
					"bottle": w = 0.085; hgt = rng.randf_range(0.24, 0.33)
					"bag": w = 0.2; hgt = 0.26
					"jar": w = 0.09; hgt = 0.13
			"drinks", "bottles":
				typ = "bottle" if rng.randf() < 0.75 else "can"
				w = 0.085 if typ == "bottle" else 0.075
				hgt = rng.randf_range(0.22, 0.32) if typ == "bottle" else 0.13
			"pharma":
				typ = "pbox"; w = rng.randf_range(0.07, 0.15); hgt = rng.randf_range(0.11, 0.24)
				if rng.randf() < 0.18:
					typ = "bottle"; w = 0.06; hgt = 0.15
			"books":
				typ = "book"; w = rng.randf_range(0.025, 0.06); hgt = rng.randf_range(0.18, 0.3)
			"shoes":
				typ = "shoe"; w = 0.13; hgt = 0.11
			"textile":
				typ = "fold"; w = 0.32; hgt = 0.18
			"tech":
				typ = "box"; w = rng.randf_range(0.1, 0.2); hgt = rng.randf_range(0.12, 0.24)
			"jars":
				typ = "jar"; w = 0.11; hgt = 0.16
			"paper":
				typ = "fold"; w = 0.24; hgt = 0.12
			"tools":
				typ = _pick(["box", "can", "box"]); w = rng.randf_range(0.08, 0.2); hgt = rng.randf_range(0.1, 0.22)
			"bread":
				typ = "bread"; w = 0.18; hgt = 0.08
		hgt = minf(hgt, lh * 0.85)
		if u + w > run * 0.5:
			break
		var uc := u + w * 0.5
		var ix := cx + (uc if along_x else 0.0)
		var iz := cz + (0.0 if along_x else uc)
		if rng.randf() < 0.18:
			fam = rng.randi() % 16   # the next run of facings is another brand
		var mat: Material = M.prod[fam]
		var dd := minf(d * 0.85, 0.32)
		match typ:
			"box":
				_pb(mat, along_x, w - 0.006, hgt, dd, ix, y + hgt * 0.5, iz)
				_pb(M.prod[(fam + 5) % 16], along_x, w - 0.004, hgt * 0.28, dd + 0.004, ix, y + hgt * 0.55, iz)
			"pbox":
				var pm: Material = _pick(M.prod_pharma) if rng.randf() < 0.55 else M.prod[(fam + rng.randi() % 3) % 16]
				_pb(pm, along_x, w - 0.006, hgt, dd * 0.8, ix, y + hgt * 0.5, iz)
				_pb(M.prod_band[fam % M.prod_band.size()], along_x, w - 0.004, hgt * 0.22, dd * 0.8 + 0.004, ix, y + hgt * 0.72, iz)
			"can":
				cyu(mat, 0.033, hgt, ix, y + hgt * 0.5, iz)
				cyu(M.can_top, 0.031, 0.008, ix, y + hgt + 0.004, iz)
				if rng.randf() < 0.6:
					cyu(mat, 0.033, hgt, ix, y + hgt * 1.5 + 0.008, iz)   # stacked
			"bottle":
				var bm: Material = mat if rng.randf() < 0.6 else M.water
				cyu(bm, w * 0.42, hgt * 0.68, ix, y + hgt * 0.34, iz)
				cyu(M.prod[(fam + 3) % 16], w * 0.43, hgt * 0.2, ix, y + hgt * 0.36, iz)   # label
				cyu(bm, w * 0.18, hgt * 0.24, ix, y + hgt * 0.8, iz, VIS, 6)
				cyu(M.cap_blue if bm == M.water else M.prod[(fam + 7) % 16], w * 0.16, 0.03, ix, y + hgt * 0.93, iz, 40.0, 6)
			"bag":
				_pb(M.prod_gloss[fam], along_x, w - 0.01, hgt, 0.07, ix, y + hgt * 0.5, iz)
				_pb(M.prod_gloss[(fam + 9) % 16], along_x, w * 0.6, hgt * 0.4, 0.075, ix, y + hgt * 0.45, iz)
			"jar":
				cyu(_pick(M.spice) if kind == "jars" else M.prod[(fam + 2) % 16], w * 0.45, hgt * 0.8, ix, y + hgt * 0.4, iz)
				cyu(M.prod[(fam + 11) % 16], w * 0.47, hgt * 0.18, ix, y + hgt * 0.89, iz)
			"book":
				_pb(M.prod[rng.randi() % 16], along_x, w - 0.003, hgt, minf(dd, 0.22), ix, y + hgt * 0.5, iz)
			"shoe":
				var sm: Material = M.shoe_cols[fam % M.shoe_cols.size()]
				# displayed in profile: sole + upper + heel counter + toe cap
				_pb(M.sole if rng.randf() < 0.5 else M.rubber, along_x, 0.1, 0.03, 0.27, ix, y + 0.015, iz)
				_pb(sm, along_x, 0.09, 0.07, 0.17, ix, y + 0.065, iz - (0.03 if along_x else 0.0))
				_pb(sm, along_x, 0.085, 0.045, 0.1, ix, y + 0.05, iz + (0.08 if along_x else 0.0))
				_pb(M.dark, along_x, 0.06, 0.012, 0.08, ix, y + 0.1, iz - (0.05 if along_x else 0.0))
				u += 0.08
			"fold":
				var n := 3 if kind == "textile" else 4
				for k in n:
					var fm: Material = _pick(M.textiles) if kind == "textile" else M.paper
					_pb(fm, along_x, w - 0.03, hgt / n - 0.005, dd * 0.8, ix, y + (k + 0.5) * hgt / n, iz)
			"bread":
				sp(M.bread if rng.randf() < 0.6 else M.bread_dark, 0.07, ix, y + 0.05, iz, 6)
		u += w + (0.012 if typ != "shoe" else 0.0)
	# shelf-edge price strip
	_pb(M.price if kind == "market" or kind == "drinks" else M.price_w, along_x, run - 0.04, 0.035, 0.01, cx, y - 0.005, cz + (0.0 if not along_x else d * 0.5))

func _goods_or_stock(goods: Material, along_x: bool, cx: float, cz: float, run: float, y: float, lh: float, d: float, gsx: float, gsz: float) -> void:
	var gid := goods.get_instance_id()
	if M.has("stock") and M.stock.has(gid):
		var kd: String = M.stock[gid]
		# front row is modelled, stock behind it is a darker block
		_stock(kd, along_x, cx, cz, run, y, lh, d)
	else:
		bx(goods, gsx, lh * 0.75, gsz, cx, y + lh * 0.37, cz)

# --------------------------------------------------------- furniture ----
## Shelving along the back wall (facing the street).
func _shelf_back(x: float, w: float, h: float, levels: int, frame: Material, goods: Material, depth := 0.45) -> void:
	var z := -DEPTH + 0.12 + depth * 0.5
	bx(frame, w, h, 0.03, x, h * 0.5, -DEPTH + 0.12)
	var lh := h / levels
	for i in levels:
		var y := 0.12 + i * lh
		bx(frame, w, 0.03, depth, x, y, z)
		if M.stock.has(goods.get_instance_id()):
			_stock(M.stock[goods.get_instance_id()], true, x, z + depth * 0.15, w - 0.04, y + 0.015, lh * 0.9, depth * 0.7)
		else:
			bx(goods, w - 0.04, lh * 0.75, depth * 0.8, x, y + lh * 0.4, z)
	for e in [-1.0, 1.0]:
		bx(frame, 0.04, h, depth, x + e * w * 0.5, h * 0.5, z)

## Shelving against a side wall (s = -1 left, +1 right), running in depth.
func _shelf_side(iw: float, s: float, z0: float, z1: float, h: float, levels: int, frame: Material, goods: Material, depth := 0.4) -> void:
	var L := absf(z1 - z0)
	var zc := (z0 + z1) * 0.5
	var x := s * (iw * 0.5 + 0.3 - depth * 0.5)
	var lh := h / levels
	for i in levels:
		var y := 0.12 + i * lh
		bx(frame, depth, 0.03, L, x, y, zc)
		if M.stock.has(goods.get_instance_id()):
			_stock(M.stock[goods.get_instance_id()], false, x - s * depth * 0.12, zc, L - 0.04, y + 0.015, lh * 0.9, depth * 0.7)
		else:
			bx(goods, depth * 0.8, lh * 0.75, L - 0.04, x, y + lh * 0.4, zc)
	bx(frame, 0.03, h, L, x + s * depth * 0.5, h * 0.5, zc)

func _counter(x: float, z: float, w: float, d: float, body: Material, top: Material, h := 1.0) -> void:
	bx(body, w, h, d, x, h * 0.5, z, VIS, false)
	bx(top, w + 0.05, 0.04, d + 0.05, x, h + 0.02, z)

func _chair(x: float, z: float, face: float, mat: Material, vis := VIS) -> void:
	# face: +1 seat back away from street, -1 toward
	bx(mat, 0.42, 0.04, 0.42, x, 0.45, z, vis)
	bx(mat, 0.42, 0.45, 0.04, x, 0.7, z - face * 0.2, vis)
	for ex in [-0.18, 0.18]:
		for ez in [-0.18, 0.18]:
			bx(M.dark, 0.03, 0.45, 0.03, x + ex, 0.225, z + ez, vis)

func _table(x: float, z: float, top: Material, round_top := false, chairs := 2, chair_mat: Material = null, vis := VIS) -> void:
	var cm: Material = chair_mat if chair_mat != null else M.wood
	if round_top:
		cy(top, 0.4, 0.4, 0.04, x, 0.76, z, 14, vis)
	else:
		bx(top, 0.75, 0.04, 0.75, x, 0.76, z, vis)
	cy(M.dark, 0.035, 0.035, 0.74, x, 0.37, z, 6, vis)
	cy(M.dark, 0.22, 0.25, 0.03, x, 0.015, z, 10, vis)
	if chairs >= 1:
		_chair(x, z - 0.6, -1.0, cm, vis)
	if chairs >= 2:
		_chair(x, z + 0.6, 1.0, cm, vis)
	if chairs >= 3:
		_chair(x - 0.62, z, 0.0, cm, vis)

func _mannequin(x: float, z: float, body: Material, dress: Material, gown := false) -> void:
	cy(M.chrome, 0.15, 0.18, 0.03, x, 0.02, z, 12)
	if gown:
		cy(dress, 0.12, 0.42, 1.15, x, 0.6, z, 12)
	else:
		cy(dress, 0.11, 0.12, 0.85, x - 0.07, 0.45, z, 8)
		cy(dress, 0.11, 0.12, 0.85, x + 0.07, 0.45, z, 8)
	cy(dress, 0.2, 0.15, 0.6, x, 1.2, z, 10)
	cy(body, 0.05, 0.05, 0.12, x, 1.56, z, 6)
	sp(body, 0.11, x, 1.72, z)
	cy(dress, 0.04, 0.045, 0.55, x - 0.25, 1.2, z, 6)
	cy(dress, 0.04, 0.045, 0.55, x + 0.25, 1.2, z, 6)

## Clothes rail with garments hanging (garments face the street).
func _rack(x: float, z: float, w: float, cols: Array) -> void:
	cy(M.chrome, 0.015, 0.015, w, x, 1.55, z, 6, VIS, false, Basis(Vector3.BACK, PI * 0.5))
	for e in [-1.0, 1.0]:
		cy(M.chrome, 0.015, 0.015, 1.55, x + e * w * 0.5, 0.78, z, 6)
	var n := int(w / 0.09)
	for i in n:
		var m: Material = cols[rng.randi() % cols.size()]
		bx(m, 0.04, rng.randf_range(0.7, 1.05), 0.48, x - w * 0.5 + (i + 0.5) * w / n, 1.05, z)

func _screen(x: float, y: float, z: float, w: float, h: float, mat: Material) -> void:
	bx(M.black, w + 0.04, h + 0.04, 0.04, x, y, z)
	bx(mat, w, h, 0.01, x, y, z + 0.025)

func _fridge(x: float, z: float, w: float, body: Material, goods: Material) -> void:
	bx(body, w, 2.0, 0.65, x, 1.0, z)
	if M.stock.has(goods.get_instance_id()):
		bx(M.fridge_glow, w - 0.12, 1.6, 0.02, x, 1.05, z - 0.25)
		for lv in 4:
			bx(M.chrome, w - 0.12, 0.015, 0.5, x, 0.3 + lv * 0.4, z)
			_stock("drinks", true, x, z + 0.18, w - 0.14, 0.31 + lv * 0.4, 0.36, 0.3)
	else:
		bx(goods, w - 0.12, 1.6, 0.05, x, 1.05, z + 0.31)
	bx(M.glass_case, w - 0.08, 1.75, 0.02, x, 1.05, z + 0.335)
	bx(M.fridge_glow, w - 0.12, 0.05, 0.03, x, 1.88, z + 0.3)

func _crate_fruit(x: float, z: float, tilt := 0.35) -> void:
	var fm: Material = _pick(M.fruits)
	bxt(M.crate, 0.55, 0.22, 0.38, x, 0.55, z, tilt)
	for i in 4:
		for k in 2:
			sp(fm, 0.06, x - 0.2 + i * 0.13, 0.7 + k * 0.06 - (k * 0.13) * sin(tilt), z - 0.08 + k * 0.13, 6, VIS_OUT)

func _plant(x: float, z: float, s := 1.0) -> void:
	cy(M.plastic_white if rng.randf() < 0.5 else M.wood_dark, 0.18 * s, 0.14 * s, 0.4 * s, x, 0.2 * s, z, 10, VIS_OUT, true)
	sp(M.leaf, 0.32 * s, x, 0.75 * s, z, 8, VIS_OUT)

# --------------------------------------------------------- interiors ----
func _i_pharmacy(iw: float, uw: float) -> void:
	_shelf_back(0, iw, 2.6, 6, M.white, M.g_pharma)
	_shelf_side(iw, -1, -DEPTH + 0.6, -1.0, 2.4, 6, M.white, M.g_pharma)
	_shelf_side(iw, 1, -DEPTH + 0.6, -1.4, 2.4, 6, M.white, M.g_pharma)
	var cm: Material = _pick([M.plastic_green, M.white, M.plastic_blue])
	_counter(0, -DEPTH + 1.6, iw * 0.6, 0.6, cm, M.white)
	bx(M.dark, 0.35, 0.28, 0.05, -iw * 0.15, 1.18, -DEPTH + 1.6)   # register
	bx(M.plastic_white, 0.5, 1.2, 0.4, iw * 0.35, 0.6, -0.9)        # promo stand
	bx(M.g_pharma, 0.48, 0.9, 0.42, iw * 0.35, 0.7, -0.9)
	# green cross, the universal pharmacy beacon
	var x := uw * 0.5 - 0.16
	bx(M.steel, 0.06, 0.06, 0.45, x, 3.0, 0.25, VIS_OUT)
	bx(M.green_cross, 0.08, 0.72, 0.24, x, 3.0, 0.65, 160.0, true)
	bx(M.green_cross, 0.08, 0.24, 0.72, x, 3.0, 0.65, 160.0, true)
	# scale for weighing
	bx(M.plastic_blue, 0.4, 0.08, 0.35, -iw * 0.35, 0.04, -0.7)
	bx(M.plastic_blue, 0.1, 1.3, 0.1, -iw * 0.35, 0.7, -0.85)

func _i_ahwa(iw: float, uw: float) -> void:
	# counter with tea/coffee station at the back
	var z := -DEPTH + 0.55
	_counter(-iw * 0.15, z, iw * 0.6, 0.55, _pick([M.wood, M.tile_walls[1], M.steel, M.wood_dark]), M.white)
	bx(M.copper, 0.5, 0.3, 0.35, -iw * 0.3, 1.2, z)                  # boiler
	cy(M.steel, 0.15, 0.15, 0.6, -iw * 0.05, 1.32, z, 12)            # samovar
	_shelf_back(iw * 0.3, iw * 0.35, 2.2, 4, M.wood_dark, M.g_bottles, 0.3)
	_screen(-iw * 0.2, 2.5, -DEPTH + 0.17, 1.2, 0.68, M.screen_blue)   # football on the TV
	var chair_m: Material = _pick([M.wood, M.wood_light, M.plastic_white, M.plastic_red])
	var top: Material = _pick([M.white, M.wood, M.steel])
	var round_t := rng.randf() < 0.4
	for i in maxi(int(iw / 1.6), 1):
		_table(-iw * 0.5 + 0.8 + i * 1.6, -1.5, top, round_t, 2, chair_m)
	# pavement seating: the ahwa lives outside
	var nt := maxi(int((uw - 1.0) / 1.7), 1)
	for i in nt:
		var tx := -uw * 0.5 + 1.0 + i * 1.7
		_table(tx, 1.3, top, round_t, 3 if i % 2 == 0 else 2, chair_m, VIS_OUT)
		if rng.randf() < 0.55:   # shisha
			cy(_pick([M.glass_case, M.brass, M.plastic_blue]), 0.08, 0.13, 0.32, tx + 0.45, 0.16, 1.55, 10, VIS_OUT)
			cy(M.brass, 0.02, 0.025, 0.45, tx + 0.45, 0.55, 1.55, 6, VIS_OUT)
			cy(M.coal, 0.07, 0.05, 0.06, tx + 0.45, 0.8, 1.55, 8, VIS_OUT)
	# backgammon on one table
	bx(M.wood_light, 0.45, 0.04, 0.3, -uw * 0.5 + 1.0, 0.8, 1.3, VIS)

func _i_resto(iw: float, uw: float, tag: String) -> void:
	var cloth: Material = _pick([M.cloth_check, M.white, M.cloth_red, M.wood])
	var chair_m: Material = _pick([M.wood_dark, M.wood, M.leather, M.plastic_white])
	var nt := maxi(int(iw / 1.6), 1)
	for i in nt:
		_table(-iw * 0.5 + 0.8 + i * (iw - 1.6) / maxf(nt - 1, 1), -1.3, cloth, false, 2, chair_m)
	_counter(iw * 0.2, -DEPTH + 0.6, iw * 0.55, 0.55, _pick([M.wood_dark, M.steel, M.tile_walls[0]]), M.steel)
	bx(M.dark, 0.35, 0.3, 0.3, iw * 0.35, 1.2, -DEPTH + 0.6)
	# menu boards above the counter
	_screen(iw * 0.2, 2.6, -DEPTH + 0.17, minf(iw * 0.55, 2.4), 0.7, M.menu_board)
	# decorations by kind
	if "bahari" in tag or "gomrok" in tag or "alexandrina" in tag or "korba" in tag:
		# fish display on crushed ice
		bx(M.steel, 1.2, 0.85, 0.6, -iw * 0.3, 0.42, -0.75)
		bx(M.white, 1.1, 0.05, 0.5, -iw * 0.3, 0.88, -0.75)
		for k in 6:
			bx(M.steel, 0.32, 0.06, 0.1, -iw * 0.3 - 0.4 + (k % 3) * 0.4, 0.94, -0.85 + (k / 3) * 0.22)
	elif "feteer" in tag:
		cy(M.oven_glow, 0.45, 0.5, 0.1, -iw * 0.3, 1.0, -0.9, 16)
		bx(M.dark, 1.1, 0.95, 0.8, -iw * 0.3, 0.48, -0.9)
	elif "sultan" in tag or "saraya" in tag or "palace" in tag or "andalucia" in tag:
		for i in 3:
			sp(M.pendant, 0.12, -iw * 0.3 + i * iw * 0.3, 2.9, -1.3)
			cy(M.gold, 0.005, 0.005, 0.45, -iw * 0.3 + i * iw * 0.3, 3.18, -1.3, 4)
		bx(M.gold, iw * 0.9, 0.08, 0.02, 0, 2.3, -DEPTH + 0.12)
	else:
		_plant(-iw * 0.5 + 0.3, -0.6, 1.0)
	if rng.randf() < 0.5:
		_table(-uw * 0.5 + 1.2, 1.3, cloth, false, 2, chair_m, VIS_OUT)
		_plant(uw * 0.5 - 0.6, 0.6, 1.2)

func _i_fastfood(iw: float, uw: float, tag: String, open_front: bool) -> void:
	# serving counter right at the opening — you order from the pavement
	var cz := -0.75 if open_front else -1.6
	var body: Material = _pick([M.steel, M.tile_walls[0], M.tile_walls[1], M.wood])
	_counter(0, cz, iw * 0.85, 0.65, body, M.steel, 1.05)
	bx(M.glass_case, iw * 0.8, 0.4, 0.5, 0, 1.28, cz)
	_screen(0, 2.65, -DEPTH + 0.17, minf(iw * 0.8, 3.0), 0.75, M.menu_board)
	_shelf_back(-iw * 0.25, iw * 0.4, 1.2, 2, M.steel, M.g_bottles, 0.35)
	bx(M.steel, iw * 0.6, 0.7, 0.6, iw * 0.15, 2.95, -DEPTH + 0.55)  # extractor hood
	if "shawerma" in tag:
		for k in 2:
			cy(M.meat, 0.16, 0.22, 0.75, -iw * 0.25 + k * 0.6, 1.5, cz - 0.05, 12)
			cy(M.oven_glow, 0.02, 0.02, 0.7, -iw * 0.25 + k * 0.6 - 0.28, 1.5, cz - 0.05, 4)
	elif "pizza" in tag:
		sp(M.bread_dark, 0.7, iw * 0.25, 0.9, -DEPTH + 0.8, 12)
		bx(M.oven_glow, 0.45, 0.25, 0.05, iw * 0.25, 1.0, -DEPTH + 1.5)
	elif "koshary" in tag:
		for k in 4:
			cy(M.steel, 0.22, 0.2, 0.32, -iw * 0.35 + k * iw * 0.23, 1.25, cz, 14)
	elif "foul" in tag or "taameya" in tag:
		cy(M.copper, 0.32, 0.25, 0.55, uw * 0.5 - 0.7, 0.28, 0.6, 14, VIS_OUT, true)  # qedra outside
		cy(M.copper, 0.1, 0.32, 0.2, uw * 0.5 - 0.7, 0.66, 0.6, 14, VIS_OUT)
		cy(M.dark, 0.35, 0.35, 0.12, -iw * 0.25, 1.12, cz, 14)  # frying pan
	elif "burger" in tag or "hotdog" in tag or "tacos" in tag:
		bx(M.dark, 1.0, 0.1, 0.5, -iw * 0.2, 1.12, -DEPTH + 0.7)
		for k in 4:
			_chair(-iw * 0.35 + k * 0.6, cz + 0.6, -1.0, M.plastic_red, VIS_OUT)
	elif "hawawshi" in tag or "feteer" in tag or "liver" in tag or "sandwich" in tag:
		bx(M.oven_glow, 0.9, 0.15, 0.4, -iw * 0.2, 1.15, cz - 0.05)
		for k in 6:
			bx(M.bread, 0.18, 0.05, 0.14, -iw * 0.35 + k * 0.2, 1.1, cz + 0.12)
	# stools for standing customers
	if open_front:
		for k in maxi(int(uw / 1.5), 1):
			cy(_pick([M.plastic_red, M.plastic_blue, M.plastic_white]), 0.17, 0.2, 0.45, -uw * 0.5 + 0.9 + k * 1.4, 0.22, 0.9, 10, VIS_OUT)

func _i_grill(iw: float, uw: float, tag: String) -> void:
	_i_resto(iw, uw, tag)
	if "chicken" in tag:
		# rotisserie oven in the window
		bx(M.steel, 1.2, 1.0, 0.6, iw * 0.25, 1.4, -0.7)
		bx(M.oven_glow, 1.05, 0.8, 0.05, iw * 0.25, 1.4, -0.39)
		for k in 3:
			cy(M.meat, 0.08, 0.08, 0.9, iw * 0.25, 1.15 + k * 0.25, -0.7, 8, VIS, false, Basis(Vector3.BACK, PI * 0.5))
	else:
		# charcoal grill on the pavement, the smell of kofta
		bx(M.dark, 1.5, 0.85, 0.5, uw * 0.5 - 1.2, 0.43, 0.65, VIS_OUT, true)
		bx(M.coal, 1.4, 0.04, 0.42, uw * 0.5 - 1.2, 0.87, 0.65, VIS_OUT)
		for k in 6:
			cy(M.meat, 0.025, 0.025, 0.45, uw * 0.5 - 1.75 + k * 0.22, 0.92, 0.65, 6, VIS_OUT, false, Basis(Vector3.RIGHT, PI * 0.5))

func _i_bakery(iw: float, uw: float) -> void:
	# oven glow at the back and bread on racks
	bx(M.dark, iw * 0.5, 1.8, 1.0, iw * 0.2, 0.9, -DEPTH + 0.6)
	bx(M.oven_glow, iw * 0.35, 0.35, 0.03, iw * 0.2, 0.9, -DEPTH + 1.12)
	_shelf_side(iw, -1, -DEPTH + 0.4, -0.8, 2.1, 5, M.wood, M.g_bread, 0.5)
	_counter(iw * 0.1, -1.2, iw * 0.6, 0.6, M.wood, M.white)
	for k in 8:
		sp(M.bread, 0.09, iw * 0.1 - iw * 0.25 + k * iw * 0.07, 1.06, -1.2, 6)
	# bread trays cooling on a rack outside — typical Egyptian forn
	var rx := uw * 0.5 - 1.0
	for lvl in 4:
		bx(M.wood_light, 1.1, 0.03, 0.55, rx, 0.3 + lvl * 0.35, 0.55, VIS_OUT, true)
		for k in 5:
			cy(M.bread, 0.09, 0.09, 0.025, rx - 0.4 + k * 0.2, 0.33 + lvl * 0.35, 0.55, 8, VIS_OUT)
	for e in [-0.55, 0.55]:
		bx(M.steel, 0.03, 1.4, 0.55, rx + e, 0.7, 0.55, VIS_OUT, true)

func _i_sweets(iw: float, uw: float, tag: String) -> void:
	# chilled display counter full of trays
	_counter(0, -1.4, iw * 0.85, 0.75, _pick([M.white, M.wood_dark, M.leather]), M.steel, 0.9)
	bx(M.g_sweets, iw * 0.8, 0.18, 0.6, 0, 1.02, -1.4)
	bx(M.glass_case, iw * 0.85, 0.42, 0.7, 0, 1.15, -1.4)
	_shelf_back(0, iw, 2.4, 5, M.mirror if rng.randf() < 0.5 else M.wood_dark, M.g_sweets, 0.35)
	if "ice" in tag:
		bx(M.plastic_white, 1.0, 0.9, 0.6, uw * 0.5 - 0.9, 0.45, 0.55, VIS_OUT, true)
		bx(M.g_sweets, 0.9, 0.04, 0.5, uw * 0.5 - 0.9, 0.91, 0.55, VIS_OUT)
	elif "konafa" in tag or "kanafa" in tag or "basbousa" in tag:
		cy(M.copper, 0.45, 0.45, 0.06, -iw * 0.25, 1.05, -0.7, 18)
		cy(M.bread, 0.42, 0.42, 0.04, -iw * 0.25, 1.09, -0.7, 18)
		bx(M.wood, 1.0, 1.0, 0.6, -iw * 0.25, 0.5, -0.7)
	for i in 3:
		sp(M.pendant, 0.1, -iw * 0.3 + i * iw * 0.3, 3.0, -1.4)

func _i_juice(iw: float, uw: float) -> void:
	_counter(0, -0.8, iw * 0.9, 0.6, _pick(M.tile_walls), M.steel, 1.05)
	for k in 3:
		cy(M.steel, 0.1, 0.12, 0.4, -iw * 0.3 + k * iw * 0.3, 1.28, -0.85, 10)
		cy(M.glass_case, 0.08, 0.08, 0.28, -iw * 0.3 + k * iw * 0.3, 1.62, -0.85, 10)
	# sugarcane bundles and fruit
	for k in 10:
		cy(M.bread_dark, 0.025, 0.025, 2.2, -iw * 0.45 + k * 0.05, 1.1, -DEPTH + 0.4, 5)
	_shelf_back(iw * 0.2, iw * 0.55, 2.0, 3, M.steel, M.g_drinks, 0.3)
	# hanging fruit nets above the opening
	for k in maxi(int(uw / 0.5), 2):
		var fm: Material = _pick(M.fruits)
		cy(M.dark, 0.005, 0.005, 0.4, -uw * 0.5 + 0.5 + k * 0.5, 3.0, -0.05, 4)
		for j in 3:
			sp(fm, 0.07, -uw * 0.5 + 0.5 + k * 0.5, 2.7 - j * 0.13, -0.05, 6)
	for k in maxi(int((uw - 2.0) / 0.75), 1):
		_crate_fruit(-uw * 0.5 + 1.0 + k * 0.75, 0.55)

func _i_market(iw: float, uw: float, open_front: bool) -> void:
	_shelf_back(0, iw, 2.5, 6, M.white, M.g_market)
	_fridge(-iw * 0.5 + 0.55, -2.2, 0.9, M.fridge_red if rng.randf() < 0.5 else M.white, M.g_drinks)
	_shelf_side(iw, 1, -DEPTH + 0.6, -1.0, 2.3, 6, M.steel, M.g_market)
	# centre gondola
	bx(M.white, iw * 0.4, 1.5, 0.05, -0.1, 0.75, -2.0)        # gondola spine
	bx(M.white, iw * 0.4, 0.12, 0.62, -0.1, 0.06, -2.0)       # plinth
	for e in [-1.0, 1.0]:
		bx(M.white, 0.04, 1.5, 0.62, -0.1 + e * iw * 0.2, 0.75, -2.0)
	for lv in 4:
		bx(M.white, iw * 0.4, 0.025, 0.62, -0.1, 0.13 + lv * 0.36, -2.0)
		_stock("market", true, -0.1, -1.83, iw * 0.38, 0.145 + lv * 0.36, 0.32, 0.22)
	bx(M.price, iw * 0.4, 0.25, 0.02, -0.1, 1.68, -1.7)   # aisle offer header
	_counter(-iw * 0.25, -0.9, 1.2, 0.6, M.white, M.steel)
	bx(M.g_market, 1.0, 0.5, 0.25, -iw * 0.25, 1.3, -0.95)   # sweets & gum rack
	# pavement display: crates, water packs, soda fridge
	var x := -uw * 0.5 + 0.9
	if rng.randf() < 0.5:
		bx(M.fridge_red if rng.randf() < 0.5 else M.fridge_blue, 0.8, 1.9, 0.65, x, 0.95, 0.5, VIS_OUT, true)
		bx(M.g_drinks, 0.68, 1.5, 0.04, x, 1.0, 0.84, VIS_OUT)
		bx(M.glass_case, 0.72, 1.65, 0.02, x, 1.0, 0.86, VIS_OUT)
		x += 1.0
	for k in maxi(int((uw - 2.5) / 0.7), 1):
		_crate_fruit(x + k * 0.7, 0.55)
	var wx := uw * 0.5 - 0.7
	for lvl in 3:
		for k in 2:
			bx(M.g_drinks, 0.4, 0.3, 0.28, wx - 0.22 + k * 0.44, 0.15 + lvl * 0.3, 0.45, VIS_OUT, true)
	if open_front:
		# chips rack hanging at the entrance
		bx(M.g_market, 0.6, 1.2, 0.06, uw * 0.5 - 0.45, 2.3, -0.2)

func _i_attara(iw: float, uw: float) -> void:
	_shelf_back(0, iw, 2.6, 5, M.wood_dark, M.g_spice)
	_shelf_side(iw, -1, -DEPTH + 0.6, -1.0, 2.4, 5, M.wood, M.g_spice)
	_counter(0.2, -1.6, iw * 0.55, 0.6, M.wood, M.wood_dark)
	bx(M.brass, 0.4, 0.4, 0.35, 0.4, 1.25, -1.6)   # scale
	# open sacks of spices, beans and rice on the pavement
	for k in maxi(int((uw - 1.0) / 0.6), 2):
		var sx := -uw * 0.5 + 0.8 + k * 0.6
		cy(M.sack, 0.24, 0.22, 0.55, sx, 0.28, 0.5, 10, VIS_OUT, true)
		cy(_pick(M.spice), 0.2, 0.2, 0.06, sx, 0.56, 0.5, 10, VIS_OUT)

func _i_fashion(iw: float, uw: float, tag: String) -> void:
	var gown := "wedding" in tag or "abaya" in tag or "galabiya" in tag
	var body: Material = M.mannequin_black if rng.randf() < 0.4 else M.skin
	var dress_list: Array = M.textiles
	if "wedding" in tag:
		dress_list = [M.white, M.paper]
	elif "abaya" in tag:
		dress_list = [M.black, M.leather_black, M.textiles[3]]
	var nm := 2 if iw < 4.0 else 3
	for i in nm:
		_mannequin(-iw * 0.5 + (i + 0.5) * iw / nm, -0.7, body, dress_list[rng.randi() % dress_list.size()], gown)
	_rack(-iw * 0.2, -2.3, iw * 0.45, dress_list)
	_shelf_back(iw * 0.25, iw * 0.4, 2.4, 5, M.wood_light if rng.randf() < 0.5 else M.white, M.g_textile, 0.35)
	_counter(iw * 0.3, -1.7, 1.1, 0.5, M.white, M.wood_dark)
	bx(M.mirror, 0.6, 1.8, 0.03, -iw * 0.5 + 0.05, 1.2, -1.6)
	for i in 3:
		sp(M.pendant, 0.08, -iw * 0.3 + i * iw * 0.3, 3.05, -1.0)
	if "kids" in tag:
		bx(M.plastic_yellow, 0.5, 0.5, 0.5, iw * 0.3, 0.25, -0.8)
		sp(M.plastic_red, 0.2, iw * 0.3, 0.7, -0.8)
	if rng.randf() < 0.4:
		_rack(uw * 0.5 - 1.0, 0.7, 1.2, dress_list)   # sale rail outside

func _i_shoes(iw: float, uw: float) -> void:
	_shelf_back(0, iw, 2.6, 7, M.wood_light if rng.randf() < 0.5 else M.white, M.g_shoes, 0.32)
	_shelf_side(iw, -1, -DEPTH + 0.6, -0.8, 2.4, 7, M.white, M.g_shoes, 0.32)
	bx(M.leather, 1.4, 0.42, 0.45, 0.3, 0.21, -2.0)   # fitting bench
	bx(M.mirror, 0.4, 0.8, 0.03, iw * 0.5 - 0.1, 0.5, -1.4)
	for k in 4:
		bx(M.wood_light, 0.5, 0.03, 0.4, -0.6 + (k % 2) * 0.8, 0.4 + (k / 2) * 0.45, -0.6)
		bx(M.g_shoes, 0.4, 0.12, 0.3, -0.6 + (k % 2) * 0.8, 0.48 + (k / 2) * 0.45, -0.6)

func _i_fabric(iw: float, uw: float) -> void:
	# bolts of fabric stacked on the walls
	for side in [-1.0, 1.0]:
		for lvl in 6:
			for k in 6:
				var m: Material = M.textiles[(lvl * 3 + k + int(side)) % M.textiles.size()]
				cy(m, 0.09, 0.09, 1.2, side * (iw * 0.5 - 0.45), 0.25 + lvl * 0.4, -DEPTH + 0.5 + k * 0.5, 10, VIS, false, Basis(Vector3.BACK, PI * 0.5))
	_counter(0, -1.6, iw * 0.5, 0.8, M.wood, M.wood_light, 0.9)
	for k in 3:
		cy(M.textiles[k * 3], 0.07, 0.07, 1.4, 0, 1.0, -1.8 + k * 0.2, 10, VIS, false, Basis(Vector3.BACK, PI * 0.5))
	_mannequin(-iw * 0.25, -0.6, M.skin, _pick(M.textiles), true)
	# scarves hanging on the pier
	for k in 5:
		bx(_pick(M.textiles), 0.25, 0.9, 0.02, -uw * 0.5 + 0.5 + k * 0.28, 2.3, 0.15)

func _i_tech(iw: float, uw: float, tag: String) -> void:
	# glass display counters with lit phones / gadgets
	for k in 2:
		var x := -iw * 0.25 + k * iw * 0.5
		bx(M.white, iw * 0.4, 0.8, 0.6, x, 0.4, -1.3 - k * 0.6)
		bx(M.g_tech, iw * 0.38, 0.05, 0.5, x, 0.83, -1.3 - k * 0.6)
		bx(M.glass_case, iw * 0.4, 0.3, 0.6, x, 0.97, -1.3 - k * 0.6)
	# wall of accessories / screens
	var n := maxi(int(iw / 0.9), 2)
	for i in n:
		_screen(-iw * 0.5 + (i + 0.5) * iw / n, 2.3, -DEPTH + 0.17, 0.75, 0.45, M.screen_multi if i % 2 == 0 else M.screen_blue)
	_shelf_back(0, iw, 1.6, 3, M.white, M.g_tech, 0.35)
	if "satellite" in tag:
		for k in 2:
			cy(M.white, 0.45, 0.05, 0.12, -uw * 0.5 + 0.9 + k * 1.1, 3.1, 0.2, 14, VIS_OUT, true, Basis(Vector3.RIGHT, PI * 0.5))
	elif "sound" in tag:
		for k in 3:
			bx(M.black, 0.5, 0.9, 0.45, -iw * 0.35 + k * 0.6, 0.45, -0.7)
			cy(M.dark, 0.16, 0.16, 0.02, -iw * 0.35 + k * 0.6, 0.55, -0.47, 14, VIS, false, Basis(Vector3.RIGHT, PI * 0.5))
	elif "print" in tag:
		bx(M.white, 1.2, 1.1, 0.7, -iw * 0.25, 0.55, -0.9)
	elif "repair" in tag or "mobile" in tag:
		bx(M.wood_light, iw * 0.5, 0.05, 0.6, iw * 0.15, 0.85, -0.8)
		bx(M.light_cool, 0.3, 0.05, 0.3, iw * 0.15, 1.35, -0.8)
		_chair(iw * 0.15, -0.3, -1.0, M.leather_black)
	# promo flags
	bx(M.neon_cyan if rng.randf() < 0.5 else M.plastic_red, 0.04, 2.6, 0.04, uw * 0.5 - 0.5, 1.3, 0.9, VIS_OUT)
	bx(M.plastic_red if rng.randf() < 0.5 else M.plastic_blue, 0.02, 1.3, 0.5, uw * 0.5 - 0.5, 1.9, 1.15, VIS_OUT, true)

func _i_gaming(iw: float, uw: float) -> void:
	bx(M.neon_pink, iw, 0.04, 0.04, 0, 3.3, -DEPTH + 0.15)
	bx(M.neon_cyan, 0.04, 0.04, DEPTH - 0.4, -iw * 0.5 + 0.05, 3.3, -DEPTH * 0.5)
	bx(M.neon_cyan, 0.04, 0.04, DEPTH - 0.4, iw * 0.5 - 0.05, 3.3, -DEPTH * 0.5)
	var n := maxi(int(iw / 1.1), 2)
	for i in n:
		var x := -iw * 0.5 + (i + 0.5) * iw / n
		bx(M.dark, 0.9, 0.05, 0.6, x, 0.76, -DEPTH + 0.55)
		_screen(x, 1.15, -DEPTH + 0.4, 0.62, 0.36, M.screen_multi)
		bx(M.leather_black, 0.55, 0.08, 0.55, x, 0.5, -DEPTH + 1.3)
		bx(M.plastic_red if i % 2 == 0 else M.leather_black, 0.55, 0.85, 0.08, x, 0.95, -DEPTH + 1.6)
	# big screen + sofa for PlayStation matches
	_screen(0, 2.4, -DEPTH + 0.17, 1.6, 0.9, M.screen_blue)
	bx(M.leather, iw * 0.6, 0.45, 0.7, 0, 0.23, -0.9)
	bx(M.leather, iw * 0.6, 0.5, 0.15, 0, 0.6, -0.6)

func _i_barber(iw: float, uw: float) -> void:
	var n := maxi(int(iw / 1.3), 1)
	for i in n:
		var x := -iw * 0.5 + (i + 0.5) * iw / n
		bx(M.mirror, 0.9, 1.1, 0.03, x, 1.6, -DEPTH + 0.13)
		bx(M.light_warm, 0.9, 0.04, 0.04, x, 2.2, -DEPTH + 0.16)
		bx(M.wood_dark, 1.0, 0.08, 0.35, x, 0.95, -DEPTH + 0.3)
		bx(M.g_bottles, 0.8, 0.2, 0.2, x, 1.08, -DEPTH + 0.25)
		# barber chair
		cy(M.chrome, 0.25, 0.28, 0.08, x, 0.04, -DEPTH + 1.3, 12)
		cy(M.chrome, 0.06, 0.06, 0.4, x, 0.28, -DEPTH + 1.3, 8)
		bx(_pick([M.leather, M.leather_black]), 0.6, 0.18, 0.6, x, 0.55, -DEPTH + 1.3)
		bx(M.leather_black, 0.6, 0.7, 0.12, x, 0.95, -DEPTH + 1.6)
	# waiting bench
	bx(M.leather_black, iw * 0.6, 0.45, 0.45, 0, 0.23, -0.7)
	# the barber pole
	var px := uw * 0.5 - 0.16
	var cols := [M.plastic_red, M.white, M.plastic_blue]
	for k in 9:
		cy(cols[k % 3], 0.08, 0.08, 0.1, px, 1.9 + k * 0.1, 0.32, 10, VIS_OUT)
	sp(M.chrome, 0.1, px, 2.85, 0.32)
	sp(M.chrome, 0.1, px, 1.82, 0.32)

func _i_salon(iw: float, uw: float) -> void:
	var n := maxi(int(iw / 1.4), 1)
	for i in n:
		var x := -iw * 0.5 + (i + 0.5) * iw / n
		cy(M.mirror, 0.4, 0.4, 0.03, x, 1.6, -DEPTH + 0.14, 18, VIS, false, Basis(Vector3.RIGHT, PI * 0.5))
		cy(M.gold, 0.43, 0.43, 0.02, x, 1.6, -DEPTH + 0.125, 18, VIS, false, Basis(Vector3.RIGHT, PI * 0.5))
		bx(M.white, 0.6, 0.5, 0.6, x, 0.25, -DEPTH + 1.2)
		bx(M.plastic_white, 0.6, 0.7, 0.1, x, 0.75, -DEPTH + 1.5)
	# hair dryer hoods / nail tables
	sp(M.chrome, 0.28, -iw * 0.3, 1.5, -1.0, 12)
	bx(M.white, 0.5, 0.45, 0.5, -iw * 0.3, 0.23, -0.9)
	_counter(iw * 0.3, -0.9, 0.9, 0.5, M.white, M.gold)
	bx(M.g_bottles, 0.8, 0.3, 0.2, iw * 0.3, 1.2, -0.95)
	_plant(-iw * 0.5 + 0.3, -0.5, 0.9)
	bx(M.neon_pink, iw * 0.7, 0.04, 0.03, 0, 2.9, -DEPTH + 0.15)
	_plant(uw * 0.5 - 0.6, 0.5, 1.1)

func _i_gym(iw: float, uw: float) -> void:
	bx(M.plastic_red, iw, 0.2, 0.02, 0, 2.6, -DEPTH + 0.12)
	bx(M.mirror, iw * 0.9, 1.6, 0.02, 0, 1.4, -DEPTH + 0.13)
	# dumbbell rack
	bx(M.dark, iw * 0.6, 0.06, 0.4, 0, 0.6, -DEPTH + 0.5)
	for k in 8:
		cy(M.rubber, 0.08 + (k % 4) * 0.015, 0.08 + (k % 4) * 0.015, 0.35, -iw * 0.27 + k * iw * 0.075, 0.7, -DEPTH + 0.5, 10, VIS, false, Basis(Vector3.FORWARD, PI * 0.5))
	# bench press + plates
	bx(M.leather_black, 0.3, 0.45, 1.2, -iw * 0.25, 0.23, -1.6)
	cy(M.chrome, 0.015, 0.015, 1.8, -iw * 0.25, 1.05, -1.9, 6, VIS, false, Basis(Vector3.BACK, PI * 0.5))
	for e in [-0.8, 0.8]:
		cy(M.rubber, 0.22, 0.22, 0.05, -iw * 0.25 + e, 1.05, -1.9, 14, VIS, false, Basis(Vector3.BACK, PI * 0.5))
	# treadmills by the window
	for k in mini(maxi(int(iw / 1.4), 1), 3):
		var x := iw * 0.15 + k * 1.0 - 0.5
		bx(M.dark, 0.7, 0.2, 1.5, x, 0.1, -1.0)
		bx(M.dark, 0.7, 0.08, 0.06, x, 1.2, -1.75)
		bx(M.screen_blue, 0.3, 0.2, 0.02, x, 1.3, -1.72)

func _i_jewel(iw: float, uw: float, tag: String) -> void:
	for k in 3:
		var x := -iw * 0.3 + k * iw * 0.3
		bx(M.wood_dark if rng.randf() < 0.5 else M.white, iw * 0.25, 0.85, 0.55, x, 0.43, -1.2)
		bx(M.g_jewel, iw * 0.23, 0.04, 0.45, x, 0.88, -1.2)
		bx(M.glass_case, iw * 0.25, 0.3, 0.55, x, 1.02, -1.2)
	_shelf_back(0, iw, 2.4, 4, M.mirror, M.g_jewel, 0.25)
	for i in 4:
		bx(M.light_cool, 0.12, 0.03, 0.12, -iw * 0.4 + i * iw * 0.27, 3.38, -1.2)
	if "optical" in tag:
		for k in 6:
			bx(M.g_tools, 0.4, 0.03, 0.2, -iw * 0.5 + 0.4, 1.0 + k * 0.25, -2.0)
	elif "watches" in tag:
		cy(M.gold, 0.4, 0.4, 0.05, 0, 2.7, -DEPTH + 0.15, 20, VIS, false, Basis(Vector3.RIGHT, PI * 0.5))
	# guard chair at the door
	_chair(-iw * 0.5 + 0.4, -0.6, -1.0, M.leather_black)

func _i_perfume(iw: float, uw: float) -> void:
	_shelf_back(0, iw, 2.6, 7, M.mirror, M.g_bottles, 0.3)
	_shelf_side(iw, -1, -DEPTH + 0.6, -0.8, 2.4, 7, M.gold, M.g_bottles, 0.3)
	_counter(iw * 0.15, -1.5, iw * 0.5, 0.55, M.wood_dark, M.gold)
	for k in 5:
		cy(M.glass_case, 0.06, 0.08, 0.28, iw * 0.15 - 0.6 + k * 0.3, 1.18, -1.5, 8)
	for i in 3:
		sp(M.pendant, 0.12, -iw * 0.3 + i * iw * 0.3, 2.95, -1.5)
	# brass incense burner outside
	cy(M.brass, 0.15, 0.1, 0.5, uw * 0.5 - 0.6, 0.25, 0.5, 10, VIS_OUT, true)

func _i_books(iw: float, uw: float, tag: String) -> void:
	_shelf_back(0, iw, 2.8, 7, M.wood_dark, M.g_books, 0.32)
	_shelf_side(iw, -1, -DEPTH + 0.6, -0.8, 2.6, 7, M.wood_dark, M.g_books, 0.32)
	_shelf_side(iw, 1, -DEPTH + 0.6, -1.2, 2.6, 7, M.wood_dark, M.g_books, 0.32)
	bx(M.wood, 1.4, 0.85, 0.8, 0, 0.43, -1.6)
	bx(M.g_books, 1.3, 0.12, 0.7, 0, 0.92, -1.6)
	if "print" in tag:
		bx(M.white, 1.1, 1.0, 0.7, iw * 0.25, 0.5, -0.8)
	# newspaper & book stand on the pavement
	bx(M.wood, 1.4, 0.75, 0.7, -uw * 0.5 + 1.2, 0.38, 0.6, VIS_OUT, true)
	bxt(M.g_paper if "stationary" in tag else M.g_books, 1.3, 0.12, 0.6, -uw * 0.5 + 1.2, 0.8, 0.6, 0.3)

func _i_laundry(iw: float, uw: float) -> void:
	# clothes on hangers along the ceiling rail
	cy(M.chrome, 0.015, 0.015, iw, 0, 2.7, -DEPTH + 0.8, 6, VIS, false, Basis(Vector3.BACK, PI * 0.5))
	var n := int(iw / 0.12)
	for i in n:
		bx(M.textiles[rng.randi() % M.textiles.size()], 0.05, rng.randf_range(0.6, 1.1), 0.5, -iw * 0.5 + (i + 0.5) * iw / n, 2.2, -DEPTH + 0.8)
	bx(M.paper, iw * 0.95, 0.05, 0.02, 0, 2.15, -DEPTH + 1.06)   # dry cleaning covers
	# ironing counter with an iron and steam
	_counter(0, -1.5, iw * 0.7, 0.8, M.white, M.textiles[2], 0.9)
	bx(M.steel, 0.25, 0.12, 0.12, 0.2, 0.98, -1.5)
	for k in 2:
		bx(M.white, 0.6, 0.85, 0.6, iw * 0.5 - 0.4 - k * 0.65, 0.43, -0.7)
		cy(M.dark, 0.2, 0.2, 0.02, iw * 0.5 - 0.4 - k * 0.65, 0.5, -0.39, 14, VIS, false, Basis(Vector3.RIGHT, PI * 0.5))

func _i_tailor(iw: float, uw: float) -> void:
	for k in 2:
		var x := -iw * 0.25 + k * iw * 0.5
		bx(M.wood, 1.1, 0.75, 0.55, x, 0.38, -1.8)
		bx(M.dark, 0.4, 0.3, 0.18, x, 0.92, -1.8)   # sewing machine
		_chair(x, -1.3, -1.0, M.wood)
	_mannequin(-iw * 0.35, -0.6, M.skin, _pick(M.textiles))
	_mannequin(iw * 0.35, -0.6, M.mannequin_black, _pick(M.textiles))
	_rack(0, -DEPTH + 0.5, iw * 0.8, M.textiles)
	bx(M.paper, 0.5, 0.7, 0.02, iw * 0.4, 2.3, -DEPTH + 0.12)   # patterns pinned to the wall

func _i_auto(iw: float, uw: float, tag: String) -> void:
	bx(M.g_tools, iw * 0.8, 1.5, 0.03, 0, 1.6, -DEPTH + 0.12)   # pegboard
	bx(M.steel, iw * 0.6, 0.9, 0.6, -iw * 0.15, 0.45, -DEPTH + 0.5)
	bx(M.plastic_red, 0.7, 1.0, 0.5, iw * 0.35, 0.5, -DEPTH + 0.5)   # tool chest
	if "tires" in tag or "mechanic" in tag or "garage" in tag:
		# tire stacks on the pavement
		for k in 3:
			for lvl in 4 - k:
				cy(M.rubber, 0.32, 0.32, 0.2, -uw * 0.5 + 0.9 + k * 0.75, 0.1 + lvl * 0.21, 0.6, 14, VIS_OUT, true)
		cy(M.rubber, 0.33, 0.33, 0.22, uw * 0.5 - 0.8, 0.33, 0.25, 14, VIS_OUT, true, Basis(Vector3.BACK, PI * 0.5) * Basis(Vector3.UP, 0.3))
		# oil stain and jack
		bx(M.black, 1.5, 0.005, 1.0, 0, 0.055, -1.5)
		bx(M.plastic_red, 0.3, 0.15, 0.8, 0.4, 0.08, -1.2)
	if "hardware" in tag:
		_shelf_side(iw, -1, -DEPTH + 0.6, -0.8, 2.5, 6, M.steel, M.g_tools)
		for k in 6:
			cy(_pick([M.plastic_white, M.steel, M.plastic_green]), 0.03, 0.03, 2.4, -uw * 0.5 + 0.6 + k * 0.08, 1.15, 0.25, 6, VIS_OUT, false, Basis(Vector3.RIGHT, -0.12))
		bx(M.steel, 0.45, 2.2, 0.06, uw * 0.5 - 0.7, 1.1, 0.25, VIS_OUT, true)   # ladder
	for k in 4:
		cy(_pick([M.plastic_yellow, M.plastic_blue, M.plastic_red]), 0.1, 0.1, 0.32, iw * 0.2 + k * 0.22, 0.16, -1.0, 10)

func _i_flowers(iw: float, uw: float) -> void:
	for side in [-1.0, 1.0]:
		for lvl in 3:
			bx(M.wood, 0.5, 0.04, DEPTH - 1.2, side * (iw * 0.5 - 0.25), 0.4 + lvl * 0.5, -DEPTH * 0.5 - 0.3)
			for k in 5:
				sp(_pick(M.flowers), 0.13, side * (iw * 0.5 - 0.25), 0.55 + lvl * 0.5, -DEPTH + 0.8 + k * 0.5, 6)
	_counter(0, -DEPTH + 0.7, iw * 0.5, 0.5, M.wood, M.wood_light)
	# buckets of flowers on the pavement
	for k in maxi(int((uw - 0.8) / 0.5), 3):
		var x := -uw * 0.5 + 0.6 + k * 0.5
		var z := 0.4 + (k % 2) * 0.35
		cy(_pick([M.steel, M.plastic_green, M.plastic_white]), 0.16, 0.13, 0.35, x, 0.18, z, 10, VIS_OUT, true)
		for j in 3:
			sp(M.leaf, 0.09, x + (j - 1) * 0.07, 0.45, z, 6, VIS_OUT)
			sp(_pick(M.flowers), 0.08, x + (j - 1) * 0.08, 0.6 + j * 0.05, z, 6, VIS_OUT)
	_plant(uw * 0.5 - 0.5, 1.2, 1.4)

func _i_electric(iw: float, uw: float) -> void:
	# chandeliers and lamps hanging everywhere
	for i in maxi(int(iw / 0.8), 2):
		for k in 3:
			var x := -iw * 0.5 + 0.4 + i * 0.8
			cy(M.dark, 0.005, 0.005, 0.5, x, 3.15, -0.8 - k * 1.1, 4)
			sp(M.pendant, 0.12 + (i + k) % 3 * 0.04, x, 2.8, -0.8 - k * 1.1, 8)
	_shelf_back(0, iw, 2.4, 5, M.white, M.g_tech, 0.35)
	_counter(-iw * 0.2, -1.6, 1.4, 0.55, M.white, M.steel)
	for k in 4:
		cy(_pick([M.plastic_white, M.plastic_yellow]), 0.15, 0.15, 0.6, -uw * 0.5 + 0.7 + k * 0.4, 0.3, 0.45, 10, VIS_OUT, true)   # cable reels

func _i_office(iw: float, uw: float) -> void:
	# real estate / company office: desks, screens, chairs
	var n := maxi(int(iw / 1.6), 1)
	for i in n:
		var x := -iw * 0.5 + (i + 0.5) * iw / n
		bx(M.white, 1.2, 0.04, 0.6, x, 0.76, -DEPTH + 1.2)
		bx(M.dark, 0.04, 0.72, 0.55, x - 0.55, 0.37, -DEPTH + 1.2)
		bx(M.dark, 0.04, 0.72, 0.55, x + 0.55, 0.37, -DEPTH + 1.2)
		_screen(x, 1.05, -DEPTH + 1.05, 0.5, 0.3, M.screen_blue)
		_chair(x, -DEPTH + 1.8, 1.0, M.leather_black)
		_chair(x, -DEPTH + 0.6, -1.0, M.leather_black)
	# wall of listing photos
	for i in maxi(int(iw / 0.6), 2):
		bx(M.screen_multi, 0.45, 0.35, 0.02, -iw * 0.5 + 0.35 + i * 0.6, 2.3, -DEPTH + 0.12)
	_plant(iw * 0.5 - 0.3, -0.6, 1.1)

# ====================================================== empty & lobby ====
func _phone() -> String:
	# Egyptian mobile with one digit missing on purpose (10 digits)
	var pre: String = ["010", "011", "012", "015"][rng.randi() % 4]
	var s := pre
	for i in 7:
		s += str(rng.randi_range(0, 9))
	return "%s %s %s" % [s.substr(0, 4), s.substr(4, 3), s.substr(7, 3)]

func _ar_num(n: int) -> String:
	var d := "٠١٢٣٤٥٦٧٨٩"
	var out := ""
	for ch in str(n):
		out += d[int(ch)]
	return out

func _empty(sl: Dictionary, uw: float) -> void:
	var kind: String = sl.kind
	var frame: Material = _pick(M.frames)
	var shutter: Material = _pick(M.shutters)
	var wall: Material = M.walls[6]
	_shell(uw, wall, M.floor_garage, M.light_neutral, frame)
	var gw := uw - 0.64
	# shutter down, with a padlock at the bottom
	bx(frame, gw, 0.28, 0.32, 0, 3.32, -0.12, VIS_OUT)
	bx(shutter, gw, 3.1, 0.04, 0, 1.6, -0.2, VIS_OUT, true)
	bx(M.steel, gw, 0.06, 0.07, 0, 0.1, -0.17, VIS)
	bx(M.dark, 0.1, 0.12, 0.05, gw * 0.25, 0.18, -0.15, 40.0)
	bx(M.dark, 0.1, 0.12, 0.05, -gw * 0.25, 0.18, -0.15, 40.0)
	# old sign band: empty, faded, or torn
	var band: Material = _pick([M.walls[6], M.walls[1], M.white, M.frames[2], M.dark])
	bx(band, uw - 0.3, 1.0, 0.1, 0, 4.0, 0.03, VIS_OUT, true)
	if kind == "closed_old" or rng.randf() < 0.3:
		# ghost of an old removed sign
		bx(M.walls[13], uw * 0.5, 0.55, 0.01, rng.randf_range(-0.4, 0.4), 4.0, 0.09, VIS)
	match kind:
		"rent", "sale":
			var title := "للإيجار" if kind == "rent" else "للبيع"
			var paper: Material = M.paper if rng.randf() < 0.5 else M.plastic_yellow
			var pw := minf(gw * 0.7, 2.4)
			bx(paper, pw, 1.0, 0.02, 0, 1.75, -0.16, 80.0)
			var l1 := _text(title, 0, 2.0, -0.14, 120, Color(0.75, 0.05, 0.05), Color(0, 0, 0, 0), 80.0)
			l1.double_sided = false
			var l2 := _text(_phone(), 0, 1.5, -0.14, 72, Color(0.05, 0.05, 0.08), Color(0, 0, 0, 0), 50.0)
			l2.double_sided = false
			# a second hand-written banner on the sign band
			var l3 := _text(title + " — " + ("محل" if rng.randf() < 0.6 else "محل بالدور الأرضي"), 0, 4.0, 0.1, 90, Color(0.1, 0.1, 0.12), Color(1, 1, 1, 0.9), 90.0)
			l3.double_sided = false
		_:
			var t: String = _pick(["مغلق", "مغلق للتجديدات", "مغلق", "مغلق مؤقتاً"])
			var l := _text(t, rng.randf_range(-0.3, 0.3), 1.9, -0.17, 110, Color(0.08, 0.08, 0.08) if rng.randf() < 0.5 else Color(0.7, 0.05, 0.05), Color(0, 0, 0, 0), 70.0)
			l.rotation.z = rng.randf_range(-0.06, 0.06)
			if rng.randf() < 0.4:
				bx(M.paper, 0.35, 0.45, 0.01, gw * 0.3, 1.2, -0.17, 40.0)   # old notice
	# dusty doorstep, leaflets
	for k in 3:
		bx(M.paper, 0.18, 0.005, 0.12, rng.randf_range(-gw * 0.4, gw * 0.4), 0.01, rng.randf_range(0.0, 0.5), 30.0)

## v20 — Residential entrance (مدخل عمارة) as built in Cairo / Giza:
## stone or granite surround, a concrete canopy with a downlight, three
## granite steps with nosings up to a recessed vestibule, a double wrought
## iron + glass door with a fan-light transom, brass knobs and rosettes,
## intercom, the blue enamel number plate, brass letters with the building
## name, wall lanterns, plants, the bawab's bench — and a REAL lobby behind
## the glass: checker / marble floor, lift with indicator, staircase with
## a railing, letter boxes and a chandelier.
const LOBBY_NAMES := ["عمارة السلام", "برج النور", "عمارة الشروق", "عمارة الهدى", "برج الأمل", "عمارة الإيمان",
	"عمارة الزهراء", "برج الياسمين", "عمارة الفردوس", "عمارة النصر", "برج الصفا", "عمارة الرحمن", "عمارة المهندسين",
	"برج القاهرة", "عمارة الأطباء", "عمارة النيل", "برج الحرية", "عمارة التوفيق"]

func bxr(mat: Material, sx: float, sy: float, sz: float, lx: float, ly: float, lz: float, roll: float, vis := VIS) -> void:
	var key := "sh_b_%d_%d_0" % [mat.get_instance_id(), int(vis)]
	var b := Basis(Vector3.UP, _yaw) * Basis(Vector3.BACK, roll) * Basis.from_scale(Vector3(sx, sy, sz))
	city._batch(key, city._box_mesh(), mat, Transform3D(b, P(lx, ly, lz)), vis, false)

func _lobby(uw: float) -> void:
	var clad: Material = _pick([M.granite_k, M.marble_b, M.granite_r, M.marble_w, M.stone_l, M.marble_b])
	var trim: Material = _pick([M.granite_k, M.marble_w, M.brass]) if clad != M.granite_k else _pick([M.marble_w, M.brass])
	var ew := minf(uw, 2.6)       # entrance bay
	var ow := ew - 0.6            # clear opening
	var ry := 0.45                # lobby floor, three steps up
	var vz := -1.05               # door line: recessed vestibule
	var oh := 3.15                # opening height
	# ---- wide lobby: solid cladding with stairwell windows either side
	if uw > ew + 0.2:
		var sw := (uw - ew) * 0.5
		var grille: Material = _pick([M.iron, M.bronze, M.iron_green])
		for e in [-1.0, 1.0]:
			bx(clad, sw, GF, 0.3, e * (ew * 0.5 + sw * 0.5), GF * 0.5, -0.15, 0.0, true)
			var x := ew * 0.5 + 0.8
			while x < uw * 0.5 - 0.5:
				bx(M.glass, 0.7, 1.4, 0.02, e * x, 2.0, 0.02, VIS)
				bx(M.dark, 0.66, 1.36, 0.01, e * x, 2.0, -0.02, VIS)
				for k in 5:
					bx(grille, 0.025, 1.4, 0.03, e * x - 0.3 + k * 0.15, 2.0, 0.05, VIS)
				bxr(grille, 0.3, 0.3, 0.02, e * x, 2.0, 0.06, PI * 0.25)
				bx(trim, 0.86, 0.06, 0.12, e * x, 1.27, 0.06, VIS)
				x += 1.9
	# ---- surround: piers, header, lintel trim, plinth
	for e in [-1.0, 1.0]:
		bx(clad, 0.3, GF, 0.42, e * (ew * 0.5 - 0.15), GF * 0.5, -0.09, 0.0, true)
		bx(trim, 0.34, 0.25, 0.46, e * (ew * 0.5 - 0.15), 0.125, -0.07, VIS_OUT, true)
	bx(clad, ew, GF - oh, 0.42, 0, oh + (GF - oh) * 0.5, -0.09, 0.0, true)
	bx(trim, ow + 0.12, 0.1, 0.46, 0, oh + 0.05, -0.07, VIS_OUT, true)
	# concrete / stone canopy with downlights
	bx(clad, ew + 0.4, 0.14, 1.0, 0, oh + 0.3, 0.42, VIS_OUT * 1.3, true)
	bx(trim, ew + 0.44, 0.05, 1.04, 0, oh + 0.39, 0.42, VIS_OUT, true)
	for e in [-0.5, 0.5]:
		cy(M.light_warm, 0.07, 0.07, 0.02, e * ow * 0.6, oh + 0.22, 0.55, 10, VIS_OUT)
	# building name in brass letters + blue enamel number plate
	var nm: String = _pick(LOBBY_NAMES)
	var l := _text(nm, 0, oh + 0.85, 0.15, 64, Color(0.95, 0.78, 0.38), Color(0.12, 0.08, 0.02, 1.0), 60.0)
	l.double_sided = false
	bx(M.white, 0.46, 0.34, 0.03, ew * 0.5 - 0.15, 2.35, 0.13, 60.0)
	bx(M.navy, 0.42, 0.3, 0.03, ew * 0.5 - 0.15, 2.35, 0.14, 60.0)
	var ln := _text(_ar_num(rng.randi_range(2, 98)), ew * 0.5 - 0.15, 2.35, 0.16, 70, Color(1, 1, 1), Color(0, 0, 0, 0), 45.0)
	ln.double_sided = false
	# wall lanterns on both piers
	for e in [-1.0, 1.0]:
		var lx: float = e * (ew * 0.5 - 0.15)
		bx(M.iron, 0.04, 0.04, 0.22, lx, 2.85, 0.2, VIS)
		bx(M.iron, 0.18, 0.03, 0.18, lx, 3.02, 0.32, VIS)
		bx(M.light_warm, 0.14, 0.24, 0.14, lx, 2.87, 0.32, VIS_OUT)
		bx(M.iron, 0.16, 0.03, 0.16, lx, 2.73, 0.32, VIS)
	# intercom panel (with camera + 2 x 6 flat buttons)
	var ix := -(ew * 0.5 - 0.15)
	bx(M.steel, 0.2, 0.42, 0.03, ix, 1.5, 0.13, 40.0)
	bx(M.black, 0.06, 0.06, 0.01, ix, 1.66, 0.15, 30.0)
	for k in 12:
		bx(M.dark, 0.06, 0.025, 0.01, ix - 0.04 + (k % 2) * 0.08, 1.33 + (k / 2) * 0.045, 0.15, 30.0)
	# ---- steps (granite with nosing), up to the vestibule
	var step_m: Material = _pick([M.granite_k, M.granite_r, M.marble_w])
	for k in 3:
		var front := 0.8 - k * 0.3
		var sw2 := ew + 0.2 if k == 0 else ow + 0.02
		var dpt := front - vz
		bx(step_m, sw2, 0.15, dpt, 0, 0.075 + k * 0.15, front - dpt * 0.5, VIS_OUT, true)
		bx(M.steel if step_m != M.marble_w else M.granite_k, sw2, 0.02, 0.04, 0, 0.14 + k * 0.15, front - 0.02, VIS)
	# vestibule: marble walls & ceiling
	for e in [-1.0, 1.0]:
		bx(M.marble_w if clad != M.marble_w else M.marble_b, 0.05, oh - ry, -vz + 0.1, e * (ow * 0.5 - 0.02), ry + (oh - ry) * 0.5, vz * 0.5 + 0.05, VIS, false)
	bx(M.ceil, ow, 0.05, -vz, 0, oh - 0.02, vz * 0.5, VIS)
	bx(M.light_warm, 0.3, 0.02, 0.3, 0, oh - 0.05, vz * 0.5, VIS)
	# potted plants on the top step
	for e in [-1.0, 1.0]:
		if rng.randf() < 0.7:
			cy(_pick([M.marble_w, M.wood_dark, M.copper]), 0.17, 0.13, 0.42, e * (ow * 0.5 - 0.22), ry + 0.21, vz + 0.25, 10, VIS_OUT)
			sp(M.leaf, 0.26, e * (ow * 0.5 - 0.22), ry + 0.68, vz + 0.25, 8, VIS_OUT)
			cy(M.leaf, 0.04, 0.12, 0.6, e * (ow * 0.5 - 0.22), ry + 0.9, vz + 0.25, 5, VIS)
	# ---- the door: double leaf wrought iron over glass + fan-light
	var iron: Material = _pick([M.iron, M.iron, M.iron_green, M.bronze])
	var accent: Material = M.gold if rng.randf() < 0.6 else M.brass
	var dh := 2.55
	var lw := (ow - 0.08) * 0.5
	var dzz := vz
	# frame
	bx(iron, ow, 0.07, 0.1, 0, ry + dh + 0.035, dzz, VIS)
	bx(iron, 0.06, oh - ry, 0.1, -ow * 0.5 + 0.03, ry + (oh - ry) * 0.5, dzz, VIS)
	bx(iron, 0.06, oh - ry, 0.1, ow * 0.5 - 0.03, ry + (oh - ry) * 0.5, dzz, VIS)
	bx(M.glass, ow - 0.1, oh - ry - 0.05, 0.02, 0, ry + (oh - ry) * 0.5, dzz - 0.03, VIS_OUT)
	var wood_door := rng.randf() < 0.22
	for e in [-1.0, 1.0]:
		var cx: float = e * (lw * 0.5 + 0.02)
		if wood_door:
			# heavy carved wooden leaf with a small grilled glass panel
			bx(M.wood_dark, lw, dh, 0.07, cx, ry + dh * 0.5, dzz + 0.02, VIS_OUT, true)
			for k in 2:
				bx(M.wood, lw - 0.16, 0.5, 0.02, cx, ry + 0.45 + k * 0.62, dzz + 0.06, VIS)
			bx(M.glass, lw - 0.2, 0.75, 0.02, cx, ry + 2.0, dzz + 0.055, VIS)
			for k in 3:
				bx(iron, 0.02, 0.75, 0.03, cx - 0.12 + k * 0.12, ry + 2.0, dzz + 0.07, VIS)
		else:
			# stiles & rails
			bx(iron, 0.05, dh, 0.06, cx - e * (lw * 0.5 - 0.025), ry + dh * 0.5, dzz + 0.02, VIS)
			bx(iron, 0.05, dh, 0.06, cx + e * (lw * 0.5 - 0.025), ry + dh * 0.5, dzz + 0.02, VIS)
			for ry2 in [0.03, 0.5, 1.45, 2.05, dh - 0.03]:
				bx(iron, lw, 0.045, 0.06, cx, ry + ry2, dzz + 0.02, VIS)
			# solid kick panel
			bx(iron, lw - 0.06, 0.45, 0.02, cx, ry + 0.27, dzz + 0.01, VIS_OUT)
			# vertical bars with twisted collars
			var nb := 5
			for k in nb:
				var bxp := cx - lw * 0.5 + (k + 0.5) * lw / nb
				bx(iron, 0.018, 1.55, 0.02, bxp, ry + 1.27, dzz + 0.03, VIS)
				sp(accent, 0.022, bxp, ry + 0.98, dzz + 0.04, 6, 30.0)
				sp(accent, 0.022, bxp, ry + 1.75, dzz + 0.04, 6, 30.0)
			# diamond / scroll band
			bxr(iron, 0.2, 0.2, 0.015, cx, ry + 1.25, dzz + 0.035, PI * 0.25)
			bxr(iron, 0.12, 0.12, 0.016, cx, ry + 1.25, dzz + 0.04, PI * 0.25)
			cy(accent, 0.04, 0.04, 0.02, cx, ry + 1.25, dzz + 0.05, 10, 30.0, false, Basis(Vector3.RIGHT, PI * 0.5))
			# top panel: crossed diagonals
			bxr(iron, 0.015, 0.75, 0.015, cx, ry + 2.3, dzz + 0.03, 0.45)
			bxr(iron, 0.015, 0.75, 0.015, cx, ry + 2.3, dzz + 0.03, -0.45)
		# long brass pull handle
		bx(accent, 0.03, 0.55, 0.03, e * 0.09, ry + 1.15, dzz + 0.09, VIS)
		bx(accent, 0.025, 0.025, 0.06, e * 0.09, ry + 0.9, dzz + 0.065, 30.0)
		bx(accent, 0.025, 0.025, 0.06, e * 0.09, ry + 1.4, dzz + 0.065, 30.0)
	# fan-light transom: radiating bars
	var tc := Vector3(0, ry + dh + 0.07, dzz + 0.02)
	for k in 9:
		var a := -PI * 0.5 + (k + 0.5) * PI / 9.0
		var rl := 0.5
		bxr(iron, 0.016, rl, 0.016, sin(a) * rl * 0.5 * 1.6, tc.y + cos(a) * rl * 0.5, tc.z, -a)
	cy(accent, 0.08, 0.08, 0.02, 0, tc.y + 0.02, tc.z + 0.02, 12, 40.0, false, Basis(Vector3.RIGHT, PI * 0.5))
	# ---- the lobby behind the glass
	var fl: Material = _pick([M.lobby_checker, M.lobby_marble, M.lobby_marble])
	var wall: Material = _pick([M.marble_b, M.marble_w, M.walls[1], M.walls[0]])
	var iw := ew - 0.12
	var bz := -DEPTH + 0.05
	bx(fl, iw, ry, -vz - bz, 0, ry * 0.5, (vz + bz) * 0.5, VIS)
	for e in [-1.0, 1.0]:
		bx(wall, 0.06, 3.0, vz - bz, e * (iw * 0.5 - 0.03), ry + 1.5, (vz + bz) * 0.5, VIS)
		bx(M.wood_dark, 0.07, 0.12, vz - bz, e * (iw * 0.5 - 0.05), ry + 0.06, (vz + bz) * 0.5, VIS)   # skirting
	bx(wall, iw, 3.0, 0.06, 0, ry + 1.5, bz, VIS)
	bx(M.ceil, iw, 0.05, vz - bz, 0, ry + 2.95, (vz + bz) * 0.5, VIS)
	# lift on the back wall
	var lx2 := iw * 0.18
	if rng.randf() < 0.4:
		# old Cairo lift: wooden door with a little window + brass frame
		bx(M.brass, 0.95, 2.2, 0.03, lx2, ry + 1.1, bz + 0.04, VIS)
		bx(M.wood_dark, 0.85, 2.1, 0.03, lx2, ry + 1.05, bz + 0.06, VIS)
		bx(M.glass, 0.18, 0.5, 0.01, lx2, ry + 1.45, bz + 0.08, VIS)
		bx(M.brass, 0.03, 0.12, 0.04, lx2 + 0.3, ry + 1.0, bz + 0.09, VIS)
	else:
		bx(M.steel, 1.05, 2.25, 0.03, lx2, ry + 1.12, bz + 0.04, VIS)
		bx(M.chrome, 0.44, 2.1, 0.02, lx2 - 0.225, ry + 1.05, bz + 0.06, VIS)
		bx(M.chrome, 0.44, 2.1, 0.02, lx2 + 0.225, ry + 1.05, bz + 0.06, VIS)
		bx(M.dark, 0.008, 2.1, 0.025, lx2, ry + 1.05, bz + 0.065, VIS)
	bx(M.black, 0.3, 0.12, 0.03, lx2, ry + 2.38, bz + 0.05, VIS)
	bx(M.lift_red, 0.08, 0.07, 0.01, lx2, ry + 2.38, bz + 0.07, VIS)
	bx(M.steel, 0.08, 0.2, 0.02, lx2 + 0.7, ry + 1.15, bz + 0.05, VIS)
	sp(M.lift_red, 0.018, lx2 + 0.7, ry + 1.2, bz + 0.065, 6, 30.0)
	# staircase rising toward the back on the other side, with a railing
	var sx := -iw * 0.5 + 0.45
	for k in 9:
		var zk := -1.7 - k * 0.27
		if zk < bz + 0.2:
			break
		bx(M.marble_w, 0.8, 0.17 * (k + 1), 0.28, sx, ry + 0.085 * (k + 1), zk, VIS)
	bx(M.wood_dark, 0.05, 0.05, 2.4, sx + 0.42, ry + 1.6, -2.75, VIS)
	for k in 8:
		bx(M.iron, 0.02, 0.85, 0.02, sx + 0.42, ry + 0.17 * (k + 1) + 0.45, -1.75 - k * 0.27, VIS)
	# letter boxes on the side wall + bawab's chair
	for k in 6:
		bx(_pick([M.wood, M.steel, M.bronze]) if k == 0 else M.wood, 0.05, 0.2, 0.28, iw * 0.5 - 0.08, ry + 1.2 + (k / 2) * 0.22, -1.6 - (k % 2) * 0.3, VIS)
	_chair(iw * 0.5 - 0.4, -2.5, 0.0, M.wood, VIS)
	# chandelier
	cy(M.gold, 0.005, 0.005, 0.5, 0, ry + 2.7, -2.4, 4, VIS)
	sp(M.pendant, 0.16, 0, ry + 2.4, -2.4, 8, VIS)
	for k in 6:
		var a2 := k * TAU / 6.0
		sp(M.pendant, 0.05, cos(a2) * 0.25, ry + 2.45, -2.4 + sin(a2) * 0.25, 6, VIS)
	bx(M.light_warm, 0.5, 0.02, 0.5, 0, ry + 2.9, -3.3, VIS)
	# ---- outside: the bawab's wooden bench (دكة) beside the door
	if uw > ew + 1.4 and rng.randf() < 0.8:
		var bxp: float = (ew * 0.5 + 0.75) * (1.0 if rng.randf() < 0.5 else -1.0)
		if absf(bxp) + 0.5 < uw * 0.5 + 1.5:
			bx(M.wood, 1.1, 0.06, 0.45, bxp, 0.45, 0.45, VIS_OUT, true)
			bx(M.cushion, 1.05, 0.06, 0.42, bxp, 0.51, 0.45, VIS_OUT)
			bx(M.wood, 1.1, 0.4, 0.05, bxp, 0.75, 0.23, VIS_OUT)
			for ex in [-0.5, 0.5]:
				bx(M.wood_dark, 0.05, 0.45, 0.4, bxp + ex, 0.22, 0.45, VIS)
			cy(M.glass_case, 0.03, 0.025, 0.08, bxp + 0.35, 0.58, 0.5, 8, 30.0)   # glass of tea
			cy(M.copper, 0.1, 0.1, 0.012, bxp + 0.35, 0.54, 0.5, 10, 30.0)
