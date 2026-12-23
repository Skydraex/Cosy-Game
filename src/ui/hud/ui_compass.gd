class_name UiCompass
extends Control
const _CD = preload("res://src/content/content_defs.gd")
## SPEC v19 compass bar, top centre of the HUD (Content Systems).
## Heading strip that follows the camera yaw (N/E/S/W, intercardinals, 15 degree ticks, a subtle degree readout) with
## icon markers: active quest target, home gate, party members and tracked rare nodes (tonics). Markers outside the
## visible arc clamp to the bar ends with a small arrow; they fade in/out at their range limit; the nearest one (and a
## hovered one) shows its distance. Markers come from ContentManager.compass_markers() (polled 4x a second); the strip
## redraws only when the heading or a marker changes. Convention: north = -Z, east = +X (same as the minimap).

const BAR_W := 520.0
const BAR_H := 30.0
const READOUT_H := 18.0
const GLYPH := 15.0
const POLL_S := 0.25
const EDGE_PAD := 16.0
const CARD := {0: "N", 90: "E", 180: "S", 270: "W"}
const INTER := {45: "NE", 135: "SE", 225: "SW", 315: "NW"}

var fov_deg := 180.0
var heading := 0.0                 # degrees, 0 = north, clockwise
var _me := Vector3.ZERO
var _markers: Array = []           # [{id, kind, pos, range, label}]
var _alpha: Dictionary = {}        # id -> current alpha (fade in/out)
var _poll := 0.0
var _drawn_heading := -999.0
var _hover_id := ""
var _font: Font
var _sb: StyleBoxFlat

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(BAR_W, BAR_H + READOUT_H)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	fov_deg = float(_CD.TUNING.compass_fov_deg)
	_font = UiStyle.font("bold")
	# dark translucent band, crisp 1 px border, small radius (SPEC v18: professional, not bubbly)
	_sb = StyleBoxFlat.new()
	_sb.bg_color = Color(UiStyle.WOOD_DARK.darkened(0.35), 0.62)
	_sb.border_color = Color(UiStyle.CREAM_3, 0.55)
	_sb.set_border_width_all(1)
	_sb.set_corner_radius_all(4)

# ------------------------------------------------------------------ public (tests)
## Camera heading in degrees [0, 360): 0 north (-Z), 90 east (+X).
static func heading_from_camera(cam: Node3D) -> float:
	var f := -cam.global_transform.basis.z
	return fposmod(rad_to_deg(atan2(f.x, -f.z)), 360.0)

static func bearing(from: Vector3, to: Vector3) -> float:
	return fposmod(rad_to_deg(atan2(to.x - from.x, -(to.z - from.z))), 360.0)

## Signed degrees from the heading to `b`, in [-180, 180).
func delta_deg(b: float) -> float:
	return wrapf(b - heading, -180.0, 180.0)

## X on the bar for a bearing; `clamped` when it's outside the visible arc.
func bar_x(b: float) -> Dictionary:
	var w := maxf(size.x, BAR_W)
	var d := delta_deg(b)
	var x := w * 0.5 + d * (w / fov_deg)
	var lo := EDGE_PAD
	var hi := w - EDGE_PAD
	return {"x": clampf(x, lo, hi), "clamped": x < lo or x > hi, "side": signf(d)}

## Range alpha: 1 inside, fading over the last `fade_band` of the range, 0 beyond.
static func range_alpha(dist: float, rng: float) -> float:
	var band := maxf(1.0, rng * float(_CD.TUNING.fade_band))
	return clampf((rng - dist) / band, 0.0, 1.0)

## Markers currently drawn: [{id, kind, x, alpha, dist, clamped}]
func visible_markers() -> Array:
	var out: Array = []
	for m in _markers:
		var a := float(_alpha.get(m.id, 0.0))
		if a <= 0.01:
			continue
		var bx := bar_x(bearing(_me, m.pos))
		out.append({"id": m.id, "kind": m.kind, "x": bx.x, "alpha": a, "clamped": bx.clamped, "dist": _flat(_me, m.pos)})
	return out

## Tests: force a marker list + position and settle the fades instantly.
func debug_set(me: Vector3, markers: Array) -> void:
	_me = me
	_markers = markers
	_alpha.clear()
	for m in markers:
		_alpha[m.id] = range_alpha(_flat(me, m.pos), float(m.range))

