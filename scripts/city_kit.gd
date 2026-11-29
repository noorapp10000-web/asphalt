extends RefCounted
## KitMesh — builds ONE mesh (one surface, one shared material) out of many
## coloured primitives. Every landmark / street-kit chunk is one KitMesh, so a
## mosque with domes, arches, railings and lamps costs a single draw call.
##
## Per-vertex data (read by shaders/kit.gdshader):
##   COLOR = albedo (stored linear), UV = (roughness, metallic),
##   UV2 = (emission strength, blink phase).
## Optional collision: primitives flagged `solid` add their triangles to a
## ConcavePolygonShape3D built with the mesh.

const KIT_SHADER := preload("res://shaders/kit.gdshader")
static var _material: ShaderMaterial

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var uv := PackedVector2Array()
var uv2 := PackedVector2Array()
var col_faces := PackedVector3Array()
var T := Transform3D.IDENTITY

# current surface style (set with style())
var _col := Color.WHITE
var _rough := 0.8
var _metal := 0.0
var _emit := 0.0
var _blink := 0.0

static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = KIT_SHADER
	return _material

func frame(o: Vector3, yaw: float) -> void:
	T = Transform3D(Basis(Vector3.UP, yaw), o)

## Sets colour + surface type for the next primitives.
func style(col: Color, rough := 0.8, metal := 0.0, emit := 0.0, blink := 0.0) -> void:
	_col = col.srgb_to_linear()
	_rough = rough
	_metal = metal
	_emit = emit
	_blink = blink

func vertex_count() -> int:
	return v.size()

# --------------------------------------------------------------- core ----
func _vert(p: Vector3, nn: Vector3) -> void:
	v.append(p)
	n.append(nn)
	c.append(_col)
	uv.append(Vector2(_rough, _metal))
	uv2.append(Vector2(_emit, _blink))

## Triangle in world space with a wanted outward normal; fixes winding.
func _tri_w(a: Vector3, b: Vector3, d: Vector3, na: Vector3, nb: Vector3, nd: Vector3) -> void:
	var fn := (d - a).cross(b - a)
	if fn.dot(na + nb + nd) < 0.0:
		_vert(a, na); _vert(d, nd); _vert(b, nb)
	else:
		_vert(a, na); _vert(b, nb); _vert(d, nd)

func _quad_w(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, nn: Vector3) -> void:
	_tri_w(p0, p1, p2, nn, nn, nn)
	_tri_w(p0, p2, p3, nn, nn, nn)

func _solid_tris(pts: Array) -> void:
	for p in pts:
		col_faces.append(p)

# ---------------------------------------------------------- primitives ---
## Box of `size` centred at local `pos`, rotated by `rot` (local frame).
func box(size: Vector3, pos: Vector3, rot := Basis(), solid := false) -> void:
	var xf := T * Transform3D(rot, pos)
	var h := size * 0.5
	var corners := []
	for i in 8:
		corners.append(xf * Vector3(h.x if i & 1 else -h.x, h.y if i & 2 else -h.y, h.z if i & 4 else -h.z))
	var faces := [[0, 2, 6, 4, Vector3(-1, 0, 0)], [1, 5, 7, 3, Vector3(1, 0, 0)], [0, 4, 5, 1, Vector3(0, -1, 0)],
		[2, 3, 7, 6, Vector3(0, 1, 0)], [0, 1, 3, 2, Vector3(0, 0, -1)], [4, 6, 7, 5, Vector3(0, 0, 1)]]
	var bn := xf.basis.orthonormalized()
	for f in faces:
		var nn: Vector3 = (bn * (f[4] as Vector3)).normalized()
		_quad_w(corners[f[0]], corners[f[1]], corners[f[2]], corners[f[3]], nn)
		if solid:
			_solid_tris([corners[f[0]], corners[f[1]], corners[f[2]], corners[f[0]], corners[f[2]], corners[f[3]]])

