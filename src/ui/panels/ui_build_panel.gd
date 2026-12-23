class_name UiBuildPanel
extends UiPanel

const HOUSING := "/root/Main/WorldRoot/Housing"
## Build catalogue (B): category tabs, grid of cards with model icon, cost and level lock.
## Choosing one closes the panel and calls Farm.enter_build_mode(id).

var _cat := "all"
var _cats: HFlowContainer
var _grid: GridContainer
var _hint: Label

func _init() -> void:
	super()
	title = "Build"
	window_size = Vector2(1120, 660)

func _build() -> void:
	_hint = UiStyle.label("", 16, UiStyle.INK_SOFT, "text")
	win.body.add_child(_hint)
	_cats = HFlowContainer.new()
	_cats.add_theme_constant_override("h_separation", 8)
	win.body.add_child(_cats)
	var inset := PanelContainer.new()
	inset.theme_type_variation = "InsetPanel"
	inset.size_flags_vertical = Control.SIZE_EXPAND_FILL
	win.body.add_child(inset)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(0, 440)
	inset.add_child(sc)
	_grid = GridContainer.new()
	_grid.columns = 5
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	sc.add_child(_grid)
	var foot := UiStyle.hbox(10)
	win.body.add_child(foot)
	foot.add_child(UiStyle.expander())
	var decor := UiStyle.button("Decor Storage", "WoodButton")   # Housing SPEC v24
	decor.pressed.connect(func():
		var h := hud()
		if h: h.open_panel("decor", {"from": "build"}))
	foot.add_child(decor)
	var move := UiStyle.button("Move / remove things", "WoodButton")
	move.pressed.connect(func(): _enter(""))
	foot.add_child(move)

func open(p_data: Dictionary) -> void:
	if p_data.has("tab"): _cat = String(p_data.tab)
	super(p_data)

func refresh() -> void:
	if _grid == null: return
	var entries := UiGp.catalogue()
	var f := UiBag.farm()
	var has_plot := f != null and f.has_method("my_plot_id") and int(f.my_plot_id()) >= 0
	_hint.text = "Pick something to build on your plot. Materials come from your bag." if has_plot \
		else "Go through the Home Gate first (west edge of the village): building happens on your home plot."
	UiStyle.clear(_cats)
	var cats := []
	for e in entries:
		if not e.get("category", "") in cats: cats.append(e.get("category", ""))
	var blueprints := _housing_catalogue()
	if blueprints.size() > 0 or get_node_or_null(HOUSING) != null:
		cats.append("housing")
	var g := ButtonGroup.new()
	for c in ["all"] + cats:
		var b := UiStyle.button("Everything" if c == "all" else UiStyle.CATEGORY_NAMES.get(c, String(c).capitalize()), "TabButton")
		b.toggle_mode = true
		b.button_group = g
		b.button_pressed = c == _cat
		b.pressed.connect(func():
			_cat = c
			refresh())
		_cats.add_child(b)
	UiStyle.clear(_grid)
	if _cat == "housing":
		_hint.text = "Attach a room blueprint to your house at a doorway. Buy blueprints at the market."
		if blueprints.is_empty():
			_grid.add_child(UiStyle.label("No room blueprints yet.", 18, UiStyle.INK_SOFT, "text"))
		for bp in blueprints:
			_grid.add_child(_blueprint_card(bp, has_plot))
		return
	if entries.is_empty():
		_grid.add_child(UiStyle.label("The build catalogue is empty.", 18, UiStyle.INK_SOFT, "text"))
		return
	for e in entries:
		if _cat != "all" and e.get("category", "") != _cat: continue
		_grid.add_child(_card(e, has_plot))

