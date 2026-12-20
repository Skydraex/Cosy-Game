class_name UiSpinner
extends Control
## Cozy loading spinner: a ring of leaves chasing each other.

var _t := 0.0

func _process(delta: float) -> void:
	_t += delta
	queue_redraw()

func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.36
	var n := 8
	for i in n:
		var a := TAU * i / n + _t * 2.4
		var phase := fposmod(_t * 1.6 - float(i) / n, 1.0)
		var s := lerpf(0.55, 1.0, 1.0 - phase)
		var p := c + Vector2(cos(a), sin(a)) * r
		var col := UiStyle.LEAF.lerp(UiStyle.GOLD, float(i) / n)
		draw_circle(p, 9.0 * s, col.darkened(0.25))
		draw_circle(p + Vector2(0, -1.5), 7.5 * s, col)
