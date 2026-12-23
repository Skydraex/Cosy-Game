class_name TableUi
extends RefCounted
## Shared look for the tavern table games (P30): a felt-and-walnut table panel docked at the bottom of the screen so the
## seated table camera stays visible above it, player plates, chunky buttons and animated callouts.

const FELT := Color("2f6b4f")
const FELT_DARK := Color("234f3b")
const WALNUT := Color("5b3a26")
const WALNUT_LIGHT := Color("8a5a3c")
const BRASS := Color("e0b550")
const CREAM := Color("fdf3dc")
const EMBER := Color("ff9a3c")
const GUST := Color("8fc1e3")

## Re-dock a UiPanel's window: bottom centre, full table width, no screen dim (the 3D table is the backdrop).
static func dock_bottom(p: UiPanel, height: float) -> void:
	var c := p.win.get_parent() as Control
	c.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	c.offset_top = -height - 18.0
	c.offset_bottom = -18.0
	for ch in p.get_children():
		if ch is ColorRect: (ch as ColorRect).color = Color(0, 0, 0, 0)    # no dim, and clicks outside do nothing
	p.win.card.add_theme_stylebox_override("panel", felt_box())   # UiWindow draws its background on .card

## Re-dock as a side card on the right (AD r73): the table, the dice on the baize and the other players stay in view.
static func dock_side(p: UiPanel, width: float) -> void:
	var c := p.win.get_parent() as Control
	c.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	c.offset_left = -width - 22.0
	c.offset_right = -22.0
	c.offset_top = 22.0
	c.offset_bottom = -22.0
	for ch in p.get_children():
		if ch is ColorRect: (ch as ColorRect).color = Color(0, 0, 0, 0)
	p.win.card.add_theme_stylebox_override("panel", felt_box())   # UiWindow draws its background on .card

## Round portrait medallion: the villager's portrait colour with their initial (the player gets a lantern).
static func draw_medallion(ci: CanvasItem, c: Vector2, r: float, col: Color, initial: String, active: bool) -> void:
	if active: ci.draw_circle(c, r + 5.0, Color(EMBER, 0.55))
	ci.draw_circle(c, r + 2.5, WALNUT)
	ci.draw_circle(c, r, col)
	ci.draw_circle(c + Vector2(-r * 0.3, -r * 0.35), r * 0.45, Color(1, 1, 1, 0.18))
	if initial == "":
		draw_lantern(ci, c, r * 1.3, 0.9, Color("ffcf6a"))
	else:
		var f := UiStyle.font("bold")
		ci.draw_string(f, c + Vector2(-r, r * 0.38), initial, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, int(r * 1.1), CREAM)

## Hanging brass lantern whose flame grows with `level` 0..1 (the pot); `gust` 0..1 blows it sideways and dims it.
static func draw_lantern_flame(ci: CanvasItem, c: Vector2, h: float, level: float, gust: float, t: float) -> void:
	var w := h * 0.62
	# hook + cap
	ci.draw_line(c + Vector2(0, -h * 0.62), c + Vector2(0, -h * 0.5), WALNUT, 4.0)
	ci.draw_arc(c + Vector2(0, -h * 0.66), h * 0.06, 0.0, TAU, 12, BRASS, 3.0)
	var cap := PackedVector2Array([c + Vector2(-w * 0.5, -h * 0.38), c + Vector2(w * 0.5, -h * 0.38), c + Vector2(w * 0.22, -h * 0.5), c + Vector2(-w * 0.22, -h * 0.5)])
	ci.draw_colored_polygon(cap, BRASS.darkened(0.15))
	# glass + warm glow inside
	var glass := Rect2(c + Vector2(-w * 0.42, -h * 0.38), Vector2(w * 0.84, h * 0.7))
	var glow := clampf(level, 0.0, 1.0) * (1.0 - gust * 0.8)
	ci.draw_rect(glass, Color(0.13, 0.1, 0.09))
	if glow > 0.0:
		ci.draw_circle(glass.get_center() + Vector2(0, h * 0.1), w * (0.25 + 0.4 * glow), Color(1.0, 0.6, 0.2, 0.28 * glow))
	# the flame: three nested teardrops, height follows the pot
	if level > 0.01 and gust < 0.95:
		var base := Vector2(c.x + gust * w * 0.25, glass.end.y - h * 0.06)
		var fh := h * (0.12 + 0.48 * clampf(level, 0.0, 1.0)) * (1.0 + 0.06 * sin(t * 13.0) + 0.04 * sin(t * 21.0 + 1.3))
		var cols := [Color(1.0, 0.36, 0.08, 0.9), Color(1.0, 0.64, 0.16, 0.95), Color(1.0, 0.92, 0.58, 1.0)]
		for li in 3:
			var hh := fh * (1.0 - li * 0.26)
			var ww := (w * 0.36) * (1.0 - li * 0.3) * (0.7 + 0.3 * level)
			var pts := PackedVector2Array()
			for k in 17:
				var a := float(k) / 16.0
				var half := ww * 0.5 * sin(PI * (1.0 - a * 0.92)) * (1.0 - a * 0.35)
				pts.append(base + Vector2(-half + (sin(t * 6.0 + a * 4.0) * 2.0 + gust * 14.0) * a, -hh * a))
			for k in range(16, -1, -1):
				var a2 := float(k) / 16.0
				var half2 := ww * 0.5 * sin(PI * (1.0 - a2 * 0.92)) * (1.0 - a2 * 0.35)
				pts.append(base + Vector2(half2 + (sin(t * 6.0 + a2 * 4.0) * 2.0 + gust * 14.0) * a2, -hh * a2))
			ci.draw_colored_polygon(pts, cols[li])
	ci.draw_rect(glass, BRASS, false, 3.0)
	for x in [-0.14, 0.14]:
		ci.draw_line(Vector2(glass.position.x + glass.size.x * (0.5 + x), glass.position.y), Vector2(glass.position.x + glass.size.x * (0.5 + x), glass.end.y), Color(BRASS, 0.5), 1.5)
	ci.draw_rect(Rect2(c + Vector2(-w * 0.5, h * 0.32), Vector2(w, h * 0.08)), BRASS.darkened(0.15))

