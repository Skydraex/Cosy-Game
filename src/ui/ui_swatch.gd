class_name UiSwatch
extends Button
## Round colour swatch button with a selection ring.

var color := Color.WHITE:
	set(v):
		color = v
		queue_redraw()
var selected := false:
	set(v):
		selected = v
		queue_redraw()

func _init() -> void:
	custom_minimum_size = Vector2(46, 46)
	flat = true
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		add_theme_stylebox_override(st, StyleBoxEmpty.new())
	var f := StyleBoxFlat.new()
	f.draw_center = false
	f.border_color = UiStyle.GOLD
	f.set_border_width_all(3)
	f.set_corner_radius_all(30)
	f.set_expand_margin_all(2)
	add_theme_stylebox_override("focus", f)

func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5 - 4
	if selected:
		draw_circle(c, r + 4, UiStyle.WOOD_DARK)
		draw_circle(c, r + 1, Color.WHITE)
	else:
		draw_circle(c + Vector2(0, 2), r, Color(0, 0, 0, 0.12))
		draw_circle(c, r, Color("e6d3b1"))
	var inner := r - (4 if selected else 3)
	draw_circle(c, inner, color)
	draw_circle(c + Vector2(-inner * 0.3, -inner * 0.35), inner * 0.28, Color(1, 1, 1, 0.28))
	if is_hovered() and not selected:
		draw_arc(c, r + 2, 0, TAU, 32, UiStyle.WOOD_LIGHT, 2.0, true)
