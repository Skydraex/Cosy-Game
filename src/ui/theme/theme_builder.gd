class_name UiThemeBuilder
extends RefCounted
## Builds the global Hearthvale Theme from UiStyle's palette.
## Regenerate the saved .tres after changing anything here:
##   tools/godot.sh --headless -s res://src/ui/theme/save_theme.gd

const C = preload("res://src/ui/ui_style.gd")

static func build() -> Theme:
	var t := Theme.new()
	t.default_font = C.font("body")
	t.default_font_size = C.BODY

	# ---------------- Label (type scale: title / header / body / small / caption)
	t.set_color("font_color", "Label", C.INK)
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0))
	t.set_constant("line_spacing", "Label", 2)
	_label_var(t, "TitleLabel", "head", C.TITLE, C.INK)
	_label_var(t, "HeaderLabel", "head", C.HEADER, C.INK)
	_label_var(t, "SubLabel", "body", C.BODY, C.INK_SOFT)
	_label_var(t, "TextLabel", "text", C.BODY, C.INK_SOFT)
	_label_var(t, "SmallLabel", "text", C.SMALL, C.INK_SOFT)
	_label_var(t, "CaptionLabel", "text", C.CAPTION, C.INK_SOFT)
	t.set_type_variation("HudLabel", "Label")
	t.set_font("font", "HudLabel", C.font("bold"))
	t.set_color("font_color", "HudLabel", Color("fffaf0"))
	t.set_color("font_outline_color", "HudLabel", Color(C.WOOD_DARK.darkened(0.25), 0.9))
	t.set_constant("outline_size", "HudLabel", 3)
	t.set_color("font_shadow_color", "HudLabel", Color(0, 0, 0, 0.35))
	t.set_constant("shadow_offset_y", "HudLabel", 1)
	t.set_font_size("font_size", "HudLabel", C.SMALL)

	# ---------------- RichTextLabel
	t.set_font("normal_font", "RichTextLabel", C.font("text"))
	t.set_font("bold_font", "RichTextLabel", C.font("bold"))
	t.set_font_size("normal_font_size", "RichTextLabel", C.BODY)
	t.set_font_size("bold_font_size", "RichTextLabel", C.BODY)
	t.set_color("default_color", "RichTextLabel", C.INK_SOFT)
	t.set_stylebox("normal", "RichTextLabel", StyleBoxEmpty.new())
	t.set_stylebox("focus", "RichTextLabel", StyleBoxEmpty.new())

	# ---------------- Buttons (flat face, 1 px border, 2 px base line, 6 px radius)
	_button(t, "Button", Color("fbf4e6"), Color("c9ad84"), C.INK, Color("fffaf0"), Color("efe2c8"))
	_button(t, "PrimaryButton", C.LEAF, C.LEAF_DARK, Color("fffaf0"), Color("6aa64c"), Color("538a39"), true)
	_button(t, "AccentButton", C.GOLD, C.GOLD_DARK, C.WOOD_DARK, Color("e8b54f"), Color("cf9630"), false)
	_button(t, "DangerButton", C.BERRY, C.BERRY_DARK, Color("fffaf0"), Color("d27059"), Color("b4533f"), true)
	_button(t, "SkyButton", C.SKY, C.SKY_DARK, Color("fffaf0"), Color("6caad1"), Color("4f8cb6"), true)
	_button(t, "WoodButton", C.WOOD, C.WOOD_DARK, C.CREAM, Color("9b6f4a"), Color("7a5334"), true)
	for v in ["PrimaryButton", "DangerButton", "SkyButton", "WoodButton", "AccentButton"]:
		t.set_font("font", v, C.font("bold"))
		t.set_font_size("font_size", v, C.BODY)
	# Big menu buttons (main menu, Play): same shape, larger type and padding
	t.set_type_variation("BigButton", "PrimaryButton")
	t.set_font_size("font_size", "BigButton", C.HEADER)
	t.set_stylebox("normal", "BigButton", C.lip_box(C.LEAF, C.LEAF_DARK, C.R_MD, 2, 28, 12))
	t.set_stylebox("hover", "BigButton", C.lip_box(Color("6aa64c"), C.LEAF_DARK, C.R_MD, 2, 28, 12))
	t.set_stylebox("focus", "BigButton", _focus_ring(C.R_MD))
	t.set_stylebox("pressed", "BigButton", C.lip_box(Color("538a39"), C.LEAF_DARK, C.R_MD, 1, 28, 12))
	t.set_type_variation("BigCreamButton", "Button")
	t.set_font("font", "BigCreamButton", C.font("bold"))
	t.set_font_size("font_size", "BigCreamButton", C.HEADER)
	t.set_stylebox("normal", "BigCreamButton", C.lip_box(C.CREAM, Color("c9ad84"), C.R_MD, 2, 28, 12))
	t.set_stylebox("hover", "BigCreamButton", C.lip_box(Color("fffaf0"), Color("b8976a"), C.R_MD, 2, 28, 12))
	t.set_stylebox("pressed", "BigCreamButton", C.lip_box(Color("efe2c8"), Color("c9ad84"), C.R_MD, 1, 28, 12))
	t.set_stylebox("focus", "BigCreamButton", _focus_ring(C.R_MD))
	# Flat/ghost button (links, small icon buttons)
	t.set_type_variation("GhostButton", "Button")
	for st in ["normal", "pressed", "disabled"]:
		t.set_stylebox(st, "GhostButton", C.box(Color(0, 0, 0, 0), C.R_SM, Color.TRANSPARENT, 0, 0, 8))
	t.set_stylebox("hover", "GhostButton", C.box(Color(C.WOOD, 0.10), C.R_SM, Color.TRANSPARENT, 0, 0, 8))
	t.set_color("font_color", "GhostButton", C.INK_SOFT)
	t.set_color("font_hover_color", "GhostButton", C.INK)
	# Close button: small square, quiet until hovered
	t.set_type_variation("CloseButton", "Button")
	t.set_font("font", "CloseButton", C.font("bold"))
	t.set_font_size("font_size", "CloseButton", 22)
	var cb := C.box(Color(C.WOOD, 0.0), C.R_SM, Color(C.WOOD, 0.35), 1, 0, 0)
	t.set_stylebox("normal", "CloseButton", cb)
	t.set_stylebox("hover", "CloseButton", C.box(C.BERRY, C.R_SM, C.BERRY_DARK, 1, 0, 0))
	t.set_stylebox("pressed", "CloseButton", C.box(C.BERRY_DARK, C.R_SM, C.BERRY_DARK, 1, 0, 0))
	t.set_stylebox("focus", "CloseButton", _focus_ring(C.R_SM))
	t.set_color("font_color", "CloseButton", C.INK_SOFT)
	for c in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(c, "CloseButton", Color("fffaf0"))
	t.set_color("font_focus_color", "CloseButton", C.INK)
	# Tabs: text tabs with an underline for the active one
	t.set_type_variation("TabButton", "Button")
	t.set_font("font", "TabButton", C.font("bold"))
	t.set_font_size("font_size", "TabButton", C.BODY)
	var tab := C.box(Color(0, 0, 0, 0), C.R_SM, Color.TRANSPARENT, 0, 0, 8)
	tab.content_margin_left = 12; tab.content_margin_right = 12
	tab.content_margin_top = 6; tab.content_margin_bottom = 8
	t.set_stylebox("normal", "TabButton", tab)
	var tabh: StyleBoxFlat = tab.duplicate(); tabh.bg_color = Color(C.WOOD, 0.08)
	t.set_stylebox("hover", "TabButton", tabh)
	var tabp: StyleBoxFlat = tab.duplicate()
	tabp.bg_color = Color(C.WOOD, 0.10)
	tabp.border_color = C.WOOD
	tabp.border_width_bottom = 2
	tabp.corner_radius_bottom_left = 0; tabp.corner_radius_bottom_right = 0
	t.set_stylebox("pressed", "TabButton", tabp)
	t.set_stylebox("hover_pressed", "TabButton", tabp)
	t.set_stylebox("focus", "TabButton", _focus_ring(C.R_SM))
	t.set_color("font_color", "TabButton", C.INK_SOFT)
	t.set_color("font_hover_color", "TabButton", C.INK)
	t.set_color("font_pressed_color", "TabButton", C.WOOD_DARK)
	t.set_color("font_hover_pressed_color", "TabButton", C.WOOD_DARK)
	t.set_color("font_focus_color", "TabButton", C.INK)
	# Slots / swatches: the owner draws the content, the frame is a crisp 1 px tile
	t.set_type_variation("SlotButton", "Button")
	t.set_stylebox("normal", "SlotButton", C.box(C.CREAM_2, C.R_SM, C.LINE, 1, 0, 4))
	t.set_stylebox("hover", "SlotButton", C.box(Color("f8eedb"), C.R_SM, C.WOOD_LIGHT, 1, 0, 4))
	t.set_stylebox("pressed", "SlotButton", C.box(Color("fbf0d6"), C.R_SM, C.GOLD, 2, 0, 4))
	t.set_stylebox("hover_pressed", "SlotButton", C.box(Color("fbf0d6"), C.R_SM, C.GOLD, 2, 0, 4))
	t.set_stylebox("focus", "SlotButton", _focus_ring(C.R_SM))
	t.set_stylebox("disabled", "SlotButton", C.box(Color(C.CREAM_2, 0.6), C.R_SM, C.LINE_SOFT, 1, 0, 4))
	# List rows (selectable cards)
	t.set_type_variation("RowButton", "Button")
	t.set_font_size("font_size", "RowButton", C.BODY)
	var row := C.box(Color("f8eedb"), C.R_SM, C.LINE, 1, 0, 8)
	row.content_margin_left = 12; row.content_margin_right = 12
	t.set_stylebox("normal", "RowButton", row)
	var rowh: StyleBoxFlat = row.duplicate(); rowh.bg_color = Color("fdf6e8"); rowh.border_color = C.WOOD_LIGHT
	t.set_stylebox("hover", "RowButton", rowh)
	var rowp: StyleBoxFlat = row.duplicate(); rowp.bg_color = Color("fbefd2"); rowp.border_color = C.GOLD_DARK; rowp.set_border_width_all(2)
	t.set_stylebox("pressed", "RowButton", rowp)
	t.set_stylebox("hover_pressed", "RowButton", rowp)
	t.set_stylebox("focus", "RowButton", _focus_ring(C.R_SM))
	t.set_constant("h_separation", "RowButton", 12)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		t.set_color(c, "RowButton", C.INK)

	# ---------------- Panels
	t.set_stylebox("panel", "PanelContainer", C.box(C.CREAM, C.R_MD, C.LINE, 1, 0, 16))
	t.set_stylebox("panel", "Panel", C.box(C.CREAM, C.R_MD, C.LINE, 1, 0, 16))
	_panel_var(t, "WindowPanel", C.window_box())
	_panel_var(t, "HudPanel", C.hud_box())
	_panel_var(t, "InsetPanel", C.box(C.CREAM_2, C.R_SM, C.LINE, 1, 0, 8))
	_panel_var(t, "CardPanel", C.box(Color("fffaf0"), C.R_MD, C.LINE, 1, 0, 12))
	var hdr := C.box(C.HEADER_BG, C.R_SM, Color.TRANSPARENT, 0, 0, 8)
	hdr.border_color = C.LINE
	hdr.border_width_bottom = 1
	hdr.content_margin_left = 16; hdr.content_margin_right = 8
	_panel_var(t, "HeaderPanel", hdr)
	var rib := C.box(C.WOOD, C.R_SM, C.WOOD_DARK, 1, 0, 4)
	rib.content_margin_left = 16; rib.content_margin_right = 16
	_panel_var(t, "RibbonPanel", rib)
	var pill := C.box(Color(C.CREAM, 0.95), C.R_SM, C.LINE, 1, 0, 4)
	pill.content_margin_left = 8; pill.content_margin_right = 12
	_panel_var(t, "PillPanel", pill)
	var key := C.box(Color("fffaf0"), 3, Color("b99c74"), 1, 0, 2)
	key.border_width_bottom = 2
	key.content_margin_left = 6; key.content_margin_right = 6
	key.content_margin_top = 1; key.content_margin_bottom = 1
	_panel_var(t, "KeyCap", key)
	_panel_var(t, "DarkPanel", C.box(Color(0.16, 0.11, 0.08, 0.70), C.R_SM, Color.TRANSPARENT, 0, 0, 8))

	# ---------------- Tooltip
	var tip := C.box(Color("fffaf0"), C.R_SM, Color("a77d54"), 1, 4, 12)
	tip.shadow_color = Color(0.1, 0.06, 0.02, 0.25)
	t.set_stylebox("panel", "TooltipPanel", tip)
	t.set_color("font_color", "TooltipLabel", C.INK)
	t.set_font("font", "TooltipLabel", C.font("text"))
	t.set_font_size("font_size", "TooltipLabel", C.SMALL)

	# ---------------- LineEdit / TextEdit
	var le := C.box(Color("fffaf0"), C.R_SM, C.LINE, 1, 0, 8)
	le.content_margin_left = 12; le.content_margin_right = 12
	t.set_stylebox("normal", "LineEdit", le)
	var lef: StyleBoxFlat = le.duplicate(); lef.border_color = C.WOOD; lef.set_border_width_all(2)
	t.set_stylebox("focus", "LineEdit", lef)
	var lero: StyleBoxFlat = le.duplicate(); lero.bg_color = C.CREAM_2
	t.set_stylebox("read_only", "LineEdit", lero)
	t.set_color("font_color", "LineEdit", C.INK)
	t.set_color("font_placeholder_color", "LineEdit", Color(C.INK_SOFT, 0.55))
	t.set_color("caret_color", "LineEdit", C.WOOD_DARK)
	t.set_color("selection_color", "LineEdit", Color(C.GOLD, 0.45))
	t.set_constant("caret_width", "LineEdit", 2)
	t.set_font_size("font_size", "LineEdit", C.BODY)

	# ---------------- ProgressBar
	t.set_stylebox("background", "ProgressBar", C.box(Color("e6d6b8"), 2, C.LINE.darkened(0.08), 1, 0, 0))
	var fill := C.box(C.LEAF, 2, Color.TRANSPARENT, 0, 0, 0)
	t.set_stylebox("fill", "ProgressBar", fill)
	t.set_color("font_color", "ProgressBar", C.INK)
	t.set_font_size("font_size", "ProgressBar", C.CAPTION)

	# ---------------- Sliders
	var track := C.box(Color("e2cfae"), 2, Color.TRANSPARENT, 0, 0, 0)
	track.content_margin_top = 3; track.content_margin_bottom = 3
	t.set_stylebox("slider", "HSlider", track)
	var area := C.box(C.LEAF, 2, Color.TRANSPARENT, 0, 0, 0)
	area.content_margin_top = 3; area.content_margin_bottom = 3
	t.set_stylebox("grabber_area", "HSlider", area)
	var area_h: StyleBoxFlat = area.duplicate(); area_h.bg_color = C.LEAF_LIGHT
	t.set_stylebox("grabber_area_highlight", "HSlider", area_h)
	t.set_icon("grabber", "HSlider", _circle_tex(20, Color("fffaf0"), C.LEAF_DARK))
	t.set_icon("grabber_highlight", "HSlider", _circle_tex(20, Color("fffaf0"), C.LEAF))
	t.set_icon("grabber_disabled", "HSlider", _circle_tex(20, C.CREAM_2, C.CREAM_3))
	t.set_constant("center_grabber", "HSlider", 0)

	# ---------------- CheckButton / CheckBox
	t.set_icon("checked", "CheckButton", _toggle_tex(true))
	t.set_icon("unchecked", "CheckButton", _toggle_tex(false))
	t.set_icon("checked_disabled", "CheckButton", _toggle_tex(true))
	t.set_icon("unchecked_disabled", "CheckButton", _toggle_tex(false))
	t.set_icon("checked", "CheckBox", _check_tex(true))
	t.set_icon("unchecked", "CheckBox", _check_tex(false))
	for tt in ["CheckButton", "CheckBox"]:
		for st in ["normal", "pressed", "hover", "hover_pressed", "disabled"]:
			t.set_stylebox(st, tt, C.box(Color(0, 0, 0, 0), C.R_SM, Color.TRANSPARENT, 0, 0, 4))
		t.set_stylebox("focus", tt, _focus_ring(C.R_SM))
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			t.set_color(c, tt, C.INK)

	# ---------------- OptionButton + popup
	var ob := C.lip_box(Color("fffaf0"), C.LINE.darkened(0.1), C.R_SM, 1, 12, 6)
	t.set_stylebox("normal", "OptionButton", ob)
	var obh: StyleBoxFlat = ob.duplicate(); obh.bg_color = Color("fffdf8")
	t.set_stylebox("hover", "OptionButton", obh)
	t.set_stylebox("pressed", "OptionButton", obh)
	t.set_stylebox("focus", "OptionButton", _focus_ring(C.R_SM))
	t.set_icon("arrow", "OptionButton", _arrow_tex())
	t.set_color("font_color", "OptionButton", C.INK)
	t.set_color("font_hover_color", "OptionButton", C.INK)
	t.set_color("font_focus_color", "OptionButton", C.INK)
	t.set_color("font_pressed_color", "OptionButton", C.INK)
	t.set_stylebox("panel", "PopupMenu", C.box(Color("fffaf0"), C.R_SM, Color("a77d54"), 1, 4, 4))
	t.set_stylebox("hover", "PopupMenu", C.box(Color(C.GOLD, 0.30), 2, Color.TRANSPARENT, 0, 0, 4))
	t.set_stylebox("separator", "PopupMenu", _hline(C.LINE, 1))
	t.set_font("font", "PopupMenu", C.font("body"))
	t.set_font_size("font_size", "PopupMenu", C.BODY)
	t.set_color("font_disabled_color", "PopupMenu", Color(C.INK_SOFT, 0.5))
	t.set_color("font_color", "PopupMenu", C.INK)
	t.set_color("font_hover_color", "PopupMenu", C.INK)
	t.set_constant("v_separation", "PopupMenu", 8)
	t.set_constant("h_separation", "PopupMenu", 8)

	# ---------------- Scrollbars
	var sb := C.box(Color(C.WOOD, 0.10), 2, Color.TRANSPARENT, 0, 0, 0)
	sb.content_margin_left = 3; sb.content_margin_right = 3
	t.set_stylebox("scroll", "VScrollBar", sb)
	var gr := C.box(Color(C.WOOD, 0.50), 2, Color.TRANSPARENT, 0, 0, 0)
	gr.content_margin_left = 3; gr.content_margin_right = 3
	t.set_stylebox("grabber", "VScrollBar", gr)
	var grh: StyleBoxFlat = gr.duplicate(); grh.bg_color = C.WOOD
	t.set_stylebox("grabber_highlight", "VScrollBar", grh)
	t.set_stylebox("grabber_pressed", "VScrollBar", grh)
	var sbh: StyleBoxFlat = sb.duplicate(); sbh.content_margin_top = 3; sbh.content_margin_bottom = 3
	sbh.content_margin_left = 0; sbh.content_margin_right = 0
	t.set_stylebox("scroll", "HScrollBar", sbh)
	t.set_stylebox("grabber", "HScrollBar", gr)
	t.set_stylebox("grabber_highlight", "HScrollBar", grh)

	# ---------------- Separators
	t.set_stylebox("separator", "HSeparator", _hline(C.LINE, 1))
	t.set_constant("separation", "HSeparator", 8)
	var vsep := StyleBoxLine.new(); vsep.color = C.LINE; vsep.thickness = 1; vsep.vertical = true
	t.set_stylebox("separator", "VSeparator", vsep)
	t.set_constant("separation", "VSeparator", 8)

	# ---------------- Containers
	t.set_constant("separation", "HBoxContainer", C.SP_2)
	t.set_constant("separation", "VBoxContainer", C.SP_2)
	t.set_constant("h_separation", "GridContainer", C.SP_1)
	t.set_constant("v_separation", "GridContainer", C.SP_1)
	t.set_constant("h_separation", "HFlowContainer", C.SP_2)
	t.set_constant("v_separation", "HFlowContainer", C.SP_2)
	return t

