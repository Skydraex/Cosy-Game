class_name UiDialog
extends Control
## Modal message / confirm dialog over a soft dim. Emits chosen(index) and frees itself.
##   var d := UiDialog.open(self, "Delete Bramble?", "This can't be undone.", [["Cancel", ""], ["Delete", "DangerButton"]])
##   var i: int = await d.chosen

signal chosen(index: int)

var _buttons: Array[Button] = []
var cancel_index := 0

static func open(parent: Node, p_title: String, text: String, buttons: Array = [["OK", "PrimaryButton"]]) -> UiDialog:
	var d := UiDialog.new()
	d._build(p_title, text, buttons)
	parent.add_child(d)
	return d

func _build(p_title: String, text: String, buttons: Array) -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 50
	var dim := ColorRect.new()
	dim.color = UiStyle.DIM
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var w := UiWindow.new(p_title, false, Vector2(520, 0))
	center.add_child(w)
	var l := UiStyle.label(text, 20, UiStyle.INK_SOFT, "text")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size = Vector2(460, 0)
	w.body.add_child(l)
	w.body.add_child(UiStyle.spacer(6))
	var row := UiStyle.hbox(14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	w.body.add_child(row)
	for i in buttons.size():
		var b := UiStyle.button(String(buttons[i][0]), String(buttons[i][1]), 150)
		b.pressed.connect(_choose.bind(i))
		row.add_child(b)
		UiStyle.juice(b)
		_buttons.append(b)
	UiStyle.pop_in.call_deferred(w)
	if _buttons.size() > 0:
		_buttons[_buttons.size() - 1].grab_focus.call_deferred()

func _choose(i: int) -> void:
	chosen.emit(i)
	queue_free()

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_choose(cancel_index)
