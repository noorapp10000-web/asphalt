extends Node
## v53/v54 — the microbus LINES.
##  • v54: a NEW line every time the microbus job starts. Lines are built from
##    the real street grid: big downtown loops, L-shaped and U-shaped routes,
##    and runs up into the Sayeda Zeinab district -- each one checked (no
##    poles / buildings / flyover on the way) before it is used. Every line has
##    its own name from the streets it runs on ("خط رمسيس - قصر النيل" ...).
##    Driven on the right-hand lane (shown on the minimap only -- nothing is
##    painted on the real road).
##  • riders wait on the kerb in ones, twos and threes, each group with a
##    bouncing arrow over it. Stop beside them and they walk to the door.
##  • every rider has their own stop; they ask the driver to pull over and
##    get off wherever they want, not only at fixed stations
##  • 3-5 rival microbuses work the same line and race you to the riders:
##    they hurry, change lanes, pull in to the kerb and pick them up first
##    if you are slow -- the shared traffic brain keeps them from hitting
##    anyone.

const People := preload("res://scripts/people.gd")
const STEP := 9.0
const CORNER_R := 9.0
## The v53 line (downtown <-> Sayeda Zeinab) -- kept as the safe fallback.
const LINE_V53 := [Vector2(0, -90), Vector2(0, -370), Vector2(180, -370), Vector2(180, -550), Vector2(270, -550), Vector2(270, -90)]
const NORTH_Z := -280.0          # old city ends here (v48 district north of it)
const GROUPS := 9                # riders waiting on the line at a time
const SEE := 140.0               # people / arrows are built only this close
const SEATS := 14
const MIN_LEN := 850.0
const MAX_LEN := 2500.0
## v48 district: the wide north-south roads that join the old city
const N_COLS := [-270.0, -180.0, 0.0, 180.0, 270.0]
const N_ROWS := [-370.0, -460.0, -550.0]

var main: Node
var city: Node
var corners: Array = LINE_V53.duplicate()
var line_name := ""
var line_name_en := ""
var line_kind := ""
var lines_made := 0
var used := false                    # the current line already ran a job
var path := PackedVector3Array()
var lanes := PackedVector2Array()
var cum := PackedFloat32Array()      # distance along the line at each point
var length := 0.0
var slots: Array = []                # kerb places where riders may wait
var groups: Array = []
var rivals: Array = []
var _rng := RandomNumberGenerator.new()
var _spawn_t := 0.0
var _gid := 0
var _arrow_mesh: Mesh
var _arrow_mat: StandardMaterial3D
var _t := 0.0
var _last_sig := ""

func setup(m: Node) -> void:
	main = m
	city = m.city
	_rng.randomize()
	new_line()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.34
	cone.bottom_radius = 0.0
	cone.height = 0.6
	cone.radial_segments = 4
	cone.rings = 1
	_arrow_mesh = cone
	_arrow_mat = StandardMaterial3D.new()
	_arrow_mat.albedo_color = Color(1.0, 0.82, 0.1)
	_arrow_mat.emission_enabled = true
	_arrow_mat.emission = Color(1.0, 0.7, 0.05)
	_arrow_mat.emission_energy_multiplier = 1.4
	_arrow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

# ------------------------------------------------------- v54: many lines
## Picks a fresh line (different from the last one), checks it can really be
## driven by a microbus, then rebuilds the path + the kerb places on it.
## `force` (tests): use exactly these corners.
func new_line(force: Array = []) -> void:
	for g in groups.duplicate():
		remove_group(g)
	groups.clear()
	var picked: Array = force.duplicate()
	var tries := 0
	while picked.is_empty() and tries < 60:
		tries += 1
		var cand := random_corners()
		if cand.size() < 4:
			continue
		var sig := _sig(cand)
		if sig == _last_sig:
			continue
		corners = cand
		_build_line()
		if length < MIN_LEN or length > MAX_LEN:
			continue
		if not line_ok():
			continue
		picked = cand
	if picked.is_empty():
		picked = LINE_V53.duplicate()
		line_kind = "v53"
	corners = picked
	_last_sig = _sig(picked)
	_build_line()
	_build_slots()
	_name_line()
	lines_made += 1
	print("MICRO LINE #%d %s  kind=%s  len=%.0f m  corners=%d  kerb places=%d  tries=%d" % [lines_made, line_name_en, line_kind, length, corners.size(), slots.size(), tries])

func _sig(c: Array) -> String:
	var a: Array = c.map(func(v): return "%d,%d" % [int(v.x), int(v.y)])
	var b := a.duplicate()
	b.sort()
	return "|".join(b)

func _gx(i: int) -> float:
	return float(city.lines[i])

## Random rectilinear loop on the street grid (corner list, x/z).
func random_corners() -> Array:
	var r := _rng.randf()
	var out: Array = []
	if r < 0.28:
		line_kind = "loop"
		out = _rect_corners()
	elif r < 0.52:
		line_kind = "L"
		out = _l_corners()
	elif r < 0.68:
		line_kind = "U"
		out = _u_corners()
	else:
		line_kind = "north"
		out = _north_corners()
	if out.is_empty():
		return out
	if _rng.randf() < 0.5:
		out.reverse()
	# start anywhere on the loop
	var k := _rng.randi() % out.size()
	return out.slice(k) + out.slice(0, k)