# ------------------------------------------------------------------ helpers
static func _label_var(t: Theme, name: String, font_kind: String, size: int, color: Color) -> void:
	t.set_type_variation(name, "Label")
	t.set_font("font", name, C.font(font_kind))
	t.set_font_size("font_size", name, size)
	t.set_color("font_color", name, color)

static func _panel_var(t: Theme, name: String, sb: StyleBox) -> void:
	t.set_type_variation(name, "PanelContainer")
	t.set_stylebox("panel", name, sb)

static func _button(t: Theme, name: String, face: Color, lip: Color, text: Color, hover: Color, pressed: Color, light_text := false) -> void:
	if name != "Button": t.set_type_variation(name, "Button")
	t.set_stylebox("normal", name, C.lip_box(face, lip))
	t.set_stylebox("hover", name, C.lip_box(hover, lip))
	var p := C.lip_box(pressed, lip, C.R_MD, 1)
	t.set_stylebox("pressed", name, p)
	t.set_stylebox("hover_pressed", name, p)
	var d := C.lip_box(Color("ebe0cb"), Color("d6c5a6"))
	t.set_stylebox("disabled", name, d)
	t.set_stylebox("focus", name, _focus_ring(C.R_MD))
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		t.set_color(c, name, text)
	t.set_color("font_disabled_color", name, Color("a89880"))
	t.set_color("icon_normal_color", name, Color.WHITE)
	t.set_constant("h_separation", name, 8)
	t.set_constant("icon_max_width", name, C.ICON_MD)
	if light_text:
		t.set_color("font_outline_color", name, Color(lip, 0.6))
		t.set_constant("outline_size", name, 0)

