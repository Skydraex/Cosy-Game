class_name UiPlotPermsPanel
extends UiPanel
const SeasonCalendar = preload("res://src/events/season_calendar.gd")   # SPEC v17 dates
## Plot Permissions (owner): Events.open_panel("plot_permissions", {plot_id}).
## Default preset for newcomers, harvest share, and per-visitor presets / flag toggles / reset / send home.
## Wired to Farm's host-enforced permission API (perms_for, apply_preset, set_perm, reset_perms, …).

const PERMS_SCRIPT := "res://src/farm/farm_perms.gd"
const FALLBACK_FLAGS := ["farm", "place", "move", "remove", "build", "stations"]
const FALLBACK_PRESETS := {"visitor": "Visitor", "helper": "Helper", "friend": "Friend", "coowner": "Co-owner"}

var _list: VBoxContainer
var _default_box: HBoxContainer
var _share: HSlider
var _share_label: Label
var _view := "visitors"          # "visitors" | "log"
var _tabs: HBoxContainer
var _returned_row: HBoxContainer

func _init() -> void:
	super()
	title = "Plot Permissions"
	window_size = Vector2(1080, 620)

func _pid() -> int:
	return int(data.get("plot_id", _farm_call("my_plot_id", [], -1)))

func _farm() -> Node:
	return UiBag.farm()

func _farm_call(m: String, args: Array = [], fallback = null):
	var f := _farm()
	if f and f.has_method(m): return f.callv(m, args)
	return fallback

func _consts() -> Dictionary:
	if ResourceLoader.exists(PERMS_SCRIPT):
		var s = load(PERMS_SCRIPT)
		if s:
			var c: Dictionary = s.get_script_constant_map()
			return {"flags": c.get("FLAGS", FALLBACK_FLAGS), "presets": c.get("PRESET_NAMES", FALLBACK_PRESETS),
				"order": c.get("PRESET_ORDER", FALLBACK_PRESETS.keys()), "flag_names": c.get("FLAG_NAMES", {}), "script": s}
	return {"flags": FALLBACK_FLAGS, "presets": FALLBACK_PRESETS, "order": FALLBACK_PRESETS.keys(), "flag_names": {}, "script": null}

func _build() -> void:
	var intro := UiStyle.label("Choose what friends can do on your farm. Changes apply instantly for everyone.", 17, UiStyle.INK_SOFT, "text")
	win.body.add_child(intro)
	var top := UiStyle.hbox(18)
	win.body.add_child(top)
	top.add_child(UiStyle.label("New visitors start as", 18, UiStyle.INK, "body"))
	_default_box = UiStyle.hbox(6)
	top.add_child(_default_box)
	top.add_child(UiStyle.expander())
	top.add_child(UiStyle.label("Your share of helpers' harvests", 17, UiStyle.INK, "body"))
	_share = HSlider.new()
	_share.min_value = 0
	_share.max_value = 1
	_share.step = 0.05
	_share.custom_minimum_size = Vector2(160, 26)
	_share.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_share.value_changed.connect(func(v: float):
		_share_label.text = "%d%%" % roundi(v * 100))
	_share.drag_ended.connect(func(_c: bool): _farm_call("set_harvest_share", [_pid(), _share.value]))
	top.add_child(_share)
	_share_label = UiStyle.label("", 17, UiStyle.WOOD_DARK, "bold")
	_share_label.custom_minimum_size.x = 48
	top.add_child(_share_label)
	_tabs = UiStyle.hbox(8)
	win.body.add_child(_tabs)
	_returned_row = UiStyle.hbox(10)
	_returned_row.visible = false
	win.body.add_child(_returned_row)
	var inset := PanelContainer.new()
	inset.theme_type_variation = "InsetPanel"
	inset.size_flags_vertical = Control.SIZE_EXPAND_FILL
	win.body.add_child(inset)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(0, 340)
	inset.add_child(sc)
	_list = UiStyle.vbox(10)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_list)
	var f := _farm()
	if f and f.has_signal("perms_changed"):
		f.perms_changed.connect(func(pid: int):
			if is_inside_tree() and pid == _pid(): refresh())
	if f and f.has_signal("log_changed"):
		f.log_changed.connect(func(pid: int):
			if is_inside_tree() and pid == _pid(): refresh())
	if f and f.has_signal("returned_changed"):
		f.returned_changed.connect(func():
			if is_inside_tree(): refresh())

