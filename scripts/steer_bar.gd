extends Control
## v51: motorcycle touch steering bar (left thumb). Touch / slide left or
## right of the centre: the further out, the more lock. Let go = straight.
var value := 0.0        # -1 (full left) .. 1 (full right)
var pressed := false
const COL := Color(0.92, 0.93, 0.95, 0.62)
const HOT := Color(1.0, 0.78, 0.30, 0.95)

func set_from_x(x: float) -> void:
	value = clampf((x - size.x * 0.5) / (size.x * 0.40), -1.0, 1.0)
	queue_redraw()

func release() -> void:
	value = 0.0
	pressed = false
	queue_redraw()

func _draw() -> void:
	var w := size.x
	var h := size.y
	var cy := h * 0.5
	var ah := h * 0.62          # arrow head height
	var aw := h * 0.42          # arrow head length
	for side in [-1.0, 1.0]:
		var hot: bool = value * side > 0.05
		var col := HOT if hot else COL
		var tip_x: float = w * 0.5 + side * (w * 0.5 - 6.0)
		var base_x: float = tip_x - side * aw
		var tri := PackedVector2Array([Vector2(tip_x, cy), Vector2(base_x, cy - ah * 0.5), Vector2(base_x, cy + ah * 0.5)])
		# thin dark outline so it reads on bright roads
		var sh := PackedVector2Array()
		for q in tri: sh.append(q + Vector2(0, 2))
		draw_colored_polygon(sh, Color(0, 0, 0, 0.35))
		draw_colored_polygon(tri, col)
		# bars, getting shorter toward the centre
		var x: float = base_x - side * h * 0.16
		var bh := ah * 0.40
		for k in 3:
			var bw := h * (0.075 - k * 0.012)
			draw_rect(Rect2(x - bw * 0.5, cy - bh * 0.5, bw, bh), col)
			x -= side * h * 0.14
			bh *= 0.80
		# dots up to the centre
		while (x - w * 0.5) * side > h * 0.10:
			draw_circle(Vector2(x, cy), h * 0.055, col)
			x -= side * h * 0.17
	# live marker where the thumb is
	if pressed or absf(value) > 0.01:
		var mx := w * 0.5 + value * w * 0.40
		draw_circle(Vector2(mx, cy), h * 0.20, Color(0, 0, 0, 0.35))
		draw_circle(Vector2(mx, cy), h * 0.15, HOT)
