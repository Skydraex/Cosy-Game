extends UiPanel
## Brann's counter in Ironbell Smithy (DESIGN v13): Repair worn tools, buy the tool manuals that unlock tool tiers.

var _mode := "repair"
var _tabs := ButtonGroup.new()
var _list: VBoxContainer
var _coins: Label

func _init() -> void:
	super()
	title = "Ironbell Smithy"
	window_size = Vector2(860, 620)

func _build() -> void:
	var top := UiStyle.hbox(8)
	win.body.add_child(top)
	for t in [["repair", "Repair tools"], ["manuals", "Tool manuals"]]:
		var b := UiStyle.button(t[1], "TabButton", 170)
		b.toggle_mode = true
		b.button_group = _tabs
		b.set_meta("mode", t[0])
		b.pressed.connect(func():
			_mode = t[0]
			refresh())
		top.add_child(b)
	top.add_child(UiStyle.expander())
	_coins = UiStyle.label("", 20, UiStyle.GOLD_DARK, "bold")
	top.add_child(_coins)
	var inset := PanelContainer.new()
	inset.theme_type_variation = "InsetPanel"
	inset.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inset.custom_minimum_size = Vector2(780, 440)
	win.body.add_child(inset)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	inset.add_child(sc)
	_list = UiStyle.vbox(8)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_list)
	Events.coins_changed.connect(func(_c): if is_inside_tree(): refresh())

func open(p_data: Dictionary) -> void:
	_mode = String(p_data.get("tab", _mode))
	super(p_data)

func refresh() -> void:
	if _list == null: return
	for b in _tabs.get_buttons(): b.set_pressed_no_signal(b.get_meta("mode") == _mode)
	_coins.text = "%s coins" % UiStyle.format_num(Inventory.coins)
	UiStyle.clear(_list)
	if _mode == "repair": _fill_repair()
	else: _fill_manuals()

func _row(icon_id: String, head: String, sub: String, sub_col: Color) -> Array:
	var card := UiStyle.card(10)
	var h := UiStyle.hbox(12)
	card.add_child(h)
	if icon_id != "":
		var ic := UiItemIcon.new(icon_id)
		ic.custom_minimum_size = Vector2(56, 56)
		h.add_child(ic)
	var v := UiStyle.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(UiStyle.label(head, 20, UiStyle.INK, "bold"))
	var sl := UiStyle.label(sub, 16, sub_col)
	sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(sl)
	h.add_child(v)
	_list.add_child(card)
	return [h, v]

func _fill_repair() -> void:
	var tools: Array = ToolWear.bag_tools()
	if tools.is_empty():
		_list.add_child(UiStyle.label("You are not carrying any tools.", 18, UiStyle.INK_SOFT))
		return
	var worn: Array = ToolWear.worn_tools()
	var total := 0
	for id in worn: total += int(ToolWear.repair_cost(id).coins)
	var head := UiStyle.hbox(10)
	var note := UiStyle.label("Tools wear as you use them. A worn tool is slower but never breaks. \"Leave it with me.\"", 16, UiStyle.INK_SOFT)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(note)
	var all_btn := UiStyle.button("Repair all (%d)" % total, "PrimaryButton", 190)
	all_btn.disabled = worn.is_empty() or not worn.all(func(id): return ToolWear.can_repair(id)) or Inventory.coins < total
	all_btn.pressed.connect(func():
		var n := 0
		for id in ToolWear.worn_tools():
			if ToolWear.repair(id):
				n += 1
				_notify("tool_repaired", [id])
		if n > 0:
			UiStyle.sfx("craft")
			_repair_sound()
			Events.toast.emit("Brann mended %d tool%s." % [n, "" if n == 1 else "s"], "good")
		refresh())
	head.add_child(all_btn)
	_list.add_child(head)
	tools.sort_custom(func(a, b): return ToolWear.condition(a) < ToolWear.condition(b))
	for id in tools:
		var c: float = ToolWear.condition(id)
		var cost: Dictionary = ToolWear.repair_cost(id)
		var sub := "%s  ·  %d%%" % [ToolWear.state_name(id), roundi(c * 100.0)]
		var col: Color = UiStyle.LEAF_DARK if c >= ToolWear.WORN else (UiStyle.GOLD_DARK if c >= ToolWear.BAD else UiStyle.BERRY_DARK)
		var r := _row(id, ItemDB.display_name(id), sub, col)
		var bar := UiStyle.progress(col, 10)
		bar.max_value = 100
		bar.value = c * 100.0
		bar.custom_minimum_size = Vector2(240, 10)
		(r[1] as VBoxContainer).add_child(bar)
		var h: HBoxContainer = r[0]
		if int(cost.coins) <= 0:
			h.add_child(UiStyle.label("As good as new", 16, UiStyle.INK_SOFT))
			continue
		var price := "%d coins" % int(cost.coins)
		if String(cost.item) != "": price += " + %d %s" % [int(cost.qty), ItemDB.display_name(String(cost.item))]
		h.add_child(UiStyle.label(price, 16, UiStyle.INK))
		var btn := UiStyle.button("Repair", "PrimaryButton", 120)
		btn.disabled = not ToolWear.can_repair(id)
		btn.pressed.connect(func():
			if ToolWear.repair(id):
				UiStyle.sfx("craft")
				_repair_sound()
				Events.toast.emit("%s repaired." % ItemDB.display_name(id), "good")
				_notify("tool_repaired", [id])
			refresh())
		h.add_child(btn)

## Audio's "repair" (hammer taps and a whetstone stroke) at the smithy anvil, so it sounds from the forge, not the menu.
func _repair_sound() -> void:
	var sm: Node3D = VillageInteriors.building("smithy")
	var pos = null
	if sm and sm.has_method("world_markers"):
		var wm: Dictionary = sm.world_markers()
		if wm.has("smithy_anvil"): pos = wm["smithy_anvil"][0] + Vector3(0, 0.9, 0)
	HouseFx.sound("repair", pos)

func _fill_manuals() -> void:
	var note := UiStyle.label("Each manual teaches every tool recipe of its tier. You still need the skill level and the bars. Make the tools at the Anvil.", 16, UiStyle.INK_SOFT)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_list.add_child(note)
	for t in [2, 3, 4, 5]:
		var m: Dictionary = ToolWear.MANUALS[t]
		var block: String = ToolWear.manual_block(t)
		var icon := "%s_bar" % ["", "", "copper", "iron", "gold", "starsteel"][t]
		var r := _row(icon, String(m.name), String(m.desc), UiStyle.INK_SOFT)
		var h: HBoxContainer = r[0]
		if block == "Owned":
			h.add_child(UiStyle.req_badge("Learned", true))
			continue
		h.add_child(UiStyle.label("%s coins" % UiStyle.format_num(int(m.price)), 16, UiStyle.INK))
		var btn := UiStyle.button("Buy", "PrimaryButton", 120)
		btn.disabled = block != ""
		if block != "": btn.tooltip_text = block
		btn.pressed.connect(func():
			if ToolWear.buy_manual(t):
				UiStyle.sfx("buy")
				Events.toast.emit("Learned %s! New recipes at the Anvil." % String(m.name), "good")
				_notify("manual_bought", [t])
			refresh())
		h.add_child(btn)
		if block != "" and block != "Not enough coins":
			(r[1] as VBoxContainer).add_child(UiStyle.req_badge(block, false))

func _notify(sig: String, args: Array) -> void:
	var n := get_tree().get_first_node_in_group("interiors")
	if n and n.has_signal(sig): n.callv("emit_signal", [sig] + args)
