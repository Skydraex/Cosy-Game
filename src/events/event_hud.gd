extends CanvasLayer
## Event announcements + tracker (Events team).
##  * (Disabled by SPEC v16 — see ANNOUNCE.) Banner: slides down from the top centre when an event starts (title, blurb, hint, glyph).
##    If the UI exposes a "top_center" slot (HUD.get_slot("top_center")) the banner lives there.
##  * Tracker: small pills under the top edge for each active event: glyph, name, distance and an
##    arrow pointing toward it relative to the camera, so players can find events without a map.

const FONT_BOLD := "res://src/ui/fonts/fredoka-latin-700-normal.woff2"
const FONT_HEAD := "res://src/ui/fonts/fredoka-latin-600-normal.woff2"
const FONT_BODY := "res://src/ui/fonts/fredoka-latin-500-normal.woff2"
const CREAM := Color("fff7e8")
const INK := Color("4a3426")
const INK_SOFT := Color("7d6450")
const WOOD := Color("9a6a43")
const WOOD_DARK := Color("6b4529")

var _col: VBoxContainer       # our column (inside the UI's "top_center" slot when it exists)
var _tracker: HBoxContainer
var _queue: Array = []
var _showing := false
var _pills: Dictionary = {}   # uid -> pill control
var _own_root: Control

func _ready() -> void:
	layer = 11
	_col = VBoxContainer.new()
	_col.name = "EventColumn"
	_col.add_theme_constant_override("separation", 10)
	_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_col.alignment = BoxContainer.ALIGNMENT_BEGIN
	_tracker = HBoxContainer.new()
	_tracker.name = "Tracker"
	_tracker.add_theme_constant_override("separation", 10)
	_tracker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tracker.alignment = BoxContainer.ALIGNMENT_CENTER
	_tracker.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_col.add_child(_tracker)
	_attach.call_deferred()

## Use the UI team's "top_center" HUD slot (above its toasts) when available, else our own layer.
func _attach() -> void:
	var hud := get_node_or_null("/root/Main/WorldRoot/HUD")
	if hud and hud.has_method("add_widget"):
		_col.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		hud.add_widget("top_center", _col)
		var slot: Node = _col.get_parent()
		if slot: slot.move_child(_col, 0)
		return
	_own_root = Control.new()
	_own_root.name = "EventUi"
	_own_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_own_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_own_root)
	_col.anchor_left = 0.5
	_col.anchor_right = 0.5
	_col.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_col.offset_top = 16
	_own_root.add_child(_col)

func _exit_tree() -> void:
	if is_instance_valid(_col) and _col.get_parent() != _own_root:
		_col.queue_free()

func minimap() -> Object:
	var hud := get_node_or_null("/root/Main/WorldRoot/HUD")
	if hud == null: return null
	var m = hud.get("minimap")
	return m if m != null and m.has_method("set_waypoint") else null

static func _font(path: String) -> Font:
	return load(path) if ResourceLoader.exists(path) else null