## Surface of revolution around local Y. `prof` = Array[Vector2(radius, y)],
## ordered so the outside is on the right when walking it (bottom -> top).
func lathe(prof: Array, pos: Vector3, seg := 12, rot := Basis(), solid := false, phase := 0.0) -> void:
	var xf := T * Transform3D(rot, pos)
	var bn := xf.basis.orthonormalized()
	for k in prof.size() - 1:
		var a: Vector2 = prof[k]
		var b: Vector2 = prof[k + 1]
		var d := b - a
		if d.length() < 0.0001:
			continue
		var n2 := Vector2(d.y, -d.x).normalized()
		for s in seg:
			var t0 := TAU * s / seg + phase
			var t1 := TAU * (s + 1) / seg + phase
			var c0 := Vector3(cos(t0), 0, sin(t0))
			var c1 := Vector3(cos(t1), 0, sin(t1))
			var p00 := xf * (c0 * a.x + Vector3(0, a.y, 0))
			var p01 := xf * (c1 * a.x + Vector3(0, a.y, 0))
			var p10 := xf * (c0 * b.x + Vector3(0, b.y, 0))
			var p11 := xf * (c1 * b.x + Vector3(0, b.y, 0))
			var n0 := (bn * (c0 * n2.x + Vector3(0, n2.y, 0))).normalized()
			var n1 := (bn * (c1 * n2.x + Vector3(0, n2.y, 0))).normalized()
			if a.x > 0.0001:
				_tri_w(p00, p01, p11, n0, n1, n1)
			if b.x > 0.0001:
				_tri_w(p00, p11, p10, n0, n1, n0)
			if solid:
				_solid_tris([p00, p01, p11, p00, p11, p10])

func cyl(r: float, h: float, pos: Vector3, seg := 12, caps := true, solid := false, rot := Basis()) -> void:
	var prof := []
	if caps: prof.append(Vector2(0, -h * 0.5))
	prof.append(Vector2(r, -h * 0.5))
	prof.append(Vector2(r, h * 0.5))
	if caps: prof.append(Vector2(0, h * 0.5))
	lathe(prof, pos, seg, rot, solid)

## Regular n-sided prism standing on `pos` (base centre).
func ngon_prism(r: float, sides: int, h: float, pos: Vector3, solid := false) -> void:
	lathe([Vector2(0, 0), Vector2(r, 0), Vector2(r, h), Vector2(0, h)], pos, sides, Basis(), solid, PI / sides)

func cone(r0: float, r1: float, h: float, pos: Vector3, seg := 12, caps := true) -> void:
	var prof := []
	if caps: prof.append(Vector2(0, 0))
	prof.append(Vector2(r0, 0))
	prof.append(Vector2(r1, h))
	if caps and r1 > 0.0: prof.append(Vector2(0, h))
	lathe(prof, pos, seg)

## Hemispherical / onion dome sitting on `pos` (base centre).
func dome(r: float, pos: Vector3, seg := 20, rings := 8, onion := 0.0, height := 1.0) -> void:
	var prof := []
	for k in rings + 1:
		var t := float(k) / rings
		var a := t * PI * 0.5
		var rr := cos(a) * r * (1.0 + onion * sin(a * 2.0) * 0.6)
		var yy := sin(a) * r * height
		if onion > 0.0:
			yy = (t + onion * 0.25 * t * t) * r * height * 1.1
			rr = r * (1.0 + onion * sin(t * PI * 0.8)) * pow(1.0 - t, 0.55 + onion * 0.35)
		prof.append(Vector2(maxf(rr, 0.0), yy))
	prof[prof.size() - 1] = Vector2(0, (prof[prof.size() - 1] as Vector2).y)
	lathe(prof, pos, seg)

func sphere(r: float, pos: Vector3, seg := 10) -> void:
	var prof := []
	var rings := maxi(seg / 2, 4)
	for k in rings + 1:
		var a := -PI * 0.5 + PI * k / rings
		prof.append(Vector2(cos(a) * r, sin(a) * r))
	prof[0] = Vector2(0, -r)
	prof[rings] = Vector2(0, r)
	lathe(prof, pos, seg)