static func _focus_ring(radius: int) -> StyleBoxFlat:
	var s := C.box(Color(0, 0, 0, 0), radius, Color(C.SKY_DARK, 0.85), 2, 0, 0)
	s.draw_center = false
	s.set_expand_margin_all(2)
	return s

static func _hline(col: Color, th: int) -> StyleBoxLine:
	var l := StyleBoxLine.new()
	l.color = col
	l.thickness = th
	return l

static func _round(face: Color, lip: Color, lip_h: int = 4) -> StyleBoxFlat:
	var s := C.lip_box(face, lip, 40, lip_h, 10, 2)
	s.content_margin_left = 12; s.content_margin_right = 12
	return s

static func _circle_tex(d: int, fill: Color, ring: Color) -> ImageTexture:
	var img := Image.create(d, d, false, Image.FORMAT_RGBA8)
	var r := d * 0.5
	for y in d:
		for x in d:
			var dist := Vector2(x + 0.5 - r, y + 0.5 - r).length()
			var c := Color(0, 0, 0, 0)
			if dist <= r - 0.5:
				c = ring if dist > r - 4.5 else fill
				var shade := Vector2(x + 0.5 - r, y + 0.5 - r - 3).length()
				if dist <= r - 4.5 and shade > r - 4.5: c = fill.darkened(0.06)
			var a := clampf(r - dist + 0.5, 0.0, 1.0)
			c.a *= a
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)

