class_name QuestChapterArt
extends Control
## Storybook chapter header painted in code (sky, sun or moon, clouds, rolling hills, cottages,
## trees, and a motif per chapter). If Narrative provides an "art" texture path it is shown instead.
## Use inside a rounded PanelContainer with clip_children for soft corners (see make_header()).

const PALETTES := [
	# sky top, sky bottom, sun, far hill, mid hill, near hill, accent
	[Color("8fd0ef"), Color("ffe6b8"), Color("ffd36b"), Color("a9d27f"), Color("86bf5e"), Color("679f47"), Color("e98e6a")],
	[Color("7b86cf"), Color("ffc0a3"), Color("ffe1a0"), Color("8db99a"), Color("6aa184"), Color("4f8a6c"), Color("7fd3e6")],
	[Color("2d3a74"), Color("8a6bb4"), Color("f7f1d2"), Color("5a6f9c"), Color("44608a"), Color("324c6e"), Color("ffc760")],
	[Color("f2a97c"), Color("ffe4b0"), Color("fff0c0"), Color("c8b27a"), Color("a7955d"), Color("85784a"), Color("d96f5d")],
]

var chapter := 1:
	set(v):
		chapter = v
		queue_redraw()
var locked := false:
	set(v):
		locked = v
		queue_redraw()
var art_path := ""
var _t := 0.0
var _tex: Texture2D

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true

func _ready() -> void:
	if art_path != "" and ResourceLoader.exists(art_path):
		_tex = load(art_path)

func _process(delta: float) -> void:
	_t += delta
	if is_visible_in_tree(): queue_redraw()

## Rounded card holding the art plus an optional overlay (title text etc.).
static func make_header(ch: int, h: float, art := "", is_locked := false) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiStyle.box(Color.WHITE, 20, Color.TRANSPARENT, 0, 0, 0))
	card.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	card.custom_minimum_size = Vector2(0, h)
	var a := QuestChapterArt.new()
	a.chapter = ch
	a.art_path = art
	a.locked = is_locked
	card.add_child(a)
	return card

func _pal(i: int) -> Color:
	var p: Array = PALETTES[(chapter - 1) % PALETTES.size()]
	var c: Color = p[i]
	if locked:
		var g := c.get_luminance()
		c = Color(g, g * 0.97, g * 0.92).lerp(c, 0.15)
	return c

func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 2 or h < 2: return
	if _tex:
		draw_texture_rect(_tex, Rect2(Vector2.ZERO, size), false)
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 7919 * chapter + 13
	# sky
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)]),
		PackedColorArray([_pal(0), _pal(0), _pal(1), _pal(1)]))
	var night := (chapter - 1) % PALETTES.size() == 2
	# stars at night
	if night:
		for i in 40:
			var p := Vector2(rng.randf() * w, rng.randf() * h * 0.55)
			var tw := 0.5 + 0.5 * sin(_t * 2.0 + i)
			draw_circle(p, 1.0 + rng.randf() * 1.2, Color(1, 1, 0.9, 0.4 + 0.5 * tw))
	# sun / moon with glow
	var sun := Vector2(w * (0.78 if chapter % 2 == 1 else 0.22), h * 0.34)
	for i in 6:
		draw_circle(sun, h * (0.36 - i * 0.045), Color(_pal(2), 0.06 + i * 0.035))
	draw_circle(sun, h * 0.12, _pal(2))
	if night:
		draw_circle(sun + Vector2(h * 0.05, -h * 0.03), h * 0.1, Color(_pal(0), 0.85))
	# clouds
	for i in 4:
		var cx := fmod(rng.randf() * w + _t * (6.0 + i * 2.0), w + 160.0) - 80.0
		var cy := h * (0.12 + rng.randf() * 0.28)
		var s := 0.6 + rng.randf() * 0.7
		var cc := Color(1, 0.98, 0.94, 0.75 if not night else 0.18)
		for b in [[-34, 6, 20], [-12, -6, 26], [14, -2, 22], [34, 8, 16], [0, 10, 22]]:
			draw_circle(Vector2(cx + b[0] * s, cy + b[1] * s), b[2] * s, cc)
	# far hills
	_hill(h * 0.58, 26.0, 0.006, 1.3, _pal(3), rng)
	# chapter motif in the distance
	match (chapter - 1) % PALETTES.size():
		1: _waterfall(Vector2(w * 0.64, h * 0.30), h)
		_: pass
	_hill(h * 0.7, 20.0, 0.009, 2.1, _pal(4), rng)
	# trees + cottages on the mid hill
	for i in 7:
		var x := rng.randf() * w
		var y := _hill_y(x, h * 0.7, 20.0, 0.009, 2.1) + 4
		_tree(Vector2(x, y), 0.7 + rng.randf() * 0.5, _pal(5).darkened(0.05))
	for i in 3:
		var x := w * (0.18 + i * 0.27) + rng.randf_range(-30, 30)
		var y := _hill_y(x, h * 0.7, 20.0, 0.009, 2.1) + 6
		_cottage(Vector2(x, y), 0.8 + rng.randf() * 0.35, rng.randi())
	_hill(h * 0.84, 16.0, 0.013, 0.7, _pal(5), rng)
	# flowers on the near hill
	for i in 26:
		var x := rng.randf() * w
		var y := _hill_y(x, h * 0.84, 16.0, 0.013, 0.7) + 6 + rng.randf() * (h * 0.12)
		var fc: Color = [Color("ffd6e0"), Color("fff3b0"), Color("ffffff"), _pal(6)][i % 4]
		draw_circle(Vector2(x, y), 2.2 + rng.randf() * 1.6, Color(fc, 0.9 if not locked else 0.5))
	# floating lanterns / fireflies
	if (chapter - 1) % PALETTES.size() == 2 or night:
		for i in 14:
			var bx := rng.randf() * w
			var by := h * (0.25 + rng.randf() * 0.55) - fmod(_t * (6 + i % 4) + i * 17.0, h * 0.4)
			draw_circle(Vector2(bx, by), 9, Color(_pal(6), 0.18))
			draw_circle(Vector2(bx, by), 4.5, Color(_pal(6), 0.95))
	else:
		for i in 10:
			var p := Vector2(rng.randf() * w + sin(_t + i) * 8.0, h * (0.5 + rng.randf() * 0.4) + cos(_t * 1.3 + i) * 6.0)
			draw_circle(p, 5, Color(1, 0.97, 0.7, 0.15))
			draw_circle(p, 2, Color(1, 0.98, 0.8, 0.8))
	# soft bottom vignette for text legibility
	draw_polygon(PackedVector2Array([Vector2(0, h * 0.45), Vector2(w, h * 0.45), Vector2(w, h), Vector2(0, h)]),
		PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0.18, 0.1, 0.05, 0.55), Color(0.18, 0.1, 0.05, 0.55)]))
	if locked:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.95, 0.9, 0.82, 0.25))

