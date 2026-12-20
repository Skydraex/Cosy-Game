class_name UiTitleLogo
extends Control
## Animated "Hearthvale" wordmark: chunky cream letters with a wood outline that gently bob in a wave,
## a little sprout on top and a ribbon subtitle.

var text := "Hearthvale"
var subtitle := "a cozy valley to share"
var font_size := 132
var _t := 0.0
var _intro := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(820, 250)

func _process(delta: float) -> void:
	_t += delta
	_intro = minf(1.0, _intro + delta * 1.2)
	queue_redraw()

func _draw() -> void:
	var f := UiStyle.font("bold")
	var fs := font_size
	var widths: Array[float] = []
	var total := 0.0
	for ch in text:
		var w := f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		widths.append(w)
		total += w
	var x := (size.x - total) * 0.5
	var base_y := size.y * 0.58
	for i in text.length():
		var ch := text[i]
		var appear := clampf(_intro * 2.2 - i * 0.09, 0.0, 1.0)
		var pop := _ease_back(appear)
		var bob := sin(_t * 2.2 - i * 0.55) * 6.0
		var y := base_y + bob + (1.0 - pop) * 40.0
		var pos := Vector2(x, y)
		var a := appear
		# soft drop shadow
		draw_string_outline(f, pos + Vector2(0, 12), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 26, Color(0.25, 0.14, 0.05, 0.25 * a))
		# outer leaf rim then wood outline
		draw_string_outline(f, pos, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 30, Color(UiStyle.CREAM, 0.95 * a))
		draw_string_outline(f, pos, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 18, Color(UiStyle.WOOD_DARK, a))
		# fill: warm cream with a slight per-letter tint
		var fill := UiStyle.CREAM.lerp(Color("ffe2a6"), 0.35 + 0.25 * sin(i * 1.3))
		draw_string(f, pos, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(fill, a))
		# highlight band
		draw_string(f, pos + Vector2(0, -3), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.0))
		if i == 0:
			_draw_sprout(pos + Vector2(widths[0] * 0.5, -fs * 0.72), a)
		x += widths[i]
	# subtitle ribbon
	if subtitle != "":
		var sf := UiStyle.font("head")
		var ss := 30
		var sw := sf.get_string_size(subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, ss).x
		var ra := clampf(_intro * 2.0 - 1.0, 0.0, 1.0)
		var rect := Rect2(Vector2((size.x - sw) * 0.5 - 34, base_y + 34), Vector2(sw + 68, 52))
		var sb := UiStyle.lip_box(Color(UiStyle.LEAF, ra), Color(UiStyle.LEAF_DARK, ra), 26, 6)
		sb.shadow_color = Color(0, 0, 0, 0.15 * ra)
		draw_style_box(sb, rect)
		var tp := Vector2(rect.position.x + 34, rect.position.y + 36)
		draw_string_outline(sf, tp, subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, ss, 6, Color(UiStyle.LEAF_DARK, ra))
		draw_string(sf, tp, subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, ss, Color(1, 1, 1, ra))

func _draw_sprout(p: Vector2, a: float) -> void:
	var sway := sin(_t * 1.6) * 0.18
	var stem_top := p + Vector2(sin(sway) * 20, -26)
	draw_line(p + Vector2(0, 6), stem_top, Color(UiStyle.WOOD_DARK, a), 9.0, true)
	draw_line(p + Vector2(0, 6), stem_top, Color(UiStyle.LEAF_DARK, a), 5.0, true)
	_leaf(stem_top, -0.6 + sway, a, 1.0)
	_leaf(stem_top, PI + 0.6 + sway, a, 0.8)

func _leaf(at: Vector2, ang: float, a: float, s: float) -> void:
	var pts := PackedVector2Array()
	var n := 18
	for k in n + 1:
		var t := float(k) / n
		var w := sin(t * PI) * 11.0 * s
		pts.append(Vector2(t * 34.0 * s, -w))
	for k in range(n, -1, -1):
		var t := float(k) / n
		var w := sin(t * PI) * 11.0 * s
		pts.append(Vector2(t * 34.0 * s, w * 0.6))
	var xf := Transform2D(ang, at)
	var outline := PackedVector2Array()
	for q in pts: outline.append(xf * q)
	draw_colored_polygon(outline, Color(UiStyle.LEAF, a))
	outline.append(outline[0])
	draw_polyline(outline, Color(UiStyle.WOOD_DARK, a), 3.0, true)
	draw_line(xf * Vector2(2, 0), xf * Vector2(28 * s, 0), Color(UiStyle.LEAF_LIGHT, a), 2.0, true)

static func _ease_back(t: float) -> float:
	var c1 := 1.70158
	var c3 := c1 + 1.0
	return 1.0 + c3 * pow(t - 1.0, 3) + c1 * pow(t - 1.0, 2)