## Flat polygon (local XY of `rot`) extruded `depth` along local +Z.
func extrude(poly: PackedVector2Array, depth: float, pos: Vector3, rot := Basis(), solid := false) -> void:
	var xf := T * Transform3D(rot, pos)
	var bn := xf.basis.orthonormalized()
	var idx := Geometry2D.triangulate_polygon(poly)
	if idx.is_empty():
		return
	var fz := (bn * Vector3(0, 0, 1)).normalized()
	for side in [0.0, depth]:
		var nn: Vector3 = fz if side > 0.0 else -fz
		for t in range(0, idx.size(), 3):
			var a := xf * Vector3(poly[idx[t]].x, poly[idx[t]].y, side)
			var b := xf * Vector3(poly[idx[t + 1]].x, poly[idx[t + 1]].y, side)
			var d := xf * Vector3(poly[idx[t + 2]].x, poly[idx[t + 2]].y, side)
			_tri_w(a, b, d, nn, nn, nn)
			if solid: _solid_tris([a, b, d])
	var ccw := 0.0
	for i in poly.size():
		var p := poly[i]
		var q := poly[(i + 1) % poly.size()]
		ccw += p.x * q.y - q.x * p.y
	for i in poly.size():
		var p := poly[i]
		var q := poly[(i + 1) % poly.size()]
		var e := q - p
		var n2 := Vector2(e.y, -e.x).normalized() * (1.0 if ccw > 0.0 else -1.0)
		var nn := (bn * Vector3(n2.x, n2.y, 0)).normalized()
		var a := xf * Vector3(p.x, p.y, 0)
		var b := xf * Vector3(q.x, q.y, 0)
		var a2 := xf * Vector3(p.x, p.y, depth)
		var b2 := xf * Vector3(q.x, q.y, depth)
		_quad_w(a, b, b2, a2, nn)
		if solid: _solid_tris([a, b, b2, a, b2, a2])

## Straight beam between two local points (square section).
func beam(a: Vector3, b: Vector3, t: float) -> void:
	var d := b - a
	var L := d.length()
	if L < 0.001:
		return
	var y := d / L
	var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
	var z := x.cross(y).normalized()
	box(Vector3(t, L, t), (a + b) * 0.5, Basis(x, y, z))

# ------------------------------------------------------------ shapes ----
static func arch_poly(w: float, h: float, pointed := 0.0, seg := 10) -> PackedVector2Array:
	## Window/door outline: rectangle with a round (or pointed) top. Origin = bottom centre.
	var r := w * 0.5
	var spring := h - r * (1.0 + pointed * 0.6)
	var p := PackedVector2Array([Vector2(-r, 0), Vector2(r, 0), Vector2(r, spring)])
	for k in range(1, seg):
		var a := PI * k / seg
		var x := cos(a) * r
		var y := sin(a) * r * (1.0 + pointed * 0.6)
		if pointed > 0.0:
			y += pointed * r * 0.6 * (1.0 - absf(x) / r) * sin(a)
		p.append(Vector2(x, spring + y))
	p.append(Vector2(-r, spring))
	return p

static func spandrel_poly(w: float, h: float, spring: float, seg := 8) -> PackedVector2Array:
	## Wall piece above an arch between two columns (origin = bottom centre).
	var r := w * 0.5
	var p := PackedVector2Array([Vector2(-r, h), Vector2(-r, spring)])
	for k in range(seg - 1, 0, -1):
		var a := PI * k / seg
		p.append(Vector2(cos(a) * r, spring + sin(a) * r * 0.95))
	p.append(Vector2(r, spring))
	p.append(Vector2(r, h))
	p.reverse()
	return p

static func star_poly(r_out: float, r_in: float, points := 8) -> PackedVector2Array:
	var p := PackedVector2Array()
	for k in points * 2:
		var a := PI * k / points + PI * 0.5
		var r := r_out if k % 2 == 0 else r_in
		p.append(Vector2(cos(a) * r, sin(a) * r))
	return p

static func circle_poly(r: float, seg := 16) -> PackedVector2Array:
	var p := PackedVector2Array()
	for k in seg:
		var a := TAU * k / seg
		p.append(Vector2(cos(a) * r, sin(a) * r))
	return p

static func ngon_poly(r: float, sides: int, rot := 0.0) -> PackedVector2Array:
	var p := PackedVector2Array()
	for k in sides:
		var a := TAU * k / sides + rot
		p.append(Vector2(cos(a) * r, sin(a) * r))
	return p

