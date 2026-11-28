extends Control
## v29 — on-foot virtual joystick (bottom-left while walking).
var pressed := false
var knob := Vector2.ZERO    # -1..1, y down = backwards

func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5
	draw_circle(c, r, Color(0, 0, 0, 0.35))
	draw_arc(c, r - 2.0, 0, TAU, 64, Color(1, 0.84, 0.45, 0.75 if pressed else 0.45), 3.0, true)
	for a in 4:
		var dir := Vector2.from_angle(a * PI * 0.5)
		var tip := c + dir * r * 0.82
		var side := dir.orthogonal() * r * 0.07
		draw_colored_polygon(PackedVector2Array([tip, tip - dir * r * 0.12 + side, tip - dir * r * 0.12 - side]), Color(1, 1, 1, 0.5))
	var k := c + knob * r * 0.6
	draw_circle(k, r * 0.34, Color(1, 1, 1, 0.85 if pressed else 0.6))
	draw_circle(k, r * 0.26, Color(0.12, 0.12, 0.14, 0.55))
