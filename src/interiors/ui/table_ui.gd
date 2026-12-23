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
static func draw_medallion(ci: CanvasItem, c: Vector2, r: float, col: Color, initial: String, active: bool, face: Texture2D = null) -> void:
	if active: ci.draw_circle(c, r + 5.0, Color(EMBER, 0.55))
	ci.draw_circle(c, r + 2.5, WALNUT)
	ci.draw_circle(c, r, col)
	if face:     # rendered face portrait (TablePortraits), already cut to a circle
		ci.draw_circle(c, r, col.lightened(0.45))
		ci.draw_texture_rect(face, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false)
		ci.draw_arc(c, r, 0.0, TAU, 32, BRASS if active else WALNUT_LIGHT, 2.0, true)
		return
	ci.draw_circle(c + Vector2(-r * 0.3, -r * 0.35), r * 0.45, Color(1, 1, 1, 0.18))
	if initial == "":
		draw_lantern(ci, c, r * 1.3, 0.9, Color("ffcf6a"))
	else:
		var f := UiStyle.font("bold")
		ci.draw_string(f, c + Vector2(-r, r * 0.38), initial, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, int(r * 1.1), CREAM)

## The pot lantern (AD r77: "the heart of the game"). A brass hanging lantern with amber glass, a wick and a pilot ember.
## level 0..1: the flame grows with every point in the pot. bump 0..1: a flare right after points are added.
## puff 0..1 (1 = just blown): the flame is snuffed sideways, smoke curls up, then the pilot ember relights.
static func draw_pot_lantern(ci: CanvasItem, c: Vector2, h: float, level: float, puff: float, bump: float, t: float) -> void:
	level = clampf(level, 0.0, 1.0)
	puff = clampf(puff, 0.0, 1.0)
	var w := h * 0.56
	# puff phases (1 -> 0): 1..0.62 the flame bends and shrinks away, 0.62..0.25 dark with smoke, 0.25..0 the pilot relights
	var lit := level
	var lean := 0.0
	var pilot := 1.0
	if puff > 0.0:
		var sn := clampf((puff - 0.62) / 0.38, 0.0, 1.0)
		lit = level * sn
		lean = 1.0 - sn
		pilot = 0.0 if puff >= 0.25 else 1.0 - puff / 0.25
	var glow := clampf(0.12 * pilot + lit * 0.88 + bump * 0.2, 0.0, 1.2)
	var glass := Rect2(c + Vector2(-w * 0.4, -h * 0.3), Vector2(w * 0.8, h * 0.52))
	var core := glass.get_center() + Vector2(0, glass.size.y * 0.18)
	# halo on the felt behind the lantern
	for k in 5:
		var rr := w * (0.55 + 0.28 * k) * (0.7 + 0.6 * glow)
		ci.draw_circle(core, rr, Color(1.0, 0.66, 0.25, 0.07 * glow * (1.0 - k * 0.16)))
	# chain and hanging ring
	for k in 3:
		ci.draw_arc(c + Vector2(0, -h * (0.62 + k * 0.05)), h * 0.022, 0.0, TAU, 10, BRASS.darkened(0.2), 2.0)
	ci.draw_arc(c + Vector2(0, -h * 0.53), h * 0.05, PI, TAU, 14, BRASS, 3.5)
	# domed crown with a finial and a vented band
	var dome := PackedVector2Array()
	for k in 19:
		var a := PI + PI * float(k) / 18.0
		dome.append(c + Vector2(cos(a) * w * 0.38, -h * 0.4 + sin(a) * h * 0.11))
	ci.draw_colored_polygon(dome, BRASS.darkened(0.1))
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-w * 0.2, -h * 0.47), c + Vector2(w * 0.05, -h * 0.5), c + Vector2(-w * 0.05, -h * 0.43)]), Color(1, 0.95, 0.75, 0.35))
	ci.draw_circle(c + Vector2(0, -h * 0.515), h * 0.025, BRASS.lightened(0.15))
	var band := Rect2(c + Vector2(-w * 0.46, -h * 0.4), Vector2(w * 0.92, h * 0.1))
	ci.draw_rect(band, BRASS.darkened(0.25))
	for k in 5:
		var vx := band.position.x + band.size.x * (0.14 + 0.18 * k)
		ci.draw_rect(Rect2(Vector2(vx - w * 0.03, band.position.y + h * 0.025), Vector2(w * 0.06, h * 0.05)), Color(0.18, 0.1, 0.06))
		ci.draw_rect(Rect2(Vector2(vx - w * 0.03, band.position.y + h * 0.025), Vector2(w * 0.06, h * 0.05)), Color(1.0, 0.6, 0.2, 0.55 * glow))
	# the glass: smoky amber when cold, honey gold when lit (never an empty black box)
	ci.draw_rect(glass, Color(0.24, 0.15, 0.09))
	ci.draw_rect(glass, Color(0.95, 0.62, 0.3, 0.16 + 0.42 * glow))
	for k in 4:
		var gr := glass.size.x * (0.2 + 0.16 * k) * (0.6 + 0.6 * glow)
		ci.draw_circle(core, gr, Color(1.0, 0.78, 0.4, 0.1 * glow))
	# wick cup + wick + pilot ember
	var base := Vector2(c.x, glass.end.y - h * 0.05)
	ci.draw_rect(Rect2(base + Vector2(-w * 0.12, 0), Vector2(w * 0.24, h * 0.05)), BRASS.darkened(0.3))
	ci.draw_line(base, base + Vector2(0, -h * 0.03), Color(0.12, 0.08, 0.06), 3.0)
	ci.draw_circle(base + Vector2(0, -h * 0.035), h * 0.014 * (1.0 + 0.2 * sin(t * 9.0)), Color(1.0, 0.55, 0.18, 0.9 * clampf(pilot, 0.0, 1.0)))
	# the flame: three nested teardrops; height and width follow the pot, flares on each new point, bends away on a gust
	if lit > 0.01:
		var fbase := base + Vector2(0, -h * 0.03)
		var fh := glass.size.y * (0.18 + 0.66 * lit) * (1.0 + 0.18 * bump) * (1.0 + 0.06 * sin(t * 13.0) + 0.04 * sin(t * 21.0 + 1.3))
		var cols := [Color(1.0, 0.36, 0.08, 0.92), Color(1.0, 0.64, 0.16, 0.96), Color(1.0, 0.94, 0.62, 1.0)]
		for li in 3:
			var hh := fh * (1.0 - li * 0.26)
			var ww := (w * 0.34) * (1.0 - li * 0.3) * (0.62 + 0.38 * lit) * (1.0 + 0.25 * bump)
			var pts := PackedVector2Array()
			for k in 17:
				var a := float(k) / 16.0
				var half := ww * 0.5 * sin(PI * (1.0 - a * 0.92)) * (1.0 - a * 0.35)
				pts.append(fbase + Vector2(-half + (sin(t * 6.0 + a * 4.0) * 2.0 + lean * w * 0.5) * a, -hh * a))
			for k in range(16, -1, -1):
				var a2 := float(k) / 16.0
				var half2 := ww * 0.5 * sin(PI * (1.0 - a2 * 0.92)) * (1.0 - a2 * 0.35)
				pts.append(fbase + Vector2(half2 + (sin(t * 6.0 + a2 * 4.0) * 2.0 + lean * w * 0.5) * a2, -hh * a2))
			ci.draw_colored_polygon(pts, cols[li])
		# embers lifting off a big flame
		if lit > 0.45:
			for k in 4:
				var ph := fmod(t * 0.7 + k * 0.27, 1.0)
				var ep := fbase + Vector2(sin(t * 2.0 + k * 1.9) * w * 0.12, -fh * (0.8 + ph * 0.5))
				if glass.has_point(ep): ci.draw_circle(ep, 1.6 + lit, Color(1.0, 0.8, 0.4, (1.0 - ph) * (lit - 0.4)))
	# AD r80: a proper smoke puff when the flame goes out - a soft cloud bursts off the wick, rolls up out of the vents and
	# thins away; a few curls trail behind it
	if puff > 0.0:
		var age := 1.0 - puff                     # 0 at the snuff
		var cloud := clampf((age - 0.25) / 0.75, 0.0, 1.0) if age > 0.25 else 0.0
		var burst := clampf(age / 0.25, 0.0, 1.0)
		for k in 7:
			var ang := float(k) / 7.0 * TAU + 0.4
			var rise := h * (0.05 + 0.75 * cloud) + h * 0.06 * burst
			var spread := w * (0.06 + 0.18 * burst + 0.1 * cloud) * (0.7 + 0.3 * sin(k * 2.3))
			var bp := base + Vector2(cos(ang) * spread + sin(age * 4.0 + k) * w * 0.05, -rise + sin(ang) * spread * 0.5)
			var rad := h * (0.035 + 0.05 * burst + 0.06 * cloud) * (0.8 + 0.25 * cos(k * 1.7))
			var a0 := (0.75 * burst if cloud == 0.0 else 0.75 * (1.0 - cloud)) * (0.85 + 0.15 * sin(k))
			ci.draw_circle(bp + Vector2(h * 0.006, h * 0.008), rad, Color(0.42, 0.38, 0.36, a0 * 0.45))
			ci.draw_circle(bp, rad * 0.9, Color(0.94, 0.92, 0.89, a0))
		for k in 3:
			var ph := clampf(age * 1.2 - k * 0.15, 0.0, 1.0)
			if ph <= 0.0: continue
			var sp := base + Vector2(sin(ph * 6.0 + k * 2.0) * w * 0.16, -ph * h * 0.8)
			ci.draw_circle(sp, h * (0.02 + 0.04 * ph), Color(0.9, 0.88, 0.85, 0.5 * (1.0 - ph)))
	# panes, frame bars and highlights
	ci.draw_rect(Rect2(glass.position + Vector2(glass.size.x * 0.1, glass.size.y * 0.06), Vector2(glass.size.x * 0.06, glass.size.y * 0.8)), Color(1, 1, 1, 0.16))
	ci.draw_rect(Rect2(glass.position + Vector2(glass.size.x * 0.2, glass.size.y * 0.06), Vector2(glass.size.x * 0.025, glass.size.y * 0.55)), Color(1, 1, 1, 0.12))
	ci.draw_rect(glass, BRASS, false, 3.0)
	for x in [0.5]:
		ci.draw_line(Vector2(glass.position.x + glass.size.x * x, glass.position.y), Vector2(glass.position.x + glass.size.x * x, glass.end.y), Color(BRASS.darkened(0.1), 0.65), 2.0)
	# base: stepped brass foot
	ci.draw_rect(Rect2(Vector2(glass.position.x - w * 0.06, glass.end.y), Vector2(glass.size.x + w * 0.12, h * 0.06)), BRASS.darkened(0.15))
	ci.draw_colored_polygon(PackedVector2Array([Vector2(c.x - w * 0.5, glass.end.y + h * 0.13), Vector2(c.x + w * 0.5, glass.end.y + h * 0.13), Vector2(c.x + w * 0.38, glass.end.y + h * 0.06), Vector2(c.x - w * 0.38, glass.end.y + h * 0.06)]), BRASS.darkened(0.3))
	ci.draw_line(Vector2(glass.position.x - w * 0.06, glass.end.y + 1), Vector2(glass.end.x + w * 0.06, glass.end.y + 1), Color(1, 0.95, 0.75, 0.4), 1.5)

