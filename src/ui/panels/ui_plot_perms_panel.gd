class_name UiPlotPermsPanel
extends UiPanel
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
	var inset := PanelContainer.new()
	inset.theme_type_variation = "InsetPanel"
	inset.size_flags_vertical = Control.SIZE_EXPAND_FILL
	win.body.add_child(inset)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(0, 380)
	inset.add_child(sc)
	_list = UiStyle.vbox(10)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_list)
	var f := _farm()
	if f and f.has_signal("perms_changed"):
		f.perms_changed.connect(func(pid: int):
			if is_inside_tree() and pid == _pid(): refresh())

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
	# visitors
	UiStyle.clear(_list)
	if pid < 0:
		_list.add_child(UiStyle.label("Claim a plot first.", 18, UiStyle.INK_SOFT, "text"))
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
