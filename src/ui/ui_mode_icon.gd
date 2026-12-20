class_name UiModeIcon
extends Control
## Little round badge icons drawn in code: "solo" (villager), "host" (house), "join" (two villagers),
## plus a few generic glyphs used around the HUD ("coin", "sun", "moon", "chat", "people").

var kind := "solo":
	set(v):
		kind = v
		queue_redraw()
var color := UiStyle.LEAF:
	set(v):
		color = v
		queue_redraw()
var ring := true

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	var s := minf(size.x, size.y)
	var c := size * 0.5
	var r := s * 0.5
	if ring:
		draw_circle(c + Vector2(0, s * 0.04), r - 1, color.darkened(0.3))
		draw_circle(c, r - 1, color)
		draw_circle(c, r - s * 0.09, color.lightened(0.12))
	var ink := Color.WHITE
	var u := s / 64.0
	match kind:
		"solo":
			_person(c + Vector2(0, 2) * u, u, ink)
		"join":
			_person(c + Vector2(-9, 3) * u, u * 0.8, Color(ink, 0.85))
			_person(c + Vector2(9, 3) * u, u * 0.8, ink)
		"host":
			var roof := PackedVector2Array([c + Vector2(-18, -2) * u, c + Vector2(0, -18) * u, c + Vector2(18, -2) * u])
			draw_colored_polygon(roof, ink)
			draw_rect(Rect2(c + Vector2(-13, -3) * u, Vector2(26, 19) * u), ink)
			draw_rect(Rect2(c + Vector2(-4, 5) * u, Vector2(8, 11) * u), color.darkened(0.15))
			draw_rect(Rect2(c + Vector2(7, -14) * u, Vector2(4, 8) * u), ink)
		"coin":
			draw_circle(c, r * 0.92, UiStyle.GOLD_DARK)
			draw_circle(c + Vector2(0, -s * 0.03), r * 0.86, UiStyle.GOLD)
			draw_circle(c + Vector2(0, -s * 0.03), r * 0.6, Color("ffd36e"))
			draw_rect(Rect2(c + Vector2(-s * 0.06, -s * 0.24), Vector2(s * 0.12, s * 0.42)), UiStyle.GOLD_DARK)
		"people":
			_person(c + Vector2(-6, 2) * u, u * 0.7, Color(ink, 0.85))
			_person(c + Vector2(7, 2) * u, u * 0.7, ink)
		"chat":
			var sb := StyleBoxFlat.new()
			sb.bg_color = ink
			sb.set_corner_radius_all(int(8 * u))
			draw_style_box(sb, Rect2(c + Vector2(-17, -13) * u, Vector2(34, 22) * u))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-9, 8) * u, c + Vector2(-12, 17) * u, c + Vector2(0, 8) * u]), ink)

func _person(p: Vector2, u: float, col: Color) -> void:
	draw_circle(p + Vector2(0, -10) * u, 8 * u, col)
	var body := StyleBoxFlat.new()
	body.bg_color = col
	body.corner_radius_top_left = int(12 * u)
	body.corner_radius_top_right = int(12 * u)
	body.corner_radius_bottom_left = int(3 * u)
	body.corner_radius_bottom_right = int(3 * u)
	draw_style_box(body, Rect2(p + Vector2(-13, 0) * u, Vector2(26, 16) * u))
