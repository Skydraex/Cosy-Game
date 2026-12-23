class_name AccomplishmentsView
extends VBoxContainer
## SPEC v24 Accomplishments section (embeddable in the character hub; ProgressionPanel hosts it until then).
## Left: section list (per skill/activity) with done/total. Right: overall bar + recent unlocks strip, then the
## chosen section: its "firsts" as checklist rows and each tiered counter as one row with the next tier's
## progress bar and tier pips.

var section := "woodcutting"
var _overall_bar: ProgressBar
var _overall_label: Label
var _recent: HBoxContainer
var _nav: VBoxContainer
var _body: VBoxContainer
var _dirty := true

func _init() -> void:
	add_theme_constant_override("separation", UiStyle.SP_3)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(760, 480)

func _ready() -> void:
	var top := UiStyle.hbox(UiStyle.SP_3)
	add_child(top)
	_overall_label = UiStyle.label("", UiStyle.BODY, UiStyle.INK, "bold")
	_overall_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_overall_label)
	_overall_bar = UiStyle.progress(UiStyle.GOLD, 10)
	_overall_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_overall_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_overall_bar)
	var rec_row := UiStyle.hbox(UiStyle.SP_2)
	add_child(rec_row)
	var rl := UiStyle.label("Recent", UiStyle.SMALL, UiStyle.INK_SOFT, "bold")
	rl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rec_row.add_child(rl)
	var rec_clip := ScrollContainer.new()
	rec_clip.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rec_clip.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	rec_clip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rec_clip.custom_minimum_size.y = 34
	rec_row.add_child(rec_clip)
	_recent = UiStyle.hbox(UiStyle.SP_2)
	rec_clip.add_child(_recent)
	var split := UiStyle.hbox(UiStyle.SP_3)
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(split)
	var nav_in := UiStyle.inset()
	nav_in.custom_minimum_size.x = 216
	split.add_child(nav_in)
	var nav_sc := ScrollContainer.new()
	nav_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	nav_in.add_child(nav_sc)
	_nav = UiStyle.vbox(UiStyle.SP_1)
	_nav.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nav_sc.add_child(_nav)
	var body_in := UiStyle.inset()
	body_in.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(body_in)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body_in.add_child(sc)
	_body = UiStyle.vbox(UiStyle.SP_2)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_body)
	Accomplishments.bus().completed.connect(_on_changed)
	Accomplishments.bus().progressed.connect(_on_progressed)
	refresh()

func _exit_tree() -> void:
	var b := Accomplishments.bus()
	if b.completed.is_connected(_on_changed): b.completed.disconnect(_on_changed)
	if b.progressed.is_connected(_on_progressed): b.progressed.disconnect(_on_progressed)

func _on_changed(_id: String) -> void:
	_dirty = true
	if is_visible_in_tree(): refresh.call_deferred()

func _on_progressed(_stat: String, _v: int) -> void:
	_dirty = true

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and is_visible_in_tree() and _dirty and _body != null:
		refresh()

func set_section(s: String) -> void:
	section = s
	refresh()

func refresh() -> void:
	if _body == null: return
	_dirty = false
	var t := Accomplishments.totals()
	_overall_label.text = "Accomplishments  %d / %d" % [t.x, t.y]
	_overall_bar.max_value = maxi(1, t.y)
	_overall_bar.value = t.x
	_build_recent()
	_build_nav()
	_build_section()

func _build_recent() -> void:
	UiStyle.clear(_recent)
	var r := Accomplishments.recent()
	if r.is_empty():
		_recent.add_child(UiStyle.label("Nothing yet. Fell a tree, catch a fish: your firsts appear here.", UiStyle.SMALL, UiStyle.INK_SOFT, "text"))
		return
	for id in r.slice(0, 6):
		var a := Accomplishments.get_acc(String(id))
		if a.is_empty(): continue
		var chip := UiStyle.panel(UiStyle.box(Color("fff6e0"), UiStyle.R_SM, UiStyle.GOLD, 1, 0, UiStyle.SP_1))
		(chip.get_theme_stylebox("panel") as StyleBoxFlat).content_margin_left = UiStyle.SP_2
		(chip.get_theme_stylebox("panel") as StyleBoxFlat).content_margin_right = UiStyle.SP_2
		chip.tooltip_text = "%s\n%s\n%s" % [String(a.desc), _when(Accomplishments.done_at(String(id))), Accomplishments.reward_text(String(id))]
		var l := UiStyle.label("\u2605 " + String(a.name), UiStyle.CAPTION, UiStyle.GOLD_DARK, "bold")
		chip.add_child(l)
		_recent.add_child(chip)

func _build_nav() -> void:
	UiStyle.clear(_nav)
	for s in Accomplishments.sections():
		var sid := String(s.id)
		var t := Accomplishments.totals(sid)
		if t.y == 0: continue
		var b := UiStyle.button("", "TabButton")
		b.toggle_mode = true
		b.button_pressed = sid == section
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.text = "%s   %d/%d" % [String(s.name), t.x, t.y]
		b.add_theme_font_size_override("font_size", UiStyle.type_size(UiStyle.SMALL))
		b.pressed.connect(func():
			section = sid
			UiStyle.sfx("ui_tab")
			refresh.call_deferred())
		_nav.add_child(b)

