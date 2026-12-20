class_name UiShopPanel
extends UiPanel
## Market stall: Buy tab (ItemDB.shop_stock() by category) and Sell tab (your bag), with a quantity
## picker and running total. Uses Shop.buy / Shop.sell_slot / Shop.sell_price via UiGp.

var _mode := "buy"
var _cat := "all"
var _tabs := ButtonGroup.new()
var _cats_row: HFlowContainer
var _grid: GridContainer
var _detail: VBoxContainer
var _sel_id := ""
var _sel_slot := -1
var _qty := 1
var _qty_label: Label
var _total_label: Label
var _action_btn: Button

func _init() -> void:
	super()
	title = "Market"
	window_size = Vector2(1120, 640)

func _build() -> void:
	win.header_right.add_child(coins_pill())
	var tabs := UiStyle.hbox(8)
	win.body.add_child(tabs)
	for t in [["buy", "Buy"], ["sell", "Sell"]]:
		var b := UiStyle.button(t[1], "TabButton", 120)
		b.toggle_mode = true
		b.button_group = _tabs
		b.set_meta("mode", t[0])
		b.pressed.connect(_set_mode.bind(t[0]))
		tabs.add_child(b)
	_cats_row = HFlowContainer.new()
	_cats_row.add_theme_constant_override("h_separation", 8)
	win.body.add_child(_cats_row)
	var h := UiStyle.hbox(18)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	win.body.add_child(h)
	var inset := PanelContainer.new()
	inset.theme_type_variation = "InsetPanel"
	inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(inset)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(0, 420)
	inset.add_child(sc)
	_grid = GridContainer.new()
	_grid.columns = 7
	sc.add_child(_grid)
	var card := PanelContainer.new()
	card.theme_type_variation = "CardPanel"
	card.custom_minimum_size = Vector2(320, 0)
	h.add_child(card)
	_detail = UiStyle.vbox(10)
	card.add_child(_detail)
	Events.inventory_changed.connect(_on_inv)
	Events.coins_changed.connect(_on_coins)

func _on_inv() -> void:
	if _mode == "sell" and is_inside_tree(): refresh()

func _on_coins(_c: int) -> void:
	if is_inside_tree(): _update_total()

func open(p_data: Dictionary) -> void:
	_mode = String(p_data.get("tab", "buy"))
	super(p_data)

func _set_mode(m: String) -> void:
	_mode = m
	_cat = "all"
	_sel_id = ""
	_sel_slot = -1
	refresh()

func refresh() -> void:
	if _grid == null: return
	for b in _tabs.get_buttons(): b.set_pressed_no_signal(b.get_meta("mode") == _mode)
	_build_cats()
	UiStyle.clear(_grid)
	if _mode == "buy":
		var stock := ItemDB.shop_stock()
		stock.sort_custom(func(a, b):
			if a.category != b.category: return String(a.category) < String(b.category)
			return int(a.buy) < int(b.buy))
		for it in stock:
			if _cat != "all" and it.category != _cat: continue
			var s := UiSlot.new("shop", -1, 92)
			s.draggable = false
			s.accepts_drop = false
			s.set_item(String(it.id), 1)
			s.show_price = UiGp.buy_price(String(it.id))
			var req := UiStyle.requirement(it)
			s.locked = _shop_locked(String(it.id)) if UiGp.has("shop", "is_locked") else (not req.is_empty() and not req.met)
			s.dim = s.locked
			s.set_item(String(it.id), 1)
			s.selected = String(it.id) == _sel_id
			s.clicked.connect(func(sl: UiSlot, _b: int): _select_buy(sl.item_id))
			_grid.add_child(s)
		if _sel_id == "" and _grid.get_child_count() > 0:
			_select_buy((_grid.get_child(0) as UiSlot).item_id)
		elif _sel_id != "":
			_select_buy(_sel_id)
	else:
		var any := false
		for i in Inventory.SIZE:
			var d: Dictionary = Inventory.slots[i]
			if d.is_empty(): continue
			var price := UiGp.sell_price(String(d.id))
			if price <= 0: continue
			if _cat != "all" and ItemDB.get_item(d.id).get("category", "") != _cat: continue
			any = true
			var s := UiSlot.new("shop", i, 92)
			s.draggable = false
			s.accepts_drop = false
			s.set_item(String(d.id), int(d.qty))
			s.show_price = price
			s.selected = i == _sel_slot
			s.clicked.connect(func(sl: UiSlot, _b: int): _select_sell(sl.index))
			_grid.add_child(s)
		if not any:
			_sel_slot = -1
			_empty_detail("Nothing to sell yet.\nGather, farm, fish and cook — then come back!")
		elif _sel_slot < 0 or Inventory.slots[_sel_slot].is_empty():
			_select_sell(_first_sell_slot())
		else:
			_select_sell(_sel_slot)

