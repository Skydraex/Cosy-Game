class_name FishingMinigame
extends CanvasLayer
## Reel minigame overlay (Palia/Stardew style): hold left mouse (or Space) to push the green catch
## zone right, release to let it drift back. Keep the fish inside the zone to fill the bar.
## Emits finished(success) once and frees itself.

signal finished(success: bool)

const W := 700.0
const H := 178.0
const TRACK_X := 44.0
const TRACK_Y := 70.0
const TRACK_H := 50.0
const BAR_Y := 134.0

const CREAM := Color("fff7e8")
const WOOD := Color("9a6a43")
const WOOD_DARK := Color("6b4529")
const INK := Color("4a3426")
const LEAF := Color("72b04f")
const GOLD := Color("f3bb45")
const BERRY := Color("e2725b")

var difficulty := 0.3
var zone_w := 0.24
var fish_color := Color("2f4a5c")

var zone_x := 0.3          # left edge of zone (0..1-zone_w)
var zone_v := 0.0
var fish_x := 0.5
var fish_target := 0.5
var fish_speed := 2.0
var progress := 0.3
var _retarget := 0.0
var _t := 0.0
var _click_t := 0.0
var _done := false
var _overlap := false
var _bubbles: Array = []
var _panel: Control
var _font: Font

func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = GameplayAssets.ui_font()
	_panel = Control.new()
	_panel.custom_minimum_size = Vector2(W, H)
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
	tw.tween_property(_panel, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_panel, "modulate:a", 1.0, 0.15)
	fish_x = randf_range(0.3, 0.7)
	fish_target = fish_x
	zone_x = clampf(fish_x - zone_w / 2.0, 0.0, 1.0 - zone_w)

func configure(diff: float, zone_width: float, color: Color) -> void:
	difficulty = clampf(diff, 0.0, 1.0)
	zone_w = clampf(zone_width, 0.12, 0.45)
	fish_color = color

func _layout() -> void:
	var vs := get_viewport().get_visible_rect().size
	_panel.position = Vector2((vs.x - W) / 2.0, vs.y - H - 150.0)

func _holding() -> bool:
	return Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_key_pressed(KEY_SPACE) \
		or (InputMap.has_action("use_tool") and Input.is_action_pressed("use_tool"))

func _unhandled_input(e: InputEvent) -> void:
	if _done: return
	if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_finish(false)

func _process(delta: float) -> void:
	if _done:
		return
	_t += delta
	# --- catch zone physics
	var accel := 2.6
	zone_v += (accel if _holding() else -accel) * delta
	zone_v = clampf(zone_v, -1.3, 1.3)
	zone_x += zone_v * delta
	if zone_x < 0.0:
		zone_x = 0.0
		zone_v = absf(zone_v) * 0.25
	elif zone_x > 1.0 - zone_w:
		zone_x = 1.0 - zone_w
		zone_v = -absf(zone_v) * 0.25
	# --- fish behaviour: pick targets, occasionally dart
	_retarget -= delta
	if _retarget <= 0.0:
		var span := lerpf(0.25, 0.8, difficulty)
		fish_target = clampf(fish_x + randf_range(-span, span), 0.04, 0.96)
		_retarget = lerpf(1.7, 0.55, difficulty) * randf_range(0.6, 1.4)
		fish_speed = lerpf(1.2, 4.2, difficulty)
		if randf() < difficulty * 0.4:
			fish_speed *= 2.2   # dart!
	fish_x = lerpf(fish_x, fish_target, 1.0 - exp(-fish_speed * delta))
	var wobble := sin(_t * (3.0 + difficulty * 6.0)) * 0.006 * (1.0 + difficulty * 2.0)
	var fx := clampf(fish_x + wobble, 0.02, 0.98)
	# --- progress
	_overlap = fx >= zone_x and fx <= zone_x + zone_w
	var buff := 1.15 if GameplayBuffs.well_fed() else 1.0
	if _overlap:
		progress += 0.3 * buff * delta
		_click_t -= delta
		if _click_t <= 0.0:
			_click_t = 0.11
			Sfx.play("reel")
	elif _t > 0.8:
		progress -= (0.13 + difficulty * 0.13) * delta
	progress = clampf(progress, 0.0, 1.0)
	# bubbles
	if randf() < delta * 3.0:
		_bubbles.append({"x": randf(), "y": 1.0, "r": randf_range(2.0, 4.5), "v": randf_range(0.3, 0.7)})
	for b in _bubbles:
		b.y -= b.v * delta
	_bubbles = _bubbles.filter(func(b): return b.y > 0.0)
	_panel.queue_redraw()
	if progress >= 1.0:
		_finish(true)
	elif progress <= 0.0:
		_finish(false)