static func _toggle_tex(on: bool) -> ImageTexture:
	var w := 40
	var h := 22
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var bg := C.LEAF if on else Color("d9c6a3")
	var knob_x := w - h * 0.5 if on else h * 0.5
	for y in h:
		for x in w:
			var p := Vector2(x + 0.5, y + 0.5)
			var cx := clampf(p.x, h * 0.5, w - h * 0.5)
			var d := p.distance_to(Vector2(cx, h * 0.5))
			var c := Color(0, 0, 0, 0)
			if d <= h * 0.5:
				c = bg
				c.a = clampf(h * 0.5 - d + 0.5, 0, 1)
			var kd := p.distance_to(Vector2(knob_x, h * 0.5))
			if kd <= h * 0.5 - 3:
				var k := Color("fffaf0")
				k.a = clampf(h * 0.5 - 3 - kd + 0.5, 0, 1)
				c = c.blend(k)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)

static func _check_tex(on: bool) -> ImageTexture:
	var d := 22
	var img := Image.create(d, d, false, Image.FORMAT_RGBA8)
	for y in d:
		for x in d:
			var inside := x >= 1 and y >= 1 and x < d - 1 and y < d - 1
			var corner := Vector2(clampf(x + 0.5, 4, d - 4), clampf(y + 0.5, 4, d - 4))
			var cd := Vector2(x + 0.5, y + 0.5).distance_to(corner)
			var c := Color(0, 0, 0, 0)
			if inside and cd <= 3.5:
				c = C.LEAF if on else Color("fffaf0")
				var edge := minf(minf(x, y), minf(d - 1 - x, d - 1 - y))
				if not on and (edge <= 2.0 or cd > 2.5): c = Color("b99c74")
			img.set_pixel(x, y, c)
	if on:
		var pts := [Vector2(6, 11), Vector2(9.5, 15), Vector2(16, 7)]
		for i in 2:
			for s in 40:
				var p: Vector2 = pts[i].lerp(pts[i + 1], s / 39.0)
				for oy in range(-1, 1):
					for ox in range(-1, 1):
						var q := Vector2i(int(p.x) + ox, int(p.y) + oy)
						if q.x >= 0 and q.y >= 0 and q.x < d and q.y < d:
							img.set_pixelv(q, Color.WHITE)
	return ImageTexture.create_from_image(img)

static func _arrow_tex() -> ImageTexture:
	var w := 18
	var h := 12
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var half := (h - y) * 0.75
			var a := clampf(half - absf(x + 0.5 - w * 0.5) + 0.5, 0, 1) if y > 1 else 0.0
			img.set_pixel(x, y, Color(C.WOOD, a))
	return ImageTexture.create_from_image(img)
