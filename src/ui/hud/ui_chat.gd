class_name UiChat
extends VBoxContainer
## Bottom-left chat. Enter opens the input (locks the player), Enter sends via Net.send_chat,
## Esc cancels. Lines fade out after a while when not typing.

signal typing_changed(active: bool)

const MapGrid = preload("res://src/ui/ui_map_grid.gd")   # SPEC v16 grid (Systems)
const MAX_LINES := 8
const FADE_AFTER := 12.0

var _log: VBoxContainer
var _bg: PanelContainer
var _input: LineEdit
var typing := false
var _lines: Array = []   # [{label, t}]

func _ready() -> void:
	add_theme_constant_override("separation", 6)
	alignment = BoxContainer.ALIGNMENT_END
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(240, 0)   # P41: the HUD layout gives the chat its column's width
	_bg = PanelContainer.new()
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg.add_theme_stylebox_override("panel", UiStyle.box(Color(0.2, 0.13, 0.08, 0.0), 14, Color.TRANSPARENT, 0, 0, 10))
	add_child(_bg)
	_log = UiStyle.vbox(2)
	_log.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg.add_child(_log)
	_input = LineEdit.new()
	_input.placeholder_text = "Say something nice…  (Enter to send, Esc to cancel)"
	_input.max_length = 200
	_input.visible = false
	_input.add_theme_font_size_override("font_size", 18)
	_input.text_submitted.connect(_send)
	_input.gui_input.connect(_on_input_key)
	add_child(_input)
	Events.chat_message.connect(add_line)

func add_line(from_name: String, text: String) -> void:
	var l := RichTextLabel.new()
	l.bbcode_enabled = true
	l.fit_content = true
	l.scroll_active = false
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.size_flags_horizontal = Control.SIZE_FILL   # P41: width comes from the HUD's left column (no fixed 350 px)
	l.add_theme_font_override("normal_font", UiStyle.font("text"))
	l.add_theme_font_override("bold_font", UiStyle.font("bold"))
	l.add_theme_font_size_override("normal_font_size", 17)
	l.add_theme_font_size_override("bold_font_size", 17)
	l.add_theme_color_override("default_color", Color.WHITE)
	l.add_theme_color_override("font_outline_color", Color(0.25, 0.15, 0.08, 0.95))
	l.add_theme_constant_override("outline_size", 3)   # P41 / AD r76: thin outline on a soft backing strip
	# AD r76: soft translucent cream backing strip, ink text, thin 3 px light outline (no sticker look)
	var strip := UiStyle.box(Color(UiStyle.CREAM, 0.78), UiStyle.R_SM, Color(UiStyle.HUD_BORDER, 0.35), 1, 0, 2)
	strip.content_margin_left = UiStyle.SP_2
	strip.content_margin_right = UiStyle.SP_2
	l.add_theme_stylebox_override("normal", strip)
	l.add_theme_color_override("default_color", UiStyle.INK)
	l.add_theme_color_override("font_outline_color", Color(UiStyle.CREAM, 0.6))
	var col := _name_color(from_name).darkened(0.45).to_html(false)   # readable on the cream strip (AD r76)
	l.text = "[b][color=#%s]%s[/color][/b]  %s" % [col, _esc(from_name), _esc(text)]
	_log.add_child(l)
	_lines.append({"label": l, "t": 0.0})
	while _lines.size() > MAX_LINES:
		var old: Dictionary = _lines.pop_front()
		old.label.queue_free()

static func _esc(s: String) -> String:
	return s.replace("[", "[lb]")

static func _name_color(n: String) -> Color:
	var cols := [Color("ffd36e"), Color("9be08a"), Color("8fd3ff"), Color("ffa8c5"), Color("c7b2ff"), Color("ffb37a")]
	return cols[absi(n.hash()) % cols.size()]

func open_input() -> void:
	typing = true
	_input.visible = true
	_input.text = ""
	_input.grab_focus()
	_set_bg(true)
	typing_changed.emit(true)

func close_input() -> void:
	if not typing: return
	typing = false
	_input.release_focus()
	_input.visible = false
	_set_bg(false)
	typing_changed.emit(false)

func _set_bg(on: bool) -> void:
	var sb := _bg.get_theme_stylebox("panel") as StyleBoxFlat
	sb.bg_color.a = 0.38 if on else 0.0

func _send(t: String) -> void:
	var text := t.strip_edges()
	var cmd := text.to_lower()
	if cmd in ["/where", "/grid", "/loc"]:
		# SPEC v16: your map grid cell, only to you
		var w := MapGrid.where(get_tree())
		add_line("Map", "You are in grid %s  (%s)" % [w.cell, w.place])
	elif cmd == "/here":
		# share your cell with everyone ("I'm in grid DJ")
		var w2 := MapGrid.where(get_tree())
		if Net.has_method("send_chat"): Net.send_chat("I'm in grid %s%s" % [w2.cell, "" if bool(w2.home) else "  (%s)" % w2.place])
	elif text != "":
		if Net.has_method("send_chat"): Net.send_chat(text)
	close_input()

func _on_input_key(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
		close_input()
		accept_event()

func _process(delta: float) -> void:
	for e in _lines:
		e.t += delta
		var a := 1.0 if typing else clampf(1.0 - (float(e.t) - FADE_AFTER) / 1.5, 0.0, 1.0)
		e.label.modulate.a = a