func _span(min_cells: int) -> Array:
	# [i0, i1] with i1 - i0 >= min_cells on the 0..NB grid
	var nb: int = city.NB
	var a := _rng.randi_range(0, nb - min_cells)
	var b := _rng.randi_range(a + min_cells, nb)
	return [a, b]

func _ok_cells(di: int, dj: int) -> bool:
	return di + dj >= 5 and di + dj <= 11

func _rect_corners() -> Array:
	for t in 30:
		var I := _span(1)
		var J := _span(1)
		if not _ok_cells(I[1] - I[0], J[1] - J[0]):
			continue
		return [Vector2(_gx(I[0]), _gx(J[0])), Vector2(_gx(I[1]), _gx(J[0])), Vector2(_gx(I[1]), _gx(J[1])), Vector2(_gx(I[0]), _gx(J[1]))]
	return []

func _mirror(pts: Array) -> Array:
	var mx := _rng.randf() < 0.5
	var mz := _rng.randf() < 0.5
	var out := []
	for p in pts:
		var v: Vector2 = p
		out.append(Vector2(-v.x if mx else v.x, -v.y if mz else v.y))
	return out

## Rectangle with one corner cut in (6 corners, turns both ways).
func _l_corners() -> Array:
	for t in 30:
		var I := _span(2)
		var J := _span(2)
		if not _ok_cells(I[1] - I[0], J[1] - J[0]):
			continue
		var im := _rng.randi_range(I[0] + 1, I[1] - 1)
		var jm := _rng.randi_range(J[0] + 1, J[1] - 1)
		return _mirror([Vector2(_gx(I[0]), _gx(J[0])), Vector2(_gx(I[1]), _gx(J[0])), Vector2(_gx(I[1]), _gx(jm)),
			Vector2(_gx(im), _gx(jm)), Vector2(_gx(im), _gx(J[1])), Vector2(_gx(I[0]), _gx(J[1]))])
	return []

## Rectangle with a bite out of one side (8 corners).
func _u_corners() -> Array:
	for t in 30:
		var I := _span(3)
		var J := _span(2)
		if not _ok_cells(I[1] - I[0], J[1] - J[0]):
			continue
		var ia := _rng.randi_range(I[0] + 1, I[1] - 2)
		var ib := _rng.randi_range(ia + 1, I[1] - 1)
		var jm := _rng.randi_range(J[0] + 1, J[1] - 1)
		var pts := [Vector2(_gx(I[0]), _gx(J[0])), Vector2(_gx(ia), _gx(J[0])), Vector2(_gx(ia), _gx(jm)), Vector2(_gx(ib), _gx(jm)),
			Vector2(_gx(ib), _gx(J[0])), Vector2(_gx(I[1]), _gx(J[0])), Vector2(_gx(I[1]), _gx(J[1])), Vector2(_gx(I[0]), _gx(J[1]))]
		if _rng.randf() < 0.5:
			# bite on an east / west side instead (swap the axes)
			pts = pts.map(func(v): return Vector2(v.y, v.x))
		return _mirror(pts)
	return []

## Up into the Sayeda Zeinab district and back down (never across the
## roundabout / the median of the district axis).
func _north_corners() -> Array:
	var pairs := [[-270.0, -180.0], [-270.0, 0.0], [-180.0, 0.0], [0.0, 180.0], [0.0, 270.0], [180.0, 270.0]]
	var p: Array = pairs[_rng.randi() % pairs.size()]
	var xa: float = p[0]
	var xb: float = p[1]
	var zs: float = [-180.0, -90.0, 0.0, 90.0][_rng.randi() % 4]
	if absf(xa) < 1.0 or absf(xb) < 1.0:
		var xo := xb if absf(xa) < 1.0 else xa
		if absf(xo) > 200.0 and _rng.randf() < 0.65:
			# stepped, like the v53 line: axis -> -370 -> 180 -> deeper -> 270
			var xm := 180.0 * signf(xo)
			var z2: float = [-460.0, -550.0][_rng.randi() % 2]
			return [Vector2(0, zs), Vector2(0, -370), Vector2(xm, -370), Vector2(xm, z2), Vector2(xo, z2), Vector2(xo, zs)]
		return [Vector2(0, zs), Vector2(0, -370), Vector2(xo, -370), Vector2(xo, zs)]
	var zn: float = N_ROWS[_rng.randi() % N_ROWS.size()]
	return [Vector2(xa, zs), Vector2(xa, zn), Vector2(xb, zn), Vector2(xb, zs)]

