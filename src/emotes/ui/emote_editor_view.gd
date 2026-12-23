extends VBoxContainer
## Emote-wheel editor (SPEC v30), an EMBEDDABLE section for the v18 character screen (plain Control, no window chrome,
## expands to fill; min 760 x 480). `load("res://src/emotes/ui/emote_editor_view.gd").new()`, call refresh() when shown.
##   - Wheel tabs 1 / 2 / 3, the wheel-key row (rebind), Reset.
##   - Left: the wheel with 8 slots (drop targets). Drag a slot onto another to swap, off the wheel to clear;
##     right-click a slot to clear it.
##   - Right: your emotes and stickers. Drag one onto a slot, or click it and then click a slot. Locked ones show a lock
##     and how to get them (Codex, SPEC v24).
## Changes are saved with the character (GameState.profile.emotes).

const EmoteDB := preload("res://src/emotes/emote_db.gd")
const KeyRow := preload("res://src/emotes/ui/emote_key_row.gd")

var wheel_index := 0
var _tabs: HBoxContainer
var _wheel_box: Control
var _slots: Array = []
var _grid_anim: GridContainer
var _grid_st: GridContainer
var _picked := ""
var _hint: Label
var _built := false

func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(760, 480)
	add_theme_constant_override("separation", UiStyle.SP_3)

func _ready() -> void:
	_build()
	EmoteDB.bus().wheels_changed.connect(refresh)
	refresh()

func _build() -> void:
	if _built: return
	_built = true
	var top := UiStyle.hbox(UiStyle.SP_1)
	add_child(top)
	_tabs = UiStyle.hbox(UiStyle.SP_1)
	top.add_child(_tabs)
	top.add_child(UiStyle.expander())
	top.add_child(KeyRow.new())
	var reset := UiStyle.button("Reset", "GhostButton")
	reset.tooltip_text = "Put the starter emotes back on every wheel."
	reset.pressed.connect(func():
		EmoteDB.reset_wheels()
		UiStyle.sfx("ui_click"))
	top.add_child(reset)

	var body := UiStyle.hbox(UiStyle.SP_4)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(body)
	# the wheel
	var wp := PanelContainer.new()
	wp.theme_type_variation = "InsetPanel"
	body.add_child(wp)
	_wheel_box = Control.new()
	_wheel_box.custom_minimum_size = Vector2(360, 360)
	_wheel_box.draw.connect(_draw_wheel_bg)
	wp.add_child(_wheel_box)
	for i in EmoteDB.SLOTS:
		var s := SlotButton.new()
		s.view = self
		s.slot = i
		_wheel_box.add_child(s)
		_slots.append(s)
	_wheel_box.resized.connect(_layout_slots)
	# the list (also a drop target: drop a slot here to clear it)
	var right := UiStyle.vbox(UiStyle.SP_2)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(right)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(sc)
	sc.set_drag_forwarding(Callable(), _can_drop_list, _drop_list)
	var lists := UiStyle.vbox(UiStyle.SP_2)
	lists.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(lists)
	lists.add_child(UiStyle.label("Emotes", UiStyle.HEADER, UiStyle.INK, "head"))
	_grid_anim = GridContainer.new()
	_grid_anim.columns = 4
	_grid_anim.add_theme_constant_override("h_separation", UiStyle.SP_2)
	_grid_anim.add_theme_constant_override("v_separation", UiStyle.SP_2)
	lists.add_child(_grid_anim)
	lists.add_child(UiStyle.spacer(UiStyle.SP_1))
	lists.add_child(UiStyle.label("Stickers (quick emotes)", UiStyle.HEADER, UiStyle.INK, "head"))
	_grid_st = GridContainer.new()
	_grid_st.columns = 4
	_grid_st.add_theme_constant_override("h_separation", UiStyle.SP_2)
	_grid_st.add_theme_constant_override("v_separation", UiStyle.SP_2)
	lists.add_child(_grid_st)
	_hint = UiStyle.label("", UiStyle.SMALL, UiStyle.INK_SOFT, "text")
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_hint)

