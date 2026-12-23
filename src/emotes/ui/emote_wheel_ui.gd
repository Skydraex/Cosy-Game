extends Control
## The radial emote wheel (SPEC v30), shown while the wheel key is held. Drawn in code with the UiStyle palette:
## 8 slots on a ring around the screen centre (the cursor is warped there on open), the hovered slot grows with a gold
## rim, the centre names it ("release to play") or says "Cancel" in the dead zone. Below the ring: the wheel indicator
## (1 · 2 · 3) and the hints. The mouse wheel cycles wheels (EmoteManager forwards it), right-click opens the editor.
## Full-rect and MOUSE_FILTER_STOP while open, so clicks and the scroll never reach the world or the hotbar.

const EmoteDB := preload("res://src/emotes/emote_db.gd")

signal wheel_scrolled(step: int)
signal edit_requested

var wheel_index := 0
var slots: Array = []            # 8 emote ids ("" = empty)
var _open_t := 0.0
var _hover := -1
var _last_hover := -1
var _swap_t := 1.0               # 0 -> 1 after a wheel change (slide-in)
var test_hover := -2             # tests / shots: force the hovered slot (-2 = follow the mouse)

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	visible = false

func show_wheel(index: int) -> void:
	set_wheel(index)
	_open_t = 0.0
	_hover = -1
	_last_hover = -1
	visible = true
	queue_redraw()

func set_wheel(index: int) -> void:
	if index != wheel_index: _swap_t = 0.0
	wheel_index = index
	slots = EmoteDB.wheel(index).duplicate()
	queue_redraw()

func hide_wheel() -> void:
	visible = false

## Slot under the cursor (-1 = centre / cancel or an empty slot).
func hovered_slot() -> int:
	return _hover

func hovered_id() -> String:
	return String(slots[_hover]) if _hover >= 0 and _hover < slots.size() else ""

func centre() -> Vector2:
	return size * 0.5

func ring_radius() -> float:
	return clampf(size.y * 0.2, 118.0, 300.0)

func slot_pos(i: int) -> Vector2:
	var a := float(i) * TAU / float(EmoteDB.SLOTS)
	return centre() + Vector2(sin(a), -cos(a)) * ring_radius()

## Slot index for a point (used by the hover and by tests).
func slot_at(p: Vector2) -> int:
	var d := p - centre()
	if d.length() < ring_radius() * 0.45: return -1
	var a := atan2(d.x, -d.y)
	var i := posmod(int(round(a / (TAU / float(EmoteDB.SLOTS)))), EmoteDB.SLOTS)
	if i >= slots.size() or String(slots[i]) == "": return -1
	return i

func _process(delta: float) -> void:
	if not visible: return
	_open_t = minf(1.0, _open_t + delta / 0.14)
	_swap_t = minf(1.0, _swap_t + delta / 0.16)
	_hover = slot_at(get_local_mouse_position()) if test_hover == -2 else test_hover
	if _hover != _last_hover:
		if _hover >= 0: UiStyle.sfx("ui_hover")
		_last_hover = _hover
	queue_redraw()

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP: wheel_scrolled.emit(-1)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN: wheel_scrolled.emit(1)
		elif mb.button_index == MOUSE_BUTTON_RIGHT: edit_requested.emit()
		accept_event()