## The van can really drive it: road under every point (no flyover deck, no
## canal), nothing solid in the lane (poles, kiosks, the roundabout island).
func line_ok() -> bool:
	var space: PhysicsDirectSpaceState3D = city.get_world_3d().direct_space_state
	var sh := BoxShape3D.new()
	sh.size = Vector3(1.0, 0.9, 1.0)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sh
	q.collision_mask = 1
	for i in path.size():
		var p := path[i]
		var gy: float = city.ground_y(p.x, p.z)
		if is_nan(gy) or gy > 1.2 or gy < -1.2:
			return false
		q.transform = Transform3D(Basis(), Vector3(p.x, gy + 1.25, p.z))
		if not space.intersect_shape(q, 1).is_empty():
			return false
	return true

func _street_of(a: Vector2, b: Vector2) -> Array:
	var along_x := absf(b.x - a.x) > absf(b.y - a.y)
	var coord: float = a.y if along_x else a.x
	var in_north := (along_x and coord < NORTH_Z) or (not along_x and maxf(a.y, b.y) < NORTH_Z + 5.0)
	if in_north:
		var V48 = load("res://scripts/egypt_v48.gd")
		var names: Array = V48.STREETS_EW if along_x else V48.STREETS_NS
		var idx := (V48.ZS as Array).find(coord) if along_x else (V48.XS as Array).find(coord)
		if idx >= 0 and idx < names.size():
			return [String(names[idx]).replace("ش. ", ""), "Sayeda Zeinab"]
		return ["السيدة زينب", "Sayeda Zeinab"]
	var li := clampi(int(round(coord / city.PITCH + city.NB * 0.5)), 0, city.NB)
	var n: int = li % city.STREET_NAMES.size()
	return [String(city.STREET_NAMES[n]), String(city.STREET_NAMES_EN[n])]

## "خط <longest street> - <next longest street with another name>"; lines
## that go up into the district end in "السيدة زينب".
func _name_line() -> void:
	var segs := []
	var north := false
	for k in corners.size():
		var a: Vector2 = corners[k]
		var b: Vector2 = corners[(k + 1) % corners.size()]
		if minf(a.y, b.y) < NORTH_Z - 5.0:
			north = true
		segs.append([a.distance_to(b), _street_of(a, b)])
	segs.sort_custom(func(x, y): return float(x[0]) > float(y[0]))
	var s1: Array = segs[0][1]
	if north:
		for sg in segs:
			if String(sg[1][1]) != "Sayeda Zeinab":
				s1 = sg[1]
				break
	var s2: Array = ["السيدة زينب", "Sayeda Zeinab"] if north else ["", ""]
	if not north:
		for sg in segs:
			if String(sg[1][0]) != String(s1[0]):
				s2 = sg[1]
				break
	if String(s1[0]) == String(s2[0]) or String(s2[0]) == "":
		s2 = ["العتبة", "Ataba"] if String(s1[0]) != "العتبة" else ["التحرير", "Tahrir"]
	line_name = "%s - %s" % [s1[0], s2[0]]
	line_name_en = "%s - %s" % [s1[1], s2[1]]

# ------------------------------------------------------------- geometry
func _is_north(p: Vector3) -> bool:
	return p.z < NORTH_Z

## [path offset from the centre line, lane pair, road half width] for a road
## running along `d` through centre-line point `c`.
func _road_at(c: Vector3, d: Vector3) -> Array:
	var along_x := absf(d.x) > 0.5
	if _is_north(c):
		if not along_x and absf(c.x) < 1.0:
			return [5.3, Vector2(-2.0, 1.5), 12.0]       # the 3+3 lane axis
		return [1.8, Vector2.ZERO, 6.0]
	var li := int(round((c.z if along_x else c.x) / city.PITCH + city.NB * 0.5))
	li = clampi(li, 0, city.NB)
	if city.is_avenue(li):
		return [5.3, Vector2(-3.35, 0.45), city.hw(li)]
	return [1.8, Vector2.ZERO, city.hw(li)]

## Offset at a point, blended across the old city / new district seam so
## the lane does not jump sideways.
func _off_at(c: Vector3, d: Vector3) -> float:
	if absf(d.z) > 0.5:
		var dz := c.z - NORTH_Z          # > 0 in the old city
		if absf(dz) < 14.0:
			var old_off: float = _road_at(Vector3(c.x, 0, NORTH_Z + 20.0), d)[0]
			var new_off: float = _road_at(Vector3(c.x, 0, NORTH_Z - 20.0), d)[0]
			return lerpf(new_off, old_off, clampf(0.5 + 0.5 * dz / 14.0, 0.0, 1.0))
	return _road_at(c, d)[0]

const TURN_OFF := 2.2

func _is_right(a: Vector3, b: Vector3) -> bool:
	return (a.x * b.z - a.z * b.x) > 0.3

## Lane offset eased toward the inner lane for 9-27 m around a right turn.
func _turn_off(off: float, t: float, L: float, right_in: bool, right_out: bool) -> float:
	if off <= TURN_OFF:
		return off
	var w := 0.0
	if right_in:
		w = maxf(w, 1.0 - clampf((t - 18.0) / 18.0, 0.0, 1.0))
	if right_out:
		w = maxf(w, 1.0 - clampf((L - t - 18.0) / 18.0, 0.0, 1.0))
	return lerpf(off, TURN_OFF, w)

