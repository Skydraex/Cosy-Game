class_name UiCameraIcon
extends Control
## Little round camera glyph (Photo Mode header).

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	var s := minf(size.x, size.y)
	var c := size * 0.5
	draw_circle(c + Vector2(0, s * 0.04), s * 0.5, UiStyle.PLUM.darkened(0.3))
	draw_circle(c, s * 0.5, UiStyle.PLUM)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color.WHITE
	sb.set_corner_radius_all(int(s * 0.08))
	draw_style_box(sb, Rect2(c + Vector2(-0.3, -0.17) * s, Vector2(0.6, 0.4) * s))
	draw_rect(Rect2(c + Vector2(-0.12, -0.25) * s, Vector2(0.18, 0.1) * s), Color.WHITE)
	draw_circle(c + Vector2(0, 0.03) * s, s * 0.13, UiStyle.PLUM)
	draw_circle(c + Vector2(0, 0.03) * s, s * 0.07, Color.WHITE)
