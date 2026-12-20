class_name FarmOverlay
extends CanvasLayer
## Farm-owned screen bits: the build-mode hint bar and the sleep fade.

var _panel: PanelContainer
var _title: Label
var _cost: Label
var _status: Label
var _keys: Label
var _fade: ColorRect
var _mode: Label
var _banner: PanelContainer
var _banner_title: Label
var _banner_line: Label
var _banner_tw: Tween

func _ready() -> void:
	name = "FarmOverlay"
	layer = 5
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.99, 0.95, 0.85, 0.93)
	sb.border_color = Color(0.55, 0.38, 0.22)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(16)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 10
	sb.content_margin_bottom = 12
	sb.shadow_color = Color(0, 0, 0, 0.25)
	sb.shadow_size = 6
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.offset_bottom = -118
	root.add_child(_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(vb)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 18)
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(top)
	_title = _label(26, Color(0.36, 0.22, 0.1))
	top.add_child(_title)
	_cost = _label(19, Color(0.42, 0.33, 0.24))
	top.add_child(_cost)
	_status = _label(19, Color(0.75, 0.25, 0.2))
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_status)
	_mode = _label(17, Color(0.3, 0.45, 0.6))
	_mode.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_mode)
	_keys = _label(16, Color(0.45, 0.38, 0.3))
	_keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_keys)
	_panel.visible = false

	_banner = PanelContainer.new()
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bsb := sb.duplicate()
	bsb.bg_color = Color(0.99, 0.95, 0.85, 0.9)
	_banner.add_theme_stylebox_override("panel", bsb)
	_banner.anchor_left = 0.5
	_banner.anchor_right = 0.5
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.offset_top = 110
	var bvb := VBoxContainer.new()
	bvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.add_child(bvb)
	_banner_title = _label(28, Color(0.36, 0.22, 0.1))
	_banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bvb.add_child(_banner_title)
	_banner_line = _label(18, Color(0.32, 0.45, 0.28))
	_banner_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bvb.add_child(_banner_line)
	_banner.modulate.a = 0.0
	_banner.visible = false
	root.add_child(_banner)

	_fade = ColorRect.new()
	_fade.color = Color(0.03, 0.04, 0.1, 0.0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.visible = false
	root.add_child(_fade)

func _label(sz: int, col: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func show_build_hint(h: Dictionary) -> void:
	_panel.visible = true
	_title.text = h.get("title", "")
	_cost.text = h.get("cost", "")
	_cost.visible = _cost.text != ""
	_status.text = h.get("status", "")
	_status.visible = _status.text != ""
	_status.add_theme_color_override("font_color", Color(0.3, 0.55, 0.25) if h.get("valid", false) else Color(0.78, 0.26, 0.2))
	_keys.text = h.get("keys", "")
	_mode.text = h.get("mode", "")
	_mode.visible = _mode.text != ""
	_mode.add_theme_color_override("font_color", Color(0.72, 0.45, 0.15) if h.get("free", false) else Color(0.3, 0.45, 0.6))

## "<Owner>'s Farm — you can: farm · place" banner when entering someone's plot (fades out after a few seconds).
func show_banner(title: String, line: String) -> void:
	_banner_title.text = title
	_banner_line.text = line
	_banner.visible = true
	if _banner_tw: _banner_tw.kill()
	_banner_tw = create_tween()
	_banner_tw.tween_property(_banner, "modulate:a", 1.0, 0.35)
	_banner_tw.tween_interval(3.5)
	_banner_tw.tween_property(_banner, "modulate:a", 0.0, 0.8)
	_banner_tw.tween_callback(func(): _banner.visible = false)

func banner_text() -> String:
	return _banner_title.text + " — " + _banner_line.text if _banner.visible else ""

func hide_build_hint() -> void:
	_panel.visible = false

## Fade to night-blue, call `mid` while dark, fade back.
func sleep_fade(mid: Callable = Callable()) -> void:
	_fade.visible = true
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.8)
	tw.tween_interval(0.6)
	if mid.is_valid():
		tw.tween_callback(mid)
	tw.tween_interval(0.5)
	tw.tween_property(_fade, "color:a", 0.0, 1.1)
	tw.tween_callback(func(): _fade.visible = false)
