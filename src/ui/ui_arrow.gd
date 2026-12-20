class_name UiArrow
extends Control
## Chunky right-pointing arrow (upgrade strips, "from → to" displays).

var color := UiStyle.GOLD

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	var h := size.y
	var w := size.x
	var pts := PackedVector2Array([Vector2(0, h * 0.32), Vector2(w * 0.55, h * 0.32), Vector2(w * 0.55, h * 0.08),
		Vector2(w, h * 0.5), Vector2(w * 0.55, h * 0.92), Vector2(w * 0.55, h * 0.68), Vector2(0, h * 0.68)])
	var sh := PackedVector2Array()
	for p in pts: sh.append(p + Vector2(0, 3))
	draw_colored_polygon(sh, color.darkened(0.35))
	draw_colored_polygon(pts, color)