## Score bar (AD r77: replaces the lantern pips). `shown` = the animated score, `ghost` = what banking the pot would reach.
static func draw_score_bar(ci: CanvasItem, r: Rect2, shown: float, ghost: float, target: float, col: Color, t: float) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color(WALNUT, 0.85)
	track.set_corner_radius_all(int(r.size.y * 0.5))
	track.border_color = Color(0, 0, 0, 0.25)
	track.border_width_top = 2
	ci.draw_style_box(track, r)
	var inner := r.grow(-2.0)
	if ghost > shown:
		var gw := inner.size.x * clampf(ghost / target, 0.0, 1.0)
		var gs := StyleBoxFlat.new()
		gs.bg_color = Color(EMBER, 0.32 + 0.12 * sin(t * 5.0))
		gs.set_corner_radius_all(int(inner.size.y * 0.5))
		ci.draw_style_box(gs, Rect2(inner.position, Vector2(maxf(gw, inner.size.y), inner.size.y)))
	var fw := inner.size.x * clampf(shown / target, 0.0, 1.0)
	if fw > 0.5:
		var fr := Rect2(inner.position, Vector2(maxf(fw, inner.size.y), inner.size.y))
		var fs := StyleBoxFlat.new()
		fs.bg_color = col
		fs.set_corner_radius_all(int(inner.size.y * 0.5))
		ci.draw_style_box(fs, fr)
		var hl := StyleBoxFlat.new()
		hl.bg_color = Color(1, 1, 1, 0.3)
		hl.set_corner_radius_all(int(inner.size.y * 0.25))
		ci.draw_style_box(hl, Rect2(fr.position + Vector2(inner.size.y * 0.35, 2), Vector2(maxf(fr.size.x - inner.size.y * 0.7, 0.0), inner.size.y * 0.28)))
		ci.draw_circle(Vector2(fr.end.x - inner.size.y * 0.5, fr.get_center().y), inner.size.y * (0.75 + 0.1 * sin(t * 6.0)), Color(col.lightened(0.4), 0.35))
	for k in range(1, int(target / 10.0)):
		var x := inner.position.x + inner.size.x * (k * 10.0 / target)
		ci.draw_line(Vector2(x, inner.position.y + 3), Vector2(x, inner.end.y - 3), Color(CREAM, 0.28), 1.0)
	draw_lantern(ci, Vector2(r.end.x + r.size.y * 0.7, r.get_center().y), r.size.y * 1.2, 1.0 if shown >= target else 0.0, BRASS)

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
static func big_button(text: String, face: Color, w := 170.0, h := 64.0, fs := 26) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(w, h)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", UiStyle.font("bold"))
	b.add_theme_font_size_override("font_size", fs)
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
