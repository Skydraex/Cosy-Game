class_name FishingReel
extends CanvasLayer
## The reel minigame overlay (UI style from src/ui/ui_style.gd). Logic lives in FishingReelSim.
## Hold Left Mouse / Space to push the catch zone right, release to let it drift back.
## Emits finished(success) once, then fades out and frees itself.

signal finished(success: bool)

const W := 720.0
const H := 212.0
const TRACK_X := 46.0
const TRACK_Y := 92.0
const TRACK_H := 54.0
const BAR_Y := 164.0

var sim := FishingReelSim.new()
var fish_tier := 1
var hint_color := Color("2f4a5c")
var in_pool := false
var pool_color := Color("7fe8ff")

var _panel: Control
var _t := 0.0
var _done := false
var _bubbles: Array = []
var _splashes: Array = []
var _click_t := 0.0
var _shake := 0.0
var _was_overlap := false
var _force_hold := -1     # tests: 1 = hold, 0 = release, -1 = real input

func configure(difficulty: float, tier: int, rod_tier: int, level: int, well_fed: bool, pool: bool, pool_col := Color("7fe8ff")) -> void:
	sim.setup(difficulty, rod_tier, level, well_fed)
	fish_tier = tier
	in_pool = pool
	pool_color = pool_col

func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	_panel = Control.new()
	_panel.size = Vector2(W, H)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.draw.connect(_draw_panel)
	add_child(_panel)
	_layout()
	get_viewport().size_changed.connect(_layout)
	_panel.pivot_offset = Vector2(W / 2, H)
	_panel.scale = Vector2(0.6, 0.6)
	_panel.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_panel, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_panel, "modulate:a", 1.0, 0.15)

func _layout() -> void:
	var vs := get_viewport().get_visible_rect().size
	_panel.position = Vector2((vs.x - W) / 2.0, vs.y - H - 170.0)

func _holding() -> bool:
	if _force_hold >= 0: return _force_hold == 1
	return Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_key_pressed(KEY_SPACE) \
		or (InputMap.has_action("use_tool") and Input.is_action_pressed("use_tool")) \
		or (InputMap.has_action("interact") and Input.is_action_pressed("interact"))

func _input(e: InputEvent) -> void:
	if _done: return
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_finish(false)
	elif e is InputEventMouseButton or (e is InputEventKey and (e as InputEventKey).keycode == KEY_SPACE):
		get_viewport().set_input_as_handled()   # don't let clicks/space reach the world while reeling

func _process(delta: float) -> void:
	_t += delta
	if not _done:
		var holding := _holding()
		var res := sim.step(delta, holding)
		if sim.overlap:
			_click_t -= delta
			if _click_t <= 0.0:
				_click_t = 0.12
				FishingFx.sound("reel", null, -2.0, 0.95 + sim.progress * 0.25)
		if _was_overlap and not sim.overlap: _shake = 0.25
		_was_overlap = sim.overlap
		if res != 0:
			_finish(res > 0)
	_shake = maxf(0.0, _shake - delta)
	if randf() < delta * 3.5:
		_bubbles.append({"x": randf(), "y": 1.0, "r": randf_range(2.0, 4.5), "v": randf_range(0.3, 0.7)})
	for b in _bubbles: b.y -= b.v * delta
	_bubbles = _bubbles.filter(func(b): return b.y > 0.0)
	for s in _splashes: s.t += delta
	_splashes = _splashes.filter(func(s): return s.t < 0.5)
	if sim.darting and randf() < delta * 6.0:
		_splashes.append({"x": sim.fish_pos(), "t": 0.0})
	_panel.position.x = (get_viewport().get_visible_rect().size.x - W) / 2.0 + sin(_t * 60.0) * 4.0 * _shake
	_panel.queue_redraw()

func _finish(success: bool) -> void:
	if _done: return
	_done = true
	finished.emit(success)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_panel, "modulate:a", 0.0, 0.3).set_delay(0.12)
	tw.tween_property(_panel, "scale", Vector2(1.08, 1.08) if success else Vector2(0.9, 0.9), 0.3)
	tw.chain().tween_callback(queue_free)

