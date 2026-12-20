class_name UiPrompt
extends PanelContainer
## Interaction prompt bubble: "[E] Chop Oak Tree" -> key-cap + text, pops in above the hotbar.

var _keys: HBoxContainer
var _text: Label
var _current := ""
var _tw: Tween

func _ready() -> void:
	add_theme_stylebox_override("panel", _style())
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := UiStyle.hbox(10)
	add_child(h)
	_keys = UiStyle.hbox(4)
	h.add_child(_keys)
	_text = UiStyle.label("", 21, UiStyle.INK, "head")
	h.add_child(_text)
	visible = false
	Events.interact_prompt.connect(show_prompt)

func _style() -> StyleBoxFlat:
	var s := UiStyle.box(Color(UiStyle.CREAM, 0.96), 40, Color("ecd9b6"), 0, 8, 8)
	s.border_width_bottom = 4
	s.content_margin_left = 10
	s.content_margin_right = 22
	return s

func show_prompt(text: String) -> void:
	if text == _current: return
	_current = text
	if text == "":
		if _tw and _tw.is_valid(): _tw.kill()
		_tw = create_tween()
		_tw.tween_property(self, "modulate:a", 0.0, 0.12)
		_tw.tween_callback(hide)
		return
	UiStyle.clear(_keys)
	var body := text
	# leading "[E]" or "[E/Click]" -> key caps
	if body.begins_with("["):
		var close := body.find("]")
		if close > 0:
			for k in body.substr(1, close - 1).split("/"):
				_keys.add_child(UiStyle.key_cap(k.strip_edges(), 18))
			body = body.substr(close + 1).strip_edges()
	if _keys.get_child_count() == 0:
		_keys.add_child(UiStyle.key_cap("E", 18))
	_text.text = body
	visible = true
	reset_size()
	if _tw and _tw.is_valid(): _tw.kill()
	modulate.a = 0.0
	scale = Vector2(0.9, 0.9)
	pivot_offset = get_combined_minimum_size() * 0.5
	_tw = create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tw.tween_property(self, "modulate:a", 1.0, 0.12)
	_tw.tween_property(self, "scale", Vector2.ONE, 0.2)
