class_name UiThemeBuilder
extends RefCounted
## Builds the global Hearthvale Theme from UiStyle's palette.
## Regenerate the saved .tres after changing anything here:
##   tools/godot.sh --headless -s res://src/ui/theme/save_theme.gd

const C = preload("res://src/ui/ui_style.gd")

static func build() -> Theme:
	var t := Theme.new()
	t.default_font = C.font("body")
	t.default_font_size = 20

	# ---------------- Label
	t.set_color("font_color", "Label", C.INK)
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0))
	t.set_constant("line_spacing", "Label", 2)
	_label_var(t, "TitleLabel", "head", 40, C.INK)
	_label_var(t, "HeaderLabel", "head", 26, C.INK)
	_label_var(t, "SubLabel", "body", 18, C.INK_SOFT)
	_label_var(t, "TextLabel", "text", 17, C.INK_SOFT)
	_label_var(t, "SmallLabel", "text", 15, C.INK_SOFT)
	t.set_type_variation("HudLabel", "Label")
	t.set_font("font", "HudLabel", C.font("bold"))
	t.set_color("font_color", "HudLabel", Color.WHITE)
	t.set_color("font_outline_color", "HudLabel", C.WOOD_DARK)
	t.set_constant("outline_size", "HudLabel", 7)
	t.set_font_size("font_size", "HudLabel", 18)

	# ---------------- RichTextLabel
	t.set_font("normal_font", "RichTextLabel", C.font("text"))
	t.set_font("bold_font", "RichTextLabel", C.font("bold"))
	t.set_font_size("normal_font_size", "RichTextLabel", 17)
	t.set_font_size("bold_font_size", "RichTextLabel", 18)
	t.set_color("default_color", "RichTextLabel", C.INK_SOFT)
	t.set_stylebox("normal", "RichTextLabel", StyleBoxEmpty.new())
	t.set_stylebox("focus", "RichTextLabel", StyleBoxEmpty.new())

	# ---------------- Buttons
	_button(t, "Button", C.CREAM, Color("e3cfa9"), C.INK, Color("fffdf6"), Color("efdfc0"))
	_button(t, "PrimaryButton", C.LEAF, C.LEAF_DARK, Color.WHITE, Color("82c05e"), Color("659e44"), true)
	_button(t, "AccentButton", C.GOLD, C.GOLD_DARK, C.WOOD_DARK, Color("f7c95f"), Color("e4a937"), false)
	_button(t, "DangerButton", C.BERRY, C.BERRY_DARK, Color.WHITE, Color("ea8670"), Color("cd624c"), true)
	_button(t, "SkyButton", C.SKY, C.SKY_DARK, Color.WHITE, Color("85c4e4"), Color("5aa3cc"), true)
	_button(t, "WoodButton", C.WOOD, C.WOOD_DARK, C.CREAM, C.WOOD_LIGHT, Color("8a5d39"), true)
	for v in ["PrimaryButton", "DangerButton", "SkyButton", "WoodButton"]:
		t.set_font("font", v, C.font("head"))
	t.set_font("font", "AccentButton", C.font("head"))
	t.set_font_size("font_size", "PrimaryButton", 22)
	t.set_font_size("font_size", "AccentButton", 22)
	# Big menu buttons
	t.set_type_variation("BigButton", "PrimaryButton")
	t.set_font_size("font_size", "BigButton", 28)
	var bb := C.lip_box(C.LEAF, C.LEAF_DARK, 22, 7, 34, 14)
	t.set_stylebox("normal", "BigButton", bb)
	var bbh := C.lip_box(Color("82c05e"), C.LEAF_DARK, 22, 7, 34, 14)
	t.set_stylebox("hover", "BigButton", bbh)
	t.set_stylebox("focus", "BigButton", _focus_ring(24))
	var bbp := C.lip_box(Color("659e44"), C.LEAF_DARK, 22, 2, 34, 14)
	bbp.content_margin_top += 4
	t.set_stylebox("pressed", "BigButton", bbp)
	t.set_type_variation("BigCreamButton", "Button")
	t.set_font("font", "BigCreamButton", C.font("head"))
	t.set_font_size("font_size", "BigCreamButton", 26)
	t.set_stylebox("normal", "BigCreamButton", C.lip_box(C.CREAM, Color("e3cfa9"), 22, 7, 34, 14))
	t.set_stylebox("hover", "BigCreamButton", C.lip_box(Color("fffdf6"), Color("e3cfa9"), 22, 7, 34, 14))
	var bcp := C.lip_box(Color("efdfc0"), Color("e3cfa9"), 22, 2, 34, 14)
	bcp.content_margin_top += 4
	t.set_stylebox("pressed", "BigCreamButton", bcp)
	t.set_stylebox("focus", "BigCreamButton", _focus_ring(24))
	# Flat/ghost button (links, close X)
	t.set_type_variation("GhostButton", "Button")
	for st in ["normal", "pressed", "disabled"]:
		t.set_stylebox(st, "GhostButton", C.box(Color(0, 0, 0, 0), 12, Color.TRANSPARENT, 0, 0, 8))
	t.set_stylebox("hover", "GhostButton", C.box(Color(C.WOOD, 0.1), 12, Color.TRANSPARENT, 0, 0, 8))
	t.set_color("font_color", "GhostButton", C.INK_SOFT)
	t.set_color("font_hover_color", "GhostButton", C.INK)
	# Round close button
	t.set_type_variation("CloseButton", "Button")
	t.set_font("font", "CloseButton", C.font("bold"))
	t.set_font_size("font_size", "CloseButton", 22)
	t.set_stylebox("normal", "CloseButton", _round(C.BERRY, C.BERRY_DARK))
	t.set_stylebox("hover", "CloseButton", _round(Color("ea8670"), C.BERRY_DARK))
	t.set_stylebox("pressed", "CloseButton", _round(C.BERRY_DARK, C.BERRY_DARK, 1))
	t.set_stylebox("focus", "CloseButton", _focus_ring(22))
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		t.set_color(c, "CloseButton", Color.WHITE)
	# Tabs (toggle buttons in a row)
	t.set_type_variation("TabButton", "Button")
	t.set_font("font", "TabButton", C.font("head"))
	t.set_font_size("font_size", "TabButton", 19)
	var tab := C.box(Color("efe0c3"), 14, Color.TRANSPARENT, 0, 0, 10)
	tab.content_margin_left = 16; tab.content_margin_right = 16
	t.set_stylebox("normal", "TabButton", tab)
	var tabh: StyleBoxFlat = tab.duplicate(); tabh.bg_color = Color("f6ead3")
	t.set_stylebox("hover", "TabButton", tabh)
	var tabp := C.lip_box(C.WOOD, C.WOOD_DARK, 14, 4, 16, 10)
	t.set_stylebox("pressed", "TabButton", tabp)
	t.set_stylebox("hover_pressed", "TabButton", tabp)
	t.set_stylebox("focus", "TabButton", _focus_ring(16))
	t.set_color("font_color", "TabButton", C.INK_SOFT)
	t.set_color("font_hover_color", "TabButton", C.INK)
	t.set_color("font_pressed_color", "TabButton", C.CREAM)
	t.set_color("font_hover_pressed_color", "TabButton", C.CREAM)
	t.set_color("font_focus_color", "TabButton", C.INK)
	# Swatch / slot buttons: style is drawn by the owner, keep the frame minimal
	t.set_type_variation("SlotButton", "Button")
	t.set_stylebox("normal", "SlotButton", C.box(C.CREAM_2, 14, Color("e6d3b1"), 3, 0, 4))
	t.set_stylebox("hover", "SlotButton", C.box(Color("fbf1df"), 14, C.WOOD_LIGHT, 3, 0, 4))
	t.set_stylebox("pressed", "SlotButton", C.box(Color("fff3d6"), 14, C.GOLD, 4, 0, 4))
	t.set_stylebox("hover_pressed", "SlotButton", C.box(Color("fff3d6"), 14, C.GOLD, 4, 0, 4))
	t.set_stylebox("focus", "SlotButton", _focus_ring(14))
	t.set_stylebox("disabled", "SlotButton", C.box(Color(C.CREAM_2, 0.6), 14, Color("e6d3b1"), 3, 0, 4))
	# List rows (selectable cards)
	t.set_type_variation("RowButton", "Button")
	t.set_font_size("font_size", "RowButton", 20)
	var row := C.box(C.CREAM_2, 16, Color("ead8b8"), 2, 0, 12)
	row.content_margin_left = 16
	t.set_stylebox("normal", "RowButton", row)
	var rowh: StyleBoxFlat = row.duplicate(); rowh.bg_color = Color("fbf1df"); rowh.border_color = C.WOOD_LIGHT
	t.set_stylebox("hover", "RowButton", rowh)
	var rowp: StyleBoxFlat = row.duplicate(); rowp.bg_color = Color("fff1cf"); rowp.border_color = C.GOLD; rowp.set_border_width_all(3)
	t.set_stylebox("pressed", "RowButton", rowp)
	t.set_stylebox("hover_pressed", "RowButton", rowp)
	t.set_stylebox("focus", "RowButton", _focus_ring(16))
	t.set_constant("h_separation", "RowButton", 12)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		t.set_color(c, "RowButton", C.INK)

	# ---------------- Panels
	t.set_stylebox("panel", "PanelContainer", C.box(C.CREAM, 20, Color.TRANSPARENT, 0, 10, 16))
	t.set_stylebox("panel", "Panel", C.box(C.CREAM, 20, Color.TRANSPARENT, 0, 10, 16))
	_panel_var(t, "WindowPanel", C.window_box())
	_panel_var(t, "HudPanel", C.hud_box())
	_panel_var(t, "InsetPanel", C.box(C.CREAM_2, 16, Color("ecdcbd"), 2, 0, 12))
	_panel_var(t, "CardPanel", C.box(Color("fffbf2"), 18, Color("efdfc2"), 2, 4, 14))
	var rib := C.lip_box(C.WOOD, C.WOOD_DARK, 16, 6, 28, 8)
	_panel_var(t, "RibbonPanel", rib)
	var pill := C.box(Color(C.CREAM, 0.95), 40, Color("ecd9b6"), 0, 6, 8)
	pill.border_width_bottom = 3
	pill.content_margin_left = 16; pill.content_margin_right = 18
	_panel_var(t, "PillPanel", pill)
	var key := C.box(Color.WHITE, 9, Color("d8c39f"), 2, 0, 3)
	key.border_width_bottom = 5
	key.content_margin_left = 9; key.content_margin_right = 9
	_panel_var(t, "KeyCap", key)
	_panel_var(t, "DarkPanel", C.box(Color(0.19, 0.13, 0.09, 0.62), 16, Color.TRANSPARENT, 0, 0, 10))

	# ---------------- Tooltip
	var tip := C.box(Color("fffaf0"), 14, C.WOOD_LIGHT, 2, 6, 12)
	t.set_stylebox("panel", "TooltipPanel", tip)
	t.set_color("font_color", "TooltipLabel", C.INK)
	t.set_font("font", "TooltipLabel", C.font("text"))
	t.set_font_size("font_size", "TooltipLabel", 17)

	# ---------------- LineEdit / TextEdit
	var le := C.box(Color("fffdf7"), 14, Color("e2cda6"), 3, 0, 10)
	le.content_margin_left = 16; le.content_margin_right = 16
	t.set_stylebox("normal", "LineEdit", le)
	var lef: StyleBoxFlat = le.duplicate(); lef.border_color = C.LEAF; lef.set_border_width_all(3)
	t.set_stylebox("focus", "LineEdit", lef)
	var lero: StyleBoxFlat = le.duplicate(); lero.bg_color = C.CREAM_2
	t.set_stylebox("read_only", "LineEdit", lero)
	t.set_color("font_color", "LineEdit", C.INK)
	t.set_color("font_placeholder_color", "LineEdit", Color(C.INK_SOFT, 0.55))
	t.set_color("caret_color", "LineEdit", C.WOOD_DARK)
	t.set_color("selection_color", "LineEdit", Color(C.GOLD, 0.45))
	t.set_constant("caret_width", "LineEdit", 2)
	t.set_font_size("font_size", "LineEdit", 21)

	# ---------------- ProgressBar
	t.set_stylebox("background", "ProgressBar", C.box(Color("e9d8b8"), 10, Color.TRANSPARENT, 0, 0, 0))
	var fill := C.box(C.LEAF, 10, Color.TRANSPARENT, 0, 0, 0)
	fill.border_color = Color(1, 1, 1, 0.25); fill.border_width_top = 3
	t.set_stylebox("fill", "ProgressBar", fill)
	t.set_color("font_color", "ProgressBar", C.INK)
	t.set_font_size("font_size", "ProgressBar", 14)

	# ---------------- Sliders
	var track := C.box(Color("e3cfa9"), 8, Color.TRANSPARENT, 0, 0, 0)
	track.content_margin_top = 5; track.content_margin_bottom = 5
	t.set_stylebox("slider", "HSlider", track)
	var area := C.box(C.LEAF, 8, Color.TRANSPARENT, 0, 0, 0)
	area.content_margin_top = 5; area.content_margin_bottom = 5
	t.set_stylebox("grabber_area", "HSlider", area)
	var area_h: StyleBoxFlat = area.duplicate(); area_h.bg_color = C.LEAF_LIGHT
	t.set_stylebox("grabber_area_highlight", "HSlider", area_h)
	t.set_icon("grabber", "HSlider", _circle_tex(30, Color.WHITE, C.LEAF_DARK))
	t.set_icon("grabber_highlight", "HSlider", _circle_tex(30, Color("fffbea"), C.LEAF))
	t.set_icon("grabber_disabled", "HSlider", _circle_tex(30, C.CREAM_2, C.CREAM_3))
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
			t.set_stylebox(st, tt, C.box(Color(0, 0, 0, 0), 12, Color.TRANSPARENT, 0, 0, 6))
		t.set_stylebox("focus", tt, _focus_ring(12))
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			t.set_color(c, tt, C.INK)

	# ---------------- OptionButton + popup
	var ob := C.lip_box(Color("fffdf7"), Color("e3cfa9"), 14, 4, 16, 8)
	t.set_stylebox("normal", "OptionButton", ob)
	var obh: StyleBoxFlat = ob.duplicate(); obh.bg_color = Color.WHITE
	t.set_stylebox("hover", "OptionButton", obh)
	t.set_stylebox("pressed", "OptionButton", obh)
	t.set_stylebox("focus", "OptionButton", _focus_ring(14))
	t.set_icon("arrow", "OptionButton", _arrow_tex())
	t.set_color("font_color", "OptionButton", C.INK)
	t.set_color("font_hover_color", "OptionButton", C.INK)
	t.set_color("font_focus_color", "OptionButton", C.INK)
	t.set_color("font_pressed_color", "OptionButton", C.INK)
	t.set_stylebox("panel", "PopupMenu", C.box(Color("fffaf0"), 14, C.CREAM_3, 2, 8, 8))
	t.set_stylebox("hover", "PopupMenu", C.box(Color(C.GOLD, 0.35), 10, Color.TRANSPARENT, 0, 0, 6))
	t.set_color("font_color", "PopupMenu", C.INK)
	t.set_color("font_hover_color", "PopupMenu", C.INK)
	t.set_constant("v_separation", "PopupMenu", 10)

	# ---------------- Scrollbars
	var sb := C.box(Color(C.WOOD, 0.12), 6, Color.TRANSPARENT, 0, 0, 0)
	sb.content_margin_left = 5; sb.content_margin_right = 5
	t.set_stylebox("scroll", "VScrollBar", sb)
	var gr := C.box(Color(C.WOOD, 0.55), 6, Color.TRANSPARENT, 0, 0, 0)
	gr.content_margin_left = 5; gr.content_margin_right = 5
	t.set_stylebox("grabber", "VScrollBar", gr)
	var grh: StyleBoxFlat = gr.duplicate(); grh.bg_color = C.WOOD
	t.set_stylebox("grabber_highlight", "VScrollBar", grh)
	t.set_stylebox("grabber_pressed", "VScrollBar", grh)
	var sbh: StyleBoxFlat = sb.duplicate(); sbh.content_margin_top = 5; sbh.content_margin_bottom = 5
	sbh.content_margin_left = 0; sbh.content_margin_right = 0
	t.set_stylebox("scroll", "HScrollBar", sbh)
	t.set_stylebox("grabber", "HScrollBar", gr)
	t.set_stylebox("grabber_highlight", "HScrollBar", grh)

	# ---------------- Separators
	var sep := StyleBoxLine.new(); sep.color = Color("ead8b8"); sep.thickness = 3
	t.set_stylebox("separator", "HSeparator", sep)
	t.set_constant("separation", "HSeparator", 14)

	# ---------------- Containers
	t.set_constant("separation", "HBoxContainer", 10)
	t.set_constant("separation", "VBoxContainer", 10)
	t.set_constant("h_separation", "GridContainer", 10)
	t.set_constant("v_separation", "GridContainer", 10)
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
	var p := C.lip_box(pressed, lip, 14, 2)
	p.content_margin_top += 3
	t.set_stylebox("pressed", name, p)
	t.set_stylebox("hover_pressed", name, p)
	var d := C.lip_box(Color("e8dcc6"), Color("d4c3a4"))
	t.set_stylebox("disabled", name, d)
	t.set_stylebox("focus", name, _focus_ring(16))
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		t.set_color(c, name, text)
	t.set_color("font_disabled_color", name, Color("b5a68e"))
	t.set_color("icon_normal_color", name, Color.WHITE)
	t.set_constant("h_separation", name, 10)
	t.set_constant("icon_max_width", name, 40)
	if light_text:
		t.set_color("font_outline_color", name, Color(lip, 0.6))
		t.set_constant("outline_size", name, 0)

