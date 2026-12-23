class_name UiChestPanel
extends UiPanel
## "Your Storage" (SPEC v7.2 / v7.3): opening ANY chest shows the opener's own storage pool.
## Left: the pool with a capacity bar (used / total slots, 1 slot = up to 999 of one item), search,
## category filter and sort. Right: your bag. Click moves a whole stack (right-click: one), or drag & drop.
## Uses Farm.storage_view / storage_put / storage_take (host-authoritative) and refreshes on storage_changed.

const SORTS := [["name", "A–Z"], ["category", "Type"], ["qty", "Most"], ["recent", "Newest"]]
const MIN_TILES := 24

var _bag_slots: Array[UiSlot] = []
var _grid: GridContainer
var _bag_grid: GridContainer
var _note: Label
var _cap_bar: ProgressBar
var _cap_label: Label
var _search: LineEdit
var _cat_box: OptionButton
var _sort_box: OptionButton
var _query := ""
var _cat := ""
var _sort := "name"
var _cats_sig := ""

func _init() -> void:
	super()
	title = "Your Storage"
	window_size = Vector2(1240, 0)

func _uid() -> String:
	return String(data.get("chest_uid", ""))

func _farm_call(m: String, args: Array = [], fallback = null):
	var f := UiBag.farm()
	if f and f.has_method(m): return f.callv(m, args)
	return fallback

func _build() -> void:
	# Housing SPEC v24: Storage | Decor tabs (Decor Storage is unlimited and separate from these slots)
	var tabs := UiStyle.hbox(8)
	win.body.add_child(tabs)
	var t_store := UiStyle.button("Storage", "TabButton")
	t_store.toggle_mode = true
	t_store.button_pressed = true
	tabs.add_child(t_store)
	var t_decor := UiStyle.button("Decor", "TabButton")
	t_decor.toggle_mode = true
	t_decor.pressed.connect(func():
		var hd := hud()
		if hd: hd.open_panel("decor", {"from": "chest", "chest_uid": _uid(), "plot_id": int(data.get("plot_id", -1))}))
	tabs.add_child(t_decor)
	var h := UiStyle.hbox(22)
	win.body.add_child(h)
	var left := UiStyle.vbox(8)
	h.add_child(left)
	# capacity
	var cap_row := UiStyle.hbox(10)
	left.add_child(cap_row)
	cap_row.add_child(UiStyle.label("Storage", 21, UiStyle.INK, "head"))
	_cap_bar = UiStyle.progress(UiStyle.LEAF)
	_cap_bar.custom_minimum_size = Vector2(200, 18)
	_cap_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cap_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cap_row.add_child(_cap_bar)
	_cap_label = UiStyle.label("", 16, UiStyle.INK_SOFT, "bold")
	cap_row.add_child(_cap_label)
	# search / filter / sort
	var tools := UiStyle.hbox(8)
	left.add_child(tools)
	_search = LineEdit.new()
	_search.placeholder_text = "Search…"
	_search.clear_button_enabled = true
	_search.custom_minimum_size = Vector2(210, 0)
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.text_changed.connect(func(t: String):
		_query = t
		_refresh_pool())
	tools.add_child(_search)
	_cat_box = OptionButton.new()
	_cat_box.custom_minimum_size = Vector2(150, 0)
	_cat_box.item_selected.connect(func(i: int):
		_cat = String(_cat_box.get_item_metadata(i))
		_refresh_pool())
	tools.add_child(_cat_box)
	_sort_box = OptionButton.new()
	for s in SORTS:
		_sort_box.add_item(s[1])
		_sort_box.set_item_metadata(_sort_box.item_count - 1, s[0])
	_sort_box.item_selected.connect(func(i: int):
		_sort = String(_sort_box.get_item_metadata(i))
		_refresh_pool())
	tools.add_child(_sort_box)
	var ci := PanelContainer.new()
	ci.add_theme_stylebox_override("panel", UiStyle.box(Color("f0dcb8"), 16, Color("dcc092"), 2, 0, 12))
	left.add_child(ci)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(6 * 80 + 24, 4 * 80 + 8)
	ci.add_child(sc)
	_grid = GridContainer.new()
	_grid.columns = 6
	_grid.add_theme_constant_override("h_separation", 4)
	_grid.add_theme_constant_override("v_separation", 4)
	sc.add_child(_grid)
	# bag
	var right := UiStyle.vbox(8)
	h.add_child(right)
	right.add_child(UiStyle.label("Your bag", 21, UiStyle.INK, "head"))
	var bi := PanelContainer.new()
	bi.theme_type_variation = "InsetPanel"
	right.add_child(bi)
	_bag_grid = GridContainer.new()
	_bag_grid.columns = 9
	_bag_grid.add_theme_constant_override("h_separation", 6)
	_bag_grid.add_theme_constant_override("v_separation", 6)
	bi.add_child(_bag_grid)
	for i in Inventory.SIZE:
		var s := UiSlot.new("bag", i, 64)
		s.clicked.connect(_on_bag_click)
		s.dropped_on.connect(_on_drop)
		_bag_slots.append(s)
		_bag_grid.add_child(s)
	_note = UiStyle.label("", 16, UiStyle.INK_SOFT, "text")
	win.body.add_child(_note)
	Events.inventory_changed.connect(_on_changed)
	var f := UiBag.farm()
	if f and f.has_signal("chest_changed"):
		f.chest_changed.connect(_on_chest_changed)
	if f and f.has_signal("storage_changed"):
		f.storage_changed.connect(_on_changed)

