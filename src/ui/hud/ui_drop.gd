class_name UiDrop
extends Control
## Water droplet glyph.

var color := UiStyle.SKY

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	var w := size.x
	var h := size.y
	var c := Vector2(w * 0.5, h * 0.62)
	var r := minf(w, h) * 0.36
	var pts := PackedVector2Array()
	pts.append(Vector2(w * 0.5, h * 0.06))
	for i in 17:
		var a := -0.25 * PI + i * (1.5 * PI / 16.0)
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	draw_colored_polygon(pts, color.darkened(0.2))
	var inner := PackedVector2Array()
	for p in pts: inner.append(c + (p - c) * 0.82 + Vector2(0, -1))
	draw_colored_polygon(inner, color)
	draw_circle(c + Vector2(-r * 0.35, -r * 0.1), r * 0.18, Color(1, 1, 1, 0.6))