func refresh() -> void:
	if _list == null: return
	var pid := _pid()
	var c := _consts()
	# default preset
	UiStyle.clear(_default_box)
	var def_flags = _farm_call("perms_for", [pid, "_default"], {})
	var def_preset := _preset_of(c, def_flags if def_flags is Dictionary else {})
	for p in c.order:
		var b := UiStyle.button(String(c.presets.get(p, p)), "TabButton")
		b.toggle_mode = true
		b.button_pressed = p == def_preset
		b.add_theme_font_size_override("font_size", 16)
		b.pressed.connect(func():
			_farm_call("set_default_preset", [pid, p])
			refresh.call_deferred())
		_default_box.add_child(b)
	var share = _farm_call("harvest_share", [pid], 0.5)
	_share.set_value_no_signal(float(share))
	_share_label.text = "%d%%" % roundi(float(share) * 100)
	# view tabs
	UiStyle.clear(_tabs)
	var restorable = _farm_call("restorable", [pid], [])
	var n_restore: int = restorable.size() if restorable is Array else 0
	for t in [["visitors", "Visitors"], ["log", "Activity log" + ((" (%d to restore)" % n_restore) if n_restore > 0 else "")]]:
		var tb := UiStyle.button(t[1], "TabButton")
		tb.toggle_mode = true
		tb.button_pressed = t[0] == _view
		tb.add_theme_font_size_override("font_size", 16)
		tb.pressed.connect(func():
			_view = t[0]
			refresh.call_deferred())
		_tabs.add_child(tb)
	# returned items waiting for me
	UiStyle.clear(_returned_row)
	var rc := int(_farm_call("returned_count", [], 0))
	_returned_row.visible = rc > 0
	if rc > 0:
		_returned_row.add_child(UiStyle.label("%d returned item%s waiting for you." % [rc, "" if rc == 1 else "s"], 17, UiStyle.INK, "body"))
		var cb := UiStyle.button("Collect", "AccentButton")
		cb.add_theme_font_size_override("font_size", 15)
		cb.pressed.connect(func(): _farm_call("collect_returned"))
		_returned_row.add_child(cb)
	UiStyle.clear(_list)
	if pid < 0:
		_list.add_child(UiStyle.label("Go through the Home Gate first: your home plot appears on the first trip.", 18, UiStyle.INK_SOFT, "text"))
		return
	if _view == "log":
		_fill_log(pid, restorable if restorable is Array else [])
		return
	var visitors = _farm_call("known_visitors", [pid], [])
	if not (visitors is Array) or visitors.is_empty():
		var l := UiStyle.label("No visitors yet. Friends who join or visit your farm appear here.", 18, UiStyle.INK_SOFT, "text")
		l.custom_minimum_size = Vector2(900, 80)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_list.add_child(l)
		return
	for who in visitors:
		_list.add_child(_row(pid, String(who), c))

func _preset_of(c: Dictionary, flags: Dictionary) -> String:
	if c.script and c.script.has_method("preset_of"):
		return String(c.script.call("preset_of", flags))
	return ""

func _online(who: String) -> bool:
	for id in Net.players:
		if String(Net.players[id].get("name", "")) == who: return true
	return false