func _build_line() -> void:
	path = PackedVector3Array()
	lanes = PackedVector2Array()
	var n := corners.size()
	for k in n:
		var a2: Vector2 = corners[k]
		var b2: Vector2 = corners[(k + 1) % n]
		var c2: Vector2 = corners[(k + 2) % n]
		var pa := Vector3(a2.x, 0, a2.y)
		var pb := Vector3(b2.x, 0, b2.y)
		var pn := Vector3(c2.x, 0, c2.y)
		var d := (pb - pa).normalized()
		var right := d.cross(Vector3.UP)
		var L := pa.distance_to(pb)
		var seg0 := lanes.size()
		var t := CORNER_R
		# v53: tight right turns (street <-> avenue) are taken from the inner
		# lane: the long van otherwise clips the kerb / signal pole on the corner
		var d_prev := (pa - Vector3(corners[(k - 1 + n) % n].x, 0, corners[(k - 1 + n) % n].y)).normalized()
		var d_next := (pn - pb).normalized()
		var right_in := _is_right(d_prev, d)
		var right_out := _is_right(d, d_next)
		while t < L - CORNER_R:
			var c := pa + d * t
			var road: Array = _road_at(c, d)
			var off := _turn_off(_off_at(c, d), t, L, right_in, right_out)
			path.append(c + right * off)
			var lp: Vector2 = road[1]
			# near the seam the lanes merge (no lane split while the offset moves)
			if absf(c.z - NORTH_Z) < 16.0 and absf(d.z) > 0.5:
				lp = Vector2.ZERO
			if off < _off_at(c, d) - 0.1:
				lp = Vector2.ZERO   # easing to / from a right turn: single file
			lanes.append(lp)
			t += STEP
		# single file through every corner (same rule as the city loops)
		for q in range(maxi(seg0, lanes.size() - 2), lanes.size()):
			lanes[q] = Vector2.ZERO
		if lanes.size() > seg0:
			lanes[seg0] = Vector2.ZERO
		var d2 := (pn - pb).normalized()
		var right2 := d2.cross(Vector3.UP)
		var right_here := _is_right(d, d2)
		var off_in := _off_at(pb - d * CORNER_R, d)
		var off_out := _off_at(pb + d2 * CORNER_R, d2)
		if right_here:
			off_in = minf(off_in, TURN_OFF)
			off_out = minf(off_out, TURN_OFF)
		var p_in := pb - d * CORNER_R + right * off_in
		var p_out := pb + d2 * CORNER_R + right2 * off_out
		var ctrl := pb + right * off_in + right2 * off_out
		for s in [0.25, 0.5, 0.75]:
			path.append(p_in.lerp(ctrl, s).lerp(ctrl.lerp(p_out, s), s))
			lanes.append(Vector2.ZERO)
	for i in path.size():
		var y: float = city.ground_y(path[i].x, path[i].z)
		path[i].y = 0.0 if is_nan(y) else y
	cum = PackedFloat32Array()
	cum.resize(path.size())
	var acc := 0.0
	for i in path.size():
		cum[i] = acc
		acc += path[i].distance_to(path[(i + 1) % path.size()])
	length = acc

## Distance along the line of the point nearest to `p` (and how far off it is).
func project(p: Vector3) -> Vector2:
	var best := INF
	var best_s := 0.0
	var n := path.size()
	for i in n:
		var a := path[i]
		var b := path[(i + 1) % n]
		var ab := Vector2(b.x - a.x, b.z - a.z)
		var ap := Vector2(p.x - a.x, p.z - a.z)
		var L2 := ab.length_squared()
		var t := clampf(ap.dot(ab) / L2, 0.0, 1.0) if L2 > 0.001 else 0.0
		var d := (ap - ab * t).length_squared()
		if d < best:
			best = d
			best_s = cum[i] + sqrt(L2) * t
	return Vector2(best_s, sqrt(best))

func point_at(s: float) -> Vector3:
	s = fposmod(s, length)
	var n := path.size()
	var i := cum.bsearch(s, true) - 1
	i = clampi(i, 0, n - 1)
	var a := path[i]
	var b := path[(i + 1) % n]
	var seg := a.distance_to(b)
	return a.lerp(b, clampf((s - cum[i]) / maxf(seg, 0.001), 0.0, 1.0))

func index_at(s: float) -> int:
	return clampi(cum.bsearch(fposmod(s, length), true) - 1, 0, path.size() - 1)

func ahead(from_s: float, to_s: float) -> float:
	return fposmod(to_s - from_s, length)

# ------------------------------------------------------- kerb places
func _blocked(center: Vector3, size: Vector3, basis: Basis) -> bool:
	var sh := BoxShape3D.new()
	sh.size = size
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sh
	q.transform = Transform3D(basis, center)
	q.collision_mask = 1 | 2
	var hits: Array = city.get_world_3d().direct_space_state.intersect_shape(q, 4)
	return not hits.is_empty()