func _card(e: Dictionary, has_plot: bool) -> Control:
	var id := String(e.id)
	var lvl := int(e.get("level", 1))
	var locked := Skills.level("building") < lvl
	var from_bag := _owned(id)   # bag + Decor Storage (Housing, SPEC v24)
	var afford := true
	var cost: Dictionary = e.get("cost", {})
	for k in cost:
		if Inventory.count(k) < int(cost[k]): afford = false
	var b := Button.new()
	b.theme_type_variation = "RowButton"
	b.custom_minimum_size = Vector2(196, 226)
	b.disabled = locked or not has_plot
	b.tooltip_text = String(e.get("desc", e.get("name", id)))
	var v := UiStyle.vbox(4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	b.add_child(v)
	var ic := UiItemIcon.new(id)
	ic.custom_minimum_size = Vector2(96, 96)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ic.dim = locked
	v.add_child(ic)
	var n := UiStyle.label(String(e.get("name", id)), 18, UiStyle.INK if not locked else UiStyle.INK_SOFT, "head")
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.clip_text = true
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(n)
	if locked:
		var l := UiStyle.label("Building Lv %d" % lvl, 15, UiStyle.BERRY_DARK, "bold")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l)
	elif from_bag > 0:
		var l2 := UiStyle.label("%d owned" % from_bag, 15, UiStyle.LEAF_DARK, "bold")
		l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l2.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l2)
	# item_only placeables (chests, displays, soil…) are crafted or bought first: no payable cost here.
	var item_only := bool(e.get("item_only", false))
	if item_only:
		cost = {}
		afford = from_bag > 0
		if from_bag == 0 and not locked:
			var hint := "Craft or buy one first"
			if ResourceLoader.exists("res://src/farm/build_catalogue.gd"):
				var bc = load("res://src/farm/build_catalogue.gd")
				if bc and bc.has_method("need_item_text"): hint = String(bc.need_item_text(id))
			var hl := UiStyle.label(hint, 13, UiStyle.BERRY_DARK, "text")
			hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			hl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			v.add_child(hl)
	var costs := HFlowContainer.new()
	costs.alignment = FlowContainer.ALIGNMENT_CENTER
	costs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	costs.add_theme_constant_override("h_separation", 6)
	for k in cost:
		var chip := UiStyle.hbox(2)
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ci := UiItemIcon.new(String(k))
		ci.custom_minimum_size = Vector2(24, 24)
		chip.add_child(ci)
		var have_ok := Inventory.count(k) >= int(cost[k])
		var cl := UiStyle.label(str(int(cost[k])), 15, UiStyle.INK if have_ok else UiStyle.BERRY_DARK, "bold")
		cl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_child(cl)
		costs.add_child(chip)
	v.add_child(costs)
	if not afford and from_bag == 0 and not locked:
		b.modulate = Color(1, 1, 1, 0.85)
	b.pressed.connect(_enter.bind(id))
	return b

## Bag + Housing's Decor Storage (by path, like the rest of this panel's Farm calls).
func _owned(id: String) -> int:
	var bc = load("res://src/farm/build_catalogue.gd") if ResourceLoader.exists("res://src/farm/build_catalogue.gd") else null
	return int(bc.owned(id)) if bc and bc.has_method("owned") else Inventory.count(id)

func _enter(id: String) -> void:
	var f := UiBag.farm()
	close_requested.emit()
	if f and f.has_method("enter_build_mode"):
		f.enter_build_mode.call_deferred(id)

func _housing_catalogue() -> Array:
	var h := get_node_or_null(HOUSING)
	if h and h.has_method("catalogue"):
		var c = h.catalogue()
		if c is Array: return c
	return ItemDB.by_category("blueprint")

func _blueprint_card(it: Dictionary, has_plot: bool) -> Control:
	var id := String(it.id)
	var owned := Inventory.count(id)
	var b := Button.new()
	b.theme_type_variation = "RowButton"
	b.custom_minimum_size = Vector2(196, 226)
	b.tooltip_text = String(it.get("desc", it.get("name", id)))
	var hn := get_node_or_null(HOUSING)
	b.disabled = not has_plot or hn == null or not hn.has_method("enter_attach_mode")
	var v := UiStyle.vbox(4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	b.add_child(v)
	var ic := UiItemIcon.new(id)
	ic.custom_minimum_size = Vector2(96, 96)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ic)
	var n := UiStyle.label(String(it.get("name", id)), 18, UiStyle.INK, "head")
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.clip_text = true
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(n)
	var sub := ""
	if owned > 0: sub = "%d owned" % owned
	elif it.has("size"): sub = "%s room" % str(it.size)
	if int(it.get("price", 0)) > 0: sub += ("  •  " if sub != "" else "") + "%d coins" % int(it.price)
	var l := UiStyle.label(sub, 15, UiStyle.LEAF_DARK if owned > 0 else UiStyle.INK_SOFT, "bold")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(l)
	var cost: Dictionary = it.get("cost", {})
	if not cost.is_empty():
		var costs := HFlowContainer.new()
		costs.alignment = FlowContainer.ALIGNMENT_CENTER
		costs.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for k in cost:
			var chip := UiStyle.hbox(2)
			chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var ci := UiItemIcon.new(String(k))
			ci.custom_minimum_size = Vector2(24, 24)
			chip.add_child(ci)
			chip.add_child(UiStyle.label(str(int(cost[k])), 15, UiStyle.INK if Inventory.count(k) >= int(cost[k]) else UiStyle.BERRY_DARK, "bold"))
			costs.add_child(chip)
		v.add_child(costs)
	b.pressed.connect(func():
		var h := get_node_or_null(HOUSING)
		close_requested.emit()
		if h and h.has_method("enter_attach_mode"): h.enter_attach_mode.call_deferred(id))
	return b
