class_name QuestLedgerPanel
extends UiPanel
## The Hearthlight Ledger (bundles). Left: the Ledger's pages (bundle groups, unlocked by the story).
## Right: the page's story, its restoration + reward, and a card per bundle with clickable baskets (slots).
## Click a basket to donate the accepted item you own most of (bag first, then personal storage);
## "Donate what I have" fills every basket it can. All progress is the local character's own (SPEC v9.1).

var mgr: QuestManager
var page := ""
var _pages := ButtonGroup.new()
var _left: VBoxContainer
var _right: VBoxContainer
var _tokens: Label
var _cyc := 0.0
var _cycle_icons: Array = []    # [UiItemIcon, accept Array]
var _cycle_i := 0
var _dirty := false

func _init() -> void:
	super()
	title = "Hearthlight Ledger"
	window_size = Vector2(1180, 700)

func _bundles() -> QuestBundles:
	if mgr == null or not is_instance_valid(mgr):
		var t := Engine.get_main_loop() as SceneTree
		mgr = t.get_first_node_in_group("quests") as QuestManager if t else null
	return mgr.bundles if mgr else null

func _build() -> void:
	var b := _bundles()
	var top := UiStyle.hbox(12)
	var intro := UiStyle.label(String(b.ledger.get("open_line", "")) if b else "", 17, UiStyle.INK_SOFT, "text")
	intro.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top.add_child(intro)
	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override("panel", UiStyle.box(Color("fff4e0"), 30, UiStyle.GOLD, 2, 0, 6))
	var ph := UiStyle.hbox(6)
	ph.add_child(QuestCheck.new("ember", 24))
	_tokens = UiStyle.label("0", 19, UiStyle.WOOD_DARK, "bold")
	ph.add_child(_tokens)
	pill.add_child(ph)
	pill.tooltip_text = "Hearth Tokens"
	top.add_child(pill)
	win.body.add_child(top)
	var row := UiStyle.hbox(16)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	win.body.add_child(row)
	var lp := PanelContainer.new()
	lp.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.CREAM_2, 18, Color("ead8b8"), 2, 0, 10))
	lp.custom_minimum_size = Vector2(270, 520)
	row.add_child(lp)
	_left = UiStyle.vbox(8)
	lp.add_child(_left)
	var rs := ScrollContainer.new()
	rs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(rs)
	_right = UiStyle.vbox(12)
	_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rs.add_child(_right)
	if b: b.bundles_changed.connect(_mark_dirty)
	Events.inventory_changed.connect(_mark_dirty)

func _mark_dirty() -> void:
	_dirty = true

func open(p_data: Dictionary) -> void:
	if p_data.has("group"): page = String(p_data.group)
	if _bundles() and mgr: mgr._audio("page_turn", "ui_click")
	super(p_data)

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	if _dirty:
		_dirty = false
		refresh()
	_cyc += delta
	if _cyc > 1.2:
		_cyc = 0.0
		_cycle_i += 1
		for e in _cycle_icons:
			if is_instance_valid(e[0]): e[0].item_id = String(e[1][_cycle_i % e[1].size()])

func refresh() -> void:
	var b := _bundles()
	if b == null or _left == null: return
	var data := b.get_bundles()
	var so := get_tree().get_first_node_in_group("social")
	var tk: int = int(so.tokens()) + int(b.state().get("owed", 0)) if so and so.has_method("tokens") else int(b.state().tokens)
	_tokens.text = str(tk)
	if page == "" or not data.any(func(g): return g.id == page):
		page = ""
		for g in data:
			if g.unlocked and not g.complete:
				page = g.id
				break
		if page == "" and not data.is_empty(): page = data[0].id
	UiStyle.clear(_left)
	_left.add_child(UiStyle.label("PAGES", 14, UiStyle.GOLD_DARK, "bold"))
	for g in data: _left.add_child(_page_button(g))
	_fill_page(data)

