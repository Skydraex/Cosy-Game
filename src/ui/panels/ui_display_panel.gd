class_name UiDisplayPanel
extends UiPanel
## Collector display (bug jar / fish tank / gem case / curio shelf):
## Events.open_panel("display", {uid, plot_id, kind, types, owner, can_edit}).
## Left: what's on show (click to take back). Right: your bag, filtered to what this display accepts (click to show).

var _shown: GridContainer
var _bag: GridContainer
var _count: Label

func _init() -> void:
	super()
	title = "Display"
	window_size = Vector2(1080, 0)

func _uid() -> String:
	return String(data.get("uid", ""))

func _farm_call(m: String, args: Array = [], fallback = null):
	var f := UiBag.farm()
	if f and f.has_method(m): return f.callv(m, args)
	return fallback

func _build() -> void:
	_count = UiStyle.label("", 17, UiStyle.INK_SOFT, "text")
	win.body.add_child(_count)
	var h := UiStyle.hbox(22)
	win.body.add_child(h)
	var left := UiStyle.vbox(8)
	h.add_child(left)
	left.add_child(UiStyle.label("On display", 21, UiStyle.INK, "head"))
	var li := PanelContainer.new()
	li.add_theme_stylebox_override("panel", UiStyle.box(Color("f0dcb8"), 16, Color("dcc092"), 2, 0, 12))
	li.custom_minimum_size = Vector2(430, 300)
	left.add_child(li)
	_shown = GridContainer.new()
	_shown.columns = 5
	li.add_child(_shown)
	var right := UiStyle.vbox(8)
	h.add_child(right)
	right.add_child(UiStyle.label("From your bag", 21, UiStyle.INK, "head"))
	var ri := PanelContainer.new()
	ri.theme_type_variation = "InsetPanel"
	ri.custom_minimum_size = Vector2(500, 300)
	right.add_child(ri)
	_bag = GridContainer.new()
	_bag.columns = 6
	ri.add_child(_bag)
	win.body.add_child(UiStyle.label("Click an item to put it on show or take it back.", 15, UiStyle.INK_SOFT, "text"))
	Events.inventory_changed.connect(_changed)
	var f := UiBag.farm()
	if f and f.has_signal("display_changed"):
		f.display_changed.connect(func(uid: String):
			if uid == _uid(): _changed())

func _changed() -> void:
	if is_inside_tree(): refresh()

func refresh() -> void:
	if _shown == null: return
	var kind := String(data.get("kind", "curio"))
	set_title({"bug": "Bug Jar", "fish": "Fish Tank", "gem": "Gem Case", "curio": "Curio Shelf"}.get(kind, "Display"))
	var can_edit := bool(data.get("can_edit", true))
	UiStyle.clear(_shown)
	var shows = _farm_call("get_display", [_uid()], [])
	if not (shows is Array): shows = []
	for s in shows:
		var sl := UiSlot.new("display", -1, 76)
		sl.draggable = false
		sl.accepts_drop = false
		sl.set_item(String(s.id), int(s.qty))
		if can_edit:
			var id := String(s.id)
			sl.clicked.connect(func(_x: UiSlot, _b: int):
				_farm_call("display_take", [_uid(), id, -1])
				UiStyle.sfx("pickup"))
		_shown.add_child(sl)
	var types := int(_farm_call("display_types", [_uid()], int(data.get("types", 0))))
	_count.text = ("%d / %d kinds on show" % [shows.size(), types]) if types > 0 else "%d kinds on show" % shows.size()
	if shows.is_empty():
		_shown.add_child(UiStyle.label("Empty for now.", 17, UiStyle.INK_SOFT, "text"))
	UiStyle.clear(_bag)
	if not can_edit:
		_bag.add_child(UiStyle.label("Only the owner can change this display.", 17, UiStyle.INK_SOFT, "text"))
		return
	var display_id := String(data.get("display_id", data.get("id", "")))
	if display_id == "":
		var fb = _farm_call("_find_building", [_uid()], [])
		if fb is Array and fb.size() > 1 and fb[1] is Dictionary: display_id = String(fb[1].get("id", ""))
	var any := false
	for i in Inventory.SIZE:
		var d: Dictionary = Inventory.slots[i]
		if d.is_empty(): continue
		if not _accepts(display_id, kind, String(d.id)): continue
		any = true
		var sl2 := UiSlot.new("bag", i, 72)
		sl2.draggable = false
		sl2.accepts_drop = false
		sl2.set_item(String(d.id), int(d.qty))
		var idx := i
		sl2.clicked.connect(func(_x: UiSlot, _b: int):
			_farm_call("display_put", [_uid(), idx, 1])
			UiStyle.sfx("pickup"))
		_bag.add_child(sl2)
	if not any:
		_bag.add_child(UiStyle.label("Nothing in your bag fits here yet.", 17, UiStyle.INK_SOFT, "text"))

func _accepts(display_id: String, kind: String, item_id: String) -> bool:
	var f := UiBag.farm()
	if display_id != "" and f and f.has_method("display_accepts"):
		return bool(f.display_accepts(display_id, item_id))
	var cat := String(ItemDB.get_item(item_id).get("category", ""))
	match kind:
		"bug": return cat == "bug"
		"fish": return cat == "fish"
		"gem": return cat in ["ore", "gem"] or item_id.contains("crystal") or item_id.contains("gem")
	return cat in ["forage", "curio", "decor"]