func _shop_locked(id: String) -> bool:
	return bool(UiGp.call_static("shop", "is_locked", [id]))

func _first_sell_slot() -> int:
	for c in _grid.get_children():
		if c is UiSlot and not c.is_queued_for_deletion(): return c.index
	return -1

func _build_cats() -> void:
	UiStyle.clear(_cats_row)
	var cats := []
	if _mode == "buy":
		for it in ItemDB.shop_stock():
			if not it.category in cats: cats.append(it.category)
	else:
		for d in Inventory.slots:
			if d.is_empty(): continue
			var cat = ItemDB.get_item(d.id).get("category", "")
			if UiGp.sell_price(String(d.id)) > 0 and not cat in cats: cats.append(cat)
	var pref := ["seed", "soil", "tool", "bait", "blueprint", "furniture", "building", "decor"]
	cats.sort_custom(func(a, b):
		var ia := pref.find(a)
		var ib := pref.find(b)
		if ia == -1: ia = 99
		if ib == -1: ib = 99
		if ia != ib: return ia < ib
		return String(a) < String(b))
	var g := ButtonGroup.new()
	for c in ["all"] + cats:
		var b := UiStyle.button("All" if c == "all" else UiStyle.CATEGORY_NAMES.get(c, String(c).capitalize()), "TabButton")
		b.toggle_mode = true
		b.button_group = g
		b.button_pressed = c == _cat
		b.add_theme_font_size_override("font_size", 16)
		b.pressed.connect(func():
			_cat = c
			_sel_id = ""
			_sel_slot = -1
			refresh())
		_cats_row.add_child(b)

func _empty_detail(text: String) -> void:
	UiStyle.clear(_detail)
	var l := UiStyle.label(text, 17, UiStyle.INK_SOFT, "text")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_vertical = Control.SIZE_EXPAND_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_detail.add_child(l)
	_action_btn = null

func _highlight() -> void:
	for c in _grid.get_children():
		if c is UiSlot:
			c.selected = (c.item_id == _sel_id) if _mode == "buy" else (c.index == _sel_slot)

func _select_buy(id: String) -> void:
	_sel_id = id
	_qty = 1
	_highlight()
	_detail_for(id, "Buy")

func _select_sell(slot: int) -> void:
	_sel_slot = slot
	if slot < 0:
		_empty_detail("Pick something to sell.")
		return
	_sel_id = String(Inventory.slots[slot].id)
	_qty = 1
	_highlight()
	_detail_for(_sel_id, "Sell")

func _detail_for(id: String, verb: String) -> void:
	UiStyle.clear(_detail)
	var big := UiItemIcon.new(id)
	big.custom_minimum_size = Vector2(110, 110)
	big.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_detail.add_child(big)
	var it := ItemDB.get_item(id)
	var name := UiStyle.label(String(it.get("name", id)), 26, UiStyle.INK, "head")
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_detail.add_child(name)
	var desc := UiStyle.label(String(it.get("desc", "")), 16, UiStyle.INK_SOFT, "text")
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.custom_minimum_size.x = 280
	_detail.add_child(desc)
	var owned := UiStyle.label("You have %d" % Inventory.count(id), 15, UiStyle.INK_SOFT, "bold")
	owned.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_detail.add_child(owned)
	var req := UiStyle.requirement(it)
	if not req.is_empty():
		var badge := UiStyle.req_badge(UiStyle.requirement_text(it), req.met, 15)
		badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_detail.add_child(badge)
	_detail.add_child(UiStyle.expander())
	# quantity picker
	var q := UiStyle.hbox(8)
	q.alignment = BoxContainer.ALIGNMENT_CENTER
	var minus := UiStyle.button("–", "", 52)
	minus.pressed.connect(func(): _set_qty(_qty - 1))
	_qty_label = UiStyle.label("1", 26, UiStyle.INK, "bold")
	_qty_label.custom_minimum_size.x = 60
	_qty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var plus := UiStyle.button("+", "", 52)
	plus.pressed.connect(func(): _set_qty(_qty + 1))
	var mx := UiStyle.button("Max", "WoodButton")
	mx.pressed.connect(func(): _set_qty(_max_qty()))
	for c in [minus, _qty_label, plus, mx]: q.add_child(c)
	_detail.add_child(q)
	_total_label = UiStyle.label("", 19, UiStyle.WOOD_DARK, "bold")
	_total_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_detail.add_child(_total_label)
	_action_btn = UiStyle.button(verb, "PrimaryButton" if verb == "Buy" else "AccentButton")
	_action_btn.pressed.connect(_do_action)
	_detail.add_child(_action_btn)
	_update_total()

