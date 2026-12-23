extends UiPanel
## "gallery" panel (SPEC v22). data = {owner: ""} for your own gallery, {owner: name} for someone's public gallery.
## Own: All photos / Public tabs, thumbnails 20 per page, viewer with caption, Publish/Unpublish, Delete.
## Other: their published photos; thumbnails are fetched one page at a time, the full photo only when opened.

const BITS := preload("res://src/social/profile/ui/ui_profile_bits.gd")
const PER_PAGE := 20
const THUMB := Vector2(152, 86)

var _owner := ""
var _self := true
var _tab := "all"
var _page := 0
var _grid: GridContainer
var _status: Label
var _msg: Label
var _pager: HBoxContainer
var _content: VBoxContainer
var _viewing := ""
var _confirm_delete := false
var _slots := {}          # id -> TextureRect (thumbnail waiting for data)
var _hooked := false

func _init() -> void:
	super()
	title = "Gallery"
	window_size = Vector2(900, 600)

func refresh() -> void:
	if win == null: return
	var m = BITS.mgr(self)
	if m == null: return
	if not _hooked:
		_hooked = true
		m.photo_received.connect(_on_photo)
		m.card_received.connect(func(n: String):
			if n == _owner and not _self and _viewing == "": _show_grid())
	var o := String(data.get("owner", ""))
	_self = o == "" or o == m.my_name()
	_owner = m.my_name() if _self else o
	if not _self: m.request_card(_owner)
	set_title("My Gallery" if _self else "%s's Gallery" % _owner)
	_viewing = ""
	_page = 0
	_show_grid()

func _photos() -> Array:
	var m = BITS.mgr(self)
	if _self: return m.store.photos(_tab == "public")
	return (m.card_of(_owner).get("photos", []) as Array)

func _show_grid() -> void:
	var m = BITS.mgr(self)
	UiStyle.clear(win.body)
	_slots.clear()
	_viewing = ""
	var top := UiStyle.hbox(UiStyle.SP_2)
	win.body.add_child(top)
	if _self:
		var g := ButtonGroup.new()
		for t in [["all", "All photos (%d/%d)" % [m.store.photo_count(), m.store.private_cap]],
				["public", "Public (%d/%d)" % [m.store.published_count(), m.store.PUBLIC_CAP]]]:
			var b := UiStyle.button(t[1], "TabButton")
			b.name = "Tab_" + t[0]
			b.toggle_mode = true
			b.button_group = g
			b.button_pressed = _tab == t[0]
			b.pressed.connect(func():
				_tab = t[0]
				_page = 0
				_show_grid())
			top.add_child(b)
	else:
		top.add_child(UiStyle.label("Photos %s chose to share." % _owner, UiStyle.BODY, UiStyle.INK_SOFT, "text"))
	top.add_child(UiStyle.expander())
	_msg = BITS.message_label()
	win.body.add_child(_msg)
	var list := _photos()
	var pages := maxi(1, ceili(float(list.size()) / PER_PAGE))
	_page = clampi(_page, 0, pages - 1)
	_grid = GridContainer.new()
	_grid.name = "Grid"
	_grid.columns = 5
	_grid.add_theme_constant_override("h_separation", UiStyle.SP_2)
	_grid.add_theme_constant_override("v_separation", UiStyle.SP_2)
	win.body.add_child(_grid)
	if list.is_empty():
		var empty := "No photos yet. Press P for Photo Mode and take a few!" if _self and _tab == "all" else \
			("Nothing published yet. Open a photo and press Publish to share it." if _self else "No photos to show.")
		_grid.add_child(UiStyle.label(empty, UiStyle.BODY, UiStyle.INK_SOFT, "text"))
	for i in range(_page * PER_PAGE, mini(list.size(), (_page + 1) * PER_PAGE)):
		_grid.add_child(_thumb(list[i]))
	win.body.add_child(UiStyle.expander())
	_pager = UiStyle.hbox(UiStyle.SP_2)
	_pager.alignment = BoxContainer.ALIGNMENT_CENTER
	var prev := UiStyle.button("‹ Prev", "GhostButton")
	prev.disabled = _page == 0
	prev.pressed.connect(func():
		_page -= 1
		_show_grid())
	var next := UiStyle.button("Next ›", "GhostButton")
	next.disabled = _page >= pages - 1
	next.pressed.connect(func():
		_page += 1
		_show_grid())
	_pager.add_child(prev)
	_pager.add_child(UiStyle.label("%d / %d" % [_page + 1, pages], UiStyle.SMALL, UiStyle.INK_SOFT, "bold"))
	_pager.add_child(next)
	win.body.add_child(_pager)

