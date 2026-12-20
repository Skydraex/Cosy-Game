class_name UiCraftingPanel
extends UiPanel
## Crafting / cooking: station tabs, recipe list (locked recipes greyed), ingredients have/need,
## Craft button -> Crafting.craft(recipe_id).

var _station := "workbench"
var _tabs := ButtonGroup.new()
var _list: VBoxContainer
var _detail: VBoxContainer
var _sel := ""
var _groups: Array = []      # v13 interiors hook: only these recipe groups (Forge = Smelting, Anvil = Tools)
var _fixed_title := ""
var _tab_row: Control

func _init() -> void:
	super()
	title = "Crafting"
	window_size = Vector2(1060, 640)

func _build() -> void:
	var tabs := UiStyle.hbox(8)
	_tab_row = tabs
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
	# v13 interiors hook: the smithy's Forge and Anvil open with a group filter and their own title
	var g = p_data.get("groups", [])
	_groups = (g as Array).duplicate() if g is Array else []
	_fixed_title = String(p_data.get("title", ""))
	if _tab_row: _tab_row.visible = _groups.is_empty()
	_sel = "" if not _groups.is_empty() else _sel
	super(p_data)

func refresh() -> void:
	if _list == null: return
	set_title(_fixed_title if _fixed_title != "" else ("Cooking" if _station == "cooking" else "Crafting"))
	for b in _tabs.get_buttons(): b.set_pressed_no_signal(b.get_meta("station") == _station)
	UiStyle.clear(_list)
	var rs := UiGp.recipes().filter(func(r): return String(r.get("station", "")) == _station)
	# v13: bars are smelted at the Forge and tools made at the Anvil in the smithy, not at a plain workbench
	var smithy: Array = Recipes.SMITHY_GROUPS if VillageInteriors.replaces_outdoor_stations() else []
	if not _groups.is_empty():
		rs = rs.filter(func(r): return String(r.get("group", "")) in _groups)
	elif _station == "workbench" and not smithy.is_empty():
		rs = rs.filter(func(r): return not (String(r.get("group", "")) in smithy))
	var first_seen := {}
	for r in rs:
		var gname0 := String(r.get("group", ""))
		if not first_seen.has(gname0): first_seen[gname0] = first_seen.size()
	first_seen["Tools"] = -1
	rs.sort_custom(func(a, b):
		var ga: int = first_seen.get(String(a.get("group", "")), 99)
		var gb: int = first_seen.get(String(b.get("group", "")), 99)
		if ga != gb: return ga < gb
		return int(a.get("level", 1)) < int(b.get("level", 1)))
	if rs.is_empty():
		var l := UiStyle.label("No recipes here yet.", 18, UiStyle.INK_SOFT, "text")
		_list.add_child(l)
		UiStyle.clear(_detail)
		return
	var group := ButtonGroup.new()
	var last_group := "~"
	for r in rs:
		var gname := String(r.get("group", ""))
		if gname != last_group and gname != "":
			last_group = gname
			var gl := UiStyle.label("Tool upgrades" if gname == "Tools" else gname, 17, UiStyle.WOOD, "head")
			_list.add_child(gl)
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
	if _locked(r):
		v.add_child(UiStyle.req_badge(_req_text(r), false, 13))
	else:
		var sl := UiStyle.label(sub, 14, UiStyle.LEAF_DARK if _can_make(r) else UiStyle.INK_SOFT, "text")
		sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(sl)
	b.pressed.connect(func():
		_sel = String(r.id)
		_show(r))
	return b

func _req_text(r: Dictionary) -> String:
	var skill := String(r.get("skill", "building"))
	return "Requires %s %d" % [Skills.SKILLS.get(skill, {}).get("name", skill.capitalize()), int(r.get("level", 1))]

## The tool this recipe upgrades from (an input that is itself a tool), or "".
func _upgrade_source(r: Dictionary) -> String:
	var inputs: Dictionary = r.get("inputs", {})
	for k in inputs:
		if String(ItemDB.get_item(k).get("category", "")) == "tool": return String(k)
	return ""