func _page_button(g: Dictionary) -> Button:
	var bt := Button.new()
	bt.toggle_mode = true
	bt.button_group = _pages
	bt.button_pressed = g.id == page
	bt.custom_minimum_size = Vector2(0, 64)
	bt.add_theme_stylebox_override("normal", UiStyle.box(Color("fffaf0"), 14, Color("ead8b8"), 2, 0, 8))
	bt.add_theme_stylebox_override("hover", UiStyle.box(Color("fffdf7"), 14, UiStyle.WOOD_LIGHT, 2, 0, 8))
	var pr := UiStyle.box(Color("fff4d6"), 14, UiStyle.GOLD, 3, 2, 8)
	bt.add_theme_stylebox_override("pressed", pr)
	bt.add_theme_stylebox_override("hover_pressed", pr)
	bt.add_theme_stylebox_override("focus", UiStyle.box(Color(0, 0, 0, 0), 14, UiStyle.SKY, 2, 0, 8))
	var gid: String = g.id
	bt.pressed.connect(func():
		page = gid
		refresh())
	var h := UiStyle.hbox(10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 12
	h.offset_right = -10
	bt.add_child(h)
	h.add_child(QuestCheck.new("done" if g.complete else ("bundle" if g.unlocked else "locked"), 26))
	var v := UiStyle.vbox(0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var t := UiStyle.label(g.name if g.unlocked else "A blank page", 17, UiStyle.INK if g.unlocked else UiStyle.INK_SOFT, "head")
	t.clip_text = true
	v.add_child(t)
	var sub := "Chapter %d" % g.chapter
	if g.unlocked: sub = "Restored!" if g.complete else "%d/%d bundles" % [g.progress.x, g.progress.y]
	v.add_child(UiStyle.label(sub, 14, UiStyle.LEAF_DARK if g.complete else UiStyle.INK_SOFT, "text"))
	return bt

func _fill_page(data: Array) -> void:
	UiStyle.clear(_right)
	_cycle_icons.clear()
	var g: Dictionary = {}
	for x in data:
		if x.id == page: g = x
	if g.is_empty(): return
	var b := _bundles()
	# header card
	var head := PanelContainer.new()
	head.add_theme_stylebox_override("panel", UiStyle.box(Color("fff7e6"), 18, UiStyle.GOLD.lightened(0.3), 2, 2, 16))
	var hv := UiStyle.vbox(6)
	head.add_child(hv)
	var hr := UiStyle.hbox(10)
	var tl := UiStyle.label(g.name if g.unlocked else "A blank page", 30, UiStyle.INK, "head")
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hr.add_child(tl)
	if g.unlocked:
		hr.add_child(UiStyle.label("%d/%d" % [g.progress.x, g.progress.y], 22, UiStyle.LEAF_DARK, "bold"))
	hv.add_child(hr)
	if not g.unlocked:
		var qt := String(g.unlock_quest)
		var qn: String = String(mgr.get_quest(qt).get("title", "")) if mgr and qt != "" else ""
		var msg := "The ink on this page hasn't appeared yet. Keep following the story"
		msg += (" (\"%s\")." % qn) if qn != "" else "."
		var l := UiStyle.label(msg, 18, UiStyle.INK_SOFT, "text")
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hv.add_child(l)
		_right.add_child(head)
		return
	var fl := UiStyle.label(QuestManager.fmt(g.flavour), 17, UiStyle.INK_SOFT, "text")
	fl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fl.custom_minimum_size.x = 560
	hv.add_child(fl)
	var rr := UiStyle.hbox(8)
	var rn: String = String(g.restores.get("name", ""))
	if rn != "":
		var tag := PanelContainer.new()
		tag.add_theme_stylebox_override("panel", UiStyle.box(Color("eef7fd") if not g.complete else Color("eef8e6"), 12, UiStyle.SKY.lightened(0.3), 2, 0, 6))
		tag.add_child(UiStyle.label(("Restored: " if g.complete else "Fill every bundle: ") + rn, 15, UiStyle.SKY_DARK if not g.complete else UiStyle.LEAF_DARK, "bold"))
		rr.add_child(tag)
	hv.add_child(rr)
	var gchips := QuestRewardChips.build(g.reward, mgr, false)
	if gchips.get_child_count() > 0:
		hv.add_child(gchips)
	_right.add_child(head)
	# bundle cards, two per row
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	_right.add_child(grid)
	for bd in g.bundles:
		grid.add_child(_bundle_card(bd, b))

func _bundle_card(bd: Dictionary, b: QuestBundles) -> Control:
	var p := PanelContainer.new()
	var done: bool = bd.complete
	p.add_theme_stylebox_override("panel", UiStyle.box(Color("fffbf2") if not done else Color("fbf6e2"), 18,
		UiStyle.GOLD if done else Color("ead8b8"), 3 if done else 2, 3, 14))
	p.custom_minimum_size = Vector2(410, 0)
	var v := UiStyle.vbox(6)
	p.add_child(v)
	var h := UiStyle.hbox(8)
	var nm := UiStyle.label(bd.name, 20, UiStyle.INK, "head")
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.clip_text = true
	h.add_child(nm)
	if done:
		var st := PanelContainer.new()
		st.add_theme_stylebox_override("panel", UiStyle.lip_box(UiStyle.GOLD, UiStyle.GOLD_DARK, 12, 3, 10, 2))
		st.rotation_degrees = -4
		var sl := UiStyle.label("Complete", 15, Color.WHITE, "bold")
		UiStyle.outlined(sl, UiStyle.GOLD_DARK, 4)
		st.add_child(sl)
		h.add_child(st)
	else:
		h.add_child(UiStyle.label("%d/%d" % [bd.filled, bd.required], 17, UiStyle.LEAF_DARK, "bold"))
	v.add_child(h)
	var sub := ""
	if bd.villager != "" and mgr: sub = "for %s" % mgr.npc_name(bd.villager)
	if bd.required < bd.slots.size(): sub += ("  ·  " if sub != "" else "") + "any %d of %d baskets" % [bd.required, bd.slots.size()]
	if sub != "": v.add_child(UiStyle.label(sub, 14, UiStyle.SKY_DARK, "bold"))
	if bd.flavour != "":
		var f := UiStyle.label(QuestManager.fmt(bd.flavour), 14, UiStyle.INK_SOFT, "text")
		f.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		f.custom_minimum_size.x = 370
		v.add_child(f)
	var slots := HFlowContainer.new()
	slots.add_theme_constant_override("h_separation", 8)
	slots.add_theme_constant_override("v_separation", 8)
	v.add_child(slots)
	var can_any := false
	for i in bd.slots.size():
		var s: Dictionary = bd.slots[i]
		var give := "" if (done or s.filled) else b.best_item_for(bd.id, i)
		if give != "": can_any = true
		slots.add_child(_slot_button(bd.id, i, s, give, done))
	var foot := UiStyle.hbox(8)
	var chips := QuestRewardChips.build(bd.reward, mgr, false)
	chips.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(chips)
	if not done:
		var btn := UiStyle.button("Donate what I have", "PrimaryButton")
		btn.add_theme_font_size_override("font_size", 16)
		btn.disabled = not can_any
		var bid: String = bd.id
		btn.pressed.connect(func(): b.donate_all(bid))
		foot.add_child(btn)
	v.add_child(foot)
	return p

func _slot_button(bid: String, i: int, s: Dictionary, give: String, bundle_done: bool) -> Control:
	var bt := Button.new()
	bt.custom_minimum_size = Vector2(76, 92)
	bt.focus_mode = Control.FOCUS_ALL
	var filled: bool = s.filled
	var bg := Color("eef8e6") if filled else (Color("fff4d6") if give != "" else UiStyle.CREAM_2)
	var border := UiStyle.LEAF if filled else (UiStyle.GOLD if give != "" else Color("e6d3b1"))
	bt.add_theme_stylebox_override("normal", UiStyle.box(bg, 14, border, 2, 0, 4))
	bt.add_theme_stylebox_override("hover", UiStyle.box(bg.lightened(0.3), 14, UiStyle.WOOD_LIGHT if give == "" else UiStyle.GOLD_DARK, 3, 0, 4))
	bt.add_theme_stylebox_override("pressed", UiStyle.box(bg.darkened(0.05), 14, UiStyle.GOLD_DARK, 3, 0, 4))
	bt.add_theme_stylebox_override("disabled", UiStyle.box(bg, 14, border, 2, 0, 4))
	bt.add_theme_stylebox_override("focus", UiStyle.box(Color(0, 0, 0, 0), 14, UiStyle.SKY, 2, 0, 4))
	var v := UiStyle.vbox(0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	bt.add_child(v)
	var shown := String(s.item) if String(s.item) != "" else (give if give != "" else String(s.accept[0]))
	var ic := UiItemIcon.new(shown)
	ic.custom_minimum_size = Vector2(46, 46)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ic.dim = not filled and give == "" and int(s.have) == 0
	v.add_child(ic)
	if String(s.item) == "" and give == "" and (s.accept as Array).size() > 1:
		_cycle_icons.append([ic, s.accept])
	var q := UiStyle.label("%d/%d" % [mini(int(s.have), int(s.qty)), int(s.qty)], 15, UiStyle.LEAF_DARK if filled else UiStyle.INK, "bold")
	q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(q)
	if filled:
		var ck := QuestCheck.new("done", 20)
		ck.position = Vector2(52, 4)
		bt.add_child(ck)
	# tooltip: accepted items + what you own
	var lines: Array = []
	for a in s.accept:
		lines.append("%s  (you have %d)" % [ItemDB.display_name(a) if ItemDB.has(a) else String(a).capitalize(), _bundles().owned(a)])
	var head := "Any one of:\n" if (s.accept as Array).size() > 1 else ""
	bt.tooltip_text = head + "\n".join(lines) + ("\nClick to donate." if give != "" else "")
	bt.disabled = filled or bundle_done or give == ""
	if give != "":
		bt.pressed.connect(func(): _bundles().donate(bid, i, give))
	return bt