func refresh() -> void:
	if not _built: return
	wheel_index = clampi(wheel_index, 0, EmoteDB.WHEELS - 1)
	UiStyle.clear(_tabs)
	for i in EmoteDB.WHEELS:
		var b := UiStyle.button("Wheel %d" % (i + 1), "TabButton")
		b.toggle_mode = true
		b.button_pressed = i == wheel_index
		var idx := i
		b.pressed.connect(func():
			select_wheel(idx)
			UiStyle.sfx("ui_tab"))
		_tabs.add_child(b)
	var row: Array = EmoteDB.wheel(wheel_index)
	for i in _slots.size():
		(_slots[i] as SlotButton).set_emote(String(row[i]))
	_fill(_grid_anim, EmoteDB.all("anim"))
	_fill(_grid_st, EmoteDB.all("sticker"))
	_hint.text = ("Placing \"%s\": click a slot.  " % String(EmoteDB.get_emote(_picked).get("name", ""))) if _picked != "" else ""
	_hint.text += "Drag an emote onto a slot. Drag slots to swap them, or back to the list to clear (right-click clears too). Hold %s in the world and scroll to switch wheels." % EmoteDB.key_label()
	_layout_slots()
	_wheel_box.queue_redraw()

func select_wheel(i: int) -> void:
	wheel_index = clampi(i, 0, EmoteDB.WHEELS - 1)
	refresh()

func _fill(grid: GridContainer, list: Array) -> void:
	UiStyle.clear(grid)
	for e in list:
		var c := EmoteCell.new()
		c.view = self
		c.setup(String(e.id))
		grid.add_child(c)

func _layout_slots() -> void:
	if _wheel_box == null: return
	var c := _wheel_box.size * 0.5
	var R := minf(_wheel_box.size.x, _wheel_box.size.y) * 0.36
	for i in _slots.size():
		var a := float(i) * TAU / float(EmoteDB.SLOTS)
		var s: Control = _slots[i]
		s.size = Vector2(76, 76)
		s.position = c + Vector2(sin(a), -cos(a)) * R - s.size * 0.5

func _draw_wheel_bg() -> void:
	var c := _wheel_box.size * 0.5
	var R := minf(_wheel_box.size.x, _wheel_box.size.y) * 0.36
	_wheel_box.draw_arc(c, R, 0, TAU, 96, Color(UiStyle.WOOD_LIGHT, 0.35), 52.0, true)
	_wheel_box.draw_circle(c, R * 0.42, UiStyle.CREAM)
	_wheel_box.draw_arc(c, R * 0.42, 0, TAU, 64, UiStyle.LINE, 2.0, true)
	var f := UiStyle.font("bold")
	_wheel_box.draw_string(f, c + Vector2(-60, 6), "Wheel %d" % (wheel_index + 1), HORIZONTAL_ALIGNMENT_CENTER, 120, UiStyle.HEADER, UiStyle.INK)

# ------------------------------------------------------------------ actions (also used by tests)
func assign(slot: int, id: String) -> bool:
	var ok := EmoteDB.set_slot(wheel_index, slot, id)
	if ok: UiStyle.sfx("ui_click")
	return ok

func pick(id: String) -> void:
	_picked = "" if _picked == id else id
	refresh()

func slot_clicked(slot: int, right: bool) -> void:
	if right:
		assign(slot, "")
	elif _picked != "":
		assign(slot, _picked)
		_picked = ""
		refresh()

func _can_drop_list(_at: Vector2, data) -> bool:
	return data is Dictionary and int(data.get("from_slot", -1)) >= 0

func _drop_list(_at: Vector2, data) -> void:
	assign(int(data.from_slot), "")

