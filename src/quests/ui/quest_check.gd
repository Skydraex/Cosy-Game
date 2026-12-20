class_name QuestCheck
extends Control
## Round objective checkbox: empty ring (open), soft grey ring (locked), green tick (done).
## state: "open" | "done" | "locked" | "star" (gold star — used for headers / turn-in).

var state := "open":
	set(v):
		if v == "done" and state != "done" and is_inside_tree(): _pop()
		state = v
		queue_redraw()
var diameter := 20.0
var _pop_t := 1.0

func _init(st := "open", d := 20.0) -> void:
	state = st
	diameter = d
	custom_minimum_size = Vector2(d, d)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER

func _pop() -> void:
	_pop_t = 0.0
	set_process(true)

func _process(delta: float) -> void:
	_pop_t += delta * 3.5
	queue_redraw()
	if _pop_t >= 1.0: set_process(false)

func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5 - 1.0
	var s := 1.0 + 0.35 * sin(clampf(_pop_t, 0.0, 1.0) * PI)
	r *= s
	match state:
		"done":
			draw_circle(c, r, UiStyle.LEAF)
			draw_arc(c, r, 0, TAU, 32, UiStyle.LEAF_DARK, 2.0, true)
			var pts := PackedVector2Array([c + Vector2(-0.45, 0.02) * r, c + Vector2(-0.12, 0.36) * r, c + Vector2(0.48, -0.34) * r])
			draw_polyline(pts, Color.WHITE, maxf(2.0, r * 0.28), true)
		"locked":
			draw_arc(c, r - 1, 0, TAU, 32, Color(UiStyle.INK_SOFT, 0.35), 2.0, true)
		"ember":
			# a little flame drop (Hearth Token)
			draw_circle(c + Vector2(0, r * 0.28), r * 0.62, Color("f39b3a"))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.58, r * 0.12), c + Vector2(0, -r * 0.98), c + Vector2(r * 0.58, r * 0.12)]), Color("f39b3a"))
			draw_circle(c + Vector2(0, r * 0.38), r * 0.3, Color("ffe08a"))
		"bundle":
			# woven basket badge
			draw_circle(c, r, Color("fff4d6"))
			draw_arc(c, r - 1, 0, TAU, 28, UiStyle.GOLD_DARK, 2.0, true)
			var bw := r * 1.1
			draw_rect(Rect2(c + Vector2(-bw * 0.5, -r * 0.1), Vector2(bw, r * 0.6)), Color("c98b4a"))
			draw_arc(c + Vector2(0, -r * 0.1), bw * 0.42, PI, TAU, 12, Color("8a5a36"), 2.0, true)
			draw_line(c + Vector2(-bw * 0.5, r * 0.2), c + Vector2(bw * 0.5, r * 0.2), Color("8a5a36"), 1.2)
		"heart":
			var hp := PackedVector2Array()
			for i in 33:
				var t := TAU * i / 32.0
				var x := 16.0 * pow(sin(t), 3)
				var y := -(13.0 * cos(t) - 5.0 * cos(2 * t) - 2.0 * cos(3 * t) - cos(4 * t))
				hp.append(c + Vector2(x, y + 1.5) * (r / 17.0))
			draw_colored_polygon(hp, UiStyle.BERRY)
			draw_polyline(hp, UiStyle.BERRY_DARK, 1.5, true)
		"star":
			var pts := PackedVector2Array()
			for i in 10:
				var a := -PI / 2 + i * PI / 5
				var rr := r if i % 2 == 0 else r * 0.48
				pts.append(c + Vector2(cos(a), sin(a)) * rr)
			draw_colored_polygon(pts, UiStyle.GOLD)
			pts.append(pts[0])
			draw_polyline(pts, UiStyle.GOLD_DARK, 1.5, true)
		_:
			draw_circle(c, r, Color("fffaf0"))
			draw_arc(c, r - 1, 0, TAU, 32, UiStyle.WOOD_LIGHT, 2.5, true)
