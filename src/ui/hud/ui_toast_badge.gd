class_name UiToastBadge
extends Control
## Small round glyph for toasts: good = tick, warn = "!", info = "i".

var kind := "info"
var color := UiStyle.SKY

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	var s := minf(size.x, size.y)
	var c := size * 0.5
	draw_circle(c + Vector2(0, 1.5), s * 0.5, color.darkened(0.3))
	draw_circle(c, s * 0.5, color)
	var w := s * 0.11
	match kind:
		"good":
			draw_polyline(PackedVector2Array([c + Vector2(-0.22, 0.0) * s, c + Vector2(-0.05, 0.17) * s, c + Vector2(0.24, -0.16) * s]), Color.WHITE, w, true)
		"warn":
			draw_line(c + Vector2(0, -0.24) * s, c + Vector2(0, 0.06) * s, Color.WHITE, w, true)
			draw_circle(c + Vector2(0, 0.2) * s, w * 0.6, Color.WHITE)
		_:
			draw_circle(c + Vector2(0, -0.2) * s, w * 0.6, Color.WHITE)
			draw_line(c + Vector2(0, -0.04) * s, c + Vector2(0, 0.24) * s, Color.WHITE, w, true)
