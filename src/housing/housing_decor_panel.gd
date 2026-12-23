class_name HousingDecorPanel
extends UiPanel
## SPEC v24 Decor Storage window (HUD panel "decor", registered by HousingManager).
## Opened from the build panel (B → "Decor Storage") and from any chest (the "Decor" tab), or Events.open_panel("decor").
## Search, category filters and sort; each card: icon, name, how many, and Place (build mode) or Apply (wallpaper/floor
## to the room you are standing in). Nothing here uses bag or chest space.
## data: {"from": "chest" | "build" | "", "chest_uid": String (to go back to the chest)}

const SORTS := [["name", "A–Z"], ["newest", "Newest"], ["qty", "Most"]]
const HOUSING := "/root/Main/WorldRoot/Housing"

var _query := ""
var _cat := "all"
var _sort := "name"
var _grid: GridContainer
var _cats: HFlowContainer
var _search: LineEdit
var _summary: Label
var _note: Label
var _room_row: HBoxContainer
var _tabs_row: HBoxContainer

func _init() -> void:
	super()
	title = "Decor Storage"
	window_size = Vector2(1180, 700)

## data "select": an item id to show (Codex "use" button): search for it.
func open(p_data: Dictionary) -> void:
	if p_data.has("select"):
		_query = HousingDecor.display_name(String(p_data.select))
		_cat = "all"
		if _search: _search.text = _query
	super(p_data)

func _build() -> void:
	# chest <-> decor tabs (only when opened from a chest)
	_tabs_row = UiStyle.hbox(8)
	win.body.add_child(_tabs_row)
	var top := UiStyle.hbox(10)
	win.body.add_child(top)
	_summary = UiStyle.label("", 17, UiStyle.INK_SOFT, "bold")
	top.add_child(_summary)
	top.add_child(UiStyle.expander())
	_search = LineEdit.new()
	_search.placeholder_text = "Search decor…"
	_search.clear_button_enabled = true
	_search.custom_minimum_size = Vector2(260, 0)
	_search.text = _query
	_search.text_changed.connect(func(t: String):
		_query = t
		_refresh_grid())
	top.add_child(_search)
	var sort_box := OptionButton.new()
	for s in SORTS:
		sort_box.add_item(s[1])
		sort_box.set_item_metadata(sort_box.item_count - 1, s[0])
	sort_box.item_selected.connect(func(i: int):
		_sort = String(sort_box.get_item_metadata(i))
		_refresh_grid())
	top.add_child(sort_box)
	_cats = HFlowContainer.new()
	_cats.add_theme_constant_override("h_separation", 6)
	_cats.add_theme_constant_override("v_separation", 6)
	win.body.add_child(_cats)
	_room_row = UiStyle.hbox(8)
	win.body.add_child(_room_row)
	var inset := PanelContainer.new()
	inset.theme_type_variation = "InsetPanel"
	inset.size_flags_vertical = Control.SIZE_EXPAND_FILL
	win.body.add_child(inset)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(0, 420)
	inset.add_child(sc)
	_grid = GridContainer.new()
	_grid.columns = 6
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	sc.add_child(_grid)
	_note = UiStyle.label("Decor never uses bag or chest space. Picked-up furniture comes back here.", 15, UiStyle.INK_SOFT, "text")
	win.body.add_child(_note)
	var live := HousingDecor.live()
	if live: live.changed.connect(_on_changed)
	Events.inventory_changed.connect(_on_changed)

func _on_changed() -> void:
	if is_inside_tree(): refresh()

func refresh() -> void:
	if _grid == null: return
	_build_tabs()
	_summary.text = "%d kinds  ·  %d items  ·  unlimited space" % [HousingDecor.kinds(), HousingDecor.total()]
	UiStyle.clear(_cats)
	var counts := HousingDecor.category_counts()
	var g := ButtonGroup.new()
	for c in HousingDecor.CATEGORIES:
		var key := String(c[0])
		var n := int(counts.get(key, 0))
		if key != "all" and n == 0 and key != _cat: continue
		var b := UiStyle.button("%s (%d)" % [c[1], n], "TabButton")
		b.toggle_mode = true
		b.button_group = g
		b.button_pressed = key == _cat
		b.pressed.connect(func():
			_cat = key
			refresh())
		_cats.add_child(b)
	_build_room_row()
	_refresh_grid()

