extends Control
## Full-screen city map: pan (drag), zoom (wheel / pinch / buttons), tap to
## pick a destination. Draws the player arrow, landmarks, the waypoint and the
## GPS route on top of the top-down render of the city.

signal picked(world: Vector3)

const WorldData := preload("res://scripts/world_data.gd")

var tex: Texture2D
var font: Font
var lang_ar := true
var player_pos := Vector3.ZERO
var player_yaw := 0.0
var waypoint := Vector3.ZERO
var has_waypoint := false
var route := PackedVector3Array()
var zoom := 1.0          # pixels per metre multiplier over the "fit" scale
var center := Vector2.ZERO   # world x,z shown at the middle of the control

## v14: full-detail map data (set by main.gd from the city)
var places: Array = []        # civic + service places {ar, en, pos, kind}
var shops: Array = []         # shops.gd slots (shop / lobby / empty units)
var buildings: Array = []     # {pos, num}
var labels: Array = []        # small captions {pos, ar, en}
var street_lines: Array = []  # road centre coordinates (same for x and z)
var street_ar: Array = []
var street_en: Array = []
var street_extent := Vector2(-270, 270)

var _press_pos := Vector2.ZERO
var _dragging := false
var _moved := 0.0
var _touches := {}
var _pinch_d := 0.0

const ICONS := {"fuel": Color(0.2, 0.75, 1.0), "lot": Color(0.25, 0.5, 1.0), "city": Color(1, 1, 1), "food": Color(1.0, 0.45, 0.3), "cafe": Color(0.85, 0.6, 0.3), "hospital": Color(0.95, 0.15, 0.15), "police": Color(0.15, 0.35, 0.9), "club": Color(0.2, 0.75, 0.3), "company": Color(0.55, 0.6, 0.7), "fire": Color(0.95, 0.4, 0.1), "mosque": Color(0.2, 0.6, 0.55), "school": Color(0.95, 0.8, 0.15), "garage": Color(0.95, 0.65, 0.15), "wash": Color(0.3, 0.7, 1.0), "shop": Color(0.95, 0.75, 0.2), "transit": Color(0.95, 0.85, 0.1), "church": Color(0.55, 0.45, 0.85), "bank": Color(0.1, 0.55, 0.35), "post": Color(0.95, 0.55, 0.1), "market": Color(0.45, 0.75, 0.2), "cinema": Color(0.85, 0.2, 0.55)}
const GLYPH := {"fuel": "و", "lot": "P", "city": "★", "food": "م", "cafe": "ق", "hospital": "+", "police": "ش", "club": "ن", "company": "$", "fire": "ح", "mosque": "ج", "school": "د", "garage": "ك", "wash": "غ", "shop": "س", "transit": "م", "church": "ك", "bank": "ب", "post": "✉", "market": "س", "cinema": "ف"}
const ARCH_AR := {"pharmacy": "صيدلية", "ahwa": "قهوة", "bakery": "مخبز", "resto": "مطعم", "fastfood": "أكل سريع", "grill": "مشويات", "sweets": "حلواني", "juice": "عصير", "market": "سوبر ماركت", "attara": "عطارة", "fashion": "ملابس", "shoes": "أحذية", "fabric": "أقمشة", "tech": "موبايلات", "gaming": "بلايستيشن", "barber": "حلاق", "salon": "كوافير", "gym": "جيم", "jewel": "مجوهرات", "perfume": "عطور", "books": "مكتبة", "laundry": "مغسلة ملابس", "tailor": "ترزي", "auto": "قطع غيار", "flowers": "ورد", "electric": "كهربائيات", "office": "مكتب"}
const ARCH_EN := {"pharmacy": "Pharmacy", "ahwa": "Café", "bakery": "Bakery", "resto": "Restaurant", "fastfood": "Fast food", "grill": "Grill", "sweets": "Sweets", "juice": "Juice", "market": "Market", "attara": "Spices", "fashion": "Fashion", "shoes": "Shoes", "fabric": "Fabrics", "tech": "Mobiles", "gaming": "Gaming", "barber": "Barber", "salon": "Salon", "gym": "Gym", "jewel": "Jewellery", "perfume": "Perfume", "books": "Books", "laundry": "Laundry", "tailor": "Tailor", "auto": "Auto parts", "flowers": "Flowers", "electric": "Electrics", "office": "Office"}
const ARCH_COL := {"pharmacy": Color(0.2, 0.85, 0.4), "ahwa": Color(0.8, 0.55, 0.3), "resto": Color(1.0, 0.45, 0.3), "fastfood": Color(1.0, 0.45, 0.3), "grill": Color(1.0, 0.45, 0.3), "bakery": Color(0.95, 0.75, 0.4), "market": Color(0.95, 0.85, 0.2), "fashion": Color(0.85, 0.45, 0.85), "tech": Color(0.4, 0.75, 1.0)}

