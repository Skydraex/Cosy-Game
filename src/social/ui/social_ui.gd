class_name SocialUi
extends RefCounted
## Small shared widgets for the Social panels (built on UiStyle so they match every other window).

static func mgr(n: Node) -> Node:
	return n.get_tree().get_first_node_in_group("social") if n.is_inside_tree() else null

static func time_left(minutes: int) -> String:
	if minutes <= 0: return "ending"
	var d := minutes / 1440
	var h := (minutes % 1440) / 60
	if d > 0: return "%dd %dh left" % [d, h]
	if h > 0: return "%dh %dm left" % [h, minutes % 60]
	return "%dm left" % minutes

## Gold pill showing Hearth Tokens (drawn coin with a heart until Art's icon exists).
static func token_pill(amount: int) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiStyle.box(Color("ffe9d6"), 30, UiStyle.BERRY, 2, 0, 6))
	var h := UiStyle.hbox(6)
	h.add_child(token_icon(26))
	var l := UiStyle.label(UiStyle.format_num(amount), 20, UiStyle.BERRY_DARK, "bold")
	l.name = "Amount"
	h.add_child(l)
	var t := UiStyle.label("Hearth Tokens", 15, UiStyle.INK_SOFT, "body")
	h.add_child(t)
	p.add_child(h)
	return p

static func token_icon(size := 24) -> Control:
	var path := "res://assets/icons/hearth_token.png"
	if ResourceLoader.exists(path):
		var tr := TextureRect.new()
		tr.texture = load(path)
		tr.custom_minimum_size = Vector2(size, size)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		return tr
	var c := SocialTokenGlyph.new()
	c.custom_minimum_size = Vector2(size, size)
	return c

static func slot(id: String, qty: int, size := 64.0) -> UiSlot:
	var s := UiSlot.new("social", -1, size)
	s.draggable = false
	s.accepts_drop = false
	s.set_item(id, qty)
	return s

static func spin(min_v: int, max_v: int, value: int, w := 110) -> SpinBox:
	var sb := SpinBox.new()
	sb.min_value = min_v
	sb.max_value = max(min_v, max_v)
	sb.value = clampi(value, min_v, max(min_v, max_v))
	sb.step = 1
	sb.rounded = true
	sb.custom_minimum_size.x = w
	sb.select_all_on_focus = true
	return sb

static func scroll(content: Control) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(content)
	return sc

static func empty_note(text: String) -> Control:
	var c := CenterContainer.new()
	c.custom_minimum_size = Vector2(0, 160)
	var l := UiStyle.label(text, 19, UiStyle.INK_SOFT, "text")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 520
	c.add_child(l)
	return c

static func wrap_label(text: String, size := 16, color := UiStyle.INK_SOFT, kind := "text") -> Label:
	var l := UiStyle.label(text, size, color, kind)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l
