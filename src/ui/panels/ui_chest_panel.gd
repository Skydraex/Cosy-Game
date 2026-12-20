class_name UiChestPanel
extends UiPanel
## Storage chest: chest slots on the left, your bag on the right. Click to move a whole stack across,
## or drag & drop. Uses Farm.get_chest / chest_put / chest_take (host-authoritative).

var _chest_slots: Array[UiSlot] = []
var _bag_slots: Array[UiSlot] = []
var _chest_grid: GridContainer
var _bag_grid: GridContainer
var _note: Label

func _init() -> void:
	super()
	title = "Chest"
	window_size = Vector2(1180, 0)

func _uid() -> String:
	return String(data.get("chest_uid", ""))

func _build() -> void:
	var h := UiStyle.hbox(22)
	win.body.add_child(h)
	var left := UiStyle.vbox(10)
	h.add_child(left)
	left.add_child(UiStyle.label("Chest", 21, UiStyle.INK, "head"))
	var ci := PanelContainer.new()
	ci.add_theme_stylebox_override("panel", UiStyle.box(Color("f0dcb8"), 16, Color("dcc092"), 2, 0, 12))
	left.add_child(ci)
	_chest_grid = GridContainer.new()
	_chest_grid.columns = 6
	ci.add_child(_chest_grid)
	var right := UiStyle.vbox(10)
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
	_note = UiStyle.label("Click an item to move the whole stack across  •  Drag for precise placement", 16, UiStyle.INK_SOFT, "text")
	win.body.add_child(_note)
	Events.inventory_changed.connect(_on_changed)
	var f := UiBag.farm()
	if f and f.has_signal("chest_changed"):
		f.chest_changed.connect(_on_chest_changed)
	if f and f.has_signal("storage_changed"):
		f.storage_changed.connect(_on_changed)

func _on_chest_changed(uid: String) -> void:
	if uid == "" or uid == _uid(): _on_changed()

func _on_changed() -> void:
	if is_inside_tree(): refresh()

func refresh() -> void:
	if _chest_grid == null: return
	var f := UiBag.farm()
	var store: Array = []
	if f and f.has_method("get_chest") and _uid() != "":
		store = f.get_chest(_uid())
	if store.is_empty():
		for i in 18: store.append({})
	while _chest_slots.size() < store.size():
		var s := UiSlot.new("chest", _chest_slots.size(), 76)
		s.clicked.connect(_on_chest_click)
		s.dropped_on.connect(_on_drop)
		_chest_slots.append(s)
		_chest_grid.add_child(s)
	for i in _chest_slots.size():
		var d: Dictionary = store[i] if i < store.size() else {}
		_chest_slots[i].set_item(String(d.get("id", "")), int(d.get("qty", 0)))
	for s in _bag_slots:
		var d2: Dictionary = Inventory.slots[s.index]
		s.set_item(String(d2.get("id", "")), int(d2.get("qty", 0)))

func _on_bag_click(s: UiSlot, button: int) -> void:
	if s.item_id == "": return
	_put(s.index, -1 if button == MOUSE_BUTTON_LEFT else 1)

func _on_chest_click(s: UiSlot, button: int) -> void:
	if s.item_id == "": return
	_take(s.index, -1 if button == MOUSE_BUTTON_LEFT else 1)

func _on_drop(target: UiSlot, from_source: String, from_index: int) -> void:
	if target.source == "chest" and from_source == "bag":
		_put(from_index, -1)
	elif target.source == "bag" and from_source == "chest":
		_take(from_index, -1)
	elif target.source == "bag" and from_source == "bag":
		UiBag.move(from_index, target.index)

func _put(inv_slot: int, qty: int) -> void:
	var f := UiBag.farm()
	if f and f.has_method("chest_put"):
		f.chest_put(_uid(), inv_slot, qty)
		UiStyle.sfx("pickup")

func _take(chest_slot: int, qty: int) -> void:
	var f := UiBag.farm()
	if f and f.has_method("chest_take"):
		f.chest_take(_uid(), chest_slot, qty)
		UiStyle.sfx("pickup")