# ---------------------------------------------------------------------------------- drawing
func _box(r: Rect2, fill: Color, radius: int, border := Color.TRANSPARENT, bw := 0, shadow := 0, bottom := 0) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_corner_radius_all(radius)
	sb.corner_detail = 10
	sb.anti_aliasing = true
	if bw > 0:
		sb.border_color = border
		sb.set_border_width_all(bw)
	if bottom > 0:
		sb.border_color = border
		sb.border_width_bottom = bottom
	if shadow > 0:
		sb.shadow_color = UiStyle.SHADOW
		sb.shadow_size = shadow
		sb.shadow_offset = Vector2(0, shadow * 0.45)
	_panel.draw_style_box(sb, r)

func _text(pos: Vector2, s: String, size: int, col: Color, kind := "head", align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	_panel.draw_string(UiStyle.font(kind), pos, s, align, width, size, col)

func _draw_panel() -> void:
	var tw := W - TRACK_X * 2.0
	# window
	_box(Rect2(0, 0, W, H), UiStyle.CREAM, 26, Color("ecd9b6"), 0, 16, 8)
	if in_pool:
		var glow := Color(pool_color, 0.55 + 0.25 * sin(_t * 4.0))
		_box(Rect2(-3, -3, W + 6, H + 6), Color(0, 0, 0, 0), 28, glow, 4)
	# header: title + tier pips + hint
	_text(Vector2(28, 48), "Reel it in!", 30, UiStyle.INK, "bold")
	var pip_x := 214.0
	for i in 5:
		var c := UiStyle.CREAM_3
		if i < fish_tier: c = FishingSpecies.RARITY_COLORS[clampi(fish_tier, 1, 5)]
		_panel.draw_circle(Vector2(pip_x + i * 20.0, 38.0), 7.0, c)
		_panel.draw_arc(Vector2(pip_x + i * 20.0, 38.0), 7.0, 0, TAU, 18, Color(UiStyle.WOOD_DARK, 0.35), 1.5, true)
	var feel: String = ["A little nibbler", "A lively one", "Something strong", "A big fighter!", "A legend tugs the line!"][clampi(fish_tier - 1, 0, 4)]
	_text(Vector2(206, 68), feel, 16, UiStyle.INK_SOFT, "text")
	if in_pool:
		_text(Vector2(W - 28 - 260, 42), "Shimmering pool!", 17, pool_color.darkened(0.4), "bold", HORIZONTAL_ALIGNMENT_RIGHT, 260)
		FishingFx.draw_stars(_panel, Vector2(W - 28 - 158, 36), 1, 1, 7.0, pool_color.darkened(0.2), pool_color)
	_text(Vector2(W - 28 - 330, 70), "Hold  LMB / Space  to reel  ·  Esc  lets go", 15, UiStyle.INK_SOFT, "text", HORIZONTAL_ALIGNMENT_RIGHT, 330)
	# water track
	var tr := Rect2(TRACK_X, TRACK_Y, tw, TRACK_H)
	# the frame warms toward red as the line strains (same value that bends the rod in the world)
	_box(tr.grow(5), UiStyle.WOOD_DARK.lerp(UiStyle.BERRY_DARK, smoothstep(0.62, 1.0, sim.tension())), 18)
	_box(tr, Color("3f88b4"), 14)
	var top := Color("9ee0ef")
	var bot := Color("3f88b4")
	_panel.draw_polygon(PackedVector2Array([tr.position + Vector2(10, 0), Vector2(tr.end.x - 10, tr.position.y),
		Vector2(tr.end.x - 10, tr.end.y), Vector2(tr.position.x + 10, tr.end.y)]), PackedColorArray([top, top, bot, bot]))
	for k in 2:
		var line := PackedVector2Array()
		var yb := TRACK_Y + 15.0 + k * 22.0
		for i in 41:
			var x := TRACK_X + 12.0 + (tw - 24.0) * i / 40.0
			line.append(Vector2(x, yb + sin(i * 0.7 + _t * (2.0 + k) + k) * 2.2))
		_panel.draw_polyline(line, Color(1, 1, 1, 0.22), 2.0, true)
	for b in _bubbles:
		_panel.draw_circle(Vector2(TRACK_X + 12 + b.x * (tw - 24), TRACK_Y + 5 + b.y * (TRACK_H - 10)), b.r, Color(1, 1, 1, 0.35))
	# catch zone
	var zr := Rect2(TRACK_X + sim.zone_x * tw, TRACK_Y - 4, sim.zone_w * tw, TRACK_H + 8)
	var zfill := Color(UiStyle.LEAF_LIGHT, 0.55) if sim.overlap else Color(1, 1, 1, 0.26)
	_box(zr, zfill, 14, UiStyle.LEAF_DARK if sim.overlap else Color(1, 1, 1, 0.85), 3)
	# fish silhouette
	var fx := TRACK_X + sim.fish_pos() * tw
	var fy := TRACK_Y + TRACK_H / 2.0 + sin(_t * 5.0) * 3.0
	var dir := -1.0 if sim.fish_target < sim.fish_x else 1.0
	var tail := sin(_t * (14.0 + fish_tier * 3.0)) * 4.0
	var sz := 1.0 + (fish_tier - 1) * 0.08
	var body := PackedVector2Array()
	for i in 18:
		var a := TAU * i / 18.0
		body.append(Vector2(fx + cos(a) * 18.0 * sz, fy + sin(a) * 9.5 * sz))
	var fcol := Color("1f3442") if not sim.overlap else Color("27465a")
	_panel.draw_colored_polygon(body, fcol)
	_panel.draw_colored_polygon(PackedVector2Array([Vector2(fx - dir * 14.0 * sz, fy),
		Vector2(fx - dir * 29.0 * sz, fy - 11.0 * sz + tail), Vector2(fx - dir * 29.0 * sz, fy + 11.0 * sz + tail)]), fcol)
	_panel.draw_circle(Vector2(fx + dir * 10.0 * sz, fy - 2.0), 2.6, Color(1, 1, 1, 0.9))
	for s in _splashes:
		var a2: float = 1.0 - s.t / 0.5
		var sx: float = TRACK_X + s.x * tw
		for k in 3:
			_panel.draw_circle(Vector2(sx + (k - 1) * 9.0, TRACK_Y + 6.0 - s.t * 30.0 - k % 2 * 5.0), 3.0, Color(1, 1, 1, 0.6 * a2))
	# progress bar
	var br := Rect2(TRACK_X, BAR_Y, tw, 22)
	_box(br, UiStyle.CREAM_3, 11)
	var p := sim.progress
	var pc := UiStyle.BERRY.lerp(UiStyle.GOLD, clampf(p * 2.0, 0, 1)).lerp(UiStyle.LEAF, clampf(p * 2.0 - 1.0, 0, 1))
	if p > 0.01:
		_box(Rect2(br.position, Vector2(maxf(22.0, br.size.x * p), br.size.y)), pc, 11)
		_box(Rect2(br.position + Vector2(6, 3), Vector2(maxf(10.0, br.size.x * p - 12.0), 5)), Color(1, 1, 1, 0.3), 3)
	# reel knob at the end of the bar
	var kc := Vector2(TRACK_X + tw + 0.0, BAR_Y + 11)
	_panel.draw_circle(kc, 14.0, UiStyle.WOOD)
	_panel.draw_circle(kc, 10.0, UiStyle.WOOD_LIGHT)
	var ang := _t * (9.0 if sim.overlap else 1.5)
	_panel.draw_line(kc, kc + Vector2(cos(ang), sin(ang)) * 10.0, UiStyle.WOOD_DARK, 3.0, true)
	_panel.draw_circle(kc + Vector2(cos(ang), sin(ang)) * 10.0, 3.5, UiStyle.CREAM)