static func shop_name(e: Array, ar: bool) -> String:
	var arch: String = e[1]
	var parts: PackedStringArray = String(e[2]).split("_")
	var rest := ""
	for i in range(1, parts.size()):
		rest += parts[i].capitalize() + (" " if i < parts.size() - 1 else "")
	if ar:
		return "%s %s" % [ARCH_AR.get(arch, ""), rest]
	return "%s %s" % [rest, ARCH_EN.get(arch, "")]

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	center = Vector2(player_pos.x, player_pos.z)
	zoom = 2.2

func fit_scale() -> float:
	return minf(size.x / WorldData.MAP_SIZE.x, size.y / WorldData.MAP_SIZE.y)

func px_per_m() -> float:
	return fit_scale() * zoom

func world_to_screen(p: Vector3) -> Vector2:
	return size * 0.5 + (Vector2(p.x, p.z) - center) * px_per_m()

func screen_to_world(s: Vector2) -> Vector3:
	var w := center + (s - size * 0.5) / px_per_m()
	return Vector3(w.x, 0, w.y)

func set_zoom(z: float, pivot := Vector2(-1, -1)) -> void:
	if pivot.x < 0:
		pivot = size * 0.5
	var before := screen_to_world(pivot)
	zoom = clampf(z, 0.8, 14.0)
	var after := screen_to_world(pivot)
	center += Vector2(before.x - after.x, before.z - after.z)
	_clamp_center()
	queue_redraw()

func _clamp_center() -> void:
	center.x = clampf(center.x, WorldData.MAP_MIN.x, WorldData.MAP_MIN.x + WorldData.MAP_SIZE.x)
	center.y = clampf(center.y, WorldData.MAP_MIN.y, WorldData.MAP_MIN.y + WorldData.MAP_SIZE.y)

func focus(p: Vector3) -> void:
	center = Vector2(p.x, p.z)
	_clamp_center()
	queue_redraw()

func _gui_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		var t := e as InputEventScreenTouch
		if t.pressed:
			_touches[t.index] = t.position
		else:
			_touches.erase(t.index)
		_pinch_d = 0.0
		if _touches.size() >= 2:
			_dragging = false
		accept_event()
		return
	if e is InputEventScreenDrag:
		var d := e as InputEventScreenDrag
		_touches[d.index] = d.position
		if _touches.size() >= 2:
			var pts: Array = _touches.values()
			var nd: float = (pts[0] as Vector2).distance_to(pts[1])
			if _pinch_d > 0.0:
				set_zoom(zoom * nd / _pinch_d, ((pts[0] as Vector2) + (pts[1] as Vector2)) * 0.5)
			_pinch_d = nd
			_moved = 999.0
		accept_event()
		return
	if e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			set_zoom(zoom * 1.2, mb.position)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			set_zoom(zoom / 1.2, mb.position)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_dragging = true
				_press_pos = mb.position
				_moved = 0.0
			else:
				if _dragging and _moved < 12.0:
					var w := screen_to_world(mb.position)
					if _in_bounds(w):
						picked.emit(w)
				_dragging = false
		accept_event()
	elif e is InputEventMouseMotion and _dragging:
		var mm := e as InputEventMouseMotion
		_moved += mm.relative.length()
		if _touches.size() < 2:
			center -= mm.relative / px_per_m()
			_clamp_center()
			queue_redraw()
		accept_event()

func _in_bounds(w: Vector3) -> bool:
	return w.x >= WorldData.MAP_MIN.x and w.z >= WorldData.MAP_MIN.y and w.x <= WorldData.MAP_MIN.x + WorldData.MAP_SIZE.x and w.z <= WorldData.MAP_MIN.y + WorldData.MAP_SIZE.y

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.1, 0.16, 0.12))
	if tex:
		var tl := world_to_screen(Vector3(WorldData.MAP_MIN.x, 0, WorldData.MAP_MIN.y))
		var br := world_to_screen(Vector3(WorldData.MAP_MIN.x + WorldData.MAP_SIZE.x, 0, WorldData.MAP_MIN.y + WorldData.MAP_SIZE.y))
		draw_texture_rect(tex, Rect2(tl, br - tl), false)
	_draw_details()
	# GPS route
	if route.size() > 1:
		var pts := PackedVector2Array()
		for p in route:
			pts.append(world_to_screen(p))
		draw_polyline(pts, Color(0.05, 0.1, 0.2, 0.8), 9.0, true)
		draw_polyline(pts, Color(0.25, 0.85, 1.0), 5.0, true)
	# civic / service places (always visible, labelled when zoomed a bit)
	for pl in places:
		_poi_icon(pl, 1.3)
	# landmarks
	for poi in WorldData.POIS:
		var s := world_to_screen(poi.pos)
		var col: Color = ICONS.get(poi.kind, Color.WHITE)
		draw_circle(s, 9.0, Color(0, 0, 0, 0.6))
		draw_circle(s, 6.5, col)
		if font and zoom > 1.6:
			var name: String = poi.ar if lang_ar else poi.en
			draw_string_outline(font, s + Vector2(12, 6), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 5, Color(0, 0, 0, 0.85))
			draw_string(font, s + Vector2(12, 6), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(1, 1, 1))
	# waypoint pin
	if has_waypoint:
		var w := world_to_screen(waypoint)
		draw_line(w, w + Vector2(0, -34), Color(0, 0, 0, 0.7), 5.0)
		draw_line(w, w + Vector2(0, -34), Color(1, 0.25, 0.3), 3.0)
		draw_circle(w + Vector2(0, -36), 11.0, Color(0, 0, 0, 0.7))
		draw_circle(w + Vector2(0, -36), 8.5, Color(1, 0.25, 0.3))
		draw_circle(w, 4.0, Color(1, 0.25, 0.3))
	# player arrow (yaw: 0 = +Z = down on the map)
	var c := world_to_screen(player_pos)
	var fwd := Vector2(sin(player_yaw), cos(player_yaw))
	var right := Vector2(fwd.y, -fwd.x)
	var tri := PackedVector2Array([c + fwd * 16.0, c - fwd * 10.0 + right * 10.0, c - fwd * 5.0, c - fwd * 10.0 - right * 10.0])
	draw_circle(c, 18.0, Color(1, 0.75, 0.2, 0.25))
	draw_colored_polygon(tri, Color(1, 0.75, 0.2))
	draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[3], tri[0]]), Color(0, 0, 0, 0.8), 2.0)


