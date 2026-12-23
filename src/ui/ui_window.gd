class_name UiWindow
extends VBoxContainer
## Framed window: cream card with a crisp 2 px wood frame, a header strip (title left, optional widgets and the
## close button right) and the content in `body`. Nothing overlaps: the header is a normal row of the card (P41).
## API kept for every team: `title`, `body`, `card`, `header_right`, `close_button()`, signal close_requested.

signal close_requested

var title := "":
	set(v):
		title = v
		if _title_label: _title_label.text = v
var body: VBoxContainer
var card: PanelContainer
var header: PanelContainer
var header_right: HBoxContainer   # small widgets aligned right on the header row (e.g. coins)
var _title_label: Label
var _close: Button
var _show_close := true

func _init(p_title: String = "", show_close := true, min_size := Vector2(0, 0)) -> void:
	title = p_title
	_show_close = show_close
	custom_minimum_size = min_size
	add_theme_constant_override("separation", 0)
	mouse_filter = Control.MOUSE_FILTER_STOP
	card = PanelContainer.new()
	card.name = "Card"
	card.theme_type_variation = "WindowPanel"
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(card)
	var inner := UiStyle.vbox(UiStyle.SP_4)
	card.add_child(inner)
	# header strip
	header = PanelContainer.new()
	header.name = "Header"
	header.theme_type_variation = "HeaderPanel"
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(header)
	var head := UiStyle.hbox(UiStyle.SP_3)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(head)
	_title_label = UiStyle.label(title, UiStyle.TITLE, UiStyle.INK, "head")
	_title_label.name = "Title"
	_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	head.add_child(_title_label)
	header_right = UiStyle.hbox(UiStyle.SP_2)
	header_right.alignment = BoxContainer.ALIGNMENT_END
	header_right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(header_right)
	if _show_close:
		_close = UiStyle.button("×", "CloseButton")
		_close.name = "CloseButton"
		_close.custom_minimum_size = Vector2(32, 32)
		_close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_close.tooltip_text = "Close (Esc)"
		_close.focus_mode = Control.FOCUS_NONE
		_close.set_meta("no_juice", true)
		_close.pressed.connect(func():
			UiStyle.sfx("ui_click")
			close_requested.emit())
		head.add_child(_close)
	body = UiStyle.vbox(UiStyle.SP_3)
	body.name = "Body"
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inner.add_child(body)

func close_button() -> Button:
	return _close

## Hides the header strip (windows that draw their own top, e.g. the character screen's name plate).
func set_header_visible(v: bool) -> void:
	header.visible = v