## Farm emits chest_changed("") for "your pool changed" and chest_changed(uid) for the chest you opened;
## the pool is personal, so any of them means: redraw.
func _on_chest_changed(_uid_changed: String) -> void:
	_on_changed()

func _on_changed() -> void:
	if is_inside_tree(): refresh()

func _entries(query: String, cat: String, sort_by: String) -> Array:
	var f := UiBag.farm()
	if f == null: return []
	if f.has_method("storage_view"):
		var v = f.storage_view(query, cat, sort_by)
		if sort_by == "recent" and v is Array: v.reverse()
		return v if v is Array else []
	if f.has_method("get_chest") and _uid() != "":
		var out := []
		var raw = f.get_chest(_uid())
		for i in raw.size():
			var d = raw[i]
			if d is Dictionary and d.has("id"):
				out.append({"index": i, "id": String(d.id), "qty": int(d.qty), "category": String(ItemDB.get_item(String(d.id)).get("category", ""))})
		return out
	return []

func refresh() -> void:
	if _grid == null: return
	var cap := int(_farm_call("storage_capacity", [], -1))
	var used := int(_farm_call("storage_used", [], 0))
	if cap < 0:
		_cap_bar.visible = false
		_cap_label.text = "%d kinds stored" % used
	else:
		_cap_bar.visible = true
		_cap_bar.max_value = maxi(cap, 1)
		_cap_bar.value = mini(used, cap)
		var over := cap > 0 and used > cap
		var full := cap > 0 and used >= cap
		_cap_label.text = "%d / %d slots%s" % [used, cap, "  •  over capacity" if over else ("  •  full" if full else "")]
		_cap_label.add_theme_color_override("font_color", UiStyle.BERRY_DARK if over else UiStyle.INK_SOFT)
		_cap_bar.modulate = Color(1.0, 0.62, 0.55) if over else (Color(1.0, 0.86, 0.5) if full else Color.WHITE)
	if cap == 0:
		_note.text = "Place a chest on your own plot to unlock your storage. Bigger chests add more slots."
	elif cap > 0 and used > cap:
		_note.text = "Over capacity: you can take things out, but not put more in until there's room."
	else:
		_note.text = "Click to move a whole stack  •  Right-click to move one  •  One slot holds up to 999 of an item"
	# category filter: only the categories actually stored
	var all := _entries("", "", "name")
	var cats := []
	for e in all:
		var c := String(e.get("category", ""))
		if c != "" and not c in cats: cats.append(c)
	cats.sort()
	var sig := ",".join(cats)
	if sig != _cats_sig or _cat_box.item_count == 0:
		_cats_sig = sig
		if _cat != "" and not _cat in cats: _cat = ""
		_cat_box.clear()
		_cat_box.add_item("All types")
		_cat_box.set_item_metadata(0, "")
		for c in cats:
			_cat_box.add_item(String(UiStyle.CATEGORY_NAMES.get(c, String(c).capitalize())))
			_cat_box.set_item_metadata(_cat_box.item_count - 1, c)
			if c == _cat: _cat_box.select(_cat_box.item_count - 1)
	_refresh_pool()
	for s in _bag_slots:
		var d2: Dictionary = Inventory.slots[s.index]
		s.set_item(String(d2.get("id", "")), int(d2.get("qty", 0)))

func _refresh_pool() -> void:
	if _grid == null: return
	var list := _entries(_query, _cat, _sort)
	var want := maxi(MIN_TILES, int(ceil(list.size() / 6.0)) * 6)
	while _grid.get_child_count() < want:
		var s := UiSlot.new("chest", -1, 76)
		s.draggable = true
		s.clicked.connect(_on_chest_click)
		s.dropped_on.connect(_on_drop)
		_grid.add_child(s)
	while _grid.get_child_count() > want:
		var last := _grid.get_child(_grid.get_child_count() - 1)
		_grid.remove_child(last)
		last.queue_free()
	for i in _grid.get_child_count():
		var sl: UiSlot = _grid.get_child(i)
		if i < list.size():
			sl.index = int(list[i].get("index", i))
			sl.set_item(String(list[i].id), int(list[i].qty))
		else:
			sl.index = -1
			sl.set_item("", 0)

func _on_bag_click(s: UiSlot, button: int) -> void:
	if s.item_id == "": return
	_put(s.index, -1 if button == MOUSE_BUTTON_LEFT else 1)

func _on_chest_click(s: UiSlot, button: int) -> void:
	if s.item_id == "": return
	_take(s.item_id, -1 if button == MOUSE_BUTTON_LEFT else 1)

func _on_drop(target: UiSlot, from_source: String, from_index: int) -> void:
	if target.source == "chest" and from_source == "bag":
		_put(from_index, -1)
	elif target.source == "bag" and from_source == "chest":
		for c in _grid.get_children():
			if (c as UiSlot).index == from_index and (c as UiSlot).item_id != "":
				_take((c as UiSlot).item_id, -1)
				break
	elif target.source == "bag" and from_source == "bag":
		UiBag.move(from_index, target.index)

func _put(inv_slot: int, qty: int) -> void:
	var f := UiBag.farm()
	if f == null: return
	var ok := false
	if f.has_method("storage_put"): ok = bool(f.storage_put(inv_slot, qty))
	elif f.has_method("chest_put"): ok = bool(f.chest_put(_uid(), inv_slot, qty))
	if ok: UiStyle.sfx("pickup")

func _take(item_id: String, qty: int) -> void:
	var f := UiBag.farm()
	if f == null: return
	var ok := false
	if f.has_method("storage_take"): ok = bool(f.storage_take(item_id, qty))
	if ok: UiStyle.sfx("pickup")