# ------------------------------------------------------------------ update
func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var cam := get_viewport().get_camera_3d()
	if cam:
		heading = heading_from_camera(cam)
	var me := Net.local_player()
	_me = me.global_position if me else (cam.global_position if cam else _me)
	_poll -= delta
	var dirty := absf(wrapf(heading - _drawn_heading, -180.0, 180.0)) > 0.05
	if _poll <= 0.0:
		_poll = POLL_S
		var mgr := _cm()
		if mgr:
			_markers = mgr.compass_markers()
		dirty = true
	var animating := false
	var seen := {}
	for m in _markers:
		seen[m.id] = true
		var target := range_alpha(_flat(_me, m.pos), float(m.range))
		var a := float(_alpha.get(m.id, 0.0))
		var na := move_toward(a, target, delta * 3.0)
		if absf(na - a) > 0.0001:
			animating = true
		_alpha[m.id] = na
	for id in _alpha.keys():
		if not seen.has(id):
			_alpha[id] = move_toward(float(_alpha[id]), 0.0, delta * 3.0)
			if float(_alpha[id]) <= 0.0:
				_alpha.erase(id)
			else:
				animating = true
	var hover := ""
	if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		var mp := get_local_mouse_position()
		if mp.y >= -4.0 and mp.y <= BAR_H + 4.0:
			for v in visible_markers():
				if absf(float(v.x) - mp.x) < GLYPH * 0.7:
					hover = String(v.id)
	if hover != _hover_id:
		_hover_id = hover
		dirty = true
	if dirty or animating:
		_drawn_heading = heading
		queue_redraw()

static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(b.x - a.x, b.z - a.z).length()

# ------------------------------------------------------------------ drawing
func _draw() -> void:
	var w := size.x
	var cx := w * 0.5
	draw_style_box(_sb, Rect2(0, 0, w, BAR_H))
	var px := w / fov_deg
	var half := fov_deg * 0.5
	var d := int(floor((heading - half) / 15.0)) * 15
	while d <= heading + half + 15.0:
		var b := fposmod(float(d), 360.0)
		var dd := delta_deg(b)
		var x := cx + dd * px
		if x >= 2.0 and x <= w - 2.0:
			var edge := 1.0 - clampf((absf(dd) - half * 0.55) / (half * 0.45), 0.0, 1.0)
			var ib := int(round(b)) % 360
			if CARD.has(ib):
				_text(CARD[ib], Vector2(x, BAR_H * 0.5), 17, Color(UiStyle.GOLD if ib == 0 else UiStyle.CREAM, edge))
			elif INTER.has(ib):
				_text(INTER[ib], Vector2(x, BAR_H * 0.5), 12, Color(UiStyle.CREAM_2, 0.8 * edge))
			else:
				draw_line(Vector2(x, BAR_H * 0.32), Vector2(x, BAR_H * 0.68), Color(UiStyle.CREAM_3, 0.55 * edge), 1.0)
		d += 15
	# lubber line: a small gold notch at the top centre
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 5, 0), Vector2(cx + 5, 0), Vector2(cx, 6)]), UiStyle.GOLD)
	var vis := visible_markers()
	vis.sort_custom(func(a, b): return float(a.dist) > float(b.dist))
	var nearest := ""
	var nd := INF
	for v in vis:
		if String(v.kind) != "quest" and float(v.dist) < nd and not bool(v.clamped):
			nd = float(v.dist)
			nearest = String(v.id)
	var readout := "%d°" % (int(round(heading)) % 360)
	var label_shown := false
	for v in vis:
		var c: Color = _CD.MARKER_COLORS.get(String(v.kind), UiStyle.CREAM)
		var a := float(v.alpha)
		var p := Vector2(float(v.x), BAR_H * 0.5)
		if bool(v.clamped):
			var side := 1.0 if float(v.x) > cx else -1.0
			var ax := p.x + side * (GLYPH * 0.5 + 3.0)
			draw_colored_polygon(PackedVector2Array([Vector2(ax, p.y - 4), Vector2(ax, p.y + 4), Vector2(ax + side * 5, p.y)]), Color(c, a))
		draw_circle(p, GLYPH * 0.62, Color(0.08, 0.06, 0.05, 0.55 * a))
		_glyph(String(v.kind), p, GLYPH * 0.5, Color(c, a))
		var hov := String(v.id) == _hover_id
		if (hov or (String(v.id) == nearest and _hover_id == "")) and not label_shown:
			# one distance label only, under its marker; it replaces the degree readout when they'd collide
			var lbl := "%d m" % int(round(float(v.dist)))
			if hov:
				for m in _markers:
					if m.id == v.id and m.has("label"):
						lbl = "%s  %s" % [m.label, lbl]
			var lx := clampf(p.x, 40.0, w - 40.0)
			_text(lbl, Vector2(lx, BAR_H + READOUT_H * 0.5 + 1), 11, Color(c.lightened(0.2), a), true)
			label_shown = true
			if absf(lx - cx) < 46.0:
				readout = ""
	if readout != "":
		_text(readout, Vector2(cx, BAR_H + READOUT_H * 0.5 + 1), 11, Color(UiStyle.CREAM, 0.6), true)