func _row(pid: int, who: String, c: Dictionary) -> Control:
	var card := UiStyle.card(12)
	var v := UiStyle.vbox(8)
	card.add_child(v)
	var head := UiStyle.hbox(10)
	v.add_child(head)
	var dot := ColorRect.new()
	dot.custom_minimum_size = Vector2(12, 12)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.color = UiStyle.LEAF if _online(who) else Color("cbb9a0")
	dot.tooltip_text = "Online" if _online(who) else "Not here right now"
	head.add_child(dot)
	head.add_child(UiStyle.label(who, 21, UiStyle.INK, "head"))
	var flags = _farm_call("perms_for", [pid, who], {})
	if not (flags is Dictionary): flags = {}
	var cur := _preset_of(c, flags)
	var custom := bool(_farm_call("has_custom_perms", [pid, who], false))
	head.add_child(UiStyle.label("(%s)" % (c.presets.get(cur, cur) if cur != "" else "custom") + ("" if custom else "  • default"), 15, UiStyle.INK_SOFT, "text"))
	head.add_child(UiStyle.expander())
	for p in c.order:
		var b := UiStyle.button(String(c.presets.get(p, p)), "TabButton")
		b.toggle_mode = true
		b.button_pressed = p == cur
		b.add_theme_font_size_override("font_size", 15)
		b.pressed.connect(func():
			_farm_call("apply_preset", [pid, who, p])
			refresh.call_deferred())
		head.add_child(b)
	var flags_row := UiStyle.hbox(14)
	v.add_child(flags_row)
	for fl in c.flags:
		var cb := CheckBox.new()
		cb.text = String(c.flag_names.get(fl, fl)).capitalize()
		cb.button_pressed = bool(flags.get(fl, false))
		cb.toggled.connect(func(on: bool):
			_farm_call("set_perm", [pid, who, fl, on])
			refresh.call_deferred())
		flags_row.add_child(cb)
	flags_row.add_child(UiStyle.expander())
	if custom:
		var reset := UiStyle.button("Use default", "")
		reset.add_theme_font_size_override("font_size", 15)
		reset.pressed.connect(func():
			_farm_call("reset_perms", [pid, who])
			refresh.call_deferred())
		flags_row.add_child(reset)
	if _online(who):
		var home := UiStyle.button("Send home", "DangerButton")
		home.add_theme_font_size_override("font_size", 15)
		home.pressed.connect(func():
			_farm_call("push_visitor", [pid, who])
			Events.toast.emit("%s was sent back to the village." % who, "info"))
		flags_row.add_child(home)
	return card

# ------------------------------------------------------------------ activity log + restore
func _fill_log(pid: int, restorable: Array) -> void:
	var lg = _farm_call("get_log", [pid], [])
	if not (lg is Array) or lg.is_empty():
		var l := UiStyle.label("Nothing has happened on your plot yet.", 18, UiStyle.INK_SOFT, "text")
		l.custom_minimum_size = Vector2(900, 80)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_list.add_child(l)
		return
	var can_restore := {}
	for e in restorable: can_restore[int(e.get("n", -1))] = true
	var shown := 0
	for i in range(lg.size() - 1, -1, -1):   # newest first
		if shown >= 60: break
		shown += 1
		var e: Dictionary = lg[i]
		var row := UiStyle.hbox(10)
		var t := int(e.get("t", 0))
		# SPEC v17: a real date + time when recorded, else just the clock time; never "Day N"
		var ut := float(e.get("ut", 0))
		var when := UiStyle.label(SeasonCalendar.date_time_label(ut) if ut > 0.0 else "%02d:%02d" % [(t % 1440) / 60, t % 60], 15, UiStyle.INK_SOFT, "text")
		when.custom_minimum_size.x = 130
		row.add_child(when)
		var who := UiStyle.label(String(e.get("who", "?")), 17, UiStyle.INK, "bold")
		who.custom_minimum_size.x = 190
		who.clip_text = true
		row.add_child(who)
		var id := String(e.get("id", ""))
		var thing := ItemDB.display_name(id) if ItemDB.has(id) else id.replace("_", " ")
		row.add_child(UiStyle.label(("%s %s" % [String(e.get("what", "")).replace("_", " "), thing]).strip_edges(), 17, UiStyle.INK, "body"))
		row.add_child(UiStyle.expander())
		if bool(e.get("restored", false)):
			row.add_child(UiStyle.label("restored", 15, UiStyle.LEAF_DARK, "bold"))
		elif can_restore.has(int(e.get("n", -1))):
			var rb := UiStyle.button("Restore", "AccentButton")
			rb.add_theme_font_size_override("font_size", 15)
			var n := int(e.n)
			rb.pressed.connect(func():
				_farm_call("restore", [pid, n])
				UiStyle.sfx("ui_click"))
			row.add_child(rb)
		_list.add_child(row)