static func crescent_poly(r: float, seg := 14) -> PackedVector2Array:
	var p := PackedVector2Array()
	for k in seg + 1:
		var a := -PI * 0.8 + PI * 1.6 * k / seg
		p.append(Vector2(cos(a) * r, sin(a) * r))
	for k in range(seg, -1, -1):
		var a := -PI * 0.62 + PI * 1.24 * k / seg
		p.append(Vector2(cos(a) * r * 0.8 + r * 0.32, sin(a) * r * 0.8))
	return p

static func arrow_poly(L: float, w: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(-w * 0.18, 0), Vector2(w * 0.18, 0), Vector2(w * 0.18, L * 0.62),
		Vector2(w * 0.5, L * 0.62), Vector2(0, L), Vector2(-w * 0.5, L * 0.62), Vector2(-w * 0.18, L * 0.62)])

# ------------------------------------------------- v18: text + sweeps ----
## Physical raised lettering: the glyph outlines of `txt` are extruded
## (TextMesh) and merged into this kit with the current style, so a sign's
## writing is real geometry on the plate — never a floating Label3D.
## `height` = cap height in metres; the text faces local +Z of `rot`.
static var _text_cache := {}
const TEXT_RES := 16        # glyph tessellation resolution (px per line)
const TEXT_STEP := 2.0      # curve step in px — coarse, signs are small
func text(txt: String, font: Font, height: float, pos: Vector3, rot := Basis(), depth := 0.012, align := 1, width := 0.0) -> AABB:
	if txt.strip_edges() == "":
		return AABB()
	var key := "%s|%d|%d|%d" % [txt, font.get_instance_id() if font else 0, align, int(width * 100)]
	var arr: Array
	if _text_cache.has(key):
		arr = _text_cache[key]
	else:
		var tm := TextMesh.new()
		tm.text = txt
		if font: tm.font = font
		tm.font_size = TEXT_RES
		tm.pixel_size = 1.0 / TEXT_RES   # one unit = one font line
		tm.depth = 0.05
		tm.curve_step = TEXT_STEP
		tm.horizontal_alignment = align as HorizontalAlignment
		if width > 0.0:
			tm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			tm.width = width * TEXT_RES
		arr = tm.get_mesh_arrays()
		_text_cache[key] = arr
	if arr.is_empty() or arr[Mesh.ARRAY_VERTEX] == null:
		return AABB()
	var s := height / 0.72
	var sc := Basis.from_scale(Vector3(s, s, depth / 0.05))
	# small lettering: front faces only (printed / film-cut look); large
	# lettering keeps its extruded returns (raised channel letters)
	return add_arrays(arr, T * Transform3D(rot * sc, pos), true, height < 0.22)

var _skip := 0
## Appends raw mesh arrays (indexed or not) with the current style.
func add_arrays(arr: Array, xf: Transform3D, skip_back := false, front_only := false) -> AABB:
	var vv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var nv: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	var nb := xf.basis.inverse().transposed()
	var ab := AABB()
	var first := true
	var count := idx.size() if not idx.is_empty() else vv.size()
	for i in count:
		var j := idx[i] if not idx.is_empty() else i
		if skip_back and i % 3 == 0:
			# glyph back faces sit against the plate: never visible
			var j2 := idx[i + 1] if not idx.is_empty() else i + 1
			var j3 := idx[i + 2] if not idx.is_empty() else i + 2
			if j < nv.size():
				var back := nv[j].z < -0.5 and nv[j2].z < -0.5 and nv[j3].z < -0.5
				var side := absf(nv[j].z) < 0.5 or absf(nv[j2].z) < 0.5 or absf(nv[j3].z) < 0.5
				if back or (front_only and side):
					_skip = 3
		if _skip > 0:
			_skip -= 1
			continue
		var p := xf * vv[j]
		var nn := (nb * (nv[j] if j < nv.size() else Vector3.BACK)).normalized()
		_vert(p, nn)
		if first:
			ab = AABB(p, Vector3.ZERO); first = false
		else:
			ab = ab.expand(p)
	return ab

