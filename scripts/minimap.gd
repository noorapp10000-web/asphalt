extends Control
## v26 minimap: the city's baked top-down map image, rotated so the car always
## points up, with the GPS route on top. Replaces the old minimap that
## re-rendered the whole 3D city through a second camera every 3rd frame
## (about a third of all draw calls on a phone) — this costs 2-3 draws.

const WorldData := preload("res://scripts/world_data.gd")

var tex: Texture2D
var metres := 140.0           # metres shown across the control
var tex_px_per_m := 2.0       # city.gd builds the map image at 2 px / m
var player_pos := Vector3.ZERO
var forward := Vector3.BACK   # car +Z
var route := PackedVector3Array()
var route_on := false
## v53: extra map layers (no more painted ribbons on the real road).
##   lines: [[PackedVector3Array, Color, width_px, closed], ...]
##   marks: [[Vector3, Color, radius_px, outline], ...]
var lines: Array = []
var marks: Array = []

func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func update_view(pos: Vector3, fwd: Vector3, r: PackedVector3Array, show_route: bool) -> void:
	player_pos = pos
	forward = fwd
	route = r
	route_on = show_route
	queue_redraw()

func _tex_px(p: Vector3) -> Vector2:
	return Vector2(p.x - WorldData.MAP_MIN.x, p.z - WorldData.MAP_MIN.y) * tex_px_per_m

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.17, 0.27, 0.15))
	if tex == null:
		return
	var s := size.x / metres / tex_px_per_m
	var a := atan2(forward.z, forward.x)
	draw_set_transform(size * 0.5, -PI * 0.5 - a, Vector2(s, s))
	var me := _tex_px(player_pos)
	draw_texture(tex, -me)
	for l in lines:
		var lp: PackedVector3Array = l[0]
		if lp.size() < 2:
			continue
		var pts2 := PackedVector2Array()
		for p in lp:
			pts2.append(_tex_px(p) - me)
		if l.size() > 3 and bool(l[3]):
			pts2.append(pts2[0])
		var w := float(l[2])
		draw_polyline(pts2, Color(0, 0, 0, 0.45), (w + 2.0) / s, true)
		draw_polyline(pts2, l[1], w / s, true)
	if route_on and route.size() > 1:
		var pts := PackedVector2Array()
		for p in route:
			pts.append(_tex_px(p) - me)
		draw_polyline(pts, Color(0, 0, 0, 0.45), 6.0 / s, true)
		draw_polyline(pts, Color(0.2, 0.75, 1.0, 0.95), 4.0 / s, true)
		draw_circle(pts[pts.size() - 1], 6.0 / s, Color(1, 0.3, 0.35))
	for m in marks:
		var c2 := _tex_px(m[0]) - me
		var r := float(m[2]) / s
		if m.size() > 3 and bool(m[3]):
			draw_circle(c2, r + 1.5 / s, Color(0, 0, 0, 0.7))
		draw_circle(c2, r, m[1])
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# player arrow
	var c := size * 0.5
	var k := size.x / 190.0
	var tri := PackedVector2Array([c + Vector2(0, -9) * k, c + Vector2(6.5, 7) * k, c + Vector2(0, 3.5) * k, c + Vector2(-6.5, 7) * k])
	draw_colored_polygon(tri, Color(1, 0.75, 0.2))
	draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[3], tri[0]]), Color(0, 0, 0, 0.6), 1.2, true)
