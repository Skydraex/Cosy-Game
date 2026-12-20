class_name UiInventoryPanel
extends UiPanel
## Bag: 36 slots (first row = hotbar). Drag & drop to move/merge, right-click to use/eat/equip,
## rich tooltips, sort button, coin display. Also accepts drops from an open chest.

var _slots: Array[UiSlot] = []
var _detail: VBoxContainer

func _init() -> void:
	super()
	title = "Bag"
	window_size = Vector2(1060, 0)

func _build() -> void:
	win.header_right.add_child(coins_pill())
	var h := UiStyle.hbox(22)
	win.body.add_child(h)
	var left := UiStyle.vbox(10)
	h.add_child(left)
	left.add_child(_section_label("Hotbar", "1 – 9"))
	var hot := GridContainer.new()
	hot.columns = 9
	left.add_child(hot)
	for i in Inventory.HOTBAR:
		hot.add_child(_make_slot(i, str(i + 1)))
	left.add_child(UiStyle.spacer(4))
	left.add_child(_section_label("Bag", ""))
	var inset := PanelContainer.new()
	inset.theme_type_variation = "InsetPanel"
	left.add_child(inset)
	var grid := GridContainer.new()
	grid.columns = 9
	inset.add_child(grid)
	for i in range(Inventory.HOTBAR, Inventory.SIZE):
		grid.add_child(_make_slot(i, ""))
	var foot := UiStyle.hbox(12)
	left.add_child(foot)
	var hint := UiStyle.label("Drag to move  •  Right-click to use, eat or equip", 16, UiStyle.INK_SOFT, "text")
	foot.add_child(hint)
	foot.add_child(UiStyle.expander())
	var sort := UiStyle.button("Sort bag", "WoodButton")
	sort.pressed.connect(func(): UiBag.sort())
	foot.add_child(sort)
	# detail card
	var card := PanelContainer.new()
	card.theme_type_variation = "CardPanel"
	card.custom_minimum_size = Vector2(250, 0)
	h.add_child(card)
	_detail = UiStyle.vbox(8)
	card.add_child(_detail)
	Events.inventory_changed.connect(refresh)
	Events.hotbar_selected.connect(func(_i, _id): refresh())

func _section_label(t: String, sub: String) -> HBoxContainer:
	var h := UiStyle.hbox(8)
	h.add_child(UiStyle.label(t, 21, UiStyle.INK, "head"))
	if sub != "": h.add_child(UiStyle.label(sub, 15, UiStyle.INK_SOFT, "text"))
	return h

func _make_slot(i: int, key: String) -> UiSlot:
	var s := UiSlot.new("bag", i, 78)
	s.hotkey = key
	s.clicked.connect(_on_click)
	s.dropped_on.connect(_on_drop)
	s.mouse_entered.connect(_show_detail.bind(i))
	s.focus_entered.connect(_show_detail.bind(i))
	_slots.append(s)
	return s

func refresh() -> void:
	if not is_inside_tree(): return
	for s in _slots:
		var d: Dictionary = Inventory.slots[s.index]
		s.set_item(String(d.get("id", "")), int(d.get("qty", 0)))
		s.selected = s.index == Inventory.selected
	_show_detail(Inventory.selected)

func _show_detail(i: int) -> void:
	if _detail == null: return
	UiStyle.clear(_detail)
	var d: Dictionary = Inventory.slots[i] if i >= 0 and i < Inventory.SIZE else {}
	if d.is_empty():
		var l := UiStyle.label("Hover an item to see\nwhat it is.", 17, UiStyle.INK_SOFT, "text")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.size_flags_vertical = Control.SIZE_EXPAND_FILL
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_detail.add_child(l)
		return
	var big := UiItemIcon.new(String(d.id))
	big.custom_minimum_size = Vector2(120, 120)
	big.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_detail.add_child(big)
	var tip := UiItemTooltip.make(String(d.id), int(d.qty), "bag")
	if tip:
		# the tooltip already has a small icon row; hide it in the big card
		tip.get_child(0).get_child(0).visible = false
		_detail.add_child(tip)

func _on_click(s: UiSlot, button: int) -> void:
	if button == MOUSE_BUTTON_RIGHT:
		if UiBag.use_slot(s.index):
			close_requested.emit()
		return
	if s.index < Inventory.HOTBAR:
		Inventory.select(s.index)
	_show_detail(s.index)

func _on_drop(s: UiSlot, from_source: String, from_index: int) -> void:
	if from_source == "bag":
		UiBag.move(from_index, s.index)
	elif from_source == "chest":
		var f := UiBag.farm()
		var uid := String(data.get("chest_uid", ""))
		if f and uid != "" and f.has_method("chest_take"):
			f.chest_take(uid, from_index, -1)