func _build_slots() -> void:
	slots.clear()
	var n := corners.size()
	for k in n:
		var a2: Vector2 = corners[k]
		var b2: Vector2 = corners[(k + 1) % n]
		var pa := Vector3(a2.x, 0, a2.y)
		var pb := Vector3(b2.x, 0, b2.y)
		var d := (pb - pa).normalized()
		var right := d.cross(Vector3.UP)
		var L := pa.distance_to(pb)
		var t := 30.0
		while t < L - 30.0:
			var c := pa + d * t
			t += 11.0
			if city.in_junction(c) or city.in_junction(c + d * 14.0) or city.in_junction(c - d * 14.0):
				continue
			if absf(c.z - NORTH_Z) < 20.0 and absf(d.z) > 0.5:
				continue
			var road: Array = _road_at(c, d)
			var hw: float = road[2]
			var lp: Vector2 = road[1]
			var off := _off_at(c, d)
			var lane_out := off + maxf(lp.x, lp.y)
			var curb := c + right * (hw + 1.1)
			var y: float = city.ground_y(curb.x, curb.z)
			if is_nan(y):
				continue
			curb.y = y
			var bas := Basis.looking_at(d, Vector3.UP)
			# riders need a free spot on the pavement...
			if _blocked(curb + Vector3.UP * 1.0, Vector3(0.9, 1.4, 3.0), bas):
				continue
			# ...and the van needs a free kerb lane (parked cars)
			var pull := clampf(hw - lane_out - 1.35, 0.0, 2.2)
			var van_c := c + right * (lane_out + pull)
			van_c.y = y
			if _blocked(van_c + Vector3.UP * 1.1, Vector3(2.0, 1.2, 7.0), bas):
				pull = 0.0
				van_c = c + right * lane_out
				if _blocked(van_c + Vector3.UP * 1.1, Vector3(1.8, 1.2, 6.0), bas):
					continue
			var s := project(c + right * off).x
			slots.append({"s": s, "curb": curb, "dir": d, "right": right, "pull": pull, "van": van_c})

# ------------------------------------------------------------ riders
func _free_slot(min_from_player: float) -> Dictionary:
	var pp: Vector3 = main.player.global_position if main.player else Vector3.ZERO
	var tries := 0
	while tries < 40:
		tries += 1
		var sl: Dictionary = slots[_rng.randi() % slots.size()]
		if (sl.curb as Vector3).distance_to(pp) < min_from_player:
			continue
		var ok := true
		for g in groups:
			if absf(ahead(float(g.s), float(sl.s))) < 45.0 or absf(ahead(float(sl.s), float(g.s))) < 45.0:
				ok = false
				break
		if ok:
			return sl
	return {}

func _new_group(sl: Dictionary, count := 0) -> Dictionary:
	if count <= 0:
		var r := _rng.randf()
		count = 1 if r < 0.5 else (2 if r < 0.85 else 3)
	var ids := []
	var all: Array = People.ped_ids()
	for k in count:
		ids.append(all[_rng.randi() % all.size()])
	_gid += 1
	var g := {"id": _gid, "s": float(sl.s), "slot": sl, "ids": ids, "nodes": [], "arrow": null, "taken": null, "life": _rng.randf_range(140.0, 260.0), "target_of": null}
	groups.append(g)
	return g

## Puts a group right beside the player's door (tests).
func group_here(count: int) -> Dictionary:
	var pr := project(main.player.global_position)
	var best := {}
	var bd := INF
	for sl in slots:
		var a := ahead(pr.x, float(sl.s))
		if a > 8.0 and a < bd:
			bd = a
			best = sl
	if best.is_empty():
		return {}
	return _new_group(best, count)

func _show_group(g: Dictionary, on: bool) -> void:
	if on and (g.nodes as Array).is_empty() and g.arrow == null:
		var sl: Dictionary = g.slot
		var d: Vector3 = sl.dir
		var right: Vector3 = sl.right
		var n: int = (g.ids as Array).size()
		for k in n:
			var w := People.make(String(g.ids[k]))
			w.set_meta("ped_id", String(g.ids[k]))
			main.add_child(w)
			var p: Vector3 = sl.curb + d * (float(k) - (n - 1) * 0.5) * 0.85 + right * _rng.randf_range(-0.2, 0.3)
			w.global_position = p
			var face := -right + d * _rng.randf_range(-0.35, 0.35)
			w.look_at(w.global_position + face, Vector3.UP, true)
			People.play_idle(w)
			for mi in w.find_children("*", "MeshInstance3D", true, false):
				(mi as GeometryInstance3D).visibility_range_end = SEE + 20.0
			(g.nodes as Array).append(w)
		rearm(g)
	elif not on:
		for w in g.nodes:
			if is_instance_valid(w): (w as Node).queue_free()
		(g.nodes as Array).clear()
		if g.arrow and is_instance_valid(g.arrow):
			(g.arrow as Node).queue_free()
		g.arrow = null