func _max_qty() -> int:
	if _mode == "buy":
		var p := UiGp.buy_price(_sel_id)
		var stack := int(ItemDB.get_item(_sel_id).get("stack", 99))
		return clampi(Inventory.coins / maxi(p, 1), 1, stack)
	if _sel_slot >= 0 and not Inventory.slots[_sel_slot].is_empty():
		return int(Inventory.slots[_sel_slot].qty)
	return 1

func _set_qty(n: int) -> void:
	_qty = clampi(n, 1, maxi(1, _max_qty()))
	_update_total()

func _update_total() -> void:
	if _total_label == null or not is_instance_valid(_total_label) or _sel_id == "": return
	_qty_label.text = str(_qty)
	if _mode == "buy":
		var cost := UiGp.buy_price(_sel_id) * _qty
		_total_label.text = "Total: %s coins" % UiStyle.format_num(cost)
		var ok := cost <= Inventory.coins
		var req := UiStyle.requirement(ItemDB.get_item(_sel_id))
		var gated: bool = not req.is_empty() and not req.met and ItemDB.get_item(_sel_id).get("category", "") == "seed"
		if UiGp.has("shop", "is_locked"): gated = _shop_locked(_sel_id)
		_total_label.add_theme_color_override("font_color", UiStyle.WOOD_DARK if ok else UiStyle.BERRY_DARK)
		if _action_btn and is_instance_valid(_action_btn):
			_action_btn.disabled = not ok or gated
			var why := UiStyle.requirement_text(ItemDB.get_item(_sel_id))
			if gated and UiGp.has("shop", "lock_reason"): why = "Requires " + String(UiGp.call_static("shop", "lock_reason", [_sel_id]))
			_action_btn.text = why if gated else ("Buy" if ok else "Not enough coins")
	else:
		_total_label.text = "You get: %s coins" % UiStyle.format_num(UiGp.sell_price(_sel_id) * _qty)

func _do_action() -> void:
	if _mode == "buy":
		if UiGp.buy(_sel_id, _qty):
			UiStyle.sfx("coin")
			Events.toast.emit("Bought %d %s" % [_qty, ItemDB.display_name(_sel_id)], "good")
		else:
			Events.toast.emit("Couldn't buy that.", "warn")
		_detail_for(_sel_id, "Buy")
	else:
		var id := _sel_id
		var n := _qty
		if UiItemIcon.bundle_needed(id):
			var bn := UiItemIcon.bundle_names(id)
			var dlg = UiDialog.open(self, "Needed for a bundle", "%s is still needed for %s.\nSell anyway?" % [ItemDB.display_name(id), (", ".join(bn) if bn.size() > 0 else "a bundle")],
				[["Sell anyway", "DangerButton"], ["Keep it", "PrimaryButton"]])
			dlg.cancel_index = 1
			var choice = await dlg.chosen
			if not is_inside_tree(): return
			if not _sell_confirmed(choice): return
			if _sel_slot < 0 or Inventory.slots[_sel_slot].is_empty() or String(Inventory.slots[_sel_slot].id) != id: return
			n = mini(n, int(Inventory.slots[_sel_slot].qty))
		var earned := UiGp.sell_price(id) * n
		if UiGp.sell_slot(_sel_slot, n):
			UiStyle.sfx("coin")
			Events.toast.emit("Sold %d %s for %d coins" % [n, ItemDB.display_name(id), earned], "good")
		refresh()

## Button 0 of the bundle confirm is "Sell anyway".
func _sell_confirmed(choice) -> bool:
	return (choice is int and choice == 0) or (choice is String and choice.to_lower().begins_with("sell"))
