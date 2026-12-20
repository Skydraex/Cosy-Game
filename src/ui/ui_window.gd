class_name UiWindow
extends VBoxContainer
## Cozy framed window: cream card with a wooden title ribbon overlapping its top edge and an
## optional round close button. Put your content into `body`.

signal close_requested

var title := "":
	set(v):
		title = v
		if _title_label: _title_label.text = v
var body: VBoxContainer
var card: PanelContainer
var header_right: HBoxContainer   # small widgets aligned right on the header row (e.g. coins)
var _title_label: Label
var _close: Button
var _close_holder: Node2D
var _show_close := true

func _init(p_title: String = "", show_close := true, min_size := Vector2(0, 0)) -> void:
	title = p_title
	_show_close = show_close
	custom_minimum_size = min_size
	add_theme_constant_override("separation", -30)
	mouse_filter = Control.MOUSE_FILTER_STOP
	# ribbon row
	var top := HBoxContainer.new()
	top.z_index = 2
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 0)
	add_child(top)
	var lpad := UiStyle.spacer(0, 64)
	top.add_child(lpad)
	top.add_child(UiStyle.expander())
	var ribbon := PanelContainer.new()
	ribbon.theme_type_variation = "RibbonPanel"
	ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_label = UiStyle.label(title, 28, UiStyle.CREAM, "head")
	UiStyle.outlined(_title_label, UiStyle.WOOD_DARK, 4)
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.custom_minimum_size.x = 160
	ribbon.add_child(_title_label)
	top.add_child(ribbon)
	top.add_child(UiStyle.expander())
	var rbox := Control.new()
	rbox.custom_minimum_size = Vector2(64, 0)
	rbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(rbox)
	# card
	card = PanelContainer.new()
	card.theme_type_variation = "WindowPanel"
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(card)
	var inner := UiStyle.vbox(12)
	card.add_child(inner)
	var head := HBoxContainer.new()
	head.custom_minimum_size.y = 26
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(head)
	head.add_child(UiStyle.expander())
	header_right = UiStyle.hbox(10)
	head.add_child(header_right)
	body = UiStyle.vbox(12)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inner.add_child(body)
	# Close button. It overlaps the card's top edge, and Controls are hit-tested in tree order (z_index only changes
	# drawing), so it must come AFTER the card in the tree or the card swallows its clicks (playtest P11). A Node2D
	# holder keeps it out of this VBox's layout while still following the window's position and pop-in scale.
	if _show_close:
		_close_holder = Node2D.new()
		_close_holder.name = "CloseHolder"
		_close_holder.z_index = 3
		add_child(_close_holder)
		_close = UiStyle.button("×", "CloseButton")
		_close.name = "CloseButton"
		_close.custom_minimum_size = Vector2(46, 46)
		_close.size = Vector2(46, 46)
		_close.tooltip_text = "Close (Esc)"
		_close.focus_mode = Control.FOCUS_NONE
		_close.set_meta("no_juice", true)
		_close.pressed.connect(func():
			UiStyle.sfx("ui_click")
			close_requested.emit())
		_close_holder.add_child(_close)
		resized.connect(_place_close)
		_place_close()

func _place_close() -> void:
	if _close_holder: _close_holder.position = Vector2(size.x - 68.0, 14.0)

func close_button() -> Button:
	return _close