## Arrow over a waiting group (again after some of them could not get on).
func rearm(g: Dictionary) -> void:
	if g.arrow != null and is_instance_valid(g.arrow):
		return
	var ar := MeshInstance3D.new()
	ar.mesh = _arrow_mesh
	ar.material_override = _arrow_mat
	ar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	main.add_child(ar)
	var c: Vector3 = g.slot.curb
	if not (g.nodes as Array).is_empty():
		var acc := Vector3.ZERO
		var k := 0
		for w in g.nodes:
			if is_instance_valid(w):
				acc += (w as Node3D).global_position
				k += 1
		if k > 0: c = acc / k
	ar.global_position = c + Vector3.UP * 2.45
	g.arrow = ar

func remove_group(g: Dictionary, free_nodes := true) -> void:
	if free_nodes:
		_show_group(g, false)
	elif g.arrow and is_instance_valid(g.arrow):
		(g.arrow as Node).queue_free()
		g.arrow = null
	groups.erase(g)

func clear() -> void:
	for g in groups.duplicate():
		remove_group(g)
	groups.clear()
	for c in rivals:
		if is_instance_valid(c):
			main.traffic.erase(c)
			c.queue_free()
	rivals.clear()

# ------------------------------------------------------------- rivals
func spawn_rivals() -> void:
	var count := _rng.randi_range(3, 5)
	var pr := project(main.player.global_position)
	var paints := [1, 3, 5, 6, 8, 2, 4]
	paints.shuffle()
	for k in count:
		var c: Car = Car.new()
		c.setup("hiace", {"paint": int(paints[k % paints.size()]) % Save.PAINTS.size()}, false)
		c.ai_path = path
		c.ai_lanes = lanes
		c.ai_lane = _rng.randi() % 2
		c.ai_target_kmh = _rng.randf_range(62.0, 78.0)
		c.set_meta("aggr", true)
		c.set_meta("rival", true)
		c.set_meta("base_kmh", c.ai_target_kmh)
		c.ai_lc_cd = _rng.randf_range(1.0, 4.0)
		c.process_mode = Node.PROCESS_MODE_PAUSABLE
		main.add_child(c)
		# spread out ahead of / behind the player
		var s := pr.x + (-1.0 if k % 2 == 0 else 1.0) * (70.0 + 60.0 * float(k / 2)) + _rng.randf_range(-10, 10)
		var idx := _clear_index(s, c)
		main._place_on_path(c, idx)
		main.traffic.append(c)
		main._seat_ai_driver(c, 31 + k)
		rivals.append(c)
		c.set_meta("pax", _rng.randi_range(3, 10))
		c.set_meta("drop_t", _rng.randf_range(15.0, 40.0))

func _clear_index(s: float, me: Node) -> int:
	var idx := index_at(s)
	for tries in 30:
		var ok := true
		for o in main.traffic:
			if o != me and is_instance_valid(o) and o.global_position.distance_to(path[idx]) < 15.0:
				ok = false
				break
		if ok and main.player and main.player.global_position.distance_to(path[idx]) < 15.0:
			ok = false
		if ok and lanes[idx].length() < 0.01 and city.in_junction(path[idx]):
			ok = false
		if ok:
			return idx
		idx = (idx + 2) % path.size()
	return idx

## Called by main when a rival drove far away: put it back on the line
## 60-150 m behind / ahead of the player, out of sight.
func recycle_rival(c: Car, pp: Vector3) -> bool:
	if c.has_meta("busy"):
		return false
	var pr := project(pp)
	var cam: Camera3D = main.cam
	for tries in 8:
		var s := pr.x + (-1.0 if _rng.randf() < 0.65 else 1.0) * _rng.randf_range(70.0, 140.0)
		var idx := _clear_index(s, c)
		var p := path[idx]
		var dd := p.distance_to(pp)
		if dd < 55.0 or dd > 160.0:
			continue
		if cam and cam.is_position_in_frustum(p) and dd < 110.0:
			continue
		_release(c)
		c.freeze = false
		c.process_mode = Node.PROCESS_MODE_PAUSABLE
		main._place_on_path(c, idx)
		return true
	return false

func _release(c: Car) -> void:
	for m in ["stop_at", "curb_pull", "busy", "target"]:
		if c.has_meta(m): c.remove_meta(m)
	c.ai_target_kmh = float(c.get_meta("base_kmh", 70.0))

