class_name QuestJournalPanel
extends UiPanel
const SeasonCalendar = preload("res://src/events/season_calendar.gd")   # SPEC v17 dates
## The quest journal (J). Tabs: Main (chapters with painted headers), Side, Completed.
## Left: quest list. Right: chapter art, story blurb, objective checklist, rewards, Track button.
## Co-op: friends' chapter progress is listed under the Main tab (nothing more).

var mgr: QuestManager
var tab := "main"
var selected := ""
var _tabs := ButtonGroup.new()
var _tab_buttons := {}
var _list: VBoxContainer
var _detail: VBoxContainer
var _summary: Label
var _entry_group := ButtonGroup.new()

func _init() -> void:
	super()
	title = "Journal"
	window_size = Vector2(1100, 690)

func _manager() -> QuestManager:
	if mgr and is_instance_valid(mgr): return mgr
	var t := Engine.get_main_loop() as SceneTree
	mgr = t.get_first_node_in_group("quests") as QuestManager if t else null
	return mgr

func _build() -> void:
	var top := UiStyle.hbox(8)
	for t in [["main", "Main story"], ["side", "Side quests"], ["done", "Completed"]]:
		var b := UiStyle.button(t[1], "TabButton", 150)
		b.toggle_mode = true
		b.button_group = _tabs
		b.button_pressed = t[0] == tab
		b.pressed.connect(_set_tab.bind(t[0]))
		_tab_buttons[t[0]] = b
		top.add_child(b)
	top.add_child(UiStyle.expander())
	_summary = UiStyle.label("", 18, UiStyle.INK_SOFT, "bold")
	_summary.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(_summary)
	win.body.add_child(top)
	var row := UiStyle.hbox(16)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	win.body.add_child(row)
	# left list
	var lp := PanelContainer.new()
	lp.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.CREAM_2, 18, Color("ead8b8"), 2, 0, 10))
	lp.custom_minimum_size = Vector2(350, 500)
	row.add_child(lp)
	var ls := ScrollContainer.new()
	ls.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lp.add_child(ls)
	_list = UiStyle.vbox(6)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ls.add_child(_list)
	# right detail
	var rs := ScrollContainer.new()
	rs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(rs)
	_detail = UiStyle.vbox(12)
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rs.add_child(_detail)
	var m := _manager()
	if m:
		m.changed.connect(_on_changed)
		m.coop_changed.connect(_on_changed)

func open(p_data: Dictionary) -> void:
	if p_data.has("tab"): tab = String(p_data.tab)
	if p_data.has("quest"): selected = String(p_data.quest)
	elif _manager() and selected == "": selected = mgr.tracked_id()
	if _tab_buttons.has(tab): _tab_buttons[tab].button_pressed = true
	if _manager(): mgr._audio("page_turn", "ui_click")
	super(p_data)

func _on_changed() -> void:
	if is_inside_tree() and visible: refresh()

func _set_tab(t: String) -> void:
	tab = t
	selected = ""
	refresh()

func refresh() -> void:
	var m := _manager()
	if m == null or _list == null: return
	UiStyle.clear(_list)
	var ids := _ids_for_tab()
	if selected == "" or not selected in ids:
		selected = ""
		for id in ids:
			if m.is_active(id) or tab == "done":
				selected = id
				break
		if selected == "" and not ids.is_empty(): selected = ids[0]
	match tab:
		"main": _fill_main()
		"side": _fill_side()
		_: _fill_done()
	var ch := m.current_chapter()
	var cp := m.chapter_progress(ch)
	_summary.text = "Chapter %d  ·  %d/%d done" % [ch, cp.x, cp.y]
	_fill_detail()

func _ids_for_tab() -> Array:
	var m := mgr
	match tab:
		"main": return m.db.order.filter(func(id): return m.db.quests[id].kind == "main" and (m.is_active(id) or m.is_done(id)))
		"side": return m.db.order.filter(func(id): return m.db.quests[id].kind != "main" and (m.is_active(id) or m.is_available(id)))
		_:
			var d := m.done_ids()
			d.sort_custom(func(a, b): return int(m.state().done[a]) > int(m.state().done[b]))
			return d