func _draw() -> void:
	var k := _ease(_open_t)
	var c := centre()
	var R := ring_radius() * (0.86 + 0.14 * k)
	var r := ring_radius() * 0.31
	var a := k
	# soft radial dim behind the wheel
	for i in 6:
		var rr := R + r * 2.2 - i * r * 0.45
		draw_circle(c, rr, Color(UiStyle.DIM.r, UiStyle.DIM.g, UiStyle.DIM.b, 0.07 * a))
	# ring track
	draw_arc(c, R, 0, TAU, 96, Color(UiStyle.CREAM, 0.30 * a), r * 2.35, true)
	draw_arc(c, R + r * 1.18, 0, TAU, 96, Color(UiStyle.WOOD_LIGHT, 0.55 * a), 2.0, true)
	draw_arc(c, R - r * 1.18, 0, TAU, 96, Color(UiStyle.WOOD_LIGHT, 0.55 * a), 2.0, true)
	var slide := (1.0 - _ease(_swap_t)) * 0.35
	for i in EmoteDB.SLOTS:
		var ang := float(i) * TAU / float(EmoteDB.SLOTS) + slide
		var p := c + Vector2(sin(ang), -cos(ang)) * R
		var id := String(slots[i]) if i < slots.size() else ""
		var hov := i == _hover
		var rr := r * (1.16 if hov else 1.0)
		if id == "":
			draw_circle(p, rr, Color(UiStyle.CREAM, 0.28 * a))
			draw_arc(p, rr, 0, TAU, 40, Color(UiStyle.WOOD_LIGHT, 0.5 * a), 2.0, true)
			continue
		draw_circle(p + Vector2(0, 3), rr, Color(0.2, 0.12, 0.05, 0.22 * a))
		draw_circle(p, rr, Color(UiStyle.CREAM, 0.97 * a))
		draw_arc(p, rr, 0, TAU, 48, Color(UiStyle.GOLD if hov else UiStyle.WOOD_LIGHT, a), 5.0 if hov else 2.5, true)
		var tex := EmoteDB.icon(id)
		if tex:
			var s := rr * (1.72 if EmoteDB.is_sticker(id) else 1.86)
			draw_texture_rect(tex, Rect2(p - Vector2(s, s) * 0.5, Vector2(s, s)), false, Color(1, 1, 1, a))
		if EmoteDB.is_sticker(id):
			# a little sticker tab so quick emotes read apart from body emotes
			draw_circle(p + Vector2(rr * 0.70, -rr * 0.70), rr * 0.17, Color(UiStyle.PLUM, a))
	# centre: name of the hovered emote, or Cancel
	draw_circle(c, R * 0.42, Color(UiStyle.CREAM, 0.95 * a))
	draw_arc(c, R * 0.42, 0, TAU, 64, Color(UiStyle.WOOD_LIGHT, a), 2.5, true)
	var f_title := UiStyle.font("bold")
	var f_small := UiStyle.font("text")
	var hid := hovered_id()
	var title := String(EmoteDB.get_emote(hid).get("name", "")) if hid != "" else "Cancel"
	var sub := ("Release to play" if not EmoteDB.is_sticker(hid) else "Release to show") if hid != "" else "Release here"
	var w := R * 0.8
	draw_string(f_title, c + Vector2(-w * 0.5, 2), title, HORIZONTAL_ALIGNMENT_CENTER, w, UiStyle.HEADER, Color(UiStyle.INK, a))
	draw_string(f_small, c + Vector2(-w * 0.5, 24), sub, HORIZONTAL_ALIGNMENT_CENTER, w, UiStyle.CAPTION, Color(UiStyle.INK_SOFT, a))
	# wheel indicator + hints under the ring
	var y := c.y + R + r * 1.18 + 30
	var pill := Vector2(34, 24)
	var gap := 8.0
	var total := EmoteDB.WHEELS * pill.x + (EmoteDB.WHEELS - 1) * gap
	for i in EmoteDB.WHEELS:
		var rect := Rect2(Vector2(c.x - total * 0.5 + i * (pill.x + gap), y), pill)
		var on := i == wheel_index
		draw_style_box(UiStyle.box(UiStyle.GOLD if on else UiStyle.CREAM, UiStyle.R_MD, UiStyle.WOOD_DARK if on else UiStyle.LINE, 2), rect)
		draw_string(f_title, rect.position + Vector2(0, 18), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, pill.x, UiStyle.SMALL,
			UiStyle.WOOD_DARK if on else UiStyle.INK_SOFT)
	var hint := "Scroll: switch wheel  ·  Right-click: edit wheels"
	if _wheel_empty(): hint = "This wheel is empty  ·  Right-click: edit wheels"
	var hw := 520.0
	var hp := Vector2(c.x - hw * 0.5, y + pill.y + 24)
	draw_string_outline(f_small, hp, hint, HORIZONTAL_ALIGNMENT_CENTER, hw, UiStyle.SMALL, 6, Color(UiStyle.WOOD_DARK, 0.85 * a))
	draw_string(f_small, hp, hint, HORIZONTAL_ALIGNMENT_CENTER, hw, UiStyle.SMALL, Color(1, 1, 1, a))

func _wheel_empty() -> bool:
	for id in slots:
		if String(id) != "": return false
	return true

static func _ease(t: float) -> float:
	return 1.0 - pow(1.0 - t, 3.0)