func _build_tabs() -> void:
	UiStyle.clear(_tabs_row)
	if String(data.get("from", "")) != "chest": return
	var chest := UiStyle.button("Storage", "TabButton")
	chest.toggle_mode = true
	chest.pressed.connect(func():
		var h := hud()
		if h: h.open_panel("chest", {"chest_uid": String(data.get("chest_uid", "")), "plot_id": int(data.get("plot_id", -1))}))
	_tabs_row.add_child(chest)
	var dec := UiStyle.button("Decor", "TabButton")
	dec.toggle_mode = true
	dec.button_pressed = true
	_tabs_row.add_child(dec)

## When you stand in a room you may decorate: the room line + "plain walls / plain floor" buttons.
func _build_room_row() -> void:
	UiStyle.clear(_room_row)
	var h := get_node_or_null(HOUSING)
	var room: Array = h.local_room() if h and h.has_method("local_room") else []
	if room.is_empty():
		if _cat in ["wallpaper", "floor"]:
			_room_row.add_child(UiStyle.label("Stand inside a room of your house to apply wallpaper or floors.", 15, UiStyle.INK_SOFT, "text"))
		return
	var fin: Dictionary = h.room_finish(int(room[0]), String(room[1]))
	var txt := "This room: walls %s, floor %s" % [
		HousingDecor.display_name(String(fin.get("wall", ""))) if String(fin.get("wall", "")) != "" else "plain plaster",
		HousingDecor.display_name(String(fin.get("floor", ""))) if String(fin.get("floor", "")) != "" else "plain boards"]
	_room_row.add_child(UiStyle.label(txt, 15, UiStyle.INK_SOFT, "bold"))
	_room_row.add_child(UiStyle.expander())
	for k in [["wall", "Plain walls"], ["floor", "Plain floor"]]:
		if String(fin.get(k[0], "")) == "": continue
		var b := UiStyle.button(k[1], "WoodButton")
		b.pressed.connect(func(): h.apply_finish(int(room[0]), String(room[1]), String(k[0]), ""))
		_room_row.add_child(b)

func _refresh_grid() -> void:
	if _grid == null: return
	UiStyle.clear(_grid)
	var list := HousingDecor.entries(_query, _cat, _sort)
	if list.is_empty():
		var msg := "Nothing here yet. Pick up furniture in build mode, craft it, or buy it: it lands here." if HousingDecor.kinds() == 0 \
			else "No decor matches."
		var l := UiStyle.label(msg, 17, UiStyle.INK_SOFT, "text")
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(700, 0)
		_grid.add_child(l)
		return
	for e in list:
		_grid.add_child(_card(e))

func _card(e: Dictionary) -> Control:
	var id := String(e.id)
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", UiStyle.box(Color("fbf1dc"), 12, UiStyle.LINE, 2, 0, 8))
	box.custom_minimum_size = Vector2(168, 212)
	box.tooltip_text = String(ItemDB.get_item(id).get("desc", e.name))
	var v := UiStyle.vbox(4)
	box.add_child(v)
	var ic := UiItemIcon.new(id)
	ic.custom_minimum_size = Vector2(84, 84)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ic)
	var n := UiStyle.label(String(e.name), 16, UiStyle.INK, "head")
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	n.custom_minimum_size = Vector2(150, 0)
	v.add_child(n)
	var q := UiStyle.label("x%d" % int(e.qty), 15, UiStyle.LEAF_DARK, "bold")
	q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(q)
	v.add_child(UiStyle.expander())
	var finish := HousingDecor.finish_kind(id) != ""
	var b := UiStyle.button("Apply here" if finish else "Place", "PrimaryButton" if not finish else "WoodButton")
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if finish:
		var h := get_node_or_null(HOUSING)
		var room: Array = h.local_room() if h and h.has_method("local_room") else []
		b.disabled = room.is_empty()
		b.tooltip_text = "Stand inside a room of your house first." if room.is_empty() else "Never used up: apply it to as many rooms as you like."
		b.pressed.connect(func():
			if not room.is_empty():
				h.apply_finish(int(room[0]), String(room[1]), HousingDecor.finish_kind(id), id))
	else:
		b.pressed.connect(_place.bind(id))
	v.add_child(b)
	return box

func _place(id: String) -> void:
	var f := UiBag.farm()
	close_requested.emit()
	if f and f.has_method("enter_build_mode"):
		f.enter_build_mode.call_deferred(id)
