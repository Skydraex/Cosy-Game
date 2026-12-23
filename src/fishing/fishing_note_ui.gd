extends CanvasLayer
## A message-in-a-bottle note on screen (SPEC v23): a small sheet of paper, title + handwritten-ish text.
## Click, E, Space or Esc closes it. Frees the mouse while open (UI panel contract: Events.ui_panel_toggled).

var title := ""
var body := ""
var _panel: PanelContainer
var _t := 0.0
var _prev_mouse := Input.MOUSE_MODE_CAPTURED

func _ready() -> void:
	layer = 60
	Events.ui_panel_toggled.emit("fishing_note", true)
	_prev_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.04, 0.03, 0.35)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("f3e8cf")
	sb.border_color = Color("c9b48c")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.content_margin_top = 22
	sb.content_margin_bottom = 20
	sb.shadow_color = Color(0, 0, 0, 0.25)
	sb.shadow_size = 10
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.custom_minimum_size = Vector2(460, 0)
	center.add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	_panel.add_child(v)
	var h := Label.new()
	h.text = title
	h.add_theme_font_size_override("font_size", 22)
	h.add_theme_color_override("font_color", Color("5a4127"))
	v.add_child(h)
	var b := Label.new()
	b.text = body
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size = Vector2(404, 0)
	b.add_theme_font_size_override("font_size", 17)
	b.add_theme_color_override("font_color", Color("4a3a2a"))
	v.add_child(b)
	var hint := Label.new()
	hint.text = "Click to fold it away"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color("8a7458"))
	v.add_child(hint)
	_panel.modulate.a = 0.0
	_panel.rotation_degrees = -1.5
	create_tween().tween_property(_panel, "modulate:a", 1.0, 0.25)
	FishingFx.sound("ui_click")

func _process(delta: float) -> void:
	_t += delta

func _input(e: InputEvent) -> void:
	if _t < 0.3: return
	var close := false
	if e is InputEventMouseButton and e.pressed: close = true
	elif e is InputEventKey and e.pressed and not e.echo and (e as InputEventKey).keycode in [KEY_ESCAPE, KEY_E, KEY_SPACE, KEY_ENTER]: close = true
	if close:
		get_viewport().set_input_as_handled()
		close_note()

func close_note() -> void:
	set_process_input(false)
	Events.ui_panel_toggled.emit("fishing_note", false)
	Input.mouse_mode = _prev_mouse
	queue_free()