# ------------------------------------------------------------------ widgets
class SlotButton extends Button:
	var view
	var slot := 0
	var id := ""
	var _icon: TextureRect

	func _init() -> void:
		theme_type_variation = "SlotButton"
		custom_minimum_size = Vector2(76, 76)
		focus_mode = Control.FOCUS_ALL
		_icon = TextureRect.new()
		_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_icon.set_anchors_preset(Control.PRESET_FULL_RECT)
		_icon.offset_left = 8
		_icon.offset_top = 8
		_icon.offset_right = -8
		_icon.offset_bottom = -8
		_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_icon)
		gui_input.connect(func(e: InputEvent):
			if e is InputEventMouseButton and e.pressed and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT:
				view.slot_clicked(slot, true)
				accept_event())
		pressed.connect(func(): view.slot_clicked(slot, false))

	func set_emote(e: String) -> void:
		id = e
		_icon.texture = EmoteDB.icon(e) if e != "" else null
		tooltip_text = String(EmoteDB.get_emote(e).get("name", "")) if e != "" else "Empty slot"
		modulate = Color(1, 1, 1, 1) if e != "" else Color(1, 1, 1, 0.75)

	func _get_drag_data(_at: Vector2):
		if id == "": return null
		set_drag_preview(EmoteCell.preview(id))
		return {"emote": id, "from_slot": slot}

	func _can_drop_data(_at: Vector2, data) -> bool:
		return data is Dictionary and data.has("emote")

	func _drop_data(_at: Vector2, data) -> void:
		var from := int(data.get("from_slot", -1))
		if from >= 0:
			EmoteDB.swap_slots(view.wheel_index, from, slot)
			UiStyle.sfx("ui_click")
		else:
			view.assign(slot, String(data.emote))

class EmoteCell extends Button:
	var view
	var id := ""
	var unlocked := true

	func setup(e: String) -> void:
		id = e
		unlocked = EmoteDB.is_unlocked(e)
		var d := EmoteDB.get_emote(e)
		theme_type_variation = "SlotButton"
		custom_minimum_size = Vector2(96, 100)
		toggle_mode = true
		button_pressed = view._picked == e
		var v := UiStyle.vbox(2)
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(v)
		var t := TextureRect.new()
		t.texture = EmoteDB.icon(e)
		t.custom_minimum_size = Vector2(56, 56)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(t)
		var l := UiStyle.label(String(d.get("name", e)), UiStyle.CAPTION, UiStyle.INK if unlocked else UiStyle.INK_SOFT, "bold")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l)
		if not unlocked:
			t.modulate = Color(0.55, 0.5, 0.45, 0.55)
			# AD round 78: muted brown + a small padlock (red read as an error)
			var row := UiStyle.hbox(3)
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(Padlock.new())
			var lock := UiStyle.label("Locked", UiStyle.CAPTION, UiStyle.INK_SOFT, "bold")
			lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(lock)
			v.add_child(row)
			tooltip_text = "%s\nHow to get it: %s" % [String(d.get("name", e)), String(d.get("how", ""))]
		else:
			tooltip_text = "%s\nDrag onto a wheel slot, or click then click a slot." % String(d.get("name", e))
		pressed.connect(func():
			if unlocked: view.pick(id)
			else: button_pressed = false)

	func _get_drag_data(_at: Vector2):
		if not unlocked: return null
		set_drag_preview(EmoteCell.preview(id))
		return {"emote": id, "from_slot": -1}

	static func preview(e: String) -> Control:
		var t := TextureRect.new()
		t.texture = EmoteDB.icon(e)
		t.size = Vector2(64, 64)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.position = -Vector2(32, 32)
		var c := Control.new()
		c.add_child(t)
		return c

class Padlock extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(11, 13)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _draw() -> void:
		var col := UiStyle.INK_SOFT
		draw_arc(Vector2(5.5, 5.5), 3.4, PI, TAU, 12, col, 1.6, true)
		draw_line(Vector2(2.1, 5.5), Vector2(2.1, 7.0), col, 1.6)
		draw_line(Vector2(8.9, 5.5), Vector2(8.9, 7.0), col, 1.6)
		draw_style_box(UiStyle.box(col, 2), Rect2(0.5, 6.5, 10, 6.5))
		draw_circle(Vector2(5.5, 9.4), 1.1, UiStyle.CREAM)