static func _lbl(text: String, size: int, color: Color, font_path: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	var f := _font(font_path)
	if f: l.add_theme_font_override("font", f)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

# ============================================================ banner
## SPEC v16 (P38, owner 23 Dec): world events are discovered, not announced. No banner, no top-of-screen pills,
## no minimap pins. Kept as the CanvasLayer the merchant panel lives on; announce/refresh are inert unless re-enabled.
const ANNOUNCE := false

func announce(d: Dictionary) -> void:
	if not ANNOUNCE or d.is_empty(): return
	_queue.append(d)
	if not _showing:
		_next()

func _next() -> void:
	if _queue.is_empty():
		_showing = false
		return
	_showing = true
	var d: Dictionary = _queue.pop_front()
	var mgr := get_parent()
	if mgr and mgr.has_method("is_active") and d.has("id") and not mgr.is_active(String(d.id)):
		_next()   # it already ended while queued
		return
	var col: Color = d.get("color", Color("ffd25e"))
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var sb := StyleBoxFlat.new()
	sb.bg_color = CREAM
	sb.set_corner_radius_all(26)
	sb.border_color = col.darkened(0.15)
	sb.set_border_width_all(4)
	sb.border_width_bottom = 7
	sb.shadow_color = Color(0.24, 0.14, 0.06, 0.3)
	sb.shadow_size = 14
	sb.shadow_offset = Vector2(0, 5)
	sb.content_margin_left = 18
	sb.content_margin_right = 30
	sb.content_margin_top = 12
	sb.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel", sb)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 16)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(hb)
	var glyph := EvGlyph.new()
	glyph.kind = String(d.get("icon", "star"))
	glyph.color = col
	glyph.custom_minimum_size = Vector2(78, 78)
	glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	glyph.ring = true
	hb.add_child(glyph)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_child(vb)
	vb.add_child(_lbl("WORLD EVENT", 14, col.darkened(0.35), FONT_BOLD))
	vb.add_child(_lbl(String(d.get("name", "")), 34, INK, FONT_BOLD))
	var blurb := _lbl(String(d.get("blurb", "")), 19, INK, FONT_HEAD)
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	blurb.custom_minimum_size = Vector2(minf(560.0, blurb.get_minimum_size().x), 0)
	vb.add_child(blurb)
	vb.add_child(_lbl(String(d.get("hint", "")), 16, INK_SOFT, FONT_BODY))
	_col.add_child(panel)
	panel.modulate.a = 0.0
	await get_tree().process_frame
	if not is_instance_valid(panel): return
	panel.pivot_offset = panel.size * 0.5
	panel.scale = Vector2(0.6, 0.6)
	var tw := panel.create_tween()
	tw.set_parallel(true)
	tw.tween_property(panel, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(panel, "modulate:a", 1.0, 0.25)
	glyph.pulse()
	# hold ~7.5 s, but drop early if the event already ended
	var t := 0.0
	while t < 7.5 and is_instance_valid(panel):
		await get_tree().process_frame
		t += get_process_delta_time()
		if mgr and mgr.has_method("is_active") and d.has("id") and not mgr.is_active(String(d.id)):
			break
	if is_instance_valid(panel):
		var out := panel.create_tween()
		out.set_parallel(true)
		out.tween_property(panel, "modulate:a", 0.0, 0.4)
		out.tween_property(panel, "scale", Vector2(0.85, 0.85), 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		await get_tree().create_timer(0.45).timeout
		if is_instance_valid(panel): panel.queue_free()
	_next()

# ============================================================ tracker
func refresh() -> void:
	var mgr := get_parent()
	if mgr == null or not mgr.has_method("active_events"): return
	if not ANNOUNCE:
		return
	var seen := {}
	for e in mgr.active_events():
		seen[e.uid] = true
		if not _pills.has(e.uid):
			_pills[e.uid] = _make_pill(e)
			_tracker.add_child(_pills[e.uid])
			var mm := minimap()
			if mm: mm.set_waypoint("event_" + String(e.uid), e.pos, e.color)
	for u in _pills.keys():
		if not seen.has(u):
			var p: Control = _pills[u]
			_pills.erase(u)
			var mm2 := minimap()
			if mm2: mm2.clear_waypoint("event_" + String(u))
			var tw := p.create_tween()
			tw.tween_property(p, "modulate:a", 0.0, 0.3)
			tw.tween_callback(p.queue_free)

func _make_pill(e: Dictionary) -> Control:
	var col: Color = e.get("color", Color.WHITE)
	var pc := PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(CREAM, 0.92)
	sb.set_corner_radius_all(18)
	sb.border_color = col.darkened(0.1)
	sb.set_border_width_all(3)
	sb.content_margin_left = 6
	sb.content_margin_right = 14
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	sb.shadow_color = Color(0.24, 0.14, 0.06, 0.22)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 2)
	pc.add_theme_stylebox_override("panel", sb)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(hb)
	var g := EvGlyph.new()
	g.kind = String(e.get("icon", "star"))
	g.color = col
	g.custom_minimum_size = Vector2(30, 30)
	hb.add_child(g)
	var l := _lbl(String(e.name), 17, INK, FONT_HEAD)
	l.name = "Name"
	hb.add_child(l)
	var dist := _lbl("", 15, INK_SOFT, FONT_BODY)
	dist.name = "Dist"
	hb.add_child(dist)
	var arrow := EvGlyph.new()
	arrow.kind = "arrow"
	arrow.color = col.darkened(0.25)
	arrow.custom_minimum_size = Vector2(22, 22)
	arrow.name = "Arrow"
	hb.add_child(arrow)
	pc.set_meta("pos", e.pos)
	pc.set_meta("color", col)
	pc.modulate.a = 0.0
	pc.create_tween().tween_property(pc, "modulate:a", 1.0, 0.4)
	return pc

func _process(_dt: float) -> void:
	if _pills.is_empty(): return
	var me := Net.local_player()
	var cam := get_viewport().get_camera_3d()
	if me == null: return
	var yaw := 0.0
	if cam:
		var f := -cam.global_transform.basis.z
		yaw = atan2(f.x, -f.z)
	var mgr := get_parent()
	for u in _pills:
		var pill: Control = _pills[u]
		var n: Node3D = mgr.event_node(u) if mgr and mgr.has_method("event_node") else null
		var target: Vector3 = pill.get_meta("pos")
		if n and n.has_method("tracker_pos"):
			target = n.tracker_pos()
		if n and n.has_method("tracker_pos") and Engine.get_process_frames() % 15 == 0:
			var mm := minimap()
			if mm: mm.set_waypoint("event_" + String(u), target, pill.get_meta("color", Color.WHITE))
		var d := Vector2(target.x - me.global_position.x, target.z - me.global_position.z)
		var dist_l: Label = pill.find_child("Dist", true, false)
		var arrow: Control = pill.find_child("Arrow", true, false)
		if d.length() < 12.0:
			dist_l.text = "here!"
			arrow.visible = false
		else:
			dist_l.text = "%d m" % int(d.length())
			arrow.visible = true
			var ang := atan2(d.x, -d.y) - yaw
			arrow.rotation = ang
			arrow.pivot_offset = arrow.size * 0.5

# ============================================================ glyphs
class EvGlyph extends Control:
	var kind := "star"
	var color := Color.WHITE
	var ring := false
	var _t := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func pulse() -> void:
		pivot_offset = size * 0.5
		scale = Vector2(0.4, 0.4)
		var tw := create_tween()
		tw.tween_property(self, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

	func _process(dt: float) -> void:
		if ring:
			_t += dt
			queue_redraw()

	func _draw() -> void:
		var s := minf(size.x, size.y)
		var c := size * 0.5
		var r := s * 0.5
		if kind == "arrow":
			var pts := PackedVector2Array([c + Vector2(0, -r * 0.85), c + Vector2(r * 0.7, r * 0.6), c + Vector2(0, r * 0.25), c + Vector2(-r * 0.7, r * 0.6)])
			draw_colored_polygon(pts, color)
			return
		draw_circle(c, r, color)
		draw_circle(c, r * 0.86, color.lightened(0.35))
		if ring:
			var a := _t * 1.6
			for i in 3:
				var aa := a + i * TAU / 3.0
				draw_circle(c + Vector2(cos(aa), sin(aa)) * r * 0.93, r * 0.07, Color(1, 1, 1, 0.9))
		var ink := color.darkened(0.5)
		var u := r * 0.55
		match kind:
			"star":
				draw_colored_polygon(_star(c, u, u * 0.45, 5), Color.WHITE)
				draw_polyline(_close(_star(c, u, u * 0.45, 5)), ink, maxf(1.5, r * 0.06), true)
			"tree":
				draw_rect(Rect2(c + Vector2(-u * 0.14, u * 0.1), Vector2(u * 0.28, u * 0.8)), Color("8a5a35"))
				for o in [Vector2(0, -u * 0.35), Vector2(-u * 0.42, 0.05 * u), Vector2(u * 0.42, 0.05 * u)]:
					draw_circle(c + o, u * 0.5, Color("5d9c3e"))
				draw_circle(c + Vector2(-u * 0.15, -u * 0.5), u * 0.2, Color("8fd06a"))
			"fish":
				var body := PackedVector2Array()
				for i in 24:
					var t := TAU * i / 24.0
					body.append(c + Vector2(cos(t) * u * 0.75 - u * 0.1, sin(t) * u * 0.42))
				draw_colored_polygon(body, Color("ffd25e"))
				draw_colored_polygon(PackedVector2Array([c + Vector2(u * 0.55, 0), c + Vector2(u * 1.0, -u * 0.45), c + Vector2(u * 1.0, u * 0.45)]), Color("f0a830"))
				draw_circle(c + Vector2(-u * 0.5, -u * 0.08), u * 0.1, ink)
			"wisp":
				draw_circle(c, u * 0.75, Color(0.7, 1, 1, 0.5))
				draw_circle(c, u * 0.45, Color.WHITE)
				draw_circle(c + Vector2(u * 0.6, u * 0.5), u * 0.15, Color.WHITE)
				draw_circle(c + Vector2(u * 0.9, u * 0.8), u * 0.09, Color.WHITE)
			"cart":
				draw_rect(Rect2(c + Vector2(-u * 0.8, -u * 0.35), Vector2(u * 1.6, u * 0.7)), Color("b9784a"))
				draw_colored_polygon(PackedVector2Array([c + Vector2(-u * 0.9, -u * 0.35), c + Vector2(0, -u * 0.95), c + Vector2(u * 0.9, -u * 0.35)]), Color("e98bb5"))
				draw_circle(c + Vector2(-u * 0.45, u * 0.45), u * 0.28, ink)
				draw_circle(c + Vector2(u * 0.45, u * 0.45), u * 0.28, ink)
			"flower":
				for i in 5:
					var t := TAU * i / 5.0
					var cols := [Color("ff8fb1"), Color("ffd25e"), Color("8fd6ff"), Color("b59bff"), Color("9fe08a")]
					draw_circle(c + Vector2(cos(t), sin(t)) * u * 0.48, u * 0.36, cols[i])
				draw_circle(c, u * 0.26, Color.WHITE)
			"lantern":
				draw_line(c + Vector2(0, -u), c + Vector2(0, -u * 0.6), ink, 2.0)
				var lp := PackedVector2Array()
				for i in 20:
					var t := TAU * i / 20.0
					lp.append(c + Vector2(cos(t) * u * 0.55, sin(t) * u * 0.7 + u * 0.1))
				draw_colored_polygon(lp, Color("ff9d3c"))
				draw_circle(c + Vector2(0, u * 0.1), u * 0.25, Color("fff0a0"))
			"crop":
				var pts := PackedVector2Array()
				for i in 24:
					var t := TAU * i / 24.0
					pts.append(c + Vector2(cos(t) * u * 0.78, sin(t) * u * 0.6 + u * 0.15))
				draw_colored_polygon(pts, Color("f29a3a"))
				draw_line(c + Vector2(0, -u * 0.4), c + Vector2(u * 0.15, -u * 0.85), Color("4f8a37"), 4.0)
			"gem":
				var g := PackedVector2Array([c + Vector2(0, -u * 0.9), c + Vector2(u * 0.65, -u * 0.2), c + Vector2(0, u * 0.9), c + Vector2(-u * 0.65, -u * 0.2)])
				draw_colored_polygon(g, Color("ffcf7a"))
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -u * 0.9), c + Vector2(u * 0.3, -u * 0.2), c + Vector2(-u * 0.3, -u * 0.2)]), Color.WHITE)
			"mushroom":
				draw_rect(Rect2(c + Vector2(-u * 0.2, -u * 0.05), Vector2(u * 0.4, u * 0.8)), Color("fff1dc"))
				var cap := PackedVector2Array()
				for i in 13:
					var t := PI + PI * i / 12.0
					cap.append(c + Vector2(cos(t) * u * 0.85, sin(t) * u * 0.75))
				draw_colored_polygon(cap, Color("b07cf0"))
				draw_circle(c + Vector2(-u * 0.35, -u * 0.35), u * 0.12, Color.WHITE)
				draw_circle(c + Vector2(u * 0.25, -u * 0.5), u * 0.1, Color.WHITE)
			"paw":
				draw_circle(c + Vector2(0, u * 0.3), u * 0.42, Color("8a5a35"))
				for o in [Vector2(-u * 0.55, -u * 0.15), Vector2(-u * 0.2, -u * 0.55), Vector2(u * 0.2, -u * 0.55), Vector2(u * 0.55, -u * 0.15)]:
					draw_circle(c + o, u * 0.2, Color("8a5a35"))
			_:
				draw_circle(c, u * 0.5, Color.WHITE)

	static func _star(c: Vector2, ro: float, ri: float, n: int) -> PackedVector2Array:
		var p := PackedVector2Array()
		for i in n * 2:
			var t := -PI / 2.0 + PI * i / n
			var rr := ro if i % 2 == 0 else ri
			p.append(c + Vector2(cos(t), sin(t)) * rr)
		return p

	static func _close(p: PackedVector2Array) -> PackedVector2Array:
		var q := p.duplicate()
		q.append(p[0])
		return q