func _finish(success: bool) -> void:
	if _done: return
	_done = true
	finished.emit(success)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_panel, "modulate:a", 0.0, 0.25)
	tw.tween_property(_panel, "scale", Vector2(1.08, 1.08) if success else Vector2(0.9, 0.9), 0.25)
	tw.chain().tween_callback(queue_free)

# ------------------------------------------------------------------ drawing
func _rounded(r: Rect2, fill: Color, radius: int, border := Color.TRANSPARENT, bw := 0, shadow := 0) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_corner_radius_all(radius)
	if bw > 0:
		sb.border_color = border
		sb.set_border_width_all(bw)
	if shadow > 0:
		sb.shadow_color = Color(0.24, 0.14, 0.06, 0.3)
		sb.shadow_size = shadow
		sb.shadow_offset = Vector2(0, 4)
	sb.anti_aliasing = true
	_panel.draw_style_box(sb, r)

func _text(pos: Vector2, s: String, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	var f := _font if _font else ThemeDB.fallback_font
	_panel.draw_string(f, pos, s, align, width, size, col)

func _draw_panel() -> void:
	var tw := W - TRACK_X * 2.0
	_rounded(Rect2(0, 0, W, H), CREAM, 22, WOOD, 4, 10)
	# header
	_text(Vector2(26, 44), "Reel it in!", 28, INK)
	var hint := "Hold Left Mouse / Space  ·  Esc to let go"
	_text(Vector2(W - 26 - 360, 40), hint, 17, Color(INK, 0.65), HORIZONTAL_ALIGNMENT_RIGHT, 360)
	# water track
	var tr := Rect2(TRACK_X, TRACK_Y, tw, TRACK_H)
	_rounded(tr.grow(4), WOOD_DARK, 16)
	var top := Color("8fd3e8")
	var bot := Color("3f88b4")
	var cols := PackedColorArray([top, top, bot, bot])
	_rounded(tr, bot, 13)
	_panel.draw_polygon(PackedVector2Array([tr.position + Vector2(8, 0), tr.position + Vector2(tr.size.x - 8, 0), tr.end - Vector2(8, 0), tr.position + Vector2(8, tr.size.y)]), cols)
	# gentle wave lines
	for k in 2:
		var line := PackedVector2Array()
		var yb := TRACK_Y + 14.0 + k * 20.0
		for i in 41:
			var x := TRACK_X + 10.0 + (tw - 20.0) * i / 40.0
			line.append(Vector2(x, yb + sin(i * 0.7 + _t * (2.0 + k) + k) * 2.2))
		_panel.draw_polyline(line, Color(1, 1, 1, 0.22), 2.0, true)
	for b in _bubbles:
		_panel.draw_circle(Vector2(TRACK_X + 10 + b.x * (tw - 20), TRACK_Y + 4 + b.y * (TRACK_H - 8)), b.r, Color(1, 1, 1, 0.35))
	# catch zone
	var zr := Rect2(TRACK_X + zone_x * tw, TRACK_Y - 3, zone_w * tw, TRACK_H + 6)
	var zc := Color(LEAF, 0.55) if _overlap else Color(1, 1, 1, 0.28)
	_rounded(zr, zc, 12, LEAF if _overlap else Color(1, 1, 1, 0.8), 3)
	# fish silhouette
	var fx := TRACK_X + clampf(fish_x + sin(_t * (3.0 + difficulty * 6.0)) * 0.006, 0.02, 0.98) * tw
	var fy := TRACK_Y + TRACK_H / 2.0 + sin(_t * 5.0) * 3.0
	var dir := -1.0 if fish_target < fish_x else 1.0
	var tail := sin(_t * 14.0) * 4.0
	var body := PackedVector2Array()
	for i in 16:
		var a := TAU * i / 16.0
		body.append(Vector2(fx + cos(a) * 17.0, fy + sin(a) * 9.0))
	var fcol := Color("1f3442") if not _overlap else Color("27465a")
	_panel.draw_colored_polygon(body, fcol)
	_panel.draw_colored_polygon(PackedVector2Array([
		Vector2(fx - dir * 13.0, fy), Vector2(fx - dir * 27.0, fy - 10.0 + tail), Vector2(fx - dir * 27.0, fy + 10.0 + tail)]), fcol)
	_panel.draw_circle(Vector2(fx + dir * 9.0, fy - 2.0), 2.6, Color(1, 1, 1, 0.9))
	# progress bar
	var br := Rect2(TRACK_X, BAR_Y, tw, 20)
	_rounded(br, Color("ead8b8"), 10)
	var pc := BERRY.lerp(GOLD, clampf(progress * 2.0, 0, 1)).lerp(LEAF, clampf(progress * 2.0 - 1.0, 0, 1))
	if progress > 0.01:
		_rounded(Rect2(br.position, Vector2(maxf(20.0, br.size.x * progress), br.size.y)), pc, 10)