func _hill_y(x: float, base: float, amp: float, freq: float, phase: float) -> float:
	return base - amp * (sin(x * freq + phase) * 0.7 + sin(x * freq * 2.3 + phase * 1.7) * 0.3)

func _hill(base: float, amp: float, freq: float, phase: float, col: Color, _rng: RandomNumberGenerator) -> void:
	var w := size.x
	var pts := PackedVector2Array()
	var steps := 48
	for i in steps + 1:
		var x := w * i / float(steps)
		pts.append(Vector2(x, _hill_y(x, base, amp, freq, phase)))
	var rim := pts.duplicate()
	pts.append(Vector2(w, size.y))
	pts.append(Vector2(0, size.y))
	draw_colored_polygon(pts, col)
	draw_polyline(rim, col.lightened(0.18), 3.0, true)

func _tree(p: Vector2, s: float, col: Color) -> void:
	draw_rect(Rect2(p + Vector2(-2.5 * s, -16 * s), Vector2(5 * s, 16 * s)), Color("7a5236") if not locked else Color(0.5, 0.47, 0.44))
	for b in [[0, -30, 15], [-10, -22, 11], [10, -22, 11], [0, -40, 10]]:
		draw_circle(p + Vector2(b[0], b[1]) * s, b[2] * s, col)
	draw_circle(p + Vector2(-4, -36) * s, 5 * s, col.lightened(0.15))

func _cottage(p: Vector2, s: float, seed_: int) -> void:
	var walls: Color = [Color("fff1d9"), Color("f6e2c4"), Color("fde7d2")][seed_ % 3]
	var roof: Color = [Color("d9775f"), Color("5e9fb0"), Color("c98fb0")][seed_ % 3]
	if locked:
		walls = Color(0.85, 0.82, 0.78)
		roof = Color(0.6, 0.57, 0.55)
	# chimney
	draw_rect(Rect2(p + Vector2(8, -42) * s, Vector2(6, 14) * s), Color("9b7b63"))
	# body (rounded)
	var body := StyleBoxFlat.new()
	body.bg_color = walls
	body.set_corner_radius_all(int(5 * s))
	draw_style_box(body, Rect2(p + Vector2(-18, -24) * s, Vector2(36, 24) * s))
	# curved roof
	var roof_pts := PackedVector2Array()
	for i in 13:
		var t := i / 12.0
		var x := lerpf(-24, 24, t)
		var y := -22 - 20 * (1.0 - pow(abs(t * 2 - 1), 1.4))
		roof_pts.append(p + Vector2(x, y) * s)
	roof_pts.append(p + Vector2(24, -20) * s)
	roof_pts.append(p + Vector2(-24, -20) * s)
	draw_colored_polygon(roof_pts, roof)
	# round door + glowing window
	draw_circle(p + Vector2(-6, -8) * s, 5 * s, Color("8a5a3a"))
	draw_rect(Rect2(p + Vector2(-11, -8) * s, Vector2(10, 8) * s), Color("8a5a3a"))
	var glow := Color("ffd77a") if not locked else Color(0.75, 0.72, 0.66)
	draw_circle(p + Vector2(8, -13) * s, 7 * s, Color(glow, 0.25))
	draw_circle(p + Vector2(8, -13) * s, 4 * s, glow)

func _waterfall(top: Vector2, h: float) -> void:
	var cliff := _pal(3).darkened(0.18)
	var cw := h * 0.55
	draw_colored_polygon(PackedVector2Array([top + Vector2(-cw, h * 0.32), top + Vector2(-cw * 0.6, -h * 0.02),
		top + Vector2(-cw * 0.1, -h * 0.06), top + Vector2(cw * 0.5, 0), top + Vector2(cw, h * 0.32)]), cliff)
	var water := _pal(6)
	for i in 5:
		var x := top.x - 14 + i * 7
		var off := fmod(_t * 60.0 + i * 13.0, 22.0)
		draw_rect(Rect2(Vector2(x, top.y - h * 0.04), Vector2(6, h * 0.36)), Color(water, 0.75))
		draw_rect(Rect2(Vector2(x + 1, top.y + off), Vector2(3, 8)), Color(1, 1, 1, 0.6))
	for i in 6:
		draw_circle(top + Vector2(-16 + i * 7, h * 0.32), 8 + (i % 3) * 2, Color(1, 1, 1, 0.45))