# ------------------------------------------------------------------ list
func _fill_main() -> void:
	var m := mgr
	for c in m.db.chapter_numbers():
		var ch := int(c)
		if m.db.main_quests_in(ch).is_empty(): continue
		var unlocked := m.chapter_unlocked(ch)
		var cp := m.chapter_progress(ch)
		var info := m.db.chapter_info(ch)
		var head := UiStyle.hbox(6)
		var hl := UiStyle.label("CHAPTER %d" % ch, 14, UiStyle.GOLD_DARK if unlocked else UiStyle.INK_SOFT, "bold")
		head.add_child(hl)
		var tl := UiStyle.label(info.title if unlocked else "???", 17, UiStyle.INK if unlocked else UiStyle.INK_SOFT, "head")
		tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tl.clip_text = true
		head.add_child(tl)
		if unlocked: head.add_child(UiStyle.label("%d/%d" % [cp.x, cp.y], 15, UiStyle.LEAF_DARK, "bold"))
		_list.add_child(UiStyle.spacer(2))
		_list.add_child(head)
		if not unlocked:
			var l := UiStyle.label("Finish Chapter %d to unlock." % (ch - 1), 15, Color(UiStyle.INK_SOFT, 0.8), "text")
			_list.add_child(l)
			continue
		var shown := 0
		for id in m.db.main_quests_in(ch):
			if m.is_active(id) or m.is_done(id):
				_list.add_child(_entry(id))
				shown += 1
		var hidden := cp.y - shown
		if hidden > 0:
			_list.add_child(UiStyle.label("  %d more to discover…" % hidden, 15, Color(UiStyle.INK_SOFT, 0.8), "text"))
	_add_friends()

func _fill_side() -> void:
	var m := mgr
	var act := m.db.order.filter(func(id): return m.db.quests[id].kind != "main" and m.is_active(id))
	var avail := m.db.order.filter(func(id): return m.db.quests[id].kind != "main" and m.is_available(id))
	_list.add_child(_section("In progress"))
	if act.is_empty(): _list.add_child(_empty_note("No side quests yet. Villagers with a ! have something for you."))
	for id in act: _list.add_child(_entry(id))
	if not avail.is_empty():
		_list.add_child(UiStyle.spacer(4))
		_list.add_child(_section("Offered around the valley"))
		for id in avail: _list.add_child(_entry(id))

func _fill_done() -> void:
	var ids := _ids_for_tab()
	if ids.is_empty(): _list.add_child(_empty_note("Nothing here yet — your story is just beginning."))
	for id in ids: _list.add_child(_entry(id))

func _section(t: String) -> Label:
	return UiStyle.label(t.to_upper(), 14, UiStyle.GOLD_DARK, "bold")

func _empty_note(t: String) -> Label:
	var l := UiStyle.label(t, 16, UiStyle.INK_SOFT, "text")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 300
	return l