func _thumb(e: Dictionary) -> Control:
	var m = BITS.mgr(self)
	var id := String(e.get("id", ""))
	var b := Button.new()
	b.name = "Photo_" + id
	b.theme_type_variation = "SlotButton"
	b.custom_minimum_size = THUMB + Vector2(8, 8)
	b.tooltip_text = String(e.get("cap", ""))
	var tr := TextureRect.new()
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_KEEP_SIZE, 4)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.texture = m.get_photo(_owner, id, "thumb")
	if tr.texture == null: _slots[id] = tr
	b.add_child(tr)
	if _self and e.get("pub", false):
		var badge := UiStyle.label("Public", UiStyle.CAPTION, Color.WHITE, "bold")
		badge.add_theme_stylebox_override("normal", UiStyle.box(UiStyle.LEAF_DARK, UiStyle.R_SM, Color.TRANSPARENT, 0, 0, 2))
		badge.position = Vector2(8, 8)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(badge)
	b.pressed.connect(_open.bind(id))
	return b

func _on_photo(who_owner: String, id: String, kind: String) -> void:
	var m = BITS.mgr(self)
	if who_owner != _owner or not is_inside_tree(): return
	if kind == "thumb" and _slots.has(id) and is_instance_valid(_slots[id]):
		_slots[id].texture = m.get_photo(who_owner, id, "thumb")
		_slots.erase(id)
	elif kind == "full" and _viewing == id:
		var big := win.body.find_child("Big", true, false) as TextureRect
		if big: big.texture = m.get_photo(who_owner, id, "full")

# ------------------------------------------------------------------ viewer
func _entry(id: String) -> Dictionary:
	for e in _photos():
		if String(e.get("id", "")) == id: return e
	if _self:
		var m = BITS.mgr(self)
		var e2: Dictionary = m.store.photo(id).duplicate()
		if not e2.is_empty(): e2["id"] = id
		return e2
	return {}

func _open(id: String) -> void:
	var m = BITS.mgr(self)
	var e := _entry(id)
	if e.is_empty(): return
	_viewing = id
	_confirm_delete = false
	UiStyle.clear(win.body)
	var big := TextureRect.new()
	big.name = "Big"
	big.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	big.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	big.custom_minimum_size = Vector2(840, 400)
	big.size_flags_vertical = Control.SIZE_EXPAND_FILL
	big.texture = m.get_photo(_owner, id, "full")
	if big.texture == null: big.texture = m.get_photo(_owner, id, "thumb")   # shown soft until the full one arrives
	win.body.add_child(big)
	var when := Time.get_date_string_from_unix_time(int(e.get("t", 0))) if int(e.get("t", 0)) > 0 else ""
	if _self:
		var crow := UiStyle.hbox(UiStyle.SP_2)
		var cap := LineEdit.new()
		cap.name = "Caption"
		cap.text = String(e.get("cap", ""))
		cap.placeholder_text = "Add a caption (optional)"
		cap.max_length = 80
		cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		crow.add_child(cap)
		var cs := UiStyle.button("Save caption", "WoodButton")
		cs.name = "SaveCaption"
		cs.pressed.connect(func():
			var r: Dictionary = m.set_caption(id, cap.text)
			BITS.set_msg(_msg, "Caption saved." if r.ok else String(r.message), r.ok))
		crow.add_child(cs)
		win.body.add_child(crow)
	else:
		var cl := UiStyle.label(String(e.get("cap", "")), UiStyle.BODY, UiStyle.INK, "text")
		cl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		win.body.add_child(cl)
	var row := UiStyle.hbox(UiStyle.SP_2)
	var back := UiStyle.button("‹ Back", "GhostButton")
	back.name = "Back"
	back.pressed.connect(_show_grid)
	row.add_child(back)
	row.add_child(UiStyle.label(when, UiStyle.SMALL, UiStyle.INK_SOFT, "text"))
	row.add_child(UiStyle.expander())
	if _self:
		var pub: bool = m.store.photo(id).get("pub", false)
		var pb := UiStyle.button("Unpublish" if pub else "Publish", "WoodButton" if pub else "PrimaryButton")
		pb.name = "Publish"
		pb.tooltip_text = "Public photos can be seen by anyone who inspects you."
		pb.pressed.connect(func():
			var r: Dictionary = m.publish(id, not pub)
			if r.ok: _open(id)
			BITS.set_msg(_msg, ("Published! Others can see it in your gallery." if not pub else "Now private again.") if r.ok else String(r.message), r.ok))
		row.add_child(pb)
		var del := UiStyle.button("Delete", "DangerButton")
		del.name = "Delete"
		del.pressed.connect(func():
			if not _confirm_delete:
				_confirm_delete = true
				del.text = "Delete forever?"
				return
			m.delete_photo(id)
			_show_grid()
			BITS.set_msg(_msg, "Photo deleted.", true))
		row.add_child(del)
	win.body.add_child(row)
	_msg = BITS.message_label()
	win.body.add_child(_msg)