func _text(p: Vector2, t: String, size: int, col: Color, center := true) -> void:
	if font == null:
		return
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x if center else 0.0
	var o := p - Vector2(w * 0.5, -size * 0.35)
	draw_string_outline(font, o, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, maxi(size / 4, 3), Color(0, 0, 0, 0.85))
	draw_string(font, o, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

func _visible_pt(s: Vector2, m := 40.0) -> bool:
	return s.x > -m and s.y > -m and s.x < size.x + m and s.y < size.y + m

func _poi_icon(pl: Dictionary, min_zoom: float) -> void:
	var s := world_to_screen(pl.pos)
	if not _visible_pt(s):
		return
	var col: Color = ICONS.get(pl.kind, Color.WHITE)
	draw_circle(s, 12.0, Color(0, 0, 0, 0.7))
	draw_circle(s, 10.0, col)
	_text(s + Vector2(0, -2), String(GLYPH.get(pl.kind, "•")), 15, Color(1, 1, 1))
	if zoom > min_zoom:
		_text(s + Vector2(0, 22), String(pl.ar if lang_ar else pl.en), 16, Color(1, 1, 1))

func _draw_details() -> void:
	var ppm := px_per_m()
	# street names along every road
	if ppm > 1.6 and street_lines.size() > 1:
		var fs := clampi(int(ppm * 3.2), 11, 22)
		for i in street_lines.size():
			var nm: String = (street_ar[i % street_ar.size()] if lang_ar else street_en[i % street_en.size()]) if street_ar.size() > 0 else ""
			nm = ("ش. " + nm) if lang_ar else (nm + " St.")
			for k in street_lines.size() - 1:
				var mid := (float(street_lines[k]) + float(street_lines[k + 1])) * 0.5
				# east-west road (z = line)
				var a := world_to_screen(Vector3(mid, 0, street_lines[i]))
				if _visible_pt(a):
					_text(a + Vector2(0, -fs * 0.1), nm, fs, Color(0.95, 0.92, 0.75))
				# north-south road (x = line), rotated text
				var b := world_to_screen(Vector3(street_lines[i], 0, mid))
				if _visible_pt(b) and font:
					var w := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
					draw_set_transform(b, -PI * 0.5, Vector2.ONE)
					draw_string_outline(font, Vector2(-w * 0.5, fs * 0.35), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.85))
					draw_string(font, Vector2(-w * 0.5, fs * 0.35), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.95, 0.92, 0.75))
					draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# captions inside compounds
	if ppm > 2.2:
		for lb in labels:
			var s := world_to_screen(lb.pos)
			if _visible_pt(s):
				_text(s, String(lb.ar if lang_ar else lb.en), 14, Color(1, 1, 1, 0.9))
	# building numbers
	if ppm > 5.0:
		for bd in buildings:
			var s := world_to_screen(bd.pos)
			if not _visible_pt(s) or int(bd.num) <= 0:
				continue
			draw_rect(Rect2(s - Vector2(13, 9), Vector2(26, 18)), Color(0.08, 0.15, 0.35, 0.9))
			_text(s, str(bd.num), 12, Color(1, 1, 1))
	# every shop: coloured dot, name when zoomed in
	if ppm > 2.0:
		for sl in shops:
			if String(sl.kind) != "shop":
				continue
			var s := world_to_screen(sl.pos)
			if not _visible_pt(s):
				continue
			var e: Array = sl.sign
			var col: Color = ARCH_COL.get(String(e[1]), Color(0.9, 0.9, 0.9))
			draw_circle(s, 4.5, Color(0, 0, 0, 0.7))
			draw_circle(s, 3.2, col)
			if ppm > 4.0:
				_text(s + Vector2(0, -10), shop_name(e, lang_ar), clampi(int(ppm * 1.5), 11, 16), col.lerp(Color.WHITE, 0.5))