## Sweeps a 2D cross-section (x = lateral, y = up) along a 3D path in the
## kit frame. Path frames use the horizontal tangent so ramps stay level
## side-to-side. `solid` adds the faces to the concave collision shape.
func sweep(path: Array, prof: Array, solid := false, closed := false) -> void:
	if path.size() < 2 or prof.size() < 2:
		return
	var rows := []
	for i in path.size():
		var a: Vector3 = path[maxi(i - 1, 0)]
		var b: Vector3 = path[mini(i + 1, path.size() - 1)]
		var tg := b - a
		tg.y = 0.0
		tg = tg.normalized()
		var side := tg.cross(Vector3.UP).normalized()
		var row := []
		for q in prof:
			var pq: Vector2 = q
			row.append(T * ((path[i] as Vector3) + side * pq.x + Vector3.UP * pq.y))
		rows.append(row)
	var pc := prof.size() if closed else prof.size() - 1
	for i in path.size() - 1:
		var r0: Array = rows[i]
		var r1: Array = rows[i + 1]
		for k in pc:
			var k2 := (k + 1) % prof.size()
			var p0: Vector3 = r0[k]; var p1: Vector3 = r0[k2]; var p2: Vector3 = r1[k2]; var p3: Vector3 = r1[k]
			var nn := (p1 - p0).cross(p3 - p0).normalized()
			if nn.length() < 0.5:
				nn = (p2 - p1).cross(p3 - p1).normalized()
			_quad_w(p0, p1, p2, p3, nn)
			if solid:
				_solid_tris([p0, p1, p2, p0, p2, p3])

## Rounded rectangle outline (origin centre) for canopies / light boxes.
static func rrect_poly(w: float, h: float, r: float, seg := 4) -> PackedVector2Array:
	var p := PackedVector2Array()
	r = minf(r, minf(w, h) * 0.5)
	var cs := [Vector2(w * 0.5 - r, h * 0.5 - r), Vector2(-w * 0.5 + r, h * 0.5 - r), Vector2(-w * 0.5 + r, -h * 0.5 + r), Vector2(w * 0.5 - r, -h * 0.5 + r)]
	for q in 4:
		for k in seg + 1:
			var a := PI * 0.5 * q + PI * 0.5 * k / seg
			p.append((cs[q] as Vector2) + Vector2(cos(a), sin(a)) * r)
	return p

static func tri_poly(r: float, down := false) -> PackedVector2Array:
	var s := -1.0 if down else 1.0
	return PackedVector2Array([Vector2(0, r * s), Vector2(-r * 0.866, -r * 0.5 * s), Vector2(r * 0.866, -r * 0.5 * s)])

# ------------------------------------------------------------ output ----
func commit() -> ArrayMesh:
	var am := ArrayMesh.new()
	if v.is_empty():
		return am
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	# v18: weld identical vertices (indexed mesh) — ~2-3x fewer vertices,
	# smaller baked scene, less vertex shading on mobile.
	var st := SurfaceTool.new()
	st.create_from(am, 0)
	st.index()
	var im := st.commit(null, Mesh.ARRAY_FORMAT_VERTEX | Mesh.ARRAY_FORMAT_NORMAL | Mesh.ARRAY_FORMAT_COLOR | Mesh.ARRAY_FORMAT_TEX_UV | Mesh.ARRAY_FORMAT_TEX_UV2 | Mesh.ARRAY_FORMAT_INDEX)
	if im != null and im.get_surface_count() == 1:
		am = im
	am.surface_set_material(0, material())
	return am

## Adds the mesh (and its collision) under `parent`. Returns the instance.
func instance(parent: Node3D, body: StaticBody3D, name: String, vis_end := 0.0, shadow := true) -> MeshInstance3D:
	if v.is_empty():
		return null
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = commit()
	mi.material_override = material()
	if vis_end > 0.0:
		mi.visibility_range_end = vis_end
		mi.visibility_range_end_margin = 10.0
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	if body and not col_faces.is_empty():
		var cs := CollisionShape3D.new()
		cs.name = name + "_col"
		var sh := ConcavePolygonShape3D.new()
		sh.backface_collision = true
		sh.set_faces(col_faces)
		cs.shape = sh
		body.add_child(cs)
	return mi