func _section_color() -> Color:
	for s in Accomplishments.sections():
		if String(s.id) == section and String(s.skill) != "":
			return UiStyle.skill_color(String(s.skill))
	return UiStyle.GOLD

func _build_section() -> void:
	UiStyle.clear(_body)
	var col := _section_color()
	var list := Accomplishments.in_section(section)
	var firsts := list.filter(func(a): return int(a.goal) == 1)
	var stats: Array = []
	for a in list:
		if int(a.goal) > 1 and not String(a.stat) in stats: stats.append(String(a.stat))
	if not firsts.is_empty():
		_body.add_child(_heading("Firsts"))
		for a in firsts: _body.add_child(_first_row(a, col))
	if not stats.is_empty():
		_body.add_child(_heading("Milestones"))
		for st in stats: _body.add_child(_ladder_row(st, col))

func _heading(t: String) -> Control:
	var l := UiStyle.label(t, UiStyle.SMALL, UiStyle.INK_SOFT, "bold")
	l.uppercase = true
	return l

func _first_row(a: Dictionary, col: Color) -> Control:
	var id := String(a.id)
	var done := Accomplishments.is_done(id)
	var card := UiStyle.card(UiStyle.SP_2)
	var h := UiStyle.hbox(UiStyle.SP_3)
	card.add_child(h)
	var mark := UiStyle.label("\u2714" if done else "\u25CB", UiStyle.HEADER, col if done else UiStyle.LINE, "bold")
	mark.custom_minimum_size.x = 24
	h.add_child(mark)
	var v := UiStyle.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	v.add_child(UiStyle.label(String(a.name), UiStyle.BODY, UiStyle.INK if done else UiStyle.INK_SOFT, "bold"))
	v.add_child(UiStyle.label(String(a.desc), UiStyle.SMALL, UiStyle.INK_SOFT, "text"))
	var right := UiStyle.vbox(0)
	h.add_child(right)
	var rw := Accomplishments.reward_text(id)
	if rw != "":
		var rl := UiStyle.label(rw, UiStyle.CAPTION, UiStyle.GOLD_DARK, "bold")
		rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		right.add_child(rl)
	if done:
		var wl := UiStyle.label(_when(Accomplishments.done_at(id)), UiStyle.CAPTION, UiStyle.INK_SOFT, "text")
		wl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		right.add_child(wl)
	return card

func _ladder_row(stat: String, col: Color) -> Control:
	var tiers := Accomplishments.ladder(stat).filter(func(a): return int(a.goal) > 1)
	var v := Accomplishments.value(stat)
	var nxt := {}
	for a in tiers:
		if not Accomplishments.is_done(String(a.id)):
			nxt = a
			break
	var card := UiStyle.card(UiStyle.SP_3)
	var box := UiStyle.vbox(UiStyle.SP_1)
	card.add_child(box)
	var h := UiStyle.hbox(UiStyle.SP_2)
	box.add_child(h)
	var title := UiStyle.label(Accomplishments.stat_name(stat), UiStyle.BODY, UiStyle.INK, "bold")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(title)
	var goal := int(nxt.get("goal", (tiers.back().goal if not tiers.is_empty() else 1)))
	var count := UiStyle.label("%s / %s" % [UiStyle.format_num(v), UiStyle.format_num(goal)] if not nxt.is_empty() else "%s  ·  complete" % UiStyle.format_num(v),
		UiStyle.SMALL, UiStyle.INK_SOFT, "bold")
	h.add_child(count)
	var bar := UiStyle.progress(col, 8)
	bar.max_value = goal
	bar.value = mini(v, goal)
	box.add_child(bar)
	var pips := UiStyle.hbox(UiStyle.SP_2)
	box.add_child(pips)
	for a in tiers:
		var d := Accomplishments.is_done(String(a.id))
		var p := UiStyle.label("%s %s" % ["\u2605" if d else "\u2606", UiStyle.format_num(int(a.goal))], UiStyle.CAPTION,
			col.darkened(0.25) if d else UiStyle.INK_SOFT, "bold")
		var rw := Accomplishments.reward_text(String(a.id))
		p.tooltip_text = "%s: %s%s%s" % [String(a.name), String(a.desc), ("\nReward: " + rw) if rw != "" else "",
			("\n" + _when(Accomplishments.done_at(String(a.id)))) if d else ""]
		p.mouse_filter = Control.MOUSE_FILTER_STOP
		pips.add_child(p)
	if not nxt.is_empty():
		var rw2 := Accomplishments.reward_text(String(nxt.id))
		var nl := UiStyle.label("Next: %s%s" % [String(nxt.name), ("  ·  " + rw2) if rw2 != "" else ""], UiStyle.CAPTION, UiStyle.INK_SOFT, "text")
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(nl)
	return card

## Real date (SPEC v17: never a day number), e.g. "23 Dec 2026".
static func _when(ts: int) -> String:
	if ts <= 0: return ""
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var d := Time.get_datetime_dict_from_unix_time(ts + bias)
	var months := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
	return "%d %s %d" % [int(d.day), months[int(d.month) - 1], int(d.year)]