static func _focus_ring(radius: int) -> StyleBoxFlat:
	var s := C.box(Color(0, 0, 0, 0), radius, Color(C.SKY_DARK, 0.75), 3, 0, 0)
	s.draw_center = false
	s.set_expand_margin_all(4)
	return s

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
	var w := 56
	var h := 32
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
			if kd <= h * 0.5 - 4:
				var k := Color.WHITE
				k.a = clampf(h * 0.5 - 4 - kd + 0.5, 0, 1)
				c = c.blend(k)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)

static func _check_tex(on: bool) -> ImageTexture:
	var d := 30
	var img := Image.create(d, d, false, Image.FORMAT_RGBA8)
	for y in d:
		for x in d:
			var inside := x >= 1 and y >= 1 and x < d - 1 and y < d - 1
			var corner := Vector2(clampf(x + 0.5, 8, d - 8), clampf(y + 0.5, 8, d - 8))
			var cd := Vector2(x + 0.5, y + 0.5).distance_to(corner)
			var c := Color(0, 0, 0, 0)
			if inside and cd <= 7.5:
				c = C.LEAF if on else Color("fffdf7")
				if not on and cd > 4.5: c = Color("d9c6a3")
			img.set_pixel(x, y, c)
	if on:
		var pts := [Vector2(8, 15), Vector2(13, 20), Vector2(22, 10)]
		for i in 2:
			for s in 40:
				var p: Vector2 = pts[i].lerp(pts[i + 1], s / 39.0)
				for oy in range(-2, 2):
					for ox in range(-2, 2):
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
