class_name SparkGraph
extends Control
## Small lightweight line graph. Data is pushed every simulation tick and drawn
## with a filled polygon + line, no textures.

var data: Array[float] = []
var max_points := 48
var color := Color("#2ce8f5")
var fill_alpha := 0.18
var auto_scale := true
var fixed_max := 100.0
var label_text := ""


func _init() -> void:
	custom_minimum_size = Vector2(0, 84)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func push(v: float) -> void:
	data.append(v)
	while data.size() > max_points:
		data.pop_front()
	queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, Color("#0b1724"))
	# Grid
	var grid := Color(1, 1, 1, 0.05)
	for i in range(1, 4):
		var y := r.size.y * i / 4.0
		draw_line(Vector2(0, y), Vector2(r.size.x, y), grid, 1.0)
	if data.size() < 2:
		if label_text != "":
			draw_string(ThemeDB.fallback_font, Vector2(8, r.size.y / 2.0), label_text,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.35))
		return
	var maxv := fixed_max
	if auto_scale:
		maxv = 1.0
		for v in data:
			maxv = maxf(maxv, v)
		maxv *= 1.15
	var pts := PackedVector2Array()
	var step := r.size.x / maxf(1.0, float(max_points - 1))
	var start := max_points - data.size()
	for i in range(data.size()):
		var x := (start + i) * step
		var y := r.size.y - clampf(data[i] / maxv, 0.0, 1.0) * (r.size.y - 6.0) - 3.0
		pts.append(Vector2(x, y))
	# Fill under the line
	var poly := pts.duplicate()
	poly.append(Vector2(pts[pts.size() - 1].x, r.size.y))
	poly.append(Vector2(pts[0].x, r.size.y))
	draw_colored_polygon(poly, Color(color.r, color.g, color.b, fill_alpha))
	draw_polyline(pts, color, 2.0, true)
	draw_circle(pts[pts.size() - 1], 3.0, color)
	if label_text != "":
		draw_string(ThemeDB.fallback_font, Vector2(8, 14), label_text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.45))
