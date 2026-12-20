class_name UiDial
extends Control
## Day dial: a round window whose sky colour follows the hour, with the sun (day) or moon (night)
## travelling along an arc above a little hill horizon.

var hour := 12.0:
	set(v):
		if absf(v - hour) < 0.01: return
		hour = v
		queue_redraw()

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

static func sky_color(h: float) -> Color:
	var keys := [[0.0, Color("27305e")], [5.0, Color("2f3a70")], [6.5, Color("f4a46a")], [8.0, Color("8ec9ef")],
		[16.5, Color("8ec9ef")], [18.5, Color("f29a5f")], [20.0, Color("3a3f78")], [24.0, Color("27305e")]]
	for i in keys.size() - 1:
		var a: Array = keys[i]
		var b: Array = keys[i + 1]
		if h >= a[0] and h <= b[0]:
			return (a[1] as Color).lerp(b[1], (h - a[0]) / (b[0] - a[0]))
	return keys[0][1]

func _draw() -> void:
	var s := minf(size.x, size.y)
	var c := size * 0.5
	var r := s * 0.5
	draw_circle(c + Vector2(0, 2), r, Color(0, 0, 0, 0.15))
	draw_circle(c, r, UiStyle.WOOD_LIGHT)
	var inner := r - 4
	draw_circle(c, inner, sky_color(hour))
	var night := hour < 6.0 or hour >= 19.5
	# stars
	if night:
		for i in 6:
			var a := i * 1.7
			var p := c + Vector2(cos(a), -absf(sin(a))) * inner * (0.35 + 0.1 * (i % 3))
			draw_circle(p, 1.3, Color(1, 1, 1, 0.8))
	# body travels from left (east) to right over the arc
	var t := 0.0
	if not night:
		t = clampf((hour - 6.0) / 13.5, 0.0, 1.0)
	else:
		var hh := hour if hour >= 19.5 else hour + 24.0
		t = clampf((hh - 19.5) / 10.5, 0.0, 1.0)
	var ang := PI + t * PI
	var bp := c + Vector2(cos(ang), sin(ang)) * inner * 0.62 + Vector2(0, inner * 0.18)
	if night:
		draw_circle(bp, inner * 0.22, Color("f6f1d6"))
		draw_circle(bp + Vector2(inner * 0.1, -inner * 0.06), inner * 0.19, sky_color(hour))
	else:
		draw_circle(bp, inner * 0.3, Color(1.0, 0.85, 0.4, 0.35))
		draw_circle(bp, inner * 0.21, Color("ffd34f"))
	# hills
	var pts := PackedVector2Array()
	var n := 24
	for i in n + 1:
		var x := -inner + 2.0 * inner * i / n
		var y := inner * 0.32 + sin(i * 0.55) * inner * 0.07
		var lim := sqrt(maxf(inner * inner - x * x, 0.0))
		pts.append(c + Vector2(x, minf(y, lim)))
	for i in range(n, -1, -1):
		var x2 := -inner + 2.0 * inner * i / n
		var lim2 := sqrt(maxf(inner * inner - x2 * x2, 0.0))
		pts.append(c + Vector2(x2, lim2))
	var hill := UiStyle.LEAF.darkened(0.45 if night else 0.0)
	draw_colored_polygon(pts, hill)
	draw_arc(c, inner, 0, TAU, 48, UiStyle.WOOD_DARK, 2.0, true)
