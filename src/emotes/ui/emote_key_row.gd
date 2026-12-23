extends HBoxContainer
## "Emote wheel (hold)  [T]  Change" — the rebind row for the emote-wheel key (SPEC v30). Used by the wheel editor and
## offered to the UI Lead for Settings > Controls:  `row.add_child(load("res://src/emotes/ui/emote_key_row.gd").new())`.
## Click Change, press any free key (Esc cancels). Saved to user://settings.cfg [controls] emote_wheel_key.

const EmoteDB := preload("res://src/emotes/emote_db.gd")

var _cap_box: HBoxContainer
var _btn: Button
var _msg: Label
var _capturing := false
var show_label := true

func _ready() -> void:
	add_theme_constant_override("separation", UiStyle.SP_2)
	EmoteDB.ensure_action()
	if show_label:
		add_child(UiStyle.label("Emote wheel (hold)", UiStyle.BODY, UiStyle.INK, "body"))
	_cap_box = UiStyle.hbox(0)
	add_child(_cap_box)
	_btn = UiStyle.button("Change", "GhostButton")
	_btn.pressed.connect(_start)
	add_child(_btn)
	_msg = UiStyle.label("", UiStyle.CAPTION, UiStyle.INK_SOFT, "text")
	add_child(_msg)
	_refresh()

func _refresh() -> void:
	UiStyle.clear(_cap_box)
	_cap_box.add_child(UiStyle.key_cap("…" if _capturing else EmoteDB.key_label(), 15))
	_btn.text = "Cancel" if _capturing else "Change"

func _start() -> void:
	if _capturing:
		_capturing = false
		_msg.text = ""
	else:
		_capturing = true
		_msg.text = "Press a key…"
	_refresh()

func _input(event: InputEvent) -> void:
	if not _capturing or not is_visible_in_tree(): return
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = (event as InputEventKey).physical_keycode
		get_viewport().set_input_as_handled()
		_capturing = false
		if k == KEY_ESCAPE:
			_msg.text = ""
		else:
			var why := EmoteDB.rebind(k)
			_msg.text = why if why != "" else "Saved."
			UiStyle.sfx("ui_click" if why == "" else "ui_error")
		_refresh()