func _entry(id: String) -> Button:
	var m := mgr
	var q := m.get_quest(id)
	var b := Button.new()
	b.toggle_mode = true
	b.button_group = _entry_group
	b.button_pressed = id == selected
	b.focus_mode = Control.FOCUS_ALL
	b.custom_minimum_size = Vector2(0, 62)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_stylebox_override("normal", UiStyle.box(Color("fffaf0"), 14, Color("ead8b8"), 2, 0, 8))
	b.add_theme_stylebox_override("hover", UiStyle.box(Color("fffdf7"), 14, UiStyle.WOOD_LIGHT, 2, 0, 8))
	var pr := UiStyle.box(Color("fff4d6"), 14, UiStyle.GOLD, 3, 2, 8)
	b.add_theme_stylebox_override("pressed", pr)
	b.add_theme_stylebox_override("hover_pressed", pr)
	b.add_theme_stylebox_override("focus", UiStyle.box(Color(0, 0, 0, 0), 14, UiStyle.SKY, 2, 0, 8))
	b.pressed.connect(func():
		selected = id
		_fill_detail())
	var h := UiStyle.hbox(10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 12
	h.offset_right = -10
	b.add_child(h)
	var st := "open"
	if m.is_done(id): st = "done"
	elif id == m.tracked_id(): st = "star"
	elif not m.is_active(id): st = "locked"
	h.add_child(QuestCheck.new(st, 22))
	var v := UiStyle.vbox(0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var t := UiStyle.label(q.title, 18, UiStyle.INK, "head")
	t.clip_text = true
	v.add_child(t)
	v.add_child(UiStyle.label(_subtitle(id), 14, _subtitle_color(id), "text"))
	return b

func _subtitle(id: String) -> String:
	var m := mgr
	var q := m.get_quest(id)
	if m.is_done(id):
		var when := SeasonCalendar.date_label(float(m.state().done[id])) if float(m.state().done[id]) > 1.0e8 else ""
		return "Completed · %s" % when if when != "" else "Completed"     # SPEC v17: never "Day N"
	if not m.is_active(id): return "Talk to %s" % m.npc_name(q.giver) if q.giver != "" else "Available"
	if m.all_objectives_done(id) and q.turn_in != "": return "Ready! Return to %s" % m.npc_name(q.turn_in)
	var d := 0
	for i in q.objectives.size(): if m.objective_done(id, i): d += 1
	return "%d/%d objectives%s" % [d, q.objectives.size(), "  ·  Tracking" if id == m.tracked_id() else ""]

func _subtitle_color(id: String) -> Color:
	var m := mgr
	if m.is_done(id): return UiStyle.LEAF_DARK
	if m.is_active(id) and m.all_objectives_done(id): return UiStyle.GOLD_DARK
	if not m.is_active(id): return UiStyle.SKY_DARK
	return UiStyle.INK_SOFT

func _add_friends() -> void:
	var m := mgr
	if m.coop.is_empty(): return
	_list.add_child(UiStyle.spacer(6))
	_list.add_child(_section("Friends' journeys"))
	for pid in m.coop:
		var f: Dictionary = m.coop[pid]
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", UiStyle.box(Color("f3f8ec"), 14, UiStyle.LEAF_LIGHT, 2, 0, 8))
		var v := UiStyle.vbox(4)
		p.add_child(v)
		var h := UiStyle.hbox(8)
		var n := UiStyle.label(f.name, 17, UiStyle.INK, "head")
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(n)
		h.add_child(UiStyle.label("Ch. %d" % f.chapter, 15, UiStyle.GOLD_DARK, "bold"))
		v.add_child(h)
		var sub := "%s  ·  %d/%d" % [f.chapter_title, f.done, f.total]
		if f.finished: sub = "%s  ·  complete!" % f.chapter_title
		v.add_child(UiStyle.label(sub, 14, UiStyle.INK_SOFT, "text"))
		v.add_child(_bar(float(f.done) / maxf(1.0, float(f.total)), UiStyle.LEAF))
		_list.add_child(p)

func _bar(frac: float, col: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 10)
	bar.max_value = 1.0
	bar.value = frac
	bar.add_theme_stylebox_override("background", UiStyle.box(Color("eadcc3"), 5, Color.TRANSPARENT, 0, 0, 0))
	bar.add_theme_stylebox_override("fill", UiStyle.box(col, 5, Color.TRANSPARENT, 0, 0, 0))
	return bar

# ------------------------------------------------------------------ detail
func _fill_detail() -> void:
	var m := mgr
	if _detail == null: return
	UiStyle.clear(_detail)
	if selected == "":
		if tab == "main":
			_detail.add_child(_chapter_header(m.current_chapter()))
		_detail.add_child(_empty_note("Select a quest to read more."))
		return
	var q := m.get_quest(selected)
	if q.kind == "main":
		_detail.add_child(_chapter_header(q.chapter))
	else:
		var tag := PanelContainer.new()
		tag.add_theme_stylebox_override("panel", UiStyle.box(Color("eef7fd"), 14, UiStyle.SKY.lightened(0.3), 2, 0, 8))
		tag.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var who := m.npc_name(q.giver) if q.giver != "" else "the valley"
		tag.add_child(UiStyle.label("Side quest  ·  from %s" % who, 16, UiStyle.SKY_DARK, "bold"))
		_detail.add_child(tag)
	var th := UiStyle.hbox(10)
	var tl := UiStyle.label(q.title, 32, UiStyle.INK, "head")
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	th.add_child(tl)
	if m.is_done(selected):
		th.add_child(_stamp("Completed", UiStyle.LEAF, UiStyle.LEAF_DARK))
	elif m.is_active(selected) and m.all_objectives_done(selected):
		th.add_child(_stamp("Ready!", UiStyle.GOLD, UiStyle.GOLD_DARK))
	_detail.add_child(th)
	if q.summary != "":
		var s := UiStyle.label(QuestManager.fmt(q.summary), 18, UiStyle.INK_SOFT, "text")
		s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		s.custom_minimum_size.x = 560
		_detail.add_child(s)
	# objectives
	_detail.add_child(_section("Objectives"))
	var ob := PanelContainer.new()
	ob.add_theme_stylebox_override("panel", UiStyle.box(Color("fffaf0"), 16, Color("ead8b8"), 2, 0, 14))
	var ov := UiStyle.vbox(10)
	ob.add_child(ov)
	_detail.add_child(ob)
	var active := m.is_active(selected)
	for i in q.objectives.size():
		var o: Dictionary = q.objectives[i]
		var done := m.objective_done(selected, i)
		var open := active and m.objective_open(selected, i)
		var h := UiStyle.hbox(10)
		h.add_child(QuestCheck.new("done" if done else ("open" if open else "locked"), 24))
		var col := UiStyle.INK if open and not done else Color(UiStyle.INK_SOFT, 0.85)
		var l := UiStyle.label(QuestManager.fmt(o.text), 19, col, "text")
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		if o.count > 1 and (active or m.is_done(selected)):
			var p: int = m.progress_of(selected)[i]
			var cnt := UiStyle.label("%d/%d" % [p, o.count], 18, UiStyle.LEAF_DARK if done else UiStyle.INK_SOFT, "bold")
			h.add_child(cnt)
		ov.add_child(h)
		if o.count > 1 and active and not done:
			var bar := _bar(float(m.progress_of(selected)[i]) / float(o.count), UiStyle.LEAF)
			bar.custom_minimum_size.y = 8
			ov.add_child(bar)
	if active and q.turn_in != "":
		var h := UiStyle.hbox(10)
		var ready := m.all_objectives_done(selected)
		h.add_child(QuestCheck.new("star" if ready else "locked", 24))
		h.add_child(UiStyle.label("Return to %s" % m.npc_name(q.turn_in), 19, UiStyle.WOOD_DARK if ready else Color(UiStyle.INK_SOFT, 0.85), "text"))
		ov.add_child(h)
	if not active and not m.is_done(selected):
		var n := UiStyle.label("Talk to %s to begin this quest." % m.npc_name(q.giver), 18, UiStyle.SKY_DARK, "bold")
		ov.add_child(n)
	# rewards
	var chips := QuestRewardChips.build(q.rewards, m, true)
	if chips.get_child_count() > 0:
		_detail.add_child(_section("Rewards"))
		_detail.add_child(chips)
	# actions
	if active:
		var acts := UiStyle.hbox(10)
		if m.tracked_id() == selected:
			var b := UiStyle.button("Tracking", "WoodButton", 180)
			b.disabled = true
			acts.add_child(b)
		else:
			var b := UiStyle.button("Track quest", "AccentButton", 180)
			var qid := selected
			b.pressed.connect(func(): m.set_tracked(qid))
			acts.add_child(b)
		if q.kind != "main":
			var ab := UiStyle.button("Abandon", "GhostButton")
			var qid2 := selected
			ab.pressed.connect(func(): m.abandon(qid2))
			acts.add_child(ab)
		_detail.add_child(UiStyle.spacer(2))
		_detail.add_child(acts)

func _stamp(text: String, bg: Color, lip: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiStyle.lip_box(bg, lip, 14, 4, 14, 4))
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.rotation_degrees = -4
	var l := UiStyle.label(text, 18, Color.WHITE, "bold")
	UiStyle.outlined(l, lip, 4)
	p.add_child(l)
	return p

func _chapter_header(ch: int) -> Control:
	var m := mgr
	var info := m.db.chapter_info(ch)
	var card := QuestChapterArt.make_header(ch, 190, String(info.art), not m.chapter_unlocked(ch))
	var ov := MarginContainer.new()
	for side in ["left", "right", "bottom", "top"]:
		ov.add_theme_constant_override("margin_" + side, 18)
	ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(ov)
	var v := UiStyle.vbox(0)
	v.alignment = BoxContainer.ALIGNMENT_END
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.add_child(v)
	var cp := m.chapter_progress(ch)
	var k := UiStyle.label("CHAPTER %d   ·   %d/%d" % [ch, cp.x, cp.y], 16, UiStyle.CREAM, "bold")
	UiStyle.outlined(k, Color(0.25, 0.15, 0.08, 0.8), 5)
	v.add_child(k)
	var t := UiStyle.label(info.title, 36, Color.WHITE, "bold")
	UiStyle.outlined(t, UiStyle.WOOD_DARK, 8)
	v.add_child(t)
	if String(info.blurb) != "":
		var b := UiStyle.label(QuestManager.fmt(info.blurb), 16, UiStyle.CREAM, "text")
		UiStyle.outlined(b, Color(0.25, 0.15, 0.08, 0.7), 4)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size.x = 520
		v.add_child(b)
	return card
