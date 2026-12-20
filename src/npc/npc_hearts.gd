class_name NpcHearts
extends Control
## Five friendship hearts: `level` (1..5) full hearts, the next one filling with `progress` (0..1).

const COUNT := 5
const SIZE := 26.0
const GAP := 6.0
const FILL := Color("e2607a")
const FILL_LIGHT := Color("f59aac")
const EMPTY := Color("ead8b8")
const OUTLINE := Color("9a4256")

var level := 1
var progress := 0.0
var _shown := 0.0
var _pulse := 0.0

func _init() -> void:
	custom_minimum_size = Vector2(COUNT * SIZE + (COUNT - 1) * GAP, SIZE + 4)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func set_value(p_level: int, p_progress: float) -> void:
	var new_total := float(p_level) + clampf(p_progress, 0.0, 1.0)
	if new_total > float(level) + progress + 0.001 and is_inside_tree():
		_pulse = 1.0
	level = clampi(p_level, 0, COUNT)
	progress = clampf(p_progress, 0.0, 1.0)
	if not is_inside_tree(): _shown = float(level) + progress
	queue_redraw()

func _process(delta: float) -> void:
	var target := float(level) + (progress if level < COUNT else 0.0)
	if not is_equal_approx(_shown, target) or _pulse > 0.0:
		_shown = move_toward(_shown, target, delta * 1.5)
		_pulse = maxf(0.0, _pulse - delta * 1.6)
		queue_redraw()

func _draw() -> void:
	for i in COUNT:
		var c := Vector2(i * (SIZE + GAP) + SIZE * 0.5, SIZE * 0.5 + 2)
		var fill := clampf(_shown - i, 0.0, 1.0)
		var s := SIZE * (1.0 + (0.18 * sin(_pulse * PI) if i == int(_shown) - 1 or i == int(_shown) else 0.0))
		var pts := _heart(c, s)
		draw_colored_polygon(_heart(c, s + 4.0), OUTLINE)
		draw_colored_polygon(pts, EMPTY)
		if fill > 0.0:
			# fill from the bottom up by clipping the heart against a rect
			var clip := PackedVector2Array([Vector2(c.x - s, c.y + s * 0.6 - s * 1.2 * fill), Vector2(c.x + s, c.y + s * 0.6 - s * 1.2 * fill),
				Vector2(c.x + s, c.y + s), Vector2(c.x - s, c.y + s)])
			var parts := Geometry2D.intersect_polygons(pts, clip)
			for p in parts:
				draw_colored_polygon(p, FILL)
			if fill >= 1.0:
				draw_circle(c + Vector2(-s * 0.2, -s * 0.12), s * 0.09, FILL_LIGHT)

static func _heart(c: Vector2, s: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 40:
		var t := TAU * i / 40.0
		var x := 16.0 * pow(sin(t), 3)
		var y := 13.0 * cos(t) - 5.0 * cos(2 * t) - 2.0 * cos(3 * t) - cos(4 * t)
		pts.append(c + Vector2(x, -y - 2.0) * (s / 34.0))
	return pts