## Never hit anybody: anything crossing / standing in front of the van
## (inside a cone that widens with distance) makes it slow down and stop.
func _safety(c: Car) -> void:
	var f := c.global_transform.basis.z
	f.y = 0.0
	f = f.normalized()
	var r := f.cross(Vector3.UP)
	var best := INF
	var others: Array = main.traffic.duplicate()
	if main.player: others.append(main.player)
	for o in others:
		if o == c or not is_instance_valid(o) or not o.visible:
			continue
		var d: Vector3 = o.global_position - c.global_position
		if absf(d.y) > 3.0:
			continue
		var along := d.dot(f)
		if along <= 0.0 or along > 16.0:
			continue
		var lat := absf(d.dot(r))
		var of: Vector3 = o.global_transform.basis.z
		of.y = 0.0
		of = of.normalized()
		var para := of.dot(f)
		if absf(para) > 0.7 and lat > 2.0:
			continue   # oncoming / other lane: the lane logic handles it
		if lat > 1.4 + along * 0.3:
			continue
		best = minf(best, along - 2.6 - (1.0 if o.is_bike else 2.2))
	if best < INF:
		c.set_meta("safe_gap", maxf(best, 0.0))
	elif c.has_meta("safe_gap"):
		c.remove_meta("safe_gap")

func _rival_tick(c: Car, dt: float) -> void:
	if c.process_mode == Node.PROCESS_MODE_DISABLED:
		return
	_safety(c)
	# through junctions in the kerb lane (left-turners cut the inner lane);
	# lane hopping only between junctions
	var lv: Vector2 = c.ai_lanes[c.ai_index % c.ai_lanes.size()] if not c.ai_lanes.is_empty() else Vector2.ZERO
	if float(c.get_meta("near_jn", 999.0)) < 40.0 and lv.length() > 0.01 and c.ai_lane != 1:
		c.ai_lane_prev = c.ai_lane
		c.ai_lane = 1
		c.ai_lc_cd = maxf(c.ai_lc_cd, 2.0)
	elif float(c.get_meta("near_jn", 999.0)) < 40.0:
		c.ai_lc_cd = maxf(c.ai_lc_cd, 0.5)
	if c.has_meta("busy"):
		return
	var s := project(c.global_position).x
	var pax := int(c.get_meta("pax", 0))
	# riders getting off now and then (a quick stop at the kerb)
	c.set_meta("drop_t", float(c.get_meta("drop_t", 30.0)) - dt)
	var best: Dictionary = {}
	var bd := INF
	if pax < SEATS:
		for g in groups:
			if g.taken != null:
				continue
			if g.target_of != null and g.target_of != c and is_instance_valid(g.target_of):
				continue
			var a := ahead(s, float(g.s))
			if a > 6.0 and a < 110.0 and a < bd:
				bd = a
				best = g
	var tg = c.get_meta("target") if c.has_meta("target") else null
	if tg != null and (not groups.has(tg) or tg.taken != null):
		_release(c)
		tg = null
	if not best.is_empty():
		if tg != null and tg != best:
			tg.target_of = null
		best.target_of = c
		c.set_meta("target", best)
		var pp: Vector3 = main.player.global_position
		var race: bool = pp.distance_to((best.slot as Dictionary).curb) < 160.0
		c.ai_target_kmh = float(c.get_meta("base_kmh", 70.0)) + (14.0 if race else 0.0)
		if bd < 70.0:
			# move over to the kerb lane early and keep it
			if c.ai_lanes[c.ai_index % c.ai_lanes.size()].length() > 0.01:
				c.ai_lane = 1
				c.ai_lc_cd = 3.0
			c.set_meta("stop_at", bd - 0.3)
			if bd < 30.0:
				c.set_meta("curb_pull", float((best.slot as Dictionary).pull))
		var door := c.global_transform * Vector3(-1.1, 0, 0.3)
		if c.speed_kmh < 3.0 and door.distance_to((best.slot as Dictionary).curb) < 7.5 and not (main.micro_line and main.micro_line.busy and _player_near(best)):
			_rival_board(c, best)
		return
	if tg == null and c.has_meta("stop_at"):
		_release(c)
	if pax > 0 and float(c.get_meta("drop_t")) < 0.0:
		c.set_meta("drop_t", _rng.randf_range(25.0, 50.0))
		_rival_drop(c)

func _player_near(g: Dictionary) -> bool:
	return main.player and main.player.global_position.distance_to((g.slot as Dictionary).curb) < 12.0

func _rival_board(c: Car, g: Dictionary) -> void:
	g.taken = c
	c.set_meta("busy", true)
	c.set_meta("stop_at", 0.0)
	var dur: float = c.set_door(true)
	await get_tree().create_timer(dur + 0.2, false).timeout
	var n: int = (g.ids as Array).size()
	var nodes: Array = (g.nodes as Array).duplicate()
	if g.arrow and is_instance_valid(g.arrow):
		(g.arrow as Node).queue_free()
		g.arrow = null
	var tws := []
	for w in nodes:
		if not is_instance_valid(w) or not is_instance_valid(c):
			continue
		var to: Vector3 = c.global_transform * Vector3(-1.4, 0, 0.3)
		to.y = (w as Node3D).global_position.y
		var d := (w as Node3D).global_position.distance_to(to)
		(w as Node3D).look_at((w as Node3D).global_position + (to - (w as Node3D).global_position) * Vector3(1, 0, 1), Vector3.UP, true)
		People.play_walk(w, 1.5)
		var tw := create_tween()
		tw.tween_property(w, "global_position", to, d / 1.5)
		tw.tween_callback((w as Node).queue_free)
		tws.append(tw)
		await get_tree().create_timer(0.55, false).timeout
	await get_tree().create_timer(1.2 + 0.5 * n, false).timeout
	groups.erase(g)
	if not is_instance_valid(c):
		return
	c.set_meta("pax", mini(SEATS, int(c.get_meta("pax", 0)) + n))
	await get_tree().create_timer(c.set_door(false), false).timeout
	if is_instance_valid(c):
		_release(c)