func _text(t: String, center: Vector2, sz: int, col: Color, shadow := false) -> void:
	if _font == null:
		return
	var ts := _font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz)
	var pos := Vector2(center.x - ts.x * 0.5, center.y + (_font.get_ascent(sz) - _font.get_descent(sz)) * 0.5)
	if shadow:
		draw_string(_font, pos + Vector2(0, 1), t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(0, 0, 0, col.a * 0.6))
	draw_string(_font, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)

## Flat, crisp vector glyphs (no textures needed; Art can swap in icons later).
func _glyph(kind: String, p: Vector2, r: float, c: Color) -> void:
	match kind:
		"quest":
			var pts := PackedVector2Array()
			for i in 8:
				var ang := i * TAU / 8.0 - PI * 0.5
				pts.append(p + Vector2(cos(ang), sin(ang)) * (r if i % 2 == 0 else r * 0.42))
			draw_colored_polygon(pts, c)
		"home":
			draw_colored_polygon(PackedVector2Array([p + Vector2(-r * 0.8, 0), p + Vector2(0, -r * 0.85), p + Vector2(r * 0.8, 0),
				p + Vector2(r * 0.55, 0), p + Vector2(r * 0.55, r * 0.75), p + Vector2(-r * 0.55, r * 0.75), p + Vector2(-r * 0.55, 0)]), c)
		"party":
			draw_circle(p + Vector2(0, -r * 0.38), r * 0.34, c)
			draw_colored_polygon(PackedVector2Array([p + Vector2(-r * 0.7, r * 0.8), p + Vector2(-r * 0.5, r * 0.1),
				p + Vector2(r * 0.5, r * 0.1), p + Vector2(r * 0.7, r * 0.8)]), c)
		"tree":
			draw_colored_polygon(PackedVector2Array([p + Vector2(0, -r * 0.9), p + Vector2(r * 0.7, r * 0.35), p + Vector2(-r * 0.7, r * 0.35)]), c)
			draw_rect(Rect2(p + Vector2(-r * 0.13, r * 0.35), Vector2(r * 0.26, r * 0.5)), c)
		"crystal":
			draw_colored_polygon(PackedVector2Array([p + Vector2(0, -r * 0.95), p + Vector2(r * 0.5, -r * 0.3), p + Vector2(r * 0.35, r * 0.8),
				p + Vector2(-r * 0.35, r * 0.8), p + Vector2(-r * 0.5, -r * 0.3)]), c)
		"fish":
			var body := PackedVector2Array()
			for i in 12:
				var ang := i * TAU / 12.0
				body.append(p + Vector2(cos(ang) * r * 0.6 - r * 0.12, sin(ang) * r * 0.36))
			draw_colored_polygon(body, c)
			draw_colored_polygon(PackedVector2Array([p + Vector2(r * 0.4, 0), p + Vector2(r * 0.9, -r * 0.4), p + Vector2(r * 0.9, r * 0.4)]), c)
		"bug":
			draw_circle(p + Vector2(-r * 0.38, -r * 0.15), r * 0.36, c)
			draw_circle(p + Vector2(r * 0.38, -r * 0.15), r * 0.36, c)
			draw_rect(Rect2(p + Vector2(-r * 0.1, -r * 0.5), Vector2(r * 0.2, r * 1.2)), c)
		"paw":
			draw_circle(p + Vector2(0, r * 0.3), r * 0.42, c)
			for o in [Vector2(-r * 0.5, -r * 0.3), Vector2(0, -r * 0.55), Vector2(r * 0.5, -r * 0.3)]:
				draw_circle(p + o, r * 0.2, c)
		_:
			draw_circle(p, r * 0.5, c)

static func _cm() -> Node:
	var t := Engine.get_main_loop() as SceneTree
	return t.get_first_node_in_group("content_manager") if t else null
