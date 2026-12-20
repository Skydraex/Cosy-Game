class_name UiCraftingPanel
extends UiPanel
## Crafting / cooking: station tabs, recipe list (locked recipes greyed), ingredients have/need,
## Craft button -> Crafting.craft(recipe_id).

var _station := "workbench"
var _tabs := ButtonGroup.new()
var _list: VBoxContainer
var _detail: VBoxContainer
var _sel := ""

func _init() -> void:
	super()
	title = "Crafting"
	window_size = Vector2(1060, 640)

func _build() -> void:
	var tabs := UiStyle.hbox(8)
	win.body.add_child(tabs)
	for t in [["workbench", "Workbench"], ["cooking", "Cooking"]]:
		var b := UiStyle.button(t[1], "TabButton", 150)
		b.toggle_mode = true
		b.button_group = _tabs
		b.set_meta("station", t[0])
		b.pressed.connect(func():
			_station = t[0]
			_sel = ""
			refresh())
		tabs.add_child(b)
	var h := UiStyle.hbox(18)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	win.body.add_child(h)
	var inset := PanelContainer.new()
	inset.theme_type_variation = "InsetPanel"
	inset.custom_minimum_size = Vector2(430, 460)
	h.add_child(inset)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	inset.add_child(sc)
	_list = UiStyle.vbox(8)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_list)
	var card := PanelContainer.new()
	card.theme_type_variation = "CardPanel"
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(card)
	_detail = UiStyle.vbox(10)
	card.add_child(_detail)
	Events.inventory_changed.connect(_on_inv)

func _on_inv() -> void:
	if is_inside_tree(): refresh()

func open(p_data: Dictionary) -> void:
	var st := String(p_data.get("station", ""))
	if st != "" and st != _station:
		_station = st
		_sel = ""
	super(p_data)

func refresh() -> void:
	if _list == null: return
	set_title("Cooking" if _station == "cooking" else "Crafting")
	for b in _tabs.get_buttons(): b.set_pressed_no_signal(b.get_meta("station") == _station)
	UiStyle.clear(_list)
	var rs := UiGp.recipes().filter(func(r): return String(r.get("station", "")) == _station)
	rs.sort_custom(func(a, b): return int(a.get("level", 1)) < int(b.get("level", 1)))
	if rs.is_empty():
		var l := UiStyle.label("No recipes here yet.", 18, UiStyle.INK_SOFT, "text")
		_list.add_child(l)
		UiStyle.clear(_detail)
		return
	var group := ButtonGroup.new()
	for r in rs:
		_list.add_child(_row(r, group))
	if _sel == "" or rs.filter(func(r): return r.id == _sel).is_empty():
		_sel = String(rs[0].id)
	for b in _list.get_children():
		if b is Button: b.set_pressed_no_signal(b.get_meta("rid") == _sel)
	_show(rs.filter(func(r): return r.id == _sel)[0])

func _locked(r: Dictionary) -> bool:
	return Skills.level(String(r.get("skill", "cooking"))) < int(r.get("level", 1))

func _can_make(r: Dictionary) -> bool:
	if _locked(r): return false
	var inputs: Dictionary = r.get("inputs", {})
	for k in inputs:
		if Inventory.count(k) < int(inputs[k]): return false
	return true

func _row(r: Dictionary, group: ButtonGroup) -> Button:
	var out: Dictionary = r.get("output", {})
	var oid := String(out.get("item", r.id))
	var b := Button.new()
	b.theme_type_variation = "RowButton"
	b.toggle_mode = true
	b.button_group = group
	b.custom_minimum_size = Vector2(0, 66)
	b.set_meta("rid", r.id)
	var h := UiStyle.hbox(12)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	h.offset_left = 12
	b.add_child(h)
	var ic := UiItemIcon.new(oid)
	ic.custom_minimum_size = Vector2(50, 50)
	ic.dim = _locked(r)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ic)
	var v := UiStyle.vbox(0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var nm := ItemDB.display_name(oid)
	if int(out.get("qty", 1)) > 1: nm += "  x%d" % int(out.qty)
	var nl := UiStyle.label(nm, 19, UiStyle.INK if not _locked(r) else UiStyle.INK_SOFT, "head")
	nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(nl)
	var sub := ""
	if _locked(r):
		sub = "Needs %s level %d" % [Skills.SKILLS.get(String(r.get("skill", "")), {}).get("name", "skill"), int(r.get("level", 1))]
	elif _can_make(r):
		sub = "Ready to make!"
	else:
		sub = "Missing ingredients"
	var sl := UiStyle.label(sub, 14, UiStyle.LEAF_DARK if _can_make(r) else UiStyle.INK_SOFT, "text")
	sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(sl)
	b.pressed.connect(func():
		_sel = String(r.id)
		_show(r))
	return b

func _show(r: Dictionary) -> void:
	UiStyle.clear(_detail)
	var out: Dictionary = r.get("output", {})
	var oid := String(out.get("item", r.id))
	var top := UiStyle.hbox(16)
	var big := UiItemIcon.new(oid)
	big.custom_minimum_size = Vector2(100, 100)
	top.add_child(big)
	var tv := UiStyle.vbox(2)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_child(UiStyle.label(ItemDB.display_name(oid) + ("  x%d" % int(out.qty) if int(out.get("qty", 1)) > 1 else ""), 26, UiStyle.INK, "head"))
	var d := UiStyle.label(String(ItemDB.get_item(oid).get("desc", "")), 16, UiStyle.INK_SOFT, "text")
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tv.add_child(d)
	top.add_child(tv)
	_detail.add_child(top)
	_detail.add_child(HSeparator.new())
	_detail.add_child(UiStyle.label("Ingredients", 20, UiStyle.INK, "head"))
	var inputs: Dictionary = r.get("inputs", {})
	for k in inputs:
		var need := int(inputs[k])
		var have := Inventory.count(k)
		var row := UiStyle.hbox(12)
		var ic := UiItemIcon.new(String(k))
		ic.custom_minimum_size = Vector2(40, 40)
		row.add_child(ic)
		var nl := UiStyle.label(ItemDB.display_name(k), 18, UiStyle.INK, "body")
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(nl)
		var ok := have >= need
		var cnt := UiStyle.label("%d / %d" % [have, need], 18, UiStyle.LEAF_DARK if ok else UiStyle.BERRY_DARK, "bold")
		row.add_child(cnt)
		_detail.add_child(row)
	_detail.add_child(UiStyle.expander())
	var skill := String(r.get("skill", "cooking"))
	var info := UiStyle.label("+%d %s XP  •  Requires level %d" % [int(r.get("xp", 0)), Skills.SKILLS.get(skill, {}).get("name", skill), int(r.get("level", 1))], 16, UiStyle.INK_SOFT, "bold")
	_detail.add_child(info)
	var btn := UiStyle.button("Cook" if _station == "cooking" else "Craft", "PrimaryButton")
	btn.disabled = not _can_make(r)
	if _locked(r): btn.text = "Locked"
	btn.pressed.connect(func():
		if UiGp.craft(String(r.id)):
			UiStyle.sfx("craft")
		refresh())
	_detail.add_child(btn)