func _rival_drop(c: Car) -> void:
	c.set_meta("busy", true)
	c.set_meta("stop_at", 14.0)
	var t := 0.0
	while is_instance_valid(c) and c.speed_kmh > 2.0 and t < 8.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	if not is_instance_valid(c):
		return
	c.set_meta("stop_at", 0.0)
	await get_tree().create_timer(c.set_door(true) + 0.2, false).timeout
	if not is_instance_valid(c):
		return
	var n := mini(int(c.get_meta("pax", 0)), _rng.randi_range(1, 3))
	var near: bool = main.player and c.global_position.distance_to(main.player.global_position) < 90.0
	for k in n:
		if near and is_instance_valid(c):
			var all: Array = People.ped_ids()
			var w := People.make(all[_rng.randi() % all.size()])
			main.add_child(w)
			var from: Vector3 = c.global_transform * Vector3(-1.4, 0, 0.3)
			var to: Vector3 = c.global_transform * Vector3(-4.0, 0, _rng.randf_range(-8.0, 8.0))
			from.y = c.global_position.y - 0.5
			to.y = from.y
			var gy: float = city.ground_y(to.x, to.z, [c.get_rid()])
			if not is_nan(gy): to.y = gy
			gy = city.ground_y(from.x, from.z, [c.get_rid()])
			if not is_nan(gy): from.y = gy
			w.global_position = from
			w.look_at(to, Vector3.UP, true)
			People.play_walk(w, 1.3)
			var tw := create_tween()
			tw.tween_property(w, "global_position", to, from.distance_to(to) / 1.3)
			tw.tween_callback(w.queue_free)
		await get_tree().create_timer(0.7, false).timeout
	if not is_instance_valid(c):
		return
	c.set_meta("pax", int(c.get_meta("pax", 0)) - n)
	await get_tree().create_timer(c.set_door(false), false).timeout
	if is_instance_valid(c):
		_release(c)

# --------------------------------------------------------------- tick
func tick(dt: float) -> void:
	_t += dt
	var pp: Vector3 = main.player.global_position if main.player else Vector3.ZERO
	# keep riders waiting along the line
	_spawn_t -= dt
	if _spawn_t <= 0.0:
		_spawn_t = 1.5
		var pr := project(pp)
		var ahead_n := 0
		for g in groups:
			if ahead(pr.x, float(g.s)) < 450.0:
				ahead_n += 1
		if groups.size() < GROUPS or ahead_n < 3:
			var sl := {}
			if ahead_n < 3:
				# a fresh group somewhere on the next stretch, out of sight
				for tries in 20:
					var cand: Dictionary = slots[_rng.randi() % slots.size()]
					var a := ahead(pr.x, float(cand.s))
					if a > 110.0 and a < 450.0 and (cand.curb as Vector3).distance_to(pp) > 90.0:
						var ok := true
						for g in groups:
							if absf(float(g.s) - float(cand.s)) < 45.0:
								ok = false
						if ok:
							sl = cand
							break
			if sl.is_empty() and groups.size() < GROUPS:
				sl = _free_slot(110.0)
			if not sl.is_empty():
				_new_group(sl)
	for g in groups.duplicate():
		var far: bool = (g.slot.curb as Vector3).distance_to(pp) > SEE
		if g.taken == null:
			g.life = float(g.life) - dt
			if float(g.life) < 0.0 and far:
				remove_group(g)   # another microbus took them, out of sight
				continue
			_show_group(g, not far)
			if g.arrow and is_instance_valid(g.arrow):
				var ar: Node3D = g.arrow
				ar.global_position.y = (g.slot.curb as Vector3).y + 2.45 + sin(_t * 3.2 + float(g.id)) * 0.18
				ar.rotation.y = _t * 1.6
	for c in rivals:
		if is_instance_valid(c):
			_rival_tick(c, dt)

## Waiting group whose people stand beside `door` (player's door), if any.
func group_at(door: Vector3, radius := 8.5) -> Dictionary:
	for g in groups:
		if g.taken != null or (g.nodes as Array).is_empty():
			continue
		if (g.slot.curb as Vector3).distance_to(door) < radius:
			return g
	return {}

## Minimap layers.
func map_marks() -> Array:
	var out := []
	for g in groups:
		if g.taken == null:
			out.append([g.slot.curb, Color(0.35, 1.0, 0.45), 3.5 + 1.2 * (g.ids as Array).size(), true])
	for c in rivals:
		if is_instance_valid(c):
			out.append([c.global_position, Color(1, 1, 1, 0.9), 3.2, true])
	return out