func _tier_card(id: String, caption: String) -> Control:
	var it := ItemDB.get_item(id)
	var c := UiStyle.vbox(2)
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	var ic := UiItemIcon.new(id)
	ic.custom_minimum_size = Vector2(86, 86)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	c.add_child(ic)
	var n := UiStyle.label(String(it.get("name", id)), 18, UiStyle.INK, "head")
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(n)
	var tn := String(it.get("tier_name", ""))
	var t := UiStyle.label("%s  •  Tier %d%s" % [caption, int(it.get("tier", 1)), (" " + tn) if tn != "" else ""], 14, UiStyle.INK_SOFT, "bold")
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(t)
	return c

func _show(r: Dictionary) -> void:
	UiStyle.clear(_detail)
	var out: Dictionary = r.get("output", {})
	var oid := String(out.get("item", r.id))
	var src := _upgrade_source(r)
	if src != "":
		_show_upgrade(r, src, oid)
		return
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

func _show_upgrade(r: Dictionary, src: String, oid: String) -> void:
	_detail.add_child(UiStyle.label("Tool upgrade", 24, UiStyle.INK, "head"))
	var strip := PanelContainer.new()
	strip.add_theme_stylebox_override("panel", UiStyle.box(Color("fff4d9"), 18, Color("efd59a"), 2, 0, 12))
	var h := UiStyle.hbox(18)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	strip.add_child(h)
	h.add_child(_tier_card(src, "Current"))
	var arrow := UiArrow.new()
	arrow.custom_minimum_size = Vector2(64, 40)
	arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(arrow)
	h.add_child(_tier_card(oid, "Next"))
	_detail.add_child(strip)
	var it := ItemDB.get_item(oid)
	var d := UiStyle.label(String(it.get("desc", "")), 16, UiStyle.INK_SOFT, "text")
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.add_child(d)
	var use_req := UiStyle.requirement(it)
	if not use_req.is_empty():
		var b := UiStyle.req_badge("Use: " + UiStyle.requirement_text(it), use_req.met, 14)
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_detail.add_child(b)
	_detail.add_child(UiStyle.label("Materials", 19, UiStyle.INK, "head"))
	var inputs: Dictionary = r.get("inputs", {})
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 10)
	flow.add_theme_constant_override("v_separation", 8)
	for k in inputs:
		if String(k) == src: continue
		flow.add_child(_mat_chip(String(k), int(inputs[k])))
	_detail.add_child(flow)
	_detail.add_child(UiStyle.expander())
	if _locked(r):
		var lb := UiStyle.req_badge("Craft: " + _req_text(r), false, 15)
		lb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_detail.add_child(lb)
	var btn := UiStyle.button("Upgrade!", "AccentButton")
	btn.disabled = not _can_make(r)
	if _locked(r): btn.text = "Locked"
	elif Inventory.count(src) < 1: btn.text = "Needs your %s" % ItemDB.display_name(src)
	btn.pressed.connect(func():
		if UiGp.craft(String(r.id)):
			UiStyle.sfx("craft")
			Events.toast.emit("Upgraded to %s!" % ItemDB.display_name(oid), "good")
		refresh())
	_detail.add_child(btn)

func _mat_chip(id: String, need: int) -> Control:
	var have := Inventory.count(id)
	var ok := have >= need
	var p := UiStyle.panel(UiStyle.box(Color("fffdf7"), 14, UiStyle.LEAF if ok else Color(UiStyle.BERRY, 0.7), 2, 0, 6))
	var h := UiStyle.hbox(6)
	p.add_child(h)
	var ic := UiItemIcon.new(id)
	ic.custom_minimum_size = Vector2(34, 34)
	h.add_child(ic)
	h.add_child(UiStyle.label(ItemDB.display_name(id), 16, UiStyle.INK, "body"))
	h.add_child(UiStyle.label("%d/%d" % [have, need], 16, UiStyle.LEAF_DARK if ok else UiStyle.BERRY_DARK, "bold"))
	return p