static func felt_box() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = FELT
	s.border_color = WALNUT
	s.set_border_width_all(10)
	s.set_corner_radius_all(26)
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 14
	s.shadow_offset = Vector2(0, 6)
	s.content_margin_left = 26; s.content_margin_right = 26; s.content_margin_top = 18; s.content_margin_bottom = 18
	return s

static func plate_box(active: bool, accent: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = CREAM if active else Color(CREAM, 0.78)
	s.border_color = accent if active else WALNUT_LIGHT
	s.set_border_width_all(4 if active else 2)
	s.set_corner_radius_all(16)
	s.shadow_color = Color(accent, 0.55) if active else Color(0, 0, 0, 0.2)
	s.shadow_size = 10 if active else 3
	s.content_margin_left = 14; s.content_margin_right = 14; s.content_margin_top = 8; s.content_margin_bottom = 8
	return s

## Big rounded wooden button with a coloured face (Roll = ember, Bank = brass).
static func big_button(text: String, face: Color, w := 170.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(w, 64)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", UiStyle.font("bold"))
	b.add_theme_font_size_override("font_size", 26)
	for st in [["normal", face, 0], ["hover", face.lightened(0.12), 0], ["pressed", face.darkened(0.12), 3], ["disabled", Color(0.55, 0.5, 0.45), 0]]:
		var s := StyleBoxFlat.new()
		s.bg_color = st[1]
		s.border_color = WALNUT
		s.set_border_width_all(4)
		s.border_width_bottom = 9 - int(st[2])
		s.set_corner_radius_all(18)
		s.content_margin_top = 6 + int(st[2])
		b.add_theme_stylebox_override(st[0], s)
	b.add_theme_color_override("font_color", CREAM)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.55))
	b.add_theme_color_override("font_outline_color", WALNUT)
	b.add_theme_constant_override("outline_size", 8)
	UiStyle.juice(b)
	return b

## A label that pops in big over `host`, floats up and fades: "GUST!", "+14 banked", "Your turn".
static func callout(host: Control, text: String, col: Color, size := 46) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", UiStyle.font("bold"))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", WALNUT)
	l.add_theme_constant_override("outline_size", 12)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(l)
	l.size = Vector2(host.size.x, size * 1.4)
	l.position = Vector2(0, host.size.y * 0.35 - size * 0.7)
	l.pivot_offset = l.size * 0.5
	l.scale = Vector2(0.4, 0.4)
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector2(1.08, 1.08), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "scale", Vector2.ONE, 0.1)
	tw.tween_interval(0.55)
	tw.parallel().tween_property(l, "position:y", l.position.y - 40.0, 0.9).set_delay(0.3)
	tw.tween_property(l, "modulate:a", 0.0, 0.35)
	tw.tween_callback(l.queue_free)

## Little lantern icon (filled up to `fill` 0..1) drawn on a CanvasItem: used for score pips.
static func draw_lantern(ci: CanvasItem, c: Vector2, s: float, fill: float, glow: Color) -> void:
	var body := Rect2(c + Vector2(-0.32, -0.42) * s, Vector2(0.64, 0.84) * s)
	ci.draw_rect(Rect2(c + Vector2(-0.18, -0.6) * s, Vector2(0.36, 0.14) * s), WALNUT)
	ci.draw_rect(body, Color(WALNUT, 0.9))
	var inner := body.grow(-0.08 * s)
	ci.draw_rect(inner, Color(0.16, 0.12, 0.1))
	if fill > 0.0:
		var h := inner.size.y * clampf(fill, 0.0, 1.0)
		ci.draw_rect(Rect2(inner.position + Vector2(0, inner.size.y - h), Vector2(inner.size.x, h)), glow)
		ci.draw_circle(inner.get_center() + Vector2(0, inner.size.y * 0.15), inner.size.x * 0.32, Color(1, 0.95, 0.7, 0.85 * fill))
	ci.draw_rect(Rect2(c + Vector2(-0.4, 0.42) * s, Vector2(0.8, 0.1) * s), WALNUT)
